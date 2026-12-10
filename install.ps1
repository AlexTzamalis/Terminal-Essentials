<#
.SYNOPSIS
    Terminal Essentials: set up a new Windows PC in one command. Apps, PowerShell 7,
    Windows Terminal, CLI tools, Git and Claude Code.

.DESCRIPTION
    Shows a menu to pick what to set up, checks what is already installed (and its version),
    installs or upgrades only what is missing or too old, then writes the configs.
    Every file it changes is backed up first (*.bak-<timestamp>). Safe to run again any time.

.EXAMPLE
    irm https://raw.githubusercontent.com/AlexTzamalis/Terminal-Essentials/main/install.ps1 | iex

.EXAMPLE
    .\install.ps1 -Components Terminal,Git -Yes

.EXAMPLE
    .\install.ps1 -Apps brave,7zip,vscode -Yes

.PARAMETER Components
    Pick without the menu: PowerShell, Terminal, Git, Claude, Apps (comma separated).
.PARAMETER Apps
    Apps to install, by key from config/apps.json (comma separated). Implies the Apps component.
.PARAMETER All
    Every component, no menu. Apps are only installed when listed with -Apps.
.PARAMETER Yes
    Don't ask anything (use defaults). Without -Components this means everything.
.PARAMETER SkipInstall
    Only check versions and write configs. Installs and upgrades nothing.
.PARAMETER SandboxRoot
    Testing: write every config into this folder instead of the real locations (implies -SkipInstall).
.PARAMETER Ref
    Branch or tag to download when started with irm | iex (default: main), e.g. v1.0.0.
#>
[CmdletBinding()]
param(
    [string[]]$Components,
    [string[]]$Apps,
    [switch]$All,
    [switch]$Yes,
    [switch]$SkipInstall,
    [string]$SandboxRoot,
    [Alias('Branch')]
    [string]$Ref = 'main',
    [switch]$Stage2,
    [string]$Root,
    [string]$Stage1Note
)

# Note: this file must stay compatible with Windows PowerShell 5.1 (fresh machines start there).

