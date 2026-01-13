@(
    @{
        Key = "20"
        Label = "SSH Manager"
        Action = {
            Import-Module "$PSScriptRoot/SshManager.psm1" -Force
            Show-SshManagerMenu
        }
    }
)
