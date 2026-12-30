# Windows networking from one computer to a working domain

**Chapter 09 — Networking**

[← 08 Storage, file systems and SMB](../../storage/docs/storage-complete.md) · [Course map](../../overview/docs/overview-complete.md#reading-order) · [10 Active Directory and Group Policy →](../../active-directory/docs/active-directory-complete.md)

For hands-on command practice, see [Chapter 03 — terminal socket, IP, routing and capture commands](../../powershell/docs/powershell-complete.md#91-network-management-from-the-terminal).

Priya opens `\\FS01.lab.example\Reports\sample.txt`. Yesterday it worked. Today Windows says it cannot find the path. Another user sees “Access is denied.”

Do they have the same problem? Before you change a password or a firewall rule, find out how far each request travelled.

A **network** connects devices so their programs can exchange information. Windows decides where to send each message, which program may receive it and which user may open the file. This book follows those decisions from both computers.

[Single Markdown file](https://github.com/ajettesla/infra-handbook/blob/main/02-windows/networking/docs/networking.md) · [Offline copy](https://raw.githubusercontent.com/ajettesla/infra-handbook/main/02-windows/networking/docs/networking.md) · [Glossary](#glossary)

## Native network tools reference

For a tool-by-tool workflow and a reproducible local connection observed using Resource Monitor, netstat, PowerShell and TCPView, read [Windows network diagnostic tools](../../tools/docs/network-diagnostics.md). The networking book explains the underlying protocol and configuration; the tools reference shows how to observe the running system.

## Deeper implementation lessons

Read the connection story once, then practise the companion lessons in numbered order. They explain the structures behind the commands without replacing the working lab.

| Lesson | Extends |
|---|---|
| [09.01 Interfaces, routing and IPv6](interfaces-routing.md) | Parts 2–3: driver bindings, routing stores, source selection, ARP/ND, guarded address lab and counters |
| [09.02 Transport and capture](transport-capture.md) | Parts 1 and 9: TCP states, port ranges, retransmissions, UDP, packet evidence |
| [09.03 DNS and DHCP implementation](dns-dhcp-implementation.md) | Parts 4–5 and 9: authoritative zones, DNS updates, DHCP options, relay and audit |
| [09.04 Firewall, NAT, NPS and VPN](firewall-vpn-routing.md) | Parts 7–9: WFP rules, policy stores, forwarding, network authentication and evidence |

Use the [numbered chapter guide](../../09-networking/README.md) for all lesson links and the read-only inventory script.

## Contents

| Part | Question | Practice |
|---|---|---|
| [1 · One computer](#part-1-one-computer) | How do programs find each other? | Watch two ends of a connection inside Windows |
| [2 · The local network](#part-2-the-local-network) | Which cable or virtual switch carries the request? | Build an isolated network and identify its adapters |
| [3 · Addresses and paths](#part-3-addresses-and-paths) | Does Windows send directly or through a router? | Set a server address and inspect the return path |
| [4 · Names and directory services](#part-4-names-and-directory-services) | How does Windows find a file server and a domain controller? | Create, query and remove a test record |
| [5 · Automatic settings](#part-5-automatic-settings) | Who gave this computer its address? | Configure a pool and follow one lease |
| [6 · Domain access](#part-6-domain-access) | Where does identity enter the request? | Check time, join a client and read a shared file |
| [7 · Traffic controls](#part-7-traffic-controls) | Which rule applied? | Test a narrow rule and find the decision in the logs |
| [8 · Other paths](#part-8-other-paths) | Why do Wi-Fi, web, remote and virtual connections behave differently? | Compare routes, name servers and service identities |
| [9 · Network evidence](#part-9-network-evidence) | Which Windows component records each step? | Enable selected logs and capture one lookup |
| [10 · Troubleshooting](#part-10-troubleshooting) | What is the first missing result? | Diagnose failures, check a port and practise recovery |

**First reading.** Start at 1.1. A single Windows computer is enough for Part 1 and the inspection commands in Parts 2 and 3. Parts 4–7 build a private Windows Server 2022 and Windows 11 Pro lab. The lab uses invented names and addresses.

**Already have a domain?** Read the address plan. Use your own matching lab names for read-only checks. Skip creation steps for roles, zones and networks that already exist.

**Working on an incident?** Start with [the symptom table](#part-10-troubleshooting). Preserve the original information before changing a setting.

**Test coverage.** The local connection and route exercises run in [Windows PowerShell on GitHub Actions](https://github.com/ajettesla/infra-handbook/actions/runs/50952283659). Other examples show expected results. A syntax check cannot verify your hardware, domain, security policy or server roles.

## Part 1 One computer

### 1.1 Read an address like a set of directions

A **client** is a program asking for something. A **server** is a program answering requests. Both programs may run on one computer. A **service** is the work the server offers.

Windows calls our example a UNC path [a standard way to name a shared resource].

| Part of the path | Meaning | What could fail here? |
|---|---|---|
| `\\` | Begin a network path | The application expects a local path |
| `FS01.lab.example` | Full name of the file server | Windows cannot find its address |
| `Reports` | Share [folder published under a network name] | The server has no matching share or refuses entry |
| `sample.txt` | File inside that share | The file moved or its permissions block reading |

The server name is convenient for people. A network needs an **IP address** [number used to reach a network interface]. A **port** is a number selecting a service on that address. The usual Windows file-sharing service listens on port 445.

You can think of an IP address as a building address and a port as a reception desk. Reaching reception still leaves one question. Will the person at that desk let you open the requested file?

### 1.2 From a program to a connection

A **process** is a running program. Windows gives it a process ID, or PID. A **socket** is a communication endpoint the program asks Windows to maintain.

A **protocol** is an agreement about how messages work. A transport protocol carries data between programs.

| Transport | Behaviour | Example |
|---|---|---|
| TCP [Transmission Control Protocol] | Establishes a connection, keeps bytes in order and retries lost data | A traditional file-sharing connection |
| UDP [User Datagram Protocol] | Sends separate messages with no built-in delivery confirmation | An ordinary small name lookup |

A **listener** waits for incoming connections. A client typically receives a temporary source port from Windows. The server sees that port as the remote port. When the server answers, the addresses and ports swap roles.

`127.0.0.1` is an IPv4 **loopback address** [a destination inside this computer]. Its IPv6 counterpart is `::1`. Data sent there can exercise the local network software without touching a cable.

#### How TCP establishes a connection

Before Priya can send an SMB request, CL01 and the server must establish a TCP connection. The three-way handshake synchronizes both sides' sequence numbers [positions in the byte stream]. For a client trying to reach FS01 on port 445:

```mermaid
sequenceDiagram
    participant C as CL01 temporary port
    participant S as FS01 TCP 445
    C->>S: SYN (sequence x)
    Note over C: SYN-SENT
    S-->>C: SYN + ACK (sequence y, acknowledgment x+1)
    Note over S: SYN-RECEIVED
    C->>S: ACK (acknowledgment y+1)
    Note over C,S: Established TCP connection
    C->>S: Application bytes, for example SMB
```

SYN asks to synchronize; ACK confirms receipt. An acknowledgment number indicates the next sequence number expected. After the handshake, TCP tracks bytes, retransmits missing data and delivers data in order. A FIN closes a direction gracefully; RST resets the connection. A client seeing repeated SYNs without an answer may face a missing route, blocked traffic or an unavailable host. A reset often means the connection was refused or aborted; it does not identify a firewall by itself. UDP has no TCP handshake.

`Test-NetConnection FS01.lab.example -Port 445` later tests establishment of a TCP connection. It does not establish that the SMB session authenticated or a file was readable. `Get-NetTCPConnection` displays connection state and owning PID on the machine where you run it. Brief intermediate states can disappear before a snapshot. To examine actual packets, use the authorized capture method in Part 9 and filter a normal lab connection by TCP port 445 rather than DNS port 53.

#### What travels on the wire: layers and envelopes

Each layer serves the one above it. Think of the SMB request as a letter, wrapped in a transport envelope, an IP envelope and a local delivery envelope. Actual headers contain structured protocol fields, not literal nested letters.

```mermaid
flowchart TD
    A["Application: SMB request"] --> B["Transport: TCP segment with ports"]
    B --> C["Internet: IP packet with source and destination IP"]
    C --> D["Link: Ethernet frame with next-hop MAC addresses"]
    D --> E["Physical: bits over cable or virtual link"]
    E --> F["Receiver removes each envelope and delivers the SMB request"]
```

| Layer (TCP/IP model; approximate OSI mapping) | What it adds or does |
|---|---|
| Application (OSI 5–7) | Defines the service request and response, e.g. SMB, DNS or HTTP |
| Transport (OSI 4) | TCP/UDP ports, and for TCP sequencing, acknowledgments and reliability |
| Internet (OSI 3) | IP addresses, routing and lifetime (TTL or hop limit) |
| Link (OSI 2) | Local delivery such as Ethernet source/destination MAC and frame error check |
| Physical (OSI 1) | Transmits signals, or emulates delivery through virtual devices |

Each router strips the incoming link frame and emits a new frame for the next hop; the IP endpoints normally stay the same except where NAT translates them, and the hop count limit decreases. On loopback no Ethernet frame travels over physical media. Encapsulation [wrapping one protocol's data inside another] explains why an IP address, port and MAC describe different parts of the same communication. See [TCP RFC 9293](https://www.rfc-editor.org/rfc/rfc9293.html).

### 1.3 Make one connection and watch it close

**Where to run it.** Open Windows PowerShell 5.1 on a lab computer. Use a normal account first. Download or clone the handbook, open its top folder and inspect [Test-LocalConnection.ps1](https://github.com/ajettesla/infra-handbook/blob/main/02-windows/networking/scripts/Test-LocalConnection.ps1). Follow your organisation's script policy.

```powershell
Get-Content .\02-windows\networking\scripts\Test-LocalConnection.ps1
.\02-windows\networking\scripts\Test-LocalConnection.ps1
```

This is one actual test run. Your two port numbers and PID will differ.

```text
LISTEN 127.0.0.1:50011 PID 7568
ESTABLISHED client 50012 to server 50011 and reverse
PASS request and response reports-ok
PASS temporary listener removed
```

| Observation | What happened |
|---|---|
| `LISTEN` | PowerShell asked Windows to choose an unused local port. One socket now waits for callers |
| `ESTABLISHED` | The caller connected. Windows listed two endpoints owned by this PowerShell process |
| `reports-ok` | The program read a request and wrote the expected answer. This is a tiny teaching protocol |
| Listener removed | The script released its sockets and verified that the listening address was free |

Here is how to read those two established rows.

| Local | Remote | View |
|---|---|---|
| `127.0.0.1:50012` | `127.0.0.1:50011` | Client |
| `127.0.0.1:50011` | `127.0.0.1:50012` | Server |

They describe **one connection**. Looking only at the number of rows would count it twice.

The script stops its listener in a `finally` block [cleanup code that also runs after errors]. It makes no firewall or adapter changes. You may briefly see `TIME_WAIT` after closure. Windows keeps some connection information so late packets do not interfere with a new connection.

If `Get-NetTCPConnection` is unavailable, check `Get-Command Get-NetTCPConnection` in Windows PowerShell. If your policy blocks the file, use an approved lab image. Do not lower a computer-wide script policy for this test.

### 1.4 Find a real listener and its owner

On your own Windows computer, list a few listeners. This reads local state without contacting other hosts.

```powershell
$listeners = @(Get-NetTCPConnection -State Listen |
    Sort-Object LocalPort | Select-Object -First 8)
$listeners | Format-Table LocalAddress, LocalPort, State, OwningProcess
$listeners | ForEach-Object {
    Get-Process -Id $_.OwningProcess -ErrorAction SilentlyContinue |
        Select-Object Id, ProcessName
}
Get-NetUDPEndpoint | Select-Object -First 8 LocalAddress, LocalPort, OwningProcess
```

A **binding** associates a socket with an address and port. The address matters as much as the number.

| Local address | Interpretation |
|---|---|
| `127.0.0.1` or `::1` | Loopback only |
| `10.10.10.20` | This specific local address |
| `0.0.0.0` | All applicable local IPv4 addresses |
| `::` | IPv6 wildcard. Check whether this application also accepts IPv4 |

A wildcard listener can still be unreachable through a firewall. UDP endpoints lack TCP's established state. A process can also exit between your two commands. Match the timestamp before assigning a PID to an old event.

Some listeners belong to `System`. Others belong to `svchost.exe`, which can host several Windows services. To inspect a particular PID, substitute its current value below. A process match narrows the possibilities.

```powershell
$ownerId = 1234
Get-CimInstance Win32_Service -Filter "ProcessId = $ownerId" |
    Select-Object Name, DisplayName, State, StartName
```

In the desktop interface run `resmon.exe` and open **Network**. Compare Processes with Network Activity, TCP Connections and Listening Ports. Resource Monitor shows current activity. It cannot reconstruct yesterday's connections.

### 1.5 Which parts of Windows do the work?

When Priya opens her file, File Explorer passes the request to Windows. The **SMB client** [Windows file-sharing client] handles the remote file operation. Windows may already have a usable connection.

| Component | Responsibility | Useful observation |
|---|---|---|
| DNS Client | Turns a name into an address and remembers some answers | `Get-DnsClientCache` |
| Winsock [Windows Sockets] | Gives applications a standard way to use sockets | The local exercise uses .NET sockets on Windows |
| TCP/IP stack [Windows network protocol software] | Tracks connections, chooses paths and builds packets [addressed pieces of data] | `Get-NetTCPConnection` and `Find-NetRoute` |
| Windows Filtering Platform, WFP | Lets Windows Firewall and other authorised software inspect traffic at several stages | Security log decisions in Part 7 |
| NDIS [Windows driver interface for networking] | Connects network protocols, filters and adapter drivers | `Get-NetAdapterBinding` |
| Adapter driver | Controls a physical or virtual network interface | Device Manager and adapter counters |

A **driver** is software that lets Windows use a device. A **frame** carries data across one local link. The driver handles the link. The application handles the meaning of the returned data.

```mermaid
flowchart TD
    App["Application requests a file"] --> Name{"Usable address available?"}
    Name -->|No| Resolver["Name lookup"]
    Resolver --> Path["Select source and route"]
    Name -->|Yes| Path
    Path --> Local{"Local destination?"}
    Local -->|Yes| Loop["Local receiving socket"]
    Local -->|No| Driver["Adapter and next device"]
    Policy["Filtering rules at several stages"] -.-> Path
    Policy -.-> Driver
```

The picture describes a new connection. A cached answer or an existing session can remove steps. A file operation can use Windows kernel components [core operating system code] directly. Ordinary applications and file sharing need not use exactly the same interfaces.

**Check yourself.** Does `reports-ok` prove the office file server is reachable? No. The script used two local sockets. We still need to test the adapter, other computer, name and access rights.

**Microsoft reading** · [TCP listeners](https://learn.microsoft.com/en-us/dotnet/api/system.net.sockets.tcplistener) · [Windows connection table](https://learn.microsoft.com/en-us/powershell/module/nettcpip/get-nettcpconnection) · [Windows Sockets](https://learn.microsoft.com/en-us/windows/win32/winsock/) · [Filtering layers](https://learn.microsoft.com/en-us/windows/win32/fwp/application-layer-enforcement--ale-) · [Network drivers](https://learn.microsoft.com/en-us/windows-hardware/drivers/network/introduction-to-ndis-protocol-drivers)

[Contents](#contents)

## Part 2 The local network

Having confirmed how a single program opens and closes a connection on one computer, the next step is to connect several computers. A local network joins adapters through switches and routers, and Windows must choose the right adapter, address and route for each packet.

### 2.1 Identify the parts before wiring them

An **adapter** is a connection point Windows can use. It can be a physical Ethernet card, a Wi-Fi radio or a virtual device. An **interface** is the connection as the operating system sees it. Its index is a number Windows uses in commands.

A **switch** joins devices on one local network. A **router** moves packets between networks. A **gateway** is the router a computer uses to reach another network.

Ethernet uses a **MAC address** [local link address] such as `00-15-5D-11-22-33`. A switch learns which port leads to a MAC address. The MAC identifies the next local destination. It can change when a virtual adapter is replaced.

A **virtual machine** (VM) is a computer running inside another computer. The outer computer is the host. Windows inside the VM is the guest. A virtual switch acts like a switch in software.

### 2.2 Choose an isolated lab

This book uses the existing [Windows lab plan](../../labs/docs/labs-complete.md#part-2-kvm-and-gns3-enterprise-lab). You may use Hyper-V on Windows or KVM and GNS3 on Linux. Use **one** design. Keep the lab separate from the home or office network.

| Computer | Address | Job | When required |
|---|---|---|---|
| R1 | `10.10.10.1` | Router to other lab networks | Only when routing exists |
| DC01 | `10.10.10.10` | Domain controller [server holding directory accounts] and DNS [name service] | Part 4 |
| DC02 | `10.10.10.11` | Optional second directory and name server | After DC01 works |
| DHCP01 | `10.10.10.12` | DHCP [service lending addresses and settings] | Part 5 |
| FS01 | `10.10.10.20` | Server sharing Reports | Part 6 |
| CL01 | `10.10.10.90` by hand, later `.100–.180` by lease | Windows 11 Pro workstation | Any client exercise |
| CL02 | Later on a second network | Test the routed path | Optional |

All addresses on this first network use a `/24` mask. For now, the first three numbers identify the local network. The last number identifies the host. Part 3 explains how this works.

**Smallest useful setup.** Start with DC01 and CL01. If you have no router, leave the gateway empty. A same-network file request works without a default gateway. Add DHCP01 only when practising automatic settings. Keep a static test client outside the future pool, for example `10.10.10.90`. Never use a fixed address inside an active pool.

```mermaid
flowchart TD
    Client["CL01 · Windows 11"] --- Switch["Private switch · 10.10.10.0/24"]
    Switch --- DC["DC01 · .10"]
    Switch --- DHCP["DHCP01 · .12"]
    Switch --- FS["FS01 · .20"]
    Switch --- R["Optional R1 · .1"]
    R --- Other["Second network · 10.10.20.0/24"]
    Other --- Pilot["CL02"]
```

### 2.3 Build a private switch on Hyper-V

**Where to run it.** On a Windows host with Hyper-V installed and permission to administer it. Keep the VM console open. These commands belong on the host, outside the guests.

| Switch type | Can guests reach each other? | Can the host directly join this switch? | Physical uplink |
|---|---|---|---|
| Private | Yes | No | None |
| Internal | Yes | Yes | None by itself |
| External | Yes | Optional | Uses a physical adapter |

Choose **Private** for the first network. Hyper-V's Default Switch can provide its own addressing. That would make the DHCP exercise hard to interpret.

1. In Hyper-V Manager open **Virtual Switch Manager**. Inspect existing switches. Check that the new name is unused.
2. Choose **Private** and create `Book-LAN`. Alternatively, use the PowerShell commands below.
3. With each lab guest shut down, inspect its Network Adapter in Settings. Record its original switch. Attach the single lab adapter to `Book-LAN`.
4. Start the guests through their consoles. Compare the MAC addresses on the host and inside each guest.

```powershell
Get-VMSwitch | Select-Object Name, SwitchType
if (Get-VMSwitch -Name 'Book-LAN' -ErrorAction SilentlyContinue) {
    throw 'This switch name already exists. Inspect it first.'
}
New-VMSwitch -Name 'Book-LAN' -SwitchType Private
Get-VMNetworkAdapter -VMName DC01,CL01 |
    Select-Object VMName, Name, SwitchName, MacAddress, Status
```

Expect the same switch name on both guest adapters after attachment. A private switch alone supplies no address, DNS server or internet access.

**Recovery.** Reconnect each guest to its recorded switch using the console. Confirm no VM still uses the new switch. Remove only the unused `Book-LAN` switch you created. Never delete an existing management switch to repair a guest.

### 2.4 Use KVM or GNS3 instead

On the Linux host create an isolated virtual network. A **bridge** [software switch] joins guest ports. A **TAP** device supplies an Ethernet connection to a guest. In GNS3 you can connect the Windows guests to the same isolated Ethernet switch.

1. Inspect the virtual network definition for an existing DHCP service. Disable that service only on the newly created lab segment if Windows will supply leases.
2. Match each guest's adapter MAC to its virtual cable. Record the switch or bridge name.
3. Keep the laptop's Wi-Fi on the host side. Do not connect the lab DHCP service directly to your real LAN.
4. If external access is needed later, put it behind R1. Test the private path before adding internet access.

On the Ubuntu host, `virsh net-list --all`, `ip -brief link` and `bridge link` help locate the host connections. A GNS3 network may use its own switch instead of a libvirt network. See [the GNS3 gateway walkthrough](../../../01-linux/networking/docs/17-gns3.md).

### 2.5 Read the guest adapter

Open Windows PowerShell inside a guest. Run the following read-only commands.

```powershell
Get-NetAdapter | Format-Table Name, ifIndex, Status, MacAddress, LinkSpeed
Get-NetAdapter -IncludeHidden | Select-Object Name, InterfaceDescription, Status
Get-NetIPConfiguration -All
Get-NetConnectionProfile
ipconfig.exe /all
```

Example values on a guest with one attached virtual card might look like this.

```text
Name       ifIndex  Status  MacAddress          LinkSpeed
Ethernet        12  Up      00-15-5D-11-22-33   10 Gbps
```

The friendly name `Ethernet` and index `12` belong to this example. Check yours after reinstalling a driver or adding a card. A virtual link speed describes what the virtual adapter reports. It cannot predict file transfer speed.

Use the correct name below. Read the counters twice, once before a request and once afterwards.

```powershell
$nic = Get-NetAdapter -Name 'Ethernet' -ErrorAction Stop
Get-NetAdapterBinding -Name $nic.Name | Select-Object DisplayName, ComponentID, Enabled
Get-NetAdapterStatistics -Name $nic.Name | Format-List *
Get-NetIPInterface -InterfaceIndex $nic.ifIndex |
    Select-Object AddressFamily, ConnectionState, Dhcp, InterfaceMetric, NlMtu
```

| Result | Next observation |
|---|---|
| No adapter | Check the VM hardware and Device Manager for a missing driver |
| Disabled | Confirm which adapter should operate. Use the local console before enabling it |
| Disconnected | Check the cable, virtual-switch attachment or Wi-Fi association |
| Up with no useful IPv4 address | Check the address source and lease in Part 5 |
| Errors or discards rising | Compare switch port, guest and host counters during the same transfer |
| Many hidden adapters | Match the actual route and interface index before changing anything |

Run `ncpa.cpl` for Network Connections. Double-click the matching adapter to inspect status and details. In **Properties** locate IPv4 and IPv6. Leave their bindings in place during diagnosis.

**Check yourself.** Two guests show Up. Can they still be on different switches? Yes. Compare the host switch names and VLANs before changing the guest address.

**Microsoft reading** · [Virtual switches](https://learn.microsoft.com/en-us/windows-server/virtualization/hyper-v/get-started/create-a-virtual-switch-for-hyper-v-virtual-machines) · [IP configuration](https://learn.microsoft.com/en-us/powershell/module/nettcpip/get-netipconfiguration) · [Address family guidance](https://learn.microsoft.com/en-us/troubleshoot/windows-server/networking/configure-ipv6-in-windows)

[Contents](#contents)

## Part 3 Addresses and paths

For driver bindings, IPv6 Neighbor Discovery and routing-store commands, also read [09.01](interfaces-routing.md).

Two computers on the same switch still need to know each other's addresses and how to reach them. This part explains how Windows assigns and uses IPv4 addresses, routes packets between networks, and delivers packets to the next hop. Part 4 explains name resolution.

### 3.1 Decide who lives on the local network

An IPv4 address has four numbers. Each number represents eight bits [binary digits]. A **prefix length** tells Windows how many leading bits identify a network. At `/24`, the first 24 bits are fixed. The equivalent mask is `255.255.255.0`.

| Address | Meaning in this lab |
|---|---|
| `10.10.10.0/24` | Network containing DC01 and FS01 |
| `10.10.10.1` through `10.10.10.254` | Possible host addresses. Reserve infrastructure addresses before lending any |
| `10.10.10.255` | Broadcast address [one message for all local IPv4 hosts] |
| `10.10.20.101/24` | Client on a different network |
| `0.0.0.0/0` in a route | Fallback for IPv4 destinations without a more specific route |

To see why the mask matters, split the first network into two `/25` networks. The mask becomes `255.255.255.128`. The blocks start at 0 and 128. Addresses `.20` and `.150` are now on different networks. A device using the old mask might still try local delivery. Read [the subnet calculations](../../../03-networking/overview/docs/00-index.md#part-2-address) for more examples.

A **static address** is entered by an administrator. DHCP supplies an automatic address for a limited time. An automatic private address in `169.254.0.0/16` can appear when a Windows client cannot obtain an IPv4 lease. This fallback is called **APIPA** [Automatic Private IP Addressing]. Check the adapter and DHCP evidence before assigning a replacement.

### 3.2 Record settings you may need to restore

For the context syntax, active/persistent stores and native alternatives to these PowerShell steps, see [netsh — IP addresses, routing and TCP](../../tools/docs/netsh.md#3-ip-addresses-routing-and-the-tcp-stack).

Use the console of the guest you are about to change. An address change can end your remote session. Choose a private folder for records that may contain names or hardware identifiers.

```powershell
$nic = Get-NetAdapter -Name 'Ethernet' -ErrorAction Stop
$idx = $nic.ifIndex
$out = Join-Path $env:LOCALAPPDATA ('NetworkBook-' + [guid]::NewGuid().ToString('N'))
New-Item -Path $out -ItemType Directory -ErrorAction Stop
Get-NetIPInterface -InterfaceIndex $idx | Export-Clixml "$out\interfaces.xml"
Get-NetIPAddress -InterfaceIndex $idx | Export-Clixml "$out\addresses.xml"
Get-NetRoute -InterfaceIndex $idx | Export-Clixml "$out\routes.xml"
Get-DnsClientServerAddress -InterfaceIndex $idx | Export-Clixml "$out\dns.xml"
netsh.exe interface ipv4 show config name="$($nic.Name)" |
    Out-File "$out\ipv4.txt"
Get-Content "$out\ipv4.txt"
$out
```

Write down the adapter name, index, MAC, gateway, whether IP and DNS were automatic, and the DNS server order. Record manual routes and interface metrics [path preferences] separately. These files preserve observations. Importing an XML file will not restore the network.

If you have two similarly named cards, compare the VM console's MAC against `Get-NetAdapter`. Stop if the intended card cannot be identified.

### 3.3 Set the first server address

**Goal.** Give DC01 a predictable address before it becomes the first directory and DNS server. Use a new, single-adapter lab VM. Confirm the proposed address is free from your lab inventory. Silence from a ping cannot establish that an address is unused.

**Desktop method.** Run `ncpa.cpl`. Open the matching adapter's **Properties → Internet Protocol Version 4 → Properties**. Use the table below. Save once, then verify. On Server Core, use `SConfig` network settings or the PowerShell method.

| Field | DC01 | DHCP01, later | FS01, later | CL01 before DHCP |
|---|---|---|---|---|
| IPv4 address | `10.10.10.10` | `10.10.10.12` | `10.10.10.20` | `10.10.10.90` |
| Mask | `255.255.255.0` | Same | Same | Same |
| Gateway | Blank, or `10.10.10.1` if R1 exists | Same | Same | Same |
| Preferred DNS | `10.10.10.10` | `10.10.10.10` | `10.10.10.10` | `10.10.10.10` |

**PowerShell method.** Choose this instead of the desktop method. In an administrator console on DC01, inspect the current addresses and routes. This example stops on an existing manual IPv4 address or default route. Review any earlier settings individually.

```powershell
$nic = Get-NetAdapter -Name 'Ethernet' -ErrorAction Stop
$idx = $nic.ifIndex
$addresses = @(Get-NetIPAddress -InterfaceIndex $idx -AddressFamily IPv4 -ErrorAction Stop)
$routes = @(Get-NetRoute -InterfaceIndex $idx -AddressFamily IPv4 -ErrorAction Stop)
if ($addresses | Where-Object PrefixOrigin -eq 'Manual') { throw 'Review manual IPv4 first.' }
if ($routes | Where-Object DestinationPrefix -eq '0.0.0.0/0') { throw 'Review existing gateway first.' }
$settings = @{
    InterfaceIndex = $idx
    IPAddress = '10.10.10.10'
    PrefixLength = 24
    ErrorAction = 'Stop'
}
# Only for a lab with R1, uncomment the next line before running the block.
# $settings.DefaultGateway = '10.10.10.1'
New-NetIPAddress @settings -WhatIf
```

A preview changes nothing. Read the proposed address and adapter. Continue in the same console only if they match DC01.

```powershell
New-NetIPAddress @settings
Set-DnsClientServerAddress -InterfaceIndex $idx -ServerAddresses '10.10.10.10' -ErrorAction Stop
Get-NetIPAddress -InterfaceIndex $idx -AddressFamily IPv4 |
    Select-Object IPAddress, PrefixLength, PrefixOrigin, AddressState
Get-DnsClientServerAddress -InterfaceIndex $idx -AddressFamily IPv4
Get-NetIPConfiguration -InterfaceIndex $idx
```

`New-NetIPAddress` disables DHCP for that address family on the selected adapter. Windows checks for duplicate addresses. Wait for `Preferred`. If the state remains `Tentative`, allow the check to finish. If it reads `Duplicate`, disconnect the new guest and resolve the conflict.

DC01 points to itself because it will host the first domain DNS service. Name lookups can fail until that service is installed. For an additional domain controller use an existing working domain DNS server during promotion [installing the directory role and making it active].

**Check before going further.** Verify the address from the VM console. On a private switch with no router, expect a connected route to `10.10.10.0/24` and no IPv4 default route. An internet warning is normal there.

### 3.4 Restore a disposable client to DHCP

Use this procedure on **CL01 only**, after Part 5 has a working scope. Keep all server addresses static. If the original configuration was manual, re-enter its saved values instead.

The simplest method is to choose **Obtain an IP address automatically** and **Obtain DNS server address automatically** in IPv4 properties. Check both choices. A manual DNS override can survive a change to automatic addressing.

For a command-line example, assume the only temporary settings you entered were CL01's `.90/24` address and optional R1 gateway. Review the selected objects. Skip this block if the client already uses DHCP.

```powershell
$idx = (Get-NetAdapter -Name 'Ethernet' -ErrorAction Stop).ifIndex
$manual = Get-NetIPAddress -InterfaceIndex $idx -AddressFamily IPv4 -IPAddress 10.10.10.90 -ErrorAction Stop
if ($manual.PrefixOrigin -ne 'Manual' -or $manual.PrefixLength -ne 24) { throw 'Unexpected address source' }
$gateway = Get-NetRoute -InterfaceIndex $idx -AddressFamily IPv4 -DestinationPrefix '0.0.0.0/0' -NextHop 10.10.10.1 -ErrorAction SilentlyContinue
$manual
$gateway
```

Only if this is the temporary setup, run each command separately and confirm each removal. Reset DNS here on a new lab adapter that previously had automatic DNS for both families.

```powershell
if ($gateway) { $gateway | Remove-NetRoute -Confirm -ErrorAction Stop }
$manual | Remove-NetIPAddress -Confirm -ErrorAction Stop
Set-NetIPInterface -InterfaceIndex $idx -AddressFamily IPv4 -Dhcp Enabled -ErrorAction Stop
Set-DnsClientServerAddress -InterfaceIndex $idx -ResetServerAddresses -ErrorAction Stop
ipconfig.exe /renew "Ethernet"
ipconfig.exe /all
```

Run the removals one line at a time. If you decline a removal, stop before changing the other settings. Verify that the old manual route and address have gone. Compare the assigned address, DNS and DHCP server to Part 5. Restore the recorded settings through the console if no server answers.

### 3.5 Predict which adapter and next hop Windows will use

A **route** matches a destination network to an outgoing interface and, when needed, a **next hop** [next router]. An **on-link** destination can be reached directly. Run these commands on CL01 after configuring it with `10.10.10.90/24`.

```powershell
Find-NetRoute -RemoteIPAddress 10.10.10.20
Get-NetRoute -AddressFamily IPv4 |
    Select-Object DestinationPrefix, NextHop, InterfaceIndex, RouteMetric, PolicyStore
Get-NetIPInterface -AddressFamily IPv4 |
    Select-Object InterfaceAlias, InterfaceIndex, AutomaticMetric, InterfaceMetric
Test-NetConnection 10.10.10.20 -DiagnoseRouting -InformationLevel Detailed
```

Routing diagnosis may require elevation. It predicts a path. It does not require the file service to answer.

#### Read the route as one report

`Find-NetRoute` combines the selected source address, route and interface cost. It expects one literal IP address. It performs no name resolution or remote connection.

```powershell
Find-NetRoute -RemoteIPAddress 127.0.0.1
Find-NetRoute -RemoteIPAddress ::1
Find-NetRoute -RemoteIPAddress 10.10.10.20
```

Run from an administrator console. The first two examples use loopback. The last example assumes CL01 has its lab address. Expect the selected source to match that address. A next hop of `0.0.0.0` on a local IPv4 route means direct delivery.

Compare the same fields on the server for a reply to the actual client. The table below predicts the outgoing path.

| Example destination | Matching route | Expected local action |
|---|---|---|
| FS01 `10.10.10.20` | `10.10.10.0/24` | Find FS01's MAC address |
| CL02 `10.10.20.101` beyond R1 | `10.10.20.0/24` via R1, or a suitable default | Find R1's MAC address |
| Outside both networks without R1 | No usable route in this lab | Report the routing failure locally |

Windows normally chooses the longest matching prefix. Among equally specific routes it considers the route metric plus the interface metric. Lower combined cost is preferred. Automatic metric can use link speed.

Suppose two default routes have these values.

| Path | Route metric | Interface metric | Total |
|---|---|---|---|
| Ethernet | 15 | 10 | 25 |
| Wi-Fi | 5 | 35 | 40 |

Ethernet wins here. A matching `10.10.20.0/24` through another interface can still win for CL02. It is more specific than either default route. Sorting text in a route table cannot reproduce the complete selection. Ask `Find-NetRoute` about the actual destination.

### 3.6 Watch local delivery and the reply

**ARP** [Address Resolution Protocol] asks which MAC owns a nearby IPv4 address. The neighbour table remembers the answer. Run this on CL01 when DC01 is attached.

```powershell
ping.exe -4 -n 1 10.10.10.10
Get-NetNeighbor -AddressFamily IPv4 -IPAddress 10.10.10.10 |
    Select-Object InterfaceAlias, IPAddress, LinkLayerAddress, State
```

Ping requests an echo using ICMP [network feedback messages]. A firewall can block echoes even when ARP works.

| State | Read it this way |
|---|---|
| Reachable | Windows recently confirmed reachability |
| Stale | An entry exists and needs fresh confirmation when used |
| Incomplete | Windows is still seeking the local address |
| Unreachable | Recent attempts to reach the neighbour failed |

On routed CL02 the useful neighbour is `10.10.20.1`. DC01's MAC normally stays on the server network. Check DC01's route back to the client with `Find-NetRoute -RemoteIPAddress 10.10.20.101`.

```mermaid
flowchart TD
    A["CL02 wants FS01"] --> Match{"Local prefix match?"}
    Match -->|Yes| Direct["Resolve FS01 on the local link"]
    Match -->|No| Route{"Route through R1?"}
    Route -->|No| Fail["No usable path"]
    Route -->|Yes| Hop["Resolve R1 locally"]
    Hop --> FS["R1 forwards to FS01"]
    Direct --> Reply["FS01 checks its reply route"]
    FS --> Reply
```

#### When a neighbour mapping is wrong: ARP spoofing

ARP does not itself authenticate which device owns an IPv4 address. A false mapping can cause local traffic that should reach a router or server to go to another device instead, enabling interception or disruption. This affects the local link, not every router on the internet.

On CL02 compare the gateway's current neighbour entry with a known-good record and the switch administrator's port/device inventory.

```powershell
Get-NetNeighbor -AddressFamily IPv4 -IPAddress 10.10.20.1 |
    Select-Object InterfaceAlias,IPAddress,LinkLayerAddress,State
```

A changed MAC is not proof of an attack: router failover, VM migration or hardware replacement may explain it. Review DHCP snooping and Dynamic ARP Inspection on supported managed switches; the latter can validate mappings against trusted bindings. Plan static-address exceptions and redundant routers with the switch administrator. Require authenticated, encrypted application protocols as appropriate; they do not prevent every denial of service. Do not generate forged ARP traffic in this lab. See [Dynamic ARP Inspection](https://www.cisco.com/c/en/us/support/docs/switches/lan-switch-software/222274-troubleshoot-dynamic-arp-inspection-dai.html).

### 3.7 Practise a temporary route

Use only the expanded lab in Part 5. CL02 is on `10.10.20.0/24` and R1 can reach the monitoring network `10.10.40.0/24`. You may already have a working default route. The point is to observe which route wins.

Preview a single active route in an elevated CL02 console. The **active store** holds current settings. Entries created only there disappear after reboot.

```powershell
$idx = (Get-NetAdapter -Name Ethernet -ErrorAction Stop).ifIndex
$route = @{
    InterfaceIndex = $idx
    DestinationPrefix = '10.10.40.0/24'
    NextHop = '10.10.20.1'
    PolicyStore = 'ActiveStore'
}
$allRoutes = Get-NetRoute -AddressFamily IPv4 -ErrorAction Stop
if ($allRoutes.DestinationPrefix -contains $route.DestinationPrefix) {
    throw 'A route already exists. Leave it in place.'
}
New-NetRoute @route -WhatIf
```

If R1 really owns that address, run the next block. It removes only the new entry.

```powershell
New-NetRoute @route -ErrorAction Stop
try {
    Find-NetRoute -RemoteIPAddress 10.10.40.50
} finally {
    Remove-NetRoute @route -Confirm:$false -ErrorAction Stop
}
Find-NetRoute -RemoteIPAddress 10.10.40.50
```

The first lookup should choose the new prefix. Afterwards the previous route applies, or the lookup can fail if no other path exists. Do not add persistent routes to hide a missing return path.

### 3.8 Read IPv6 alongside IPv4

IPv6 uses 128-bit addresses. A double colon compresses consecutive groups of zeros. `fe80::` addresses commonly identify neighbours on one link. The suffix in `fe80::1%12` identifies local interface 12.

**Neighbour Discovery** uses ICMPv6 for tasks including finding neighbours and routers. A **router advertisement** can supply a default router and a prefix. With SLAAC [automatic address creation from a prefix] Windows can form its own address. DHCPv6 can provide additional settings or addresses.

```powershell
Get-NetIPAddress -AddressFamily IPv6 | Select-Object InterfaceAlias, IPAddress, PrefixLength, AddressState
Get-NetRoute -AddressFamily IPv6 -DestinationPrefix '::/0' -ErrorAction SilentlyContinue
Get-NetNeighbor -AddressFamily IPv6 | Select-Object -First 10
ping.exe -6 -n 1 ::1
```

A link-local address can exist without a usable IPv6 route to a remote server. An IPv6 loopback reply proves only the local stack. Compare the actual IPv4 and IPv6 addresses returned by DNS before changing any protocol.

For an optional isolated exercise, use two fresh guests on the same private switch. Use `2001:db8:10::10/64` on the first and `2001:db8:10::20/64` on the second. This prefix is reserved for documentation. In IPv6 properties record prior settings and enter only the test addresses and prefix length. No router is needed. From the first, run `ping.exe -6 2001:db8:10::20` and examine the neighbour entry. Restore both original settings. Keep IPv6 enabled.

**Check yourself.** A client can reach its gateway. Does the server know how to reply? Check the server route to the client. Each machine chooses its own path.

**Microsoft reading** · [New addresses](https://learn.microsoft.com/en-us/powershell/module/nettcpip/new-netipaddress) · [DNS overrides](https://learn.microsoft.com/en-us/powershell/module/dnsclient/set-dnsclientserveraddress) · [DHCP mode](https://learn.microsoft.com/en-us/powershell/module/nettcpip/set-netipinterface) · [New routes](https://learn.microsoft.com/en-us/powershell/module/nettcpip/new-netroute) · [Metric calculation](https://learn.microsoft.com/en-us/windows-hardware/customize/desktop/unattend/microsoft-windows-tcpip-interfaces-interface-ipv4settings-metric) · [Route diagnosis](https://learn.microsoft.com/en-us/powershell/module/nettcpip/test-netconnection) · [Neighbour table](https://learn.microsoft.com/en-us/powershell/module/nettcpip/get-netneighbor) · [Source selection](https://learn.microsoft.com/en-us/powershell/module/nettcpip/find-netroute)

[Contents](#contents)

## Part 4 Names and directory services

For client/server DNS query handling, zone types, secure updates and a separate zone lab, see [09.03](dns-dhcp-implementation.md).

IP addresses work for machines, but people and programs use names. This part explains how Windows resolves names to addresses through DNS, how domain controllers are located, and how the directory service fits into network access.

### 4.1 Understand the two jobs called DNS

The **Domain Name System** (DNS) stores information under names. A **resolver** is software that looks up an answer. A **DNS server** can hold records itself or ask other servers for answers.

On CL01 the DNS Client service can work without the DNS Server role. DC01 runs both. Setting a DNS address on a card tells Windows where to ask. Installing a DNS server is a separate action.

`FS01.lab.example.` has a host name, a domain and a final dot marking the complete name. A short name like `FS01` may acquire a **suffix** [name Windows adds at the end]. Differences in suffixes can send two users to different servers.

```mermaid
flowchart TD
    App["Open FS01.lab.example"] --> Local{"Usable local answer?"}
    Local -->|Yes| Use["Choose a returned address"]
    Local -->|No| Rule["Select resolver using client policy"]
    Rule --> DC{"Does DC01 own the zone?"}
    DC -->|Yes| Zone["Read the zone records"]
    DC -->|No| Outside["Use server cache or ask another server"]
    Zone --> Answer{"Usable answer?"}
    Outside --> Answer
    Answer -->|Yes| Use
    Answer -->|No| Check["Inspect the response code"]
```

This is a common path. Browsers, private applications and encrypted DNS settings can choose different resolvers. Cached answers [previously saved results] can include failures.

### 4.2 Build DC01 in the right order

A **workgroup** leaves accounts under each computer's control. **Active Directory Domain Services** (AD DS) stores accounts, groups and computer identities for a domain. A **forest** groups related domains. This lab creates one forest with one domain, `lab.example`.

Clients use DNS records to locate domain controllers. A public resolver lacks the private records for this lab. A second DNS entry should be another server that knows the domain. A wrong answer from a responding server can prevent trying the next one.

1. On the fresh Server 2022 VM, confirm the final name `DC01`, static address `10.10.10.10` and preferred DNS `10.10.10.10`. Keep one guest adapter.
2. Open **Server Manager → Add Roles and Features**. Install Active Directory Domain Services with management tools. Select **Promote this server to a domain controller**.
3. Select **Add a new forest**, enter `lab.example` and keep DNS Server and Global Catalog selected. The catalog helps locate directory objects. Set a private recovery password and record it securely.
4. Review prerequisites. A delegation warning can occur in this isolated new forest because there is no managed parent DNS zone. Investigate other failures before installing.
5. Complete installation and restart. Sign in using the lab domain administrator. Follow the [first DC instructions](../../active-directory/docs/active-directory-complete.md#2-first-dc-on-a-clean-server-2022-vm) for the matching PowerShell alternative, permissions and recovery.

Use one installation method. Do not create a second forest on an existing domain server. Keep a supported directory backup. For a failed, unused first-forest exercise rebuild the disposable lab from its clean starting image.

On DC01 check the installed roles and services before adding a client.

```powershell
Get-WindowsFeature AD-Domain-Services,DNS
Get-Service NTDS,DNS,Netlogon,Dnscache
Get-DnsServerZone | Select-Object ZoneName, ZoneType, IsDsIntegrated, DynamicUpdate
Get-DnsServerForwarder
dcdiag.exe /test:DNS /DnsBasic /s:DC01
```

Look for installed directory and DNS roles, running services and the `lab.example` zone. Check the forest locator data under `_msdcs.lab.example`. **Netlogon** helps publish and locate domain services. If records are missing, start with the DC's own DNS client, service state and DNS test output.

### 4.3 Understand the record you need

A **zone** is the portion of the DNS name tree a server manages. An **authoritative** server publishes that zone's answers. A **recursive** server looks for answers on a client's behalf. One server can perform both duties.

| Record | What the answer contains | One use |
|---|---|---|
| A | IPv4 address | Reach `FS01` |
| AAAA | IPv6 address | Compare the second address family |
| PTR | Name for an address in a reverse zone | Identify a recorded peer. Confirm with forward DNS too |
| CNAME | Another name to look up | Service alias. Check certificate and service identity for the alias |
| SRV | Service host, port, priority and weight | Locate a directory or sign-in service |
| SOA | Zone origin, version and timing information | Inspect authority and transfer settings |
| NS | Names of the responsible servers | Check a delegated child zone |
| MX | Mail destination and preference | Route mail |
| TXT | Text set by the owner | Publish ownership or mail information |
| CAA | Rules for participating certificate issuers | Check issuance restrictions where supported |

A DNS **TTL** [time to live] tells caches how long an answer can be reused. It is measured in seconds. A packet's IPv4 TTL limits router hops. A negative answer can also remain cached after a new record is created.

### 4.4 Create a forward and reverse test pair

**On DC01** use a DNS administrator account. A forward lookup maps `probe.lab.example` to `10.10.10.91`. A reverse lookup asks for `91.10.10.10.in-addr.arpa`. The address is an unused example outside the DHCP range. No machine needs to answer there.

Record the time first. Complete this DNS exercise independently of logging. Once you reach [Part 9](#92-observe-one-dns-lookup-and-one-change), repeat the exercise with the appropriate server and client logs enabled.

**Step 1.** Open `dnsmgmt.msc`. Expand **Forward Lookup Zones → lab.example**. Confirm that `probe` is unused. Check **Reverse Lookup Zones** for `10.10.10.in-addr.arpa` and check that `91` is unused there too.

**Step 2.** If there is no reverse zone for this network, choose **New Zone → Primary zone**, store it in Active Directory, select domain DNS servers, choose IPv4, enter network ID `10.10.10` and allow only secure dynamic updates. This zone can remain part of your lab. The command equivalent for an absent zone is below.

```powershell
$reverse = '10.10.10.in-addr.arpa'
$zones = Get-DnsServerZone -ErrorAction Stop
if ($zones.ZoneName -notcontains $reverse) {
    Add-DnsServerPrimaryZone -NetworkId '10.10.10.0/24' -ReplicationScope Domain -DynamicUpdate Secure -ErrorAction Stop
}
Get-DnsServerZone -Name $reverse
```

**Step 3.** In the forward zone choose **New Host (A or AAAA)**. Enter `probe`, set `10.10.10.91` and select the associated PTR option. Alternatively, use this checked command once. Reuse the same DC01 console.

```powershell
$zone = 'lab.example'
$aNames = (Get-DnsServerResourceRecord -ZoneName $zone -ErrorAction Stop).HostName
$ptrNames = (Get-DnsServerResourceRecord -ZoneName $reverse -ErrorAction Stop).HostName
if ($aNames -contains 'probe' -or $ptrNames -contains '91') { throw 'Test name or reverse entry already used.' }
$started = Get-Date
Add-DnsServerResourceRecordA -Name probe -ZoneName $zone -IPv4Address '10.10.10.91' -CreatePtr -ErrorAction Stop
Get-DnsServerResourceRecord -ZoneName $zone -Name probe
Get-DnsServerResourceRecord -ZoneName $reverse -Name 91
```

Enumerating a zone here is appropriate for the small new lab. On a large deployment use an exact name lookup. A failed PTR creation can leave the A record in place. Inspect both before retrying.

**Step 4.** On CL01 with static `10.10.10.90/24` or a valid lease, query DC01 directly. Compare ordinary resolution with a TCP-only request.

```powershell
$server = '10.10.10.10'
Resolve-DnsName probe.lab.example. -Type A -Server $server -DnsOnly -NoHostsFile
Resolve-DnsName probe.lab.example. -Type A -Server $server -DnsOnly -NoHostsFile -TcpOnly
Resolve-DnsName 10.10.10.91 -Type PTR -Server $server -DnsOnly
Resolve-DnsName probe.lab.example -Type A
Get-DnsClientCache | Where-Object Entry -like '*probe.lab.example*'
```

Expected values, with variable fields omitted, are shown here.

```text
probe.lab.example             A     10.10.10.91
91.10.10.10.in-addr.arpa     PTR   probe.lab.example
```

The ordinary request often uses UDP. Check a capture before claiming which transport carried it. `-TcpOnly` specifically requests TCP. A reverse zone created today does not automatically add PTR records for older hosts.

**Step 5.** On DC01 remove only the records you created. Inspect the selected values and confirm each removal. Do not delete the whole zone to clear a test record.

```powershell
$a = Get-DnsServerResourceRecord -ZoneName 'lab.example' -Name probe -RRType A |
    Where-Object { $_.RecordData.IPv4Address.IPAddressToString -eq '10.10.10.91' }
$ptr = Get-DnsServerResourceRecord -ZoneName '10.10.10.in-addr.arpa' -Name 91 -RRType PTR |
    Where-Object { $_.RecordData.PtrDomainName.TrimEnd('.') -eq 'probe.lab.example' }
if ($a) { Remove-DnsServerResourceRecord -ZoneName 'lab.example' -InputObject $a -Confirm }
if ($ptr) { Remove-DnsServerResourceRecord -ZoneName '10.10.10.in-addr.arpa' -InputObject $ptr -Confirm }
```

Recheck both zone entries. The client may still show its old result until TTL expiry. Preserve the cache before clearing it. `Clear-DnsClientCache` clears the client's entire resolver cache. Use it only in the disposable client exercise if waiting is impractical.

### 4.5 Find a domain controller before joining

The **DC Locator** is Windows' mechanism for selecting a suitable domain controller. A **site** represents a group of well-connected networks in Active Directory. A site-specific lookup can direct a client toward a nearby DC.

On CL01 run the first three lookups. Use `nltest.exe` where installed. A workgroup machine can query publicised domain records without becoming a member.

```powershell
Resolve-DnsName _ldap._tcp.dc._msdcs.lab.example -Type SRV -Server 10.10.10.10
Resolve-DnsName _kerberos._tcp.lab.example -Type SRV -Server 10.10.10.10
Resolve-DnsName DC01.lab.example -Type A
nltest.exe /dsgetdc:lab.example
```

| Result | What the client still needs |
|---|---|
| LDAP [directory access protocol] SRV names DC01 on port 389 | Resolve DC01's address and reach its directory service |
| Kerberos [ticket-based sign-in protocol] SRV names port 88 | A reachable ticket service, correct identity and suitable clock |
| DC01 A record gives `10.10.10.10` | A route to the returned address |
| Locator reports `\\DC01.lab.example` | A permitted join and working computer identity |

Windows can use a UDP LDAP discovery exchange, sometimes called LDAP ping, to check candidate DCs. A TCP 389 test covers another part of the path. Check the returned server and site. An SRV record alone cannot establish authentication.

### 4.6 Diagnose inconsistent answers

```powershell
Get-DnsClientServerAddress
Get-DnsClientGlobalSetting
Get-DnsClient | Select-Object InterfaceAlias, ConnectionSpecificSuffix, RegisterThisConnectionsAddress
Get-DnsClientNrptPolicy -Effective
Get-Content "$env:SystemRoot\System32\drivers\etc\hosts"
Resolve-DnsName FS01.lab.example -Type A -DnsOnly -NoHostsFile -Server 10.10.10.10
```

Run the FS01 example after registering that server. The **hosts file** holds local name mappings. **NRPT** [Name Resolution Policy Table] can send selected names to different resolvers. A VPN [private connection through another network] can supply its own policy.

| Result | First comparison |
|---|---|
| NXDOMAIN | Server reports no such name. Check spelling, zone, suffix and cached failures |
| NOERROR without the requested address | Name may exist with another record type. Compare A and AAAA |
| SERVFAIL | The server could not finish. Check the zone, forwarding and validation |
| Timeout | Compare client-selected server, route, UDP and TCP 53, and the server listener |
| Explicit server works, normal lookup fails | Compare active interface DNS, local overrides, policy and application resolver |
| Short name works but full name fails | Inspect suffix search and local discovery before trusting the short name |

LLMNR [local multicast name lookup] uses port 5355. Multicast means sending to a selected local group. mDNS [multicast DNS] commonly uses UDP 5353 and names ending in `.local`. Older NetBIOS name service uses UDP 137. Each follows a different path. Use the full domain name when checking a domain service.

To study LLMNR policy, use a test computer policy in **Computer Configuration → Administrative Templates → Network → DNS Client → Turn off multicast name resolution**. Record the prior value. Enabling that setting turns off LLMNR. Verify full-name coverage first. Compare a controlled request before and after, then restore the earlier policy. Other name mechanisms can still operate.

### 4.7 Choose the right DNS server design

| Need | Tool | What to check |
|---|---|---|
| More than one writable domain DNS server | AD-integrated zone [data stored in the directory] | Replication scope and agreement between DCs |
| Read-only copy elsewhere | Secondary zone | Authorised zone transfer, source and serial number |
| Keep directions to a zone's authorities | Stub zone | Current name servers and address records |
| Give a child its own authority | Delegation | Parent NS data and required address information |
| Send one suffix to a partner resolver | Conditional forwarder | Suffix, reachable servers and loop-free forwarding |
| Resolve names outside the lab | Approved forwarders or root hints [starting addresses for independent lookups] | Recursion permissions, outbound path and policy |

For a lab with upstream access, open **DNS Manager → DC01 → Properties → Forwarders**. Record existing addresses and order. Add only an approved reachable resolver. Test one private record and one approved external name. Restore the earlier list when finished. A private-only network needs no external forwarder.

**Dynamic updates** let a computer or DHCP server maintain records. Secure updates use the registered identity and record permissions. When an address changes, compare the lease, forward record, reverse record and owner. On a correctly configured client `ipconfig.exe /registerdns` requests registration. It cannot override denied updates.

**Aging** tracks when eligible records were refreshed. **Scavenging** removes eligible stale records. Check both zone and server settings, refresh periods, lease duration and replication health before enabling removal. A stale-looking timestamp alone is insufficient reason to delete a record.

DNSSEC checks signed DNS data. DNS over HTTPS protects the connection to a resolver. A browser using a different resolver can bypass internal DNS visibility. Keep internal clients pointed at servers that can answer for the domain.

**Check yourself.** An A record works. Is that enough for domain discovery? No. Check the service records, their targets and the actual directory exchange.

**Microsoft reading** · [DNS client design](https://learn.microsoft.com/en-us/troubleshoot/windows-server/networking/best-practices-for-dns-client-settings) · [Server setup](https://learn.microsoft.com/en-us/windows-server/networking/dns/quickstart-install-configure-dns-server) · [Zones](https://learn.microsoft.com/en-us/windows-server/networking/dns/manage-dns-zones) · [Create a record](https://learn.microsoft.com/en-us/powershell/module/dnsserver/add-dnsserverresourcerecorda) · [Remove a record](https://learn.microsoft.com/en-us/powershell/module/dnsserver/remove-dnsserverresourcerecord) · [Name lookups](https://learn.microsoft.com/en-us/powershell/module/dnsclient/Resolve-DnsName) · [DC Locator](https://learn.microsoft.com/en-us/windows-server/identity/ad-ds/manage/dc-locator) · [LLMNR policy](https://learn.microsoft.com/nl-nl/windows/client-management/mdm/policy-csp-admx-dnsclient) · [Record aging](https://learn.microsoft.com/en-us/windows-server/networking/dns/aging-scavenging) · [Encrypted DNS](https://learn.microsoft.com/en-us/windows-server/networking/dns/doh-client-support)

[Contents](#contents)

## Part 5 Automatic settings

For DHCP relay, option precedence, policy, lease states and server/client correlation, continue [09.03](dns-dhcp-implementation.md).

Static addresses work for servers, but workstations need simpler setup. This part explains how DHCP lends addresses and settings automatically, and how clients renew or lose their leases.

### 5.1 Follow a lease from the first packet

A **lease** is permission to use an address for a limited time. A **scope** contains an address range and settings for one network. A **reservation** associates an address with a client identifier. An **exclusion** sets aside part of a range so the server will not lend it from the ordinary pool.

DHCP avoids manually entering an address, mask, gateway and name servers on every workstation. It can also deliver the wrong settings to every workstation when a scope is wrong.

```mermaid
sequenceDiagram
    participant C as CL01
    participant S as DHCP01
    participant D as DC01 DNS
    C->>S: Discover available servers
    S-->>C: Offer an address and settings
    C->>S: Request the selected offer
    S-->>C: Acknowledge the lease
    C->>D: Ask for the directory service
    D-->>C: Return DC01 and its port
```

The first four messages form **DORA** [Discover, Offer, Request, Acknowledgement]. A new client can broadcast from `0.0.0.0`. DHCPv4 uses UDP 67 at the server and UDP 68 at the client. Renewal can take only a request and an acknowledgement.

At the renewal time the client normally tries the current server first. If that fails it later asks other servers during **rebinding** [asking any available DHCP server for a new lease]. A valid lease may keep a computer working during an outage. A new client can fail immediately.

#### When the wrong server offers settings: rogue DHCP

A client on a DHCP-enabled network may receive an offer from an unauthorized or misconfigured server. Incorrect option 003 (default gateway), 006 (DNS servers) or 015 (DNS domain name) may redirect traffic or break domain discovery. The problem begins when configuration is assigned, even if a cable and IP address look healthy.

On the client inspect `ipconfig.exe /all`; compare DHCP Server, DNS Servers, Default Gateway and lease times with the approved scope. On an authorized DHCP administration host compare `Get-DhcpServerInDC` and `Get-DhcpServerv4Lease -ComputerName DHCP01 -ScopeId 10.10.10.0` after the role has been deployed. AD authorization governs participating domain-aware Windows DHCP servers; it does not stop every other device from answering on a link. Managed-switch DHCP snooping can restrict server replies to trusted ports. Identify the unexpected source with network administrators and restore known-good settings. Do not start a competing DHCP service to test this concept.

### 5.2 Prepare DHCP01 without creating a competing service

Use a fresh Windows Server 2022 member server. Give it `10.10.10.12/24` and DNS `10.10.10.10`. Verify the locator tests in 4.5. A **domain member** has a computer account and trust relationship with the directory.

To join DHCP01, run `sysdm.cpl` from its console. Under Computer Name select **Change → Domain**. Enter `lab.example`. Supply an account delegated to join this computer, restart and verify membership. Part 6 explains the same process for CL01.

**Before installation**, inspect the virtual network's DHCP setting, router configuration and the DHCP Server field on an existing client. The isolated switch must have one intended service. If DC01 already serves this scope, work there with its actual name and address. Do not install an overlapping pool.

On DHCP01 in an elevated Windows PowerShell session run the role installation.

```powershell
Get-WindowsFeature DHCP
Install-WindowsFeature DHCP -IncludeManagementTools
Get-Service DHCPServer
```

In Server Manager choose **Complete DHCP configuration**. Finish the security group and domain authorisation tasks using delegated permission. Authorisation records the permitted server in Active Directory. It cannot prevent a separate router or unauthorised appliance from replying.

If managing a fresh member server entirely from the command line, use the following **alternative** after installing the role. Only create missing local DHCP groups. Restart the service only on this unused server if the groups were just added.

```powershell
netsh.exe dhcp add securitygroups
if ($LASTEXITCODE -ne 0) { throw 'Check post-install group creation before continuing.' }
Restart-Service DHCPServer -ErrorAction Stop
Get-DhcpServerInDC
```

Inspect the list before adding the server. If either name or address already appears, resolve that registration first. From the authorised account run the addition only when both are absent.

```powershell
Add-DhcpServerInDC -DnsName 'dhcp01.lab.example' -IPAddress 10.10.10.12 -ErrorAction Stop
Get-DhcpServerInDC
Get-DhcpServerv4Binding
Get-DhcpServerv4Scope
```

A **binding** here selects the interface on which the server answers. Inspect DHCP Manager's server bindings and ensure only the intended lab interface serves leases. Confirm the role is authorised and running. An authorisation entry alone cannot establish this.

### 5.3 Create the first scope in a stopped state

On DHCP01 open `dhcpmgmt.msc`. Expand the server and **IPv4**. You can choose **New Scope** and follow the table, keeping activation for the last step. The PowerShell alternative below uses the same values.

| Setting | Value | Effect |
|---|---|---|
| Scope ID | `10.10.10.0` | Identifies the network |
| Range | `10.10.10.100` through `10.10.10.180` | 81 addresses including both ends |
| Subnet mask | `255.255.255.0` | Local prefix `/24` |
| Option 003 router | `10.10.10.1` only when R1 exists | Next hop for remote networks |
| Option 006 DNS | `10.10.10.10` | Resolver that knows the domain |
| Option 015 DNS domain | `lab.example` | Connection-specific DNS suffix |
| Option 051 lease time | Inspect the scope's lease duration | When the address assignment expires |
| Option 054 server identifier | Supplied by the responding server | Helps identify whose offer won |

Use the following only on the new server. Check for overlapping address ranges or an existing service before creating anything. A **superscope** groups several logical IP networks on a shared physical segment.

```powershell
$scope = '10.10.10.0'
$before = @(Get-DhcpServerv4Scope -ErrorAction Stop)
if ($before.Count) { throw 'This example expects a fresh DHCP server. Inspect existing scopes.' }
Add-DhcpServerv4Scope -Name 'Lab clients' -StartRange 10.10.10.100 -EndRange 10.10.10.180 -SubnetMask 255.255.255.0 -State InActive -ErrorAction Stop
Set-DhcpServerv4OptionValue -ScopeId $scope -DnsServer 10.10.10.10 -DnsDomain lab.example -ErrorAction Stop
# Only if R1 exists, run this additional command.
# Set-DhcpServerv4OptionValue -ScopeId $scope -Router 10.10.10.1
Get-DhcpServerv4OptionValue
Get-DhcpServerv4OptionValue -ScopeId $scope
Get-DhcpServerv4Scope -ScopeId $scope
```

Review both server-wide and scope-specific values. On the network without R1, confirm no router setting is inherited. Keep every static machine outside this pool. CL01 can stay at `.90` until you switch it to automatic addressing.

When the bindings, authorisation and options agree, activate just this scope.

```powershell
Set-DhcpServerv4Scope -ScopeId 10.10.10.0 -State Active -ErrorAction Stop
Get-DhcpServerv4ScopeStatistics -ScopeId 10.10.10.0
Get-DhcpServerAuditLog
```

### 5.4 Match the client to the server

On CL01 use 3.4 to select automatic IPv4 and DNS. If the adapter is already automatic, request a renewal from its console. Use its actual name.

```powershell
ipconfig.exe /renew "Ethernet"
ipconfig.exe /all
Get-NetIPConfiguration -InterfaceAlias Ethernet
Get-DnsClientServerAddress -InterfaceAlias Ethernet -AddressFamily IPv4
```

A successful example with R1 might read as follows.

```text
DHCP Enabled        Yes
IPv4 Address        10.10.10.101
Subnet Mask         255.255.255.0
Default Gateway     10.10.10.1
DHCP Server         10.10.10.12
DNS Servers         10.10.10.10
```

Any free address in the intended range can be valid. The responding DHCP server and DNS server have different jobs. In this design they also have different addresses.

On DHCP01 compare the lease with the client. Then recheck domain discovery from CL01. An existing lease may produce a renewal record rather than a new allocation.

```powershell
Get-DhcpServerv4Lease -ScopeId 10.10.10.0 |
    Select-Object IPAddress, ClientId, HostName, AddressState, LeaseExpiryTime
Get-DhcpServerv4ScopeStatistics -ScopeId 10.10.10.0
Get-DhcpServerv4Reservation -ScopeId 10.10.10.0
Get-DhcpServerv4ExclusionRange -ScopeId 10.10.10.0
```

To keep one address for CL01, open **IPv4 → Lab clients → Address Leases**. Match its current address and client identifier. Right-click that entry and select **Add to Reservation**. Inspect the reservation list again. A client identifier need not equal the displayed MAC. Remove only the new reservation when the experiment ends.

### 5.5 Move one workstation behind a router

A broadcast usually stays on one local network. A **relay** forwards selected client requests to a server on another network. DHCP01 needs to know which network the request came from so it can choose the right scope.

Use this independent extension only after the first network works. A **VLAN** [virtual local area network] separates one group of switch ports from another. Two separate private switches also work. Connect R1 to both networks.

| Segment | R1 interface | Other devices | DHCP pool |
|---|---|---|---|
| Servers, VLAN 10 | `10.10.10.1/24` | DC01, DHCP01, FS01 | Keep the first exercise unchanged |
| Clients, VLAN 20 | `10.10.20.1/24` | CL02 only at first | `10.10.20.100–180` |

1. Confirm R1 routes between the two networks. Give DHCP01, DC01 and FS01 a valid return route through `10.10.10.1`.
2. On DHCP01 create a **different** inactive scope for `10.10.20.0/24`. Supply router `10.10.20.1`, DNS `10.10.10.10` and domain `lab.example`.
3. Configure the relay on R1's **client-facing** interface. On a Cisco IOS lab router the interface setting is `ip helper-address 10.10.10.12`. Review other forwarded UDP protocols on that image.
4. Activate the second scope. Connect CL02 and renew its lease. Verify that its address and gateway begin `10.10.20` while the DNS server stays `10.10.10.10`.
5. Look up DC01 and test a permitted connection. On DC01 use `Find-NetRoute -RemoteIPAddress 10.10.20.101` with the actual leased address.

```mermaid
sequenceDiagram
    participant C as CL02
    participant R as R1 relay
    participant H as DHCP01
    participant D as DC01
    C->>R: Local discovery on VLAN 20
    R->>H: Forward with client network information
    H-->>R: Offer from the client scope
    R-->>C: Deliver the offer locally
    C->>R: Select the offer
    R->>H: Relay the request
    H-->>R: Acknowledge settings
    R-->>C: Deliver the lease
    C->>D: Query DNS through R1
```

If CL02 receives a `10.10.10.x` lease, check switch membership, the relay address and other responders. If only DNS fails, check option 006 and the route to DC01. The [routed lab](../../labs/docs/labs-complete.md#part-2-kvm-and-gns3-enterprise-lab) supplies the second scope commands.

**Recovery.** Return CL02 to its original switch. Renew there. Deactivate the unused second scope and remove only the new helper from the test interface. Leave the original network available throughout recovery.

### 5.6 Plan for lease failures and clean up

**Failover** lets two DHCP servers cooperate for supported IPv4 scopes. Load balance shares client requests. Hot standby holds one partner ready. Lease state and configuration changes require different checks.

```powershell
Get-DhcpServerv4Failover
Get-DhcpServerv4ScopeStatistics
```

An empty failover list is expected in this single-server exercise. For a paired lab, compare both partners, their clocks and relationship state. After an option change, verify the direction of replication before copying settings. A replication action can overwrite the partner's changes. Never simulate failover with two unrelated overlapping pools.

DHCPv6 uses UDP 546 on the client and 547 on the server. Inspect router advertisements too. The DHCPv4 failover relationship does not cover IPv6 scopes.

**Undo the first lab.** If continuing to Part 6 keep the working role. Otherwise move test clients to a verified alternative before stopping the scope. On DHCP01 use `Set-DhcpServerv4Scope -ScopeId 10.10.10.0 -State InActive`. Existing clients can retain leases. Deactivation does not revoke them immediately.

For a disposable installation, save the lease evidence. Remove only the newly created scope from DHCP Manager after confirming no other users depend on it. If retiring this server, remove only its own new authorisation and role through the management consoles. Check `Get-DhcpServerInDC` and verify the client now receives the intended settings.

**Check yourself.** CL01 has a valid address. Must it be using your DNS service? No. Compare option 006 and the actual DNS settings on its interface.

**Microsoft reading** · [DHCP setup](https://learn.microsoft.com/en-us/windows-server/networking/technologies/dhcp/quickstart-install-configure-dhcp-server) · [Bindings](https://learn.microsoft.com/en-us/powershell/module/dhcpserver/get-dhcpserverv4binding) · [Reservations](https://learn.microsoft.com/en-us/powershell/module/dhcpserver/add-dhcpserverv4reservation) · [Client renewal](https://learn.microsoft.com/en-us/windows-server/administration/windows-commands/ipconfig) · [Failover](https://learn.microsoft.com/en-us/windows-server/networking/technologies/dhcp/dhcp-failover) · [Replication](https://learn.microsoft.com/en-us/windows-server/networking/technologies/dhcp/replicate-dhcp-failover) · [Client troubleshooting](https://learn.microsoft.com/en-us/troubleshoot/windows-server/networking/troubleshoot-problems-dhcp-client)

[Contents](#contents)

## Part 6 Domain access

An address gets a packet to the right computer, but identity decides who may open the file. This part explains how Windows checks time, joins a domain, and authenticates a user on a file server.

### 6.1 Check time before interpreting a sign-in

A clock error can break a time-sensitive sign-in. It can also make a server's reply appear earlier than a client's request. A time zone changes how a timestamp is displayed. It does not fix a clock running five minutes late.

**Windows Time** (`W32Time`) is the service that keeps Windows clocks aligned. Domain members normally follow the domain hierarchy [chain of trusted time sources]. The **PDC emulator** is the domain controller assigned certain coordination duties. The forest root PDC should have a reliable time source.

On CL01, FS01 and DC01 compare these values. Use an administrator console for the service checks.

```powershell
Get-Date
[DateTime]::UtcNow.ToString('o')
Get-TimeZone
Get-Service W32Time
w32tm.exe /query /source
w32tm.exe /query /status
w32tm.exe /query /configuration
```

On an AD administration computer with the Active Directory tools, identify the role holder. On CL01 compare the clock with DC01 using a few samples.

```powershell
# Directory administration computer
Get-ADDomain | Select-Object DNSRoot, PDCEmulator

# CL01
w32tm.exe /stripchart /computer:DC01.lab.example /samples:5 /dataonly
```

An **offset** is the measured difference between clocks. Record the source, last successful sync and five offsets. An unsynchronised source or `Local CMOS Clock` on a domain member warrants a check. On a VM also inspect the host's time provider.

Time service traffic usually uses UDP 123. The strip chart utility uses a different source-port behaviour from the built-in time client. A successful strip chart alone does not prove normal synchronisation.

#### Restore the domain time source on a test member

Use only a joined member with a known manual override. First save `w32tm /query /configuration` and the original source. If Group Policy [central computer settings] controls the service, change the appropriate test policy instead of fighting it locally.

```powershell
w32tm.exe /config /syncfromflags:domhier /update
w32tm.exe /resync /rediscover
w32tm.exe /query /source
w32tm.exe /query /status
```

The first command selects domain sources. The second asks Windows to discover and use them again. Check the actual source after the service settles. For rollback, reapply the saved policy or previous approved source configuration.

#### Set an upstream source for the forest root

Only on the verified **root PDC**, use approved reachable time sources. For this optional lab, the placeholders below stand for two real lab time servers. Do not use them literally. A disconnected lab without a reliable source cannot demonstrate upstream synchronisation.

```powershell
# Substitute your approved servers before applying on the root PDC.
w32tm.exe /config /manualpeerlist:"time1.lab.example,0x8 time2.lab.example,0x8" /syncfromflags:manual /update
w32tm.exe /resync /rediscover
w32tm.exe /query /peers
w32tm.exe /query /status
```

`0x8` requests client mode. Marking a source reliable is a separate decision. Verify the measured time before advertising it. Restore the earlier peer list and sync mode after a temporary test. Do not force a large clock jump across domain servers during an investigation.

### 6.2 Join one workstation and verify its identity

**Where to run it.** On CL01 use a Windows edition that supports joining an AD domain, such as Windows 11 Pro or Enterprise. Keep a working local administrator and console access.

Before joining, confirm the client has a unique final name, a correct lease or static address, internal DNS and accurate time. Query the domain service record in 4.5. Make sure the new computer account is permitted.

```powershell
Get-CimInstance Win32_ComputerSystem | Select-Object Name, Domain, PartOfDomain
Resolve-DnsName _ldap._tcp.dc._msdcs.lab.example -Type SRV
Test-NetConnection DC01.lab.example -Port 389
Test-NetConnection DC01.lab.example -Port 445
```

Use **System Properties → Computer Name → Change → Domain** or the following PowerShell alternative. Perform one join only. Enter the delegated join credentials in the prompt.

```powershell
$joinResult = Add-Computer -DomainName 'lab.example' -Credential (Get-Credential) -PassThru -ErrorAction Stop
$joinResult
```

If `HasSucceeded` is true, save work and restart from the console. On the joined member, use an elevated console for the secure channel check.

```powershell
Get-CimInstance Win32_ComputerSystem | Select-Object Name, Domain, PartOfDomain
Test-ComputerSecureChannel -Verbose
nltest.exe /dsgetsite
Get-NetConnectionProfile
```

The **secure channel** is a trust relationship between the member computer and its domain. Expect `PartOfDomain=True`, domain `lab.example` and a successful channel test. The member test is inappropriate for diagnosing a domain controller.

A failed join leaves evidence in `C:\Windows\debug\NetSetup.log`. Save the relevant time window and error before retrying. A pre-existing account with a different owner can block reuse even when networking works.

If retiring the practice member, confirm local login first. Use System Properties to return **that disposable member** to a workgroup with the required rights. Restart, test local login and review any remaining computer account with the lab administrator. Keep a working member for the remaining exercises.

### 6.3 Separate the computer's identity from Priya's

Windows uses the computer account for some operations before anyone signs in. Priya has a separate user account and group memberships. A background service can use yet another identity.

On DC01 follow [the directory exercise](../../active-directory/docs/active-directory-complete.md#3-organize-computers-and-users) to create `priya` and the two groups. On the member FS01 use [the Reports share exercise](../../storage/docs/storage-complete.md#5-publish-reports-after-the-domain-lab) to create the folder and a harmless test file. Verify that FS01 has registered `10.10.10.20` in DNS.

| Object | Role in this request |
|---|---|
| `CL01$` | Workstation account used for machine operations |
| `LAB\priya` | User opening the file |
| `GG_ReportReaders` | Global group containing the users who need to read reports |
| `DL_FS01_Reports_Read` | Domain-local group receiving the share and folder read permissions |
| `FS01$` | File server's computer account in the normal lab setup |

Put the global group inside the domain-local group. After changing memberships, use a fresh sign-in on CL01. Cached group information can otherwise make a correct configuration appear broken.

On CL01 sign in as Priya. Use her normal PowerShell window.

```powershell
whoami.exe /user
whoami.exe /groups
$env:LOGONSERVER
klist.exe
```

A **ticket** is a time-limited credential a service can check. Kerberos normally obtains a ticket for the requested service. **NTLM** is another Windows authentication protocol. A connection to an IP address or an unregistered alias can change the authentication path. Use the full DNS name first.

### 6.4 Follow the file request from both ends

Windows normally uses **Server Message Block** (SMB) for a UNC file path. A **dialect** is the protocol version the two ends agree to use. **Signing** checks whether a message changed. **Encryption** protects its contents from readers on the path.

```mermaid
sequenceDiagram
    participant C as CL01
    participant D as DC01
    participant F as FS01
    C->>D: Resolve FS01
    D-->>C: Return 10.10.10.20
    C->>F: Open TCP 445 and negotiate SMB
    F-->>C: Select supported settings
    C->>D: Request file service ticket if needed
    D-->>C: Return service ticket
    C->>F: Establish a user session
    C->>F: Connect to Reports and open sample.txt
    F-->>C: Return data or an access decision
```

This is a typical new Kerberos session. Existing connections, cached names and stored tickets can skip exchanges. **Authentication** checks who the user is. **Authorisation** checks whether that identity may perform the requested operation.

**Step 1.** On FS01 verify the service, listener and permissions.

```powershell
Get-Service LanmanServer
Get-NetTCPConnection -State Listen -LocalPort 445
Get-SmbShare -Name Reports
Get-SmbShareAccess -Name Reports
(Get-Acl 'C:\LabShares\Reports').Access
Get-SmbServerConfiguration |
    Select-Object EnableSMB1Protocol, EnableSMB2Protocol, RequireSecuritySignature, EncryptData
```

**Step 2.** On CL01 as Priya, test one layer at a time. Check the actual address chosen for the connection.

```powershell
Get-Service LanmanWorkstation
Resolve-DnsName FS01.lab.example -Type A
Test-NetConnection FS01.lab.example -Port 445 -InformationLevel Detailed
Get-Content '\\FS01.lab.example\Reports\sample.txt' -TotalCount 1 -ErrorAction Stop
Get-SmbConnection |
    Select-Object ServerName, ShareName, UserName, Dialect, Encrypted
klist.exe
```

**Step 3.** On FS01 compare the user session with the client address. An administrator can inspect active sessions.

```powershell
Get-SmbSession | Select-Object ClientComputerName, ClientUserName, NumOpens, Dialect
Get-SmbOpenFile | Select-Object ClientComputerName, ClientUserName, ShareRelativePath
```

A short read can end before you list open files. Keep the harmless file open during the check if necessary. A session may outlast the specific file operation.

| Evidence | What remains unproven |
|---|---|
| Correct DNS address | Can CL01 reach a listener? |
| `TcpTestSucceeded : True` | Did SMB negotiation and sign-in work? |
| Session under `LAB\priya` | Did the share and file grant the requested access? |
| File contents returned | Can Priya also write? This read-only exercise grants no such requirement |

The **share permission** applies to network access. **NTFS permissions** apply to the underlying files. Both must permit the requested access. A denial at the share can prevent a file-level event altogether.

A Kerberos ticket can contain `cifs/FS01.lab.example`. That is a service name. Use `Get-SmbConnection` for the negotiated SMB version. Keep SMB1 disabled. Review signing and encryption requirements at both ends before changing anything.

#### SMB relay: a reachable listener is not enough

An attacker may attempt to forward a live NTLM authentication exchange to another service that accepts it without required protections. This is different from recovering or reusing a password-derived hash. If the target requires SMB signing, an intermediary without the session key cannot establish a usable relayed SMB session to that target. TLS channel binding or other protocol-specific protections matter for other services. An NTLM logon by itself does not prove a relay occurred.

Read both endpoint policies in the approved lab:

```powershell
# On CL01
Get-SmbClientConfiguration | Select-Object RequireSecuritySignature
Get-SmbConnection | Format-List *
# On FS01
Get-SmbServerConfiguration | Select-Object RequireSecuritySignature,EncryptData
```

Check actual session properties available on the installed build, not only the configured default. Require appropriate signing and use Kerberos with the correct service name where supported. Reduce NTLM in stages, isolate administration networks, and correlate destination 4624, validating-authority 4776 where applicable, endpoint and network records. Test compatibility before changing enterprise policy. See [SMB signing](https://learn.microsoft.com/en-us/windows-server/storage/file-server/smb-signing-overview) and [authentication abuse](../../authentication/docs/authentication-complete.md#6-authentication-abuse-and-defensive-investigation).

**Other file paths.** A named pipe [communication endpoint with a name] can be used locally or through SMB. Creating one alone cannot establish remote access. WebDAV provides file operations over HTTP. SMB over QUIC can use UDP 443 on supported systems. Each has its own certificate, policy or transport requirements.

### 6.5 Map requests to the right destination

Use this table when reviewing a network path. A **source port** often changes on each new connection. The table gives common **destination** ports. Open only those needed by the intended role and source. A service can use a custom port.

| Client and service | Typical transport and destination | Next proof after a connection |
|---|---|---|
| DNS client to resolver | UDP and TCP 53, HTTPS 443 where encrypted DNS is configured | Returned name, address, record type and response code |
| DHCP client to server | IPv4 UDP 68 to 67, replies to 68. IPv6 UDP 546 to 547 | Intended lease, correct scope and options |
| Domain member to Kerberos service | TCP or UDP 88, password changes 464 | Matching ticket and actual service access |
| Directory client to LDAP | TCP 389, UDP 389 for discovery, TLS on 636 or StartTLS on 389 | Server identity and successful directory bind [application sign-in] |
| Global Catalog [forest-wide directory search] | TCP 3268 or protected TCP 3269 | Expected directory result |
| Windows Time | UDP 123 | Valid source and last successful synchronisation |
| File client to SMB | TCP 445, supported SMB over QUIC deployments use UDP 443 | Session identity, dialect and file result |
| Older NetBIOS services | UDP 137 and 138, TCP 139 | Identify any required older dependency before changing policy |
| Remote procedure call (RPC) | TCP 135, then a negotiated endpoint, commonly TCP 49152–65535 on modern Windows | Requested method succeeds over the selected second connection |
| AD administration tools | TCP 9389 for AD Web Services | Authorised directory command succeeds |
| Windows Remote Management (WinRM) | TCP 5985 or TLS-protected 5986 | Correct identity, endpoint permission and operation |
| Secure Shell (SSH) | TCP 22 by default | Host identity and authorised session |
| Remote Desktop (RDP) | TCP 3389 and possible UDP 3389 | Login rights and session start |
| Remote Desktop Gateway | TCP 443, optional UDP 3391, then a separate path to the desktop | Gateway policy and destination login |
| Web client to origin or proxy | HTTP TCP 80, HTTPS TCP 443, HTTP/3 UDP 443, proxy settings vary | Certificate, response code and intended application |
| Access device to RADIUS [central access decisions] | Usually UDP 1812 authentication and 1813 accounting | Matched device, policy and reason code |
| Endpoint to access switch | 802.1X uses local link frames before normal IP access | Successful network authentication and VLAN choice |
| VPN client to gateway | SSTP TCP 443 or IKEv2 UDP 500 and 4500, ESP IP protocol 50 where applicable | Active tunnel, assigned route, DNS and internal service |
| Network monitoring station | SNMP queries usually UDP 161, notifications to UDP 162 | Correct device, access settings and expected measurement |

**RPC example.** Port 135 is a directory of RPC endpoints. The client asks which port hosts a particular service. The answer can point to another port. A working connection to 135 alone cannot prove AD replication or a remote WMI request succeeded.

Dynamic server ports and temporary client source ports can have the same numeric range. Identify direction and role from the full connection. Never translate this reference table into a universal firewall allow rule.

**Check yourself.** Priya sees a network login on FS01. Does that prove a successful read? No. The share and the file must also allow that access.

**Microsoft reading** · [Time service settings](https://learn.microsoft.com/en-us/windows-server/networking/windows-time-service/windows-time-service-tools-and-settings) · [Time hierarchy](https://learn.microsoft.com/en-us/troubleshoot/windows-server/active-directory/configure-authoritative-time-server) · [Member trust check](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.management/test-computersecurechannel) · [SMB sessions](https://learn.microsoft.com/en-us/powershell/module/smbshare/get-smbconnection) · [File connection failures](https://learn.microsoft.com/en-us/troubleshoot/windows-server/networking/negotiate-session-setup-tree-connect-fails) · [SMB features](https://learn.microsoft.com/en-us/windows-server/storage/file-server/smb-feature-descriptions) · [Service ports](https://learn.microsoft.com/en-us/support/windows-server/networking/service-overview-and-network-port-requirements) · [Domain paths](https://learn.microsoft.com/en-us/troubleshoot/windows-server/identity/config-firewall-for-ad-domains-and-trusts) · [Desktop gateway](https://learn.microsoft.com/en-us/troubleshoot/windows-server/remote/ports-used-by-rds)

[Contents](#contents)

## Part 7 Traffic controls

For WFP layers, rule stores, forwarding and a scoped rule test, read [09.04](firewall-vpn-routing.md).

Identity and addressing are not enough. Windows Firewall and other policy layers can allow or block traffic. This part explains how to find which rule applied and how to test a narrow rule.

### 7.1 Find the profile Windows actually applied

A **firewall** evaluates network traffic against rules. **Inbound** means arriving at the computer you are inspecting. The same connection is outbound on the other computer. A **profile** is a group of settings Windows applies according to the network it detects.

| Network category | Typical use | Check first |
|---|---|---|
| DomainAuthenticated | A joined computer verified its domain on this network | DNS, DC discovery, directory connection and trust |
| Private | A network the administrator or user trusts for intended local services | Whether this network is actually trusted |
| Public | An untrusted or unidentified connection | What access should be available on that connection? |

On FS01 check the interface and the effective firewall policy [settings Windows currently enforces].

```powershell
Get-NetConnectionProfile | Select-Object InterfaceAlias, InterfaceIndex, NetworkCategory, IPv4Connectivity
Get-NetFirewallProfile -PolicyStore ActiveStore |
    Select-Object Name, Enabled, DefaultInboundAction, DefaultOutboundAction, AllowLocalFirewallRules
Get-Service BFE,MpsSvc,NlaSvc,netprofm
```

The firewall calls the domain profile `Domain`. The network category reports `DomainAuthenticated`. **BFE** is the Base Filtering Engine. **MpsSvc** is the Windows Firewall service. Other programs can use the filtering platform too.

Older Windows versions use Network Location Awareness for domain detection. Starting with Windows 11, Network List Manager handles domain profile detection in the system context. The signed-in user's successful browser session is a different test.

If a member reports Public unexpectedly, repeat the SRV query, `nltest.exe /dsgetdc:lab.example` and a TCP 389 test. Inspect **Microsoft → Windows → NetworkProfile → Operational** around the connection time. Check the actual directory exchange and member trust before editing rules. Do not force a private category to imitate domain detection.

### 7.2 Read the entire rule

The [netsh advanced firewall lesson](../../tools/docs/netsh.md#5-windows-firewall-profiles-policy-rules-and-evidence) explains native rule parameters, policy stores, a scoped block lab and corresponding log settings.

Run `wf.msc` to open Windows Defender Firewall with Advanced Security. Inspect **Inbound Rules**, **Outbound Rules**, **Connection Security Rules** and **Monitoring**. A rule can be enabled in one store yet absent from the effective policy.

Check one existing service without changing it. The first command finds effective inbound TCP rules explicitly selecting local port 445. A broader rule can also apply.

```powershell
$rules = Get-NetFirewallRule -PolicyStore ActiveStore -Direction Inbound -Enabled True
$selected = $rules | Get-NetFirewallPortFilter |
    Where-Object { $_.Protocol -eq 'TCP' -and $_.LocalPort -contains '445' } |
    Get-NetFirewallRule
$selected | Select-Object Name, DisplayName, Profile, Action, PolicyStoreSourceType
$selected | Get-NetFirewallAddressFilter | Select-Object LocalAddress, RemoteAddress
$selected | Get-NetFirewallApplicationFilter | Select-Object Program
$selected | Get-NetFirewallServiceFilter | Select-Object Service
```

Compare protocol, local and remote addresses, port, profile, application and service. A named group can contain several independent rules. For ordinary Windows firewall conflicts, an explicit block normally wins over an allow. A local rule may be ignored when central policy disallows merging.

**IPsec** [IP security] can also require a trusted peer. Check `Get-NetIPsecMainModeSA` and `Get-NetIPsecQuickModeSA` for negotiated security associations [agreed protection settings] if a connection security rule applies. Empty results can be normal on an unprotected lab path.

### 7.3 Prepare two separate kinds of logging

Use the FS01 lab console as an administrator. Do this **before** generating test traffic. Use a short window. Successful connection auditing can create many events.

| Evidence you need | Setting that produces it | Location |
|---|---|---|
| Text lines for connections and dropped packets | Logging on the active firewall profile | Path shown by `Get-NetFirewallProfile` |
| Application, direction, address, port and filtering decision | Advanced Audit Policy → Object Access → Filtering Platform Connection | Security 5156 allowed, 5157 blocked |
| A dropped packet at a filtering layer | Filtering Platform Packet Drop, Failure | Security 5152 |
| Local firewall rule changes | MPSSVC Rule-Level Policy Change, Success | Security 4946 added, 4947 changed, 4948 removed |

The text log and Security log use different switches. A single connection can produce multiple records. A missing event cannot determine a decision by itself.

#### Enable profile logging briefly

Record both the local settings and the effective settings. This exercise assumes FS01 is on the Domain profile and the local settings are under your control. Skip local changes on a centrally managed profile.

```powershell
$beforeFW = Get-NetFirewallProfile -Name Domain -PolicyStore PersistentStore -ErrorAction Stop
$beforeFW | Select-Object Name, LogAllowed, LogBlocked, LogFileName, LogMaxSizeKilobytes
Get-NetFirewallProfile -Name Domain -PolicyStore ActiveStore |
    Select-Object Name, LogAllowed, LogBlocked, LogFileName, LogMaxSizeKilobytes
$save = Join-Path $env:LOCALAPPDATA ('Firewall-' + [guid]::NewGuid().ToString('N') + '.xml')
$beforeFW | Export-Clixml -LiteralPath $save -NoClobber
$save
```

Keep this window open and retain the printed file path. In `wf.msc` select the top node, open **Properties → Domain Profile → Logging → Customize** and enable dropped packets and successful connections. Alternatively run these commands.

```powershell
Set-NetFirewallProfile -Name Domain -PolicyStore PersistentStore -LogAllowed True -LogBlocked True -ErrorAction Stop
$effective = Get-NetFirewallProfile -Name Domain -PolicyStore ActiveStore
$effective | Select-Object LogAllowed, LogBlocked, LogFileName
$logPath = [Environment]::ExpandEnvironmentVariables($effective.LogFileName)
$logPath
```

The default is commonly `%SystemRoot%\System32\LogFiles\Firewall\pfirewall.log`. Use the returned path. If a custom folder is used, the service needs write access. A file may appear only after a matching event.

#### Enable Security events briefly

**Audit policy** tells Windows which security actions should generate records. A **subcategory** selects a specific kind of action. On an English-language test machine inspect the following. On another language use `auditpol.exe /list /subcategory:*` to find the installed names.

```powershell
auditpol.exe /get /subcategory:"Filtering Platform Connection"
auditpol.exe /get /subcategory:"Filtering Platform Packet Drop"
auditpol.exe /get /subcategory:"MPSSVC Rule-Level Policy Change"
```

Record each success and failure setting. For this short example use an unmanaged disposable member where **all three started at No Auditing**. If a setting was already enabled, preserve it and use the [audit backup and restore instructions](../../logging/docs/logging.md#32-save-settings-before-a-change).

```powershell
auditpol.exe /set /subcategory:"Filtering Platform Connection" /success:enable /failure:enable
auditpol.exe /set /subcategory:"Filtering Platform Packet Drop" /failure:enable
auditpol.exe /set /subcategory:"MPSSVC Rule-Level Policy Change" /success:enable
auditpol.exe /get /category:"Object Access"
auditpol.exe /get /subcategory:"MPSSVC Rule-Level Policy Change"
$startTest = Get-Date
```

For central management use Group Policy Management on a test organisational unit [directory container holding the lab computers]. Under **Computer Configuration → Policies → Windows Settings → Security Settings → Advanced Audit Policy Configuration → Audit Policies**, use **Object Access** for the filtering entries and **Policy Change** for rule changes.

Firewall rules and profile logging live separately under **Windows Defender Firewall with Advanced Security** in Security Settings. Limit the policy to the lab machines. Check `gpresult.exe /scope computer /r` and repeat the effective queries after refresh. Restore the original policy at its source.

### 7.4 Prove a block and an allow without disabling the firewall

Use the isolated FS01 and CL01 consoles. The server listens only on its lab address for the duration of this exercise. The client makes a TCP connection only. No files, credentials or administrative services are exposed.

**Step 1.** On CL01 identify its actual IPv4 address. In the example it is `10.10.10.101`. On FS01 verify the Domain profile, check that TCP 41808 is unused and keep the logging window from 7.3 open.

```powershell
Get-NetIPAddress -IPAddress 10.10.10.20
Get-NetConnectionProfile
Get-NetTCPConnection -State Listen | Where-Object LocalPort -eq 41808
```

Stop if the address is wrong or the port has a listener. Use the real client address in the next block. Prepare the client command first.

**Step 2.** On CL01 have this command ready. Run it once at each server prompt. Wait for completion before continuing on FS01.

```powershell
Test-NetConnection 10.10.10.20 -Port 41808 -InformationLevel Detailed
```

**Step 3.** On FS01 run this block as administrator. The first test uses a block rule. The second uses a narrowly scoped allow. Each rule has a unique name. Press Enter at each prompt only after recording the client result.

```powershell
$clientIP = '10.10.10.101'
$serverIP = '10.10.10.20'
$port = 41808
$intf = (Get-NetIPAddress -IPAddress $serverIP -ErrorAction Stop).InterfaceIndex
$labProfile = Get-NetConnectionProfile -InterfaceIndex $intf -ErrorAction Stop
if ($labProfile.NetworkCategory -ne 'DomainAuthenticated') { throw 'Check the server domain profile.' }
$tag = 'NetworkBook-' + [guid]::NewGuid().ToString('N')
$tag
$listener = [Net.Sockets.TcpListener]::new([ipaddress]$serverIP, $port)
$startTest = Get-Date
try {
    $listener.Start(3)
    foreach ($decision in @('Block','Allow')) {
        $name = "$tag-$decision"
        $rule = @{
            Name = $name
            DisplayName = $name
            Direction = 'Inbound'
            Profile = 'Domain'
            Action = $decision
            Protocol = 'TCP'
            LocalPort = $port
            LocalAddress = $serverIP
            RemoteAddress = $clientIP
        }
        New-NetFirewallRule @rule -ErrorAction Stop | Out-Null
        try {
            Get-NetFirewallRule -Name $name -PolicyStore ActiveStore -ErrorAction Stop |
                Select-Object Name, Action, Enabled, Profile | Out-Host
            Read-Host "$decision active. Test once from CL01, then press Enter here"
        } finally {
            Remove-NetFirewallRule -Name $name -ErrorAction Stop
        }
    }
} finally {
    $listener.Stop()
}
```

| Test | Expected client result | If it differs |
|---|---|---|
| Block | `TcpTestSucceeded : False` | Check client source, active profile, effective rule and actual target |
| Allow | `TcpTestSucceeded : True` | Look for another block, a policy preventing local rules, missing return route or a stopped listener |
| After cleanup | No test listener remains | Inspect the owning PID and saved rule tag |

This listener accepts transport handshakes [opening exchanges] in the Windows network stack. It serves no content. Part 1 showed how to prove a real reply.

### 7.5 Read the decision and undo logging

On FS01 in the same console, use the recorded start time. Select named XML fields [fields stored with the event] so language changes do not break a text search.

```powershell
$where = @{LogName='Security'; Id=5152,5156,5157; StartTime=$startTest}
Get-WinEvent -FilterHashtable $where | ForEach-Object {
    $row = @{}
    ([xml]$_.ToXml()).Event.EventData.Data | ForEach-Object {
        $row[$_.Name] = $_.'#text'
    }
    if ($row.DestPort -eq '41808' -and $row.SourceAddress -eq $clientIP) {
        [pscustomobject]@{
            Time=$_.TimeCreated; Id=$_.Id; Source=$row.SourceAddress
            Destination=$row.DestAddress; Port=$row.DestPort
            Protocol=$row.Protocol; Application=$row.Application
        }
    }
}
Get-WinEvent -FilterHashtable @{LogName='Security';Id=4946,4947,4948;StartTime=$startTest} |
    Where-Object Message -like "*$tag*" | Select-Object TimeCreated, Id, Message
if (Test-Path $logPath) { Get-Content -LiteralPath $logPath -Tail 100 | Select-String '41808' }
```

In a typical decision record `Protocol=6` means TCP. Compare addresses, direction and time. A blocked attempt can produce filtering events at different layers. Expect a relevant decision where audited. Do not demand both 5152 and 5157 for every attempt. Read the text log's `#Fields` line before assigning column names.

If the shell closed during the test, use the printed rule tag to inspect the two exact names. Remove only any remaining rules created by this exercise. Avoid wildcard deletion.

```powershell
Get-NetFirewallRule | Where-Object { $_.Name -in @("$tag-Allow","$tag-Block") }
Get-NetTCPConnection -State Listen | Where-Object LocalPort -eq 41808
$oldFW = Import-Clixml -LiteralPath $save
Set-NetFirewallProfile -Name Domain -PolicyStore PersistentStore -LogAllowed ([string]$oldFW.LogAllowed) -LogBlocked ([string]$oldFW.LogBlocked) -ErrorAction Stop
Get-NetFirewallProfile -Name Domain -PolicyStore ActiveStore |
    Select-Object LogAllowed, LogBlocked, LogFileName
```

Only for the three subcategories confirmed initially off, undo the changes below. Compare with the saved values. Leave pre-existing and centrally managed audit settings intact.

```powershell
auditpol.exe /set /subcategory:"Filtering Platform Connection" /success:disable /failure:disable
auditpol.exe /set /subcategory:"Filtering Platform Packet Drop" /failure:disable
auditpol.exe /set /subcategory:"MPSSVC Rule-Level Policy Change" /success:disable
auditpol.exe /get /subcategory:"Filtering Platform Connection"
auditpol.exe /get /subcategory:"Filtering Platform Packet Drop"
auditpol.exe /get /subcategory:"MPSSVC Rule-Level Policy Change"
```

**Check yourself.** A client reached TCP 445 but could not open Reports. Would a broader inbound rule grant access to the folder? No. Check which user established the SMB session and which permission check refused the operation.

**Microsoft reading** · [Domain profile detection](https://learn.microsoft.com/en-us/troubleshoot/windows-client/networking/domain-joined-machines-cannot-detect-domain-profile) · [Rule priority](https://learn.microsoft.com/windows/security/operating-system-security/network-security/windows-firewall/rules) · [Policy configuration](https://learn.microsoft.com/en-us/windows/security/operating-system-security/network-security/windows-firewall/configure) · [New firewall rule](https://learn.microsoft.com/en-us/powershell/module/netsecurity/new-netfirewallrule) · [Profile logging](https://learn.microsoft.com/en-us/windows/security/operating-system-security/network-security/windows-firewall/configure-logging) · [Connection auditing](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/audit-filtering-platform-connection) · [Blocked packets](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/event-5152) · [Audit settings](https://learn.microsoft.com/en-us/windows-server/administration/windows-commands/auditpol-set) · [Policy change events](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/audit-mpssvc-rule-level-policy-change) · [Profile settings](https://learn.microsoft.com/en-us/powershell/module/netsecurity/set-netfirewallprofile)

[Contents](#contents)

## Part 8 Other paths

Wired Ethernet and domain authentication cover the common case, but Wi-Fi, web traffic, remote management and virtual connections follow different rules. This part compares them and shows where their evidence appears.

### 8.1 Diagnose Wi-Fi before changing IP settings

Read [netsh Wi-Fi architecture and profile lifecycle](../../tools/docs/netsh.md#4-wi-fi-from-the-radio-to-the-saved-profile) for SSID/BSSID, WLAN AutoConfig, profile details, authorized inspection of a single lab profile key, import/export and connection settings.

A wireless network has an **SSID** [name the user selects]. A **BSSID** identifies a specific access point's wireless network instance. **Association** connects the radio to an access point. A separate authentication exchange may then decide whether the user or device is admitted.

On a Windows 11 Wi-Fi client, inspect the current connection. Some wireless information requires permission to access location information. Follow local policy. The server VMs in the main lab do not need wireless hardware.

```powershell
netsh.exe wlan show interfaces
netsh.exe wlan show drivers
Get-NetAdapter -Physical | Select-Object Name, InterfaceDescription, Status, LinkSpeed
Get-WinEvent -LogName 'Microsoft-Windows-WLAN-AutoConfig/Operational' -MaxEvents 12 |
    Select-Object TimeCreated, Id, LevelDisplayName, Message
```

On an authorised workstation, `netsh.exe wlan show wlanreport` generates a local HTML report. Use the location printed by the command. The report can identify networks, adapters and users. Keep it private.

| Symptom | First place to look |
|---|---|
| Network missing | Radio state, supported bands, driver and access point availability |
| Association succeeds, enterprise sign-in fails | WLAN-AutoConfig, certificate chain, identity and access server decision |
| Connected with a `169.254` address | VLAN assignment, DHCP and relay path |
| Lease works but names fail | Actual DNS addresses and suffix policy |
| Breaks when moving between rooms | Compare BSSID, timestamps, signal and the network assigned by each access point |

### 8.2 Follow an enterprise access decision

**802.1X** controls access at a switch or wireless access point. It can involve a machine identity before user sign-in. **NPS** [Network Policy Server] can make the access decision using RADIUS.

```mermaid
sequenceDiagram
    participant C as Windows client
    participant A as Access device
    participant N as NPS
    participant D as Directory
    C->>A: Present network identity
    A->>N: RADIUS access request
    N->>D: Check relevant account or groups
    D-->>N: Directory result
    N-->>A: Accept or reject with policy result
    A-->>C: Permit or restrict network access
```

The **RADIUS client** registered in NPS is usually the access device or VPN gateway. The Windows laptop is the endpoint seeking access. Those two IP addresses answer different questions.

For a private lab with an existing access point supporting enterprise authentication, configure the NPS role on a dedicated member server. Use the following order.

1. Install **Network Policy and Access Services → Network Policy Server**. Open `nps.msc`. Register NPS in Active Directory when the design requires reading account properties.
2. Under **RADIUS Clients and Servers**, add the lab access device using its actual request source address. Configure the same unique shared secret privately on both ends.
3. Use a connection request policy to decide whether this server handles the request. Use a network policy to match the lab group and access type. Check processing order.
4. For EAP-TLS [certificate-based network authentication], use certificates trusted by both sides. Configure the correct server names and issuing authorities in the client profile. Verify validity, intended use and revocation access.
5. Configure the lab device to use NPS for authentication and, if required, accounting. Keep the management connection available. Pilot one endpoint before changing any shared access network.

On NPS record the current audit setting and enable a short diagnostic window if necessary.

```powershell
auditpol.exe /get /subcategory:"Network Policy Server"
auditpol.exe /set /subcategory:"Network Policy Server" /success:enable /failure:enable
$startNps = Get-Date
```

Reconnect the approved test client once. Then on NPS inspect these events.

```powershell
Get-WinEvent -FilterHashtable @{LogName='Security'; Id=6272,6273,6274; StartTime=$startNps} |
    Select-Object TimeCreated, Id, Message
```

Look for 6272 granted, 6273 denied or 6274 discarded. Match the RADIUS client, account, policy and reason code. A grant can still land the endpoint in the wrong VLAN. On wired Windows clients check `Microsoft-Windows-Wired-AutoConfig/Operational`.

Restore the earlier audit state. For example, if both were previously disabled, run `auditpol.exe /set /subcategory:"Network Policy Server" /success:disable /failure:disable`. Restore the prior access profile before removing any temporary NPS policy or test client. See [NPS accounting](../../logging/docs/logging.md#612-nps-radius-and-vpn-accounting) for session files.

### 8.3 Compare a browser with a background service

See [netsh WinHTTP, HTTP.sys and Winsock](../../tools/docs/netsh.md#6-proxy-httpsys-and-winsock-three-different-layers) for the three distinct configuration layers.

A **proxy** accepts an application request and makes another request on its behalf. Windows programs can use different proxy settings. A signed-in user's browser can work while a service running as LocalSystem fails.

| Component | Where to check |
|---|---|
| User proxy configuration | Settings → Network & Internet → Proxy and Internet Options |
| WinHTTP [Windows HTTP interface often used by services] | `netsh.exe winhttp show proxy` and the application's documentation |
| WinINet [Windows internet interface for user applications] | User internet settings and application choices |
| Automatic proxy selection | WPAD [proxy discovery] and PAC [script choosing a proxy for a URL] |
| Application-specific proxy | Service settings, approved environment configuration and logs |

On the failing computer start by recording the service identity. Replace the sample service only with one you administer.

```powershell
Get-CimInstance Win32_Service -Filter "Name='wuauserv'" |
    Select-Object Name, State, StartName
netsh.exe winhttp show proxy
Get-ItemProperty 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Internet Settings' |
    Select-Object ProxyEnable, ProxyServer, AutoConfigURL
```

`HKCU` refers to the account running PowerShell. These values cannot represent every service identity. A service can implement automatic discovery or its own configuration even when WinHTTP displays direct access.

**Controlled comparison.** Use one approved lab web address and the same time window. Compare the browser result, application log, proxy record and destination web log. A response of 407 points to proxy authentication. A 401 usually requests authentication at the target. A 403 indicates an application or intermediary refused access. Record which device actually supplied the response.

Before changing a user proxy, record its mode, server, port, automatic script and exclusions. Use **Settings → Network & Internet → Proxy** on the disposable client. Enter only the assigned lab proxy. Test the intended internal exception and proxied destination. Restore the prior settings. Never copy user settings into system-wide WinHTTP merely because the browser works.

### 8.4 Separate certificate failures from network failures

**TLS** [Transport Layer Security] allows a service to prove its identity and protects data in transit. A **certificate** links a name to a public key and a trusted issuer. A TCP connection can succeed before a certificate check fails.

For a lab HTTPS service, substitute its real certificate name. ADFS01 is optional and requires the [AD FS exercise](../../ad-fs/docs/ad-fs-complete.md).

```powershell
$serviceName = 'fs.lab.example'
Resolve-DnsName $serviceName
Test-NetConnection $serviceName -Port 443
Get-WinEvent -FilterHashtable @{
    LogName='System'
    ProviderName='Schannel'
    StartTime=(Get-Date).AddMinutes(-15)
} | Select-Object TimeCreated, Id, LevelDisplayName, Message
```

**Schannel** is a Windows TLS provider. Check the name requested, certificate names, expiry, issuer chain, clock and access to revocation information. Compare `certmgr.msc` for the current user with `certlm.msc` for the computer. Applications can also carry their own trust settings.

For temporary detail on a disposable machine, inspect this registry setting [a named value in Windows' configuration database] before changing it.

```powershell
$key = 'HKLM:\SYSTEM\CurrentControlSet\Control\SecurityProviders\SCHANNEL'
Get-ItemProperty -Path $key | Select-Object EventLogging
(Get-Item -Path $key).GetValueNames() -contains 'EventLogging'
```

Record whether `EventLogging` existed and its original DWORD [32-bit number]. The flags are 1 for errors, 2 for warnings and 4 for informational and successful events. A value of 3 combines errors and warnings. Changing logging requires a restart.

If a restart is approved, use Registry Editor at that path. Set the DWORD to your selected value. Restart, reproduce one request and inspect System again. Restore the saved value or remove only the value newly created for the test. Restart again. Keep certificate checks and protocol protections in place.

### 8.5 Compare the path before and after VPN login

A **tunnel** carries traffic across another connection. The **outer path** connects the endpoint to the gateway. The **inner path** carries traffic to private services. A **split tunnel** routes selected networks into the VPN. A full tunnel usually sends general traffic there too.

An existing VPN gateway, certificate trust and approved client profile are prerequisites. Installing a client profile cannot create a reachable server. Windows Server's **Routing and Remote Access Service** (RRAS) can provide a gateway. NPS can decide who may connect.

On CL01 inspect the current state before connecting.

```powershell
Get-VpnConnection
Get-VpnConnection -AllUserConnection
Get-DnsClientNrptPolicy -Effective
Get-DnsClientServerAddress
Get-NetRoute -AddressFamily IPv4 | Select-Object DestinationPrefix, NextHop, InterfaceAlias, RouteMetric
```

**Create an optional test profile.** Under **Settings → Network & Internet → VPN → Add VPN**, choose Windows built-in. Use a unique name, the gateway's real DNS name, the protocol supported by the lab and the assigned authentication method. IKEv2 [IPsec tunnel negotiation] requires matching gateway settings. SSTP [tunnelling over TLS] also needs a trusted server certificate. Avoid storing shared credentials.

For an existing per-user split profile called `Book-VPN`, use the following only when the administrator has assigned the remote `10.10.10.0/24` prefix. Your local network must differ. Check for an existing matching route first.

```powershell
$vpn = Get-VpnConnection -Name 'Book-VPN' -ErrorAction Stop
$vpn | Select-Object Name, ServerAddress, TunnelType, SplitTunneling, ConnectionStatus
$vpn.Routes
```

If the prefix is missing and the split design requires it, disconnect the test profile and add one route. Reconnect in Settings. Managed profiles may require their administrator to make the change.

```powershell
Add-VpnConnectionRoute -ConnectionName 'Book-VPN' -DestinationPrefix '10.10.10.0/24' -PassThru -ErrorAction Stop
```

Repeat the initial inspection. Compare `Find-NetRoute -RemoteIPAddress 10.10.10.20`, `Resolve-DnsName FS01.lab.example` and `Test-NetConnection FS01.lab.example -Port 445`. Only try the share if the VPN permits it. Inspect Application events from `RasClient` and NPS decisions around connection time.

| Observation | Next action |
|---|---|
| No tunnel | Check external gateway name, transport, certificate and login policy |
| Connected with wrong path | Compare selected route, overlapping local prefixes and VPN routes |
| Internal IP works but names fail | Compare DNS servers, NRPT, suffix and route to DNS |
| Only large transfers stall | Compare tunnel packet size, repeated transmissions and path feedback |
| Works for one user only | Compare per-user and all-user profiles, group policy and certificate stores |

Disconnect, remove only the test route with `Remove-VpnConnectionRoute -ConnectionName 'Book-VPN' -DestinationPrefix '10.10.10.0/24' -Confirm` and remove the temporary profile in Settings if you created it. Check that routes and DNS settings have returned to their original state.

### 8.6 Test management protocols separately

**WMI** [Windows Management Instrumentation] supplies management information. **CIM** [Common Information Model] describes management data. A remote request can use WinRM or, with the corresponding session option, DCOM [Windows remote object communication using RPC].

On CL01, use an authorised management account and the lab server's full name. Run only the checks for enabled services. Avoid opening new ports merely to satisfy a checklist.

```powershell
Test-NetConnection FS01.lab.example -Port 5985
Test-WSMan -ComputerName FS01.lab.example
$session = New-CimSession -ComputerName FS01.lab.example -ErrorAction Stop
try {
    Get-CimInstance -CimSession $session -ClassName Win32_OperatingSystem |
        Select-Object Caption, Version
} finally {
    Remove-CimSession -CimSession $session
}
```

The first test checks TCP. The second asks the management listener to identify itself. The actual query checks authentication and permission for the target data. A denial on the last step may be a permission problem. For a TLS-only listener use the deployed HTTPS port and matching client configuration.

On FS01 inspect `Get-Service WinRM,Winmgmt,TermService` and `winrm.exe enumerate winrm/config/listener`. Remote Desktop can have its own gateway, network-level authentication and logon rights. An open 3389 does not prove desktop access. The [remote management chapter](../../remote-management/docs/remote-management.md) gives the role-specific steps for WMI, WinRM, RDP and SSH.

### 8.7 Build an optional private network with outbound translation

**NAT** [network address translation] lets a router replace an inside address with another address for part of the trip. Hyper-V can use an **internal** switch and Windows NAT for outbound access. This is an independent exercise on a spare host. Leave the domain switch isolated.

Before changing the host, inspect `Get-NetNat`, `Get-VMSwitch`, `Get-NetIPAddress` and `Get-NetRoute`. Check VPN and container networks too. Windows NAT has a single internal NAT network limitation. If you already use one, keep it intact and skip creation. Never delete other networks to make this example work.

Assume `172.28.77.0/24` does not overlap any current network. Use an administrator console on the Hyper-V host.

```powershell
if (@(Get-NetNat -ErrorAction Stop).Count) { throw 'Keep the existing NAT design.' }
if ((Get-VMSwitch -ErrorAction Stop).Name -contains 'Book-NAT') { throw 'Switch name already exists.' }
New-VMSwitch -Name 'Book-NAT' -SwitchType Internal -ErrorAction Stop
$inside = Get-NetAdapter -Name 'vEthernet (Book-NAT)' -ErrorAction Stop
New-NetIPAddress -InterfaceIndex $inside.ifIndex -IPAddress 172.28.77.1 -PrefixLength 24 -ErrorAction Stop
New-NetNat -Name 'Book-NAT' -InternalIPInterfaceAddressPrefix '172.28.77.0/24' -ErrorAction Stop
Get-NetNat -Name 'Book-NAT'
```

Attach only a spare VM. Set its address to `172.28.77.10/24`, gateway `172.28.77.1` and a reachable approved resolver. Windows NAT by itself does not assign guest addresses. Test one approved destination and inspect `Get-NetNatSession` on the host during the transfer.

For cleanup disconnect the spare guest first. Restore its old switch and IP settings. Verify the object names and current host adapter index. Remove only the objects this test created. After partial failure, skip objects that were never created.

```powershell
Remove-NetNat -Name 'Book-NAT' -Confirm
Get-NetIPAddress -InterfaceAlias 'vEthernet (Book-NAT)' -IPAddress 172.28.77.1 |
    Remove-NetIPAddress -Confirm
Remove-VMSwitch -Name 'Book-NAT' -Confirm
```

A VM connected to a VLAN-aware switch can also have a VLAN selected at its virtual port. Inspect `Get-VMNetworkAdapterVlan -VMName CL02`. In the matching routed design use **VM Settings → Network Adapter → VLAN ID** and enter 20 only when the switch and router carry VLAN 20. Restore the original value after the exercise. Two independent private switches need no additional tag for separation.

### 8.8 Measure slow transfers before tuning

A file copy involves both storage and networking. A network link reporting 1 Gbit/s has a theoretical line rate of 125 MB/s before overhead. A slow disk, busy virtual host or application limit can reduce throughput.

On the transferring Windows machine use Resource Monitor's **Disk** and **Network** tabs together. Then compare counters over a known time interval on the active interface.

```powershell
$name = 'Ethernet'
$before = Get-NetAdapterStatistics -Name $name -ErrorAction Stop
$watch = [Diagnostics.Stopwatch]::StartNew()
Start-Sleep -Seconds 10
$after = Get-NetAdapterStatistics -Name $name -ErrorAction Stop
$watch.Stop()
$delta = [decimal]$after.ReceivedBytes - [decimal]$before.ReceivedBytes
if ($delta -lt 0) { throw 'Counter reset. Repeat on a stable interface.' }
[math]::Round(($delta * 8) / $watch.Elapsed.TotalSeconds / 1000000, 2)
```

The result is average incoming megabits per second for **all traffic on the adapter**. A rise of 125 million bytes over exactly ten seconds gives 100 Mbit/s. Measure the sending direction separately using `SentBytes`.

**RSS** [Receive Side Scaling] distributes receive processing across processors. **Offload** moves some work from the processor to the adapter. Inspect `Get-NetAdapterRss` and `Get-NetAdapterAdvancedProperty` on supported adapters. A capture taken before hardware checksum processing can report misleading errors. Compare another observation point before changing driver settings. Retest the same workload after each controlled change.

**Check yourself.** A VPN login worked. Can the private name still fail? Yes. Check the resolver selected for that suffix and the route to the resolver.

**Microsoft reading** · [Wi-Fi commands](https://learn.microsoft.com/en-us/windows-server/administration/windows-commands/netsh-wlan) · [NPS troubleshooting](https://learn.microsoft.com/en-us/troubleshoot/windows-server/networking/troubleshoot-network-policy-server) · [WinHTTP](https://learn.microsoft.com/en-us/windows-server/administration/windows-commands/netsh-winhttp) · [Schannel logging](https://learn.microsoft.com/en-us/troubleshoot/developer/webapps/iis/health-diagnostic-performance/enable-schannel-event-logging) · [VPN name policy](https://learn.microsoft.com/en-us/windows/security/operating-system-security/network-security/vpn/vpn-name-resolution) · [VPN route](https://learn.microsoft.com/en-us/powershell/module/vpnclient/add-vpnconnectionroute) · [RRAS](https://learn.microsoft.com/en-us/windows-server/remote/remote-access/get-started-install-ras-as-vpn) · [WinRM](https://learn.microsoft.com/en-us/windows/desktop/winrm/installation-and-configuration-for-windows-remote-management) · [Hyper-V NAT](https://learn.microsoft.com/virtualization/hyper-v-on-windows/user-guide/setup-nat-network) · [Adapter tuning](https://learn.microsoft.com/en-us/Windows-server/networking/technologies/network-subsystem/net-sub-performance-tuning-nics)

[Contents](#contents)

## Part 9 Network evidence

For capture and socket evidence, read [09.02](transport-capture.md); for individual security audit subcategories, use [17.02](../../logging/docs/audit-policy-reference.md).

**Inspect the connection at successive boundaries.**

```mermaid
flowchart TD
    A["Application request to named service"] --> B["Resolve-DnsName: actual DNS result"]
    B --> C["Get-NetRoute and interface: path"]
    C --> D["Test-NetConnection: TCP reachability"]
    D --> E["Get-NetTCPConnection: connection and owning PID"]
    E --> F["Packet and firewall evidence if authorized"]
    F --> G["Protocol authentication and actual service request"]
    G --> H["Record result at each boundary"]
```

Packets and lookups do not automatically leave a durable record. A provider must observe the operation, relevant channels or capture must be enabled and the records must survive retention and loss. This part shows which components can record each step and how to capture one lookup end to end.

### 9.1 Choose the computer and the kind of record

A **log** records something that happened. A **provider** is the component that writes a Windows event. A **channel** is a named destination for those events. A provider and event ID together describe the event more accurately than the number alone.

The client knows what it asked for. The server knows what arrived. A router or firewall only knows what crossed its observation point. Start with the question you need to answer.

| Question | Computer and source | What must be enabled or available? |
|---|---|---|
| Which network was selected? | CL01, NetworkProfile/Operational | Check that the channel is enabled and covers the test time |
| Did a wireless join fail? | CL01, WLAN-AutoConfig/Operational | Wireless adapter and service, operational channel |
| Which resolver did the client ask? | CL01, DNS-Client/Operational plus a short capture | Enable that installed channel if needed. A cached answer can avoid traffic |
| Did a DNS record change? | DC01, DNSServer/Audit | DNS role and Audit channel. Usually enabled by default |
| Did the DNS server send an answer? | DC01, DNSServer/Analytical | Short analytical trace. Normally off |
| Which client held an IP then? | DHCP01, DHCP audit text file | DHCP audit logging and a retained file covering that date |
| Did DHCP stop because of authorisation? | DHCP01, DHCP Server events and System | Actual server role and corresponding events |
| Which application did the host firewall allow or block? | The deciding computer, Security | Filtering Platform Connection success or failure, as appropriate |
| Did Priya reach Reports? | FS01, Security and SMBServer channels | Logon plus File Share and Detailed File Share auditing as required |
| Did a remote network policy refuse access? | NPS01, Security | Network Policy Server audit settings |
| Did the service use a different clock? | Each computer, System and Windows Time | Compare event source, provider and current time source |

A Windows event log is commonly stored in an **EVTX** file [Windows event records]. An **ETL** file holds an Event Tracing for Windows session [detailed activity recorded over time]. DHCP and firewall text logs have their own formats. A **PCAPNG** file holds captured network data. An event log reader cannot automatically interpret all four.

#### Inspect what exists before changing it

On each relevant machine open Event Viewer with `eventvwr.msc`. **Windows Logs → System** contains many service and driver events. **Security** contains audit decisions. In **Applications and Services Logs → Microsoft → Windows** inspect the installed component channels.

```powershell
$patterns = '*DNS*','*DHCP*','*NetworkProfile*','*WLAN*','*SMBClient*','*SMBServer*','*Firewall*','*WinRM*'
foreach ($pattern in $patterns) {
    Get-WinEvent -ListLog $pattern -Force -ErrorAction SilentlyContinue |
        Select-Object LogName, IsEnabled, RecordCount, MaximumSizeInBytes, LogFilePath
}
```

`-Force` includes less common channel types. The loop skips missing families. For a source you require, rerun the exact lookup with `-ErrorAction Stop`. Lack of permission, an uninstalled role and an empty log are different conditions.

Record the machine, current UTC time, interface, test name, account, original settings and collection destination. Store evidence under restricted access. Network logs can contain personal names, internal addresses and sensitive queries.

### 9.2 Observe one DNS lookup and one change

Use DC01 and CL01. Start before creating `probe` in 4.4. Keep separate PowerShell windows on each computer. A variable set on DC01 will not exist on CL01.

**On DC01**, inspect the server channels. The spelling of the channel name can differ from the display label in Event Viewer.

```powershell
$auditLog = 'Microsoft-Windows-DNSServer/Audit'
$analyticLog = 'Microsoft-Windows-DNSServer/Analytical'
$auditBefore = Get-WinEvent -ListLog $auditLog -Force -ErrorAction Stop
$traceBefore = Get-WinEvent -ListLog $analyticLog -Force -ErrorAction Stop
$auditBefore, $traceBefore | Select-Object LogName, IsEnabled, LogFilePath, MaximumSizeInBytes
$dnsStart = Get-Date
```

If Audit was off and a temporary lab change is approved, enable it with `wevtutil.exe sl $auditLog /e:true`. Keep a record of the old value. Leave an already running trace to its owner.

To capture queries on an idle test DC, use **DNS-Server → View → Show Analytic and Debug Logs → Analytical → Properties**. Save existing trace data before accepting any warning about losing it. Set a small lab size and a short observation period. In the command alternative below, retain the current size and run only on an initially disabled, unused channel.

```powershell
if ($traceBefore.IsEnabled) { throw 'An existing trace owns this channel.' }
wevtutil.exe sl $analyticLog /e:true
if ($LASTEXITCODE -ne 0) { throw 'Could not start the DNS trace.' }
wevtutil.exe gl $analyticLog
```

**On CL01**, inspect the client channel. Enable only if needed for this exercise. Keep the original value.

```powershell
$clientLog = 'Microsoft-Windows-DNS-Client/Operational'
$clientBefore = Get-WinEvent -ListLog $clientLog -Force -ErrorAction Stop
if (-not $clientBefore.IsEnabled) {
    wevtutil.exe sl $clientLog /e:true
    if ($LASTEXITCODE -ne 0) { throw 'Could not enable the DNS client log.' }
}
$clientStart = Get-Date
```

On DC01 run only steps 1–3 of 4.4 to create the record. While it exists, run the following CL01 lookup and inspect the client log. Do not execute step 5 (cleanup) before the lookup. Use `try` and `finally` on CL01 to restore its original setting.

```powershell
try {
    Resolve-DnsName probe.lab.example. -Type A -DnsOnly -NoHostsFile -Server 10.10.10.10
    Get-WinEvent -FilterHashtable @{LogName=$clientLog; StartTime=$clientStart} |
        Where-Object Message -like '*probe.lab.example*' |
        Select-Object TimeCreated, Id, Message
} finally {
    if (-not $clientBefore.IsEnabled) { wevtutil.exe sl $clientLog /e:false }
}
```

**Back on DC01**, run step 5 of 4.4 to remove only the two test records, then stop only the analytical session you started. Read the closed trace in chronological order [oldest first]. Some analytical logs cannot be queried in place while recording. Restore any size setting changed through the interface.

```powershell
# Only after successfully starting the previously disabled trace above
wevtutil.exe sl $analyticLog /e:false
if ($LASTEXITCODE -ne 0) { throw 'Check DNS trace state before reading.' }
$path = [Environment]::ExpandEnvironmentVariables((Get-WinEvent -ListLog $analyticLog -Force).LogFilePath)
Get-WinEvent -Path $path -Oldest |
    Where-Object { $_.TimeCreated -ge $dnsStart -and $_.Message -like '*probe.lab.example*' } |
    Select-Object TimeCreated, Id, ProviderName, Message
Get-WinEvent -FilterHashtable @{LogName=$auditLog;Id=515,516,517,518,519,520;StartTime=$dnsStart} |
    Where-Object Message -like '*probe*' | Select-Object TimeCreated, Id, Message
if (-not $auditBefore.IsEnabled) { wevtutil.exe sl $auditLog /e:false }
```

If a command failed, inspect the final enabled state of each channel separately. Keep saved traces private. An absent English message can result from unavailable message formatting. Inspect the event's XML fields on the originating computer.

| Source | Event IDs to inspect | Interpretation |
|---|---|---|
| DNS Server Audit | 515 and 516 | Record creation and deletion |
| DNS Server Audit | 517 and 518 | Removal of a record set or node can produce these instead |
| DNS Server Audit | 519 and 520 | Dynamic update activity |
| DNS Server Analytical | 257, 258 and 259 | Successful response, failed response or ignored query |
| DNS Server Analytical | 260, 261 and 262 | Outgoing recursive lookup, incoming response or timeout |
| DNS client | 3008 where supplied by that provider | Query completion. Inspect name, type, status and results |

Check the question name, record type, response code, addresses and time. An answer saying a name does not exist is still a DNS response. Do not assume every absent name produces a server failure event. A local zone can answer without recursion.

**DNS debug text** is another option. In DNS Manager open server **Properties → Debug Logging**. Record the initial state. Limit direction, packet types, file size and duration. Generate one lookup, inspect the chosen file and restore the earlier settings. Use `Get-DnsServerDiagnostics` to compare the settings. Detailed logging can consume space quickly.

### 9.3 Match a DHCP lease with its historical record

On DHCP01 inspect the **current lease** first. Then inspect the **audit file covering the incident time**. An address can move between computers after expiry.

```powershell
Get-DhcpServerv4Lease -ScopeId 10.10.10.0 |
    Select-Object IPAddress, ClientId, HostName, AddressState, LeaseExpiryTime
Get-DhcpServerv4DnsSetting -ScopeId 10.10.10.0
$dhcpBefore = Get-DhcpServerAuditLog
$dhcpBefore | Format-List *
Get-WinEvent -ListLog '*DHCP*' -Force |
    Select-Object LogName, IsEnabled, RecordCount
```

In DHCP Manager open **server → IPv4 → Properties → General → Enable DHCP audit logging**. Check the folder under **Advanced**. If the original setting was disabled, enable it for the lab with `Set-DhcpServerAuditLog -Enable $true`. Keep the original path and size. Verify that the service can write and follow any restart prompt in an appropriate maintenance window.

On CL01 run `ipconfig.exe /renew "Ethernet"` and note the time. On DHCP01 read the current log. Replace the example IP with the actual client address.

```powershell
$logDir = [Environment]::ExpandEnvironmentVariables((Get-DhcpServerAuditLog).Path)
$log = Get-ChildItem -LiteralPath $logDir -Filter 'DhcpSrvLog-*.log' -File |
    Sort-Object LastWriteTime -Descending | Select-Object -First 1
if (-not $log) { throw 'Check audit status, service permissions and the active path.' }
Get-Content -LiteralPath $log.FullName -TotalCount 35
Select-String -LiteralPath $log.FullName -SimpleMatch ',10.10.10.101,'
```

A typical IPv4 location is `%SystemRoot%\System32\dhcp`. Daily filenames can repeat each week. The newest file is convenient for a live test. For historical work select the retained date, including the previous file near midnight.

| Source | Identifier | What it tells you |
|---|---|---|
| DHCP text audit | 10, 11, 12 | New assignment, renewal, release |
| DHCP text audit | 30, 31, 32 | DNS update requested, failed, succeeded |
| DHCP Server events | 1020 | Low address availability |
| DHCP Server events | 1044 | Server determined it was authorised to start |
| DHCP Server events | 1046 | Server determined it lacked domain authorisation |

**Text codes and Windows event IDs are different numbering systems.** Read the file's own header before assigning columns. A renewal can succeed without a DNS change. Restore `Set-DhcpServerAuditLog -Enable $false` only if you turned it on from an initially disabled state. Confirm the resulting settings.

On CL01 inspect **DHCP Client Events** under Applications and Services Logs. On DHCP01 inspect **DHCP-Server** and System. Discover their exact channel names with `Get-WinEvent -ListLog '*DHCP*' -Force` on each machine. The client and server can disagree about the last completed step.

### 9.4 Record a file access with the right audit policy

Use FS01. A security event is recorded where the action is checked. The workstation can display a denial while FS01 holds the useful log.

| Goal | Advanced Audit Policy subcategory | Evidence on FS01 |
|---|---|---|
| See an accepted or rejected network sign-in | Logon, Success and Failure | 4624 or 4625. Look for logon type 3 for network access |
| Identify a share accessed | File Share, Success | 5140, commonly once per share per session |
| Check the requested relative file path and rights | Detailed File Share, Success and Failure | 5145. A failure reflects the share check |
| Observe local file use | File System plus a matching SACL [object audit rule] on the lab folder | 4663 for an audited right actually exercised |

Record the initial policy using `auditpol.exe /get`. Use the [logging book's backup procedure](../../logging/docs/logging.md#32-save-settings-before-a-change). Apply only missing settings on the test file server.

```powershell
auditpol.exe /get /subcategory:"Logon"
auditpol.exe /get /subcategory:"File Share"
auditpol.exe /get /subcategory:"Detailed File Share"
auditpol.exe /set /subcategory:"Logon" /success:enable /failure:enable
auditpol.exe /set /subcategory:"File Share" /success:enable
auditpol.exe /set /subcategory:"Detailed File Share" /success:enable /failure:enable
$fileStart = Get-Date
```

Have Priya perform one permitted read from CL01. Check the established session. Under her read-only account, use the lab's optional write test only in the disposable Reports folder. Preserve the error. If it unexpectedly succeeds, remove only that new test file and review permissions.

```powershell
# On FS01
Get-WinEvent -FilterHashtable @{LogName='Security'; Id=4624,4625,5140,5145,4663; StartTime=$fileStart} |
    Select-Object TimeCreated, Id, RecordId, Message
```

On the **same server**, compare 4624's `TargetLogonId` with `SubjectLogonId` in the share events. Use the account, source IP, share name, relative target and time. A logon ID has local meaning. Avoid joining by that number across different computers.

An older SMB session can place 4624 and 5140 before your test window. Expand the search to the session start. A 5145 success alone does not prove an NTFS operation succeeded. For file-level proof follow [the folder audit exercise](../../logging/docs/logging.md#615-ntfs-files-and-network-shares).

Restore only the subcategories you changed to their saved success and failure values. Remove any test SACL using its exact lab entry. Never clear the Security log as cleanup.

### 9.5 Capture a single DNS exchange

For an alternative ETW session, including scenario discovery, bounded file size and safe cleanup, see [netsh trace](../../tools/docs/netsh.md#7-netsh-trace-evidence-not-a-configuration-command).

**Packet Monitor** (`pktmon.exe`) is a Windows tool for observing traffic. Captures can contain private data. Use a separate administrator console on the disposable CL01. This exercise uses a temporary **port 53** filter. Both UDP and TCP can match.

**Inspect first.** Run these commands and read the local help. If a capture or existing filter set is in use, leave it with its owner. A filter is shared machine state.

```powershell
pktmon.exe status
pktmon.exe filter list
pktmon.exe start help
pktmon.exe etl2pcap help
```

**Capture.** Start only with a clean lab session. Use a dedicated private directory and a fresh absent name in your own zone. The expected negative reply makes a useful example. Use an existing fresh record instead if testing a positive response.

```powershell
$out = Join-Path $env:LOCALAPPDATA ('DnsTrace-' + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $out -ErrorAction Stop | Out-Null
$query = 'book-' + [guid]::NewGuid().ToString('N').Substring(0,8) + '.lab.example.'
$query
pktmon.exe filter add LabDNS -i 10.10.10.10 -p 53
if ($LASTEXITCODE -ne 0) { throw 'Could not add the lab filter.' }
pktmon.exe start --capture --comp nics --pkt-size 128 --file-size 16 --log-mode circular --file-name "$out\labdns.etl"
if ($LASTEXITCODE -ne 0) { throw 'Start failed. Check status and the LabDNS filter.' }
try {
    Resolve-DnsName -Name $query -Server 10.10.10.10 -Type A -DnsOnly -NoHostsFile -ErrorAction Continue
} finally {
    pktmon.exe stop
}
if ($LASTEXITCODE -ne 0) { throw 'Verify capture stopped before converting.' }
pktmon.exe etl2pcap "$out\labdns.etl" --out "$out\labdns.pcapng"
if ($LASTEXITCODE -ne 0) { throw 'Keep the ETL and check installed conversion options.' }
pktmon.exe status
pktmon.exe filter list
Get-ChildItem -LiteralPath $out
```

The capture asks for 128 bytes per packet and a 16 MB circular file [new data can replace old data]. A partial packet may omit later answer fields. The unique name helps separate this request from other traffic.

**Clean up immediately**, including after a failed start. Confirm the capture is stopped. On this isolated host only, if `LabDNS` is the only filter and belongs to you, run `pktmon.exe filter remove` followed by `pktmon.exe filter list`. The unqualified remove command clears **all** filters. Leave shared sessions intact.

**Read the result.** Open the PCAPNG file in Wireshark, if installed. Use the display filter `dns && ip.addr == 10.10.10.10`. Match the question name, transaction ID [number pairing the request with the reply], direction and time.

| Observation | Meaning |
|---|---|
| Query and reply with NXDOMAIN | The server answered and the name was absent |
| Query only at CL01 | Compare at DC01. Client-side evidence cannot locate the loss alone |
| Query and reply at DC01, no reply at CL01 | Investigate the return route and filters between the observation points |
| No visible port 53 traffic | Check adapter, filter, local cache, hosts entries, VPN policy and encrypted DNS |

Retain the original ETL when Windows-specific metadata matters. Restrict both files. Delete the two lab files when the agreed retention period ends. A packet capture cannot tell you whether a user was entitled to open a file.

### 9.6 Preserve and compare the evidence

Use a restricted local folder on the machine producing the event. The following command exports only selected share event IDs for the last 15 minutes. It does not clear the source log.

```powershell
$dest = Join-Path $env:LOCALAPPDATA ('ShareProof-' + [guid]::NewGuid().ToString('N') + '.evtx')
$filter = '*[System[(EventID=5140 or EventID=5145) and TimeCreated[timediff(@SystemTime) <= 900000]]]'
wevtutil.exe epl Security $dest "/q:$filter"
if ($LASTEXITCODE -ne 0) { throw 'Export failed. Check access, path and query.' }
Get-FileHash -LiteralPath $dest -Algorithm SHA256
Get-WinEvent -Path $dest -MaxEvents 3 | Select-Object MachineName, TimeCreated, Id, RecordId
```

A **hash** [short value calculated from file contents] allows you to compare a later copy with the original. Record the value separately with the machine, source, collection time, filter and collector identity. Keep private fields out of shared tickets.

A central **SIEM** [security event search and analysis system] may receive records later than their event time. Compare the original Windows event, first collector copy, parsed record and final search result. Record both timestamps and the time zone. A blank dashboard can reflect a missing collector input, delayed delivery or a narrow search window.

| Source type | Collection decision |
|---|---|
| Windows event channel | Confirm the reader's channel permissions, selected channel and event filter |
| DHCP or firewall text | Configure file reading, encoding, date format, rotation and restart position |
| Closed analytical trace | Confirm ETL support. Retain the original and convert only when needed |
| Packet capture | Store securely for a defined investigation. Limit distribution and duration |

Use the [Windows logging book](../../logging/docs/logging.md) for retention, forwarding, collector configuration and event fields. These network exercises identify which machine should have produced each record.

**Check yourself.** You recorded a DNS change but no packet trace. What is missing? Audit records changes. Query evidence requires a separate trace or packet capture.

**Microsoft reading** · [DNS audit and trace events](https://learn.microsoft.com/en-us/windows-server/networking/dns/dns-logging-and-diagnostics) · [DHCP audit settings](https://learn.microsoft.com/en-us/powershell/module/dhcpserver/set-dhcpserverauditlog) · [DHCP server events](https://learn.microsoft.com/en-us/windows-server/networking/technologies/dhcp/dhcp-server-events) · [Share auditing](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/audit-detailed-file-share) · [Event 5145](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/event-5145) · [Packet filters](https://learn.microsoft.com/en-us/windows-server/administration/windows-commands/pktmon-filter-add) · [Capture settings](https://learn.microsoft.com/en-ie/windows-server/administration/windows-commands/pktmon-start) · [Convert to PCAPNG](https://learn.microsoft.com/en-us/windows-server/administration/windows-commands/pktmon-etl2pcap)

[Contents](#contents)

## Part 10 Troubleshooting

When any step in the chain fails, the first missing result tells you where to look. This part works through common symptoms and how to recover from them.

### 10.1 Locate the first missing result

Return to Priya's request. Record the exact path, error, user, computer and UTC time. Ask whether the problem affects one user, one computer, one network or everyone. A working comparison is worth more than changing five settings together.

```mermaid
flowchart TD
    A{"Adapter and address valid?"} -->|No| B["Inspect switch, lease and mask"]
    A -->|Yes| C{"Correct server address?"}
    C -->|No| D["Check resolver and records"]
    C -->|Yes| E{"Correct route and neighbour?"}
    E -->|No| F["Inspect both directions"]
    E -->|Yes| G{"TCP 445 works?"}
    G -->|No| H["Inspect listener and filtering"]
    G -->|Yes| I{"SMB session under Priya?"}
    I -->|No| J["Inspect authentication and time"]
    I -->|Yes| K["Check share and file rights"]
```

| Symptom | Where to look first | What to avoid assuming |
|---|---|---|
| Adapter reports disconnected | Host switch and guest adapter | DNS changes can repair a missing link |
| `169.254.x.x` on an automatic adapter | DHCP Client events and server scope | The internet provider assigned this address |
| IP works but the name fails | Compare direct and normal DNS queries | Every application used the same resolver |
| Public names work but domain join fails | Internal SRV records, DC addresses and NetSetup.log | Public DNS proves domain DNS works |
| Public profile after a domain join | Directory discovery, LDAP exchange and machine trust | Manually selecting Private authenticates a domain |
| Local network works but routed clients fail | Return route, relay and firewall remote address scope | Both directions follow identical paths |
| Ping times out but SMB works | Compare ICMP policy with TCP 445 | The server is down |
| TCP works but file access fails | FS01 user session, SMB settings and both permission layers | An extra inbound allow rule grants folder access |
| Browser works, service fails | Service identity, proxy selection and trust store | All applications inherit one user's settings |
| Firewall text exists but no 5157 | Check filtering audit policy on the deciding host | Text logging automatically produces Security events |
| Event exists locally but is missing centrally | Check channel or file input, reader permissions and search time | No matching activity occurred |

### 10.2 Work through two different incidents

**Incident A.** CL01 can open a public page. A direct lookup against `10.10.10.10` returns DC01. A normal lookup for the domain service fails. The lease lists DC01 as DNS, but the adapter lists a manually assigned external resolver.

Start with `Get-DnsClientServerAddress` and `netsh.exe interface ipv4 show config`. Confirm that a manual override is responsible. If the client should inherit DNS from DHCP, save the previous values and reset that adapter's DNS as in 3.4. Repeat the normal SRV lookup and DC discovery. Keep the working server zone unchanged.

**Incident B.** CL01 resolves FS01 correctly. TCP 445 works. FS01 shows Priya's network sign-in and a successful share access. Reading `sample.txt` still fails.

Check the exact share path, actual session identity and FS01's file permissions. A share check can succeed while NTFS denies access. Compare Priya's current groups with the permitted group. Refresh her sign-in after an approved membership change. Repeat the same read. Do not grant broad write access as a diagnostic test.

### 10.3 Practise one failure at a time

Use disposable guests and console access. Start with a working test. Save the result, change one condition, repeat the same test, restore that condition and verify recovery.

| Practice | Expected observation | Recovery |
|---|---|---|
| Part 1 local connection | Two endpoints share a PID. The listener disappears at the end | Automatic cleanup. Verify the final PASS |
| Query an unused lab name directly | DNS can respond successfully with a negative answer | Query the known working name. No persistent change |
| Move CL02 to the second isolated network before activating its new scope | A new DHCP client can lack a valid lease | Return to the known switch or finish the controlled relay exercise |
| Part 7 block and allow | Same client and service port produce different decisions | Check the two rules are gone and restore logging |
| Read an approved report under the read-only identity | Read succeeds. Writing should be refused | Remove only test data and restore temporary membership |
| Inspect VPN routes before and after connecting | A path or DNS choice changes | Disconnect the test profile and confirm the original settings |

**Write a reproducible result.** Include the requested action, affected machines, pre-change output, one change, post-change output and rollback. Record what remains unknown. A TCP success and a file read prove different things.

### 10.4 Check your understanding

| Question | Answer |
|---|---|
| Why can DC01 and CL01 communicate without R1? | They share a local network and can resolve each other's link addresses |
| Why can a valid DHCP lease still break sign-in? | It may supply an unsuitable DNS server, suffix or gateway |
| Does resetting DNS also switch IPv4 to automatic? | No. Address assignment and DNS server selection have independent controls |
| Which address does a routed client look up through ARP? | The next local router's address |
| Does an open TCP 53 prove UDP DNS works? | No. Request the needed record and observe the actual transport |
| Why does removing a file server's DNS record leave some users working? | A cached answer or an existing SMB session can outlive the record |
| Where should you seek a 5145 event for Reports? | FS01, with Detailed File Share auditing enabled for the tested outcome |
| What can identify a client that held an address last week? | Historical lease records and matching times, strengthened by client identifiers and sign-in evidence |
| Why can you see DNS Audit 515 with no query evidence? | Creating a record and querying it are different operations with separate logs |
| What closes Priya's incident? | A successful read from the correct workstation, using her identity and the original path |

## Glossary

| Term | Plain meaning |
|---|---|
| Adapter | Physical or virtual connection Windows can use |
| Binding | Association between a component and an interface, address or port |
| Cache | Previously saved answer that can become stale |
| Channel | Named Windows event destination |
| Domain controller | Server that provides directory and sign-in services |
| Firewall profile | Set of traffic rules and settings selected for a network type |
| Gateway | Router used to reach another network |
| Lease | Temporary assignment of an address and related settings |
| Listener | Program or operating system component waiting for a connection |
| MAC address | Local link address used to deliver a frame |
| Metric | Numeric cost used when comparing equivalent routes |
| Neighbour | Another device reached directly on the same link |
| Port | Number used to reach a service within a transport protocol |
| Prefix | Network described by the fixed leading bits of its addresses |
| Proxy | Intermediary that makes an application request for a client |
| Resolver | Component that looks up information for a name |
| Route | Instruction for reaching a destination network |
| Scope | DHCP range and settings for a network |
| Session | Saved state for an ongoing exchange |
| Zone | Portion of the DNS name tree managed together |

[Contents](#contents) · [General networking](../../../03-networking/overview/docs/00-index.md) · [Windows laboratory](../../labs/docs/labs-complete.md#part-2-kvm-and-gns3-enterprise-lab) · [Windows logging](../../logging/docs/logging.md) · [Windows course map](../../overview/docs/overview-complete.md#windows-course-map)
