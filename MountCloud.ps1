<#
.SYNOPSIS
    Full-featured, plugin-driven rclone mount toolkit for Windows.

.DESCRIPTION
    - Interactive launcher when run with no parameters
    - Modes: Simple prompts, fzf flow, TUI dashboard, command palette
    - Config-driven (JSON) defaults, profiles, plugins, themes
    - Plugin architecture with TUI + command palette hooks
    - Profile switching inside TUI
    - Plugin hot reload
    - Scaffold commands for profiles, configs, and workflows
    - Optional system tray icon + persistent mounts (Task Scheduler)
#>

param(
    [string]$Remote,
    [string]$Drive,
    [string]$MountName,
    [switch]$TrayOnly
)

# =====================================================================
# Globals / State
# =====================================================================
$script:RclonePath        = "rclone"
$script:DefaultVfsArgs    = @(
    "--network-mode",
    "--vfs-cache-mode", "full",
    "--vfs-cache-max-age", "24h",
    "--vfs-cache-max-size", "10G",
    "--dir-cache-time", "1000h",
    "--vfs-read-chunk-size", "128M",
    "--no-console",
    "--notify-disk-full"
)

$Global:Config           = $null
$Global:LoadedPlugins    = @()
$Global:CommandPalette   = @()
$Global:Theme            = $null
$Global:CurrentTheme     = "light"

# last selected by profiles/plugins
$Global:LastSelectedRemote = $null
$Global:LastSelectedDrive  = $null
$Global:LastSelectedMount  = $null

# =====================================================================
# Config + Theme
# =====================================================================
Function Load-Config {
    if ($Global:Config) { return $Global:Config }

    $json = Join-Path $PSScriptRoot "config.json"
    if (Test-Path $json) {
        try {
            $Global:Config = Get-Content $json -Raw | ConvertFrom-Json
            return $Global:Config
        } catch {
            Write-Warning "Failed to parse config.json: $_"
        }
    }

    # Default in-memory config
    $Global:Config = [pscustomobject]@{
        defaults = [pscustomobject]@{
            driveLetter       = "X:"
            mountNamePattern  = "{remote}Drive"
            uiMode            = "simple"
            profileOnLaunch   = $null
            theme             = "light"
        }
        profiles = @{}
        plugins  = @{}
        workflows = @{}
    }
    return $Global:Config
}

Function Save-Config {
    param([Parameter(Mandatory)][object]$Config)

    $jsonPath = Join-Path $PSScriptRoot "config.json"
    $Config | ConvertTo-Json -Depth 10 | Set-Content -Path $jsonPath -Encoding UTF8
    Write-Host "Config saved to $jsonPath" -ForegroundColor Green
}

Function Get-Theme {
    $cfg = Load-Config

    $name = $cfg.defaults.theme
    if (-not $name) { $name = "light" }

    $Global:CurrentTheme = $name

    if ($cfg.themes -and $cfg.themes.$name) {
        $Global:Theme = $cfg.themes.$name
    } else {
        # Fallback theme
        $Global:Theme = [pscustomobject]@{
            consoleForeground = "White"
            consoleBackground = "Black"
            tui = [pscustomobject]@{
                windowTitle = "White"
                label       = "Gray"
                input       = "White"
                button      = "Cyan"
                accent      = "Yellow"
            }
        }
    }

    return $Global:Theme
}

Function Apply-ThemeToConsole {
    $theme = Get-Theme

    if ($theme.consoleBackground -and $theme.consoleForeground) {
        try {
            $Host.UI.RawUI.BackgroundColor = $theme.consoleBackground
            $Host.UI.RawUI.ForegroundColor = $theme.consoleForeground
            Clear-Host
        } catch {
            Write-Warning "Unable to apply console theme: $_"
        }
    }
}

Function Get-TuiTheme {
    $theme = Get-Theme
    if ($theme.tui) { return $theme.tui }
    return [pscustomobject]@{
        windowTitle = "White"
        label       = "Gray"
        input       = "White"
        button      = "Cyan"
        accent      = "Yellow"
    }
}

Function Write-Centered {
    param([string]$Text)

    $width = $Host.UI.RawUI.WindowSize.Width
    $pad   = [Math]::Max(0, ($width - $Text.Length) / 2)
    Write-Host (" " * $pad + $Text)
}

