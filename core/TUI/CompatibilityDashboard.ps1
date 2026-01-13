Add-Type -Path "$PSScriptRoot/Terminal.Gui.dll"

function Show-CompatibilityDashboard {
    [Terminal.Gui.Application]::Init()

    $top = [Terminal.Gui.Toplevel]::new()
    $win = [Terminal.Gui.Window]::new("ESP Suite Compatibility Dashboard")
    $win.X = 0
    $win.Y = 1
    $win.Width = [Terminal.Gui.Dim]::Fill()
    $win.Height = [Terminal.Gui.Dim]::Fill()

    $output = New-Object System.Text.StringBuilder

    $checks = @(
        "GlobalJsonManager.ps1",
        "SdkValidator.ps1",
        "PluginCompatibilityChecker.ps1",
        "PostMigrationValidator.ps1"
    )

    foreach ($check in $checks) {
        $path = Join-Path "$PSScriptRoot\..\Utils" $check
        if (Test-Path $path) {
            $result = & $path | Out-String
            $output.AppendLine("=== $check ===")
            $output.AppendLine($result)
            $output.AppendLine()
        }
        else {
            $output.AppendLine("Missing: $check")
        }
    }

    $textView = [Terminal.Gui.TextView]::new()
    $textView.Text = $output.ToString()
    $textView.ReadOnly = $true
    $textView.Width = [Terminal.Gui.Dim]::Fill()
    $textView.Height = [Terminal.Gui.Dim]::Fill()

    $win.Add($textView)
    $top.Add($win)

    [Terminal.Gui.Application]::Run($top)
}