# Started with `irm ... | iex`: download the repo, then run the real file in a fresh process
# (so nothing leaks into your current shell session).
if (-not $PSCommandPath -and -not $Stage2) {
    & {
        $ProgressPreference = 'SilentlyContinue'
        try { [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12 } catch {}
        $owner = 'AlexTzamalis'; $repo = 'Terminal-Essentials'
        $tmp = Join-Path ([IO.Path]::GetTempPath()) ('terminal-essentials-' + (Get-Date -Format 'yyyyMMdd-HHmmss'))
        New-Item -ItemType Directory -Force -Path $tmp | Out-Null
        Write-Host "  Downloading $owner/$repo ..." -ForegroundColor DarkGray
        $dir = $null
        try {
            Invoke-WebRequest -UseBasicParsing -Uri "https://codeload.github.com/$owner/$repo/zip/$Ref" -OutFile "$tmp\repo.zip"
            Expand-Archive -Path "$tmp\repo.zip" -DestinationPath $tmp -Force
            $dir = Get-ChildItem $tmp -Directory | Select-Object -First 1
        } catch {
            if (Get-Command gh -ErrorAction SilentlyContinue) {
                & gh repo clone "$owner/$repo" "$tmp\repo" -- --depth 1 --branch $Ref 2>&1 | Out-Null
                $dir = Get-Item "$tmp\repo" -ErrorAction SilentlyContinue
            }
        }
        if (-not $dir -or -not (Test-Path (Join-Path $dir.FullName 'install.ps1'))) {
            Write-Host "  Could not download $owner/$repo. Check your internet connection and try again." -ForegroundColor Red
            return
        }
        Get-ChildItem $dir.FullName -Recurse -File | Unblock-File
        $fwd = @()
        if ($Components) { $fwd += '-Components'; $fwd += ($Components -join ',') }
        if ($Apps) { $fwd += '-Apps'; $fwd += ($Apps -join ',') }
        if ($All) { $fwd += '-All' }
        if ($Yes) { $fwd += '-Yes' }
        if ($SkipInstall) { $fwd += '-SkipInstall' }
        if ($SandboxRoot) { $fwd += '-SandboxRoot'; $fwd += $SandboxRoot }
        if ($Ref -ne 'main') { $fwd += '-Ref'; $fwd += $Ref }
        $exe = (Get-Process -Id $PID).Path
        & $exe -NoProfile -ExecutionPolicy Bypass -File (Join-Path $dir.FullName 'install.ps1') @fwd
    }
    return
}

# 'Continue' on purpose: in Windows PowerShell 5.1, 'Stop' turns stderr of git/winget/scoop into fatal errors.
$ErrorActionPreference = 'Continue'
$ProgressPreference = 'SilentlyContinue'
try { [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12 } catch {}

$TEVersion = '1.1.0'
$RepoOwner = 'AlexTzamalis'
$RepoName = 'Terminal-Essentials'
$ComponentNames = @('PowerShell', 'Terminal', 'Git', 'Claude', 'Apps')
$Stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
if ($SandboxRoot) { $SkipInstall = $true }

# Minimum versions. Older installs get upgraded (or a warning if they can't be).
$Min = @{
    PowerShell = '7.4.0'; WindowsTerminal = '1.18.0'; PSReadLine = '2.3.0'; PSFzf = '2.5.0'
    Git = '2.35.0'; Node = '18.0.0'
}
$Tools = @(
    @{ App = 'starship'; Exe = 'starship'; Min = '1.20.0' }
    @{ App = 'zoxide';   Exe = 'zoxide';   Min = '0.9.0' }
    @{ App = 'fzf';      Exe = 'fzf';      Min = '0.50.0' }
    @{ App = 'eza';      Exe = 'eza';      Min = '0.18.0' }
    @{ App = 'bat';      Exe = 'bat';      Min = '0.25.0' }
    @{ App = 'ripgrep';  Exe = 'rg';       Min = '14.0.0' }
    @{ App = 'fd';       Exe = 'fd';       Min = '9.0.0' }
    @{ App = 'lazygit';  Exe = 'lazygit';  Min = '0.40.0'; Bucket = 'extras' }
    @{ App = 'delta';    Exe = 'delta';    Min = '0.18.0' }
)

# ================================================================== output helpers
$script:Report = New-Object System.Collections.ArrayList
function Write-Title([string]$Text) { Write-Host ''; Write-Host "  $Text" -ForegroundColor Magenta }
function Write-Info([string]$Text) { Write-Host "    $Text" -ForegroundColor DarkGray }
function Write-Good([string]$Text) { Write-Host "    + $Text" -ForegroundColor Green }
function Write-Note([string]$Text) { Write-Host "    ! $Text" -ForegroundColor Yellow }
function Write-Bad([string]$Text) { Write-Host "    x $Text" -ForegroundColor Red }
function Add-Report([string]$Area, [string]$Item, [string]$Status, [string]$Detail = '') {
    [void]$script:Report.Add([pscustomobject]@{ Area = $Area; Item = $Item; Status = $Status; Detail = $Detail })
    switch ($Status) {
        'failed' { Write-Bad "$Item $Detail" }
        'warning' { Write-Note "$Item $Detail" }
        'skipped' { Write-Info "$Item skipped $Detail" }
        default { Write-Good "$Item $Status $Detail" }
    }
}

# ================================================================== version helpers
function ConvertTo-Version([string]$Text) {
    if ($Text -match '(\d+)\.(\d+)(?:\.(\d+))?') {
        $patch = 0
        if ($Matches[3]) { $patch = [int]$Matches[3] }
        return New-Object Version ([int]$Matches[1]), ([int]$Matches[2]), $patch
    }
    $null
}

function Find-Exe([string]$Name) {
    Get-Command $Name -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
}

function Get-ToolVersion([string]$Exe, [string]$Arg = '--version') {
    $cmd = Find-Exe $Exe
    if (-not $cmd) { return $null }
    try { $out = & $cmd.Source $Arg 2>&1 | Out-String } catch { return $null }
    ConvertTo-Version $out
}

function Update-SessionPath {
    $machine = [Environment]::GetEnvironmentVariable('Path', 'Machine')
    $user = [Environment]::GetEnvironmentVariable('Path', 'User')
    $extra = @("$HOME\scoop\shims", "$HOME\.local\bin", "$env:ProgramFiles\PowerShell\7", "$env:ProgramFiles\Git\cmd", "$env:ProgramFiles\nodejs", "$env:ProgramFiles\GitHub CLI")
    $parts = New-Object System.Collections.ArrayList
    foreach ($p in (($machine, $user, $env:Path) -join ';').Split(';') + $extra) {
        if ($p -and (Test-Path -LiteralPath $p -ErrorAction SilentlyContinue) -and -not $parts.Contains($p)) { [void]$parts.Add($p) }
    }
    $env:Path = ($parts.ToArray()) -join ';'
}

function Test-Admin {
    $id = [Security.Principal.WindowsIdentity]::GetCurrent()
    (New-Object Security.Principal.WindowsPrincipal $id).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}

# ================================================================== install helpers
function Invoke-Winget([string]$Id, [switch]$Upgrade, [string]$Custom) {
    if ($SkipInstall -or -not (Find-Exe winget)) { return $false }
    $verb = 'install'
    if ($Upgrade) { $verb = 'upgrade' }
    $wargs = @($verb, '--id', $Id, '-e', '--source', 'winget', '--silent', '--accept-package-agreements', '--accept-source-agreements', '--disable-interactivity')
    if ($Custom) { $wargs += @('--custom', $Custom) }
    Write-Info "winget $verb $Id"
    & winget @wargs 2>&1 | Out-Null
    $code = $LASTEXITCODE
    $script:LastWingetCode = $code
    Update-SessionPath
    # 0 ok, -1978335189 no newer version, -1978335135 already installed
    return ($code -eq 0 -or $code -eq -1978335189 -or $code -eq -1978335135)
}

function Install-Scoop {
    if (Find-Exe scoop) { return $true }
    if (Test-Path "$HOME\scoop\shims\scoop.ps1") { Update-SessionPath; return $true }
    if ($SkipInstall) { return $false }
    Write-Info 'Installing scoop (user-level package manager, no admin needed)'
    $runAsAdmin = ''
    if (Test-Admin) { $runAsAdmin = ' -RunAsAdmin' }
    & powershell.exe -NoProfile -ExecutionPolicy Bypass -Command "& ([scriptblock]::Create((irm https://get.scoop.sh)))$runAsAdmin" 2>&1 | Out-Null
    Update-SessionPath
    return [bool](Test-Path "$HOME\scoop\shims\scoop.ps1")
}

function Invoke-Scoop([string[]]$ScoopArgs) {
    $scoop = "$HOME\scoop\shims\scoop.ps1"
    if (-not (Test-Path $scoop)) { return $false }
    & $scoop @ScoopArgs 6>&1 2>&1 | Out-Null
    Update-SessionPath
    return $true
}

function Test-ScoopApp([string]$App) { Test-Path "$HOME\scoop\apps\$App\current" }

# Make sure a tool exists and is new enough: install with scoop if missing, update if old.
function Confirm-Tool([hashtable]$Tool, [string]$Area = 'Terminal') {
    $min = [version]$Tool.Min
    $ver = Get-ToolVersion $Tool.Exe
    if ($ver -and $ver -ge $min) { Add-Report $Area $Tool.App 'ok' "v$ver"; return }
    if ($SkipInstall) {
        if ($ver) { Add-Report $Area $Tool.App 'warning' "v$ver is older than v$min (not upgraded: -SkipInstall)" }
        else { Add-Report $Area $Tool.App 'warning' 'missing (not installed: -SkipInstall)' }
        return
    }
    if (-not (Install-Scoop)) { Add-Report $Area $Tool.App 'failed' 'scoop is not available'; return }
    if ($Tool.Bucket) { Confirm-ScoopBucket $Tool.Bucket }
    if ($ver -and -not (Test-ScoopApp $Tool.App)) {
        Add-Report $Area $Tool.App 'warning' "v$ver is older than v$min and wasn't installed by scoop. Update it yourself: $((Find-Exe $Tool.Exe).Source)"
        return
    }
    if ($ver) { Invoke-Scoop @('update', $Tool.App) | Out-Null } else { Invoke-Scoop @('install', $Tool.App) | Out-Null }
    $new = Get-ToolVersion $Tool.Exe
    if (-not $new) { Add-Report $Area $Tool.App 'failed' "install failed (try: scoop install $($Tool.App))" }
    elseif ($new -lt $min) { Add-Report $Area $Tool.App 'warning' "v$new is still older than v$min" }
    elseif ($ver) { Add-Report $Area $Tool.App 'updated' "v$ver -> v$new" }
    else { Add-Report $Area $Tool.App 'installed' "v$new" }
}

function Confirm-ScoopBucket([string]$Bucket) {
    $buckets = @(Get-ChildItem "$HOME\scoop\buckets" -Directory -ErrorAction SilentlyContinue | Select-Object -ExpandProperty Name)
    if ($buckets -contains $Bucket) { return }
    if (-not (Find-Exe git)) { Invoke-Scoop @('install', 'git') | Out-Null }
    Invoke-Scoop @('bucket', 'add', $Bucket) | Out-Null
}

# ================================================================== file helpers
function Get-Paths {
    if ($SandboxRoot) {
        $sb = [IO.Path]::GetFullPath($SandboxRoot)
        return [pscustomobject]@{
            Home = "$sb\home"; Docs = "$sb\docs"; LocalAppData = "$sb\localappdata"
            WTSettings = @("$sb\wt\settings.json"); WTCreate = "$sb\wt\settings.json"; GitConfig = "$sb\home\.gitconfig"
        }
    }
    $pkg = "$env:LOCALAPPDATA\Packages\Microsoft.WindowsTerminal_8wekyb3d8bbwe\LocalState"
    [pscustomobject]@{
        Home = $HOME
        Docs = [Environment]::GetFolderPath('MyDocuments')
        LocalAppData = $env:LOCALAPPDATA
        WTSettings = @(
            "$pkg\settings.json",
            "$env:LOCALAPPDATA\Packages\Microsoft.WindowsTerminalPreview_8wekyb3d8bbwe\LocalState\settings.json",
            "$env:LOCALAPPDATA\Microsoft\Windows Terminal\settings.json")
        WTCreate = "$pkg\settings.json"
        GitConfig = $null
    }
}

# Writes a text file (UTF-8, no BOM). Backs up the old file if the content changes.
function Write-ConfigFile([string]$Path, [string]$Content) {
    $dir = Split-Path $Path -Parent
    if (-not (Test-Path -LiteralPath $dir)) { New-Item -ItemType Directory -Force -Path $dir | Out-Null }
    if (Test-Path -LiteralPath $Path) {
        $old = [IO.File]::ReadAllText($Path)
        if ($old -eq $Content) { return 'unchanged' }
        Copy-Item -LiteralPath $Path "$Path.bak-$Stamp" -Force -ErrorAction Stop
    }
    [IO.File]::WriteAllText($Path, $Content, (New-Object Text.UTF8Encoding $false))
    'written'
}

function Get-PayloadText([string]$Relative) { [IO.File]::ReadAllText((Join-Path $Root $Relative)) }

function Install-PayloadFile([string]$Area, [string]$Relative, [string]$Dest, [string]$Label) {
    try {
        $r = Write-ConfigFile $Dest (Get-PayloadText $Relative)
        Add-Report $Area $Label $r $Dest
    } catch { Add-Report $Area $Label 'failed' $_.Exception.Message }
}

# JSON with comments / trailing commas (Windows Terminal allows them) -> object
function Remove-JsonComments([string]$Text) {
    $sb = New-Object Text.StringBuilder
    $i = 0; $n = $Text.Length; $inString = $false
    while ($i -lt $n) {
        $ch = $Text[$i]
        if ($inString) {
            [void]$sb.Append($ch)
            if ($ch -eq [char]'\' -and $i + 1 -lt $n) { [void]$sb.Append($Text[$i + 1]); $i += 2; continue }
            if ($ch -eq [char]'"') { $inString = $false }
            $i++; continue
        }
        if ($ch -eq [char]'"') { $inString = $true; [void]$sb.Append($ch); $i++; continue }
        if ($ch -eq [char]'/' -and $i + 1 -lt $n -and $Text[$i + 1] -eq [char]'/') {
            while ($i -lt $n -and $Text[$i] -ne [char]"`n") { $i++ }
            continue
        }
        if ($ch -eq [char]'/' -and $i + 1 -lt $n -and $Text[$i + 1] -eq [char]'*') {
            $i += 2
            while ($i + 1 -lt $n -and -not ($Text[$i] -eq [char]'*' -and $Text[$i + 1] -eq [char]'/')) { $i++ }
            $i += 2; continue
        }
        [void]$sb.Append($ch); $i++
    }
    [regex]::Replace($sb.ToString(), ',(\s*[\]}])', '$1')
}

function Read-JsonFile([string]$Path) {
    if (-not (Test-Path -LiteralPath $Path)) { return New-Object psobject }
    $clean = (Remove-JsonComments ([IO.File]::ReadAllText($Path))).Trim()
    if (-not $clean) { return New-Object psobject }
    # Keep date-like strings as strings (PowerShell 7.5+ would turn them into dates otherwise)
    if ((Get-Command ConvertFrom-Json).Parameters.ContainsKey('DateKind')) { return ($clean | ConvertFrom-Json -DateKind String) }
    $clean | ConvertFrom-Json
}

function ConvertTo-PrettyJson($Object) {
    $json = ConvertTo-Json -InputObject $Object -Depth 50
    if ($PSVersionTable.PSVersion.Major -lt 6) {
        # Windows PowerShell escapes these; unescape for readability (still valid JSON).
        $json = $json -replace '\\u0027', "'" -replace '\\u003c', '<' -replace '\\u003e', '>' -replace '\\u0026', '&'
    }
    $json
}

function Get-Prop($Object, [string]$Name) {
    if ($null -ne $Object -and $Object.PSObject.Properties[$Name]) { return $Object.$Name }
    $null
}
function Set-Prop($Object, [string]$Name, $Value) {
    if ($Object.PSObject.Properties[$Name]) { $Object.$Name = $Value }
    else { $Object | Add-Member -NotePropertyName $Name -NotePropertyValue $Value }
}

function New-StableGuid([string]$Seed) {
    $md5 = [Security.Cryptography.MD5]::Create()
    $bytes = $md5.ComputeHash([Text.Encoding]::UTF8.GetBytes("TerminalEssentials:$Seed"))
    '{' + (New-Object Guid (, $bytes)).ToString() + '}'
}

# ================================================================== payload (repo files)
function Get-Payload {
    foreach ($candidate in @($Root, $PSScriptRoot)) {
        if ($candidate -and (Test-Path (Join-Path $candidate 'config'))) { return (Resolve-Path $candidate).Path }
    }
    $tmp = Join-Path ([IO.Path]::GetTempPath()) "terminal-essentials-$Stamp"
    New-Item -ItemType Directory -Force -Path $tmp | Out-Null
    $dir = $null
    Write-Info "Downloading $RepoOwner/$RepoName ($Ref)"
    try {
        $zip = Join-Path $tmp 'repo.zip'
        Invoke-WebRequest -UseBasicParsing -Uri "https://codeload.github.com/$RepoOwner/$RepoName/zip/$Ref" -OutFile $zip
        Expand-Archive -Path $zip -DestinationPath $tmp -Force -ErrorAction Stop
        $dir = Get-ChildItem $tmp -Directory | Select-Object -First 1
    } catch {
        if (Find-Exe gh) {
            Write-Info 'Download failed, trying the GitHub CLI'
            & gh repo clone "$RepoOwner/$RepoName" (Join-Path $tmp 'repo') -- --depth 1 --branch $Ref 2>&1 | Out-Null
            $dir = Get-Item (Join-Path $tmp 'repo') -ErrorAction SilentlyContinue
        }
    }
    if (-not $dir -or -not (Test-Path (Join-Path $dir.FullName 'config'))) {
        throw "Could not download $RepoOwner/$RepoName. Check your internet connection and try again."
    }
    Get-ChildItem $dir.FullName -Recurse -File | Unblock-File
    $dir.FullName
}

# ================================================================== component menu
function Get-PwshVersion {
    $cmd = Find-Exe pwsh
    if (-not $cmd) { return $null }
    try { ConvertTo-Version (& $cmd.Source -NoProfile -NonInteractive -Command '$PSVersionTable.PSVersion.ToString()' 2>$null | Select-Object -Last 1) } catch { $null }
}

function Get-ComponentStatus {
    $pwsh = Get-PwshVersion
    $wt = $null
    try { $wt = (Get-AppxPackage Microsoft.WindowsTerminal -ErrorAction SilentlyContinue | Select-Object -First 1).Version } catch {}
    $git = Get-ToolVersion git
    $claude = Get-ToolVersion claude
    $s = @{}
    $s.PowerShell = if ($pwsh) { "installed $pwsh" } else { 'not installed' }
    $s.Terminal = if ($wt) { "Windows Terminal $wt" } else { 'Windows Terminal not found' }
    $s.Git = if ($git) { "installed $git" } else { 'not installed' }
    $s.Claude = if ($claude) { "installed $claude" } else { 'not installed' }
    $s.Apps = 'pick them on the next screen'
    $s
}

# Checkbox list. Items are hashtables: Key, Label, Desc, Status, Checked.
# Returns an object with Cancelled (Esc pressed) and Picked (keys of the checked items).
function Show-CheckList([string]$Title, [object[]]$Items, [string]$EscHint = 'cancel') {
    $checked = @($Items | ForEach-Object { [bool]$_.Checked -and -not $_.Locked })
    $locked = @($Items | ForEach-Object { [bool]$_.Locked })
    $labelWidth = 2 + ($Items | ForEach-Object { $_.Label.Length } | Measure-Object -Maximum).Maximum
    $pickedKeys = {
        $k = @()
        for ($i = 0; $i -lt $Items.Count; $i++) { if ($checked[$i]) { $k += $Items[$i].Key } }
        , $k
    }

    if (-not (Test-Interactive)) {
        Write-Host ''
        Write-Host "  $Title" -ForegroundColor White
        for ($i = 0; $i -lt $Items.Count; $i++) {
            $mark = if ($checked[$i]) { '*' } elseif ($locked[$i]) { '-' } else { ' ' }
            $state = ''
            if ($Items[$i].Status) { $state = "  ($($Items[$i].Status))" }
            Write-Host ("  {0,2}.{1} {2} {3}{4}" -f ($i + 1), $mark, $Items[$i].Label.PadRight($labelWidth), $Items[$i].Desc, $state)
        }
        $answer = Read-Line '  Numbers (e.g. 1,2,4), Enter for the ones marked *, 0 for none'
        if ($null -eq $answer) {
            Write-Host '  No input available. Pass your choices as options instead, e.g. -Components Terminal,Git -Apps brave,vlc -Yes' -ForegroundColor Yellow
            return [pscustomobject]@{ Cancelled = $true; Picked = @() }
        }
        if (-not $answer.Trim()) { return [pscustomobject]@{ Cancelled = $false; Picked = (& $pickedKeys) } }
        $keys = @($answer -split '[,\s]+' | Where-Object { $_ -match '^\d+$' -and [int]$_ -ge 1 -and [int]$_ -le $Items.Count -and -not $locked[[int]$_ - 1] } | ForEach-Object { $Items[[int]$_ - 1].Key })
        return [pscustomobject]@{ Cancelled = $false; Picked = $keys }
    }

    $index = 0
    Write-Host ''
    Write-Host "  $Title" -ForegroundColor White
    Write-Host "  Up/Down move   Space toggle   A all/none   Enter continue   Esc $EscHint" -ForegroundColor DarkGray
    Write-Host ''
    $top = [Console]::CursorTop
    $lines = $Items.Count
    for ($i = 0; $i -lt $lines; $i++) { Write-Host '' }
    if ([Console]::CursorTop -lt $top + $lines) { $top = [Console]::CursorTop - $lines }
    Clear-KeyBuffer
    try { [Console]::CursorVisible = $false } catch {}
    try {
        while ($true) {
            [Console]::SetCursorPosition(0, $top)
            $width = [Math]::Max(40, [Console]::WindowWidth - 1)
            for ($i = 0; $i -lt $Items.Count; $i++) {
                $box = if ($locked[$i]) { '[-]' } elseif ($checked[$i]) { '[x]' } else { '[ ]' }
                $pointer = if ($i -eq $index) { '>' } else { ' ' }
                $line = " $pointer $box $($Items[$i].Label.PadRight($labelWidth))$($Items[$i].Desc)"
                $state = ''
                if ($Items[$i].Status) { $state = "  ($($Items[$i].Status))" }
                if ($state -and $line.Length + $state.Length -gt $width) {
                    # keep the status (e.g. "installed, will skip") and shorten the description instead
                    $room = $width - $state.Length
                    if ($room -ge 30) { $line = $line.Substring(0, $room - 3) + '...' } else { $state = '' }
                }
                if ($line.Length -gt $width) { $line = $line.Substring(0, $width) }
                $color = if ($i -eq $index) { 'Cyan' } elseif ($checked[$i]) { 'White' } else { 'DarkGray' }
                Write-Host $line -ForegroundColor $color -NoNewline
                Write-Host ($state.PadRight([Math]::Max(0, $width - $line.Length))) -ForegroundColor DarkGray
            }
            $k = [Console]::ReadKey($true)
            switch ($k.Key) {
                'UpArrow' { $index = ($index - 1 + $Items.Count) % $Items.Count }
                'DownArrow' { $index = ($index + 1) % $Items.Count }
                'Spacebar' { if (-not $locked[$index]) { $checked[$index] = -not $checked[$index] } }
                'A' {
                    $open = @(for ($i = 0; $i -lt $Items.Count; $i++) { if (-not $locked[$i]) { $i } })
                    $all = -not (@($open | Where-Object { $checked[$_] }).Count -eq $open.Count)
                    foreach ($i in $open) { $checked[$i] = $all }
                }
                'Enter' { return [pscustomobject]@{ Cancelled = $false; Picked = (& $pickedKeys) } }
                'Escape' { return [pscustomobject]@{ Cancelled = $true; Picked = @() } }
            }
        }
    } finally {
        try { [Console]::CursorVisible = $true } catch {}
    }
}

# Programs from the uninstall registry, Microsoft Store packages and registered Pythons (PEP 514).
# Registry only, so it takes about a second and never calls winget.

function Select-Components {
    $status = Get-ComponentStatus
    $items = @(
        @{ Key = 'PowerShell'; Label = 'PowerShell 7'; Desc = 'latest PowerShell (the terminal setup runs on it)' }
        @{ Key = 'Terminal'; Label = 'Terminal'; Desc = 'theme, Nerd Font, prompt, folder dropdowns, CLI tools, shortcuts' }
        @{ Key = 'Git'; Label = 'Git'; Desc = 'Git + GitHub CLI, nicer diffs, sensible defaults' }
        @{ Key = 'Claude'; Label = 'Claude Code'; Desc = 'Claude Code + status line, notifications, /commit' }
        @{ Key = 'Apps'; Label = 'Apps'; Desc = 'browsers, Discord, 7-Zip, VS Code, Steam and more' }
    )
    foreach ($it in $items) { $it.Checked = $true; $it.Status = $status[$it.Key] }
    $r = Show-CheckList 'What should be set up?' $items 'cancel'
    if ($r.Cancelled) { return @() }
    $r.Picked
}

# ================================================================== app catalog
function Get-AppCatalog {
    $file = Join-Path $Root 'config\apps.json'
    @((Get-Content -LiteralPath $file -Raw | ConvertFrom-Json).apps)
}

# Display names of installed programs (fast: registry only, no winget call).
function ConvertTo-AppList([string[]]$List, [object[]]$Catalog) {
    $out = @()
    foreach ($item in @($List -split '[,\s]+' | Where-Object { $_ })) {
        $app = $Catalog | Where-Object { $_.key -eq $item -or $_.winget -eq $item } | Select-Object -First 1
        if (-not $app) { throw "Unknown app '$item'. Available: $(($Catalog | ForEach-Object { $_.key }) -join ', ')" }
        if ($out -notcontains $app.key) { $out += $app.key }
    }
    $out
}

function Select-Apps([object[]]$Catalog) {
    $sw = Get-InstalledSoftware
    $items = @($Catalog | ForEach-Object {
            $found = Find-InstalledApp $_ $sw
            $status = ''
            $isLocked = $false
            if ($found) {
                $status = 'installed, will skip'
                if ($found.Version) { $status = "installed $($found.Version), will skip" }
                $isLocked = $true
            } elseif ($_.PSObject.Properties['python'] -and $sw.Pythons.Count) {
                $status = 'you have Python ' + ((@($sw.Pythons | ForEach-Object { $_.Tag } | Sort-Object -Unique)) -join ', ')
            }
            @{ Key = $_.key; Label = $_.name; Desc = ('{0,-8} {1}' -f $_.category, $_.description); Status = $status; Checked = $false; Locked = $isLocked }
        })
    $r = Show-CheckList 'Which apps should be installed?' $items 'skip apps'
    $r.Picked
}

function Test-Interactive {
    try { return -not [Console]::IsInputRedirected } catch { return $false }
}

# Drop keys that were typed or pasted before a prompt appeared. Without this, the newline at
# the end of a pasted one-liner answers the first menu before you see it.

function Clear-KeyBuffer {
    try { while ([Console]::KeyAvailable) { [void][Console]::ReadKey($true) } } catch {}
}

# One line of input. Returns $null when there is no input at all (redirected and empty).

function Read-Line([string]$Prompt) {
    if (Test-Interactive) {
        Clear-KeyBuffer
        return (Read-Host $Prompt)
    }
    Write-Host "$($Prompt): " -NoNewline
    $line = [Console]::In.ReadLine()
    Write-Host $line
    $line
}

function Test-NerdFont {
    foreach ($hive in 'HKCU:', 'HKLM:') {
        $props = Get-ItemProperty "$hive\Software\Microsoft\Windows NT\CurrentVersion\Fonts" -ErrorAction SilentlyContinue
        if ($props -and @($props.PSObject.Properties.Name | Where-Object { $_ -like 'Hack Nerd Font*' }).Count) { return $true }
    }
    $false
}

# Checkbox list. Items are hashtables: Key, Label, Desc, Status, Checked, Locked (shown, can't be picked).
# Returns an object with Cancelled (Esc pressed or no input) and Picked (keys of the checked items).

function Get-InstalledSoftware {
    $keys = @(
        'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*',
        'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*',
        'HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\*')
    $programs = @(Get-ItemProperty $keys -ErrorAction SilentlyContinue | Where-Object { $_.DisplayName } | ForEach-Object {
            $loc = [string]$_.InstallLocation
            if (-not $loc -and $_.DisplayIcon) {
                $icon = ([string]$_.DisplayIcon -split ',')[0].Trim('"')
                if ($icon -notmatch '\\(Package Cache|Installer)\\') { $loc = Split-Path $icon -Parent }
            }
            [pscustomobject]@{ Name = [string]$_.DisplayName; Version = [string]$_.DisplayVersion; Location = $loc.TrimEnd('\') }
        })
    $store = @(Get-ChildItem 'HKCU:\Software\Classes\Local Settings\Software\Microsoft\Windows\CurrentVersion\AppModel\Repository\Packages' -ErrorAction SilentlyContinue | ForEach-Object { $_.PSChildName })
    $pythons = @(foreach ($root in 'HKCU:\Software\Python\PythonCore', 'HKLM:\Software\Python\PythonCore', 'HKLM:\Software\WOW6432Node\Python\PythonCore') {
            Get-ChildItem $root -ErrorAction SilentlyContinue | ForEach-Object {
                $ip = Get-ItemProperty (Join-Path $_.PSPath 'InstallPath') -ErrorAction SilentlyContinue
                $loc = ''
                if ($ip) { $loc = [string]$ip.'(default)' }
                $ver = [string](Get-ItemProperty $_.PSPath -ErrorAction SilentlyContinue).Version
                if ($loc) { [pscustomobject]@{ Tag = ($_.PSChildName -replace '-32$', ''); Version = $ver; Location = $loc.TrimEnd('\') } }
            }
        })
    [pscustomobject]@{ Programs = $programs; Store = $store; Pythons = $pythons }
}

# The installed copy of a catalog app (Version, Location), or $null.

function Find-InstalledApp([object]$App, [object]$Software) {
    if ($App.PSObject.Properties['python']) {
        $py = $Software.Pythons | Where-Object { $_.Tag -eq $App.python } | Select-Object -First 1
        if ($py) {
            $v = $py.Version
            if (-not $v) { $v = $py.Tag }
            return [pscustomobject]@{ Version = $v; Location = $py.Location }
        }
    }
    $p = $Software.Programs | Where-Object { $_.Name -match $App.detect } | Select-Object -First 1
    if ($p) { return $p }
    if ($App.PSObject.Properties['store']) {
        $s = $Software.Store | Where-Object { $_ -match $App.store } | Select-Object -First 1
        if ($s) { return [pscustomobject]@{ Version = ($s -split '_')[1]; Location = 'Microsoft Store app' } }
    }
    $null
}

# Extra installer arguments. Python: only the first Python on this PC goes on PATH, so an
# existing `python` keeps working as before; an older launcher never replaces a newer one.

function Get-AppCustomArgs([object]$App) {
    if (-not $App.PSObject.Properties['python']) { return '' }
    $real = @(Get-Command python -CommandType Application -All -ErrorAction SilentlyContinue | Where-Object { $_.Source -notlike '*\WindowsApps\*' })
    $a = @()
    if ($App.PSObject.Properties['defaultOnPath'] -and $App.defaultOnPath -and -not $real.Count) { $a += 'PrependPath=1' } else { $a += 'PrependPath=0' }
    if ((Find-Exe py) -and -not ($App.PSObject.Properties['defaultOnPath'] -and $App.defaultOnPath)) { $a += 'Include_launcher=0' }
    $a -join ' '
}

# ================================================================== plan (stage 1)

function Format-PlanPath([string]$Path, [int]$Max) {
    if (-not $Path -or $Path.Length -le $Max) { return $Path }
    $keep = [int](($Max - 3) / 2)
    $Path.Substring(0, $keep) + '...' + $Path.Substring($Path.Length - ($Max - 3 - $keep))
}

# Everything that would be installed, updated or left alone, before anything changes.

function Get-PlanRows([string[]]$Selected, [string[]]$AppKeys, [object[]]$Catalog) {
    $rows = New-Object System.Collections.ArrayList
    $add = { param($Item, $Action, $Version, $Where) [void]$rows.Add([pscustomobject]@{ Item = $Item; Action = $Action; Version = "$Version"; Where = "$Where" }) }
    # $ScoopApp: the tool is updated through Scoop, so a copy installed another way is left alone.
    $tool = {
        param($Name, $Exe, $MinV, [string]$ScoopApp)
        $v = Get-ToolVersion $Exe
        $cmd = Find-Exe $Exe
        $where = ''
        if ($cmd) { $where = $cmd.Source }
        if (-not $v) { & $add $Name 'install' '' '' }
        elseif (-not $MinV -or $v -ge [version]$MinV) { & $add $Name 'keep' $v $where }
        elseif ($ScoopApp -and -not (Test-ScoopApp $ScoopApp)) { & $add $Name 'outside' $v $where }
        else { & $add $Name 'update' $v $where }
    }

    if ($Selected -contains 'PowerShell' -or $Selected -contains 'Terminal') {
        $v = Get-PwshVersion
        $cmd = Find-Exe pwsh
        $where = ''
        if ($cmd) { $where = $cmd.Source }
        $latest = $null
        if ($Selected -contains 'PowerShell') { $latest = Get-LatestPowerShellVersion }
        if (-not $v) { & $add 'PowerShell 7' 'install' '' '' }
        elseif ($v -lt [version]$Min.PowerShell -or ($latest -and $v -lt $latest)) { & $add 'PowerShell 7' 'update' $v $where }
        else { & $add 'PowerShell 7' 'keep' $v $where }
    }
    if ($Selected -contains 'Terminal') {
        $wt = $null
        try { $wt = ConvertTo-Version ((Get-AppxPackage Microsoft.WindowsTerminal -ErrorAction SilentlyContinue | Select-Object -First 1).Version) } catch {}
        if (-not $wt) { & $add 'Windows Terminal' 'install' '' '' }
        elseif ($wt -lt [version]$Min.WindowsTerminal) { & $add 'Windows Terminal' 'update' $wt 'Microsoft Store app' }
        else { & $add 'Windows Terminal' 'keep' $wt 'Microsoft Store app' }
        if (Test-NerdFont) { & $add 'Hack Nerd Font' 'keep' '' 'Fonts' } else { & $add 'Hack Nerd Font' 'install' '' '' }
        foreach ($t in $Tools) { & $tool $t.App $t.Exe $t.Min $t.App }
    }
    if ($Selected -contains 'Git') {
        & $tool 'git' 'git' $Min.Git ''
        & $tool 'GitHub CLI' 'gh' $null ''
    }
    if ($Selected -contains 'Claude') {
        & $tool 'Node.js' 'node' $Min.Node ''
        & $tool 'Claude Code' 'claude' $null ''
    }
    if ($AppKeys.Count) {
        $sw = Get-InstalledSoftware
        foreach ($key in $AppKeys) {
            $app = $Catalog | Where-Object { $_.key -eq $key } | Select-Object -First 1
            $found = Find-InstalledApp $app $sw
            if ($found) { & $add $app.name 'skip' $found.Version $found.Location } else { & $add $app.name 'install' '' '' }
        }
    }
    , $rows.ToArray()
}

function Show-Plan([object[]]$Rows) {
    $width = 100
    try { $width = [Math]::Max(60, [Console]::WindowWidth - 1) } catch {}
    $groups = @(
        @{ Action = @('keep', 'skip'); Title = 'Already on this PC, left as is'; Color = 'Gray' }
        @{ Action = @('outside'); Title = 'Older than needed but installed another way, left alone (update it yourself)'; Color = 'Yellow' }
        @{ Action = @('update'); Title = 'Will update'; Color = 'Cyan' }
        @{ Action = @('install'); Title = 'Will install'; Color = 'Green' })
    Write-Title 'Checked this PC'
    foreach ($g in $groups) {
        $list = @($Rows | Where-Object { $g.Action -contains $_.Action })
        if (-not $list.Count) { continue }
        Write-Host "    $($g.Title)" -ForegroundColor White
        foreach ($r in $list) {
            $head = '      {0,-20} {1,-15} ' -f $r.Item, $r.Version
            Write-Host ($head + (Format-PlanPath $r.Where ($width - $head.Length))) -ForegroundColor $g.Color
        }
    }
    if ($SandboxRoot) { Write-Note "Sandbox mode: nothing is installed, configs go to $SandboxRoot" }
    else { Write-Info 'Config files that change are backed up first (*.bak-<time>).' }
}

# ================================================================== PowerShell 7 (stage 1)
function Get-LatestPowerShellVersion {
    try {
        $rel = Invoke-RestMethod -UseBasicParsing -Uri 'https://api.github.com/repos/PowerShell/PowerShell/releases/latest' -Headers @{ 'User-Agent' = 'terminal-essentials' }
        return ConvertTo-Version $rel.tag_name
    } catch { return $null }
}

function Confirm-PowerShell([bool]$Upgrade) {
    $ver = Get-PwshVersion
    $latest = $null
    if ($Upgrade) { $latest = Get-LatestPowerShellVersion }
    $min = [version]$Min.PowerShell
    $need = (-not $ver) -or ($ver -lt $min) -or ($latest -and $ver -lt $latest)
    if (-not $need) {
        $d = "v$ver"
        if ($latest) { $d += ' (latest)' }
        return "ok|$d"
    }
    if ($SkipInstall) {
        if ($ver) { return "warning|v$ver installed, v$latest available (not upgraded: -SkipInstall)" }
        return 'warning|not installed (-SkipInstall)'
    }
    Write-Info 'Installing PowerShell 7 (Windows may ask for permission)'
    $ok = Invoke-Winget 'Microsoft.PowerShell' -Upgrade:([bool]$ver)
    if (-not $ok -and -not (Find-Exe pwsh)) {
        if (Install-Scoop) { Invoke-Scoop @('install', 'pwsh') | Out-Null }
    }
    Update-SessionPath
    $new = Get-PwshVersion
    if (-not $new) { return 'failed|could not install PowerShell 7 (get it from https://aka.ms/powershell)' }
    if ($ver -and $new -le $ver) { return "warning|still v$new (close all PowerShell 7 windows and run again to upgrade)" }
    if ($ver) { return "updated|v$ver -> v$new" }
    "installed|v$new"
}

# ================================================================== Terminal component
function Install-NerdFont([object]$P) {
    if (Test-NerdFont) { Add-Report 'Terminal' 'Hack Nerd Font' 'ok'; return $true }
    if ($SkipInstall) { Add-Report 'Terminal' 'Hack Nerd Font' 'warning' 'missing (-SkipInstall), icons will show as boxes'; return $false }
    try {
        Write-Info 'Downloading Hack Nerd Font'
        $tmp = Join-Path ([IO.Path]::GetTempPath()) "hack-nf-$Stamp"
        New-Item -ItemType Directory -Force $tmp | Out-Null
        Invoke-WebRequest -UseBasicParsing -Uri 'https://github.com/ryanoasis/nerd-fonts/releases/latest/download/Hack.zip' -OutFile "$tmp\Hack.zip"
        Expand-Archive "$tmp\Hack.zip" -DestinationPath $tmp -Force -ErrorAction Stop
        $fontDir = "$env:LOCALAPPDATA\Microsoft\Windows\Fonts"
        New-Item -ItemType Directory -Force $fontDir | Out-Null
        if (-not ('TE.FontApi' -as [type])) {
            Add-Type -Namespace TE -Name FontApi -MemberDefinition '[DllImport("gdi32.dll", CharSet = CharSet.Unicode)] public static extern int AddFontResource(string file);'
        }
        $files = Get-ChildItem $tmp -Filter 'HackNerdFont-*.ttf' | Where-Object { $_.Name -match '^HackNerdFont-(Regular|Bold|Italic|BoldItalic)\.ttf$' }
        foreach ($f in $files) {
            $dest = Join-Path $fontDir $f.Name
            Copy-Item $f.FullName $dest -Force -ErrorAction Stop
            $style = ($f.BaseName -replace 'HackNerdFont-', '') -creplace '([a-z])([A-Z])', '$1 $2'
            New-ItemProperty -Path 'HKCU:\Software\Microsoft\Windows NT\CurrentVersion\Fonts' -Name "Hack Nerd Font $style (TrueType)" -Value $dest -PropertyType String -Force | Out-Null
            [void][TE.FontApi]::AddFontResource($dest)
        }
        Add-Report 'Terminal' 'Hack Nerd Font' 'installed' "$(@($files).Count) files"
        return $true
    } catch {
        Add-Report 'Terminal' 'Hack Nerd Font' 'failed' $_.Exception.Message
        return $false
    }
}

function Confirm-WindowsTerminal {
    $ver = $null
    try { $ver = ConvertTo-Version ((Get-AppxPackage Microsoft.WindowsTerminal -ErrorAction SilentlyContinue | Select-Object -First 1).Version) } catch {}
    if (-not $ver) {
        $wt = Find-Exe wt
        if ($wt) { $ver = ConvertTo-Version $wt.Version.ToString() }
    }
    $min = [version]$Min.WindowsTerminal
    if ($ver -and $ver -ge $min) { Add-Report 'Terminal' 'Windows Terminal' 'ok' "v$ver"; return $ver }
    if ($SkipInstall) {
        Add-Report 'Terminal' 'Windows Terminal' 'warning' ("$(if ($ver) { "v$ver is older than v$min" } else { 'not found' }) (-SkipInstall)")
        return $ver
    }
    [void](Invoke-Winget 'Microsoft.WindowsTerminal' -Upgrade:([bool]$ver))
    $new = $null
    try { $new = ConvertTo-Version ((Get-AppxPackage Microsoft.WindowsTerminal -ErrorAction SilentlyContinue | Select-Object -First 1).Version) } catch {}
    if ($new -and $new -ge $min) {
        $s = 'installed'
        if ($ver) { $s = 'updated' }
        Add-Report 'Terminal' 'Windows Terminal' $s "v$new"
    } else {
        Add-Report 'Terminal' 'Windows Terminal' 'warning' 'could not install/upgrade it. Get it from the Microsoft Store, then run this again'
    }
    $new
}

function Confirm-PSModule([string]$Name, [string]$MinVersion) {
    $have = Get-Module -ListAvailable $Name | Sort-Object Version -Descending | Select-Object -First 1
    if ($have -and $have.Version -ge [version]$MinVersion) { Add-Report 'Terminal' $Name 'ok' "v$($have.Version)"; return }
    if ($SkipInstall) { Add-Report 'Terminal' $Name 'warning' 'missing or old (-SkipInstall)'; return }
    $pwsh = Find-Exe pwsh
    if (-not $pwsh) { Add-Report 'Terminal' $Name 'failed' 'needs PowerShell 7'; return }
    $cmd = "Install-Module $Name -Scope CurrentUser -Force -AllowClobber -SkipPublisherCheck -Repository PSGallery -ErrorAction Stop"
    & $pwsh.Source -NoProfile -NonInteractive -Command $cmd 2>&1 | Out-Null
    $after = ConvertTo-Version (& $pwsh.Source -NoProfile -NonInteractive -Command "(Get-Module -ListAvailable $Name | Sort-Object Version -Descending | Select-Object -First 1).Version.ToString()" 2>$null | Select-Object -Last 1)
    if ($after -and $after -ge [version]$MinVersion) { Add-Report 'Terminal' $Name 'installed' "v$after" }
    else { Add-Report 'Terminal' $Name 'failed' "could not install (try in PowerShell 7: Install-Module $Name -Scope CurrentUser)" }
}

function Install-Profile([object]$P) {
    $dir = Join-Path $P.Docs 'PowerShell'
    $teDir = Join-Path $dir 'terminal-essentials'
    Install-PayloadFile 'Terminal' 'config\powershell\profile.ps1' (Join-Path $teDir 'profile.ps1') 'shell profile'
    Install-PayloadFile 'Terminal' 'config\powershell\go.ps1' (Join-Path $teDir 'go.ps1') 'go folder jumper'

    # Move an older hand-made copy of this setup out of the way (it would load twice).
    $hostProfile = Join-Path $dir 'Microsoft.PowerShell_profile.ps1'
    if ((Test-Path $hostProfile) -and (Select-String -LiteralPath $hostProfile -SimpleMatch 'Type `cheats` for the full list' -Quiet)) {
        Move-Item $hostProfile "$hostProfile.bak-$Stamp" -Force
        $oldGo = Join-Path $dir 'go.ps1'
        if (Test-Path $oldGo) { Move-Item $oldGo "$oldGo.bak-$Stamp" -Force }
        Write-Info "Older profile moved to $hostProfile.bak-$Stamp"
    }

    # Loader line in the all-hosts profile (also used by VS Code / IntelliJ terminals).
    $allHosts = Join-Path $dir 'profile.ps1'
    $loader = ". (Join-Path `$PSScriptRoot 'terminal-essentials\profile.ps1')"
    $current = ''
    if (Test-Path $allHosts) { $current = [IO.File]::ReadAllText($allHosts) }
    if ($current -notmatch [regex]::Escape("terminal-essentials\profile.ps1")) {
        $block = "# Terminal Essentials (https://github.com/$RepoOwner/$RepoName)`r`n$loader`r`n"
        $new = if ($current.Trim()) { $current.TrimEnd() + "`r`n`r`n" + $block } else { $block }
        $r = Write-ConfigFile $allHosts $new
        Add-Report 'Terminal' 'profile loader' $r $allHosts
    } else {
        Add-Report 'Terminal' 'profile loader' 'unchanged' $allHosts
    }

    # Starship/zoxide init cache is rebuilt on next start.
    Remove-Item (Join-Path $P.LocalAppData 'pwsh-init') -Recurse -Force -ErrorAction SilentlyContinue
}

function Get-Bookmarks([object]$P) {
    $global:GoBookmarkFile = Join-Path $P.Home '.go-folders.json'
    . (Join-Path $Root 'config\powershell\go.ps1')
    $isNew = -not (Test-Path $global:GoBookmarkFile)
    $marks = @(Get-GoBookmarks)
    $s = 'ok'
    if ($isNew) { $s = 'created' }
    Add-Report 'Terminal' 'bookmarks' $s "$($marks.Count) folders in $global:GoBookmarkFile"
    $marks
}

function Update-WindowsTerminal([object]$P, [object[]]$Marks, [version]$WtVersion, [bool]$FontOk, [bool]$WithClaude) {
    $targets = @($P.WTSettings | Where-Object { Test-Path -LiteralPath $_ })
    if (-not $targets.Count) {
        if (Test-Path (Split-Path $P.WTCreate -Parent)) { $targets = @($P.WTCreate) }
        else { Add-Report 'Terminal' 'Windows Terminal settings' 'skipped' '(open Windows Terminal once, then run this again)'; return }
    }
    $palette = Get-Content (Join-Path $Root 'config\windows-terminal\catppuccin-mocha.json') -Raw -ErrorAction Stop | ConvertFrom-Json
    $modern = (-not $WtVersion) -or ($WtVersion -ge [version]'1.21.0')
    $folderIcon = [string][char]0xE8B7
    $claudeIcon = [string][char]0xE99A
    $colors = '#3F6FA8', '#6F55A0', '#B8702F', '#3F8A4F', '#A6475E', '#2F8A8A', '#8A7A2F', '#5A6A8A'

    foreach ($path in $targets) {
        try {
            $s = Read-JsonFile $path

            # --- profiles container (old files use a plain array)
            $profiles = Get-Prop $s 'profiles'
            if ($null -eq $profiles) { $profiles = [pscustomobject]@{ defaults = (New-Object psobject); list = @() }; Set-Prop $s 'profiles' $profiles }
            elseif ($profiles -is [array]) { $profiles = [pscustomobject]@{ defaults = (New-Object psobject); list = $profiles }; Set-Prop $s 'profiles' $profiles }
            if ($null -eq (Get-Prop $profiles 'defaults')) { Set-Prop $profiles 'defaults' (New-Object psobject) }
            if ($null -eq (Get-Prop $profiles 'list')) { Set-Prop $profiles 'list' @() }

            # --- color scheme + tab theme
            $schemes = @(@(Get-Prop $s 'schemes') | Where-Object { $_ -and $_.name -ne $palette.scheme.name }) + $palette.scheme
            Set-Prop $s 'schemes' $schemes
            $themes = @(@(Get-Prop $s 'themes') | Where-Object { $_ -and $_.name -ne $palette.theme.name }) + $palette.theme
            Set-Prop $s 'themes' $themes
            Set-Prop $s 'theme' $palette.theme.name

            # --- defaults for every profile (opacity and font size are left as they are)
            $d = $profiles.defaults
            Set-Prop $d 'colorScheme' $palette.scheme.name
            Set-Prop $d 'cursorShape' 'bar'
            Set-Prop $d 'padding' '10, 6'
            Set-Prop $d 'historySize' 30000
            if ($modern) { Set-Prop $d 'autoMarkPrompts' $true; Set-Prop $d 'showMarksOnScrollbar' $true }
            if ($FontOk) {
                $font = Get-Prop $d 'font'
                if ($null -eq $font) { $font = New-Object psobject; Set-Prop $d 'font' $font }
                Set-Prop $font 'face' 'Hack Nerd Font'
            }

            # --- PowerShell 7 as the default tab
            $pwshGuid = '{574e775e-4f2a-5b96-ac1e-a2962a402336}'
            $winPsGuid = '{61c54bbd-c2c6-5271-96e7-009a87ff44bf}'
            if ((Find-Exe pwsh) -and ((Get-Prop $s 'defaultProfile') -in @($null, $winPsGuid))) { Set-Prop $s 'defaultProfile' $pwshGuid }

            # --- one profile per bookmark (Projects) and per project (Claude)
            $ours = New-Object System.Collections.ArrayList
            $projectEntries = New-Object System.Collections.ArrayList
            $claudeEntries = New-Object System.Collections.ArrayList
            $i = 0
            foreach ($m in ($Marks | Select-Object -First 14)) {
                $label = Get-Prop $m 'label'
                if (-not $label) { $label = Split-Path $m.path -Leaf }
                $icon = $folderIcon
                $iconCode = Get-Prop $m 'icon'
                if ($iconCode) { try { $icon = [string][char][Convert]::ToInt32($iconCode, 16) } catch {} }
                $color = Get-Prop $m 'color'
                if (-not $color) { $color = $colors[$i % $colors.Count] }
                $guid = New-StableGuid "project:$($m.path)"
                [void]$ours.Add([pscustomobject]@{ guid = $guid; name = $label; commandline = 'pwsh.exe -NoLogo'; startingDirectory = $m.path; icon = $icon; tabColor = $color; hidden = $false })
                [void]$projectEntries.Add([pscustomobject]@{ type = 'profile'; profile = $guid })
                $wantClaude = Get-Prop $m 'claude'
                if ($null -eq $wantClaude) { $wantClaude = $m.name -notin 'code', 'home', 'desktop', 'downloads', 'docs' }
                if ($WithClaude -and $wantClaude) {
                    $cg = New-StableGuid "claude:$($m.path)"
                    [void]$ours.Add([pscustomobject]@{ guid = $cg; name = "Claude: $label"; commandline = 'pwsh.exe -NoLogo -NoExit -Command claude'; startingDirectory = $m.path; icon = $claudeIcon; tabColor = '#B5654A'; hidden = $false })
                    [void]$claudeEntries.Add([pscustomobject]@{ type = 'profile'; profile = $cg })
                }
                $i++
            }
            if ($WithClaude) {
                $hg = New-StableGuid 'claude:home'
                [void]$ours.Add([pscustomobject]@{ guid = $hg; name = 'Claude: Home'; commandline = 'pwsh.exe -NoLogo -NoExit -Command claude'; startingDirectory = '%USERPROFILE%'; icon = $claudeIcon; tabColor = '#B5654A'; hidden = $false })
                if ($claudeEntries.Count) { [void]$claudeEntries.Add([pscustomobject]@{ type = 'separator' }) }
                [void]$claudeEntries.Add([pscustomobject]@{ type = 'profile'; profile = $hg })
            }

            # Replace profiles from earlier runs (same guid, or same name and made by this setup).
            $ourGuids = @($ours | ForEach-Object { $_.guid })
            $ourNames = @($ours | ForEach-Object { $_.name })
            $keep = @($profiles.list | Where-Object {
                    $cl = [string](Get-Prop $_ 'commandline')
                    $mine = ($ourGuids -contains $_.guid) -or (($ourNames -contains $_.name) -and $cl -like 'pwsh.exe -NoLogo*')
                    -not $mine
                })
            Set-Prop $profiles 'list' (@($keep) + @($ours.ToArray()))

            # --- new-tab dropdown: Projects and Claude folders on top
            if (-not $WtVersion -or $WtVersion -ge [version]'1.18.0') {
                $menu = @(Get-Prop $s 'newTabMenu')
                $rest = @($menu | Where-Object { $_ -and -not ((Get-Prop $_ 'type') -eq 'folder' -and (Get-Prop $_ 'name') -in 'Projects', 'Claude') })
                while ($rest.Count -and (Get-Prop $rest[0] 'type') -eq 'separator') { $rest = @($rest | Select-Object -Skip 1) }
                if (-not @($rest | Where-Object { (Get-Prop $_ 'type') -in 'remainingProfiles', 'matchProfiles' }).Count) {
                    $rest = @($rest) + [pscustomobject]@{ type = 'remainingProfiles' }
                }
                $top = New-Object System.Collections.ArrayList
                [void]$top.Add([pscustomobject]@{ type = 'folder'; name = 'Projects'; icon = $folderIcon; inline = 'never'; allowEmpty = $false; entries = $projectEntries.ToArray() })
                if ($claudeEntries.Count) {
                    [void]$top.Add([pscustomobject]@{ type = 'folder'; name = 'Claude'; icon = $claudeIcon; inline = 'never'; allowEmpty = $false; entries = $claudeEntries.ToArray() })
                }
                [void]$top.Add([pscustomobject]@{ type = 'separator' })
                Set-Prop $s 'newTabMenu' (@($top.ToArray()) + @($rest))
            }

            # --- Ctrl+Up / Ctrl+Down jump between previous commands
            if ($modern) {
                $actions = @(@(Get-Prop $s 'actions') | Where-Object { $_ })
                $wanted = @(
                    @{ id = 'User.ScrollToPreviousCommand'; dir = 'previous'; keys = 'ctrl+up' },
                    @{ id = 'User.ScrollToNextCommand'; dir = 'next'; keys = 'ctrl+down' })
                $hasKeybindings = $null -ne (Get-Prop $s 'keybindings')
                $bindings = @(@(Get-Prop $s 'keybindings') | Where-Object { $_ })
                foreach ($w in $wanted) {
                    $taken = @($actions + $bindings | Where-Object { (Get-Prop $_ 'keys') -eq $w.keys }).Count
                    if (-not @($actions | Where-Object { (Get-Prop $_ 'id') -eq $w.id }).Count) {
                        $a = [pscustomobject]@{ command = [pscustomobject]@{ action = 'scrollToMark'; direction = $w.dir }; id = $w.id }
                        if (-not $hasKeybindings -and -not $taken) { Set-Prop $a 'keys' $w.keys }
                        $actions += $a
                    }
                    if ($hasKeybindings -and -not $taken) { $bindings += [pscustomobject]@{ id = $w.id; keys = $w.keys } }
                }
                Set-Prop $s 'actions' $actions
                if ($hasKeybindings) { Set-Prop $s 'keybindings' $bindings }
            }

            $r = Write-ConfigFile $path (ConvertTo-PrettyJson $s)
            Add-Report 'Terminal' 'Windows Terminal settings' $r "$($projectEntries.Count) projects, $([Math]::Max(0, $claudeEntries.Count - 1)) Claude entries"
        } catch {
            Add-Report 'Terminal' 'Windows Terminal settings' 'failed' "$path : $($_.Exception.Message)"
        }
    }
}

function Invoke-TerminalComponent([object]$P, [bool]$WithClaude) {
    Write-Title 'Terminal'
    $wtVer = Confirm-WindowsTerminal
    $fontOk = Install-NerdFont $P
    if (-not $SkipInstall) { [void](Install-Scoop) }
    foreach ($t in $Tools) { Confirm-Tool $t }
    Confirm-PSModule 'PSReadLine' $Min.PSReadLine
    Confirm-PSModule 'PSFzf' $Min.PSFzf
    Install-Profile $P
    Install-PayloadFile 'Terminal' 'config\starship.toml' (Join-Path $P.Home '.config\starship.toml') 'starship prompt'
    Install-PayloadFile 'Terminal' 'config\lazygit.yml' (Join-Path $P.LocalAppData 'lazygit\config.yml') 'lazygit theme'
    $marks = Get-Bookmarks $P
    Update-WindowsTerminal $P $marks $wtVer $fontOk $WithClaude
}

# ================================================================== Git component
function Invoke-GitConfig([string[]]$GitArgs) {
    if ($script:GitConfigFile) { & git config --file $script:GitConfigFile @GitArgs 2>$null } else { & git config --global @GitArgs 2>$null }
}

function Invoke-GitComponent([object]$P) {
    Write-Title 'Git'
    $script:GitConfigFile = $P.GitConfig
    $min = [version]$Min.Git
    $ver = Get-ToolVersion git
    if ($ver -and $ver -ge $min) { Add-Report 'Git' 'git' 'ok' "v$ver" }
    elseif ($SkipInstall) { Add-Report 'Git' 'git' 'warning' ("$(if ($ver) { "v$ver is older than v$min" } else { 'missing' }) (-SkipInstall)") }
    else {
        $ok = Invoke-Winget 'Git.Git' -Upgrade:([bool]$ver)
        if (-not $ok -and -not $ver) { if (Install-Scoop) { Invoke-Scoop @('install', 'git') | Out-Null } }
        $new = Get-ToolVersion git
        if (-not $new) { Add-Report 'Git' 'git' 'failed' 'could not install (https://git-scm.com)' }
        elseif ($new -lt $min) { Add-Report 'Git' 'git' 'warning' "v$new is older than v$min" }
        elseif ($ver) { Add-Report 'Git' 'git' 'updated' "v$ver -> v$new" }
        else { Add-Report 'Git' 'git' 'installed' "v$new" }
    }

    $gh = Get-ToolVersion gh
    if ($gh) { Add-Report 'Git' 'GitHub CLI' 'ok' "v$gh" }
    elseif ($SkipInstall) { Add-Report 'Git' 'GitHub CLI' 'warning' 'missing (-SkipInstall)' }
    else {
        $ok = Invoke-Winget 'GitHub.cli'
        if (-not $ok) { if (Install-Scoop) { Invoke-Scoop @('install', 'gh') | Out-Null } }
        $gh = Get-ToolVersion gh
        if ($gh) { Add-Report 'Git' 'GitHub CLI' 'installed' "v$gh" } else { Add-Report 'Git' 'GitHub CLI' 'failed' 'could not install' }
    }

    $git = Get-ToolVersion git
    if (-not $git) { return }

    # Identity (asked once, only if missing)
    foreach ($field in @(@{ Key = 'user.name'; Ask = 'Your name for git commits' }, @{ Key = 'user.email'; Ask = 'Your email for git commits' })) {
        $have = Invoke-GitConfig @('--get', $field.Key)
        if ($have) { continue }
        if ($Yes) { Add-Report 'Git' $field.Key 'warning' "not set (run: git config --global $($field.Key) ...)"; continue }
        $answer = Read-Host "    $($field.Ask) (Enter to skip)"
        if ($answer) { Invoke-GitConfig @($field.Key, $answer); Add-Report 'Git' $field.Key 'set' }
    }

    # Sensible defaults, only where you haven't chosen something yourself
    $defaults = [ordered]@{ 'init.defaultBranch' = 'main'; 'fetch.prune' = 'true' }
    if ($git -ge [version]'2.37.0') { $defaults['push.autoSetupRemote'] = 'true' }
    $defaults['merge.conflictStyle'] = if ($git -ge [version]'2.35.0') { 'zdiff3' } else { 'diff3' }
    $set = @()
    foreach ($k in $defaults.Keys) {
        if (-not (Invoke-GitConfig @('--get', $k))) { Invoke-GitConfig @($k, $defaults[$k]); $set += $k }
    }
    if ($set.Count) { Add-Report 'Git' 'git defaults' 'set' ($set -join ', ') } else { Add-Report 'Git' 'git defaults' 'ok' }
}

function Set-DeltaPager {
    if (-not (Find-Exe git) -or -not (Find-Exe delta)) { return }
    $pager = Invoke-GitConfig @('--get', 'core.pager')
    if ($pager -and $pager -ne 'delta') { Add-Report 'Git' 'delta diffs' 'skipped' "(you use core.pager '$pager')"; return }
    Invoke-GitConfig @('core.pager', 'delta')
    Invoke-GitConfig @('interactive.diffFilter', 'delta --color-only')
    Invoke-GitConfig @('delta.navigate', 'true')
    Invoke-GitConfig @('delta.line-numbers', 'true')
    Invoke-GitConfig @('delta.syntax-theme', 'Catppuccin Mocha')
    Add-Report 'Git' 'delta diffs' 'ok'
}

# ================================================================== Claude component
function Invoke-ClaudeComponent([object]$P) {
    Write-Title 'Claude Code'

    # Node.js runs the status line
    $min = [version]$Min.Node
    $node = Get-ToolVersion node
    if ($node -and $node -ge $min) { Add-Report 'Claude' 'Node.js' 'ok' "v$node" }
    elseif ($SkipInstall) { Add-Report 'Claude' 'Node.js' 'warning' 'missing or old (-SkipInstall); the status line needs Node 18+' }
    else {
        $ok = Invoke-Winget 'OpenJS.NodeJS.LTS' -Upgrade:([bool]$node)
        if (-not $ok -and -not $node) { if (Install-Scoop) { Invoke-Scoop @('install', 'nodejs-lts') | Out-Null } }
        $new = Get-ToolVersion node
        if ($new -and $new -ge $min) { Add-Report 'Claude' 'Node.js' $(if ($node) { 'updated' } else { 'installed' }) "v$new" }
        else { Add-Report 'Claude' 'Node.js' 'warning' 'could not install Node 18+; the status line will not show' }
    }

    # Claude Code itself
    $claude = Get-ToolVersion claude
    if ($SkipInstall) {
        if ($claude) { Add-Report 'Claude' 'Claude Code' 'ok' "v$claude" } else { Add-Report 'Claude' 'Claude Code' 'warning' 'missing (-SkipInstall)' }
    } elseif (-not $claude) {
        Write-Info 'Installing Claude Code (official installer)'
        & powershell.exe -NoProfile -ExecutionPolicy Bypass -Command 'irm https://claude.ai/install.ps1 | iex' 2>&1 | Out-Null
        $bin = "$HOME\.local\bin"
        $userPath = [Environment]::GetEnvironmentVariable('Path', 'User')
        if ((Test-Path $bin) -and ($userPath -notlike "*$bin*")) { [Environment]::SetEnvironmentVariable('Path', "$userPath;$bin", 'User') }
        Update-SessionPath
        $claude = Get-ToolVersion claude
        if ($claude) { Add-Report 'Claude' 'Claude Code' 'installed' "v$claude (run 'claude' once to log in)" }
        else { Add-Report 'Claude' 'Claude Code' 'failed' 'install failed (see https://code.claude.com)' }
    } else {
        Write-Info 'Checking for a Claude Code update'
        $cmd = Find-Exe claude
        & $cmd.Source update 2>&1 | Out-Null
        $new = Get-ToolVersion claude
        if ($new -and $new -gt $claude) { Add-Report 'Claude' 'Claude Code' 'updated' "v$claude -> v$new" }
        else { Add-Report 'Claude' 'Claude Code' 'ok' "v$claude" }
    }

    # Files
    $dir = Join-Path $P.Home '.claude'
    Install-PayloadFile 'Claude' 'config\claude\statusline.mjs' (Join-Path $dir 'statusline.mjs') 'status line'
    Install-PayloadFile 'Claude' 'config\claude\hooks\notify.ps1' (Join-Path $dir 'hooks\notify.ps1') 'notification hook'
    Install-PayloadFile 'Claude' 'config\claude\skills\commit\SKILL.md' (Join-Path $dir 'skills\commit\SKILL.md') '/commit command'

    # settings.json: add our pieces, keep everything else
    $settingsPath = Join-Path $dir 'settings.json'
    try {
        $s = Read-JsonFile $settingsPath
        if (-not (Get-Prop $s '$schema')) { Set-Prop $s '$schema' 'https://json.schemastore.org/claude-code-settings.json' }
        $home2 = ($P.Home -replace '\\', '/')
        Set-Prop $s 'statusLine' ([pscustomobject]@{ type = 'command'; command = "node `"$home2/.claude/statusline.mjs`""; padding = 0 })

        $hooks = Get-Prop $s 'hooks'
        if ($null -eq $hooks) { $hooks = New-Object psobject; Set-Prop $s 'hooks' $hooks }
        $notify = "powershell.exe -NoProfile -ExecutionPolicy Bypass -File `"$home2/.claude/hooks/notify.ps1`""
        $wanted = @(
            @{ Event = 'Stop'; Matcher = $null; Arg = 'done' },
            @{ Event = 'Notification'; Matcher = 'permission_prompt|agent_needs_input|elicitation_dialog'; Arg = 'attention' })
        foreach ($w in $wanted) {
            $groups = @(@(Get-Prop $hooks $w.Event) | Where-Object { $_ })
            # drop an earlier copy of our hook, keep everything else
            $groups = @($groups | Where-Object { -not @(@(Get-Prop $_ 'hooks') | Where-Object { "$(Get-Prop $_ 'command')" -like '*notify.ps1*' }).Count })
            $group = [pscustomobject]@{ hooks = @([pscustomobject]@{ type = 'command'; command = "$notify $($w.Arg)"; async = $true }) }
            if ($w.Matcher) { $group = [pscustomobject]@{ matcher = $w.Matcher; hooks = $group.hooks } }
            Set-Prop $hooks $w.Event (@($groups) + $group)
        }
        $r = Write-ConfigFile $settingsPath (ConvertTo-PrettyJson $s)
        Add-Report 'Claude' 'settings.json' $r 'status line + notification hooks'
    } catch {
        Add-Report 'Claude' 'settings.json' 'failed' $_.Exception.Message
    }
}

# ================================================================== Apps component
function Invoke-AppsComponent([string[]]$AppKeys) {
    Write-Title 'Apps'
    if (-not $AppKeys -or -not $AppKeys.Count) { Add-Report 'Apps' 'apps' 'skipped' '(none picked; pass -Apps brave,7zip,...)'; return }
    $catalog = Get-AppCatalog
    if (-not $SkipInstall -and -not (Find-Exe winget)) {
        Add-Report 'Apps' 'winget' 'failed' 'not found. Install "App Installer" from the Microsoft Store, then run this again'
        return
    }
    if (-not $SkipInstall -and -not (Test-Admin)) { Write-Info 'Some apps install for all users, so Windows may ask for permission.' }
    $sw = Get-InstalledSoftware
    $n = 0
    foreach ($key in $AppKeys) {
        $n++
        $app = $catalog | Where-Object { $_.key -eq $key } | Select-Object -First 1
        $found = Find-InstalledApp $app $sw
        if ($found) {
            # Never reinstall over an existing copy: a second installer can break the first one.
            $d = 'already installed'
            if ($found.Version) { $d += " $($found.Version)" }
            if ($found.Location) { $d += " ($($found.Location))" }
            Add-Report 'Apps' $app.name 'skipped' $d
            continue
        }
        if ($SkipInstall) { Add-Report 'Apps' $app.name 'warning' 'not installed (-SkipInstall)'; continue }
        Write-Info "[$n/$($AppKeys.Count)] $($app.name)"
        $custom = Get-AppCustomArgs $app
        $ok = Invoke-Winget $app.winget -Custom $custom
        $sw = Get-InstalledSoftware
        $detail = ''
        if ($app.PSObject.Properties['note']) { $detail = $app.note }
        if ($app.PSObject.Properties['python'] -and $custom -match 'PrependPath=0') { $detail = "run it with py -$($app.python) (your python command is unchanged)" }
        if ($ok -or (Find-InstalledApp $app $sw)) { Add-Report 'Apps' $app.name 'installed' $detail }
        else { Add-Report 'Apps' $app.name 'failed' "winget exit code $($script:LastWingetCode) (try: winget install --id $($app.winget) -e)" }
    }
}

# ================================================================== summary
function Show-Summary {
    Write-Host ''
    Write-Host '  ------------------------------------------------------------' -ForegroundColor DarkGray
    Write-Host '  Summary' -ForegroundColor Magenta
    foreach ($row in $script:Report) {
        $color = switch ($row.Status) { 'failed' { 'Red' } 'warning' { 'Yellow' } 'skipped' { 'DarkGray' } 'unchanged' { 'DarkGray' } 'ok' { 'Gray' } default { 'Green' } }
        Write-Host ("  {0,-9} {1,-26} {2,-10} {3}" -f $row.Area, $row.Item, $row.Status, $row.Detail) -ForegroundColor $color
    }
    $bad = @($script:Report | Where-Object { $_.Status -eq 'failed' }).Count
    $script:FailCount = $bad
    $warn = @($script:Report | Where-Object { $_.Status -eq 'warning' }).Count
    Write-Host ''
    if ($bad) { Write-Host "  Done with $bad failure(s) and $warn warning(s). Fix those and run the installer again (it's safe to re-run)." -ForegroundColor Yellow }
    elseif ($warn) { Write-Host "  Done with $warn warning(s)." -ForegroundColor Yellow }
    else { Write-Host '  All done.' -ForegroundColor Green }
    if ($script:Selected -contains 'Terminal') { Write-Host '  Next: open a NEW Windows Terminal window, then type  cheats  to see every shortcut.' -ForegroundColor White }
    if (Find-Exe gh) {
        & gh auth status 2>&1 | Out-Null
        if ($LASTEXITCODE -ne 0) { Write-Host '        GitHub CLI: run  gh auth login' -ForegroundColor White }
    }
    Write-Host "  Backups of changed files end in .bak-$Stamp" -ForegroundColor DarkGray
    Write-Host ''
}

# ================================================================== main
function Invoke-Stage2 {
    $P = Get-Paths
    if ($SandboxRoot) { Write-Note "Sandbox mode: writing configs under $SandboxRoot, installing nothing" }
    if ($Stage1Note) {
        # already printed by stage 1, only add it to the summary
        $parts = $Stage1Note.Split('|', 2)
        [void]$script:Report.Add([pscustomobject]@{ Area = 'PowerShell'; Item = 'PowerShell 7'; Status = $parts[0]; Detail = $parts[1] })
    }
    $selected = $script:Selected
    if ($selected -contains 'Git') { Invoke-GitComponent $P }
    $withClaude = ($selected -contains 'Claude') -or [bool](Find-Exe claude)
    if ($selected -contains 'Terminal') { Invoke-TerminalComponent $P $withClaude }
    if ($selected -contains 'Claude') { Invoke-ClaudeComponent $P }
    if ($selected -contains 'Git' -or $selected -contains 'Terminal') { $script:GitConfigFile = $P.GitConfig; Set-DeltaPager }
    if ($selected -contains 'Apps') { Invoke-AppsComponent $script:AppKeys }
    Show-Summary
}

function ConvertTo-ComponentList([string[]]$List) {
    $out = @()
    foreach ($item in @($List -split '[,\s]+' | Where-Object { $_ })) {
        $match = $ComponentNames | Where-Object { $_ -like "$item*" } | Select-Object -First 1
        if (-not $match) { throw "Unknown component '$item'. Use: $($ComponentNames -join ', ')" }
        if ($out -notcontains $match) { $out += $match }
    }
    $out
}

if ($Stage2) {
    $script:Selected = ConvertTo-ComponentList $Components
    $Root = (Resolve-Path $Root).Path
    $script:AppKeys = @()
    if ($Apps) { $script:AppKeys = @(ConvertTo-AppList $Apps (Get-AppCatalog)) }
    Invoke-Stage2
    if ($script:FailCount) { exit 1 }
    exit 0
}

# ---------- stage 1: runs in whatever PowerShell started us
Write-Host ''
Write-Host "  Terminal Essentials v$TEVersion" -ForegroundColor Magenta
Write-Host '  Set up a Windows PC: apps, PowerShell 7, Windows Terminal, Git and Claude Code' -ForegroundColor DarkGray
Update-SessionPath
$Root = Get-Payload
$catalog = Get-AppCatalog
$script:AppKeys = @()
try {
    if ($Apps) { $script:AppKeys = @(ConvertTo-AppList $Apps $catalog) }
    if ($Components) { $parsedComponents = @(ConvertTo-ComponentList $Components) }
} catch {
    Write-Host "  $($_.Exception.Message)" -ForegroundColor Red
    exit 1
}

if ($All) { $script:Selected = $ComponentNames }
elseif ($Components) { $script:Selected = $parsedComponents }
elseif ($Apps) { $script:Selected = @('Apps') }
elseif ($Yes) { $script:Selected = $ComponentNames }
else { $script:Selected = @(Select-Components) }
if ($script:AppKeys.Count -and $script:Selected -notcontains 'Apps') { $script:Selected += 'Apps' }
if ($script:Selected -contains 'Apps' -and -not $script:AppKeys.Count -and -not $Yes -and -not $All) {
    $script:AppKeys = @(Select-Apps $catalog)
    if (-not $script:AppKeys.Count) { $script:Selected = @($script:Selected | Where-Object { $_ -ne 'Apps' }) }
}
if (-not $script:Selected.Count) { Write-Host '  Nothing selected.' -ForegroundColor Yellow; exit 0 }

# Look first: show what is already here and what would change, then ask once.
Write-Info 'Checking what is already on this PC...'
Show-Plan (Get-PlanRows $script:Selected $script:AppKeys $catalog)
if (-not $Yes) {
    $answer = Read-Line '  Continue? [Y/n]'
    if ($null -eq $answer -or $answer.Trim() -match '^(n|no)$') { Write-Host '  Cancelled. Nothing was changed.' -ForegroundColor Yellow; exit 0 }
}

# Scripts (profile, scoop) need to be allowed to run for this user.
if (-not $SandboxRoot) {
    $policy = Get-ExecutionPolicy -Scope CurrentUser
    $effective = Get-ExecutionPolicy
    if ($effective -in 'Restricted', 'AllSigned', 'Undefined' -and $policy -in 'Undefined', 'Restricted', 'AllSigned') {
        try { Set-ExecutionPolicy -Scope CurrentUser RemoteSigned -Force; Write-Info 'Execution policy for your user set to RemoteSigned' } catch { Write-Note 'Could not set the execution policy (a group policy may block it)' }
    }
}

# PowerShell 7 is the base for everything else: install it when missing, upgrade when picked.
Write-Title 'PowerShell 7'
$needPwsh = ($script:Selected -contains 'PowerShell') -or ($script:Selected -contains 'Terminal')
$note = ''
if ($needPwsh -or (Find-Exe pwsh)) {
    $note = Confirm-PowerShell ($script:Selected -contains 'PowerShell')
    $parts = $note.Split('|', 2)
    $color = switch ($parts[0]) { 'failed' { 'Red' } 'warning' { 'Yellow' } default { 'Green' } }
    Write-Host "    PowerShell 7 $($parts[0]) $($parts[1])" -ForegroundColor $color
}

$pwsh = Find-Exe pwsh
$switches = @()
if ($Yes) { $switches += '-Yes' }
if ($SkipInstall) { $switches += '-SkipInstall' }
if ($SandboxRoot) { $switches += '-SandboxRoot'; $switches += $SandboxRoot }
if ($note) { $switches += '-Stage1Note'; $switches += $note }
if ($script:AppKeys.Count) { $switches += '-Apps'; $switches += ($script:AppKeys -join ',') }
if ($pwsh -and $PSVersionTable.PSVersion.Major -lt 7) {
    # Continue inside PowerShell 7 so its modules and profile get set up for it.
    & $pwsh.Source -NoProfile -ExecutionPolicy Bypass -File (Join-Path $Root 'install.ps1') -Stage2 -Root $Root -Components ($script:Selected -join ',') @switches
    if ($LASTEXITCODE) { exit $LASTEXITCODE }
} else {
    $Stage1Note = $note
    Invoke-Stage2
    if ($script:FailCount) { exit 1 }
}
exit 0
