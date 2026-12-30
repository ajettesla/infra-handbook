#Requires -Version 5.1
<#
.SYNOPSIS
Read-only Windows networking inventory. No packet capture, secrets or configuration changes.
.DESCRIPTION
Returns a structured snapshot with individual query status. Addresses, process IDs
and interface names are sensitive; store output in an approved location.
#>
[CmdletBinding()]
param(
    [ipaddress]$Destination,
    [switch]$IncludeSockets
)
function Read-Section {
    param([string]$Name, [scriptblock]$Query)
    try {
        $result = @(& $Query)
        [pscustomobject]@{ Name = $Name; Status = 'OK'; Count = $result.Count; Data = $result; Error = $null }
    } catch {
        [pscustomobject]@{ Name = $Name; Status = 'Error'; Count = 0; Data = @(); Error = $_.Exception.Message }
    }
}
$sections = @(
    Read-Section 'Adapters' {
        Get-NetAdapter -IncludeHidden -ErrorAction Stop |
            Select-Object Name, ifIndex, InterfaceDescription, MacAddress, Status, LinkSpeed
    }
    Read-Section 'IPInterfaces' {
        Get-NetIPInterface -ErrorAction Stop |
            Select-Object InterfaceAlias, InterfaceIndex, AddressFamily, Dhcp, ConnectionState, InterfaceMetric, NlMtu, Forwarding
    }
    Read-Section 'IPAddresses' {
        Get-NetIPAddress -ErrorAction Stop |
            Select-Object InterfaceIndex, IPAddress, PrefixLength, PrefixOrigin, AddressState, SkipAsSource
    }
    Read-Section 'Routes' {
        Get-NetRoute -PolicyStore ActiveStore -ErrorAction Stop |
            Select-Object DestinationPrefix, NextHop, InterfaceIndex, AddressFamily, RouteMetric, InterfaceMetric, Protocol
    }
    Read-Section 'Neighbors' {
        Get-NetNeighbor -ErrorAction Stop |
            Select-Object IPAddress, InterfaceIndex, LinkLayerAddress, State, AddressFamily
    }
    Read-Section 'DnsServers' {
        Get-DnsClientServerAddress -ErrorAction Stop |
            Select-Object InterfaceAlias, InterfaceIndex, AddressFamily, ServerAddresses
    }
    Read-Section 'FirewallProfiles' {
        Get-NetFirewallProfile -PolicyStore ActiveStore -ErrorAction Stop |
            Select-Object Name, Enabled, DefaultInboundAction, DefaultOutboundAction, LogAllowed, LogBlocked
    }
    Read-Section 'AdapterCounters' {
        Get-NetAdapterStatistics -Name '*' -ErrorAction Stop |
            Select-Object Name, ReceivedBytes, SentBytes, ReceivedDiscardedPackets, OutboundDiscardedPackets
    }
)
if ($Destination) {
    $sections += Read-Section 'SelectedRoute' {
        Find-NetRoute -RemoteIPAddress $Destination.IPAddressToString -ErrorAction Stop |
            Select-Object IPAddress, DestinationPrefix, NextHop, InterfaceIndex, RouteMetric, AddressFamily
    }
}
if ($IncludeSockets) {
    $sections += Read-Section 'TCP' {
        Get-NetTCPConnection -ErrorAction Stop |
            Select-Object LocalAddress, LocalPort, RemoteAddress, RemotePort, State, OwningProcess
    }
    $sections += Read-Section 'UDP' {
        Get-NetUDPEndpoint -ErrorAction Stop |
            Select-Object LocalAddress, LocalPort, OwningProcess
    }
}
[pscustomobject]@{
    Computer = $env:COMPUTERNAME
    CapturedUtc = [datetime]::UtcNow.ToString('o')
    Sections = $sections
}
