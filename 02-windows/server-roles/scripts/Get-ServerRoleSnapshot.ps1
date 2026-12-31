# Read-only local inventory. No role configuration, secret collection or network calls.
[CmdletBinding()]
param(
    [ValidateSet('All','IIS','HyperV','Clustering','NPS','RRAS','Print','WSUS','WDS','RDS','NLB')]
    [string]$Role = 'All',
    [ValidateRange(1,1440)][int]$Minutes = 30,
    [ValidateRange(1,500)][int]$MaxRows = 50
)
$roles = @{
    IIS = @{ Features=@('Web-*'); Services=@('WAS','W3SVC'); Ports=@(80,443); Logs=@('Microsoft-Windows-IIS-Configuration/Operational') }
    HyperV = @{ Features=@('Hyper-V*'); Services=@('vmms','vmcompute'); Ports=@(2179,6600); Logs=@('Microsoft-Windows-Hyper-V-VMMS-Admin','Microsoft-Windows-Hyper-V-Worker-Admin') }
    Clustering = @{ Features=@('Failover-Clustering'); Services=@('ClusSvc'); Ports=@(3343); Logs=@('Microsoft-Windows-FailoverClustering/Operational') }
    NPS = @{ Features=@('NPAS*'); Services=@('IAS'); Ports=@(1812,1813); Logs=@('Security') }
    RRAS = @{ Features=@('RemoteAccess','DirectAccess-VPN','Routing'); Services=@('RemoteAccess','RasMan'); Ports=@(500,4500,443); Logs=@('Microsoft-Windows-RemoteAccess/Operational') }
    Print = @{ Features=@('Print-*'); Services=@('Spooler'); Ports=@(135,445,631); Logs=@('Microsoft-Windows-PrintService/Admin','Microsoft-Windows-PrintService/Operational') }
    WSUS = @{ Features=@('UpdateServices*'); Services=@('WsusService','W3SVC'); Ports=@(8530,8531); Logs=@('Microsoft-Windows-WindowsUpdateClient/Operational') }
    WDS = @{ Features=@('WDS*'); Services=@('WDSServer'); Ports=@(67,69,4011); Logs=@('Microsoft-Windows-Deployment-Services-Diagnostics/Operational') }
    RDS = @{ Features=@('RDS-*','Remote-Desktop-Services'); Services=@('TermService','Tssdis','TSGateway','TermServLicensing'); Ports=@(3389,443,3391); Logs=@('Microsoft-Windows-TerminalServices-LocalSessionManager/Operational','Microsoft-Windows-TerminalServices-RemoteConnectionManager/Operational') }
    NLB = @{ Features=@('NLB'); Services=@(); Ports=@(); Logs=@() }
}
$selected = @($Role)
if ($Role -eq 'All') { $selected = @($roles.Keys | Sort-Object) }
$since = (Get-Date).AddMinutes(-$Minutes)
function Get-BoundedResult {
    param([string]$Name, [scriptblock]$Query)
    try {
        $items = @(& $Query)
        $status = 'OK'
        if ($items.Count -eq 0) { $status = 'NoRows' }
        elseif ($items.Count -gt $MaxRows) { $status = 'PossiblyTruncated' }
        [pscustomobject]@{ Name=$Name; Status=$status; Rows=@($items | Select-Object -First $MaxRows) }
    } catch {
        [pscustomobject]@{ Name=$Name; Status='QueryFailed'; ErrorId=$_.FullyQualifiedErrorId; Rows=@() }
    }
}
function Get-RoleEventMetadata {
    param([string]$Channel, [int[]]$Ids, [string]$Provider)
    try {
        $meta = Get-WinEvent -ListLog $Channel -ErrorAction Stop
    } catch {
        $state = 'QueryFailed'
        if ($_.FullyQualifiedErrorId -like 'NoMatchingLogsFound*') { $state = 'NotPresent' }
        return [pscustomobject]@{Name=$Channel; Status=$state; ErrorId=$_.FullyQualifiedErrorId; Rows=@()}
    }
    if (-not $meta.IsEnabled) {
        return [pscustomobject]@{Name=$Channel; Status='ChannelDisabled'; Rows=@()}
    }
    $filter = @{LogName=$Channel; StartTime=$since}
    if ($Ids.Count -gt 0) { $filter.Id=$Ids }
    if ($Provider) { $filter.ProviderName=$Provider }
    try {
        $events = @(Get-WinEvent -FilterHashtable $filter -MaxEvents ($MaxRows+1) -ErrorAction Stop)
        $state = 'OK'
        if ($events.Count -eq 0) { $state = 'NoEvents' }
        elseif ($events.Count -gt $MaxRows) { $state = 'PossiblyTruncated' }
        [pscustomobject]@{
            Name=$Channel; Status=$state
            Rows=@($events | Select-Object -First $MaxRows TimeCreated,MachineName,ProviderName,Id,RecordId,Level)
        }
    } catch {
        $state = 'QueryFailed'
        if ($_.FullyQualifiedErrorId -like 'NoMatchingEventsFound*') { $state = 'NoEvents' }
        [pscustomobject]@{Name=$Channel; Status=$state; ErrorId=$_.FullyQualifiedErrorId; Rows=@()}
    }
}
foreach ($name in $selected) {
    $spec = $roles[$name]
    $feature = Get-BoundedResult 'Features' {
        Get-WindowsFeature -Name $spec.Features -ErrorAction Stop |
            Select-Object Name,InstallState,FeatureType -First ($MaxRows+1)
    }
    $services = Get-BoundedResult 'Services' {
        if ($spec.Services.Count) {
            Get-Service -ErrorAction Stop | Where-Object Name -in $spec.Services |
                Select-Object Name,Status,StartType -First ($MaxRows+1)
        }
    }
    $tcp = Get-BoundedResult 'TCP listeners (common ports only)' {
        if ($spec.Ports.Count) {
            Get-NetTCPConnection -State Listen -ErrorAction Stop |
                Where-Object LocalPort -in $spec.Ports |
                Select-Object LocalAddress,LocalPort,OwningProcess -First ($MaxRows+1)
        }
    }
    $udp = Get-BoundedResult 'UDP endpoints (common ports only)' {
        if ($spec.Ports.Count) {
            Get-NetUDPEndpoint -ErrorAction Stop | Where-Object LocalPort -in $spec.Ports |
                Select-Object LocalAddress,LocalPort,OwningProcess -First ($MaxRows+1)
        }
    }
    $logs = @(
        foreach ($channel in $spec.Logs) {
            if ($channel -eq 'Security' -and $name -eq 'NPS') {
                Get-RoleEventMetadata -Channel $channel -Ids @(6272,6273,6274,6275)
            } else { Get-RoleEventMetadata -Channel $channel }
        }
        if ($name -eq 'Clustering') {
            Get-RoleEventMetadata -Channel 'System' -Ids @(1069,1135,1205,1177) -Provider 'Microsoft-Windows-FailoverClustering'
        }
    )
    [pscustomobject]@{
        Computer=$env:COMPUTERNAME
        Role=$name
        CapturedUtc=[datetime]::UtcNow
        WindowStartUtc=$since.ToUniversalTime()
        MaxRows=$MaxRows
        Features=$feature
        Services=$services
        TCP=$tcp
        UDP=$udp
        Logs=$logs
    }
}
