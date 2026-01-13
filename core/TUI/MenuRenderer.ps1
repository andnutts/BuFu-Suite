Add-Type -Path "$PSScriptRoot/Terminal.Gui.dll"

function Show-TuiMenu {
    param([array]$MenuItems, [string]$Title = "ESP Suite")

    [Terminal.Gui.Application]::Init()

    $top = [Terminal.Gui.Toplevel]::new()
    $win = [Terminal.Gui.Window]::new($Title)
    $win.X = 0
    $win.Y = 1
    $win.Width = [Terminal.Gui.Dim]::Fill()
    $win.Height = [Terminal.Gui.Dim]::Fill()

    $list = [Terminal.Gui.ListView]::new($MenuItems.Label)
    $list.Width = [Terminal.Gui.Dim]::Fill()
    $list.Height = [Terminal.Gui.Dim]::Fill()

    $list.add_SelectedItemChanged({
        param($args)
        $index = $args.Item
        $action = $MenuItems[$index].Action
        if ($action) { & $action }
    })

    $win.Add($list)
    $top.Add($win)

    [Terminal.Gui.Application]::Run($top)
}
