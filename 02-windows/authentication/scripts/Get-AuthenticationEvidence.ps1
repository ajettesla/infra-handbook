#Requires -Version 5.1
<#
.SYNOPSIS
Bounded, read-only local Security authentication event metadata.
.DESCRIPTION
Returns one section per event ID; NoEvents does not establish absence of
activity. Does not export event messages, credentials, ticket material,
command lines or full raw XML. Output still contains sensitive identity/network data.
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory)][ValidateSet('Local','Resource','Authority')][string]$Role,
    [ValidateRange(1,1440)][int]$Minutes = 15,
    [ValidateRange(1,500)][int]$MaxPerId = 30
)
$end = Get-Date
$start = $end.AddMinutes(-$Minutes)
switch ($Role) {
    'Local' { $ids = 4624,4625,4634,4647,4648,4672,4800,4801,4776 }
    'Resource' { $ids = 4624,4625,4634,4648,4672,5140,5145 }
    'Authority' { $ids = 4768,4769,4770,4771,4776,4740 }
}
function Read-Fields {
    param($Event)
    $xml = [xml]$Event.ToXml()
    $map = @{}
    foreach ($item in $xml.Event.EventData.Data) {
        $map[[string]$item.Name] = [string]$item.'#text'
    }
    $map
}
foreach ($id in $ids) {
    try {
        $events = @(Get-WinEvent -FilterHashtable @{
            LogName='Security'
            ProviderName='Microsoft-Windows-Security-Auditing'
            Id=$id
            StartTime=$start
            EndTime=$end
        } -MaxEvents $MaxPerId -ErrorAction Stop)
        $rows = @(foreach ($e in $events) {
            $fields = Read-Fields $e
            [pscustomobject]@{
                Host=$e.MachineName
                Channel=$e.LogName
                EventId=$e.Id
                Version=$e.Version
                RecordId=$e.RecordId
                TimeUtc=$e.TimeCreated.ToUniversalTime().ToString('o')
                TargetUser=$fields.TargetUserName
                TargetDomain=$fields.TargetDomainName
                TargetSid=$fields.TargetUserSid
                SubjectUser=$fields.SubjectUserName
                SubjectSid=$fields.SubjectUserSid
                SubjectLogonId=$fields.SubjectLogonId
                TargetLogonId=$fields.TargetLogonId
                LogonGuid=$fields.LogonGuid
                LogonType=$fields.LogonType
                AuthenticationPackage=$fields.AuthenticationPackageName
                CredentialValidationPackage=$fields.PackageName
                NtLmSubpackage=$fields.LmPackageName
                SourceIp=$fields.IpAddress
                SourcePort=$fields.IpPort
                Workstation=$fields.Workstation
                WorkstationName=$fields.WorkstationName
                ServiceName=$fields.ServiceName
                ResultCode=$fields.Status
                SubStatus=$fields.SubStatus
                TicketEncryptionType=$fields.TicketEncryptionType
                PreAuthType=$fields.PreAuthType
            }
        })
        $state = if ($rows.Count -eq 0) { 'NoEvents' } else { 'Observed' }
        $errorId = $null
    } catch {
        $state = if ($_.FullyQualifiedErrorId -match 'NoMatchingEventsFound') { 'NoEvents' } else { 'QueryFailed' }
        $errorId = $_.FullyQualifiedErrorId
        $rows = @()
    }
    [pscustomobject]@{
        QueriedHost=$env:COMPUTERNAME
        Role=$Role
        EventId=$id
        State=$state
        SinceUtc=$start.ToUniversalTime().ToString('o')
        EndUtc=$end.ToUniversalTime().ToString('o')
        Limit=$MaxPerId
        Count=$rows.Count
        PossiblyTruncated=($rows.Count -eq $MaxPerId)
        ErrorId=$errorId
        Rows=$rows
    }
}
