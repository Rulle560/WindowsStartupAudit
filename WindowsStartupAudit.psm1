Set-StrictMode -Version Latest

function ConvertFrom-WsaCommandLine {
    <#
    .SYNOPSIS
    Splits a Windows command line into an executable path and arguments.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory, ValueFromPipeline)]
        [AllowEmptyString()]
        [string]$CommandLine
    )

    process {
        $expanded = [Environment]::ExpandEnvironmentVariables($CommandLine).Trim()
        $executable = ''
        $arguments = ''
        $wasQuoted = $false

        if ($expanded -match '^\s*"([^"]+)"\s*(.*)$') {
            $executable = $matches[1]
            $arguments = $matches[2]
            $wasQuoted = $true
        }
        elseif ($expanded -match '(?i)^\s*(.+?\.(?:exe|com|cmd|bat|ps1|vbs|js|msi|dll))(?=\s|$)\s*(.*)$') {
            $executable = $matches[1]
            $arguments = $matches[2]
        }
        elseif ($expanded -match '^\s*([^\s]+)\s*(.*)$') {
            $executable = $matches[1]
            $arguments = $matches[2]
        }

        $executable = $executable.Trim().Trim('"').TrimStart('@')
        if ($executable.StartsWith('\??\')) {
            $executable = $executable.Substring(4)
        }

        [pscustomobject]@{
            CommandLine    = $CommandLine
            Expanded       = $expanded
            ExecutablePath = $executable
            Arguments      = $arguments.Trim()
            WasQuoted      = $wasQuoted
        }
    }
}

function Resolve-WsaExecutablePath {
    [CmdletBinding()]
    param([AllowEmptyString()][string]$Path)

    if ([string]::IsNullOrWhiteSpace($Path)) { return '' }

    $expanded = [Environment]::ExpandEnvironmentVariables($Path).Trim().Trim('"')
    if ([System.IO.Path]::IsPathRooted($expanded)) {
        try { return [System.IO.Path]::GetFullPath($expanded) } catch { return $expanded }
    }

    try {
        $resolved = Get-Command -Name $expanded -CommandType Application -ErrorAction Stop |
            Select-Object -First 1 -ExpandProperty Source
        if ($resolved) { return $resolved }
    }
    catch { }

    return $expanded
}

function New-WsaPersistenceItem {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)][string]$Source,
        [Parameter(Mandatory)][string]$Name,
        [AllowEmptyString()][string]$CommandLine,
        [AllowEmptyString()][string]$Location,
        [AllowEmptyString()][string]$User = '',
        [AllowEmptyString()][string]$StartMode = '',
        [AllowEmptyString()][string]$State = ''
    )

    $parsed = ConvertFrom-WsaCommandLine -CommandLine $CommandLine
    $resolvedPath = Resolve-WsaExecutablePath -Path $parsed.ExecutablePath

    [pscustomobject][ordered]@{
        Source         = $Source
        Name           = $Name
        CommandLine    = $CommandLine
        ExecutablePath = $resolvedPath
        Arguments      = $parsed.Arguments
        WasQuoted      = $parsed.WasQuoted
        Location       = $Location
        User           = $User
        StartMode      = $StartMode
        State          = $State
    }
}

