#Requires -Version 5.1
<#
.SYNOPSIS
  Ask Windows which source address and route it would use for one literal IP.
.DESCRIPTION
  Read only. No DNS lookup, remote connection, configuration or file output.
  This is a route prediction in the current Windows routing compartment.
  It does not prove reachability. Applications can select a different source.
.EXAMPLE
  .\Get-LabPath.ps1 -Destination 10.10.10.20
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory)]
    [System.Net.IPAddress] $Destination
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
$family = if ($Destination.AddressFamily -eq [Net.Sockets.AddressFamily]::InterNetwork) {
    'IPv4'
} else {
    'IPv6'
}
$result = @(Find-NetRoute -RemoteIPAddress $Destination.ToString() -ErrorAction Stop)
$sources = @($result | Where-Object { $_.PSObject.Properties['IPAddress'] })
$routes = @($result | Where-Object { $_.PSObject.Properties['DestinationPrefix'] })
if ($sources.Count -ne 1 -or $routes.Count -ne 1) {
    throw 'Expected one selected source and one route. Inspect Find-NetRoute and Get-NetRoute on this host.'
}
$route = $routes[0]
$adapter = Get-NetIPInterface -AddressFamily $family -InterfaceIndex $route.InterfaceIndex -ErrorAction Stop
[pscustomobject]@{
    TimeUtc           = [DateTime]::UtcNow.ToString('o')
    Destination       = $Destination.ToString()
    AddressFamily     = $family
    SourceAddress     = $sources[0].IPAddress
    InterfaceIndex    = $route.InterfaceIndex
    InterfaceAlias    = $adapter.InterfaceAlias
    DestinationPrefix = $route.DestinationPrefix
    NextHop           = $route.NextHop
    RouteMetric       = $route.RouteMetric
    InterfaceMetric   = $adapter.InterfaceMetric
    CombinedMetric    = [long]$route.RouteMetric + [long]$adapter.InterfaceMetric
}

