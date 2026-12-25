#Requires -Version 5.1
# Claude Code hook (Notification, Stop). A click on Claude's own toast opens the normal window, so extra accounts get ours:
# own name and icon, and a click that opens that account. Reads the hook's JSON from stdin.
param(
    [string]$RegistryRoot = 'HKCU:\Software\Classes',
    [switch]$DryRun # print the toast instead of showing it (test)
)
$ErrorActionPreference = 'Stop'
try {
    $exe = "$env:CLAUDE_CODE_EXECPATH"
    if ($env:CLAUDE_CODE_ENTRYPOINT -ne 'claude-desktop' -or -not $exe) { exit 0 }
    # Each extra profile runs its own claude.exe from <profile>\claude-code\; the normal account matches nothing and keeps Claude's toasts.
    $account = Get-ChildItem -Path "$RegistryRoot\AppUserModelId" -ErrorAction SilentlyContinue |
        Where-Object { $_.PSChildName -like 'MultiClaude.*' } |
        ForEach-Object { Get-ItemProperty -LiteralPath $_.PSPath } |
        Where-Object { $_.ProfileDir -and $exe.IndexOf("\$(Split-Path $_.ProfileDir -Leaf)\claude-code\", [StringComparison]::OrdinalIgnoreCase) -ge 0 } |
        Select-Object -First 1
    if (-not $account) { exit 0 }

    $reader = New-Object IO.StreamReader ([Console]::OpenStandardInput()), ([Text.Encoding]::UTF8)
    $hook = $reader.ReadToEnd() | ConvertFrom-Json
    $turkish = (Get-UICulture).TwoLetterISOLanguageName -eq 'tr' -or (Get-Culture).TwoLetterISOLanguageName -eq 'tr'
    $body = "$($hook.message)"
    if ($hook.hook_event_name -eq 'Stop') { $body = if ($turkish) { 'İş bitti' } else { 'Finished' } }
    $project = if ($hook.cwd) { Split-Path "$($hook.cwd)" -Leaf }

    # Stay quiet while the user is already looking at this account's window.
    if (-not $DryRun) {
        Add-Type -Namespace MultiClaude -Name Focus -MemberDefinition '[DllImport("user32.dll")] public static extern IntPtr GetForegroundWindow(); [DllImport("user32.dll")] public static extern uint GetWindowThreadProcessId(IntPtr window, out uint pid);'
        $front = [uint32]0
        [void][MultiClaude.Focus]::GetWindowThreadProcessId([MultiClaude.Focus]::GetForegroundWindow(), [ref]$front)
        $line = (Get-CimInstance Win32_Process -Filter "ProcessId = $front").CommandLine
        if ($line -and $line.IndexOf("--user-data-dir=`"$($account.ProfileDir)`"", [StringComparison]::OrdinalIgnoreCase) -ge 0) { exit 0 }
    }

    $xml = New-Object Xml.XmlDocument
    $xml.LoadXml('<toast activationType="protocol"><visual><binding template="ToastGeneric"><text/><text/></binding></visual></toast>')
    $xml.DocumentElement.SetAttribute('launch', "$($account.Protocol):")
    $texts = $xml.GetElementsByTagName('text')
    $texts.Item(0).InnerText = (@($account.DisplayName, $project) | Where-Object { $_ }) -join ' · '
    $texts.Item(1).InnerText = $body
    if ($DryRun) { return $xml.OuterXml }

    [void][Windows.UI.Notifications.ToastNotificationManager, Windows.UI.Notifications, ContentType = WindowsRuntime]
    [void][Windows.Data.Xml.Dom.XmlDocument, Windows.Data.Xml.Dom, ContentType = WindowsRuntime]
    $document = New-Object Windows.Data.Xml.Dom.XmlDocument
    $document.LoadXml($xml.OuterXml)
    $toast = New-Object Windows.UI.Notifications.ToastNotification $document
    [Windows.UI.Notifications.ToastNotificationManager]::CreateToastNotifier($account.PSChildName).Show($toast)
} catch {
    # A missed notification must never disturb the Claude session.
    Write-Warning "multi-claude-desktop notify: $_"
}
exit 0
