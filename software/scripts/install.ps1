#Requires -Version 5.1
# Opens several Claude accounts side by side: one shortcut (and one terminal command) per account.
# Without -Name it shows a window. The first name is the account already open in Claude; it may be empty.
param(
    [AllowEmptyString()][string[]]$Name,
    # Icon colour per name (#RRGGBB), same order as -Name. Missing or empty entries take the next palette colour.
    [AllowEmptyString()][string[]]$Color,
    [switch]$NoCli,
    # No own notifications for the Code tab of the new accounts (and no hook in the Claude Code settings).
    [switch]$NoNotify,
    [string]$RegistryRoot = 'HKCU:\Software\Classes',
    [string]$ClaudeSettings = "$HOME\.claude\settings.json",
    [string[]]$ShortcutDir = @([Environment]::GetFolderPath('Desktop'), [Environment]::GetFolderPath('Programs')),
    [string]$BinDir = "$env:LOCALAPPDATA\Microsoft\WindowsApps",
    [string]$DataDir = "$env:LOCALAPPDATA\multi-claude-desktop"
)
$ErrorActionPreference = 'Stop'
$gui = -not $PSBoundParameters.ContainsKey('Name')
$title = 'multi-claude-desktop'
$marker = 'rem multi-claude-desktop'
# New accounts get these in turn; the account already open keeps Claude's own colour.
$palette = '#3B82F6', '#22C55E', '#A855F7', '#EC4899', '#14B8A6', '#EAB308'

$text = @{
    Intro     = 'Name your accounts. Anything works: a code (work), a user name or a nickname.'
    First     = 'Account already open in Claude (optional):'
    Other     = 'New account:'
    More      = 'One more (optional):'
    Cli       = 'Also add terminal commands for Claude Code (claude-work ...)'
    Install   = 'Install'
    Notify    = 'Code tab notifications per account (adds a hook to Claude Code settings)'
    NotifyFailed = 'Notifications were not set up:'
    NotifyOff = "Turn off Claude's own notifications in each new account's window, or you get two."
    Color     = 'Icon colour'
    BadColor  = 'Colour must look like #3B82F6:'
    NoCompiler = 'The C# compiler of .NET Framework 4 was not found; it is part of Windows 10 and 11.'
    NoClaude  = "The current (MSIX) version of Claude Desktop was not found; the older .exe version does not work with this. Install it from https://claude.com/download, open it once, then run this again."
    NoName    = 'Enter a name for at least one new account.'
    BadName   = 'This name cannot be used (too long, or contains < > : " / \ | ? *):'
    SameName  = 'These names are too similar, pick another one:'
    Reserved  = 'This name is reserved, pick another one:'
    Created   = 'Created:'
    Skipped   = 'Already there, left unchanged:'
    OpenNow   = "Open the new accounts now and sign in?`n`nChoose to continue with e-mail and type the code. Browser sign-in (Google, SSO) may return to the other Claude window."
}
if ((Get-UICulture).TwoLetterISOLanguageName -eq 'tr' -or (Get-Culture).TwoLetterISOLanguageName -eq 'tr') {
    $text = @{
        Intro     = 'Hesaplarına isim ver. İstediğin olur: kod (work), kullanıcı adı veya hitap ismi.'
        First     = 'Claude''da zaten açık olan hesap (isteğe bağlı):'
        Other     = 'Yeni hesap:'
        More      = 'Bir tane daha (isteğe bağlı):'
        Cli       = 'Claude Code için terminal komutları da ekle (claude-work ...)'
        Install   = 'Kur'
        Notify    = 'Hesaba özel Code bildirimi (Claude Code ayarlarına kanca ekler)'
        NotifyFailed = 'Bildirimler kurulamadı:'
        NotifyOff = "Her yeni hesabın penceresinde Claude'un kendi bildirimlerini kapat, yoksa çift gelir."
        Color     = 'Simge rengi'
        BadColor  = 'Renk #3B82F6 biçiminde olmalı:'
        NoCompiler = '.NET Framework 4 C# derleyicisi bulunamadı; Windows 10 ve 11 ile gelir.'
        NoClaude  = "Claude Desktop'ın güncel (MSIX) sürümü bulunamadı; eski .exe sürümü bununla çalışmaz. https://claude.com/download adresinden kur, bir kez aç, sonra bunu tekrar çalıştır."
        NoName    = 'En az bir yeni hesap için isim yaz.'
        BadName   = 'Bu isim kullanılamaz (çok uzun ya da < > : " / \ | ? * içeriyor):'
        SameName  = 'Bu isimler birbirine çok benziyor, başka bir isim seç:'
        Reserved  = 'Bu isim ayrılmış, başka bir isim seç:'
        Created   = 'Oluşturuldu:'
        Skipped   = 'Zaten vardı, dokunulmadı:'
        OpenNow   = "Yeni hesapları şimdi açıp giriş yapmak ister misin?`n`nE-posta ile devam et ve gelen kodu yaz. Tarayıcıyla giriş (Google, SSO) öteki Claude penceresine dönebilir."
    }
}

