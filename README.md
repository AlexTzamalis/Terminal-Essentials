# Terminal Essentials

One command that turns a fresh Windows machine into a fast, good-looking dev terminal:
PowerShell 7, Windows Terminal (Catppuccin Mocha), a smart prompt, modern CLI tools, Git and Claude Code, all configured.

```powershell
irm https://raw.githubusercontent.com/AlexTzamalis/Terminal-Essentials/main/install.ps1 | iex
```

Run it from any PowerShell window (Windows PowerShell 5.1 is fine on a fresh machine). A menu lets you pick what to set up:

```
  [x] PowerShell 7   latest PowerShell (the terminal setup runs on it)
  [x] Terminal       theme, Nerd Font, prompt, folder dropdowns, CLI tools, shortcuts
  [x] Git            Git + GitHub CLI, nicer diffs, sensible defaults
  [x] Claude Code    Claude Code + status line, notifications, /commit
```

`Up/Down` move, `Space` toggle, `A` all/none, `Enter` start.

> **Private repo?** The one-liner needs the repo to be public. While it is private, use the GitHub CLI:
> ```powershell
> gh repo clone AlexTzamalis/Terminal-Essentials; .\Terminal-Essentials\install.ps1
> ```

## What it does

Everything is checked first. Missing tools are installed, tools older than the minimum version are upgraded, and anything already fine is left alone. Every file it changes is backed up as `*.bak-<timestamp>`, and running it again is safe (unchanged files stay untouched).

| Component | Installs (if missing / too old) | Configures |
|---|---|---|
| **PowerShell 7** | Latest PowerShell 7 (winget, scoop fallback) | Runs the rest of the setup inside it |
| **Terminal** | Windows Terminal, Hack Nerd Font, scoop, starship, zoxide, fzf, eza, bat, ripgrep, fd, lazygit, delta, PSReadLine, PSFzf | Catppuccin Mocha theme, **Projects** and **Claude** dropdowns in the new-tab menu, prompt, shell profile with shortcuts, lazygit theme |
| **Git** | Git, GitHub CLI | Asks for name/email if missing, `main` default branch, prune on fetch, auto upstream on push, zdiff3 conflicts, delta diffs |
| **Claude Code** | Claude Code (official installer), Node.js LTS | Status line, Windows notifications when Claude finishes or needs you, `/commit` command |

### Minimum versions

| Tool | Min | | Tool | Min |
|---|---|---|---|---|
| PowerShell | 7.4 | | bat | 0.25 |
| Windows Terminal | 1.18 | | ripgrep | 14.0 |
| Git | 2.35 | | fd | 9.0 |
| Node.js | 18 | | lazygit | 0.40 |
| starship | 1.20 | | delta | 0.18 |
| zoxide | 0.9 | | PSReadLine | 2.3 |
| fzf | 0.50 | | PSFzf | 2.5 |
| eza | 0.18 | | | |

Tools installed some other way (not scoop) that are too old get a warning with their path instead of a second copy.

## Options

```powershell
# pick components without the menu
.\install.ps1 -Components Terminal,Git
# everything, no questions
.\install.ps1 -All -Yes
# only check versions and write configs, install nothing
.\install.ps1 -SkipInstall
# try it out: write every config into a test folder
.\install.ps1 -SandboxRoot C:\temp\te-test -All -Yes
```

With the one-liner, pass options like this:

```powershell
& ([scriptblock]::Create((irm https://raw.githubusercontent.com/AlexTzamalis/Terminal-Essentials/main/install.ps1))) -Components Terminal -Yes
```

## After installing

Open a **new** Windows Terminal window and type `cheats` for every shortcut. The highlights:

| Shortcut | What it does |
|---|---|
| `go` / `Ctrl+G` | Menu of your project folders (type to filter, Right to step into subfolders) |
| `go star`, `go cpp voxel` | Jump to a bookmark, or a subfolder of one |
| `z <word>` | Jump to any folder you visited before |
| `Ctrl+T` / `Ctrl+R` / `Alt+C` | Fuzzy find a file / history / folder |
| `fe`, `frg <text>` | Find a file or text and open it in VS Code |
| `ll`, `lt`, `cat` | Listing with icons and git status, tree view, syntax highlighting |
| `gs gd ga gc gp gl lg` | Git status, diff, add, commit, push, log, lazygit |
| `gcn "msg"` | Numbered commit `[#NNN]: msg` |
| `cla star -c` | Start Claude Code in a project (and continue the last chat) |
| `jdk 21`, `gw build` | Switch Java for this tab, run the Gradle wrapper from anywhere |
| `ports`, `killport 8080` | Who is listening, free a port |
| `Ctrl+Shift+Space` | New-tab menu with the Projects and Claude folders |

## Customize

- **Folders:** `go add <name>` bookmarks the current folder, `go edit` opens `~/.go-folders.json`. Each entry can have a `label`, `icon` (Segoe Fluent code like `E943`), `color` and `claude: true/false`. Run the installer again to refresh the Terminal dropdowns.
- **Prompt:** `~/.config/starship.toml`
- **Shell:** `Documents\PowerShell\terminal-essentials\profile.ps1` (replaced on re-install; put your own additions in `Documents\PowerShell\profile.ps1` below the loader line).
- **Turn it off for one session:** `$env:TERMINAL_ESSENTIALS_OFF = 1; pwsh`
- **Notifications always (even while a terminal is focused):** set the user environment variable `CLAUDE_NOTIFY_ALWAYS=1`.

## Undo

Every changed file has a `*.bak-<timestamp>` copy next to it: Windows Terminal `settings.json`, `~/.claude/settings.json`, your profile, `starship.toml`. Restore the one you want, or remove the two loader lines from `Documents\PowerShell\profile.ps1` to turn off the shell part. Tools can be removed with `scoop uninstall <name>`.
