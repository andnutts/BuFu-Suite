Write-Host "=== ESP Suite Health Check ===" -ForegroundColor Cyan

$root = Split-Path $PSScriptRoot -Parent

$checks = @(
    "GlobalJsonManager.ps1",
    "SdkValidator.ps1",
    "PluginCompatibilityChecker.ps1",
    "PostMigrationValidator.ps1"
)

foreach ($check in $checks) {
    $path = Join-Path $PSScriptRoot $check
    if (Test-Path $path) {
        Write-Host "`nRunning $check..." -ForegroundColor Yellow
        & $path
    }
    else {
        Write-Host "Missing: $check" -ForegroundColor Red
    }
}

Write-Host "`nHealth check complete." -ForegroundColor Green
