function Edit-PowerTreeConfig {
    [CmdletBinding()]
    param(
        [string]$ConfigPath = "$PSScriptRoot\powertree.config.json"
    )

    if (-not (Test-Path $ConfigPath)) {
        Write-Warning "Config file not found. Creating a new one."
        '{}' | Set-Content $ConfigPath
    }

    $config = Get-Content $ConfigPath -Raw | ConvertFrom-Json -Depth 20

    function Edit-List($list, $label) {
        Write-Host "`nEditing $label (comma-separated, blank to clear):"
        $input = Read-Host "Current: $($list -join ', ')"
        if ($input -eq "") { return @() }
        return $input.Split(",") | ForEach-Object { $_.Trim() }
    }

    function Edit-Boolean($value, $label) {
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
                Write-Host "`n--- FileSystem ---"
                $fs = $config.FileSystem

                $fs.ExcludeDirectories = Edit-List $fs.ExcludeDirectories "ExcludeDirectories"
                $fs.UseGitIgnore = Edit-Boolean $fs.UseGitIgnore "UseGitIgnore"
                $fs.MaxDepth = Edit-Int $fs.MaxDepth "MaxDepth"

                $fs.Files.IncludeExtensions = Edit-List $fs.Files.IncludeExtensions "Files.IncludeExtensions"
                $fs.Files.ExcludeExtensions = Edit-List $fs.Files.ExcludeExtensions "Files.ExcludeExtensions"
                $fs.Files.FileSizeMinimum = Edit-String $fs.Files.FileSizeMinimum "Files.FileSizeMinimum"
                $fs.Files.FileSizeMaximum = Edit-String $fs.Files.FileSizeMaximum "Files.FileSizeMaximum"

                $fs.HumanReadableSizes = Edit-Boolean $fs.HumanReadableSizes "HumanReadableSizes"
                $fs.Sorting.SortFolders = Edit-Boolean $fs.Sorting.SortFolders "Sorting.SortFolders"
                $fs.Sorting.By = Edit-String $fs.Sorting.By "Sorting.By"
            }

            "2" {
                Write-Host "`n--- Shared ---"
                $sh = $config.Shared

                $sh.OpenOutputFileOnFinish = Edit-Boolean $sh.OpenOutputFileOnFinish "OpenOutputFileOnFinish"
                $sh.ShowConfigurations = Edit-Boolean $sh.ShowConfigurations "ShowConfigurations"
                $sh.ShowExecutionStats = Edit-Boolean $sh.ShowExecutionStats "ShowExecutionStats"
                $sh.LineStyle = Edit-String $sh.LineStyle "LineStyle"
                $sh.ShowConnectorLines = Edit-Boolean $sh.ShowConnectorLines "ShowConnectorLines"
            }

            "3" {
                Write-Host "`n--- Registry ---"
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

    $config | ConvertTo-Json -Depth 20 | Set-Content $ConfigPath
    Write-Host "Config saved to $ConfigPath" -ForegroundColor Green
}
