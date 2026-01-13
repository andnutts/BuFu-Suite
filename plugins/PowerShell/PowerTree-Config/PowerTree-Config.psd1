@{
    RootModule        = 'PowerTree-Config.psm1'
    ModuleVersion     = '1.0.0'
    GUID              = 'b7e3b8c1-4d7e-4e7f-9c3a-ptcfg0000001'
    Author            = 'Nickolas'
    CompanyName       = 'ESP Suite'
    PowerShellVersion = '5.1'
    Description       = 'PowerTree configuration editor, preset selector, validator, and profile switcher.'
    FunctionsToExport = @(
        'Edit-PowerTreeConfig',
        'Select-PowerTreePreset',
        'Validate-PowerTreeConfig',
        'Switch-PowerTreeProfile'
    )
}
