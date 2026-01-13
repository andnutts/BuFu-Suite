param()

if (-not $Global:LoadedPlugins) {
    $Global:LoadedPlugins = @()
}
if (-not $Global:Config) {
    $Global:Config = Load-Config
}

$cfg = $Global:Config.plugins.ProfileQuickSelect
if ($cfg -and $cfg.enabled -eq $false) {
    return
}

$PluginUI = @{
    Name = "ProfileQuickSelect"

    AddPanels = {
        param($Window)

        if (-not $Global:Config.profiles) { return }

        $label = New-Object Terminal.Gui.Label "Profiles:"
        $label.X = 1
        $label.Y = 12
        $Window.Add($label)

        $btn = New-Object Terminal.Gui.Button "Select Profile"
        $btn.X = 15
        $btn.Y = 12

        $btn.Add_Click({
            $names = $Global:Config.profiles.PSObject.Properties.Name
            if (-not $names -or $names.Count -eq 0) {
                [Terminal.Gui.MessageBox]::ErrorQuery("Profiles","No profiles defined in config.json.", @("OK")) | Out-Null
                return
            }

            $choice = Invoke-FuzzyMenu -Items $names -Prompt "Profile"
            if (-not $choice) { return }

            $profile = $Global:Config.profiles.$choice
            if ($profile.remote)    { $Global:LastSelectedRemote = $profile.remote }
            if ($profile.drive)     { $Global:LastSelectedDrive  = $profile.drive }
            if ($profile.mountName) { $Global:LastSelectedMount  = $profile.mountName }

            [Terminal.Gui.MessageBox]::Query("Profile Applied",
                "Remote: $($profile.remote)`nDrive: $($profile.drive)`nMount: $($profile.mountName)",
                @("OK")) | Out-Null
        })

        $Window.Add($btn)
    }

    AddMenuItems = {
        param($Window)
        # Could add additional profile management UI here later
    }

    AddCommands = {
        param([ref]$CommandList)
        $CommandList.Value += "Select Profile"
    }

    InvokeCommand = {
        param($CommandName)
        if ($CommandName -eq "Select Profile") {
            $names = $Global:Config.profiles.PSObject.Properties.Name
            if (-not $names -or $names.Count -eq 0) {
                Write-Warning "No profiles defined in config.json."
                return $true
            }

            $choice = Invoke-FuzzyMenu -Items $names -Prompt "Profile"
            if (-not $choice) { return $true }

            $profile = $Global:Config.profiles.$choice
            Write-Host "Profile '$choice' selected:" -ForegroundColor Cyan
            Write-Host "  Remote:    $($profile.remote)"
            Write-Host "  Drive:     $($profile.drive)"
            Write-Host "  MountName: $($profile.mountName)"

            $Global:LastSelectedRemote = $profile.remote
            $Global:LastSelectedDrive  = $profile.drive
            $Global:LastSelectedMount  = $profile.mountName
            return $true
        }
        return $false
    }
}

$Global:LoadedPlugins += $PluginUI
