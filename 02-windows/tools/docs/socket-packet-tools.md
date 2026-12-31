# Sockets, TCPView, Pktmon and Wireshark: Windows equivalent of ss and tcpdump

**Chapter 16 · Further study 16.08 — Diagnostic tools**

[Main lesson](system-and-performance.md) · [Course map](../../overview/docs/overview-complete.md#reading-order) · [← Previous](procmon-file-registry.md) · [Next →](etw-wpr-wpa.md)

> Draft · authorized isolated network, Windows 11 / Server 2022/2025. Read [TCP and capture](../../networking/docs/transport-capture.md), [Netsh](netsh.md) and [16.01 diagnostic workflow](network-diagnostics.md). Do not capture production traffic or decrypt it for training.

## 1. Three views of network activity

```mermaid
flowchart TD
    A["Application / Winsock"] --> B["TCP/IP endpoints and protocol state"]
    B --> W["WFP filtering"]
    W --> N["NDIS / virtual switch / physical NIC"]
    B --> S["netstat / Get-NetTCPConnection / TCPView"]
    W --> E["WFP audit / firewall evidence"]
    N --> P["Pktmon across selected components"]
    N --> C["Npcap capture on selected interface"]
    P --> T["ETL drop / component evidence"]
    C --> F["PCAPNG packet analysis"]
```

A socket query asks for current endpoint table, not packets. Packet capture records traffic at an observation point, not necessarily process identity or authorization. Firewall log may describe a permit/drop before or after another networking component. TCP states: LISTEN local passive endpoint, SYN_SENT/SYN_RECEIVED opening, ESTABLISHED transport handshake complete, FIN_WAIT/CLOSE_WAIT closing states, TIME_WAIT protects against delayed segments. A high CLOSE_WAIT count suggests application hasn't closed local socket after peer sent FIN; TIME_WAIT is often normal. UDP endpoints have no remote-state handshake; no TCP state on UDP.

## 2. netstat and object-based equivalents

```powershell
netstat.exe -?
netstat.exe -ano
netstat.exe -abno
netstat.exe -s -p tcp
netstat.exe -e
netstat.exe -r
Get-NetTCPConnection -State Listen | Sort LocalPort | Select LocalAddress,LocalPort,OwningProcess
Get-NetTCPConnection -State Established | Select LocalAddress,LocalPort,RemoteAddress,RemotePort,OwningProcess
Get-NetUDPEndpoint | Select LocalAddress,LocalPort,OwningProcess
Get-NetTCPConnection | Group-Object State | Sort Count -Descending
```

| netstat flag | Meaning |
|---|---|
| -a | active connections and listening TCP/UDP endpoints |
| -n | numeric address/port, no name resolution |
| -o | owning PID |
| -b | executable involved, elevated and can be slow |
| -p TCP/UDP/TCPv6/UDPv6 | restrict protocol; supported stats protocols differ with -s |
| -s | protocol statistics (cumulative since relevant initialization) |
| -e | Ethernet statistics |
| -r | routing table |
| interval | repeat every specified seconds; Ctrl+C to stop |

netstat -ano 2 resembles repeated ss snapshot. Prefer structured PowerShell filters, e.g. Get-NetTCPConnection -LocalPort 443 -State Listen. For each matching PID inspect Get-Process -Id and Win32_Service; PID 4 may be kernel-owned HTTP.sys, not an arbitrary service. netsh http show servicestate maps HTTP.sys registrations; read [15 IIS](../../server-roles/docs/iis-implementation.md). LocalAddress 0.0.0.0 may bind all IPv4 interfaces; IPv6 :: behavior depends on socket settings. Do not infer public exposure without routes/firewall/client test.

TCPView GUI lists endpoints by process, TCP/UDP, local/remote and state; turn off name resolution to avoid confusion. Green/red/newly changed rows are transient view changes, not audit history. Compare with Get-NetTCPConnection. Tcpvcon is CLI, inspect tcpvcon -?; -a includes all endpoints, -n numeric, -c CSV in supported version. Never use Close Connection in normal investigation.

## 3. Pktmon architecture and filters

Pktmon is built in on modern Windows. It can capture packets at multiple networking stack components, count traffic and report drops. Same packet may appear at multiple components; one line/packet record doesn't necessarily equal one network packet sent. Offloading, virtualization and capture location alter appearances. pktmon list shows components, status shows active session, counters report component counts; ETL stores original context, etl2pcap makes pcapng (loss of original component/drop semantics unless selected/exported separately), etl2txt makes textual diagnostics. Read local help because CLI differs across OS versions.

```powershell
pktmon help
pktmon status
pktmon list
pktmon filter list
pktmon help filter
pktmon start help
pktmon etl2pcap help
```

Packet matches all conditions within one filter and at least one filter among configured filters. Filter by IP, port, transport, MAC as supported. -i matches enclosing source or destination in applicable cases, -p port, -t TCP/UDP etc. A port filter is not application authentication. Keep filters narrow. pktmon is machine-wide diagnostic state; do not clear filters or stop other capture. If active session or unrelated filters exist, stop and coordinate. Never invoke reset/unload routinely.

## 4. Bounded capture lab (two isolated VMs)

Use the known test server and port from chapter 09 or 15. Example 192.0.2.21:8081 only in isolated documentation-address lab; replace with real approved IP and port. Verify listener from server and no sensitive HTTP content. On client in elevated PowerShell, verify no existing session/filter, reserve unique name, use exact path. Header bytes only (128) for minimum payload; short circular file limits disk. Capture still may contain metadata or some content.

```powershell
$server = '192.0.2.21'
$port = 8081
$dir = Join-Path $env:LOCALAPPDATA ('HBPktmon-'+[guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory $dir | Out-Null
$etl = Join-Path $dir 'capture.etl'
pktmon status
pktmon filter list
# Continue ONLY if no existing session/filters and authorization confirmed.
pktmon filter add HB-Lab -i $server -t TCP -p $port
if ($LASTEXITCODE -ne 0) { throw 'Filter creation failed' }
$started = $false
try {
    pktmon start --capture --pkt-size 128 --file-name $etl --file-size 16 --log-mode circular
    if ($LASTEXITCODE -ne 0) { throw 'Capture start failed' }
    $started = $true
    Test-NetConnection -ComputerName $server -Port $port
    pktmon counters
} finally {
    if ($started) { pktmon stop }
    # The supported remove command removes ALL filters. Inspect list first.
    pktmon filter list
    # After confirming HB-Lab is the only remaining filter, manually run:
    # pktmon filter remove
}
pktmon etl2pcap $etl --out (Join-Path $dir 'capture.pcapng')
pktmon etl2txt $etl --out (Join-Path $dir 'capture.txt')
```

Check file exists, statuses and actual flags. The documented remove command clears all filters. Manually remove only after verifying HB-Lab is the sole filter and no concurrent user has changed the filter list; otherwise coordinate with owner. If Test-NetConnection hangs, stop promptly in another authorized console (only your capture). ETL can contain drop and component evidence; PCAPNG export doesn't retain all such context. Compare server-side capture if needed. Stop then record original hash; preserve only required data.

## 5. Wireshark, Npcap and display filters

Wireshark is an optional analyzer; Npcap is a packet capture driver/library. Verify approved signed installer/driver, licensing and interface capture permission; no installation on production without approval. Read saved PCAPNG offline (doesn't need active capture driver). Capture filter (libpcap syntax) limits what is recorded; display filter is post-capture selection:
```text
Capture filter: host 192.0.2.21 and tcp port 8081
Display filter: ip.addr == 192.0.2.21 && tcp.port == 8081
Display filter: tcp.flags.syn == 1 && tcp.flags.ack == 0
Display filter: tcp.analysis.retransmission
Display filter: tcp.stream == 0
```

Choose actual stream index. In Wireshark inspect packet list, protocol tree and bytes. Statistics → Conversations / Endpoints / I/O Graphs summarize captured frames, not all sockets. TCP analysis flags are analyzer inferences; verify capture asymmetry/loss, offload and timestamps. For CLI if tshark installed:
```powershell
tshark.exe -r (Join-Path $dir 'capture.pcapng') -Y 'tcp.flags.syn == 1' -T fields -e frame.time_epoch -e ip.src -e ip.dst -e tcp.srcport -e tcp.dstport
```

Do not use Follow TCP Stream on sensitive data or export payload unapproved. TLS encrypted application content is not normally visible; use endpoint app logs for auth. A successful SYN/SYN-ACK/ACK proves transport establishment, not HTTP success. RST may indicate refusal/reset; repeated SYN without reply indicates no observed response, not necessarily firewall. Correlate WFP Security 5156/5157 if enabled, firewall log, DNS and service result. Filtered capture doesn't prove other packets absent.

References: [netstat](https://learn.microsoft.com/en-us/windows-server/administration/windows-commands/netstat) · [Pktmon](https://learn.microsoft.com/en-us/windows-server/administration/windows-commands/pktmon) · [start](https://learn.microsoft.com/en-us/windows-server/administration/windows-commands/pktmon-start) · [filter add](https://learn.microsoft.com/en-us/windows-server/administration/windows-commands/pktmon-filter-add) · [etl2pcap](https://learn.microsoft.com/en-us/windows-server/administration/windows-commands/pktmon-etl2pcap) · [TCPView](https://learn.microsoft.com/en-us/sysinternals/downloads/tcpview) · [Wireshark user guide](https://www.wireshark.org/docs/wsug_html_chunked/).
