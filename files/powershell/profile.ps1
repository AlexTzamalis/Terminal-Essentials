# Terminal Essentials profile (https://github.com/AlexTzamalis/Terminal-Essentials)
# Type `cheats` for the full list of shortcuts. Set TERMINAL_ESSENTIALS_OFF=1 to skip it.
if ($PSVersionTable.PSVersion.Major -lt 7 -or $env:TERMINAL_ESSENTIALS_OFF) { return }

$e = [char]27
if (-not $env:EDITOR) { $env:EDITOR = 'code' }
$env:BAT_THEME = 'Catppuccin Mocha'
$scoopApps = Join-Path $HOME 'scoop\apps'

# Find a tool: the scoop location first (fast), then anywhere on PATH (winget, choco, manual).
$script:ExeCache = @{}
function Find-Exe([string]$App, [string]$Exe = $App) {
    if ($script:ExeCache.ContainsKey($App)) { return $script:ExeCache[$App] }
    $p = Join-Path $scoopApps "$App\current\$Exe.exe"
    if (-not (Test-Path $p)) { $p = (Get-Command $Exe -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1).Source }
    $script:ExeCache[$App] = $p
    $p
}
function Test-Cmd([string]$App, [string]$Exe = $App) { [bool](Find-Exe $App $Exe) }

# Init scripts of starship/zoxide are cached (much faster startup) and rebuilt when the tool updates.
$initCache = Join-Path $env:LOCALAPPDATA 'pwsh-init'
function Get-InitScript([string]$Name, [string]$Exe, [scriptblock]$Generate) {
    $file = Join-Path $initCache "$Name.ps1"
    if (-not (Test-Path $file) -or (Get-Item $Exe).LastWriteTime -gt (Get-Item $file).LastWriteTime) {
        New-Item -ItemType Directory -Force $initCache | Out-Null
        & $Generate | Out-String | Set-Content $file -Encoding utf8
    }
    $file
}