function Get-WsaRegistryRunItem {
    [CmdletBinding()]
    param()

    $locations = @(
        'HKCU:\Software\Microsoft\Windows\CurrentVersion\Run',
        'HKCU:\Software\Microsoft\Windows\CurrentVersion\RunOnce',
        'HKLM:\Software\Microsoft\Windows\CurrentVersion\Run',
        'HKLM:\Software\Microsoft\Windows\CurrentVersion\RunOnce',
        'HKLM:\Software\WOW6432Node\Microsoft\Windows\CurrentVersion\Run',
        'HKLM:\Software\WOW6432Node\Microsoft\Windows\CurrentVersion\RunOnce'
    )

    foreach ($location in $locations) {
        if (-not (Test-Path -LiteralPath $location)) { continue }
        try {
            $properties = Get-ItemProperty -LiteralPath $location -ErrorAction Stop
            foreach ($property in $properties.PSObject.Properties) {
                if ($property.Name -like 'PS*' -or $null -eq $property.Value) { continue }
                New-WsaPersistenceItem -Source 'RegistryRun' -Name $property.Name `
                    -CommandLine ([string]$property.Value) -Location $location
            }
        }
        catch {
            Write-Warning "Unable to read $location`: $($_.Exception.Message)"
        }
    }
}

function Get-WsaStartupFolderItem {
    [CmdletBinding()]
    param()

    $folders = @(
        [Environment]::GetFolderPath('Startup'),
        [Environment]::GetFolderPath('CommonStartup')
    ) | Where-Object { $_ } | Select-Object -Unique

    $shell = $null
    try { $shell = New-Object -ComObject WScript.Shell -ErrorAction Stop } catch { }

    foreach ($folder in $folders) {
        if (-not (Test-Path -LiteralPath $folder)) { continue }
        foreach ($file in Get-ChildItem -LiteralPath $folder -File -Force -ErrorAction SilentlyContinue) {
            if ($file.Name -ieq 'desktop.ini') { continue }
            $command = $file.FullName
            if ($file.Extension -ieq '.lnk' -and $shell) {
                try {
                    $shortcut = $shell.CreateShortcut($file.FullName)
                    $command = '"{0}" {1}' -f $shortcut.TargetPath, $shortcut.Arguments
                }
                catch { }
            }
            New-WsaPersistenceItem -Source 'StartupFolder' -Name $file.Name `
                -CommandLine $command.Trim() -Location $folder
        }
    }
}

function Get-WsaScheduledTaskItem {
    [CmdletBinding()]
    param()

    if (-not (Get-Command Get-ScheduledTask -ErrorAction SilentlyContinue)) { return }

    try {
        foreach ($task in Get-ScheduledTask -ErrorAction Stop) {
            foreach ($action in @($task.Actions)) {
                $executeProperty = $action.PSObject.Properties['Execute']
                if ($null -eq $executeProperty -or -not $executeProperty.Value) { continue }
                $argumentsProperty = $action.PSObject.Properties['Arguments']
                $arguments = if ($null -ne $argumentsProperty) { [string]$argumentsProperty.Value } else { '' }
                $command = '"{0}" {1}' -f $executeProperty.Value, $arguments
                New-WsaPersistenceItem -Source 'ScheduledTask' -Name $task.TaskName `
                    -CommandLine $command.Trim() -Location $task.TaskPath `
                    -User ([string]$task.Principal.UserId) -State ([string]$task.State)
            }
        }
    }
    catch {
        Write-Warning "Unable to enumerate scheduled tasks: $($_.Exception.Message)"
    }
}

function Get-WsaServiceItem {
    [CmdletBinding()]
    param()

    try {
        $services = Get-CimInstance -ClassName Win32_Service -ErrorAction Stop |
            Where-Object { $_.StartMode -in @('Auto', 'Automatic') }
        foreach ($service in $services) {
            New-WsaPersistenceItem -Source 'Service' -Name $service.Name `
                -CommandLine ([string]$service.PathName) `
                -Location ('Service: ' + $service.DisplayName) `
                -User ([string]$service.StartName) -StartMode ([string]$service.StartMode) `
                -State ([string]$service.State)
        }
    }
    catch {
        Write-Warning "Unable to enumerate services: $($_.Exception.Message)"
    }
}

function Get-WsaPersistenceItem {
    <#
    .SYNOPSIS
    Enumerates common Windows auto-start and persistence locations without changing them.
    #>
    [CmdletBinding()]
    param(
        [ValidateSet('RegistryRun', 'StartupFolder', 'ScheduledTask', 'Service')]
        [string[]]$Source = @('RegistryRun', 'StartupFolder', 'ScheduledTask', 'Service')
    )

    foreach ($selectedSource in $Source) {
        switch ($selectedSource) {
            'RegistryRun'    { Get-WsaRegistryRunItem }
            'StartupFolder'  { Get-WsaStartupFolderItem }
            'ScheduledTask'  { Get-WsaScheduledTaskItem }
            'Service'        { Get-WsaServiceItem }
        }
    }
}

function Add-WsaFinding {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [AllowEmptyCollection()]
        [System.Collections.Generic.List[object]]$List,
        [Parameter(Mandatory)][string]$Code,
        [Parameter(Mandatory)][int]$Score,
        [Parameter(Mandatory)][string]$Message
    )

    $List.Add([pscustomobject]@{ Code = $Code; Score = $Score; Message = $Message })
}

function Test-WsaPersistenceItem {
    <#
    .SYNOPSIS
    Applies explainable risk heuristics to a persistence item.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory, ValueFromPipeline)]
        [psobject]$InputObject,
        [switch]$SkipSignatureCheck
    )

    process {
        $findings = [System.Collections.Generic.List[object]]::new()
        $path = [string]$InputObject.ExecutablePath
        $command = [string]$InputObject.CommandLine
        $exists = $false
        $signatureStatus = 'NotChecked'

        if ($path) {
            $exists = Test-Path -LiteralPath $path -PathType Leaf
            if (-not $exists -and [System.IO.Path]::IsPathRooted($path)) {
                Add-WsaFinding -List $findings -Code 'TARGET_MISSING' -Score 20 `
                    -Message 'The referenced executable or script does not exist.'
            }

            if ($path -match '(?i)\\Users\\[^\\]+\\AppData\\Local\\Temp\\|\\Windows\\Temp\\|\\Downloads\\') {
                Add-WsaFinding -List $findings -Code 'VOLATILE_PATH' -Score 35 `
                    -Message 'The target runs from a temporary or downloads directory.'
            }
            elseif ($path -match '(?i)\\Users\\[^\\]+\\AppData\\|\\Users\\Public\\') {
                Add-WsaFinding -List $findings -Code 'USER_WRITABLE_PATH' -Score 15 `
                    -Message 'The target runs from a commonly user-writable location.'
            }

            if ($path.StartsWith('\\')) {
                Add-WsaFinding -List $findings -Code 'NETWORK_PATH' -Score 20 `
                    -Message 'The target is loaded from a network path.'
            }
        }

        if ($InputObject.Source -eq 'Service' -and -not $InputObject.WasQuoted -and
            $path -match '\s' -and $path -match '(?i)\.exe$') {
            Add-WsaFinding -List $findings -Code 'UNQUOTED_SERVICE_PATH' -Score 40 `
                -Message 'An executable service path containing spaces is not quoted.'
        }

        if ($command -match '(?i)-(?:enc|encodedcommand)\b|FromBase64String\s*\(') {
            Add-WsaFinding -List $findings -Code 'ENCODED_COMMAND' -Score 45 `
                -Message 'The command contains encoded or Base64-decoding behavior.'
        }
        if ($command -match '(?i)\b(?:Invoke-Expression|iex)\b|DownloadString\s*\(') {
            Add-WsaFinding -List $findings -Code 'DYNAMIC_EXECUTION' -Score 40 `
                -Message 'The command contains dynamic execution or download behavior.'
        }
        if ($command -match '(?i)https?://') {
            Add-WsaFinding -List $findings -Code 'REMOTE_URL' -Score 15 `
                -Message 'The command contains a remote URL.'
        }

        if (-not $SkipSignatureCheck -and $exists -and $path -match '(?i)\.(?:exe|dll|sys|ocx)$' -and
            (Get-Command Get-AuthenticodeSignature -ErrorAction SilentlyContinue)) {
            try {
                $signature = Get-AuthenticodeSignature -FilePath $path -ErrorAction Stop
                $signatureStatus = [string]$signature.Status
                if ($signature.Status -eq 'HashMismatch' -or $signature.Status -eq 'NotTrusted') {
                    Add-WsaFinding -List $findings -Code 'SIGNATURE_INVALID' -Score 50 `
                        -Message "The Authenticode signature status is $($signature.Status)."
                }
                elseif ($signature.Status -eq 'NotSigned') {
                    Add-WsaFinding -List $findings -Code 'UNSIGNED_BINARY' -Score 5 `
                        -Message 'The executable does not have an Authenticode signature.'
                }
            }
            catch {
                $signatureStatus = 'CheckFailed'
            }
        }

        $score = 0
        if ($findings.Count -gt 0) {
            $score = [Math]::Min(100, [int](($findings | Measure-Object -Property Score -Sum).Sum))
        }
        $severity = if ($score -ge 70) { 'Critical' }
            elseif ($score -ge 40) { 'High' }
            elseif ($score -ge 20) { 'Medium' }
            elseif ($score -gt 0) { 'Low' }
            else { 'Info' }

        [pscustomobject][ordered]@{
            Source          = $InputObject.Source
            Name            = $InputObject.Name
            Severity        = $severity
            RiskScore       = $score
            FindingCodes    = (($findings | Select-Object -ExpandProperty Code) -join ';')
            FindingMessages = (($findings | Select-Object -ExpandProperty Message) -join ' ')
            CommandLine     = $InputObject.CommandLine
            ExecutablePath  = $path
            Arguments       = $InputObject.Arguments
            TargetExists    = $exists
            SignatureStatus = $signatureStatus
            Location        = $InputObject.Location
            User            = $InputObject.User
            StartMode       = $InputObject.StartMode
            State           = $InputObject.State
        }
    }
}

function ConvertTo-WsaMarkdown {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)][object[]]$Data,
        [Parameter(Mandatory)][datetime]$GeneratedAt
    )

    $builder = [System.Text.StringBuilder]::new()
    [void]$builder.AppendLine('# Windows Startup Audit')
    [void]$builder.AppendLine()
    [void]$builder.AppendLine("Generated: $($GeneratedAt.ToString('u'))")
    [void]$builder.AppendLine()
    [void]$builder.AppendLine('> Heuristic findings are review leads, not proof of malicious behavior.')
    [void]$builder.AppendLine()
    [void]$builder.AppendLine('## Summary')
    [void]$builder.AppendLine()
    [void]$builder.AppendLine("- Items: $($Data.Count)")
    foreach ($level in @('Critical', 'High', 'Medium', 'Low', 'Info')) {
        $count = @($Data | Where-Object Severity -eq $level).Count
        [void]$builder.AppendLine("- ${level}: $count")
    }
    [void]$builder.AppendLine()
    [void]$builder.AppendLine('## Findings')
    [void]$builder.AppendLine()
    [void]$builder.AppendLine('| Severity | Score | Source | Name | Findings | Target |')
    [void]$builder.AppendLine('|---|---:|---|---|---|---|')
    foreach ($row in $Data | Sort-Object -Property `
        @{ Expression = 'RiskScore'; Descending = $true }, Source, Name) {
        $values = @($row.Severity, $row.RiskScore, $row.Source, $row.Name, $row.FindingCodes, $row.ExecutablePath) |
            ForEach-Object { ([string]$_).Replace('|', '\|').Replace("`r", ' ').Replace("`n", ' ') }
        [void]$builder.AppendLine("| $($values -join ' | ') |")
    }
    [void]$builder.AppendLine()
    [void]$builder.AppendLine('## Review notes')
    [void]$builder.AppendLine()
    [void]$builder.AppendLine('- Confirm unexpected entries with the system owner before changing anything.')
    [void]$builder.AppendLine('- Prefer vendor documentation and file signatures when validating a finding.')
    [void]$builder.AppendLine('- This report is read-only and does not remove or disable entries.')
    $builder.ToString()
}

function Export-WsaReport {
    <#
    .SYNOPSIS
    Writes audit results as JSON, CSV, and/or Markdown.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory, ValueFromPipeline)][object[]]$Data,
        [Parameter(Mandatory)][string]$OutputDirectory,
        [ValidateSet('Json', 'Csv', 'Markdown')]
        [string[]]$Format = @('Json', 'Csv', 'Markdown')
    )

    begin { $allData = [System.Collections.Generic.List[object]]::new() }
    process { foreach ($item in $Data) { $allData.Add($item) } }
    end {
        $resolvedOutput = [System.IO.Path]::GetFullPath($OutputDirectory)
        [void](New-Item -ItemType Directory -Path $resolvedOutput -Force)
        $timestamp = Get-Date
        $written = [System.Collections.Generic.List[string]]::new()

        if ($Format -contains 'Json') {
            $path = Join-Path $resolvedOutput 'windows-startup-audit.json'
            @($allData) | ConvertTo-Json -Depth 6 | Set-Content -LiteralPath $path -Encoding UTF8
            $written.Add($path)
        }
        if ($Format -contains 'Csv') {
            $path = Join-Path $resolvedOutput 'windows-startup-audit.csv'
            @($allData) | Export-Csv -LiteralPath $path -NoTypeInformation -Encoding UTF8
            $written.Add($path)
        }
        if ($Format -contains 'Markdown') {
            $path = Join-Path $resolvedOutput 'windows-startup-audit.md'
            ConvertTo-WsaMarkdown -Data @($allData) -GeneratedAt $timestamp |
                Set-Content -LiteralPath $path -Encoding UTF8
            $written.Add($path)
        }
        return $written
    }
}