# =====================================================================
# Capability checks
# =====================================================================
Function Test-FzfAvailable {
    return [bool](Get-Command fzf -ErrorAction SilentlyContinue)
}

Function Test-TuiAvailable {
    $dll = Join-Path $PSScriptRoot "Terminal.Gui.dll"
    return (Test-Path $dll)
}

# =====================================================================
# Plugin system (load + hot reload)
# =====================================================================
Function Load-Plugins {
    $Global:LoadedPlugins  = @()
    $pluginDir = Join-Path $PSScriptRoot "plugins"
    if (-not (Test-Path $pluginDir)) { return }

    Get-ChildItem $pluginDir -Filter *.ps1 |
        Where-Object { $_.Name -notmatch '^New-' } |
        ForEach-Object {
            try { . $_.FullName }
            catch { Write-Warning "Plugin '$($_.Name)' failed: $_" }
        }
}


Function Reload-Plugins {
    Write-Host "Reloading plugins..." -ForegroundColor Cyan
    Load-Plugins
    Write-Host "Plugins reloaded." -ForegroundColor Green
}

# =====================================================================
# Fuzzy menu (fzf or fallback)
# =====================================================================
Function Invoke-FuzzyMenu {
    param(
        [Parameter(Mandatory)][string[]]$Items,
        [string]$Prompt = "Select"
    )

    if (-not $Items -or $Items.Count -eq 0) {
        throw "No items supplied to fuzzy menu."
    }

    if (Test-FzfAvailable) {
        return ($Items | fzf --prompt "$Prompt> ")
    }

    Write-Host "$Prompt (no fzf: simple filter mode)" -ForegroundColor Cyan
    $filter = ""
    while ($true) {
        $filtered = $Items | Where-Object { $_ -like "*$filter*" }

        Clear-Host
        Write-Host "$Prompt" -ForegroundColor Cyan
        Write-Host "Filter: $filter`n"

        $i = 0
        foreach ($item in $filtered) {
            Write-Host "[$i] $item"
            $i++
        }

        Write-Host "`nEnter index, filter text, or empty to pick first."
        $input = Read-Host "Selection/filter"

        if ($input -match '^\d+$') {
            $idx = [int]$input
            if ($idx -ge 0 -and $idx -lt $filtered.Count) {
                return $filtered[$idx]
            } else {
                Write-Warning "Invalid index."
                Start-Sleep -Milliseconds 600
            }
        } elseif ([string]::IsNullOrWhiteSpace($input)) {
            return $filtered[0]
        } else {
            $filter = $input
        }
    }
}

# =====================================================================
# Validation / helpers
# =====================================================================
Function Test-MountName {
    param([Parameter(Mandatory)][string]$Name)

    $invalidPattern = '[<>:"/\\|?*]'
    $reserved = @(
        "CON","PRN","AUX","NUL",
        "COM1","COM2","COM3","COM4","COM5","COM6","COM7","COM8","COM9",
        "LPT1","LPT2","LPT3","LPT4","LPT5","LPT6","LPT7","LPT8","LPT9"
    )

    if ([string]::IsNullOrWhiteSpace($Name)) { return $false }
    if ($Name -match $invalidPattern)       { return $false }
    if ($reserved -contains $Name.ToUpper()) { return $false }
    if ($Name.Length -gt 32)                { return $false }

    return $true
}

Function Get-SuggestedDriveLetter {
    $cfg = Load-Config
    $preferred = $cfg.defaults.driveLetter
    if ($preferred -and -not (Get-PSDrive -Name $preferred.TrimEnd(':') -ErrorAction SilentlyContinue)) {
        return $preferred
    }

    $used = (Get-PSDrive -PSProvider FileSystem).Name
    $candidates = 'D'..'Z' | Where-Object { $_ -notin $used }
    return if ($candidates) { "$($candidates[0]):" } else { "X:" }
}

Function Get-RcloneRemotes {
    $remotes = & $script:RclonePath listremotes 2>$null
    if (-not $remotes) {
        throw "No rclone remotes found. Run 'rclone config' first."
    }
    return $remotes
}

Function Get-MountNameFromPattern {
    param(
        [Parameter(Mandatory)][string]$Remote
    )
    $cfg = Load-Config
    $pattern = $cfg.defaults.mountNamePattern
    if (-not $pattern) { $pattern = "{remote}Drive" }
    return $pattern.Replace("{remote}", $Remote)
}

