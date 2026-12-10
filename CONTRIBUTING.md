# Contributing

Issues and pull requests are welcome.

## Add an app

Add one line to [`config/apps.json`](config/apps.json):

```json
{ "key": "obsidian", "name": "Obsidian", "category": "Notes", "winget": "Obsidian.Obsidian", "detect": "^Obsidian", "description": "markdown notes" }
```

| Field | Meaning |
|---|---|
| `key` | Short lowercase name used with `-Apps` |
| `winget` | Exact winget ID. Check it with `winget show --id <ID> -e`. |
| `detect` | Regex matched against the program's name in Settings > Apps, used to tell whether it is already installed |
| `note` | Optional. Shown after install, e.g. a first step the user still has to do. |

Keep the list to well-known, widely used apps.

## Before opening a PR

The installer must keep working on Windows PowerShell 5.1, because that is what a fresh PC starts with.

```powershell
Invoke-ScriptAnalyzer -Path . -Recurse -Settings ./PSScriptAnalyzerSettings.psd1
.\install.ps1 -SandboxRoot $env:TEMP\te-test -All -Yes -Apps 7zip           # PowerShell 7
powershell -File .\install.ps1 -SandboxRoot $env:TEMP\te-test5 -All -Yes    # Windows PowerShell 5.1
```

CI runs the same checks on every pull request.
