Import-Module "$PSScriptRoot/MenuEngine.psm1" -Force

Show-UniversalMenu

$menu = Load-PluginMenus
. "$PSScriptRoot/TUI/MenuRenderer.ps1"
Show-TuiMenu -MenuItems $menu
