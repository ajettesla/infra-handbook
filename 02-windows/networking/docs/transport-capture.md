# 09.02 — Sockets, TCP/UDP, packet capture and connection evidence

[← 09.01 Interfaces and routing](interfaces-routing.md) · [Reading order](../../09-networking/README.md) · [09.03 DNS and DHCP →](dns-dhcp-implementation.md)

**Lab:** Windows 11 / Server 2022 or newer; use two private VMs and their consoles. The main book [Part 1](networking.md#part-1-one-computer) introduces the three-way handshake and sockets. Here we follow the endpoint through connection setup, data, close and evidence. No external traffic or packet collection on shared systems.

## 1. A socket is a kernel-managed endpoint

An application calls Winsock functions through a library (normally ws2_32.dll). AFD (Ancillary Function Driver for Winsock) provides kernel socket support; TCP/IP implements transport. The application may use a higher-level API such as HTTP, .NET TcpClient or SMB instead of calling Winsock directly. WFP can classify and block flows during setup or data transfer.

```mermaid
sequenceDiagram
    participant App as Application
    participant W as Winsock / AFD
    participant T as TCP/IP + WFP
    participant R as Remote peer
    App->>W: socket, bind or implicit bind
    App->>W: connect
    W->>T: connection request
    T->>R: SYN
    R-->>T: SYN ACK
    T->>R: ACK
    T-->>W: established
    W-->>App: connect returns success
    App->>W: send / receive
    W->>T: stream data
    T->>R: segments
```

A server performs `socket → bind → listen → accept`. The listening socket remains while each accepted TCP connection has its own state. A client can bind explicitly or let Windows choose a local address and temporary port. A TCP connection is identified by the protocol and local/remote IP and port (five-tuple), within its network context. A listener must be bound to an appropriate address: `127.0.0.1` only accepts IPv4 loopback, `0.0.0.0` means all local IPv4 addresses, and `::` is the IPv6 wildcard (whether IPv4 is accepted depends on socket configuration). Port 443 is not proof of HTTPS.

### 1.1 Inspect endpoints like Linux ss

```powershell
Get-NetTCPConnection -State Listen |
    Sort-Object LocalPort |
    Format-Table LocalAddress, LocalPort, State, OwningProcess
Get-NetTCPConnection -State Established |
    Select-Object LocalAddress, LocalPort, RemoteAddress, RemotePort, OwningProcess
Get-NetUDPEndpoint |
    Sort-Object LocalPort |
    Format-Table LocalAddress, LocalPort, OwningProcess
Get-NetTCPConnection -LocalPort 445
Get-NetTCPConnection -RemotePort 443
```

```powershell
Get-NetTCPConnection -State Listen | ForEach-Object {
    $proc = Get-Process -Id $_.OwningProcess -ErrorAction SilentlyContinue
    [pscustomobject]@{
        Address = $_.LocalAddress
        Port = $_.LocalPort
        PID = $_.OwningProcess
        Process = $proc.ProcessName
    }
}
tasklist.exe /svc
```

PID reuse and processes exiting between queries make joins approximate; capture time and process start/creation evidence separately. Shared service hosts need service ownership checks, not just an executable name. See [services](../../services/docs/services-complete.md) and [process internals](../../internals/docs/internals-complete.md).

| Linux | Windows native | Useful option |
|---|---|---|
| `ss -lntp` | `netstat -ano -p tcp` | `-a` includes listeners; `-n` numeric; `-o` PID |
| `ss -lunp` | `netstat -ano -p udp` | UDP endpoints have no TCP established state |
| `ss -s` | `netstat -s` | Per-protocol cumulative statistics |
| `ip -s link` | `netstat -e` | Ethernet counters |
| Live socket view | `netstat -ano 2` | Refresh every two seconds; Ctrl+C stops |
| Executable mapping | `netstat -abno` | Requires elevation; can be slow |
| Resource Monitor | `resmon.exe` Network tab | Live processes, TCP connections and activity |
| TCPView | Sysinternals TCPView | Interactive local endpoints; see [tools](../../tools/docs/network-diagnostics.md) |

### 1.2 Dynamic and excluded ports

Do not assume that a high-numbered port is a fixed server listener. On modern Windows the default dynamic TCP and UDP port range is usually 49152–65535, but it is configurable by IP family and protocol.

```powershell
netsh.exe interface ipv4 show dynamicport tcp
netsh.exe interface ipv4 show dynamicport udp
netsh.exe interface ipv6 show dynamicport tcp
netsh.exe interface ipv4 show excludedportrange protocol=tcp
netsh.exe interface ipv4 show excludedportrange protocol=udp
Get-NetTCPConnection |
    Group-Object State |
    Sort-Object Count -Descending |
    Select-Object Name, Count
```

Excluded ranges may be reserved by system components such as virtualization/NAT. They are not identical to in-use listeners. Port reuse depends on the entire connection tuple, binding policy and socket options. Many TIME_WAIT connections alone do not demonstrate exhaustion. Investigate failure errors, connection rates, dynamic ranges, endpoint ownership and NAT capacity before changing ranges.

## 2. TCP is a reliable byte stream

TCP sequences bytes. A receiver's acknowledgment (ACK) indicates the next expected sequence number, not that the application has processed the bytes. TCP reassembles data and retransmits missing bytes. The receive window advertises available receiver buffer capacity; a congestion window restricts sending based on network conditions. They are different limits.

| Flag | Meaning |
|---|---|
| SYN | Synchronize starting sequence numbers |
| ACK | Acknowledgment field is valid |
| FIN | Sender has no more data in this direction |
| RST | Reset or reject connection |
| PSH | Delivery hint, not a message boundary |
| ECE/CWR | Explicit congestion notification signaling |

Illustrative exchange with relative sequence numbers:

| Packet | Sequence | ACK | Meaning |
|---|---:|---:|---|
| C → S SYN | 0 | — | Client requests connection |
| S → C SYN ACK | 0 | 1 | Server accepts |
| C → S ACK | 1 | 1 | Connection established |
| C → S 100 bytes | 1 | 1 | Bytes 1–100 |
| S → C ACK | 1 | 101 | Next expected byte is 101 |
| C → S FIN ACK | 101 | 1 | Close client sending direction |

SYN and FIN consume sequence space. Selective acknowledgment (SACK) can report received blocks beyond a gap. Delayed ACKs, packet reordering and loss affect observed timing; repeated ACKs or retransmitted data are clues, not a complete diagnosis. A zero receive window indicates receiver-side flow control; it does not automatically mean network loss.

### 2.1 Connection states and closing

```mermaid
stateDiagram-v2
    [*] --> CLOSED
    CLOSED --> SYN_SENT: active open
    CLOSED --> LISTEN: passive open
    LISTEN --> SYN_RECEIVED: SYN arrives
    SYN_SENT --> ESTABLISHED: SYN ACK then ACK
    SYN_RECEIVED --> ESTABLISHED: ACK
    ESTABLISHED --> FIN_WAIT_1: local FIN
    FIN_WAIT_1 --> FIN_WAIT_2: peer ACK
    FIN_WAIT_2 --> TIME_WAIT: peer FIN / local ACK
    ESTABLISHED --> CLOSE_WAIT: peer FIN
    CLOSE_WAIT --> LAST_ACK: local close / FIN
    LAST_ACK --> CLOSED: peer ACK
    TIME_WAIT --> CLOSED: timer expires
```

This is a simplified normal-close path; simultaneous open/close, aborts and resets are omitted.

| State | What to investigate |
|---|---|
| Listen | Expected bound address, port, service owner |
| SynSent | Route, remote listener, firewall, return path |
| SynReceived | Whether third ACK arrived |
| Established | Transport established, not proof of TLS, login or application health |
| FinWait1/2 | Local close in progress; remote ACK/FIN |
| CloseWait | Peer closed sending; local application has not yet closed |
| LastAck | Final ACK pending |
| TimeWait | Normal delayed-close safety period, often many short connections |
| Closed | No active connection |

```powershell
Get-NetTCPConnection -State CloseWait |
    Group-Object OwningProcess | Sort-Object Count -Descending
Get-NetTCPConnection -State TimeWait | Measure-Object
Get-NetTCPSetting |
    Select-Object SettingName, CongestionProvider, AutoTuningLevelLocal
netstat.exe -s -p tcp
```

Compare repeated samples and workload behavior. Do not kill a process solely because it has CLOSE_WAIT sockets.

### 2.2 MTU, MSS, latency and throughput

MTU is the largest IP packet an interface can carry without fragmentation at that link. MSS is the largest TCP data payload advertised by the peer in the handshake; for an ordinary IPv4 1500-byte link, 1460 is the baseline (before options and other constraints). Tunnels reduce usable MTU. Path MTU discovery relies on ICMP feedback; blocked feedback may cause small requests to succeed and larger transfers to stall. IPv6 routers do not fragment transit packets. Compare `Get-NetIPInterface` property `NlMtu`, TCP handshake options, actual paths and packet loss. Offloads can distort capture sizes; see [09.01](interfaces-routing.md).

## 3. UDP, ICMP and encrypted application protocols

UDP sends individual datagrams without TCP handshake/retransmission. A UDP socket can be bound or connected locally, but that does not establish delivery. Applications such as DNS or QUIC implement their own request/retry or reliability behavior. The absence of a UDP reply could mean filtering, loss, no listener or no valid application response.

ICMP provides network control/error messages (echo, unreachable, packet-too-big/time-exceeded). Windows tracert depends on TTL/hop-limit and ICMP responses. ICMP reachability is not a TCP port test.

```powershell
Test-NetConnection -ComputerName 10.10.10.10 -Port 53 -InformationLevel Detailed
Resolve-DnsName -Name 'lab.example' -Server 10.10.10.10 -Type SOA -DnsOnly
```

The first tests TCP/53 only; the second invokes the DNS protocol (which may use UDP or TCP). TLS negotiates encryption and peer identity above a reliable transport in typical HTTPS; QUIC uses UDP and integrates TLS. An established TCP connection plus successful TLS still does not prove authorization to the requested application resource.

## 4. Capture: Windows equivalent of tcpdump

Packet Monitor is built in on supported Windows builds. Wireshark is an optional approved decoder; Npcap is a capture driver, not a requirement for viewing an existing PCAPNG file. ETW (Event Tracing for Windows) records provider events; PCAPNG records packet bytes/metadata. They answer different questions.

| Tool | Best use |
|---|---|
| `pktmon status` / `pktmon list` | Check session and components |
| `pktmon filter list` | Inspect existing filters |
| `pktmon filter add` | Match IP, port and other header fields; consult installed help |
| `pktmon start --capture` | Packet collection |
| `--comp nics` | Restrict collection to NIC components |
| `--pkt-size 128` | Limit bytes per packet (may still contain private payload) |
| `--file-size 16 --log-mode circular` | Bound ETL size with overwrite behavior |
| `pktmon counters` | Packet/drop counters |
| `pktmon stop` | Finish active capture |
| `pktmon etl2pcap` | Convert ETL into PCAPNG |
| `netsh trace` | ETW network tracing; see [Netsh](../../tools/docs/netsh.md) |

### 4.1 Lab — observe a successful DNS TCP handshake and close

Use the existing private DNS server DC01 (`10.10.10.10`) and CL01 in the main lab. Capture only on CL01 with consent. Do not run if a capture or any filter already exists: Packet Monitor state is shared. Use a unique output directory and review installed help. This is a bounded new capture, not a replacement for the [DNS query capture](networking.md#part-9-network-evidence).

```powershell
pktmon.exe status
pktmon.exe filter list
pktmon.exe filter add help
pktmon.exe start help
```

When status confirms stopped and filter list empty:

```powershell
if ((Read-Host 'Confirm stopped/empty disposable lab (type LAB)') -ne 'LAB') { throw 'Cancelled' }
$out = Join-Path $env:TEMP ('network-lab-' + [guid]::NewGuid())
New-Item -ItemType Directory -Path $out | Out-Null
pktmon.exe filter add LabTCP -i 10.10.10.10 -p 53
if ($LASTEXITCODE -ne 0) { throw 'Filter creation failed; inspect filter list' }
try {
    pktmon.exe start --capture --comp nics --pkt-size 128 --file-size 16 --log-mode circular --file-name "$out\lab.etl"
    if ($LASTEXITCODE -ne 0) { throw 'Capture start failed' }
    Resolve-DnsName -Name 'lab.example' -Type SOA -Server 10.10.10.10 -DnsOnly -TcpOnly
} finally {
    pktmon.exe stop
}
pktmon.exe etl2pcap "$out\lab.etl" --out "$out\lab.pcapng"
pktmon.exe status
pktmon.exe filter list
```

After confirming it has stopped and LabTCP is the only filter you created, use `pktmon filter remove`; this command clears all filters, so never use it on another person's session. Keep protected evidence only as long as required and remove your unique output directory when finished. Format conversion requires your Windows build's supported commands.

Open lab.pcapng with an approved decoder. Display filters (not collection filters):

| Wireshark display filter | What to inspect |
|---|---|
| `ip.addr == 10.10.10.10 && tcp.port == 53` | DNS server TCP conversation |
| `tcp.flags.syn == 1` | Connection initiation and acceptance |
| `tcp.flags.fin == 1` | Normal closure |
| `tcp.flags.reset == 1` | Reset |
| `tcp.analysis.retransmission` | Decoder's inferred retransmissions |
| `dns` | Decoded message, if captured bytes suffice |

Identify the client temporary port, server port, SYN/SYN ACK/ACK, and any data/close. Missing packets can result from capture scope, truncation, offloads or timing. If capture is empty, check selected component and route before claiming no traffic. If you see SYN but no reply, compare a capture at the server on a separately approved private interface. Do not use a real credential exchange to test capture.

## 5. Link socket evidence to Windows events

| Evidence | Source | Requirement |
|---|---|---|
| Listener/endpoint | PowerShell / netstat | Exists at observation time |
| Process creation | Security 4688 | Audit Process Creation; command line is separate setting |
| TCP permitted/blocked | Security 5156 / 5157 | Audit Filtering Platform Connection success/failure |
| Local listening allowed/blocked | Security 5154 / 5155 | Same connection subcategory |
| Packet drop | Security 5152 | Audit Filtering Platform Packet Drop failure |
| Sysmon network connection | Sysmon Operational 3 | Sysmon installed with network events configured |
| Packets | Pktmon | Capture running with matching filters |

Use [Audit Policy](../../logging/docs/audit-policy-reference.md) to enable the correct success/failure settings and [09.04 WFP](firewall-vpn-routing.md) to trace rule decisions. Events and packets describe different stages. Join by event timestamp, process identity, IP family, addresses, ports, protocol and direction; a PID or port alone is ambiguous. A firewall event is not an application login. Preserve original UTC time and clock offset.

**Check yourself:** why are there two local ports in two TCP connection rows sharing remote 443? Why can a DNS TCP connection succeed while DNS gives NXDOMAIN? Why can CLOSE_WAIT persist after the peer closed?

**References:** [TCP/IP port exhaustion](https://learn.microsoft.com/en-us/troubleshoot/windows-client/networking/tcp-ip-port-exhaustion-troubleshooting) · [NetTCPIP](https://learn.microsoft.com/en-us/powershell/module/nettcpip/) · [Pktmon](https://learn.microsoft.com/en-us/windows-server/administration/windows-commands/pktmon) · [Capture options](https://learn.microsoft.com/en-us/windows-server/administration/windows-commands/pktmon-start) · [TCP standard RFC 9293](https://www.rfc-editor.org/rfc/rfc9293)

[← 09.01 Interfaces and routing](interfaces-routing.md) · [09.03 DNS and DHCP →](dns-dhcp-implementation.md)

For Windows native socket and packet-capture flags, see [16.08 Pktmon and TCPView](../../tools/docs/socket-packet-tools.md).
