# Local data only. Return metadata for the newest matching event per ID.
[CmdletBinding()]
param(
    [Parameter(Mandatory)][ValidateSet('DC','ADFS','Logon','NTLM','LDAP','Member')][string]$Role,
    [datetime]$Since = (Get-Date).AddMinutes(-15)
)
if ($Since -gt (Get-Date)) { throw 'Since must not be in the future.' }
$channel = 'Security'
$provider = 'Microsoft-Windows-Security-Auditing'
switch ($Role) {
    'DC' { $ids = 4720,4722,4723,4724,4725,4726,4738,4740,4767,4781,4741,4742,4743,
        4727,4728,4729,4730,4731,4732,4733,4734,4754,4756,4757,4758,
        4768,4769,4770,4771,4776,4662,5136,5137,5138,5139,5141,4719,4739 }
    'ADFS' { $ids = 1200..1207; $provider = 'AD FS Auditing' }
    'Logon' { $ids = 4624,4625,4634,4647,4648,4672,4776 }
    'NTLM' { $ids = 8001..8004; $channel = 'Microsoft-Windows-NTLM/Operational'; $provider = $null }
    'LDAP' { $ids = 2886,2887,2888,2889,3039,1644; $channel = 'Directory Service'; $provider = $null }
    'Member' { $ids = 4656,4657,4660,4663,4688,4697,4698,4699,4700,4701,4702,5140,5145 }
}
$checks = @([pscustomobject]@{Log=$channel; Provider=$provider; Ids=$ids})
if ($Role -eq 'ADFS') {
    $checks += [pscustomobject]@{Log='AD FS/Admin'; Provider=$null; Ids=@(364)}
}
function Get-ReadFailureState {
    param($Failure)
    if ($Failure.FullyQualifiedErrorId -match 'NoMatchingEventsFound') { return 'NoEvents' }
    if ($Failure.FullyQualifiedErrorId -match 'NoMatchingProvidersFound') { return 'ProviderMissing' }
    if ($Failure.FullyQualifiedErrorId -match 'NoMatchingLogsFound') { return 'ChannelMissing' }
    if ($Failure.Exception -is [UnauthorizedAccessException] -or
        $Failure.CategoryInfo.Category -eq 'PermissionDenied' -or
        $Failure.Exception.HResult -eq -2147024891) { return 'AccessDenied' }
    return 'QueryFailed'
}
foreach ($check in $checks) {
    $state = $null
    $detail = $null
    try {
        $log = Get-WinEvent -ListLog $check.Log -ErrorAction Stop
        if (!$log.IsEnabled) { $state = 'Disabled' }
    } catch {
        $state = Get-ReadFailureState $_
        $detail = $_.FullyQualifiedErrorId
    }
    foreach ($eventId in $check.Ids) {
        $row = [pscustomobject]@{
            Node=$env:COMPUTERNAME
            Channel=$check.Log
            Provider=$check.Provider
            Id=$eventId
            SinceUtc=$Since.ToUniversalTime().ToString('o')
            State=$state
            TimeUtc=$null
            RecordId=$null
            ActivityId=$null
            Detail=$detail
        }
        if (!$state) {
            $filter = @{LogName=$check.Log; Id=$eventId; StartTime=$Since}
            if ($check.Provider) { $filter.ProviderName=$check.Provider }
            try {
                $event = Get-WinEvent -FilterHashtable $filter -MaxEvents 1 -ErrorAction Stop
                if ($null -eq $event) { $row.State = 'NoEvents' }
                else {
                    $row.State = 'Observed'
                    $row.Provider = $event.ProviderName
                    $row.TimeUtc = $event.TimeCreated.ToUniversalTime().ToString('o')
                    $row.RecordId = $event.RecordId
                    $row.ActivityId = $event.ActivityId
                }
            } catch {
                $row.State = Get-ReadFailureState $_
                $row.Detail = $_.FullyQualifiedErrorId
            }
        }
        $row
    }
}

