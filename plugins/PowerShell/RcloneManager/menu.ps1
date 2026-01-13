@(
    @{ Key   = "20"; Label = "Rclone Mount Manager"; Action = {
            Import-Module "$PSScriptRoot/RcloneManager.psm1" -Force
            Start-RcloneManager
        }
    }
)
