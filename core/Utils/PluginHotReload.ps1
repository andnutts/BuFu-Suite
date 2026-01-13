$pluginRoot = Join-Path (Split-Path $PSScriptRoot -Parent) "..\plugins\PowerShell"

Write-Host "Watching PowerShell plugins for changes..." -ForegroundColor Cyan

$watcher = New-Object System.IO.FileSystemWatcher
$watcher.Path = $pluginRoot
$watcher.Filter = "*.psm1"
$watcher.IncludeSubdirectories = $true
$watcher.EnableRaisingEvents = $true

Register-ObjectEvent $watcher Changed -Action {
    param($sender, $eventArgs)

    $moduleName = Split-Path $eventArgs.FullPath -LeafBase
    Write-Host "Reloading plugin: $moduleName" -ForegroundColor Yellow

    Remove-Module $moduleName -ErrorAction SilentlyContinue
    Import-Module $eventArgs.FullPath -Force

    Write-Host "Plugin reloaded." -ForegroundColor Green
}

Write-Host "Hot‑reload engine active." -ForegroundColor Green