# =====================================================================
# Preview + mount
# =====================================================================
Function Show-MountPreview {
    param(
        [Parameter(Mandatory)][string]$Remote,
        [Parameter(Mandatory)][string]$Drive,
        [Parameter(Mandatory)][string]$MountName,
        [string[]]$ExtraArgs
    )

    $args = @(
        "mount",
        "$Remote",
        "$Drive",
        "--volname", "\\$MountName\Storage"
    ) + $ExtraArgs

    $cmd = "$script:RclonePath " + ($args -join " ")

    Write-Host ""
    Write-Host "=== FINAL COMMAND PREVIEW ===" -ForegroundColor Yellow
    Write-Host "Remote:     $Remote"
    Write-Host "Drive:      $Drive"
    Write-Host "MountName:  $MountName"
    Write-Host ""
    Write-Host $cmd -ForegroundColor Cyan
    Write-Host ""

    $confirm = Read-Host "Proceed (y/N)"
    return ($confirm -match '^[Yy]')
}

Function Invoke-Mount {
    param(
        [Parameter(Mandatory)][string]$Remote,
        [Parameter(Mandatory)][string]$Drive,
        [Parameter(Mandatory)][string]$MountName,
        [switch]$SkipPreview
    )

    if ($Remote.EndsWith(":")) { $Remote = $Remote.TrimEnd(":") }
    if (-not $Drive.EndsWith(":")) { $Drive += ":" }

    $driveLetterOnly = $Drive.TrimEnd(":")

    if (Get-PSDrive -Name $driveLetterOnly -ErrorAction SilentlyContinue) {
        Write-Warning "Drive $Drive is already in use. Skipping mount."
        return
    }

    if (-not (Test-MountName $MountName)) {
        Write-Error "Mount name '$MountName' is not filesystem-safe."
        return
    }

    $extra = $script:DefaultVfsArgs
    if (-not $SkipPreview) {
        $ok = Show-MountPreview -Remote "$Remote`:" -Drive $Drive -MountName $MountName -ExtraArgs $extra
        if (-not $ok) {
            Write-Host "Mount canceled." -ForegroundColor Yellow
            return
        }
    }

    $mountArgs = @(
        "mount",
        "$Remote`:",
        "$Drive",
        "--volname", "\\$MountName\Storage"
    ) + $extra

    Write-Host "Mounting $Remote`: to $Drive..." -ForegroundColor Cyan
    Start-Process -FilePath $script:RclonePath -ArgumentList $mountArgs -WindowStyle Hidden
}

# =====================================================================
# Persistent mounts + tray icon
# =====================================================================
Function Install-ToTaskScheduler {
    param(
        [Parameter(Mandatory)][string]$Remote,
        [Parameter(Mandatory)][string]$Drive,
        [Parameter(Mandatory)][string]$MountName
    )

    $taskName = "Rclone-$Remote-$($Drive.TrimEnd(':'))"
    $scriptPath = $PSCommandPath
    $args = "-ExecutionPolicy Bypass -File `"$scriptPath`" -Remote `"$Remote`" -Drive `"$Drive`" -MountName `"$MountName`""

    $Action   = New-ScheduledTaskAction -Execute "powershell.exe" -Argument $args
    $Trigger  = New-ScheduledTaskTrigger -AtLogOn
    $Settings = New-ScheduledTaskSettingsSet -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -StartWhenAvailable

    Register-ScheduledTask -TaskName $taskName -Action $Action -Trigger $Trigger -Settings $Settings -Force
    Write-Host "Task '$taskName' created (runs at logon)." -ForegroundColor Green
}

Function Install-TrayIcon {
    param(
        [Parameter(Mandatory)][string]$Remote,
        [Parameter(Mandatory)][string]$Drive
    )

    Add-Type -AssemblyName System.Windows.Forms
    Add-Type -AssemblyName System.Drawing

    $notifyIcon = New-Object System.Windows.Forms.NotifyIcon
    $notifyIcon.Icon = [System.Drawing.SystemIcons]::Information
    $notifyIcon.Visible = $true
    $notifyIcon.Text = "Rclone: $Remote on $Drive"

    $menu = New-Object System.Windows.Forms.ContextMenuStrip
    $exitItem = $menu.Items.Add("Exit tray icon")
    $exitItem.Add_Click({
        $notifyIcon.Visible = $false
        $notifyIcon.Dispose()
        [System.Windows.Forms.Application]::Exit()
    })
    $notifyIcon.ContextMenuStrip = $menu
    $notifyIcon.ShowBalloonTip(3000, "Rclone Mount", "Mounted $Remote on $Drive", [System.Windows.Forms.ToolTipIcon]::Info)

    [System.Windows.Forms.Application]::Run()
}

Function Install-PersistentMount {
    param(
        [Parameter(Mandatory)][string]$Remote,
        [Parameter(Mandatory)][string]$Drive,
        [Parameter(Mandatory)][string]$MountName
    )

    Write-Host "Setting up persistent mount for $Remote on $Drive..." -ForegroundColor Cyan
    Install-ToTaskScheduler -Remote $Remote -Drive $Drive -MountName $MountName

    $tray = Read-Host "Also start a system tray icon on mount (y/N)"
    if ($tray -match '^[Yy]') {
        $scriptPath = $PSCommandPath
        $trayArgs = "-NoProfile -WindowStyle Hidden -ExecutionPolicy Bypass -File `"$scriptPath`" -Remote `"$Remote`" -Drive `"$Drive`" -MountName `"$MountName`" -TrayOnly"
        Start-Process powershell.exe -ArgumentList $trayArgs -WindowStyle Hidden
    }
}

