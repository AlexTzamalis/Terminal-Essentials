# go.ps1 - quick folder jumper for PowerShell
#
#   go                   open the menu: arrows move, type to filter, Enter = go there,
#                        Right/Tab = step into the folder, Left = back, Esc = cancel
#   go <name>            jump straight to a bookmark (Tab completes, partial names work)
#   go <name> <sub>      jump into a subfolder of a bookmark (Tab completes too)
#   go add <name> [path] bookmark the current folder (or [path])
#   go rm <name>         remove a bookmark
#   go list              list bookmarks
#   go edit              open the bookmarks file
#   Ctrl+G               open the menu from the prompt
#
# Bookmarks live in ~/.go-folders.json, one entry per folder:
#   { "name": "star", "path": "C:\\Code\\Web\\StarCommander",
#     "label": "Star Commander",  (optional: name shown in the Windows Terminal dropdown)
#     "icon": "E774",             (optional: Segoe Fluent icon code for the dropdown)
#     "color": "#B8702F",         (optional: tab color)
#     "claude": true }            (optional: also list it in the Claude dropdown)
# Edit with `go edit`, then re-run the installer to refresh the Terminal dropdowns.

if (-not $global:GoBookmarkFile) { $global:GoBookmarkFile = Join-Path $HOME '.go-folders.json' }
$global:GoSubcommands = @('add', 'rm', 'list', 'edit')

function Get-GoSlug([string]$Text) {
    $s = ($Text.ToLower() -replace '\+\+', 'pp' -replace '#', 'sharp' -replace '[^a-z0-9]+', '-').Trim('-')
    if (-not $s) { $s = 'dir' }
    $s
}

# First-run bookmarks: your code folder and its most recent subfolders, plus the usual Windows folders.
function Get-GoDefaultBookmarks {
    $list = New-Object System.Collections.ArrayList
    $add = {
        param($Name, $Path, $Label, $Claude)
        if (-not $Path -or -not (Test-Path -LiteralPath $Path)) { return }
        if (@($list | Where-Object { $_.name -eq $Name -or $_.path -eq $Path }).Count) { return }
        [void]$list.Add([pscustomobject]@{ name = $Name; path = $Path; label = $Label; claude = $Claude })
    }
    $roots = 'C:\Code', 'D:\Code', (Join-Path $HOME 'Code'), (Join-Path $HOME 'source\repos'), (Join-Path $HOME 'Projects'), 'C:\Projects', 'D:\Projects'
    foreach ($root in $roots) {
        if (-not (Test-Path -LiteralPath $root)) { continue }
        & $add 'code' $root 'Code' $false
        Get-ChildItem -LiteralPath $root -Directory -ErrorAction SilentlyContinue |
            Where-Object { $_.Name -notlike '.*' -and $_.Name -notin 'build', 'out', 'bin', 'obj', 'node_modules' } |
            Sort-Object LastWriteTime -Descending | Select-Object -First 8 |
            ForEach-Object { & $add (Get-GoSlug $_.Name) $_.FullName $_.Name $true }
        break
    }
    & $add 'desktop' ([Environment]::GetFolderPath('Desktop')) 'Desktop' $false
    & $add 'downloads' (Join-Path $HOME 'Downloads') 'Downloads' $false
    & $add 'docs' ([Environment]::GetFolderPath('MyDocuments')) 'Documents' $false
    & $add 'home' $HOME 'Home' $false
    , $list.ToArray()
}

function Get-GoBookmarks {
    if (-not (Test-Path -LiteralPath $global:GoBookmarkFile)) { Save-GoBookmarks (Get-GoDefaultBookmarks) }
    @(Get-Content -LiteralPath $global:GoBookmarkFile -Raw | ConvertFrom-Json)
}

function Save-GoBookmarks([object[]]$Marks) {
    $json = ConvertTo-Json -InputObject @($Marks) -Depth 5
    [IO.File]::WriteAllText($global:GoBookmarkFile, $json, (New-Object Text.UTF8Encoding $false))
}

