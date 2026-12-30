#Requires -Version 5.1
<#
.SYNOPSIS
Read-only, bounded local PKI metadata report; never exports private keys.
.DESCRIPTION
Inspects only the current user and computer Personal stores, optional local
CA service/configuration, and bounded CA Security audit metadata. Does not
contact publication endpoints, validate chain/bindings or change any state.
NoEvents and NoItems are not proof of completeness; QueryFailed is distinct.
Reports contain identity metadata: store and share through authorized paths.
#>
[CmdletBinding()]
param(
    [ValidateSet('Endpoint','CA')][string]$Role = 'Endpoint',
    [ValidateRange(1,3650)][int]$Days = 30,
    [ValidateRange(1,1440)][int]$Minutes = 15,
    [ValidateRange(1,1000)][int]$MaxRows = 100
)
$now = Get-Date
$until = $now.AddDays($Days)
$since = $now.AddMinutes(-$Minutes)
function New-ReportSection {
    param([string]$Section,[string]$State,[object[]]$Rows,[int]$Total,
        [bool]$PossiblyTruncated,[string]$ErrorId)
    [pscustomobject]@{
        Host=$env:COMPUTERNAME
        Role=$Role
        Section=$Section
        TimeUtc=$now.ToUniversalTime().ToString('o')
        State=$State
        Count=$Rows.Count
        Total=$Total
        PossiblyTruncated=$PossiblyTruncated
        ErrorId=$ErrorId
        Rows=$Rows
    }
}
foreach ($scope in 'LocalMachine','CurrentUser') {
    $path = "Cert:\$scope\My"
    try {
        $items = @(Get-ChildItem -LiteralPath $path -ErrorAction Stop |
            Where-Object { $_.NotAfter -le $until -or $_.NotBefore -gt $now } |
            Sort-Object NotAfter)
        $rows = @(foreach ($c in @($items | Select-Object -First $MaxRows)) {
            $status = if ($c.NotAfter -le $now) { 'Expired' }
                elseif ($c.NotBefore -gt $now) { 'NotYetValid' }
                else { 'Expiring' }
            [pscustomobject]@{
                Store=$path
                Subject=$c.Subject
                Issuer=$c.Issuer
                Serial=$c.SerialNumber
                Thumbprint=$c.Thumbprint
                NotBeforeUtc=$c.NotBefore.ToUniversalTime().ToString('o')
                NotAfterUtc=$c.NotAfter.ToUniversalTime().ToString('o')
                HasPrivateKey=$c.HasPrivateKey
                DateState=$status
                DaysThreshold=$Days
            }
        })
        $state = if ($items.Count) { 'Observed' } else { 'NoItems' }
        New-ReportSection -Section $path -State $state -Rows $rows -Total $items.Count -PossiblyTruncated ($items.Count -gt $MaxRows)
    } catch {
        New-ReportSection -Section $path -State 'QueryFailed' -Rows @() -Total 0 -PossiblyTruncated $false -ErrorId $_.FullyQualifiedErrorId
    }
}
if ($Role -eq 'CA') {
    try {
        $svc = Get-Service CertSvc -ErrorAction Stop
        New-ReportSection -Section 'CertSvc' -State 'Observed' -Rows @([pscustomobject]@{Name=$svc.Name;Status=[string]$svc.Status}) -Total 1 -PossiblyTruncated $false
    } catch {
        New-ReportSection -Section 'CertSvc' -State 'QueryFailed' -Rows @() -Total 0 -PossiblyTruncated $false -ErrorId $_.FullyQualifiedErrorId
    }
    try {
        $config = 'HKLM:\SYSTEM\CurrentControlSet\Services\CertSvc\Configuration'
        $baseConfig = Get-ItemProperty -LiteralPath $config -ErrorAction Stop
        $active = $baseConfig.Active
        if (-not $active) { throw 'No active CA name' }
        $ca = Get-ItemProperty -LiteralPath (Join-Path $config $active) -ErrorAction Stop
        $row = [pscustomobject]@{
            CAName=$active
            AuditFilter=$ca.AuditFilter
            DBDirectory=$baseConfig.DBDirectory
            DBLogDirectory=$baseConfig.DBLogDirectory
            CRLPeriod=$ca.CRLPeriod
            CRLPeriodUnits=$ca.CRLPeriodUnits
            CRLDeltaPeriod=$ca.CRLDeltaPeriod
            CRLDeltaPeriodUnits=$ca.CRLDeltaPeriodUnits
            CRLPublicationURLs=$ca.CRLPublicationURLs
            CACertPublicationURLs=$ca.CACertPublicationURLs
        }
        New-ReportSection -Section 'CAConfiguration' -State 'Observed' -Rows @($row) -Total 1 -PossiblyTruncated $false
    } catch {
        New-ReportSection -Section 'CAConfiguration' -State 'QueryFailed' -Rows @() -Total 0 -PossiblyTruncated $false -ErrorId $_.FullyQualifiedErrorId
    }
    try {
        $events = @(Get-WinEvent -FilterHashtable @{
            LogName='Security'
            ProviderName='Microsoft-Windows-Security-Auditing'
            Id=(4868..4900)
            StartTime=$since
            EndTime=$now
        } -MaxEvents $MaxRows -ErrorAction Stop)
        $rows = @(foreach ($e in $events) {
            $fields = @{}
            foreach ($n in ([xml]$e.ToXml()).Event.EventData.Data) {
                $fields[[string]$n.Name] = [string]$n.'#text'
            }
            [pscustomobject]@{
                Host=$e.MachineName
                TimeUtc=$e.TimeCreated.ToUniversalTime().ToString('o')
                Channel=$e.LogName
                EventId=$e.Id
                Version=$e.Version
                RecordId=$e.RecordId
                RequestId=$fields.RequestId
                Requester=$fields.Requester
                SerialNumber=$fields.SerialNumber
                Template=$fields.CertificateTemplate
                Disposition=$fields.Disposition
                Status=$fields.StatusCode
            }
        })
        $state = if ($rows.Count) { 'Observed' } else { 'NoEvents' }
        # Total here is number retrieved, not guaranteed complete event count.
        New-ReportSection -Section 'CAAuditMetadata' -State $state -Rows $rows -Total $rows.Count -PossiblyTruncated ($rows.Count -eq $MaxRows)
    } catch {
        $state = if ($_.FullyQualifiedErrorId -match 'NoMatchingEventsFound') { 'NoEvents' } else { 'QueryFailed' }
        New-ReportSection -Section 'CAAuditMetadata' -State $state -Rows @() -Total 0 -PossiblyTruncated $false -ErrorId $_.FullyQualifiedErrorId
    }
}
