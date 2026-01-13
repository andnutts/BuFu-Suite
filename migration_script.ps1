$Root = "C:\Users\Boss\App"

Write-Host "=== ESP Suite Migration Script ===" -ForegroundColor Cyan

function Ensure-Dir($path) {
    if (-not (Test-Path $path)) {
        New-Item -ItemType Directory -Path $path | Out-Null
        Write-Host "Created: $path"
    }
}

# -------------------------------
# 1. Create new folder structure
# -------------------------------
$dirs = @(
    "$Root\config",
    "$Root\config\profiles",
    "$Root\core",
    "$Root\core\TUI",
    "$Root\core\Utils",
    "$Root\plugins\PowerShell",
    "$Root\plugins\DotNet",
    "$Root\scripts\maintenance",
    "$Root\scripts\export",
    "$Root\tests"
)

foreach ($d in $dirs) { Ensure-Dir $d }

# -------------------------------
# 2. Move configs
# -------------------------------
$ConfigMap = @{
    "config.json" = "config\app.config.json"
    "powertree.config.json" = "config\powertree.config.json"
}

foreach ($key in $ConfigMap.Keys) {
    $src = Join-Path $Root $key
    $dst = Join-Path $Root $ConfigMap[$key]

    if ((Test-Path $src) -and (-not (Test-Path $dst))) {
        Move-Item $src $dst
        Write-Host "Moved config: $key → $($ConfigMap[$key])"
    }
}

# -------------------------------
# 3. Move PowerShell plugins
# -------------------------------
$PSPluginRoot = "$Root\plugins\PowerShell"

$PowerShellPlugins = @(
    "ExampleStatusPanel.ps1",
    "MyAwesomePlugin.ps1",
    "New-Plugin.ps1",
    "New-Plugin.ps1.bak",
    "ProfileQuickSelect.ps1",
    "ThemeDesigner.ps1"
)

foreach ($p in $PowerShellPlugins) {
    $src = "$Root\plugins\$p"
    if (Test-Path $src) {
        Move-Item $src $PSPluginRoot -Force
        Write-Host "Moved PowerShell plugin: $p"
    }
}

# -------------------------------
# 4. Move PowerTree-Config plugin
# -------------------------------
$PTCsrc = "$Root\plugins\powertree-config"
$PTCdst = "$Root\plugins\PowerShell\PowerTree-Config"

if ((Test-Path $PTCsrc) -and (-not (Test-Path $PTCdst))) {
    Move-Item $PTCsrc $PTCdst
    Write-Host "Moved PowerTree-Config plugin"
}

# -------------------------------
# 5. Move PowerShell TfmUpgrade plugin
# -------------------------------
$TFMsrc = "$Root\plugins\TfmUpgrade"
$TFMdst = "$Root\plugins\PowerShell\TfmUpgrade"

if ((Test-Path $TFMsrc) -and (-not (Test-Path $TFMdst))) {
    Move-Item $TFMsrc $TFMdst
    Write-Host "Moved PowerShell TfmUpgrade plugin"
}

# -------------------------------
# 6. Move .NET plugin
# -------------------------------
$DotNetSrc = "$Root\myproj\plugins\TfmUpgrade"
$DotNetDst = "$Root\plugins\DotNet\TfmUpgrade"

if ((Test-Path $DotNetSrc) -and (-not (Test-Path $DotNetDst))) {
    Move-Item $DotNetSrc $DotNetDst
    Write-Host "Moved .NET TfmUpgrade plugin"
}

# -------------------------------
# 7. Move scripts
# -------------------------------
$ScriptMap = @{
    "Scripts\Upgrade-TFM.ps1" = "scripts\maintenance\Upgrade-TFM.ps1"
}

foreach ($key in $ScriptMap.Keys) {
    $src = Join-Path $Root $key
    $dst = Join-Path $Root $ScriptMap[$key]

    if ((Test-Path $src) -and (-not (Test-Path $dst))) {
        Move-Item $src $dst
        Write-Host "Moved script: $key → $($ScriptMap[$key])"
    }
}

# -------------------------------
# 8. Cleanup empty folders
# -------------------------------
Get-ChildItem $Root -Directory -Recurse |
    Where-Object { @(Get-ChildItem $_.FullName -Recurse -Force).Count -eq 0 } |
    Remove-Item -Force -Recurse

Write-Host "`nMigration complete." -ForegroundColor Green
