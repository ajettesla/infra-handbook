# Local read-only snapshot; no remote connections, messages, command lines or keys.
[CmdletBinding()]
param(
    [ValidateRange(1,1440)]
    [int]$Minutes = 30,
    [ValidateRange(1,500)]
    [int]$MaxRows = 50,
    [switch]$IncludeWfp
)
$ErrorActionPreference = 'Stop'
$start = (Get-Date).AddMinutes(-$Minutes)

function Get-Section {
    param([string]$Name,[scriptblock]$Query)
    try {
        $rows = @(& $Query | Select-Object -First $MaxRows)
        $state = if ($rows.Count -eq 0) { 'NoRows' } elseif ($rows.Count -eq $MaxRows) { 'PossiblyTruncated' } else { 'OK' }
        [pscustomobject]@{ Name=$Name; Status=$state; Rows=$rows; ErrorId=$null }
    } catch {
        [pscustomobject]@{ Name=$Name; Status='QueryFailed'; Rows=@(); ErrorId=$_.FullyQualifiedErrorId }
    }
}

function Get-EventHeaders {
    param([string]$Name,[string]$Channel,[int[]]$Ids)
    try {
        $log = Get-WinEvent -ListLog $Channel -ErrorAction Stop
    } catch {
        $state = if ($_.FullyQualifiedErrorId -like 'NoMatchingLogsFound*') { 'NotPresent' } else { 'QueryFailed' }
        return [pscustomobject]@{ Name=$Name; Status=$state; Rows=@(); ErrorId=$_.FullyQualifiedErrorId }
    }
    if (-not $log.IsEnabled) {
        return [pscustomobject]@{ Name=$Name; Status='ChannelDisabled'; Rows=@(); ErrorId=$null }
    }
    $filter = @{ LogName=$Channel; StartTime=$start }
    if ($Ids.Count -gt 0) { $filter.Id = $Ids }
    try {
        $rows = @(Get-WinEvent -FilterHashtable $filter -MaxEvents $MaxRows |
            Select-Object TimeCreated,Id,ProviderName,LogName,MachineName,RecordId,ActivityId)
        $state = if ($rows.Count -eq 0) { 'NoEvents' } elseif ($rows.Count -eq $MaxRows) { 'PossiblyTruncated' } else { 'OK' }
        [pscustomobject]@{ Name=$Name; Status=$state; Rows=$rows; ErrorId=$null }
    } catch {
        $state = if ($_.FullyQualifiedErrorId -like 'NoMatchingEventsFound*') { 'NoEvents' } else { 'QueryFailed' }
        [pscustomobject]@{ Name=$Name; Status=$state; Rows=@(); ErrorId=$_.FullyQualifiedErrorId }
    }
}

$sections = @(
    Get-Section 'Host' {
        Get-CimInstance Win32_OperatingSystem | Select-Object CSName,Caption,Version,LastBootUpTime
    }
    Get-Section 'Management services (installed)' {
        Get-CimInstance Win32_Service -Filter "Name='Winmgmt' OR Name='WinRM' OR Name='TermService' OR Name='sshd' OR Name='RpcSs' OR Name='RpcEptMapper' OR Name='DcomLaunch' OR Name='LanmanServer' OR Name='LanmanWorkstation'" |
            Select-Object Name,State,StartMode,ProcessId
    }
    Get-Section 'Common TCP listeners (not exhaustive)' {
        Get-NetTCPConnection -State Listen |
            Where-Object LocalPort -in 22,135,445,3389,5985,5986 |
            Select-Object LocalAddress,LocalPort,OwningProcess
    }
    Get-Section 'WinRM configured listener keys' {
        # Avoid prompting to start a stopped WinRM service.
        if ((Get-Service WinRM).Status -ne 'Running') { throw 'WinRM is not running; listener query skipped' }
        # Only select listener addresses/transport keys, not sensitive settings.
        Get-ChildItem -Path WSMan:\localhost\Listener | Select-Object Name,Keys
    }
    Get-Section 'RDP local configuration (effective GPO may differ)' {
        $ts = Get-ItemProperty -LiteralPath 'HKLM:\SYSTEM\CurrentControlSet\Control\Terminal Server'
        $rdp = Get-ItemProperty -LiteralPath 'HKLM:\SYSTEM\CurrentControlSet\Control\Terminal Server\WinStations\RDP-Tcp'
        [pscustomobject]@{ DenyConnections=$ts.fDenyTSConnections; NLA=$rdp.UserAuthentication; Port=$rdp.PortNumber; SecurityLayer=$rdp.SecurityLayer }
    }
    Get-Section 'Firewall profiles' {
        Get-NetFirewallProfile | Select-Object Name,Enabled,DefaultInboundAction,LogAllowed,LogBlocked,LogMaxSizeKilobytes
    }
    Get-Section 'Candidate inbound management firewall rules (not exhaustive)' {
        Get-NetFirewallRule -PolicyStore ActiveStore -Direction Inbound |
            Where-Object Name -match '^(WINRM|WMI|RemoteDesktop|OpenSSH|RemoteEventLog|RemoteSvcAdmin|FPS)' |
            ForEach-Object {
                $rule = $_
                $address = $rule | Get-NetFirewallAddressFilter
                $port = $rule | Get-NetFirewallPortFilter
                [pscustomobject]@{
                    Name=$rule.Name; Enabled=$rule.Enabled; Profile=$rule.Profile; Action=$rule.Action
                    RemoteAddress=$address.RemoteAddress; Protocol=$port.Protocol; LocalPort=$port.LocalPort
                    PolicyStoreSource=$rule.PolicyStoreSource
                }
            }
    }
    Get-EventHeaders 'Security logon and session headers' 'Security' @(4624,4625,4634,4647,4648,4672,4778,4779,4825)
    Get-EventHeaders 'Security process headers' 'Security' @(4688,4689)
    Get-EventHeaders 'Security object/share headers' 'Security' @(4657,4662,4663,5140,5145)
    Get-EventHeaders 'Security management changes' 'Security' @(4697,4719,4946,4947,4948)
    if ($IncludeWfp) { Get-EventHeaders 'Security WFP headers' 'Security' @(5152,5156,5157) }
    Get-EventHeaders 'WMI Operational' 'Microsoft-Windows-WMI-Activity/Operational' @(5857,5858,5859,5860,5861)
    Get-EventHeaders 'WinRM Operational' 'Microsoft-Windows-WinRM/Operational'
    Get-EventHeaders 'Windows PowerShell Operational' 'Microsoft-Windows-PowerShell/Operational' @(4103,4104,4105,4106)
    Get-EventHeaders 'PowerShell Core Operational' 'PowerShellCore/Operational' @(4103,4104,4105,4106)
    Get-EventHeaders 'RDP connection manager' 'Microsoft-Windows-TerminalServices-RemoteConnectionManager/Operational' @(1149)
    Get-EventHeaders 'RDP local session manager' 'Microsoft-Windows-TerminalServices-LocalSessionManager/Operational' @(21,22,23,24,25)
    Get-EventHeaders 'OpenSSH Operational' 'OpenSSH/Operational'
    Get-EventHeaders 'Sysmon WMI and pipes' 'Microsoft-Windows-Sysmon/Operational' @(17,18,19,20,21)
    Get-EventHeaders 'DCOM and service candidates' 'System' @(10036,10037,10038,7036,7040,7045)
)
[pscustomobject]@{
    Computer=$env:COMPUTERNAME
    WindowStartUTC=$start.ToUniversalTime()
    CollectedUTC=(Get-Date).ToUniversalTime()
    MaxRowsPerSection=$MaxRows
    Sections=$sections
}