function Invoke-WindowsStartupAudit {
    <#
    .SYNOPSIS
    Runs a read-only Windows startup audit and exports reports.
    #>
    [CmdletBinding()]
    param(
        [string]$OutputDirectory = (Join-Path (Get-Location) ('wsa-report-' + (Get-Date -Format 'yyyyMMdd-HHmmss'))),
        [ValidateSet('RegistryRun', 'StartupFolder', 'ScheduledTask', 'Service')]
        [string[]]$Source = @('RegistryRun', 'StartupFolder', 'ScheduledTask', 'Service'),
        [ValidateSet('Json', 'Csv', 'Markdown')]
        [string[]]$Format = @('Json', 'Csv', 'Markdown'),
        [switch]$SkipSignatureCheck,
        [switch]$PassThru
    )

    $results = @(Get-WsaPersistenceItem -Source $Source |
        Test-WsaPersistenceItem -SkipSignatureCheck:$SkipSignatureCheck)
    $written = @(Export-WsaReport -Data $results -OutputDirectory $OutputDirectory -Format $Format)

    Write-Verbose ("Audited {0} items. Reports: {1}" -f $results.Count, ($written -join ', '))
    if ($PassThru) { return $results }
    return $written
}

Export-ModuleMember -Function @(
    'ConvertFrom-WsaCommandLine',
    'Get-WsaPersistenceItem',
    'Test-WsaPersistenceItem',
    'Export-WsaReport',
    'Invoke-WindowsStartupAudit'
)
