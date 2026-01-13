# ============================
# PowerTree Config Module
# ============================

$Global:PowerTreeConfigPath = "$PSScriptRoot\powertree.config.json"

function Get-PowerTreeConfig {
    if (-not (Test-Path $Global:PowerTreeConfigPath)) {
        '{}' | Set-Content $Global:PowerTreeConfigPath
    }
    Get-Content $Global:PowerTreeConfigPath -Raw | ConvertFrom-Json -Depth 20
}

function Save-PowerTreeConfig($config) {
    $config | ConvertTo-Json -Depth 20 | Set-Content $Global:PowerTreeConfigPath
}

# ----------------------------
# 1. Config Schema Validator
# ----------------------------
function Validate-PowerTreeConfig {
    param(
        [Parameter(Mandatory)]
        $Config
    )

    $errors = @()

    if (-not $Config.FileSystem) { $errors += "Missing: FileSystem" }
    if (-not $Config.Shared)     { $errors += "Missing: Shared" }
    if (-not $Config.Registry)   { $errors += "Missing: Registry" }

    if ($Config.FileSystem.MaxDepth -lt -1) {
        $errors += "FileSystem.MaxDepth cannot be less than -1"
    }

    if ($Config.Registry.MaxDepth -lt -1) {
        $errors += "Registry.MaxDepth cannot be less than -1"
    }

    if ($errors.Count -gt 0) {
        Write-Host "❌ Config validation failed:" -ForegroundColor Red
        $errors | ForEach-Object { Write-Host " - $_" }
        return $false
    }

    Write-Host "✔ Config is valid" -ForegroundColor Green
    return $true
}

# ----------------------------
# 2. Interactive Config Editor
# ----------------------------
function Edit-PowerTreeConfig {
    $config = Get-PowerTreeConfig

    function Edit-List($list, $label) {
        Write-Host "`nEditing $label (comma-separated, blank to clear):"
        $input = Read-Host "Current: $($list -join ', ')"
        if ($input -eq "") { return @() }
        return $input.Split(",") | ForEach-Object { $_.Trim() }
    }

    function Edit-Bool($value, $label) {
        $input = Read-Host "$label (true/false) [Current: $value]"
        if ($input -eq "") { return $value }
        return [bool]$input
    }

    function Edit-String($value, $label) {
        $input = Read-Host "$label [Current: $value]"
        if ($input -eq "") { return $value }
        return $input
    }

    function Edit-Int($value, $label) {
        $input = Read-Host "$label [Current: $value]"
        if ($input -eq "") { return $value }
        return [int]$input
    }

    while ($true) {
        Write-Host "`n=== PowerTree Config Editor ===" -ForegroundColor Cyan
        Write-Host "1. FileSystem"
        Write-Host "2. Shared"
        Write-Host "3. Registry"
        Write-Host "4. Presets"
        Write-Host "0. Save & Exit"

        switch (Read-Host ">") {

            "1" {
                $fs = $config.FileSystem
                $fs.ExcludeDirectories = Edit-List $fs.ExcludeDirectories "ExcludeDirectories"
                $fs.UseGitIgnore = Edit-Bool $fs.UseGitIgnore "UseGitIgnore"
                $fs.MaxDepth = Edit-Int $fs.MaxDepth "MaxDepth"

                $fs.Files.IncludeExtensions = Edit-List $fs.Files.IncludeExtensions "Files.IncludeExtensions"
                $fs.Files.ExcludeExtensions = Edit-List $fs.Files.ExcludeExtensions "Files.ExcludeExtensions"
                $fs.Files.FileSizeMinimum = Edit-String $fs.Files.FileSizeMinimum "Files.FileSizeMinimum"
                $fs.Files.FileSizeMaximum = Edit-String $fs.Files.FileSizeMaximum "Files.FileSizeMaximum"

                $fs.HumanReadableSizes = Edit-Bool $fs.HumanReadableSizes "HumanReadableSizes"
                $fs.Sorting.SortFolders = Edit-Bool $fs.Sorting.SortFolders "Sorting.SortFolders"
                $fs.Sorting.By = Edit-String $fs.Sorting.By "Sorting.By"
            }

            "2" {
                $sh = $config.Shared
                $sh.OpenOutputFileOnFinish = Edit-Bool $sh.OpenOutputFileOnFinish "OpenOutputFileOnFinish"
                $sh.ShowConfigurations = Edit-Bool $sh.ShowConfigurations "ShowConfigurations"
                $sh.ShowExecutionStats = Edit-Bool $sh.ShowExecutionStats "ShowExecutionStats"
                $sh.LineStyle = Edit-String $sh.LineStyle "LineStyle"
                $sh.ShowConnectorLines = Edit-Bool $sh.ShowConnectorLines "ShowConnectorLines"
            }

            "3" {
                $reg = $config.Registry
                $reg.ExcludeKeys = Edit-List $reg.ExcludeKeys "ExcludeKeys"
                $reg.MaxDepth = Edit-Int $reg.MaxDepth "Registry.MaxDepth"
            }

            "4" {
                Write-Host "`n--- Presets ---"
                $presetName = Read-Host "Preset name to edit or create"
                if (-not $config.Presets) { $config.Presets = @{} }
                if (-not $config.Presets[$presetName]) {
                    $config.Presets[$presetName] = @{}
                }

                Write-Host "Paste JSON for the preset (blank to cancel):"
                $json = Read-Host
                if ($json) {
                    $config.Presets[$presetName] = $json | ConvertFrom-Json -Depth 20
                }
            }

            "0" { break }
        }
    }

    if (Validate-PowerTreeConfig -Config $config) {
        Save-PowerTreeConfig $config
        Write-Host "✔ Config saved" -ForegroundColor Green
    }
}

# ----------------------------
# 3. fzf‑style Preset Selector
# ----------------------------
function Select-PowerTreePreset {
    $config = Get-PowerTreeConfig

    if (-not $config.Presets) {
        Write-Host "No presets defined." -ForegroundColor Yellow
        return
    }

    $preset = $config.Presets.Keys |
        fzf --prompt="Select PowerTree Preset > "

    if (-not $preset) { return }

    return $preset
}

# ----------------------------
# 4. TUI Profile Switcher
# ----------------------------
function Switch-PowerTreeProfile {
    $preset = Select-PowerTreePreset
    if (-not $preset) { return }

    $config = Get-PowerTreeConfig
    $selected = $config.Presets[$preset]

    Write-Host "Applying preset '$preset'..." -ForegroundColor Cyan

    $config.FileSystem = $selected.FileSystem
    $config.Shared     = $selected.Shared
    $config.Registry   = $selected.Registry

    Save-PowerTreeConfig $config

    Write-Host "✔ Profile switched to '$preset'" -ForegroundColor Green
}