# Handle tray-only mode
if ($TrayOnly -and $Remote -and $Drive -and $MountName) {
    Install-TrayIcon -Remote $Remote -Drive $Drive
    return
}

# =====================================================================
# Scaffold commands (profiles, config, workflows)
# =====================================================================
Function New-MountProfile {
    param(
        [Parameter(Mandatory)][string]$Name,
        [string]$Remote,
        [string]$Drive,
        [string]$MountName
    )

    $cfg = Load-Config
    if (-not $cfg.profiles) { $cfg | Add-Member -Name profiles -Value @{} -MemberType NoteProperty }

    $cfg.profiles | Add-Member -Name $Name -Value ([pscustomobject]@{
        remote    = $Remote
        drive     = $Drive
        mountName = $MountName
    }) -MemberType NoteProperty -Force

    Save-Config -Config $cfg
}

Function New-ConfigSkeleton {
    $cfg = [pscustomobject]@{
        defaults = [pscustomobject]@{
            driveLetter       = "X:"
            mountNamePattern  = "{remote}Drive"
            uiMode            = "tui"
            profileOnLaunch   = $null
            theme             = "dark"
        }
        profiles = [pscustomobject]@{}
        plugins  = [pscustomobject]@{}
        workflows = [pscustomobject]@{}
    }
    Save-Config -Config $cfg
}

Function New-WorkflowTemplate {
    param(
        [Parameter(Mandatory)][string]$Name
    )

    $cfg = Load-Config
    if (-not $cfg.workflows) { $cfg | Add-Member -Name workflows -Value @{} -MemberType NoteProperty }

    $cfg.workflows | Add-Member -Name $Name -Value ([pscustomobject]@{
        description = "Example workflow for $Name"
        steps = @(
            [pscustomobject]@{ type = "mount";    profile = "HomeCloud" },
            [pscustomobject]@{ type = "command";  value   = "echo Workflow step" }
        )
    }) -MemberType NoteProperty -Force

    Save-Config -Config $cfg
}

