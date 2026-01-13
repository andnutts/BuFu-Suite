# SshManager.psm1
# Lightweight, modular SSH manager plugin for ESP Suite

# -------------------------
# Paths and state
# -------------------------
$Script:PluginRoot = $PSScriptRoot
$Script:ProfilesPath = Join-Path $PSScriptRoot "profiles.json"

# Ensure profiles file exists
if (-not (Test-Path $Script:ProfilesPath)) {
    @{ profiles = @() } | ConvertTo-Json -Depth 5 | Set-Content $Script:ProfilesPath -Encoding UTF8
}

# -------------------------
# Profiles management
# -------------------------
function Get-SshProfiles {
    $raw = Get-Content $Script:ProfilesPath -Raw
    try { return $raw | ConvertFrom-Json } catch { return @{ profiles = @() } }
}

function Save-SshProfiles {
    param([Parameter(Mandatory)][object]$Data)
    $Data | ConvertTo-Json -Depth 10 | Set-Content $Script:ProfilesPath -Encoding UTF8
}

function Add-SshProfile {
    param(
        [Parameter(Mandatory)][string]$Name,
        [Parameter(Mandatory)][string]$Host,
        [Parameter(Mandatory)][string]$User,
        [string]$KeyPath
    )
    $data = Get-SshProfiles
    $entry = [pscustomobject]@{
        name = $Name
        host = $Host
        user = $User
        key  = $KeyPath
    }
    $data.profiles += $entry
    Save-SshProfiles -Data $data
    Write-Host "Profile '$Name' added." -ForegroundColor Green
}

function Remove-SshProfile {
    param([Parameter(Mandatory)][string]$Name)
    $data = Get-SshProfiles
    $data.profiles = $data.profiles | Where-Object { $_.name -ne $Name }
    Save-SshProfiles -Data $data
    Write-Host "Profile '$Name' removed." -ForegroundColor Yellow
}