# "İş Hesabı" -> "is-hesabi": used in folder and command names.
function ConvertTo-Slug([string]$Value, [int]$Index) {
    $plain = $Value.Replace([string][char]0x131, 'i').Normalize([Text.NormalizationForm]::FormD) -replace '\p{Mn}', ''
    $slug = ($plain.ToLowerInvariant() -replace '[^a-z0-9]+', '-').Trim('-')
    if ($slug) { $slug } else { "account-$Index" }
}

# Returns one object per account, or throws a message the user can act on.
function Get-Account([string[]]$Names, [string[]]$Colors) {
    $accounts = @()
    $next = 0
    for ($i = 0; $i -lt $Names.Count; $i++) {
        $label = "$($Names[$i])".Trim()
        if (-not $label) { continue }
        if ($label.Length -gt 40 -or $label.IndexOfAny([IO.Path]::GetInvalidFileNameChars()) -ge 0) { throw "$($text.BadName) $label" }
        $slug = ConvertTo-Slug $label ($i + 1)
        if ($accounts | Where-Object { $_.Slug -eq $slug }) { throw "$($text.SameName) $label" }
        # claude-desktop.exe and friends live in the same folder and would win over our .cmd.
        if (Test-Path -LiteralPath "$env:LOCALAPPDATA\Microsoft\WindowsApps\claude-$slug.exe") { throw "$($text.Reserved) $label" }
        $color = $null
        if ($i -gt 0) {
            $color = "$(if ($i -lt $Colors.Count) { $Colors[$i] })".Trim()
            if (-not $color) { $color = $palette[$next % $palette.Count] }
            if ($color -notmatch '^#[0-9A-Fa-f]{6}$') { throw "$($text.BadColor) $color" }
            $next++
        }
        $accounts += [pscustomobject]@{ Label = $label; Slug = $slug; IsNew = ($i -gt 0); Color = $color }
    }
    if (-not ($accounts | Where-Object { $_.IsNew })) { throw $text.NoName }
    $accounts
}

# The window stamping and icon tinting live in launcher.cs; Windows ships the C# compiler that builds it.
function Install-Launcher([string]$Path) {
    $source = Join-Path $PSScriptRoot 'launcher.cs'
    if (-not (Test-Path -LiteralPath $Path) -or (Get-Item -LiteralPath $source).LastWriteTime -gt (Get-Item -LiteralPath $Path).LastWriteTime) {
        $csc = Join-Path $env:WINDIR 'Microsoft.NET\Framework64\v4.0.30319\csc.exe'
        if (-not (Test-Path -LiteralPath $csc)) { $csc = Join-Path $env:WINDIR 'Microsoft.NET\Framework\v4.0.30319\csc.exe' }
        if (-not (Test-Path -LiteralPath $csc)) { throw $text.NoCompiler }
        $new = "$Path.new"
        $log = & $csc -nologo -target:winexe "-out:$new" -r:System.Management.dll -r:System.Drawing.dll $source
        if ($LASTEXITCODE -ne 0) { throw "launcher.cs: $log" }
        # A running launcher keeps its file open; the old one then stays until the next install.
        try { Move-Item -LiteralPath $new -Destination $Path -Force } catch { Remove-Item -LiteralPath $new; Write-Warning "launcher: $_" }
    }
    # Loaded from bytes so the file is not locked and a later install can replace it.
    if (-not ('MultiClaude.Launcher' -as [type])) { [void][Reflection.Assembly]::Load([IO.File]::ReadAllBytes($Path)) }
}

# The icon comes from the installed app and is kept outside its versioned folder, so updates do not break it.
# Returns one PNG per size in $IconSizes.
$IconSizes = 16, 24, 32, 48, 256
function Get-ClaudeIconImage {
    Add-Type -AssemblyName System.Drawing
    if (-not ('MultiClaude.Native' -as [type])) {
        Add-Type -Namespace MultiClaude -Name Native -MemberDefinition '[DllImport("user32.dll", CharSet = CharSet.Unicode)] public static extern uint PrivateExtractIcons(string file, int index, int cx, int cy, IntPtr[] icons, uint[] ids, uint count, uint flags);'
    }
    $exe = Join-Path (Get-AppxPackage -Name Claude | Select-Object -First 1).InstallLocation 'app\Claude.exe'
    foreach ($size in $IconSizes) {
        $handles = New-Object IntPtr[] 1
        $ids = New-Object uint32[] 1
        [void][MultiClaude.Native]::PrivateExtractIcons($exe, 0, $size, $size, $handles, $ids, 1, 0)
        $png = New-Object IO.MemoryStream
        [Drawing.Icon]::FromHandle($handles[0]).ToBitmap().Save($png, [Drawing.Imaging.ImageFormat]::Png)
        , $png.ToArray()
    }
}

