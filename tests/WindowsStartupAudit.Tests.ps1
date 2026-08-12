$ErrorActionPreference = 'Stop'
Import-Module (Join-Path $PSScriptRoot '..\WindowsStartupAudit.psd1') -Force

$script:Passed = 0
$script:Failed = 0

function Assert-Equal {
    param([string]$Name, $Actual, $Expected)
    if ($Actual -ceq $Expected) {
        $script:Passed++
        Write-Host "PASS $Name" -ForegroundColor Green
    }
    else {
        $script:Failed++
        Write-Host "FAIL $Name`n  Expected: $Expected`n  Actual:   $Actual" -ForegroundColor Red
    }
}

$quoted = ConvertFrom-WsaCommandLine '"C:\Program Files\Example\app.exe" --quiet'
Assert-Equal 'quoted executable' $quoted.ExecutablePath 'C:\Program Files\Example\app.exe'
Assert-Equal 'quoted arguments' $quoted.Arguments '--quiet'
Assert-Equal 'quoted flag' $quoted.WasQuoted $true

$unquoted = ConvertFrom-WsaCommandLine 'C:\Program Files\Example\app.exe --quiet'
Assert-Equal 'unquoted executable' $unquoted.ExecutablePath 'C:\Program Files\Example\app.exe'
Assert-Equal 'unquoted flag' $unquoted.WasQuoted $false

$encodedItem = [pscustomobject]@{
    Source = 'ScheduledTask'; Name = 'Demo';
    CommandLine = 'powershell.exe -EncodedCommand ZQBjAGgAbwA=';
    ExecutablePath = 'powershell.exe'; Arguments = '-EncodedCommand ZQBjAGgAbwA=';
    WasQuoted = $false; Location = '\'; User = ''; StartMode = ''; State = 'Ready'
}
$encodedResult = $encodedItem | Test-WsaPersistenceItem -SkipSignatureCheck
Assert-Equal 'encoded command severity' $encodedResult.Severity 'High'
Assert-Equal 'encoded command code' $encodedResult.FindingCodes 'ENCODED_COMMAND'

$safeItem = [pscustomobject]@{
    Source = 'ScheduledTask'; Name = 'SafeDemo';
    CommandLine = 'notepad.exe'; ExecutablePath = "$env:WINDIR\System32\notepad.exe";
    Arguments = ''; WasQuoted = $false; Location = '\'; User = '';
    StartMode = ''; State = 'Ready'
}
$safeResult = $safeItem | Test-WsaPersistenceItem -SkipSignatureCheck
Assert-Equal 'safe item severity' $safeResult.Severity 'Info'

$unquotedService = [pscustomobject]@{
    Source = 'Service'; Name = 'DemoService';
    CommandLine = 'C:\Program Files\Demo Service\service.exe --run';
    ExecutablePath = 'C:\Program Files\Demo Service\service.exe'; Arguments = '--run';
    WasQuoted = $false; Location = 'Service: Demo'; User = 'LocalSystem';
    StartMode = 'Auto'; State = 'Running'
}
$serviceResult = $unquotedService | Test-WsaPersistenceItem -SkipSignatureCheck
Assert-Equal 'unquoted service path finding' `
    ($serviceResult.FindingCodes -like '*UNQUOTED_SERVICE_PATH*') $true

$testOutput = Join-Path $env:TEMP ('wsa-test-' + [guid]::NewGuid().ToString('N'))
try {
    $written = @(Export-WsaReport -Data @($encodedResult, $safeResult) `
        -OutputDirectory $testOutput -Format Json, Csv, Markdown)
    Assert-Equal 'three reports written' $written.Count 3
    Assert-Equal 'JSON report exists' (Test-Path (Join-Path $testOutput 'windows-startup-audit.json')) $true
    Assert-Equal 'CSV report exists' (Test-Path (Join-Path $testOutput 'windows-startup-audit.csv')) $true
    Assert-Equal 'Markdown report exists' (Test-Path (Join-Path $testOutput 'windows-startup-audit.md')) $true
}
finally {
    if (Test-Path -LiteralPath $testOutput) {
        Remove-Item -LiteralPath $testOutput -Recurse -Force
    }
}

Write-Host "`nPassed: $script:Passed  Failed: $script:Failed"
if ($script:Failed -gt 0) { exit 1 }