# =====================================================================
# UI Mode: Simple prompts
# =====================================================================
Function Start-SimplePrompts {
    try {
        $remotes = Get-RcloneRemotes
    } catch {
        Write-Error $_
        return
    }

    # profile-preselect
    $cfg = Load-Config
    if ($cfg.profiles) {
        $names = $cfg.profiles.PSObject.Properties.Name
        if ($names.Count -gt 0) {
            Write-Host "Profiles:" -ForegroundColor Cyan
            $idx = 0
            foreach ($n in $names) {
                Write-Host "[$idx] $n"
                $idx++
            }
            $pSel = Read-Host "Select profile index or Enter to skip"
            if ($pSel -match '^\d+$' -and [int]$pSel -lt $names.Count) {
                $pName    = $names[[int]$pSel]
                $profile  = $cfg.profiles.$pName
                $remote   = $profile.remote
                $drive    = $profile.drive
                $mount    = $profile.mountName
            }
        }
    }

    if (-not $remote) {
        Write-Host "Available remotes:" -ForegroundColor Cyan
        $i = 0
        foreach ($r in $remotes) { Write-Host "[$i] $r"; $i++ }
        $idx = Read-Host "Select remote index"
        if ($idx -notmatch '^\d+$' -or [int]$idx -ge $remotes.Count) {
            Write-Error "Invalid selection."
            return
        }
        $remote = $remotes[[int]$idx].TrimEnd(":")
    }

    if (-not $drive) {
        $defaultDrive = Get-SuggestedDriveLetter
        $driveInput = Read-Host "Drive letter (default: $defaultDrive)"
        $drive = if ([string]::IsNullOrWhiteSpace($driveInput)) { $defaultDrive } else { $driveInput.ToUpper() }
    }
    if (-not $drive.EndsWith(":")) { $drive += ":" }

    if (-not $mount) {
        $defaultMount = Get-MountNameFromPattern -Remote $remote
        $mount = Read-Host "Mount name (default: $defaultMount)"
        if (-not $mount) { $mount = $defaultMount }
    }

    Invoke-Mount -Remote $remote -Drive $drive -MountName $mount

    $persist = Read-Host "Make this mount persistent at logon (y/N)"
    if ($persist -match '^[Yy]') {
        Install-PersistentMount -Remote $remote -Drive $drive -MountName $mount
    }
}

# =====================================================================
# UI Mode: fzf flow
# =====================================================================
Function Start-FzfFlow {
    try {
        $remotes = Get-RcloneRemotes
    } catch {
        Write-Error $_
        return
    }

    $remote = if ($Global:LastSelectedRemote) {
        $Global:LastSelectedRemote
    } else {
        $remotes | fzf --prompt "Remote> "
    }

    if (-not $remote) { return }
    $remote = $remote.TrimEnd(":")

    $letters = 'D'..'Z' | ForEach-Object { "${$_}:" }
    $drive = if ($Global:LastSelectedDrive) {
        $Global:LastSelectedDrive
    } else {
        $letters | fzf --prompt "Drive Letter> "
    }
    if (-not $drive) { $drive = Get-SuggestedDriveLetter }

    $defaultMount = if ($Global:LastSelectedMount) {
        $Global:LastSelectedMount
    } else {
        Get-MountNameFromPattern -Remote $remote
    }

    $mount = Read-Host "Mount name (default: $defaultMount)"
    if (-not $mount) { $mount = $defaultMount }

    Invoke-Mount -Remote $remote -Drive $drive -MountName $mount

    $persist = Read-Host "Make this mount persistent at logon (y/N)"
    if ($persist -match '^[Yy]') {
        Install-PersistentMount -Remote $remote -Drive $drive -MountName $mount
    }
}

# =====================================================================
# UI Mode: Command palette (with plugin commands + scaffold cmds)
# =====================================================================
Function Start-CommandPalette {
    if (-not (Test-FzfAvailable)) {
        Write-Error "fzf not available."
        return
    }

    $Global:CommandPalette = @(
        "Mount Remote",
        "Install Persistent Mount",
        "Reload Plugins",
        "New Profile",
        "New Config Skeleton",
        "New Workflow Template",
        "Toggle Theme",
        "Exit"
    )

    foreach ($plugin in $Global:LoadedPlugins) {
        if ($plugin.AddCommands) {
            $ref = [ref]$Global:CommandPalette
            $plugin.AddCommands.Invoke($ref)
        }
    }

    while ($true) {
        $choice = $Global:CommandPalette | fzf --prompt "Command> "
        if (-not $choice) { break }

        # Let plugins handle first
        $handled = $false
        foreach ($plugin in $Global:LoadedPlugins) {
            if ($plugin.InvokeCommand) {
                $result = $plugin.InvokeCommand.Invoke($choice)
                if ($result) { $handled = $true; break }
            }
        }
        if ($handled) { continue }

        switch ($choice) {
            "Mount Remote" {
                Start-FzfFlow
            }
            "Install Persistent Mount" {
                Start-SimplePrompts
            }
            "Reload Plugins" {
                Reload-Plugins
            }
            "New Profile" {
                $name   = Read-Host "Profile name"
                $remote = Read-Host "Remote name"
                $drive  = Read-Host "Drive (e.g. X:)"
                $mount  = Read-Host "Mount name"
                New-MountProfile -Name $name -Remote $remote -Drive $drive -MountName $mount
            }
            "New Config Skeleton" {
                New-ConfigSkeleton
            }
            "New Workflow Template" {
                $name = Read-Host "Workflow name"
                New-WorkflowTemplate -Name $name
            }
            "Toggle Theme" {
                $cfg = Load-Config
                $current = $cfg.defaults.theme
                $cfg.defaults.theme = if ($current -eq "dark") { "light" } else { "dark" }
                Save-Config -Config $cfg
                Apply-ThemeToConsole   # at least update console, TUI needs restart
            }
            "Exit" { break }
        }
    }
}