function Write-Icon($Images, [string]$Path) {
    $sizes = $IconSizes
    $stream = New-Object IO.MemoryStream
    $writer = New-Object IO.BinaryWriter $stream
    foreach ($value in 0, 1, $sizes.Count) { $writer.Write([uint16]$value) }
    $offset = 6 + 16 * $sizes.Count
    for ($i = 0; $i -lt $sizes.Count; $i++) {
        $side = [byte]($sizes[$i] % 256) # 0 means 256 in the ICO format
        foreach ($value in $side, $side, 0, 0) { $writer.Write([byte]$value) }
        foreach ($value in 1, 32) { $writer.Write([uint16]$value) }
        $writer.Write([uint32]$images[$i].Length)
        $writer.Write([uint32]$offset)
        $offset += $images[$i].Length
    }
    foreach ($image in $images) { $writer.Write([byte[]]$image) }
    [IO.File]::WriteAllBytes($Path, $stream.ToArray())
}

# A toast identity (name, icon) and a link that opens the account when the toast is clicked.
function Register-Notification($Account, [string]$Id, [string]$ProfileDir, [string]$Icon, [string]$Launcher) {
    $app = "$RegistryRoot\AppUserModelId\$Id"
    $protocol = "multiclaude-$($Account.Slug)"
    $key = "$RegistryRoot\$protocol"
    New-Item -Path $app, "$key\shell\open\command" -Force | Out-Null
    Set-ItemProperty -LiteralPath $app -Name DisplayName -Value "Claude ($($Account.Label))"
    if (Test-Path -LiteralPath $Icon) { Set-ItemProperty -LiteralPath $app -Name IconUri -Value $Icon }
    Set-ItemProperty -LiteralPath $app -Name ProfileDir -Value $ProfileDir
    Set-ItemProperty -LiteralPath $app -Name Protocol -Value $protocol
    Set-ItemProperty -LiteralPath $key -Name '(default)' -Value "URL:$protocol"
    Set-ItemProperty -LiteralPath $key -Name 'URL Protocol' -Value ''
    # No %1: nothing from the link reaches the command line.
    Set-ItemProperty -LiteralPath "$key\shell\open\command" -Name '(default)' -Value "`"$Launcher`" $Id `"$ProfileDir`" `"$Icon`""
}

