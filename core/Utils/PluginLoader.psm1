# core/Utils/PluginLoader.psm1

if (-not $Global:PluginRootPS) {
    $Global:PluginRootPS = Join-Path $PSScriptRoot "..\..\plugins\PowerShell"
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

