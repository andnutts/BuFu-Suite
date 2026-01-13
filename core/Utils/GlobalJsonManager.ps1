param(
    [string]$RequiredSdkVersion = "8.0.416",
    [string]$RollForward = "latestFeature"
)

$root = Split-Path $PSScriptRoot -Parent
$globalJsonPath = Join-Path $root "global.json"

function Write-GlobalJson {
    param($version, $rollForward)

@"
{
  "sdk": {
    "version": "$version",
    "rollForward": "$rollForward"
  }
}
"@ | Set-Content $globalJsonPath -Encoding UTF8
}

if (-not (Test-Path $globalJsonPath)) {
    Write-Host "Creating global.json (SDK $RequiredSdkVersion)" -ForegroundColor Yellow
    Write-GlobalJson -version $RequiredSdkVersion -rollForward $RollForward
}
else {
    $json = Get-Content $globalJsonPath -Raw | ConvertFrom-Json
    $current = $json.sdk.version

    if ($current -ne $RequiredSdkVersion) {
        Write-Host "Updating global.json from $current → $RequiredSdkVersion" -ForegroundColor Yellow
        Write-GlobalJson -version $RequiredSdkVersion -rollForward $RollForward
    }
    else {
        Write-Host "global.json already matches required SDK ($RequiredSdkVersion)" -ForegroundColor Green
    }
}

Write-Host "global.json manager complete." -ForegroundColor Cyan
