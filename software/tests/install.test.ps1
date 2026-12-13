#Requires -Version 5.1
# Self-check: installs into a temp folder and reads the result back. Does not start Claude or touch real shortcuts.
$ErrorActionPreference = 'Stop'
$root = Join-Path ([IO.Path]::GetTempPath()) "multi-claude-test-$PID"
$links = Join-Path $root 'links'; $bin = Join-Path $root 'bin'
New-Item -ItemType Directory -Path $links, $bin | Out-Null
$install = "$PSScriptRoot\..\scripts\install.ps1"
$common = @{ ShortcutDir = $links; BinDir = $bin; DataDir = (Join-Path $root 'data') }
function Assert($Condition, [string]$Message) { if (-not $Condition) { throw $Message } }
function Assert-Fails([string[]]$Names) {
    $failed = $false
    try { & $install -Name $Names @common | Out-Null } catch { $failed = $true }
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
    Assert (-not (Get-ChildItem -LiteralPath $links, $bin)) 'a refused name left files behind'

    $result = & $install -Name @('Me', 'İş Hesabı', '', 'ışık') @common
    Assert ($result.Created.Count -eq 6) "expected 6 files, got $($result.Created.Count)"
    Assert ((Read-Link 'Me').Arguments -eq '') 'the first account must use the normal Claude profile'
    $work = Read-Link 'İş Hesabı'
    Assert ($work.TargetPath -like '*\WindowsApps\claude-desktop.exe') "wrong target: $($work.TargetPath)"
    Assert ($work.Arguments -eq "--user-data-dir=`"$env:APPDATA\Claude-profile-is-hesabi`"") "wrong arguments: $($work.Arguments)"
    $icon = $work.IconLocation -replace ',\d+$'
    Assert ((Get-Item -LiteralPath $icon).Length -gt 1KB) 'icon was not exported'
    Assert (Test-Path -LiteralPath (Join-Path $bin 'claude-isik.cmd')) 'wrong command name for Turkish letters'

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
    'OK'
} finally {
    Remove-Item -LiteralPath $root -Recurse -Force
}
