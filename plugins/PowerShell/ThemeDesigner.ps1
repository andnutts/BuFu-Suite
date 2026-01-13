param()

# ThemeDesigner plugin
# Provides a theme editor via command palette:
#   - "Theme: Edit Theme"
# Also shows a small hint panel in the TUI.

if (-not $Global:Config) {
    # Expect Load-Config already ran in Mount-Rclone.ps1
    return
}

# Helper references from main script (assumed to exist):
#   - Load-Config
#   - Save-Config
#   - Get-Theme
#   - Get-TuiTheme
#   - Apply-ThemeToConsole

# Read plugin-specific config (optional)
$cfg = $Global:Config.plugins.ThemeDesigner

if ($cfg -and $cfg.enabled -eq $false) {
    return
}

function Invoke-ThemeEditor {
    # Core interactive editor (console-based, fzf + Read-Host)
    $config = Load-Config

    if (-not $config.themes) {
        $config | Add-Member -Name themes -Value ([pscustomobject]@{}) -MemberType NoteProperty
    }

    $themeNames = $config.themes.PSObject.Properties.Name
    if (-not $themeNames -or $themeNames.Count -eq 0) {
        # Seed a default theme if none exist
        $config.themes | Add-Member -Name "dark" -Value ([pscustomobject]@{
            consoleForeground = "Gray"
            consoleBackground = "Black"
            tui = [pscustomobject]@{
                windowTitle = "White"
                label       = "Gray"
                input       = "White"
                button      = "Cyan"
                accent      = "Yellow"
            }
        }) -MemberType NoteProperty
        $themeNames = @("dark")
    }

    Write-Host "`n=== Theme Designer ===" -ForegroundColor Cyan

    # Choose theme
    if (Test-FzfAvailable) {
        $selectionItems = @("** New Theme **") + $themeNames
        $sel = $selectionItems | fzf --prompt "Theme> "
    } else {
        Write-Host "Available themes:" -ForegroundColor Cyan
        $idx = 0
        Write-Host "[N] ** New Theme **"
        foreach ($t in $themeNames) {
            Write-Host "[$idx] $t"
            $idx++
        }
        $input = Read-Host "Select index or 'N' for new"
        if ($input -match '^[Nn]$') {
            $sel = "** New Theme **"
        } elseif ($input -match '^\d+$' -and [int]$input -lt $themeNames.Count) {
            $sel = $themeNames[[int]$input]
        } else {
            Write-Warning "Invalid selection."
            return
        }
    }

    if (-not $sel) { return }

    $isNew = $false
    if ($sel -eq "** New Theme **") {
        $isNew = $true
        $newName = Read-Host "Enter new theme name"
        if ([string]::IsNullOrWhiteSpace($newName)) {
            Write-Warning "Theme name required."
            return
        }
        $themeName = $newName
        if ($config.themes.$themeName) {
            Write-Warning "Theme '$themeName' already exists."
            return
        }

        # Start from current theme as base
        $baseTheme = Get-Theme
        $themeObj = [pscustomobject]@{
            consoleForeground = $baseTheme.consoleForeground
            consoleBackground = $baseTheme.consoleBackground
            tui = [pscustomobject]@{
                windowTitle = $baseTheme.tui.windowTitle
                label       = $baseTheme.tui.label
                input       = $baseTheme.tui.input
                button      = $baseTheme.tui.button
                accent      = $baseTheme.tui.accent
            }
        }
    } else {
        $themeName = $sel
        $themeObj = $config.themes.$themeName
        if (-not $themeObj) {
            Write-Warning "Theme '$themeName' not found."
            return
        }
        if (-not $themeObj.tui) {
            $themeObj | Add-Member -Name tui -Value ([pscustomobject]@{
                windowTitle = "White"
                label       = "Gray"
                input       = "White"
                button      = "Cyan"
                accent      = "Yellow"
            }) -MemberType NoteProperty
        }
    }

    Write-Host "`nEditing theme: $themeName" -ForegroundColor Yellow
    Write-Host "Press Enter to keep current value." -ForegroundColor DarkGray

    # Helper for editing a single property
    function Edit-ColorProperty {
        param(
            [string]$Label,
            [string]$Current
        )
        $prompt = "$Label [$Current]"
        $val = Read-Host $prompt
        if ([string]::IsNullOrWhiteSpace($val)) {
            return $Current
        }
        return $val
    }

    # Console colors
    $themeObj.consoleForeground = Edit-ColorProperty -Label "consoleForeground" -Current $themeObj.consoleForeground
    $themeObj.consoleBackground = Edit-ColorProperty -Label "consoleBackground" -Current $themeObj.consoleBackground

    # TUI colors
    $themeObj.tui.windowTitle = Edit-ColorProperty -Label "tui.windowTitle" -Current $themeObj.tui.windowTitle
    $themeObj.tui.label       = Edit-ColorProperty -Label "tui.label"       -Current $themeObj.tui.label
    $themeObj.tui.input       = Edit-ColorProperty -Label "tui.input"       -Current $themeObj.tui.input
    $themeObj.tui.button      = Edit-ColorProperty -Label "tui.button"      -Current $themeObj.tui.button
    $themeObj.tui.accent      = Edit-ColorProperty -Label "tui.accent"      -Current $themeObj.tui.accent

    # Write back
    if ($isNew) {
        $config.themes | Add-Member -Name $themeName -Value $themeObj -MemberType NoteProperty
    } else {
        $config.themes.$themeName = $themeObj
    }

    # Ask whether to set as default
    $makeDefault = Read-Host "Set '$themeName' as default theme (y/N)"
    if ($makeDefault -match '^[Yy]') {
        $config.defaults.theme = $themeName
    }

    Save-Config -Config $config

    Write-Host "`nTheme '$themeName' saved to config.json." -ForegroundColor Green

    # Re-apply console theme immediately (TUI must be restarted to fully apply)
    Apply-ThemeToConsole
    Write-Host "Console theme updated. Restart TUI to fully apply TUI colors." -ForegroundColor DarkGray
}

$PluginUI = @{
    Name = "ThemeDesigner"

    AddPanels = {
        param($Window)

        # Simple hint label in the TUI
        try {
            $label = New-Object Terminal.Gui.Label "[ThemeDesigner] Use Command Palette: 'Theme: Edit Theme'"
            $label.X = 1
            $label.Y = 14
            $Window.Add($label)
        } catch {
            # If Terminal.Gui types not available yet, ignore
        }
    }

    AddMenuItems = {
        param($Window)
        # Optionally, you could pop a message box here, but keeping it minimal.
    }

    AddCommands = {
        param([ref]$Commands)
        $Commands.Value += "Theme: Edit Theme"
    }

    InvokeCommand = {
        param($CommandName)

        if ($CommandName -eq "Theme: Edit Theme") {
            Invoke-ThemeEditor
            return $true
        }

        return $false
    }
}

if (-not $Global:LoadedPlugins) {
    $Global:LoadedPlugins = @()
}
$Global:LoadedPlugins += $PluginUI
