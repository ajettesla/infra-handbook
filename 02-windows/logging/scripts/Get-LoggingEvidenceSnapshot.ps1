# Read-only local source evidence; no message payloads, changes, or uploads.
[CmdletBinding()]
param(
    [ValidateNotNullOrEmpty()][string[]]$LogName = @('System','Application','Security'),
    [int[]]$Id,
    [string]$ProviderName,
    [ValidateRange(1,1440)][int]$Minutes = 15,
    [ValidateRange(1,200)][int]$MaxRows = 30,
    [switch]$IncludeAuditPolicy
)
$ErrorActionPreference = 'Stop'
if ($LogName.Count -gt 10) { throw 'Specify at most 10 exact local channels' }
foreach ($name in $LogName) {
    if ([string]::IsNullOrWhiteSpace($name) -or $name.IndexOfAny([char[]]'*?[]') -ge 0) {
        throw 'Specify literal channel names, not wildcard patterns'
    }
}
if ($ProviderName -and $ProviderName.IndexOfAny([char[]]'*?[]') -ge 0) { throw 'Use exact provider name' }
$end = Get-Date
$start = $end.AddMinutes(-$Minutes)
$results = foreach ($name in $LogName) {
    $result = [ordered]@{
        LogName=$name; Status='Unknown'; Detail=$null; Enabled=$null
        Mode=$null; MaximumSizeBytes=$null; RecordCount=$null
        OldestRecordNumber=$null; Records=@()
    }
    try {
        $config = Get-WinEvent -ListLog $name -ErrorAction Stop
        if ($config.LogName -ne $name) { throw 'Unexpected resolved channel' }
        $result.Enabled = $config.IsEnabled
        $result.Mode = [string]$config.LogMode
        $result.MaximumSizeBytes = $config.MaximumSizeInBytes
        $result.RecordCount = $config.RecordCount
        $result.OldestRecordNumber = $config.OldestRecordNumber
        if (-not $config.IsEnabled) {
            $result.Status = 'ChannelDisabled'
        } else {
            $filter = @{ LogName=$name; StartTime=$start; EndTime=$end }
            if ($Id.Count) { $filter.Id = $Id }
            if ($ProviderName) { $filter.ProviderName = $ProviderName }
            try {
                $records = @(Get-WinEvent -FilterHashtable $filter -MaxEvents ($MaxRows+1) -ErrorAction Stop)
                $result.Status = if ($records.Count -gt $MaxRows) { 'Truncated' } else { 'OK' }
                $result.Records = @($records | Select-Object -First $MaxRows | ForEach-Object {
                    [pscustomobject]@{
                        Computer=$_.MachineName; Channel=$_.LogName; Provider=$_.ProviderName
                        Id=$_.Id; Version=$_.Version; RecordId=$_.RecordId
                        UTC=$_.TimeCreated.ToUniversalTime(); Level=$_.Level; Keywords=$_.Keywords
                    }
                })
            } catch {
                if ($_.FullyQualifiedErrorId -like 'NoMatchingEventsFound,*') {
                    $result.Status='NoEvents'
                } else {
                    $result.Status='QueryFailed'
                    $result.Detail=$_.FullyQualifiedErrorId
                }
            }
        }
    } catch {
        $result.Status = if ($_.FullyQualifiedErrorId -like 'NoMatchingLogsFound,*') {
            'NotPresent'
        } else { 'ConfigurationQueryFailed' }
        $result.Detail = $_.FullyQualifiedErrorId
    }
    [pscustomobject]$result
}
$policy = $null
if ($IncludeAuditPolicy) {
    try {
        $lines = @(auditpol.exe /get /category:* /r 2>&1)
        $code = $LASTEXITCODE
        $policy = [pscustomobject]@{
            ExitCode=$code; Status=if ($code -eq 0) { 'OK' } else { 'Failed' }
            Output=@($lines | ForEach-Object { [string]$_ })
        }
    } catch {
        $policy = [pscustomobject]@{ Status='Failed'; Detail=$_.FullyQualifiedErrorId }
    }
}
[pscustomobject]@{
    Computer=$env:COMPUTERNAME; StartUTC=$start.ToUniversalTime(); EndUTC=$end.ToUniversalTime()
    Filters=[pscustomobject]@{ Id=$Id; ProviderName=$ProviderName; MaxRowsPerChannel=$MaxRows }
    Channels=@($results); AuditPolicy=$policy
}
