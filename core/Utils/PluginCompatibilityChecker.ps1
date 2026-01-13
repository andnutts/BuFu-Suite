$root = Split-Path $PSScriptRoot -Parent
$dotnetRoot = Join-Path $root "plugins\DotNet"

$requiredFramework = "net8.0"
$requiredSdk = "8."

Write-Host "=== ESP Suite Plugin Compatibility Checker ===" -ForegroundColor Cyan

# Check SDK
$sdks = dotnet --list-sdks
if (-not ($sdks | Select-String "^$requiredSdk")) {
    Write-Host "WARNING: Required .NET SDK ($requiredSdk*) not installed." -ForegroundColor Red
    Write-Host "Installed SDKs:" -ForegroundColor Yellow
    Write-Host $sdks
}
else {
    Write-Host "Correct .NET SDK detected." -ForegroundColor Green
}

# Check plugins
$projects = Get-ChildItem $dotnetRoot -Recurse -Filter "*.csproj"

foreach ($proj in $projects) {
    Write-Host "`nChecking plugin: $($proj.FullName)" -ForegroundColor Cyan

    $xml = [xml](Get-Content $proj.FullName -Raw)
    $tfmNode = $xml.Project.PropertyGroup.TargetFramework

    if (-not $tfmNode) {
        Write-Host "ERROR: No <TargetFramework> found." -ForegroundColor Red
        continue
    }

    $tfm = $tfmNode.InnerText

    if ($tfm -ne $requiredFramework) {
        Write-Host "❌ Framework mismatch: $tfm → expected $requiredFramework" -ForegroundColor Red
    }
    else {
        Write-Host "✔ Framework OK ($tfm)" -ForegroundColor Green
    }
}

Write-Host "`nCompatibility check complete." -ForegroundColor Cyan
