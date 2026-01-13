param(
    [Parameter(Mandatory)]
    [string]$Name
)

# Normalize name to a safe identifier (no spaces)
$pluginId   = ($Name -replace '[^A-Za-z0-9_]', '')
$pluginFile = "$pluginId.ps1"
$pluginPath = Join-Path $PSScriptRoot $pluginFile

if (Test-Path $pluginPath) {
    Write-Warning "Plugin already exists: $pluginPath"
    exit 1
}

$script = @"
param()

# Auto-generated plugin: $pluginId
# Edit this file to implement your plugin logic.
# Contract:
#   - Name: plugin identifier (used in config.plugins.<Name>)
#   - AddPanels(\$Window): add Terminal.Gui controls to main TUI window
#   - AddMenuItems(\$Window): attach plugin-specific menu actions
#   - AddCommands([ref]\$Commands): add command palette entries
#   - InvokeCommand(\$CommandName): handle a palette command, return \$true if handled

if (-not \$Global:Config) {
    # Expect Load-Config has already run in Mount-Rclone.ps1
    return
}

# Read plugin-specific config (if present) from config.json
\$cfg = \$Global:Config.plugins.$pluginId

# Allow disabling via config:
#   "plugins": { "$pluginId": { "enabled": false } }
if (\$cfg -and \$cfg.enabled -eq \$false) {
    return
}

\$PluginUI = @{
    Name = "$pluginId"

    AddPanels = {
        param(\$Window)

        # Example: add a label using current theme-aware defaults
        # NOTE: Terminal.Gui colors are handled by the main TUI;
        # this is just a structural example.
        \$label = New-Object Terminal.Gui.Label "$pluginId loaded"
        \$label.X = 1
        \$label.Y = 14
        \$Window.Add(\$label)
    }

    AddPanels = {
        param(\$Window)

        # Access theme if needed:
        # $theme    = Get-Theme
        # $tuiTheme = Get-TuiTheme
        # Use these to decide layout or text, etc.

        \$label = New-Object Terminal.Gui.Label "$pluginId loaded"
        \$label.X = 1
        \$label.Y = 14
        \$Window.Add(\$label)
    }

    AddMenuItems = {
        param(\$Window)
        # Example: show a simple message box
        # [Terminal.Gui.MessageBox]::Query("$pluginId","Hello from $pluginId", @("OK")) | Out-Null
    }

    AddCommands = {
        param([ref]\$Commands)
        # Add to command palette
        # \$Commands.Value += "${pluginId}: Say Hello"
    }

    InvokeCommand = {
        param(\$CommandName)

        switch (\$CommandName) {
            # "${pluginId}: Say Hello" {
            #     Write-Host "Hello from $pluginId plugin." -ForegroundColor Cyan
            #     return \$true
            # }
        }

        return \$false
    }
}

# Register plugin
if (-not \$Global:LoadedPlugins) {
    \$Global:LoadedPlugins = @()
}
\$Global:LoadedPlugins += \$PluginUI
"@

$script | Set-Content -Path $pluginPath -Encoding UTF8

Write-Host "Plugin created: $pluginPath" -ForegroundColor Green
Write-Host ""
Write-Host "Add config (optional) under 'plugins.$pluginId' in config.json, e.g.:"
Write-Host @"
  "plugins": {
    "$pluginId": {
      "enabled": true
    }
  }
"@
