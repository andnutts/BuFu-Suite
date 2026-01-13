# Rclone Mount Toolkit

A full‑featured, plugin‑driven PowerShell toolkit for mounting rclone remotes on Windows.

## Features

- Interactive launcher menu (fzf, TUI, simple prompts)
- Plugin‑ready architecture
- Config‑driven defaults and profiles (JSON/YAML)
- TUI dashboard (Terminal.Gui)
- fzf‑powered command palette
- Persistent mount installer (Task Scheduler)
- Optional system tray icon
- Extensible plugin system with UI hooks

## Requirements

- PowerShell 5+ or PowerShell 7+
- rclone installed and in PATH
- Optional:
  - `fzf.exe` for fuzzy menus
  - `Terminal.Gui.dll` for TUI dashboard

## Usage

Run with no parameters:

```powershell
.\Mount-Rclone.ps1
Run non‑interactive:

powershell
.\Mount-Rclone.ps1 -Remote HomeCloud -Drive X: -MountName HomeCloudDrive
Plugins
Plugins live in plugins/ and can add:

TUI panels

Menu items

Command palette entries

Custom actions

Use the plugin generator:

powershell
.\plugins\New-Plugin.ps1 MyPlugin
This creates:

Code
plugins/MyPlugin.ps1
Config
Edit config.json to define:

Defaults

Profiles

Plugin settings

Code

---

# ⚙️ **config.json**

```json
{
  "defaults": {
    "driveLetter": "X:",
    "mountNamePattern": "{remote}Drive",
    "uiMode": "tui",
    "profileOnLaunch": null
  },
  "profiles": {
    "HomeCloud": {
      "remote": "HomeCloud",
      "drive": "X:",
      "mountName": "HomeCloudDrive"
    },
    "WorkCloud": {
      "remote": "WorkCloud",
      "drive": "W:",
      "mountName": "WorkDrive"
    }
  },
  "plugins": {
    "ExampleStatusPanel": {
      "enabled": true,
      "labelY": 14
    },
    "ProfileQuickSelect": {
      "enabled": true,
      "showInLauncher": true
    }
  }
}