function Resolve-GoBookmark([object[]]$Marks, [string]$Name) {
    foreach ($pattern in $Name, "$Name*", "*$Name*") {
        $hit = @($Marks | Where-Object { $_.name -like $pattern })
        if ($hit.Count) { return $hit }
    }
    @()
}

function Get-GoChildren([string]$Path) {
    Get-ChildItem -LiteralPath $Path -Directory -ErrorAction SilentlyContinue |
        Where-Object { $_.Name -notlike '.*' -and $_.Name -ne 'node_modules' } |
        Sort-Object Name |
        ForEach-Object { [pscustomobject]@{ Label = $_.Name; Path = $_.FullName } }
}

function Set-GoLocation([string]$Path) {
    if (-not (Test-Path -LiteralPath $Path -PathType Container)) {
        Write-Host "Folder not found: $Path" -ForegroundColor Yellow
        return
    }
    Set-Location -LiteralPath $Path
    try { $Host.UI.RawUI.WindowTitle = Split-Path $Path -Leaf } catch {}
}

function Get-GoConsoleSize {
    try { return @([Console]::WindowWidth, [Console]::WindowHeight) } catch { return @(100, 30) }
}

# Draws an in-place menu and returns @{ Action = open|into|back|cancel; Item; Index }
function Show-GoMenu {
    param(
        [object[]]$Items,
        [string]$Title,
        [bool]$CanGoBack,
        [int]$Start = 0,
        [scriptblock]$ReadKey = { [Console]::ReadKey($true) }
    )
    $e = [char]27
    $filter = ''
    $sel = $Start
    $top = 0
    $drawn = 0
    $cursorWas = $true
    $ctrlCWas = $false
    try { $cursorWas = [Console]::CursorVisible; [Console]::CursorVisible = $false } catch {}
    try { $ctrlCWas = [Console]::TreatControlCAsInput; [Console]::TreatControlCAsInput = $true } catch {}

    $labelW = [Math]::Min(32, [Math]::Max(8, ($Items | ForEach-Object { $_.Label.Length } | Measure-Object -Maximum).Maximum))

    try {
        while ($true) {
            $view = if ($filter) { @($Items | Where-Object { $_.Label -like "*$filter*" }) } else { @($Items) }
            $count = $view.Count
            if ($sel -ge $count) { $sel = [Math]::Max(0, $count - 1) }
            if ($sel -lt 0) { $sel = 0 }

            $w, $h = Get-GoConsoleSize
            $maxW = [Math]::Max(20, $w - 1)
            $rows = [Math]::Max(1, [Math]::Min([Math]::Max($count, 1), $h - 4))
            if ($sel -lt $top) { $top = $sel }
            if ($sel -ge $top + $rows) { $top = $sel - $rows + 1 }
            $top = [Math]::Max(0, [Math]::Min($top, $count - $rows))

            $out = [System.Text.StringBuilder]::new()
            if ($drawn -gt 0) { [void]$out.Append("$e[${drawn}F$e[J") }

            $head = " go  $Title"
            if ($head.Length -gt $maxW) { $head = $head.Substring(0, $maxW) }
            $filterText = if ($filter) { "  filter: $filter" } else { '' }
            [void]$out.Append("$e[1;38;5;111m$head$e[0m$e[38;5;222m$filterText$e[0m`n")

            if ($count -eq 0) {
                [void]$out.Append("$e[90m   no match$e[0m`n")
            }
            for ($i = $top; $i -lt [Math]::Min($count, $top + $rows); $i++) {
                $item = $view[$i]
                $label = $item.Label
                if ($label.Length -gt $labelW) { $label = $label.Substring(0, $labelW - 1) + '~' }
                $label = $label.PadRight($labelW)
                $room = $maxW - $labelW - 6
                $path = [string]$item.Path
                if ($room -lt 8) { $path = '' }
                elseif ($path.Length -gt $room) { $path = '...' + $path.Substring($path.Length - $room + 3) }
                if ($i -eq $sel) {
                    [void]$out.Append("$e[38;5;111m > $e[1;97;48;5;24m $label $e[0m $e[38;5;250m$path$e[0m`n")
                } else {
                    [void]$out.Append("    $label  $e[90m$path$e[0m`n")
                }
            }

            $more = if ($count -gt $rows) { "  $($sel + 1)/$count" } else { '' }
            $back = if ($CanGoBack) { '  Left back' } else { '' }
            $foot = " Enter go  Right into$back  Esc cancel  type to filter$more"
            if ($foot.Length -gt $maxW) { $foot = $foot.Substring(0, $maxW) }
            [void]$out.Append("$e[90m$foot$e[0m`n")

            [Console]::Write($out.ToString())
            $drawn = [Math]::Max(1, [Math]::Min($count, $rows)) + 2

            $k = & $ReadKey
            $ctrl = ($k.Modifiers -band [ConsoleModifiers]::Control) -ne 0
            if ($ctrl -and $k.Key -eq [ConsoleKey]::C) { return @{ Action = 'cancel' } }

            switch ($k.Key) {
                'UpArrow'    { if ($count) { $sel = ($sel - 1 + $count) % $count }; continue }
                'DownArrow'  { if ($count) { $sel = ($sel + 1) % $count }; continue }
                'PageUp'     { $sel = [Math]::Max(0, $sel - $rows); continue }
                'PageDown'   { $sel = [Math]::Min([Math]::Max(0, $count - 1), $sel + $rows); continue }
                'Home'       { $sel = 0; continue }
                'End'        { $sel = [Math]::Max(0, $count - 1); continue }
                'Enter'      { if ($count) { return @{ Action = 'open'; Item = $view[$sel]; Index = $sel } }; continue }
                'RightArrow' { if ($count) { return @{ Action = 'into'; Item = $view[$sel]; Index = $sel } }; continue }
                'Tab'        { if ($count) { return @{ Action = 'into'; Item = $view[$sel]; Index = $sel } }; continue }
                'LeftArrow'  { if ($CanGoBack) { return @{ Action = 'back' } }; continue }
                'Backspace'  {
                    if ($filter) { $filter = $filter.Substring(0, $filter.Length - 1); $sel = 0 }
                    elseif ($CanGoBack) { return @{ Action = 'back' } }
                    continue
                }
                'Escape'     {
                    if ($filter) { $filter = ''; $sel = 0; continue }
                    return @{ Action = 'cancel' }
                }
                default {
                    $ch = $k.KeyChar
                    if ($ch -ne [char]0 -and -not [char]::IsControl($ch)) { $filter += $ch; $sel = 0; $top = 0 }
                }
            }
        }
    }
    finally {
        if ($drawn -gt 0) { [Console]::Write("$e[${drawn}F$e[J") }
        try { [Console]::CursorVisible = $cursorWas } catch {}
        try { [Console]::TreatControlCAsInput = $ctrlCWas } catch {}
    }
}

