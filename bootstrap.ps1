<#
ESP Suite Bootstrap (NET 8 LTS Edition)
#>

$Root = Split-Path $MyInvocation.MyCommand.Path -Parent
Write-Host "=== ESP Suite Bootstrap (.NET 8 LTS) ===" -ForegroundColor Cyan

# -------------------------------
# Helper: Ensure PowerShell module
# -------------------------------
function Ensure-Module {
    param([string]$Name)
    if (-not (Get-Module -ListAvailable -Name $Name)) {
        Install-Module $Name -Force -Scope CurrentUser
    }
}

# -------------------------------
# Helper: Ensure command exists
# -------------------------------
function Ensure-Command {
    param([string]$Name, [string]$InstallScript)
    if (-not (Get-Command $Name -ErrorAction SilentlyContinue)) {
        Invoke-Expression $InstallScript
    }
}

# -------------------------------
# Install PowerShell dependencies
# -------------------------------
Ensure-Module "PSReadLine"
Ensure-Module "Microsoft.PowerShell.ConsoleGuiTools"

# -------------------------------
# Install fzf
# -------------------------------
Ensure-Command "fzf" "winget install fzf --silent"

# -------------------------------
# Install Terminal.Gui dynamically
# -------------------------------
$TuiDir = Join-Path $Root "core\TUI"
$TuiLib = Join-Path $TuiDir "Terminal.Gui.dll"

if (-not (Test-Path $TuiLib)) {
    $url = "https://www.nuget.org/api/v2/package/Terminal.Gui"
    $tmpZip = Join-Path $env:TEMP "terminalgui.zip"
    $tmpDir = Join-Path $env:TEMP "terminalgui"

    Invoke-WebRequest $url -OutFile $tmpZip
    Expand-Archive $tmpZip -DestinationPath $tmpDir -Force

    $dll = Get-ChildItem $tmpDir -Recurse -Filter "Terminal.Gui.dll" | Select-Object -First 1
    Copy-Item $dll.FullName $TuiLib -Force
}

# -------------------------------
# Ensure .NET 8 SDK
# -------------------------------
if (-not (dotnet --list-sdks | Select-String "^8\.")) {
    Write-Host "Installing .NET 8 SDK..." -ForegroundColor Yellow
    winget install Microsoft.DotNet.SDK.8 --silent
}

# -------------------------------
# Scaffold .NET plugin if missing
# -------------------------------
$DotNetRoot = Join-Path $Root "plugins\DotNet"
$TfmDir = Join-Path $DotNetRoot "TfmUpgrade"
$TfmProj = Join-Path $TfmDir "TfmUpgrade.csproj"

if (-not (Test-Path $TfmProj)) {
@"
<Project Sdk="Microsoft.NET.Sdk">
  <PropertyGroup>
    <TargetFramework>net8.0</TargetFramework>
    <ImplicitUsings>enable</ImplicitUsings>
    <Nullable>enable</Nullable>
  </PropertyGroup>
</Project>
"@ | Set-Content $TfmProj
}

# -------------------------------
# Restore .NET plugins
# -------------------------------
$DotNetPlugins = Get-ChildItem $DotNetRoot -Directory
foreach ($plugin in $DotNetPlugins) {
    $proj = Get-ChildItem $plugin.FullName -Filter "*.csproj" | Select-Object -First 1
    if ($proj) { dotnet restore $proj.FullName }
}

# -------------------------------
# Repo structure validation
# -------------------------------
$Required = @(
    "config",
    "core",
    "core\TUI",
    "core\Utils",
    "plugins",
    "plugins\PowerShell",
    "plugins\DotNet"
)

foreach ($rel in $Required) {
    $full = Join-Path $Root $rel
    if (-not (Test-Path $full)) {
        Write-Host "Missing: $rel" -ForegroundColor Red
    }
}

# -------------------------------
# Run SDK validator
# -------------------------------
$validator = Join-Path $Root "core\Utils\SdkValidator.ps1"
if (Test-Path $validator) { & $validator }

Write-Host "Bootstrap complete (.NET 8 LTS)." -ForegroundColor Green
