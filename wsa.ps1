[CmdletBinding()]
param(
    [string]$OutputDirectory = (Join-Path (Get-Location) ('wsa-report-' + (Get-Date -Format 'yyyyMMdd-HHmmss'))),
    [ValidateSet('RegistryRun', 'StartupFolder', 'ScheduledTask', 'Service')]
    [string[]]$Source = @('RegistryRun', 'StartupFolder', 'ScheduledTask', 'Service'),
    [ValidateSet('Json', 'Csv', 'Markdown')]
    [string[]]$Format = @('Json', 'Csv', 'Markdown'),
    [switch]$SkipSignatureCheck
)

$ErrorActionPreference = 'Stop'
Import-Module (Join-Path $PSScriptRoot 'WindowsStartupAudit.psd1') -Force

$reports = Invoke-WindowsStartupAudit -OutputDirectory $OutputDirectory -Source $Source `
    -Format $Format -SkipSignatureCheck:$SkipSignatureCheck

Write-Host "Audit complete. Reports:" -ForegroundColor Green
$reports | ForEach-Object { Write-Host "  $_" }
