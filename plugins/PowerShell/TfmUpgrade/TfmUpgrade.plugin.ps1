<#
.SYNOPSIS
    Plugin: Upgrade .NET Target Frameworks across a repository.

.DESCRIPTION
    Recursively scans for project files (e.g. *.csproj, *.fsproj),
    and upgrades <TargetFramework> / <TargetFrameworks> to a specified TFM.

    Supports:
    - Dry run mode
    - Backups
    - Include/exclude filters
    - Config file defaults

.PARAMETER NewTFM
    The new target framework (e.g. net8.0, net9.0).

.PARAMETER RootPath
    The root directory to scan. Defaults to current directory.

.PARAMETER DryRun
    If true, shows the changes that would be made but does not write any files.

.PARAMETER NoBackup
    If true, skips backup creation even if config says otherwise.

.PARAMETER IncludePatterns
    Array of file patterns to include (e.g. *.csproj, *.fsproj).

.PARAMETER ExcludeDirectories
    Array of directory names to skip (e.g. bin, obj, .git).

.PARAMETER VerboseLogging
    If true, prints more detailed info about each step.

.NOTES
    Designed as a plugin but usable stand-alone.
#>

param(
    [string]$NewTFM,
    [string]$RootPath,
    [bool]$DryRun,
    [bool]$NoBackup,
    [string[]]$IncludePatterns,
    [string[]]$ExcludeDirectories,
    [bool]$VerboseLogging
)

function Invoke-Plugin {
    param(
        [hashtable]$Context
    )

    # Load config from JSON (local to plugin folder)
    $pluginDir = Split-Path -Parent $MyInvocation.MyCommand.Path
    $configPath = Join-Path $pluginDir 'TfmUpgrade.config.json'
    $config = $null
    if (Test-Path $configPath) {
        try {
            $config = Get-Content $configPath -Raw | ConvertFrom-Json
        }
        catch {
            Write-Warning "Failed to parse config file at $configPath. Using defaults."
        }
    }

    # Resolve effective settings with priority:
    # 1) Context overrides
    # 2) Script parameters (if used standalone)
    # 3) Config file
    # 4) Hard defaults
    $effective = [ordered]@{
        NewTFM            = $Context.NewTFM            ?? $NewTFM            ?? $config.DefaultNewTFM ?? 'net8.0'
        RootPath          = $Context.RootPath          ?? $RootPath          ?? (Get-Location).Path
        DryRun            = $Context.DryRun            ?? $DryRun
        NoBackup          = $Context.NoBackup          ?? $NoBackup
        IncludePatterns   = $Context.IncludePatterns   ?? $IncludePatterns   ?? $config.IncludePatterns ?? @('*.csproj', '*.fsproj')
        ExcludeDirectories= $Context.ExcludeDirectories?? $ExcludeDirectories?? $config.ExcludeDirectories ?? @('.git', 'bin', 'obj')
        VerboseLogging    = $Context.VerboseLogging    ?? $VerboseLogging    ?? $config.VerboseLogging ?? $true
        CreateBackups     = $config.CreateBackups ?? $true
        BackupExtension   = $config.BackupExtension ?? '.bak'
    }

    if (-not $effective.NewTFM) {
        throw "NewTFM is required (e.g. net8.0)."
    }

    if ($effective.VerboseLogging) {
        Write-Host "[TfmUpgrade] RootPath: $($effective.RootPath)" -ForegroundColor Cyan
        Write-Host "[TfmUpgrade] NewTFM:   $($effective.NewTFM)" -ForegroundColor Cyan
        Write-Host "[TfmUpgrade] DryRun:   $($effective.DryRun)" -ForegroundColor Cyan
    }

    Invoke-TfmUpgrade @effective
}

function Invoke-TfmUpgrade {
    param(
        [Parameter(Mandatory)]
        [string]$NewTFM,

        [Parameter(Mandatory)]
        [string]$RootPath,

        [bool]$DryRun = $false,
        [bool]$NoBackup = $false,
        [string[]]$IncludePatterns = @('*.csproj','*.fsproj'),
        [string[]]$ExcludeDirectories = @('.git','bin','obj'),
        [bool]$VerboseLogging = $true,
        [bool]$CreateBackups = $true,
        [string]$BackupExtension = '.bak'
    )

    if ($VerboseLogging) {
        Write-Host "[TfmUpgrade] Scanning '$RootPath' for project files..." -ForegroundColor Cyan
    }

    # Build a filter scriptblock to skip excluded directories
    $excludeSet = [System.Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
    $ExcludeDirectories | ForEach-Object { [void]$excludeSet.Add($_) }

    $projects = foreach ($pattern in $IncludePatterns) {
        Get-ChildItem -Path $RootPath -Recurse -Filter $pattern -File |
            Where-Object {
                $dirParts = $_.DirectoryName -split [System.IO.Path]::DirectorySeparatorChar
                -not ($dirParts | Where-Object { $excludeSet.Contains($_) })
            }
    }

    $projects = $projects | Sort-Object -Unique

    if (-not $projects) {
        Write-Host "[TfmUpgrade] No project files found." -ForegroundColor Yellow
        return
    }

    $changedCount = 0
    $skippedCount = 0

    foreach ($proj in $projects) {
        if ($VerboseLogging) {
            Write-Host "[TfmUpgrade] Processing $($proj.FullName)" -ForegroundColor Gray
        }

        $content = Get-Content $proj.FullName -Raw
        $original = $content

        # Replace TargetFramework
        $content = $content -replace '<TargetFramework>.*?</TargetFramework>', "<TargetFramework>$NewTFM</TargetFramework>"

        # Replace TargetFrameworks (multi-target)
        $content = $content -replace '<TargetFrameworks>.*?</TargetFrameworks>', "<TargetFrameworks>$NewTFM</TargetFrameworks>"

        if ($content -ne $original) {
            $changedCount++

            if ($DryRun) {
                Write-Host "  → [DryRun] Would update TFM to $NewTFM" -ForegroundColor DarkCyan
                continue
            }

            if ($CreateBackups -and -not $NoBackup) {
                $backup = "$($proj.FullName)$BackupExtension"
                Copy-Item $proj.FullName $backup -Force
                if ($VerboseLogging) {
                    Write-Host "  → Backup created: $backup" -ForegroundColor DarkGreen
                }
            }

            Set-Content $proj.FullName $content -Encoding UTF8
            Write-Host "  ✔ Updated → $NewTFM" -ForegroundColor Green
        }
        else {
            $skippedCount++
            if ($VerboseLogging) {
                Write-Host "  ⏭ No TFM change required." -ForegroundColor DarkYellow
            }
        }
    }

    Write-Host "[TfmUpgrade] Done. Changed: $changedCount, Skipped: $skippedCount, DryRun: $DryRun" -ForegroundColor Cyan
}

# If the script is called directly (not via plugin host), support simple usage:
if ($MyInvocation.InvocationName -ne '.') {
    # Standalone usage:
    $ctx = @{
        NewTFM = $NewTFM
        RootPath = $RootPath
        DryRun = $DryRun
        NoBackup = $NoBackup
        IncludePatterns = $IncludePatterns
        ExcludeDirectories = $ExcludeDirectories
        VerboseLogging = $VerboseLogging
    }
    Invoke-Plugin -Context $ctx
}
