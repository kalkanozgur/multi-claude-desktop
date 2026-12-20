// Starts one Claude Desktop profile and gives its windows their own taskbar button and icon.
// Usage: claude-launcher.exe <AppUserModelID> <profile folder> <icon.ico>
// install.ps1 compiles this with the C# 5 compiler that ships with Windows and also calls the public helpers.
using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.Drawing;
using System.Drawing.Imaging;
using System.IO;
using System.Management;
using System.Runtime.InteropServices;
using System.Text;
using System.Threading;

namespace MultiClaude
{
    public static class Launcher
    {
        [STAThread]
        public static int Main(string[] args)
        {
            if (args.Length != 3) return 2;
            string id = args[0], profile = args[1], iconPath = args[2];
            string alias = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData), @"Microsoft\WindowsApps\claude-desktop.exe");
            // Claude itself brings an open window of this profile to the front.
            Process.Start(alias, "--user-data-dir=\"" + profile + "\"");

            bool first;
            using (var mutex = new Mutex(true, @"Local\" + id, out first))
            {
                if (!first) return 0; // another launcher already watches this profile
                Watch(id, profile, iconPath);
            }
            return 0;
        }

        static void Watch(string id, string profile, string iconPath)
        {
            Icon big = new Icon(iconPath, 48, 48), small = new Icon(iconPath, 16, 16);
            string marker = "--user-data-dir=\"" + profile + "\"";
            var pids = new HashSet<uint>();
            DateTime lastSeen = DateTime.UtcNow, lastQuery = DateTime.MinValue;
            while (true)
            {
                if ((DateTime.UtcNow - lastQuery).TotalSeconds >= 5)
                {
                    pids = ProfileProcesses(marker);
                    lastQuery = DateTime.UtcNow;
                }
                if (pids.Count > 0) lastSeen = DateTime.UtcNow;
                // 60 s covers a slow first start; after that, no process means the profile was closed.
                else if ((DateTime.UtcNow - lastSeen).TotalSeconds > 60) return;
                foreach (IntPtr window in VisibleWindows(pids)) Stamp(window, id, big.Handle, small.Handle);
                Thread.Sleep(1000);
            }
        }

        static HashSet<uint> ProfileProcesses(string marker)
        {
            var result = new HashSet<uint>();
            using (var search = new ManagementObjectSearcher("SELECT ProcessId, CommandLine FROM Win32_Process WHERE Name = 'Claude.exe'"))
            {
                foreach (ManagementObject process in search.Get())
                {
                    var line = process["CommandLine"] as string;
                    // The quote after the folder keeps "...-work" from matching "...-work2".
                    if (line != null && line.IndexOf(marker, StringComparison.OrdinalIgnoreCase) >= 0) result.Add((uint)process["ProcessId"]);
                }
            }
            return result;
        }

        static List<IntPtr> VisibleWindows(HashSet<uint> pids)
        {
            var result = new List<IntPtr>();
            if (pids.Count == 0) return result;
            EnumWindows(delegate(IntPtr window, IntPtr unused)
            {
                uint pid;
                GetWindowThreadProcessId(window, out pid);
                if (pids.Contains(pid) && IsWindowVisible(window) && GetWindowTextLength(window) > 0) result.Add(window);
                return true;
            }, IntPtr.Zero);
            return result;
        }

        static void Stamp(IntPtr window, string id, IntPtr big, IntPtr small)
        {
            IPropertyStore store;
            var iid = typeof(IPropertyStore).GUID;
            if (SHGetPropertyStoreForWindow(window, ref iid, out store) == 0)
            {
                try
                {
                    if (GetString(store, AppIdKey) != id) { SetString(store, AppIdKey, id); store.Commit(); }
                }
                finally { Marshal.ReleaseComObject(store); }
            }
            // Electron may put its own icon back, so check every round.
            IntPtr current;
            SendMessageTimeout(window, WM_GETICON, (IntPtr)ICON_BIG, IntPtr.Zero, SMTO_ABORTIFHUNG, 200, out current);
            if (current != big)
            {
                SendMessageTimeout(window, WM_SETICON, (IntPtr)ICON_BIG, big, SMTO_ABORTIFHUNG, 200, out current);
                SendMessageTimeout(window, WM_SETICON, (IntPtr)ICON_SMALL, small, SMTO_ABORTIFHUNG, 200, out current);
            }
        }

        // Gives a shortcut the same AppUserModelID as the windows, so a pinned shortcut and its windows share one button.
        public static void SetShortcutId(string path, string id)
        {
            var link = (IPersistFile)Activator.CreateInstance(Type.GetTypeFromCLSID(new Guid("00021401-0000-0000-C000-000000000046")));
            try
            {
                link.Load(path, 2); // STGM_READWRITE
                var store = (IPropertyStore)link;
                SetString(store, AppIdKey, id);
                store.Commit();
                link.Save(null, true);
            }
            finally { Marshal.ReleaseComObject(link); }
        }

        public static string GetShortcutId(string path)
        {
            var link = (IPersistFile)Activator.CreateInstance(Type.GetTypeFromCLSID(new Guid("00021401-0000-0000-C000-000000000046")));
            try
            {
                link.Load(path, 0);
                return GetString((IPropertyStore)link, AppIdKey);
            }
            finally { Marshal.ReleaseComObject(link); }
        }

        // Recolours a PNG: coloured pixels take the hue and saturation of rgb, keep their own lightness; white, grey and transparency stay.
        public static byte[] Tint(byte[] png, int rgb)
        {
            double th, ts, tl;
            ToHsl((rgb >> 16) & 255, (rgb >> 8) & 255, rgb & 255, out th, out ts, out tl);
            using (var input = new MemoryStream(png))
            using (var source = new Bitmap(input))
            using (var bitmap = source.Clone(new Rectangle(0, 0, source.Width, source.Height), PixelFormat.Format32bppArgb))
            {
                var area = new Rectangle(0, 0, bitmap.Width, bitmap.Height);
                var data = bitmap.LockBits(area, ImageLockMode.ReadWrite, PixelFormat.Format32bppArgb);
                var pixels = new byte[data.Stride * data.Height];
                Marshal.Copy(data.Scan0, pixels, 0, pixels.Length);
                for (int i = 0; i < pixels.Length; i += 4)
                {
                    double h, s, l;
                    ToHsl(pixels[i + 2], pixels[i + 1], pixels[i], out h, out s, out l);
                    if (pixels[i + 3] == 0 || s < 0.15) continue;
                    int r, g, b;
                    FromHsl(th, ts, l, out r, out g, out b);
                    pixels[i] = (byte)b; pixels[i + 1] = (byte)g; pixels[i + 2] = (byte)r;
                }
                Marshal.Copy(pixels, 0, data.Scan0, pixels.Length);
                bitmap.UnlockBits(data);
                using (var output = new MemoryStream())
                {
                    bitmap.Save(output, ImageFormat.Png);
                    return output.ToArray();
                }
            }
        }

        static void ToHsl(int r8, int g8, int b8, out double h, out double s, out double l)
        {
            double r = r8 / 255.0, g = g8 / 255.0, b = b8 / 255.0;
            double max = Math.Max(r, Math.Max(g, b)), min = Math.Min(r, Math.Min(g, b)), d = max - min;
            l = (max + min) / 2;
            if (d == 0) { h = 0; s = 0; return; }
            s = l > 0.5 ? d / (2 - max - min) : d / (max + min);
            if (max == r) h = (g - b) / d + (g < b ? 6 : 0);
            else if (max == g) h = (b - r) / d + 2;
            else h = (r - g) / d + 4;
            h /= 6;
        }

        static void FromHsl(double h, double s, double l, out int r, out int g, out int b)
        {
            double q = l < 0.5 ? l * (1 + s) : l + s - l * s, p = 2 * l - q;
            r = (int)Math.Round(255 * Channel(p, q, h + 1.0 / 3));
            g = (int)Math.Round(255 * Channel(p, q, h));
            b = (int)Math.Round(255 * Channel(p, q, h - 1.0 / 3));
        }

        static double Channel(double p, double q, double t)
        {
            if (t < 0) t += 1;
            if (t > 1) t -= 1;
            if (t < 1.0 / 6) return p + (q - p) * 6 * t;
            if (t < 0.5) return q;
            if (t < 2.0 / 3) return p + (q - p) * (2.0 / 3 - t) * 6;
            return p;
        }

        static PropertyKey AppIdKey = new PropertyKey { Format = new Guid("9F4C2855-9F79-4B39-A8D0-E1D42DE1D5F3"), Id = 5 };

        static string GetString(IPropertyStore store, PropertyKey key)
        {
            PropVariant value;
            store.GetValue(ref key, out value);
            string text = value.Type == 31 ? Marshal.PtrToStringUni(value.Pointer) : null; // VT_LPWSTR
            PropVariantClear(ref value);
            return text;
        }

        static void SetString(IPropertyStore store, PropertyKey key, string text)
        {
            var value = new PropVariant { Type = 31, Pointer = Marshal.StringToCoTaskMemUni(text) };
            try { Marshal.ThrowExceptionForHR(store.SetValue(ref key, ref value)); }
            finally { PropVariantClear(ref value); }
        }

        const uint WM_GETICON = 0x7F, WM_SETICON = 0x80, SMTO_ABORTIFHUNG = 2;
        const int ICON_SMALL = 0, ICON_BIG = 1;

        [StructLayout(LayoutKind.Sequential, Pack = 4)]
        struct PropertyKey { public Guid Format; public uint Id; }

        [StructLayout(LayoutKind.Sequential)]
        struct PropVariant { public ushort Type; public ushort Reserved1, Reserved2, Reserved3; public IntPtr Pointer; public IntPtr Pointer2; }

        [ComImport, Guid("886D8EEB-8CF2-4446-8D02-CDBA1DBDCF99"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
        interface IPropertyStore
        {
            [PreserveSig] int GetCount(out uint count);
            [PreserveSig] int GetAt(uint index, out PropertyKey key);
            [PreserveSig] int GetValue(ref PropertyKey key, out PropVariant value);
            [PreserveSig] int SetValue(ref PropertyKey key, ref PropVariant value);
            [PreserveSig] int Commit();
        }

        [ComImport, Guid("0000010b-0000-0000-C000-000000000046"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
        interface IPersistFile
        {
            void GetClassID(out Guid id);
            [PreserveSig] int IsDirty();
            void Load([MarshalAs(UnmanagedType.LPWStr)] string path, uint mode);
            void Save([MarshalAs(UnmanagedType.LPWStr)] string path, bool remember);
            void SaveCompleted([MarshalAs(UnmanagedType.LPWStr)] string path);
            void GetCurFile([MarshalAs(UnmanagedType.LPWStr)] out string path);
        }

        delegate bool EnumWindowsProc(IntPtr window, IntPtr param);
        [DllImport("user32.dll")] static extern bool EnumWindows(EnumWindowsProc callback, IntPtr param);
        [DllImport("user32.dll")] static extern bool IsWindowVisible(IntPtr window);
        [DllImport("user32.dll")] static extern int GetWindowTextLength(IntPtr window);
        [DllImport("user32.dll")] static extern uint GetWindowThreadProcessId(IntPtr window, out uint pid);
        [DllImport("user32.dll")] static extern IntPtr SendMessageTimeout(IntPtr window, uint message, IntPtr wParam, IntPtr lParam, uint flags, uint timeout, out IntPtr result);
        [DllImport("shell32.dll")] static extern int SHGetPropertyStoreForWindow(IntPtr window, ref Guid iid, [MarshalAs(UnmanagedType.Interface)] out IPropertyStore store);
        [DllImport("ole32.dll")] static extern int PropVariantClear(ref PropVariant value);
    }
}
