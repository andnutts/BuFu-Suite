$required = "8."
$sdks = dotnet --list-sdks

if (-not ($sdks | Select-String "^$required")) {
    Write-Host "WARNING: ESP Suite requires .NET 8 SDK (LTS)." -ForegroundColor Red
    Write-Host "Installed SDKs:" -ForegroundColor Yellow
    Write-Host $sdks
}
else {
    Write-Host ".NET 8 SDK detected." -ForegroundColor Green
}