function go {
    [CmdletBinding()]
    param(
        [Parameter(Position = 0)][string]$Name,
        [Parameter(Position = 1)][string]$Sub,
        [Parameter(Position = 2)][string]$Extra
    )
    $marks = Get-GoBookmarks

    if ($Name -eq 'list') {
        $marks | Format-Table @{ n = 'Name'; e = { $_.name } }, @{ n = 'Path'; e = { $_.path } } -AutoSize
        return
    }
    if ($Name -eq 'edit') { Invoke-Item -LiteralPath $global:GoBookmarkFile; return }
    if ($Name -eq 'add') {
        if (-not $Sub) { Write-Host 'Usage: go add <name> [path]' -ForegroundColor Yellow; return }
        $path = if ($Extra) { (Resolve-Path -LiteralPath $Extra -ErrorAction Stop).Path } else { (Get-Location).Path }
        $marks = @($marks | Where-Object { $_.name -ne $Sub }) + [pscustomobject]@{ name = $Sub; path = $path }
        Save-GoBookmarks $marks
        Write-Host "Added $Sub -> $path" -ForegroundColor Green
        return
    }
    if ($Name -eq 'rm') {
        $left = @($marks | Where-Object { $_.name -ne $Sub })
        if ($left.Count -eq $marks.Count) { Write-Host "No bookmark '$Sub'" -ForegroundColor Yellow; return }
        Save-GoBookmarks $left
        Write-Host "Removed $Sub" -ForegroundColor Green
        return
    }

    if ($Name) {
        $hit = @(Resolve-GoBookmark $marks $Name)
        if ($hit.Count -eq 0) { Write-Host "No bookmark '$Name'. See: go list" -ForegroundColor Yellow; return }
        if ($hit.Count -eq 1) {
            $target = $hit[0].path
            if ($Sub) {
                $direct = Join-Path $target $Sub
                if (Test-Path -LiteralPath $direct -PathType Container) { Set-GoLocation $direct; return }
                $kids = @(Get-GoChildren $target)
                $match = @(Resolve-GoBookmark ($kids | ForEach-Object { [pscustomobject]@{ name = $_.Label; path = $_.Path } }) $Sub)
                if ($match.Count -eq 1) { Set-GoLocation $match[0].path; return }
                if ($match.Count -eq 0) { Write-Host "No folder '$Sub' in $target" -ForegroundColor Yellow; return }
                $items = @($match | ForEach-Object { [pscustomobject]@{ Label = $_.name; Path = $_.path } })
                $r = Show-GoMenu -Items $items -Title $target -CanGoBack $false
                if ($r.Action -in 'open', 'into') { Set-GoLocation $r.Item.Path }
                return
            }
            Set-GoLocation $target
            return
        }
        $marks = $hit
    }

    $items = @($marks | ForEach-Object { [pscustomobject]@{ Label = $_.name; Path = $_.path } })
    $title = 'bookmarks'
    $start = 0
    $stack = [System.Collections.Generic.Stack[object]]::new()
    while ($true) {
        $r = Show-GoMenu -Items $items -Title $title -CanGoBack ($stack.Count -gt 0) -Start $start
        switch ($r.Action) {
            'cancel' { return }
            'open'   { Set-GoLocation $r.Item.Path; return }
            'into'   {
                $stack.Push([pscustomobject]@{ Items = $items; Title = $title; Index = $r.Index })
                $here = [pscustomobject]@{ Label = '. (open this folder)'; Path = $r.Item.Path }
                $items = @($here) + @(Get-GoChildren $r.Item.Path)
                $title = $r.Item.Path
                $start = 0
            }
            'back'   {
                $prev = $stack.Pop()
                $items = $prev.Items; $title = $prev.Title; $start = $prev.Index
            }
        }
    }
}

