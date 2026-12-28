# Windows tools — network connections, routes, DNS, firewall and capture

**Chapter 16 · Further study 16.01 — Diagnostic tools**

[Main lesson](system-and-performance.md) · [Course map](../../overview/docs/overview-complete.md#reading-order) · [Next further study →](sysinternals.md)

For hands-on command practice, see [Chapter 03 — terminal packet-capture workflow](../../powershell/docs/powershell-complete.md#915-packet-capture-and-packet-analysis).

> Draft; authorized local and isolated domain lab only. Live test pending. See [networking architecture](../../networking/docs/networking.md) first.

For the complete network-shell command hierarchy, parameters, Wi-Fi profiles, firewall configuration and tracing, read [Netsh from first principles](netsh.md).

## 1. Choose the observable layer

| Question | Native GUI | Native CLI / PowerShell |
|---|---|---|
| Which interface is up? | ncpa.cpl, Settings > Network | ipconfig /all, Get-NetAdapter, Get-NetIPConfiguration |
| Addresses / gateways | adapter details | Get-NetIPAddress, Get-NetIPInterface |
| Route selection | network properties | route print, Get-NetRoute, Find-NetRoute |
| Neighbor mapping | — | arp -a, Get-NetNeighbor |
| DNS answer / resolver | DNS Manager on server | nslookup, Resolve-DnsName, Get-DnsClientCache, Get-DnsClientServerAddress |
| Can IP reach target? | — | ping, Test-Connection, tracert, pathping |
| Can TCP reach port? | — | Test-NetConnection -Port |
| What listening / connected sockets exist? | resmon.exe > Network | netstat -ano, Get-NetTCPConnection, Get-NetUDPEndpoint |
| Which process owns socket? | Task Manager Details / Resource Monitor | Get-Process -Id, tasklist /svc |
| Firewall rule and effective state? | wf.msc | Get-NetFirewallProfile, Get-NetFirewallRule -PolicyStore ActiveStore, Get-NetFirewallPortFilter |
| Endpoint process traffic? | Resource Monitor, optional TCPView | Get-NetAdapterStatistics, Get-Counter |
| Protocol packets? | optional Wireshark | pktmon, netsh trace in bounded lab |
| Domain secure channel? | AD tools | nltest, Test-ComputerSecureChannel (member), klist, w32tm |
| HTTP/TLS service? | browser certificate UI | Test-NetConnection, curl.exe, Invoke-WebRequest (don't skip validation) |
| SMB sessions? | Computer Management > Shared Folders | Get-SmbConnection, Get-SmbSession (server), Get-SmbOpenFile |
| Wi-Fi, VPN, proxy? | Settings, Internet Options | netsh wlan show interfaces, Get-VpnConnection, netsh winhttp show proxy |

Get-NetTCPConnection queries TCP endpoints, not packet payload or full history. A port in LISTEN state means a local bind, not permission through firewall or routing. ESTABLISHED means TCP connection, not successful app authentication. Binds 0.0.0.0 and :: cover interfaces as configured; 127.0.0.1 and ::1 are loopback. UDP endpoints have no TCP handshake; Test-NetConnection -Port tests TCP.

## 2. Trace one connection using three tools

**Match a network endpoint to its owning process.**

```mermaid
flowchart TD
    A["Get-NetTCPConnection or netstat"] --> B["Local address, remote address, port and state"]
    B --> C["Owning PID"]
    C --> D["Get-Process or Task Manager"]
    C --> E["Get-CimInstance Win32_Service"]
    D --> F["Process image and owner"]
    E --> G["Service name if applicable"]
    F --> H["Correlate with actual protocol and logs"]
    G --> H
```

Open Resource Monitor Network tab and a second PowerShell window; keep both on the same VM. In first normal PowerShell window run this self-contained loopback listener. It uses a dynamically allocated port; no external interface, remote target, firewall or service change.

```powershell
$listener = [Net.Sockets.TcpListener]::new([Net.IPAddress]::Loopback,0)
$client = [Net.Sockets.TcpClient]::new()
$server = $null
try {
    $listener.Start()
    $port = $listener.LocalEndpoint.Port
    $client.Connect([Net.IPAddress]::Loopback,$port)
    $server = $listener.AcceptTcpClient()
    "Observe PID $PID, port $port for 30 seconds"
    Get-NetTCPConnection -OwningProcess $PID | Where-Object { $_.LocalPort -eq $port -or $_.RemotePort -eq $port } |
        Select State,LocalAddress,LocalPort,RemoteAddress,RemotePort,OwningProcess
    Start-Sleep -Seconds 30
} finally {
    if ($server) { $server.Dispose() }
    $client.Dispose()
    $listener.Stop()
}
```

During 30 seconds, in second window use PID and port printed in first (replace examples):

```powershell
$observePid = 1234  # replace with observed PID, not the current second shell
$observePort = 12345 # replace with allocated port
Get-NetTCPConnection -OwningProcess $observePid |
    Where-Object { $_.LocalPort -eq $observePort -or $_.RemotePort -eq $observePort }
Get-Process -Id $observePid | Select Id,ProcessName,StartTime
netstat.exe -ano | Select-String -SimpleMatch ":$observePort "
```

Resource Monitor: Processes with Network Activity and TCP Connections; locate the PID and port; expand Listening Ports, confirm 127.0.0.1. Live rate may show little or no data and loopback visibility varies; Get-NetTCPConnection is independent proof. TCPView, if approved installed, also shows endpoints. Local established connection has two endpoints in the same process, not two remote hosts. After cleanup confirm the specific listener disappeared; TIME_WAIT can remain temporarily and is normal. Existing [Test-LocalConnection.ps1](https://github.com/ajettesla/infra-handbook/blob/main/02-windows/networking/scripts/Test-LocalConnection.ps1) adds request/response proof.

## 3. Follow a failed real lab connection

```powershell
Get-NetIPConfiguration
Get-NetRoute -AddressFamily IPv4 | Sort-Object DestinationPrefix,RouteMetric
Get-NetNeighbor -AddressFamily IPv4
Resolve-DnsName fs01.lab.example
Test-NetConnection fs01.lab.example -Port 445 -InformationLevel Detailed
Get-NetTCPConnection -RemotePort 445 | Select State,LocalAddress,LocalPort,RemoteAddress,RemotePort,OwningProcess
```

After FS01 and Reports share exist, compare Test-NetConnection plus SMB connection and authenticated read; don't use IP to force fallback or bypass server identity checks. On FS01 compare listener, firewall, service state and event logs. Ping may be blocked and TCP may still work. Tracert and pathping rely on network responses and need not show every actual forwarding path. TCP checks on source do not tell which firewall rejected a packet; evaluate both endpoints and route.

## 4. Firewall and packet evidence

wf.msc shows local rules and monitoring view. ActiveStore includes effective policies. Rule has profile, direction, action, enabled status, program/service, protocol, port, address, interface and policy source. Inspect filters matched to a rule, not just display name.

```powershell
Get-NetFirewallProfile
$rules = Get-NetFirewallRule -PolicyStore ActiveStore | Where-Object Enabled -eq True | Select-Object -First 5
$rules | Select DisplayName,Direction,Action,Profile,PolicyStoreSource
$rules | Get-NetFirewallPortFilter
$rules | Get-NetFirewallAddressFilter
```

A short authorized capture can answer whether a packet entered or left an interface, whereas event logs describe decisions or application events. Packet Monitor (pktmon.exe) is built in on supported Windows versions; syntax differs by build. First run pktmon help, pktmon start help and pktmon status to see active capture. On isolated VM with no existing trace, create approved private output directory; use supported capture options (example modern build: pktmon start --capture --pkt-size 128 --file-name C:\LabTrace\packets.etl). Generate only known lab traffic, stop immediately with pktmon stop, verify file, convert using pktmon etl2pcap when supported or inspect supported text tool. If start fails, do not stop another session. Capture may reveal sensitive packet contents; restrict scope, duration and retention. ETW netsh trace uses separate sessions, not identical packet capture. The [networking book](../../networking/docs/networking.md#95-capture-a-single-dns-exchange) has a narrower DNS exchange procedure.

## 5. Optional network utilities

[TCPView](sysinternals.md) lists endpoints and processes; Wireshark provides protocol decoding and can read supported pcap/pcapng output, requires approved installation and capture rights. PortQry (optional legacy deployment utility) and PsPing (Sysinternals) can help with narrow authorized endpoint tests, not arbitrary scanning. Network Monitor is older software; favor supported tools. Curl and Invoke-WebRequest are HTTP clients, not general packet monitors; curl.exe must be called explicitly on Windows PowerShell where curl may resolve to an alias. Validate TLS name and trust; never disable validation to make a test pass.

References: [Get-NetTCPConnection](https://learn.microsoft.com/powershell/module/nettcpip/get-nettcpconnection), [netstat](https://learn.microsoft.com/windows-server/administration/windows-commands/netstat), [Packet Monitor](https://learn.microsoft.com/windows-server/networking/technologies/pktmon/pktmon), [Windows Firewall](https://learn.microsoft.com/windows/security/operating-system-security/network-security/windows-firewall/).