# ---------------------------------------------------------------- prompt
$starshipExe = Find-Exe starship
if ($starshipExe) {
    if ($env:Path -notlike "*starship\current*") { $env:Path += ";$(Split-Path $starshipExe)" }
    # Tell Windows Terminal the current folder, so duplicated tabs/panes open in the same place.
    function global:Invoke-Starship-PreCommand {
        $loc = $executionContext.SessionState.Path.CurrentLocation
        if ($loc.Provider.Name -eq 'FileSystem') { $host.UI.Write("$([char]27)]9;9;`"$($loc.ProviderPath)`"$([char]27)\") }
    }
    . (Get-InitScript 'starship' $starshipExe { & $starshipExe init powershell --print-full-init })
}

# ---------------------------------------------------------------- typing experience
if (Get-Module PSReadLine) {
    Set-PSReadLineOption -EditMode Windows -BellStyle None -HistoryNoDuplicates -MaximumHistoryCount 20000
    if (-not [Console]::IsOutputRedirected) {
        try { Set-PSReadLineOption -PredictionSource HistoryAndPlugin -PredictionViewStyle ListView } catch {}
    }
    Set-PSReadLineOption -Colors @{
        Command                = '#89b4fa'
        Parameter              = '#f9e2af'
        String                 = '#a6e3a1'
        Number                 = '#fab387'
        Operator               = '#94e2d5'
        Variable               = '#f5e0dc'
        Comment                = '#6c7086'
        Keyword                = '#cba6f7'
        Type                   = '#f9e2af'
        Member                 = '#b4befe'
        Error                  = '#f38ba8'
        InlinePrediction       = '#6c7086'
        ListPrediction         = '#cba6f7'
        ListPredictionSelected = "$e[48;2;69;71;90m"
        Selection              = "$e[48;2;88;91;112m"
    }
    Set-PSReadLineKeyHandler -Key Tab -Function MenuComplete
    Set-PSReadLineKeyHandler -Key F2 -Function SwitchPredictionView
    Set-PSReadLineKeyHandler -Key Ctrl+z -Function Undo
}

# ---------------------------------------------------------------- folder jumping
. (Join-Path $PSScriptRoot 'go.ps1')
$zoxideExe = Find-Exe zoxide
if ($zoxideExe) { . (Get-InitScript 'zoxide' $zoxideExe { & $zoxideExe init powershell }) }

# ---------------------------------------------------------------- fuzzy finder
if (Test-Cmd fzf) {
    $env:FZF_DEFAULT_COMMAND = 'fd --type f --hidden --follow --exclude .git --exclude node_modules --exclude build --exclude .gradle'
    $env:FZF_DEFAULT_OPTS = '--height 50% --layout=reverse --border rounded --info inline-right --margin 0,1 ' +
        '--color=bg+:#313244,bg:-1,spinner:#f5e0dc,hl:#f38ba8,fg:#cdd6f4,header:#f38ba8,info:#cba6f7,pointer:#f5e0dc,' +
        'marker:#b4befe,fg+:#cdd6f4,prompt:#cba6f7,hl+:#f38ba8,selected-bg:#45475a,border:#585b70,label:#cdd6f4'
    $env:FZF_CTRL_T_OPTS = "--preview `"bat --color=always --style=numbers --line-range=:300 {}`" --preview-window right,60%"
    $env:FZF_ALT_C_COMMAND = 'fd --type d --hidden --follow --exclude .git --exclude node_modules'
    # PSFzf loads right after the first prompt appears, so it doesn't slow down startup.
    $null = Register-EngineEvent -SourceIdentifier PowerShell.OnIdle -MaxTriggerCount 1 -Action {
        Import-Module PSFzf -Global
        Set-PsFzfOption -PSReadlineChordProvider 'Ctrl+t' -PSReadlineChordReverseHistory 'Ctrl+r' -PSReadlineChordSetLocation 'Alt+c'
        Set-Alias fkill Invoke-FuzzyKillProcess -Scope Global
    }

    # fe: fuzzy-find a file and open it in VS Code
    function fe {
        $file = fzf --preview "bat --color=always --style=numbers --line-range=:300 {}" --preview-window right,60% --query "$args"
        if ($file) { code $file }
    }

    # frg <text>: search inside files, pick a hit, open VS Code at that line
    function frg {
        if (-not $args) { Write-Host 'Usage: frg <text to search>' -ForegroundColor Yellow; return }
        $hit = rg --line-number --no-heading --color=always --smart-case @args |
            fzf --ansi --delimiter ':' --preview "bat --color=always --style=numbers --highlight-line {2} {1}" --preview-window 'right,60%,+{2}-/2'
        if ($hit) { $p = $hit -split ':'; code -g "$($p[0]):$($p[1])" }
    }
}

# ---------------------------------------------------------------- better ls / cat / grep
if (Test-Cmd eza) {
    Remove-Item Alias:ls -Force -ErrorAction SilentlyContinue
    # eza reads paths from stdin when stdin isn't a terminal, so always pass a folder.
    function Invoke-Eza([string[]]$Flags, [object[]]$Rest) {
        $paths = @($Rest | Where-Object { "$_" -notlike '-*' })
        if (-not $paths) { $Rest = @($Rest) + '.' }
        eza --icons=auto --group-directories-first @Flags @Rest
    }
    function ls { Invoke-Eza @() $args }
    function ll { Invoke-Eza @('-l', '--git', '--no-permissions', '--no-user', '--time-style=relative') $args }
    function la { Invoke-Eza @('-la', '--git', '--no-permissions', '--no-user', '--time-style=relative') $args }
    function lt { Invoke-Eza @('--tree', '--level=2', '--git-ignore') $args }
}
if (Test-Cmd bat) {
    Remove-Item Alias:cat -Force -ErrorAction SilentlyContinue
    function cat { bat --paging=never @args }
}
if (Test-Cmd ripgrep rg) { Set-Alias grep rg }

# ---------------------------------------------------------------- git
foreach ($a in 'gc', 'gp', 'gl') { Remove-Item "Alias:$a" -Force -ErrorAction SilentlyContinue }
function gs  { git status -sb @args }
function ga  { git add @args }
function gc  { git commit @args }
function gp  { git push @args }
function gpl { git pull @args }
function gd  { git diff @args }
function gds { git diff --staged @args }
function gl  { git log --graph --format='%C(#f9e2af)%h%Creset %s %C(#6c7086)%cr%Creset%C(#cba6f7)%d%Creset' -20 @args }
function gco { git switch @args }
function gb  { git branch @args }
function lg  { lazygit @args }

# gcn "message": commit with the next number from this repo's history ([#NNN]: or #NNN style)
function gcn {
    if (-not $args) { Write-Host 'Usage: gcn <message>' -ForegroundColor Yellow; return }
    $msg = "$args"
    $subjects = @(git log --all --format=%s 2>$null)
    $numbered = @($subjects | Where-Object { $_ -match '^\[?#\d+' })
    $nums = @($numbered | ForEach-Object { if ($_ -match '^\[?#(\d+)') { [int]$Matches[1] } })
    $next = if ($nums.Count) { ($nums | Measure-Object -Maximum).Maximum + 1 } else { 1 }
    $width = if ($numbered.Count -and $numbered[0] -match '^\[?#(\d+)') { $Matches[1].Length } else { 3 }
    $n = "$next".PadLeft($width, '0')
    $bracket = -not $numbered.Count -or $numbered[0] -match '^\[#'
    $subject = if ($bracket) { "[#$n]: $msg" } else { "#$n $msg" }
    git commit -m $subject
}

# ---------------------------------------------------------------- Claude Code
# cla              start Claude here
# cla star         go to a bookmark and start Claude there
# cla star -c      ...and continue the last conversation
# cla "fix x"      start Claude here with a first message
function cla {
    param([string]$Target)
    $rest = @($args)
    if ($Target) {
        $hit = @(Resolve-GoBookmark (Get-GoBookmarks) $Target)
        if ($hit.Count -eq 1) { Set-GoLocation $hit[0].path }
        elseif (Test-Path -LiteralPath $Target -PathType Container) { Set-GoLocation (Resolve-Path -LiteralPath $Target).Path }
        else { $rest = @($Target) + $rest }
    }
    claude @rest
}
Register-ArgumentCompleter -CommandName cla -ParameterName Target -ScriptBlock {
    param($cmd, $param, $word)
    (Get-GoBookmarks).name | Where-Object { $_ -like "$word*" } |
        ForEach-Object { [System.Management.Automation.CompletionResult]::new($_, $_, 'ParameterValue', $_) }
}

# ---------------------------------------------------------------- Java
# jdk          list installed JDKs
# jdk 21       switch this terminal to JDK 21 (JAVA_HOME + PATH)
function jdk {
    param([string]$Version)
    $vendors = 'Java', 'Eclipse Adoptium', 'BellSoft', 'Microsoft', 'Zulu', 'Amazon Corretto', 'OpenJDK', 'Semeru', 'GraalVM'
    $roots = @($vendors | ForEach-Object { Join-Path $env:ProgramFiles $_ }) + @("$HOME\.jdks", 'C:\Code\JDK')
    $jdks = @($roots | Where-Object { Test-Path $_ } | ForEach-Object { Get-ChildItem $_ -Directory } |
        Where-Object { Test-Path (Join-Path $_.FullName 'bin\java.exe') } |
        ForEach-Object {
            $major = if ($_.Name -match '(?:jdk-?|-)(\d+)') { [int]$Matches[1] } else { 0 }
            [pscustomobject]@{ Major = $major; Name = $_.Name; Path = $_.FullName }
        } | Sort-Object Major, Name)
    if (-not $Version) {
        $current = "$env:JAVA_HOME".TrimEnd('\')
        $jdks | ForEach-Object {
            $mark = if ($_.Path -eq $current) { "$e[32m*$e[0m" } else { ' ' }
            "{0} {1,-3} {2,-28} $e[90m{3}$e[0m" -f $mark, $_.Major, $_.Name, $_.Path
        }
        return
    }
    $pick = @($jdks | Where-Object { "$($_.Major)" -eq $Version -or $_.Name -like "*$Version*" })
    if (-not $pick) { Write-Host "No JDK matching '$Version'. Run: jdk" -ForegroundColor Yellow; return }
    # Prefer system installs (Program Files) over IDE downloads, then the newest.
    $j = $pick | Sort-Object @{ e = { $_.Path -like 'C:\Program Files\*' }; Descending = $true }, @{ e = { $_.Name }; Descending = $true } | Select-Object -First 1
    $env:JAVA_HOME = $j.Path
    $env:Path = (Join-Path $j.Path 'bin') + ';' + (($env:Path -split ';' | Where-Object { $_ -and $_ -notmatch '\\(jdk|java|jre)[^;]*\\bin\\?$|LibericaJDK|Adoptium|\.jdks' }) -join ';')
    Write-Host "Java -> $($j.Name)" -ForegroundColor Green
}

# gw <task>: run the Gradle wrapper from the nearest folder that has one
function gw {
    $dir = (Get-Location).Path
    while ($dir -and -not (Test-Path (Join-Path $dir 'gradlew.bat'))) { $dir = Split-Path $dir -Parent }
    if (-not $dir) { Write-Host 'No gradlew found in this folder or above' -ForegroundColor Yellow; return }
    & (Join-Path $dir 'gradlew.bat') -p $dir @args
}

# ---------------------------------------------------------------- small helpers
function .. { Set-Location .. }
function ... { Set-Location ..\.. }
function mkcd([string]$Path) { New-Item -ItemType Directory -Force -Path $Path | Out-Null; Set-Location $Path }
function o { if ($args) { Invoke-Item @args } else { Invoke-Item . } }
function c { if ($args) { code @args } else { code . } }
function idea { & (Get-Command idea64 -ErrorAction SilentlyContinue).Source $(if ($args) { $args } else { '.' }) }
function which([string]$Name) { Get-Command $Name -All | Select-Object CommandType, Name, Source }
function touch([string]$Path) { if (Test-Path $Path) { (Get-Item $Path).LastWriteTime = Get-Date } else { New-Item -ItemType File $Path | Out-Null } }
function reload { . $PROFILE; Write-Host 'Profile reloaded' -ForegroundColor Green }
function ports([int]$Port) {
    $c = Get-NetTCPConnection -State Listen -ErrorAction SilentlyContinue
    if ($Port) { $c = $c | Where-Object LocalPort -eq $Port }
    $c | Sort-Object LocalPort | ForEach-Object {
        $p = Get-Process -Id $_.OwningProcess -ErrorAction SilentlyContinue
        [pscustomobject]@{ Port = $_.LocalPort; PID = $_.OwningProcess; Process = $p.ProcessName }
    } | Sort-Object Port -Unique | Format-Table -AutoSize
}
function killport([int]$Port) {
    $ids = @(Get-NetTCPConnection -State Listen -LocalPort $Port -ErrorAction SilentlyContinue | Select-Object -Expand OwningProcess -Unique)
    if (-not $ids) { Write-Host "Nothing is listening on $Port" -ForegroundColor Yellow; return }
    foreach ($id in $ids) { $p = Get-Process -Id $id; Stop-Process -Id $id -Force; Write-Host "Killed $($p.ProcessName) ($id) on port $Port" -ForegroundColor Green }
}
# javaps: list running Java processes (spot orphaned test servers), javaps -Kill to stop them all
function javaps([switch]$Kill) {
    $procs = @(Get-CimInstance Win32_Process -Filter "Name='java.exe' OR Name='javaw.exe'")
    if (-not $procs) { Write-Host 'No Java processes running' -ForegroundColor Green; return }
    $procs | ForEach-Object {
        $cmd = "$($_.CommandLine)"
        $what = if ($cmd -match 'GradleDaemon') { 'Gradle daemon' } elseif ($cmd -match 'paper|runServer|server\.jar') { 'Paper server' } elseif ($cmd -match 'idea') { 'IntelliJ' } else { 'java' }
        [pscustomobject]@{ PID = $_.ProcessId; What = $what; MB = [int]($_.WorkingSetSize / 1MB) }
    } | Format-Table -AutoSize
    if ($Kill) { $procs | Where-Object { "$($_.CommandLine)" -notmatch 'idea' } | ForEach-Object { Stop-Process -Id $_.ProcessId -Force }; Write-Host 'Stopped (IntelliJ left alone)' -ForegroundColor Green }
}

# ---------------------------------------------------------------- cheat sheet
function cheats {
    $h = "$e[1;38;2;203;166;247m"; $k = "$e[38;2;137;180;250m"; $d = "$e[38;2;166;173;200m"; $r = "$e[0m"
    $sections = [ordered]@{
        'Folders' = @(
            @('go', 'menu of your project folders (Ctrl+G)'), @('go cpp voxel', 'jump to bookmark / subfolder'),
            @('go add <name>', 'bookmark current folder'), @('z <word>', 'jump to a folder you visited before'),
            @('zi', 'pick from visited folders'), @('Alt+C', 'fuzzy pick a subfolder'), @('.. / ...', 'up one / two'),
            @('mkcd <dir>', 'create folder and enter it'), @('o', 'open in Explorer'))
        'Find' = @(
            @('Ctrl+T', 'fuzzy pick a file into the command'), @('Ctrl+R', 'fuzzy search history'),
            @('fe', 'find a file, open in VS Code'), @('frg <text>', 'search inside files, open at line'),
            @('fkill', 'fuzzy pick a process to kill'), @('grep', 'ripgrep'), @('F2', 'switch suggestion view'))
        'Files' = @(
            @('ls / ll / la', 'list / detailed + git / with hidden'), @('lt', 'tree view, 2 levels'),
            @('cat <file>', 'syntax highlighted view'), @('c / idea', 'open here in VS Code / IntelliJ'), @('touch', 'new file'))
        'Git' = @(
            @('gs / gd / gds', 'status / diff / staged diff'), @('ga / gc / gp / gpl', 'add / commit / push / pull'),
            @('gcn "msg"', 'numbered commit [#NNN]: msg'), @('gl', 'pretty log'), @('gco / gb', 'switch / branches'), @('lg', 'lazygit UI'))
        'Dev' = @(
            @('cla [project] [-c]', 'start Claude (in a project, continue)'), @('jdk / jdk 21', 'list / switch Java'),
            @('gw <task>', 'gradle wrapper from anywhere in repo'), @('ports / killport N', 'who listens / free a port'),
            @('javaps [-Kill]', 'running Java / stop test servers'), @('reload', 'reload this profile'))
        'Terminal' = @(
            @('Ctrl+Shift+Space', 'new tab menu (Projects, Claude)'), @('Win+`', 'drop-down terminal from anywhere'),
            @('Alt+Shift+D', 'split pane, same folder'), @('Ctrl+Up/Down', 'jump between previous commands'), @('Ctrl+Shift+P', 'command palette'))
    }
    foreach ($s in $sections.Keys) {
        Write-Host ""; Write-Host " $h$s$r"
        foreach ($row in $sections[$s]) { Write-Host ("   $k{0,-20}$r $d{1}$r" -f $row[0], $row[1]) }
    }
    Write-Host ""
}

