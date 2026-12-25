#Requires -Version 5.1
# Self-check: installs into a temp folder and reads the result back. Does not start Claude or touch real shortcuts.
$ErrorActionPreference = 'Stop'
$root = Join-Path ([IO.Path]::GetTempPath()) "multi-claude-test-$PID"
$links = Join-Path $root 'links'; $bin = Join-Path $root 'bin'
New-Item -ItemType Directory -Path $links, $bin | Out-Null
$install = "$PSScriptRoot\..\scripts\install.ps1"
$registry = "HKCU:\Software\multi-claude-test-$PID"
$settings = Join-Path $root 'settings.json'
$common = @{ ShortcutDir = $links; BinDir = $bin; DataDir = (Join-Path $root 'data'); RegistryRoot = $registry; ClaudeSettings = $settings }
# What the user already had in the settings must survive.
Set-Content -LiteralPath $settings -Encoding UTF8 -Value '{"model":"x","hooks":{"Stop":[{"hooks":[{"type":"command","command":"mine"}]}]}}'
function Assert($Condition, [string]$Message) { if (-not $Condition) { throw $Message } }
function Assert-Fails([string[]]$Names, [string[]]$Colors) {
    $failed = $false
    try { & $install -Name $Names -Color $Colors @common | Out-Null } catch { $failed = $true }
    Assert $failed "should be refused: $($Names -join ', ')"
}
function Read-Link([string]$Label) {
    $ascii = Join-Path $root 'read.lnk'
    Copy-Item -LiteralPath (Join-Path $links "Claude ($Label).lnk") -Destination $ascii -Force
    (New-Object -ComObject WScript.Shell).CreateShortcut($ascii)
}
try {
    Assert-Fails @('', '')                 # no new account
    Assert-Fails @('Me', 'a/b')            # not a valid file name
    Assert-Fails @('Me', 'work', 'Work!')  # same folder name
    Assert-Fails @('Me', 'desktop')        # claude-desktop.exe exists
    Assert-Fails @('Me', 'work') @('', 'blue')  # not a #RRGGBB colour
    Assert (-not (Get-ChildItem -LiteralPath $links, $bin)) 'a refused name left files behind'

    $result = & $install -Name @('Me', 'İş Hesabı', '', 'ışık') -Color @('', '', '', '#EC4899') @common
    Assert ($result.Created.Count -eq 6) "expected 6 files, got $($result.Created.Count)"
    $me = Read-Link 'Me'
    Assert ($me.TargetPath -like '*\WindowsApps\claude-desktop.exe' -and $me.Arguments -eq '') 'the first account must open Claude directly with its normal profile'
    Assert (-not [MultiClaude.Launcher]::GetShortcutId((Join-Path $root 'read.lnk'))) 'the first account must keep Claude''s own taskbar button'
    $work = Read-Link 'İş Hesabı'
    $data = $common.DataDir
    Assert ($work.TargetPath -eq (Join-Path $data 'claude-launcher.exe')) "wrong target: $($work.TargetPath)"
    Assert ($work.Arguments -eq "MultiClaude.is-hesabi `"$env:APPDATA\Claude-profile-is-hesabi`" `"$data\claude-is-hesabi.ico`"") "wrong arguments: $($work.Arguments)"
    Assert ([MultiClaude.Launcher]::GetShortcutId((Join-Path $root 'read.lnk')) -eq 'MultiClaude.is-hesabi') 'shortcut AppUserModelID missing'
    Assert (Test-Path -LiteralPath (Join-Path $bin 'claude-isik.cmd')) 'wrong command name for Turkish letters'

    # Tinted icons: the most saturated pixel must carry the chosen hue (palette blue by default, pink as asked).
    function Get-Hue([string]$Path) {
        # Drawing.Icon cannot decode PNG frames, so read the 48 px frame straight from the ICO directory.
        $file = [IO.File]::ReadAllBytes($Path)
        $entry = 6; while ($file[$entry] -ne 48) { $entry += 16 }
        $png = New-Object IO.MemoryStream (, $file[[BitConverter]::ToUInt32($file, $entry + 12)..($file.Length - 1)])
        $bitmap = New-Object Drawing.Bitmap $png
        $best = $null
        for ($x = 0; $x -lt $bitmap.Width; $x++) { for ($y = 0; $y -lt $bitmap.Height; $y++) {
            $pixel = $bitmap.GetPixel($x, $y)
            if ($pixel.A -gt 200 -and (-not $best -or $pixel.GetSaturation() -gt $best.GetSaturation())) { $best = $pixel }
        } }
        $best.GetHue()
    }
    Assert ((Get-Item -LiteralPath (Join-Path $data 'claude.ico')).Length -gt 1KB) 'icon was not exported'
    foreach ($case in @(@('claude-is-hesabi.ico', '#3B82F6'), @('claude-isik.ico', '#EC4899'))) {
        $want = [Drawing.ColorTranslator]::FromHtml($case[1]).GetHue()
        $got = Get-Hue (Join-Path $data $case[0])
        Assert ([Math]::Abs($got - $want) -lt 15) "$($case[0]): hue $got, expected $want"
    }
    Assert ([Math]::Abs((Get-Hue (Join-Path $data 'claude.ico')) - $want) -gt 30) 'the original icon must keep its colour'

    # Run the generated commands against a fake claude that prints what it received.
    Set-Content -LiteralPath (Join-Path $bin 'claude.cmd') -Encoding Ascii -Value '@echo [%CLAUDE_CONFIG_DIR%] %*', '@exit /b 7'
    $oldPath = $env:Path; $oldConfig = $env:CLAUDE_CONFIG_DIR
    try {
        $env:Path = "$bin;$env:Path"; $env:CLAUDE_CONFIG_DIR = $null
        $out = & (Join-Path $bin 'claude-is-hesabi.cmd') --resume 'two words'
        Assert ($LASTEXITCODE -eq 7) "exit code lost: $LASTEXITCODE"
        Assert ($out -eq "[$env:USERPROFILE\.claude-is-hesabi] --resume `"two words`"") "wrong command call: $out"
        $out = & (Join-Path $bin 'claude-me.cmd') -p
        Assert ($out -eq '[] -p') "the first account must use the normal config: $out"
    } finally { $env:Path = $oldPath; $env:CLAUDE_CONFIG_DIR = $oldConfig }

    $again = & $install -Name @('Me', 'İş Hesabı', '', 'ışık') @common
    Assert ($again.Created.Count -eq 0 -and $again.Skipped.Count -eq 6) 'second run must not change anything'
    $json = Get-Content -LiteralPath $settings -Raw | ConvertFrom-Json
    Assert ($json.model -eq 'x' -and $json.hooks.Stop.Count -eq 2 -and $json.hooks.Stop[0].hooks[0].command -eq 'mine') 'existing settings changed'
    Assert (@($json.hooks.Notification).Count -eq 1) 'the hook must be added exactly once'
    Assert (Test-Path -LiteralPath "$settings.before-multi-claude") 'no backup of the settings'
    Assert (-not (Test-Path "$registry\AppUserModelId\MultiClaude.me")) 'the first account must keep Claude''s own notifications'
    $open = (Get-ItemProperty -LiteralPath "$registry\multiclaude-is-hesabi\shell\open\command").'(default)'
    Assert ($open -eq "`"$($work.TargetPath)`" $($work.Arguments)") "wrong click command: $open"

    # The hook script: our toast for an extra account, nothing for the normal one.
    function Send-Hook([string]$Profile) {
        $env:CLAUDE_CODE_EXECPATH = "C:\x\$Profile\claude-code\1\claude.exe"
        '{"hook_event_name":"Notification","message":"Needs <you> & more","cwd":"C:\\p\\demo"}' |
            powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $data 'notify.ps1') -RegistryRoot $registry -DryRun
    }
    $oldExe = $env:CLAUDE_CODE_EXECPATH; $oldEntry = $env:CLAUDE_CODE_ENTRYPOINT
    try {
        $env:CLAUDE_CODE_ENTRYPOINT = 'claude-desktop'
        $toast = [xml](Send-Hook 'Claude-profile-is-hesabi')
        Assert ($toast.toast.launch -eq 'multiclaude-is-hesabi:') "wrong link: $($toast.toast.launch)"
        Assert ($toast.toast.visual.binding.text[1] -eq 'Needs <you> & more') 'message lost'
        Assert (-not (Send-Hook 'Claude-Data')) 'the normal account must stay silent'
    } finally { $env:CLAUDE_CODE_EXECPATH = $oldExe; $env:CLAUDE_CODE_ENTRYPOINT = $oldEntry }

    # A broken settings file is reported, never overwritten.
    Set-Content -LiteralPath $settings -Value '{ broken'
    $broken = & $install -Name @('Me', 'İş Hesabı') @common 3>$null
    Assert ($broken.NotifyError -and (Get-Content -LiteralPath $settings -Raw).Trim() -eq '{ broken') 'broken settings were touched'
    'OK'
} finally {
    Remove-Item -LiteralPath $root -Recurse -Force
    Remove-Item -LiteralPath $registry -Recurse -Force -ErrorAction SilentlyContinue
}
