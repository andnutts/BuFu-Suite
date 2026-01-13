param()

if (-not $Global:LoadedPlugins) {
    $Global:LoadedPlugins = @()
}
if (-not $Global:Config) {
    $Global:Config = Load-Config
}

$cfg = $Global:Config.plugins.ExampleStatusPanel
if ($cfg -and $cfg.enabled -eq $false) {
    return
}

$PluginUI = @{
    Name = "ExampleStatusPanel"

    AddPanels = {
        param($Window)

        $y = if ($cfg -and $cfg.labelY) { [int]$cfg.labelY } else { 14 }

        $label = New-Object Terminal.Gui.Label "Status: Ready"
        $label.X = 1
        $label.Y = $y

        $Window.Add($label)

        Start-Job -ScriptBlock {
            param($WinHandle)

            $states = "Ready","Mounted","Idle","Syncing"
            $i = 0
            while ($true) {
                $state = $states[$i % $states.Count]
                $i++

                Write-Host "[ExampleStatusPanel] State => $state"
                Start-Sleep -Seconds 5
            }
        } -ArgumentList $Window | Out-Null
    }

    AddMenuItems = {
        param($Window)
        [Terminal.Gui.MessageBox]::Query("Example Plugin","This is ExampleStatusPanel plugin.", @("OK")) | Out-Null
    }

    AddCommands = {
        param([ref]$CommandList)
        $CommandList.Value += "Show ExampleStatus Info"
    }

    InvokeCommand = {
        param($CommandName)
        if ($CommandName -eq "Show ExampleStatus Info") {
            Write-Host "[ExampleStatusPanel] Current status: Ready (example)" -ForegroundColor Cyan
            return $true
        }
        return $false
    }
}

$Global:LoadedPlugins += $PluginUI