# -------------------------
# Connectivity helpers
# -------------------------
function Test-SshConnection {
    param([Parameter(Mandatory)][string]$Name)

    $data = Get-SshProfiles
    $p = $data.profiles | Where-Object { $_.name -eq $Name }
    if (-not $p) { Write-Host "Profile not found: $Name" -ForegroundColor Red; return $false }

    $cmd = if ($p.key) { "ssh -i `"$($p.key)`" -o BatchMode=yes $($p.user)@$($p.host) exit" } else { "ssh -o BatchMode=yes $($p.user)@$($p.host) exit" }
    try {
        & cmd /c $cmd 2>$null
        Write-Host "Connection OK for $Name" -ForegroundColor Green
        return $true
    } catch {
        Write-Host "Connection failed for $Name" -ForegroundColor Red
        return $false
    }
}

function Connect-SshInteractive {
    param([Parameter(Mandatory)][string]$Name)

    $data = Get-SshProfiles
    $p = $data.profiles | Where-Object { $_.name -eq $Name }
    if (-not $p) { Write-Host "Profile not found: $Name" -ForegroundColor Red; return }

    $cmd = if ($p.key) { "ssh -i `"$($p.key)`" $($p.user)@$($p.host)" } else { "ssh $($p.user)@$($p.host)" }
    Write-Host "Opening SSH session to $($p.name)..." -ForegroundColor Cyan
    Start-Process -FilePath "powershell.exe" -ArgumentList "-NoExit","-Command",$cmd
}

# -------------------------
# SSH config generation and agent helpers
# -------------------------
function Generate-SshConfig {
    param([Parameter(Mandatory)][string]$Name)

    $data = Get-SshProfiles
    $p = $data.profiles | Where-Object { $_.name -eq $Name }
    if (-not $p) { throw "Profile not found: $Name" }

    $cfg = @"
Host $($p.name)
    HostName $($p.host)
    User $($p.user)
"@
    if ($p.key) { $cfg += "    IdentityFile $($p.key)`n" }
    return $cfg
}

function Install-KeyToAgent {
    param([Parameter(Mandatory)][string]$KeyPath)
    if (-not (Test-Path $KeyPath)) { throw "Key not found: $KeyPath" }
    ssh-add $KeyPath
    Write-Host "Added key to agent: $KeyPath" -ForegroundColor Green
}

# -------------------------
# Command palette integration
# -------------------------
function Add-CommandPaletteEntries {
    param([ref]$PaletteRef)

    $entries = @(
        "SSH: List Profiles",
        "SSH: Add Profile",
        "SSH: Remove Profile",
        "SSH: Test Connection",
        "SSH: Connect"
    )

    foreach ($e in $entries) { $PaletteRef.Value += $e }
}

function Invoke-CommandPaletteHandler {
    param([string]$Choice)

    switch ($Choice) {
        "SSH: List Profiles" {
            $data = Get-SshProfiles
            $data.profiles | Format-Table
            return $true
        }
        "SSH: Add Profile" {
            $n = Read-Host "Name"
            $h = Read-Host "Host"
            $u = Read-Host "User"
            $k = Read-Host "Key path (optional)"
            Add-SshProfile -Name $n -Host $h -User $u -KeyPath $k
            return $true
        }
        "SSH: Remove Profile" {
            $n = Read-Host "Name"
            Remove-SshProfile -Name $n
            return $true
        }
        "SSH: Test Connection" {
            $n = Read-Host "Profile name"
            Test-SshConnection -Name $n | Out-Null
            return $true
        }
        "SSH: Connect" {
            $n = Read-Host "Profile name"
            Connect-SshInteractive -Name $n
            return $true
        }
        default { return $false }
    }
}

# -------------------------
# TUI panels hook
# -------------------------
function Add-TuiPanels {
    param([Parameter(Mandatory)][object]$Window)

    # This function expects Terminal.Gui types to be loaded by host
    try {
        $lbl = New-Object Terminal.Gui.Label "SSH Profiles"
        $lbl.X = 1; $lbl.Y = 1
        $Window.Add($lbl)

        $list = New-Object Terminal.Gui.ListView (@())
        $list.X = 1; $list.Y = 2; $list.Width = 30; $list.Height = 8

        # populate list
        $data = Get-SshProfiles
        $names = $data.profiles | ForEach-Object { $_.name }
        $list.SetSource($names)

        $btnConnect = New-Object Terminal.Gui.Button "Connect"
        $btnConnect.X = 35; $btnConnect.Y = 2
        $btnConnect.Add_Click({
            $idx = $list.SelectedItem
            if ($idx -ge 0 -and $idx -lt $names.Count) {
                $profile = $names[$idx]
                Connect-SshInteractive -Name $profile
            } else {
                [Terminal.Gui.MessageBox]::ErrorQuery("SSH","Select a profile first.",@("OK")) | Out-Null
            }
        })
        $Window.Add($list)
        $Window.Add($btnConnect)
    } catch {
        Write-Warning "Add-TuiPanels failed: $_"
    }
}

# -------------------------
# Menu entry and interactive menu
# -------------------------
function Show-SshManagerMenu {
    $menu = @(
        @{ Key = "S1"; Label = "List Profiles"; Action = { Get-SshProfiles | Select-Object -ExpandProperty profiles | Format-Table; Read-Host "Press Enter" } },
        @{ Key = "S2"; Label = "Add Profile"; Action = { $n=Read-Host "Name"; $h=Read-Host "Host"; $u=Read-Host "User"; $k=Read-Host "Key (optional)"; Add-SshProfile -Name $n -Host $h -User $u -KeyPath $k } },
        @{ Key = "S3"; Label = "Remove Profile"; Action = { $n=Read-Host "Name"; Remove-SshProfile -Name $n } },
        @{ Key = "S4"; Label = "Test Connection"; Action = { $n=Read-Host "Profile"; Test-SshConnection -Name $n } },
        @{ Key = "S5"; Label = "Connect"; Action = { $n=Read-Host "Profile"; Connect-SshInteractive -Name $n } },
        @{ Key = "S6"; Label = "Exit"; Action = { return } }
    )

    while ($true) {
        Clear-Host
        Write-Host "=== SSH Manager ===" -ForegroundColor Cyan
        foreach ($item in $menu) { Write-Host "$($item.Key) - $($item.Label)" }
        $choice = Read-Host "Select"
        $sel = $menu | Where-Object { $_.Key -eq $choice }
        if ($sel) { & $sel.Action } else { Write-Host "Invalid" -ForegroundColor Red; Start-Sleep -Milliseconds 600 }
    }
}

# -------------------------
# Plugin registration for host
# -------------------------
function Register-SshManagerPlugin {
    # create plugin object with hooks expected by host
    $plugin = [pscustomobject]@{
        Name = "ssh-manager"
        AddCommands = { param([ref]$r) Add-CommandPaletteEntries -PaletteRef $r }
        InvokeCommand = { param($c) Invoke-CommandPaletteHandler -Choice $c }
        AddPanels = { param($w) Add-TuiPanels -Window $w }
        AddMenuItems = { param($root) @() } # optional additional menu items
    }

    if (-not $Global:LoadedPlugins) { $Global:LoadedPlugins = @() }
    $Global:LoadedPlugins += $plugin
    Write-Host "SshManager plugin registered." -ForegroundColor Green
}

# Register on import
Register-SshManagerPlugin

# Export functions
Export-ModuleMember -Function * -Alias *