# =====================================================================
# UI Mode: TUI dashboard (with profile switching + plugin hooks)
# =====================================================================
Function Start-TuiDashboard {
    if (-not (Test-TuiAvailable)) {
        Write-Error "Terminal.Gui.dll not found."
        return
    }

    Add-Type -Path (Join-Path $PSScriptRoot "Terminal.Gui.dll")

    [Terminal.Gui.Application]::Init()
    $top = [Terminal.Gui.Application]::Top

    # Menu bar with plugin hot reload + theme + profiles
    $menuItems = @(
        New-Object Terminal.Gui.MenuBarItem("_File", @(
            New-Object Terminal.Gui.MenuItem("_Quit","",{
                [Terminal.Gui.Application]::RequestStop()
            })
        )),
        New-Object Terminal.Gui.MenuBarItem("_Actions", @(
            New-Object Terminal.Gui.MenuItem("Reload _Plugins","",{
                Reload-Plugins
            }),
            New-Object Terminal.Gui.MenuItem("_Toggle Theme","",{
                $cfg = Load-Config
                $current = $cfg.defaults.theme
                $cfg.defaults.theme = if ($current -eq "dark") { "light" } else { "dark" }
                Save-Config -Config $cfg
                # can't fully redraw colors in TUI easily, so just log
                [Terminal.Gui.MessageBox]::Query("Theme","Theme toggled. Restart TUI to fully apply.",@("OK")) | Out-Null
            }),
            New-Object Terminal.Gui.MenuItem("_Select Profile","",{
                $cfg = Load-Config
                if (-not $cfg.profiles) {
                    [Terminal.Gui.MessageBox]::ErrorQuery("Profiles","No profiles defined.",@("OK")) | Out-Null
                    return
                }
                $names = $cfg.profiles.PSObject.Properties.Name
                $choice = Invoke-FuzzyMenu -Items $names -Prompt "Profile"
                if (-not $choice) { return }
                $profile = $cfg.profiles.$choice
                if ($profile.remote)    { $Global:LastSelectedRemote = $profile.remote }
                if ($profile.drive)     { $Global:LastSelectedDrive  = $profile.drive }
                if ($profile.mountName) { $Global:LastSelectedMount  = $profile.mountName }
                [Terminal.Gui.MessageBox]::Query("Profile Applied",
                    "Remote: $($profile.remote)`nDrive: $($profile.drive)`nMount: $($profile.mountName)",@("OK")) | Out-Null
            })
        ))
    )

    $menu = New-Object Terminal.Gui.MenuBar ($menuItems)
    $top.Add($menu)

    $win = New-Object Terminal.Gui.Window "Rclone Mount Dashboard"
    $win.X = 0; $win.Y = 1
    $win.Width  = [Terminal.Gui.Dim]::Fill()
    $win.Height = [Terminal.Gui.Dim]::Fill()

    # Remote
    $lblRemote = New-Object Terminal.Gui.Label "Remote:"
    $lblRemote.X = 1; $lblRemote.Y = 1
    $win.Add($lblRemote)

    $txtRemote = New-Object Terminal.Gui.TextField ""
    $txtRemote.X = 15; $txtRemote.Y = 1; $txtRemote.Width = 40
    if ($Global:LastSelectedRemote) { $txtRemote.Text = $Global:LastSelectedRemote }
    $win.Add($txtRemote)

    $btnPickRemote = New-Object Terminal.Gui.Button "Pick Remote"
    $btnPickRemote.X = 60; $btnPickRemote.Y = 1
    $btnPickRemote.Add_Click({
        try { $remotes = Get-RcloneRemotes }
        catch {
            [Terminal.Gui.MessageBox]::ErrorQuery("Error", $_.ToString(),@("OK")) | Out-Null
            return
        }
        $choice = Invoke-FuzzyMenu -Items $remotes -Prompt "Remote"
        if ($choice) { $txtRemote.Text = $choice.TrimEnd(":") }
    })
    $win.Add($btnPickRemote)

    # Drive
    $lblDrive = New-Object Terminal.Gui.Label "Drive:"
    $lblDrive.X = 1; $lblDrive.Y = 3
    $win.Add($lblDrive)

    $defaultDrive = if ($Global:LastSelectedDrive) { $Global:LastSelectedDrive } else { Get-SuggestedDriveLetter }
    $txtDrive = New-Object Terminal.Gui.TextField $defaultDrive
    $txtDrive.X = 15; $txtDrive.Y = 3; $txtDrive.Width = 10
    $win.Add($txtDrive)

    $btnPickDrive = New-Object Terminal.Gui.Button "Pick Drive"
    $btnPickDrive.X = 60; $btnPickDrive.Y = 3
    $btnPickDrive.Add_Click({
        $letters = 'D'..'Z' | ForEach-Object { "${$_}:" }
        $choice = Invoke-FuzzyMenu -Items $letters -Prompt "Drive Letter"
        if ($choice) { $txtDrive.Text = $choice }
    })
    $win.Add($btnPickDrive)

    # Mount Name
    $lblMount = New-Object Terminal.Gui.Label "Mount Name:"
    $lblMount.X = 1; $lblMount.Y = 5
    $win.Add($lblMount)

    $defaultMount = if ($Global:LastSelectedMount -and $Global:LastSelectedRemote) {
        $Global:LastSelectedMount
    } elseif ($Global:LastSelectedRemote) {
        Get-MountNameFromPattern -Remote $Global:LastSelectedRemote
    } else {
        ""
    }

    $txtMount = New-Object Terminal.Gui.TextField $defaultMount
    $txtMount.X = 15; $txtMount.Y = 5; $txtMount.Width = 40
    $win.Add($txtMount)

    $btnSuggestMount = New-Object Terminal.Gui.Button "Suggest"
    $btnSuggestMount.X = 60; $btnSuggestMount.Y = 5
    $btnSuggestMount.Add_Click({
        $r = $txtRemote.Text.ToString()
        if (-not [string]::IsNullOrWhiteSpace($r)) {
            $txtMount.Text = Get-MountNameFromPattern -Remote $r
        }
    })
    $win.Add($btnSuggestMount)

    # Preview + mount
    $btnPreviewMount = New-Object Terminal.Gui.Button "Preview && Mount"
    $btnPreviewMount.X = 1; $btnPreviewMount.Y = 8
    $btnPreviewMount.Add_Click({
        $remote = $txtRemote.Text.ToString()
        $drive  = $txtDrive.Text.ToString()
        $mount  = $txtMount.Text.ToString()

        if (-not $remote) {
            [Terminal.Gui.MessageBox]::ErrorQuery("Error","Remote is required.",@("OK")) | Out-Null; return
        }
        if (-not $drive) {
            [Terminal.Gui.MessageBox]::ErrorQuery("Error","Drive is required.",@("OK")) | Out-Null; return
        }
        if (-not $mount) {
            [Terminal.Gui.MessageBox]::ErrorQuery("Error","Mount name is required.",@("OK")) | Out-Null; return
        }
        if (-not (Test-MountName $mount)) {
            [Terminal.Gui.MessageBox]::ErrorQuery("Invalid Name","Mount name not filesystem-safe.",@("OK")) | Out-Null; return
        }

        $ok = Show-MountPreview -Remote "$remote`:" -Drive $drive -MountName $mount -ExtraArgs $script:DefaultVfsArgs
        if ($ok) {
            Invoke-Mount -Remote $remote -Drive $drive -MountName $mount -SkipPreview
            $Global:LastSelectedRemote = $remote
            $Global:LastSelectedDrive  = $drive
            $Global:LastSelectedMount  = $mount
        }
    })
    $win.Add($btnPreviewMount)

    # Persistent button
    $btnPersistent = New-Object Terminal.Gui.Button "Install Persistent Mount"
    $btnPersistent.X = 1; $btnPersistent.Y = 10
    $btnPersistent.Add_Click({
        $remote = $txtRemote.Text.ToString()
        $drive  = $txtDrive.Text.ToString()
        $mount  = $txtMount.Text.ToString()

        if (-not $remote -or -not $drive -or -not $mount) {
            [Terminal.Gui.MessageBox]::ErrorQuery("Error","Remote, drive, and mount name required.",@("OK")) | Out-Null; return
        }
        if (-not (Test-MountName $mount)) {
            [Terminal.Gui.MessageBox]::ErrorQuery("Invalid Name","Mount name not filesystem-safe.",@("OK")) | Out-Null; return
        }

        Install-PersistentMount -Remote $remote -Drive $drive -MountName $mount
    })
    $win.Add($btnPersistent)

    # Plugin hook: panels / menu items
    foreach ($plugin in $Global:LoadedPlugins) {
        if ($plugin.AddPanels) {
            try { $plugin.AddPanels.Invoke($win) } catch { Write-Warning "Plugin '$($plugin.Name)' AddPanels failed: $_" }
        }
        if ($plugin.AddMenuItems) {
            try { $plugin.AddMenuItems.Invoke($win) } catch { Write-Warning "Plugin '$($plugin.Name)' AddMenuItems failed: $_" }
        }
    }

    $top.Add($win)
    [Terminal.Gui.Application]::Run()
}

