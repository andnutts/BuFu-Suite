Add-Type -Path "$PSScriptRoot/Terminal.Gui.dll"

function Show-PowerTreeDashboard {
    $config = Get-PowerTreeConfig

    [Terminal.Gui.Application]::Init()
    $top = [Terminal.Gui.Toplevel]::new()

    $win = [Terminal.Gui.Window]::new("PowerTree Dashboard")
    $win.X = 0
    $win.Y = 1
    $win.Width = [Terminal.Gui.Dim]::Fill()
    $win.Height = [Terminal.Gui.Dim]::Fill()

    $presetList = [Terminal.Gui.ListView]::new($config.Presets.Keys)
    $presetList.Width = 25
    $presetList.Height = [Terminal.Gui.Dim]::Fill()

    $details = [Terminal.Gui.TextView]::new()
    $details.X = 26
    $details.Width = [Terminal.Gui.Dim]::Fill()
    $details.Height = 10
    $details.ReadOnly = $true

    $preview = [Terminal.Gui.TextView]::new()
    $preview.X = 26
    $preview.Y = 11
    $preview.Width = [Terminal.Gui.Dim]::Fill()
    $preview.Height = [Terminal.Gui.Dim]::Fill()
    $preview.ReadOnly = $true

    $presetList.add_SelectedItemChanged({
        $name = $presetList.Source[$presetList.SelectedItem]
        $details.Text = ($config.Presets[$name] | ConvertTo-Json -Depth 20)
    })

    $btnPreview = [Terminal.Gui.Button]::new("Preview")
    $btnPreview.X = 26
    $btnPreview.Y = 0
    $btnPreview.add_Click({
        $name = $presetList.Source[$presetList.SelectedItem]
        $preview.Text = (Invoke-PowerTreePreview -Preset $name)
    })

    $btnApply = [Terminal.Gui.Button]::new("Apply")
    $btnApply.X = 36
    $btnApply.Y = 0
    $btnApply.add_Click({
        $name = $presetList.Source[$presetList.SelectedItem]
        Switch-PowerTreeProfile -Preset $name
    })

    $win.Add($presetList, $details, $preview, $btnPreview, $btnApply)
    $top.Add($win)

    [Terminal.Gui.Application]::Run($top)
}
