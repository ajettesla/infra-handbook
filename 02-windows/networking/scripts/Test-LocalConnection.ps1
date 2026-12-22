#Requires -Version 5.1
<#
.SYNOPSIS
  Follow a TCP request between two sockets on this Windows computer.
.DESCRIPTION
  Uses an operating-system assigned port on IPv4 loopback only. No remote
  target, service installation, firewall change, DNS lookup or file output.
  Run from a normal Windows PowerShell console. The process owns both ends.
#>
[CmdletBinding()]
param()

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
$address = [System.Net.IPAddress]::Loopback
$listener = [System.Net.Sockets.TcpListener]::new($address, 0)
$client = [System.Net.Sockets.TcpClient]::new()
$accepted = $null

function Write-LabLine {
    param([System.Net.Sockets.NetworkStream]$Stream, [string]$Message)
    $bytes = [Text.Encoding]::ASCII.GetBytes($Message + "`n")
    $Stream.WriteTimeout = 3000
    $Stream.Write($bytes, 0, $bytes.Length)
}

function Read-LabLine {
    param([System.Net.Sockets.NetworkStream]$Stream)
    $Stream.ReadTimeout = 3000
    $line = ''
    for ($n = 0; $n -lt 64; $n++) {
        $value = $Stream.ReadByte()
        if ($value -eq -1) { throw 'Unexpected end of stream' }
        if ($value -eq 10) { return $line }
        $line += [char]$value
    }
    throw 'Message exceeded the lab limit'
}

try {
    $listener.Start(1)
    $port = $listener.LocalEndpoint.Port
    $entry = Get-NetTCPConnection -LocalAddress '127.0.0.1' -LocalPort $port -State Listen -OwningProcess $PID
    if (-not $entry) { throw 'Expected a loopback listener owned by this PowerShell process' }
    Write-Output "LISTEN 127.0.0.1:$port PID $PID"

    $client.Connect($address, $port)
    $accepted = $listener.AcceptTcpClient()
    $sourcePort = $client.Client.LocalEndPoint.Port
    if ($accepted.Client.RemoteEndPoint.Port -ne $sourcePort) { throw 'Unexpected client port' }
    $pair = @(Get-NetTCPConnection -LocalAddress '127.0.0.1' -RemoteAddress '127.0.0.1' -OwningProcess $PID -State Established |
        Where-Object {
            ($_.LocalPort -eq $sourcePort -and $_.RemotePort -eq $port) -or
            ($_.LocalPort -eq $port -and $_.RemotePort -eq $sourcePort)
        })
    if ($pair.Count -ne 2) { throw 'Expected both views of the same local TCP connection' }
    Write-Output "ESTABLISHED client $sourcePort to server $port and reverse"

    $caller = $client.GetStream()
    $responder = $accepted.GetStream()
    Write-LabLine $caller 'reports?'
    if ((Read-LabLine $responder) -ne 'reports?') { throw 'Request mismatch' }
    Write-LabLine $responder 'reports-ok'
    if ((Read-LabLine $caller) -ne 'reports-ok') { throw 'Response mismatch' }
    Write-Output 'PASS request and response reports-ok'
} finally {
    if ($null -ne $accepted) { $accepted.Dispose() }
    $client.Dispose()
    $listener.Stop()
}

$active = [System.Net.NetworkInformation.IPGlobalProperties]::GetIPGlobalProperties().GetActiveTcpListeners()
if ($active | Where-Object { $_.Address.Equals($address) -and $_.Port -eq $port }) {
    throw 'Another listener is still using this address and port'
}
Write-Output 'PASS temporary listener removed'