# =====================================================================
# Launcher menu
# =====================================================================
Function Show-LauncherMenu {
    Apply-ThemeToConsole
    Clear-Host

    $cfg = Load-Config
    $center = $cfg.defaults.centerMenu

    $title = "=== Rclone Mount Toolkit ==="

    if ($center) {
        Write-Centered $title
        Write-Host ""
    } else {
        Write-Host $title -ForegroundColor Cyan
        Write-Host ""
    }

    $fzfAvailable = Test-FzfAvailable
    $tuiAvailable = Test-TuiAvailable

    $options = @(
        @{ Name="Simple Interactive Prompts"; Key="1"; Available=$true;          Action="Simple" },
        @{ Name="fzf Flow";                  Key="2"; Available=$fzfAvailable;   Action="Fzf"    },
        @{ Name="TUI Dashboard";             Key="3"; Available=$tuiAvailable;   Action="Tui"    },
        @{ Name="Command Palette";           Key="4"; Available=$fzfAvailable;   Action="Cmd"    },
        @{ Name="Reload Plugins";            Key="r"; Available=$true;           Action="Reload" },
        @{ Name="Exit";                      Key="0"; Available=$true;           Action="Exit"   }
    )

    foreach ($opt in $options) {
        $mark = if ($opt.Available) { "✔" } else { "✖" }
        $line = "[$($opt.Key)] $mark  $($opt.Name)"

        if ($center) {
            Write-Centered $line
        } else {
            Write-Host $line
        }
    }

    Write-Host ""
    $choice = Read-Host "Choose option"

    $selected = $options | Where-Object { $_.Key -eq $choice }
    if (-not $selected) {
        Write-Warning "Invalid choice."
        return
    }
    if (-not $selected.Available) {
        Write-Warning "'$($selected.Name)' is not available."
        return
    }

    switch ($selected.Action) {
        "Simple" { Start-SimplePrompts }
        "Fzf"    { Start-FzfFlow }
        "Tui"    { Start-TuiDashboard }
        "Cmd"    { Start-CommandPalette }
        "Reload" { Reload-Plugins }
        "Exit"   { return }
    }
}


# =====================================================================
# Entry Point
# =====================================================================
$null = Load-Config
Apply-ThemeToConsole
Load-Plugins

# Non-interactive mode
if ($PSBoundParameters.ContainsKey("Remote") -and
    $PSBoundParameters.ContainsKey("Drive")  -and
    $PSBoundParameters.ContainsKey("MountName") -and
    -not $TrayOnly) {

    Invoke-Mount -Remote $Remote -Drive $Drive -MountName $MountName -SkipPreview
    return
}

# No parameters: show launcher
if ($PSBoundParameters.Count -eq 0) {
    Show-LauncherMenu
}
