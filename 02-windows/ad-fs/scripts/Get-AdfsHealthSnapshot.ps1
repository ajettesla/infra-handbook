# Read-only local health snapshot; no token contents or private keys.
[CmdletBinding()]
param(
    [ValidateSet('Federation','Proxy')]
    [string]$Role = 'Federation',
    [ValidateRange(1,1440)]
    [int]$Minutes = 30,
    [ValidateRange(1,500)]
    [int]$MaxRows = 50
)
$ErrorActionPreference = 'Stop'
function Get-Section {
    param([string]$Name,[scriptblock]$Query)
    try {
        $rows = @(& $Query | Select-Object -First $MaxRows)
        $status = if ($rows.Count -eq 0) { 'NoRows' } elseif ($rows.Count -eq $MaxRows) { 'PossiblyTruncated' } else { 'OK' }
        [pscustomobject]@{ Name=$Name; Status=$status; Rows=$rows; ErrorId=$null }
    } catch {
        [pscustomobject]@{ Name=$Name; Status='QueryFailed'; Rows=@(); ErrorId=$_.FullyQualifiedErrorId }
    }
}
function Get-EventHeaders {
    param([string]$Name,[hashtable]$Filter)
    try {
        $rows = @(Get-WinEvent -FilterHashtable $Filter -MaxEvents $MaxRows |
            Select-Object TimeCreated,Id,ProviderName,LogName,MachineName,RecordId,ActivityId)
        $status = if ($rows.Count -eq $MaxRows) { 'PossiblyTruncated' } else { 'OK' }
        [pscustomobject]@{ Name=$Name; Status=$status; Rows=$rows; ErrorId=$null }
    } catch {
        $status = if ($_.FullyQualifiedErrorId -like 'NoMatchingEventsFound*') { 'NoEvents' } else { 'QueryFailed' }
        [pscustomobject]@{ Name=$Name; Status=$status; Rows=@(); ErrorId=$_.FullyQualifiedErrorId }
    }
}
$start = (Get-Date).AddMinutes(-$Minutes)
$sections = @(
    Get-Section 'Clock' { [pscustomobject]@{ Computer=$env:COMPUTERNAME; UTC=(Get-Date).ToUniversalTime() } }
    if ($Role -eq 'Federation') {
        Get-Section 'Service' { Get-CimInstance Win32_Service -Filter "Name='adfssrv'" | Select-Object Name,State,StartMode,StartName }
        Get-Section 'Farm' { Get-AdfsFarmInformation | Select-Object CurrentFarmBehavior,FarmNodes }
        Get-Section 'WID sync (SQL farms may not expose this)' { Get-AdfsSyncProperties | Select-Object Role,PrimaryComputerName,LastSyncTime,LastSyncStatus }
        Get-Section 'Settings' { Get-AdfsProperties | Select-Object HostName,AuditLevel,AutoCertificateRollover }
        Get-Section 'Relying parties' { Get-AdfsRelyingPartyTrust | Select-Object Name,Enabled,AccessControlPolicyName,TokenLifetime }
        Get-Section 'Application groups' { Get-AdfsApplicationGroup | Select-Object Name,ApplicationGroupIdentifier }
        Get-Section 'Endpoints' { Get-AdfsEndpoint | Select-Object FullUrl,Enabled,Proxy }
        Get-Section 'Federation certificates' {
            Get-AdfsCertificate | ForEach-Object {
                [pscustomobject]@{ Type=$_.CertificateType; Primary=$_.IsPrimary; Thumbprint=$_.Thumbprint; NotAfter=$_.Certificate.NotAfter }
            }
        }
        Get-Section 'TLS bindings' { Get-AdfsSslCertificate | Select-Object HostName,PortNumber,CertificateHash }
        Get-EventHeaders 'AD FS security audit' @{LogName='Security';ProviderName='AD FS Auditing';Id=1200,1201,1202,1203,1204,1205,1206,1207,1210;StartTime=$start}
        Get-EventHeaders 'AD FS Admin' @{LogName='AD FS/Admin';StartTime=$start}
    } else {
        Get-Section 'Service' { Get-Service appproxysvc | Select-Object Name,Status }
        Get-Section 'Proxy health' { Get-WebApplicationProxyHealth | Select-Object Name,Status }
        Get-Section 'Proxy TLS' { Get-WebApplicationProxySslCertificate | Select-Object HostName,PortNumber,CertificateHash }
        Get-Section 'Published apps' { Get-WebApplicationProxyApplication | Select-Object Name,ExternalUrl,BackendServerUrl,ExternalPreauthentication }
        Get-Section 'WAP channels' { Get-WinEvent -ListLog '*WebApplicationProxy*' | Select-Object LogName,IsEnabled,RecordCount }
        Get-EventHeaders 'WAP Admin' @{LogName='Microsoft-Windows-WebApplicationProxy/Admin';StartTime=$start}
    }
)
[pscustomobject]@{
    Computer=$env:COMPUTERNAME
    Role=$Role
    WindowStartUTC=$start.ToUniversalTime()
    MaxRowsPerSection=$MaxRows
    Sections=$sections
}
