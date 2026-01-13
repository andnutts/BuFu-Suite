$root = "C:\Users\Boss\App"

# Helper
function Ensure-Dir($path) {
    if (-not (Test-Path $path)) {
        New-Item -ItemType Directory -Path $path | Out-Null
    }
}

function Ensure-File($path, $content = "") {
    if (-not (Test-Path $path)) {
        New-Item -ItemType File -Path $path -Force | Out-Null
        if ($content -ne "") {
            Set-Content $path $content
        }
    }
}

# ============================
# 1. Core Directory Structure
# ============================
$dirs = @(
    "$root\config",
    "$root\config\profiles",
    "$root\core",
    "$root\core\TUI",
    "$root\core\Utils",
    "$root\plugins",
    "$root\plugins\PowerShell",
    "$root\plugins\DotNet",
    "$root\scripts",
    "$root\scripts\maintenance",
    "$root\scripts\export",
    "$root\tests"
)

foreach ($d in $dirs) { Ensure-Dir $d }

# ============================
# 2. Core Files
# ============================
Ensure-File "$root\core\UnifiedMenu.ps1" "# Unified Menu Entry Point"
Ensure-File "$root\core\MenuEngine.psm1" "# Plugin Loader Module"
Ensure-File "$root\core\TUI\PowerTreeDashboard.ps1" "# Terminal.Gui Dashboard"
Ensure-File "$root\core\Utils\ConfigMerge.ps1" "# Config Merge Engine"
Ensure-File "$root\core\Utils\PostMigrationValidator.ps1" "# Repo Validator"

# ============================
# 3. Config Files
# ============================
Ensure-File "$root\config\app.config.json" "{}"
Ensure-File "$root\config\powertree.config.json" "{}"
Ensure-File "$root\config\profiles\default.json" "{}"

# ============================
# 4. PowerShell Plugins
# ============================
Ensure-Dir "$root\plugins\PowerShell\PowerTree-Config"
Ensure-File "$root\plugins\PowerShell\PowerTree-Config\PowerTree-Config.psd1" "# PSD1"
Ensure-File "$root\plugins\PowerShell\PowerTree-Config\PowerTree-Config.psm1" "# PSM1"
Ensure-File "$root\plugins\PowerShell\PowerTree-Config\Edit-PowerTreeConfig.ps1" "# Editor"
Ensure-File "$root\plugins\PowerShell\PowerTree-Config\manifest.json" "{}"

Ensure-Dir "$root\plugins\PowerShell\TfmUpgrade"
Ensure-File "$root\plugins\PowerShell\TfmUpgrade\TfmUpgrade.plugin.ps1" "# Plugin"
Ensure-File "$root\plugins\PowerShell\TfmUpgrade\TfmUpgrade.config.json" "{}"

# Example plugins
Ensure-File "$root\plugins\PowerShell\ExampleStatusPanel.ps1"
Ensure-File "$root\plugins\PowerShell\MyAwesomePlugin.ps1"
Ensure-File "$root\plugins\PowerShell\New-Plugin.ps1"
Ensure-File "$root\plugins\PowerShell\ProfileQuickSelect.ps1"
Ensure-File "$root\plugins\PowerShell\ThemeDesigner.ps1"

# ============================
# 5. DotNet Plugins
# ============================
Ensure-Dir "$root\plugins\DotNet\TfmUpgrade"
Ensure-File "$root\plugins\DotNet\TfmUpgrade\plugin.json" "{}"
Ensure-File "$root\plugins\DotNet\TfmUpgrade\TfmUpgrade.csproj" "<Project></Project>"

# ============================
# 6. Scripts
# ============================
Ensure-File "$root\scripts\maintenance\Upgrade-TFM.ps1" "# Upgrade Script"
Ensure-File "$root\scripts\export\Export-ProjectTree.ps1" "# Export Tree Script"

# ============================
# 7. Tests
# ============================
Ensure-File "$root\tests\PowerTree.Tests.ps1" "# Tests"
Ensure-File "$root\tests\Menu.Tests.ps1" "# Tests"
Ensure-File "$root\tests\Config.Tests.ps1" "# Tests"

Write-Host "All directories and files created."
