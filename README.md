<div align="center">

# Terminal Essentials

**Set up a new Windows PC in one command.**<br>
Pick your apps, then get PowerShell 7, a themed Windows Terminal, modern CLI tools, Git and Claude Code, all configured.

[![CI](https://github.com/AlexTzamalis/Terminal-Essentials/actions/workflows/ci.yml/badge.svg)](https://github.com/AlexTzamalis/Terminal-Essentials/actions/workflows/ci.yml)
[![Release](https://img.shields.io/github/v/release/AlexTzamalis/Terminal-Essentials?color=cba6f7)](https://github.com/AlexTzamalis/Terminal-Essentials/releases/latest)
[![License: MIT](https://img.shields.io/badge/license-MIT-89b4fa)](LICENSE)
![Windows 10 and 11](https://img.shields.io/badge/Windows-10%20%7C%2011-94e2d5)

<img src="docs/assets/menu.svg" alt="The app picker: a checklist of browsers, chat, utilities, media, gaming and developer apps" width="760">

</div>

## Install

Open **PowerShell** and run:

```powershell
irm https://raw.githubusercontent.com/AlexTzamalis/Terminal-Essentials/main/install.ps1 | iex
```

No terminal? Download **`setup.cmd`** from the [latest release](https://github.com/AlexTzamalis/Terminal-Essentials/releases/latest) and double-click it.

Pick what you want, check the list of what it found on your PC, then confirm. Anything already installed is left alone, so it is safe to run again.

## What you get

| | |
|---|---|
| **Apps** | Brave, Chrome, Firefox, Discord, 7-Zip, ShareX, VLC, Steam, VS Code, Visual Studio 2026, JetBrains Toolbox, Python 3.15 and 3.7. You pick which ones. |
| **Terminal** | Catppuccin theme, Nerd Font, Starship prompt, project folders in the new-tab menu, fzf, zoxide, eza, bat, ripgrep, fd, lazygit |
| **Git** | Git, GitHub CLI, delta diffs, sensible defaults |
| **Claude Code** | Claude Code with a status line, desktop notifications and a `/commit` command |
| **PowerShell 7** | The latest PowerShell, which everything above runs on |

After the Terminal setup, open a new Windows Terminal window and type `cheats` to see every shortcut.

## Without the menu

```powershell
.\install.ps1 -Apps brave,discord,7zip,vscode -Yes   # just these apps
.\install.ps1 -Components Terminal,Git -Yes          # just these parts
.\install.ps1 -All -Yes -Apps 7zip                   # everything, no questions
```

From the one-liner, pass the same options like this:

```powershell
& ([scriptblock]::Create((irm https://raw.githubusercontent.com/AlexTzamalis/Terminal-Essentials/main/install.ps1))) -Apps brave,7zip -Yes
```

All options, app keys and pinning a version: [docs/options.md](docs/options.md)

## Safe by default

- Looks first. It lists what is already installed, with versions and paths, and asks before changing anything.
- Never installs over an existing copy. Apps you already have are skipped, and tools installed some other way are left alone.
- Backs up every file it changes as `*.bak-<timestamp>`. See [undo](docs/configuration.md#undo).
- Installs from official sources only: winget, Scoop and the PowerShell Gallery.
- `-SandboxRoot <folder>` writes every config into a test folder and installs nothing.

## Docs

- [Shortcuts and commands](docs/shortcuts.md)
- [Options](docs/options.md)
- [Configuration and undo](docs/configuration.md)
- [Contributing](CONTRIBUTING.md), which covers adding an app

## License

[MIT](LICENSE)
