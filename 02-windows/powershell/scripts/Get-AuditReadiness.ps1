[CmdletBinding()]
param(
    [ValidateRange(1,720)][int]$Hours = 24,
    [ValidateSet('Member','DC','ADFS')][string[]]$Role = @('Member')
)
$since = (Get-Date).AddHours(-$Hours)
$checks = @(
    @{Name='System'; Channel='System'}
    @{Name='Sign-in'; Channel='Security'; Id=4624; Provider='Microsoft-Windows-Security-Auditing'}
    @{Name='Process'; Channel='Security'; Id=4688; Provider='Microsoft-Windows-Security-Auditing'}
    @{Name='Task'; Channel='Microsoft-Windows-TaskScheduler/Operational'}
    @{Name='Windows PowerShell'; Channel='Microsoft-Windows-PowerShell/Operational'; Id=4104}
    @{Name='PowerShell 7'; Channel='PowerShellCore/Operational'; Id=4104}
)
if ('DC' -in $Role) {
    $checks += @{Name='Directory change'; Channel='Security'; Service='NTDS'; Id=5136; Provider='Microsoft-Windows-Security-Auditing'}
}
if ('ADFS' -in $Role) {
    $checks += @{Name='Federation admin'; Channel='AD FS/Admin'; Service='adfssrv'}
    $checks += @{Name='Federation audit'; Channel='Security'; Service='adfssrv'; Id=1200,1201,1202,1203; Provider='AD FS Auditing'}
}
foreach ($check in $checks) {
    $row = [pscustomobject]@{
        HostName=$env:COMPUTERNAME
        CheckedUtc=[datetime]::UtcNow.ToString('o')
        SinceUtc=$since.ToUniversalTime().ToString('o')
        Check=$check.Name
        Channel=$check.Channel
        State='QueryFailed'
        LatestUtc=$null
        EventId=$null
        Detail=$null
    }
    try {
        if ($check.Service -and !(Get-Service -Name $check.Service -ErrorAction Stop)) {
            $row.State = 'RoleMissing'
        } else {
            $log = Get-WinEvent -ListLog $check.Channel -ErrorAction Stop
            if (!$log.IsEnabled) {
                $row.State = 'Disabled'
            } else {
                $filter = @{LogName=$check.Channel; StartTime=$since}
                if ($check.Id) { $filter.Id = $check.Id }
                if ($check.Provider) { $filter.ProviderName = $check.Provider }
                $event = Get-WinEvent -FilterHashtable $filter -MaxEvents 1 -ErrorAction Stop
                $row.State = 'Observed'
                $row.LatestUtc = $event.TimeCreated.ToUniversalTime().ToString('o')
                $row.EventId = $event.Id
            }
        }
    } catch {
        $row.Detail = $_.FullyQualifiedErrorId
        if ($_.FullyQualifiedErrorId -match 'NoMatchingEventsFound') {
            $row.State = 'NoEvents'
        } elseif ($_.Exception -is [System.Diagnostics.Eventing.Reader.EventLogNotFoundException] -or
                  $_.FullyQualifiedErrorId -match 'NoMatchingLogsFound') {
            $row.State = 'ChannelMissing'
        } elseif ($_.FullyQualifiedErrorId -match 'NoServiceFoundForGivenName') {
            $row.State = 'RoleMissing'
        } elseif ($_.Exception -is [UnauthorizedAccessException] -or
                  $_.CategoryInfo.Category -eq 'PermissionDenied' -or
                  $_.Exception.HResult -eq -2147024891) {
            $row.State = 'AccessDenied'
        }
    }
    $row
}
