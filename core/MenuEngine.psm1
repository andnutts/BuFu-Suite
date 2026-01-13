$Global:PluginRootPS  = "$PSScriptRoot\..\plugins\PowerShell"
$Global:PluginRootNET = "$PSScriptRoot\..\plugins\DotNet"

Import-Module "$PSScriptRoot/Utils/PluginLoader.psm1" -Force


function Show-MenuHeader {
    param([string]$Title)

    $line = ("=" * ($Title.Length + 8))
    Write-Host ""
    Write-Host $line -ForegroundColor Cyan
    Write-Host "   $Title   " -ForegroundColor Cyan
    Write-Host $line -ForegroundColor Cyan
    Write-Host ""
}

function Load-PluginMenus {
    $pluginRoot = Join-Path $PSScriptRoot "..\plugins"
    $menuItems = @()

    $psPlugins = Get-ChildItem "$pluginRoot\PowerShell" -Directory
    foreach ($plugin in $psPlugins) {
        $menuFile = Join-Path $plugin.FullName "menu.ps1"
        if (Test-Path $menuFile) {
            $items = & $menuFile
            if ($items) { $menuItems += $items }
        }
    }

    # .NET plugins (future expansion)
    # They can expose menu.json or menu.ps1

    return $menuItems
}

function Show-UniversalMenu {
    $menuItems = Load-PluginMenus

    while ($true) {
        Clear-Host
        Show-MenuHeader -Title "ESP Suite"

        foreach ($item in $menuItems) {
            Write-Host "$($item.Key). $($item.Label)"
        }

        Write-Host ""
        $choice = Read-Host "Select an option"

        $selected = $menuItems | Where-Object { $_.Key -eq $choice }

        if ($selected) {
            & $selected.Action
        }
        else {
            Write-Host "Invalid option." -ForegroundColor Red
            Start-Sleep 1
        }
    }
}

function Get-PluginManifests {
    Get-ChildItem $Global:PluginRootPS -Recurse -Filter manifest.json |
        ForEach-Object { $_.FullName }
}

function Import-PowerShellPlugins {
    foreach ($manifestPath in Get-PluginManifests) {
        $manifest = Get-Content $manifestPath -Raw | ConvertFrom-Json
        $modulePath = Join-Path (Split-Path $manifestPath) "$($manifest.Name).psm1"

        if (Test-Path $modulePath) {
            Import-Module $modulePath -Force
            Write-Host "Loaded plugin: $($manifest.Name)" -ForegroundColor Green
        }
    }
}

function Invoke-CommandPalette {
    $commands = Get-Command -Module * |
        Select-Object -ExpandProperty Name |
        Sort-Object

    $selected = $commands | fzf --prompt="Command Palette > "
    if ($selected) { Invoke-Expression $selected }
}

Export-ModuleMember -Function * -Alias *