Register-ArgumentCompleter -CommandName go -ParameterName Name -ScriptBlock {
    param($cmd, $param, $word, $ast, $bound)
    @((Get-GoBookmarks).name) + $global:GoSubcommands |
        Where-Object { $_ -like "$word*" } |
        ForEach-Object { [System.Management.Automation.CompletionResult]::new($_, $_, 'ParameterValue', $_) }
}

Register-ArgumentCompleter -CommandName go -ParameterName Sub -ScriptBlock {
    param($cmd, $param, $word, $ast, $bound)
    $name = $bound['Name']
    if (-not $name) { return }
    $marks = Get-GoBookmarks
    if ($name -eq 'rm') {
        return $marks.name | Where-Object { $_ -like "$word*" } |
            ForEach-Object { [System.Management.Automation.CompletionResult]::new($_, $_, 'ParameterValue', $_) }
    }
    if ($name -in $global:GoSubcommands) { return }
    $hit = @(Resolve-GoBookmark $marks $name)
    if ($hit.Count -ne 1) { return }
    Get-GoChildren $hit[0].path | Where-Object { $_.Label -like "$word*" } | ForEach-Object {
        $text = if ($_.Label -match '[\s()#+]') { "'$($_.Label)'" } else { $_.Label }
        [System.Management.Automation.CompletionResult]::new($text, $_.Label, 'ParameterValue', $_.Path)
    }
}

if (Get-Module PSReadLine) {
    Set-PSReadLineKeyHandler -Chord 'Ctrl+g' -BriefDescription 'go menu' -ScriptBlock {
        [Microsoft.PowerShell.PSConsoleReadLine]::RevertLine()
        [Microsoft.PowerShell.PSConsoleReadLine]::Insert('go')
        [Microsoft.PowerShell.PSConsoleReadLine]::AcceptLine()
    }
}
