Import-Module "$PSScriptRoot/MenuEngine.psm1" -Force

function Show-MainMenu {
    while ($true) {
        Clear-Host
        Write-Host "=== ESP Suite Unified Menu ===" -ForegroundColor Cyan

        Write-Host "1. PowerTree Dashboard (TUI)"
        Write-Host "2. Switch PowerTree Profile"
        Write-Host "3. Edit PowerTree Config"
        Write-Host "4. Preview PowerTree Preset"
        Write-Host "5. Command Palette (fzf)"
        Write-Host "6. Run Post-Migration Validator"
        Write-Host "0. Exit"

        switch (Read-Host ">") {
            "1" { Show-PowerTreeDashboard }
            "2" { Switch-PowerTreeProfile }
            "3" { Edit-PowerTreeConfig }
            "4" { Preview-PowerTreePreset }
            "5" { Invoke-CommandPalette }
            "6" { Invoke-PostMigrationValidator }
            "0" { return }
        }
    }
}

Show-MainMenu