# Adds notify.ps1 to the Notification and Stop hooks, keeping everything already in the settings.
function Add-NotifyHook([string]$Script) {
    $command = "powershell -NoProfile -ExecutionPolicy Bypass -File `"$($Script.Replace('\', '/'))`""
    $json = if (Test-Path -LiteralPath $ClaudeSettings) { Get-Content -LiteralPath $ClaudeSettings -Raw -Encoding UTF8 }
    # Throws on a file that is not valid JSON, so it is never overwritten.
    $settings = if ("$json".Trim()) { $json | ConvertFrom-Json } else { [pscustomobject]@{} }
    if (-not $settings.hooks) { $settings | Add-Member -NotePropertyName hooks -NotePropertyValue ([pscustomobject]@{}) -Force }
    $changed = $false
    foreach ($name in 'Notification', 'Stop') {
        $entries = @($settings.hooks.$name | Where-Object { $_ })
        if ($entries | ForEach-Object { $_.hooks } | Where-Object { $_.command -eq $command }) { continue }
        $entry = [pscustomobject]@{ hooks = @([pscustomobject]@{ type = 'command'; command = $command; async = $true }) }
        $settings.hooks | Add-Member -NotePropertyName $name -NotePropertyValue @($entries + $entry) -Force
        $changed = $true
    }
    if (-not $changed) { return }
    New-Item -ItemType Directory -Force -Path (Split-Path $ClaudeSettings) | Out-Null
    $backup = "$ClaudeSettings.before-multi-claude"
    if ($json -and -not (Test-Path -LiteralPath $backup)) { Copy-Item -LiteralPath $ClaudeSettings -Destination $backup }
    [IO.File]::WriteAllText($ClaudeSettings, ($settings | ConvertTo-Json -Depth 100))
}

function Install-Account($Accounts, [bool]$Cli, [bool]$Notify) {
    # The alias stays the same across Claude updates; the WindowsApps package path does not.
    $alias = "$env:LOCALAPPDATA\Microsoft\WindowsApps\claude-desktop.exe"
    if (-not (Test-Path -LiteralPath $alias)) { throw $text.NoClaude }

    New-Item -ItemType Directory -Force -Path $DataDir | Out-Null
    $launcher = Join-Path $DataDir 'claude-launcher.exe'
    Install-Launcher $launcher
    $images = $null
    # Without an icon the shortcuts still work, so a failure here must not stop the setup.
    try { $images = @(Get-ClaudeIconImage) } catch { Write-Warning "icon: $_" }

    $created = @(); $skipped = @(); $notified = $false; $notifyError = $null
    $shell = New-Object -ComObject WScript.Shell
    foreach ($account in $Accounts) {
        $icon = Join-Path $DataDir 'claude.ico'
        if ($account.IsNew) { $icon = Join-Path $DataDir "claude-$($account.Slug).ico" }
        # An existing icon is kept: its shortcut may already use it.
        if ($images -and -not (Test-Path -LiteralPath $icon)) {
            $pngs = $images
            if ($account.IsNew) { $rgb = [Convert]::ToInt32($account.Color.Substring(1), 16); $pngs = foreach ($png in $images) { , [MultiClaude.Launcher]::Tint($png, $rgb) } }
            Write-Icon $pngs $icon
        }
        $id = "MultiClaude.$($account.Slug)"
        $profileDir = "$env:APPDATA\Claude-profile-$($account.Slug)"
        foreach ($dir in $ShortcutDir) {
            $final = Join-Path $dir "Claude ($($account.Label)).lnk"
            if (Test-Path -LiteralPath $final) { $skipped += $final; continue }
            # WScript.Shell can mangle non-ANSI file names, so save as ASCII and rename.
            $temp = Join-Path $dir "multi-claude-$($account.Slug)-tmp.lnk"
            $link = $shell.CreateShortcut($temp)
            $link.TargetPath = $alias
            # New accounts go through the launcher, which gives their windows their own taskbar button and icon.
            if ($account.IsNew) { $link.TargetPath = $launcher; $link.Arguments = "$id `"$profileDir`" `"$icon`"" }
            if (Test-Path -LiteralPath $icon) { $link.IconLocation = "$icon,0" }
            $link.WorkingDirectory = $HOME
            $link.Save()
            if ($account.IsNew) { [MultiClaude.Launcher]::SetShortcutId($temp, $id) }
            Rename-Item -LiteralPath $temp -NewName (Split-Path $final -Leaf)
            $created += $final
        }
        if ($Notify -and $account.IsNew) {
            # An existing shortcut may use another profile folder or icon (set up by hand, or renamed): follow it.
            $target = $profileDir; $targetIcon = $icon
            $existing = Join-Path $ShortcutDir[0] "Claude ($($account.Label)).lnk"
            if (Test-Path -LiteralPath $existing) {
                $copy = Join-Path $DataDir 'read-tmp.lnk'
                Copy-Item -LiteralPath $existing -Destination $copy -Force
                $arguments = $shell.CreateShortcut($copy).Arguments
                Remove-Item -LiteralPath $copy
                if ($arguments -match '^\S+ "([^"]+)" "([^"]+)"$') { $target = $Matches[1]; $targetIcon = $Matches[2] }
                elseif ($arguments -match '--user-data-dir="([^"]+)"') { $target = $Matches[1] }
            }
            try { Register-Notification $account $id $target $targetIcon $launcher; $notified = $true }
            catch { $notifyError = "$_" }
        }
        if ($Cli) {
            $command = Join-Path $BinDir "claude-$($account.Slug).cmd"
            if (Test-Path -LiteralPath $command) { $skipped += $command; continue }
            $lines = @('@echo off', $marker, 'setlocal')
            if ($account.IsNew) { $lines += "set `"CLAUDE_CONFIG_DIR=%USERPROFILE%\.claude-$($account.Slug)`"" }
            $lines += 'call claude %*'
            Set-Content -LiteralPath $command -Value $lines -Encoding Ascii
            $created += $command
        }
    }
    if ($notified) {
        try {
            $script = Join-Path $DataDir 'notify.ps1'
            Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'notify.ps1') -Destination $script -Force
            Add-NotifyHook $script
        } catch { $notifyError = "$_"; $notified = $false }
    }
    if ($notifyError) { Write-Warning "notifications: $notifyError" }
    [pscustomobject]@{ Created = $created; Skipped = $skipped; Notified = $notified; NotifyError = $notifyError }
}

if (-not $gui) { return Install-Account (Get-Account $Name $Color) (-not $NoCli) (-not $NoNotify) }

Add-Type -AssemblyName System.Windows.Forms, System.Drawing
[Windows.Forms.Application]::EnableVisualStyles()
$form = New-Object Windows.Forms.Form -Property @{
    Text = $title; AutoScaleMode = 'Font'; Font = (New-Object Drawing.Font 'Segoe UI', 10); ClientSize = (New-Object Drawing.Size 460, 398)
    FormBorderStyle = 'FixedDialog'; MaximizeBox = $false; StartPosition = 'CenterScreen'
}
$form.Controls.Add((New-Object Windows.Forms.Label -Property @{ Text = $text.Intro; Left = 16; Top = 14; Width = 428; Height = 44 }))
$top = 62
$row = 0
$swatches = @()
$boxes = foreach ($caption in $text.First, $text.Other, $text.More, $text.More) {
    # The label comes right before its box, so screen readers announce it as the box name.
    $form.Controls.Add((New-Object Windows.Forms.Label -Property @{ Text = $caption; Left = 16; Top = $top; Width = 428; Height = 20 }))
    $box = New-Object Windows.Forms.TextBox -Property @{ Left = 16; Top = $top + 21; Width = 428; MaxLength = 40 }
    $form.Controls.Add($box)
    # The account already open keeps Claude's own icon; new ones get a colour button.
    if ($row -gt 0) {
        $box.Width = 380
        $swatch = New-Object Windows.Forms.Button -Property @{
            Left = 404; Top = $top + 20; Width = 40; Height = $box.Height + 2; FlatStyle = 'Flat'
            BackColor = [Drawing.ColorTranslator]::FromHtml($palette[$row - 1]); AccessibleName = "$($text.Color): $caption"
        }
        $swatch.Add_Click({
            $dialog = New-Object Windows.Forms.ColorDialog -Property @{ Color = $this.BackColor; FullOpen = $true }
            if ($dialog.ShowDialog($form) -eq 'OK') { $this.BackColor = $dialog.Color }
        })
        $form.Controls.Add($swatch)
        $swatches += $swatch
    }
    $box
    $top += 57
    $row++
}
$cliBox = New-Object Windows.Forms.CheckBox -Property @{ Text = $text.Cli; Left = 16; Top = $top; Width = 428; Height = 24; Checked = [bool](Get-Command claude -ErrorAction SilentlyContinue) }
$notifyBox = New-Object Windows.Forms.CheckBox -Property @{ Text = $text.Notify; Left = 16; Top = $top + 28; Width = 428; Height = 24; Checked = $true }
$button = New-Object Windows.Forms.Button -Property @{ Text = $text.Install; Left = 324; Top = $top + 60; Width = 120; Height = 34 }
$form.Controls.AddRange(@($cliBox, $notifyBox, $button))
$form.AcceptButton = $button
$form.Add_Shown({ $boxes[1].Select() })
$button.Add_Click({
    try {
        $colors = @('') + @($swatches | ForEach-Object { '#{0:X2}{1:X2}{2:X2}' -f $_.BackColor.R, $_.BackColor.G, $_.BackColor.B })
        $accounts = @(Get-Account ($boxes | ForEach-Object { $_.Text }) $colors)
        $result = Install-Account $accounts $cliBox.Checked $notifyBox.Checked
        $message = ''
        if ($result.Created) { $message += "$($text.Created)`n" + (($result.Created | Split-Path -Leaf | Select-Object -Unique) -join "`n") + "`n`n" }
        if ($result.Skipped) { $message += "$($text.Skipped)`n" + (($result.Skipped | Split-Path -Leaf | Select-Object -Unique) -join "`n") + "`n`n" }
        if ($result.Notified) { $message += "$($text.NotifyOff)`n`n" }
        if ($result.NotifyError) { $message += "$($text.NotifyFailed) $($result.NotifyError)`n`n" }
        if ([Windows.Forms.MessageBox]::Show($form, $message + $text.OpenNow, $title, 'YesNo', 'Information') -eq 'Yes') {
            foreach ($account in $accounts | Where-Object { $_.IsNew }) { Invoke-Item -LiteralPath (Join-Path $ShortcutDir[0] "Claude ($($account.Label)).lnk") }
        }
        $form.Close()
    } catch {
        [void][Windows.Forms.MessageBox]::Show($form, $_.Exception.Message, $title, 'OK', 'Warning')
    }
})
[void]$form.ShowDialog()
