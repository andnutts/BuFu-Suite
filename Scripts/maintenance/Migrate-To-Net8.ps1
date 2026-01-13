$Root = Split-Path $MyInvocation.MyCommand.Path -Parent
$DotNetRoot = Join-Path $Root "..\..\plugins\DotNet"

Write-Host "=== Migrating all .NET plugins to net8.0 ===" -ForegroundColor Cyan

$projects = Get-ChildItem $DotNetRoot -Recurse -Filter "*.csproj"

foreach ($proj in $projects) {
    Write-Host "Updating: $($proj.FullName)" -ForegroundColor Yellow

    $xml = Get-Content $proj.FullName -Raw
    $xml = $xml -replace "<TargetFramework>.*?</TargetFramework>", "<TargetFramework>net8.0</TargetFramework>"
    Set-Content $proj.FullName $xml
}

Write-Host "Migration complete. All plugins now target net8.0." -ForegroundColor Green
