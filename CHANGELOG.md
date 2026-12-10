# Changelog

All notable changes to this project are listed here. Versions follow [Semantic Versioning](https://semver.org).

## [1.1.0] - 2026-12-10

### Added
- **Python:** Python 3.15 and Python 3.7 in the app picker. They install side by side, and an existing `python` on PATH is never replaced.
- **Checked this PC:** before changing anything, the installer lists what it found (version and path), what it will install or update and what it leaves alone, then asks to continue.
- Apps already on the PC are locked in the picker with their version, and are never reinstalled. Microsoft Store copies count too.

### Fixed
- A leftover Enter (e.g. from pasting the one-liner) answered the first menu straight away and selected every component. Keys typed before a menu appears are now ignored.
- With no keyboard input available, the menus no longer fall back to "everything". They stop and explain how to pass options instead.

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

[1.1.0]: https://github.com/AlexTzamalis/Terminal-Essentials/releases/tag/v1.1.0
[1.0.0]: https://github.com/AlexTzamalis/Terminal-Essentials/releases/tag/v1.0.0
