<#
    .SYNOPSIS
        Recursively upgrades all TargetFramework / TargetFrameworks in a repo.
    .DESCRIPTION
        - Scans for *.csproj and *.fsproj
        - Rewrites <TargetFramework> and <TargetFrameworks> to a new TFM
        - Creates a .bak file for each modified project
        - Skips files that already match the desired TFM
        - Supports multi-targeting (replaces all TFMs with the new one)
    .PARAMETER NewTFM
        The new target framework (e.g., net8.0, net9.0)
    .EXAMPLE
        ./Upgrade-TFM.ps1 -NewTFM net8.0
#>

param(
    [Parameter(Mandatory = $true)]
    [string]$NewTFM
)

Write-Host "🔍 Scanning for project files..." -ForegroundColor Cyan

$projects = Get-ChildItem -Recurse -Include *.csproj, *.fsproj

if (-not $projects) {
    Write-Host "No project files found." -ForegroundColor Yellow
    exit
}

foreach ($proj in $projects) {
    Write-Host "📄 Processing $($proj.FullName)" -ForegroundColor Gray

    $content = Get-Content $proj.FullName -Raw
    $original = $content

    # Replace <TargetFramework>...</TargetFramework>
    $content = $content -replace '<TargetFramework>.*?</TargetFramework>', "<TargetFramework>$NewTFM</TargetFramework>"

    # Replace <TargetFrameworks>...</TargetFrameworks>
    $content = $content -replace '<TargetFrameworks>.*?</TargetFrameworks>', "<TargetFrameworks>$NewTFM</TargetFrameworks>"

    if ($content -ne $original) {
        $backup = "$($proj.FullName).bak"
        Copy-Item $proj.FullName $backup -Force
        Set-Content $proj.FullName $content -Encoding UTF8
        Write-Host "✔ Updated → $NewTFM (backup created: $backup)" -ForegroundColor Green
    }
    else {
        Write-Host "⏭ Already up-to-date or no TFM found." -ForegroundColor DarkYellow
    }
}

Write-Host "🎉 Done. All TFMs upgraded to $NewTFM." -ForegroundColor Cyan
