# Options

| Option | What it does |
|---|---|
| `-Components <list>` | Pick parts without the menu: `PowerShell`, `Terminal`, `Git`, `Claude`, `Apps` |
| `-Apps <list>` | Apps to install, by key (see below). Adds the Apps part on its own. |
| `-All` | Every part, no menu. Apps are only installed when listed with `-Apps`. |
| `-Yes` | Ask nothing, including the final "Continue?". On its own it means every part. |
| `-SkipInstall` | Only check versions and write configs. Installs nothing. |
| `-SandboxRoot <folder>` | Dry run: write every config into this folder and install nothing. |
| `-Ref <branch or tag>` | Version to download when started from the one-liner (default `main`) |

The installer exits with code `1` if any step failed, so you can use it in scripts.

## App keys

| Key | App | winget ID |
|---|---|---|
| `brave` | Brave | `Brave.Brave` |
| `chrome` | Google Chrome | `Google.Chrome` |
| `firefox` | Firefox | `Mozilla.Firefox` |
| `discord` | Discord | `Discord.Discord` |
| `7zip` | 7-Zip | `7zip.7zip` |
| `sharex` | ShareX | `ShareX.ShareX` |
| `vlc` | VLC | `VideoLAN.VLC` |
| `steam` | Steam | `Valve.Steam` |
| `vscode` | VS Code | `Microsoft.VisualStudioCode` |
| `visualstudio` | Visual Studio 2026 Community | `Microsoft.VisualStudio.Community` |
| `jetbrains` | JetBrains Toolbox | `JetBrains.Toolbox` |
| `python` | Python 3.15 | `Python.Python.3.15` |
| `python37` | Python 3.7 (end of life) | `Python.Python.3.7` |

The winget ID also works as a key. Visual Studio installs without workloads, so add them afterwards in the Visual Studio Installer. JetBrains Toolbox installs and updates any JetBrains IDE.

**Python:** both versions can sit side by side, and `py -3.15` or `py -3.7` picks one. Python 3.15 goes on PATH only if this PC has no Python yet, so an existing `python` command keeps working as before. Python 3.7 never goes on PATH and never replaces a newer `py` launcher. Only pick 3.7 for old projects that need it, because it gets no security fixes.

## Pin a version

The one-liner always starts from `main`. To run a specific release:

```powershell
& ([scriptblock]::Create((irm https://raw.githubusercontent.com/AlexTzamalis/Terminal-Essentials/main/install.ps1))) -Ref v1.1.0
```

## Minimum versions

Older installs are upgraded. Tools installed some other way (not by Scoop) get a warning with their path instead of a second copy.

| Tool | Min | Tool | Min |
|---|---|---|---|
| PowerShell | 7.4 | bat | 0.25 |
| Windows Terminal | 1.18 | ripgrep | 14.0 |
| Git | 2.35 | fd | 9.0 |
| Node.js | 18 | lazygit | 0.40 |
| starship | 1.20 | delta | 0.18 |
| zoxide | 0.9 | PSReadLine | 2.3 |
| fzf | 0.50 | PSFzf | 2.5 |
| eza | 0.18 | | |
