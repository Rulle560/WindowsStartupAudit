@{
    RootModule        = 'WindowsStartupAudit.psm1'
    ModuleVersion     = '0.1.0'
    GUID              = '2bcdb8ca-737d-4e77-a5b4-f9467116e09c'
    Author            = 'Rulle560'
    CompanyName       = 'Community'
    Copyright         = '(c) 2026 Rulle560. MIT License.'
    Description       = 'Read-only auditing of common Windows persistence and auto-start locations.'
    PowerShellVersion = '5.1'
    FunctionsToExport = @(
        'ConvertFrom-WsaCommandLine',
        'Get-WsaPersistenceItem',
        'Test-WsaPersistenceItem',
        'Export-WsaReport',
        'Invoke-WindowsStartupAudit'
    )
    CmdletsToExport   = @()
    VariablesToExport = @()
    AliasesToExport   = @()
    PrivateData       = @{
        PSData = @{
            Tags         = @('Windows', 'Security', 'Audit', 'Persistence', 'Startup')
            LicenseUri   = 'https://github.com/Rulle560/WindowsStartupAudit/blob/main/LICENSE'
            ProjectUri   = 'https://github.com/Rulle560/WindowsStartupAudit'
            ReleaseNotes = 'Initial read-only audit release.'
        }
    }
}
