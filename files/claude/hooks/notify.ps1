# Claude Code hook: Windows notification + sound when Claude finishes or needs you.
# Quiet while a terminal/editor window is focused (you're already looking).
# Set CLAUDE_NOTIFY_ALWAYS=1 to always notify.
# Runs under Windows PowerShell 5.1 (it has the WinRT toast APIs built in).
param([ValidateSet('done', 'attention')][string]$Kind = 'done')

$ErrorActionPreference = 'SilentlyContinue'
[Console]::InputEncoding = [Text.Encoding]::UTF8
$data = $null
try { $data = [Console]::In.ReadToEnd() | ConvertFrom-Json } catch {}

if ($env:CLAUDE_NOTIFY_ALWAYS -ne '1') {
    Add-Type -Namespace Win32 -Name Fg -MemberDefinition @'
[DllImport("user32.dll")] public static extern IntPtr GetForegroundWindow();
[DllImport("user32.dll")] public static extern uint GetWindowThreadProcessId(IntPtr hWnd, out uint pid);
'@
    $fgPid = [uint32]0
    [void][Win32.Fg]::GetWindowThreadProcessId([Win32.Fg]::GetForegroundWindow(), [ref]$fgPid)
    $fg = (Get-Process -Id $fgPid).ProcessName
    if ($fg -in 'WindowsTerminal', 'OpenConsole', 'Code', 'Cursor', 'idea64', 'pwsh', 'powershell', 'cmd', 'claude') { exit 0 }
}

# Register a "Claude Code" sender once (name + icon shown on the notification).
$appId = 'ClaudeCode.Notify'
$key = "HKCU:\Software\Classes\AppUserModelId\$appId"
$icon = Join-Path $PSScriptRoot 'claude.png'
if (-not (Test-Path $icon)) {
    Add-Type -AssemblyName System.Drawing
    $exe = Join-Path $HOME '.local\bin\claude.exe'
    if (-not (Test-Path $exe)) { $exe = (Get-Command claude -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1).Source }
    if ($exe -and (Test-Path $exe)) { [System.Drawing.Icon]::ExtractAssociatedIcon($exe).ToBitmap().Save($icon, [System.Drawing.Imaging.ImageFormat]::Png) }
}
if (-not (Test-Path $key)) {
    New-Item -Path $key -Force | Out-Null
    New-ItemProperty -Path $key -Name DisplayName -Value 'Claude Code' -PropertyType String -Force | Out-Null
    if (Test-Path $icon) { New-ItemProperty -Path $key -Name IconUri -Value $icon -PropertyType String -Force | Out-Null }
}

$project = if ($data.cwd) { Split-Path $data.cwd -Leaf } else { 'Claude Code' }
if ($Kind -eq 'attention') {
    $title = "Claude needs you in $project"
    $body = if ($data.message) { $data.message } else { 'Waiting for your input' }
    $sound = 'ms-winsoundevent:Notification.Reminder'
} else {
    $title = "Claude finished in $project"
    $body = "$($data.last_assistant_message)" -replace '[`*#>_]', '' -replace '\s+', ' '
    $body = $body.Trim()
    if (-not $body) { $body = 'Done' }
    if ($body.Length -gt 160) { $body = $body.Substring(0, 157) + '...' }
    $sound = 'ms-winsoundevent:Notification.Default'
}

$esc = { param($s) [Security.SecurityElement]::Escape([string]$s) }
$xml = @"
<toast>
  <visual><binding template="ToastGeneric"><text>$(& $esc $title)</text><text>$(& $esc $body)</text></binding></visual>
  <audio src="$sound"/>
</toast>
"@

[Windows.UI.Notifications.ToastNotificationManager, Windows.UI.Notifications, ContentType = WindowsRuntime] | Out-Null
[Windows.Data.Xml.Dom.XmlDocument, Windows.Data.Xml.Dom.XmlDocument, ContentType = WindowsRuntime] | Out-Null
$doc = New-Object Windows.Data.Xml.Dom.XmlDocument
$doc.LoadXml($xml)
[Windows.UI.Notifications.ToastNotificationManager]::CreateToastNotifier($appId).Show([Windows.UI.Notifications.ToastNotification]::new($doc))
