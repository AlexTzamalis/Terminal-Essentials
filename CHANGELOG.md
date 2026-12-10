# Changelog

All notable changes to this project are listed here. Versions follow [Semantic Versioning](https://semver.org).

## [1.0.0] - 2026-12-10

First public release.

### Added
- One-command installer (`irm ... | iex`) and a double-click `setup.cmd`, both working from Windows PowerShell 5.1 on a fresh PC.
- **Apps:** a picker for Brave, Chrome, Firefox, Discord, 7-Zip, ShareX, VLC, Steam, VS Code, Visual Studio 2026 and JetBrains Toolbox, installed with winget. Already installed apps are detected and skipped.
- **PowerShell 7:** installs or upgrades to the latest version.
- **Terminal:** Catppuccin Mocha theme, Hack Nerd Font, Starship prompt, Projects and Claude dropdowns in the new-tab menu, `go` folder jumper, fzf, zoxide, eza, bat, ripgrep, fd, lazygit, delta and a profile with shortcuts (`cheats`).
- **Git:** Git, GitHub CLI and sensible defaults that never overwrite your own settings.
- **Claude Code:** status line, Windows notifications and a `/commit` command.
- Version checks with minimum versions, backups of every changed file, `-SandboxRoot` dry runs and exit code `1` on failures.
- CI: PSScriptAnalyzer, app catalog checks and sandbox runs on PowerShell 7 and 5.1.

[1.0.0]: https://github.com/AlexTzamalis/Terminal-Essentials/releases/tag/v1.0.0
