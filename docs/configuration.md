# Configuration

## What gets written where

| File | Part |
|---|---|
| Windows Terminal `settings.json` | Terminal: theme, font, default profile, Projects and Claude dropdowns. Your other settings are kept. |
| `Documents\PowerShell\terminal-essentials\` | Terminal: the shell profile and the `go` folder jumper |
| `Documents\PowerShell\profile.ps1` | Terminal: two loader lines are added. Your own lines stay. |
| `~\.config\starship.toml` | Terminal: the prompt |
| `%LOCALAPPDATA%\lazygit\config.yml` | Terminal: lazygit theme |
| `~\.go-folders.json` | Terminal: your folder bookmarks, created once from your code folders |
| `~\.gitconfig` | Git: defaults are set only where you have not chosen something yourself |
| `~\.claude\settings.json` | Claude Code: status line and notification hooks. Your other settings are kept. |
| `~\.claude\statusline.mjs`, `hooks\`, `skills\commit\` | Claude Code |

## Customize

- **Folders:** `go add <name>` bookmarks the current folder and `go edit` opens `~/.go-folders.json`. Each entry can have a `label`, `icon` (a Segoe Fluent code like `E943`), `color` and `claude: true/false`. Run the installer again to refresh the Terminal dropdowns.
- **Prompt:** edit `~/.config/starship.toml`.
- **Shell:** your own additions go in `Documents\PowerShell\profile.ps1` below the loader lines. The files in `terminal-essentials\` are replaced on every install.
- **Turn the profile off for one session:** `$env:TERMINAL_ESSENTIALS_OFF = 1; pwsh`
- **Claude notifications even while the terminal is focused:** set the user environment variable `CLAUDE_NOTIFY_ALWAYS=1`.

## Undo

Every changed file has a `*.bak-<timestamp>` copy next to it. Restore the one you want, or:

- **Shell:** remove the two loader lines from `Documents\PowerShell\profile.ps1`.
- **CLI tools:** `scoop uninstall <name>`
- **Apps:** `winget uninstall --id <winget ID>`, or use Windows Settings > Apps.
