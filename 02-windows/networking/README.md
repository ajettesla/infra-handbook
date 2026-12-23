# Windows Networking

**Status:** local exercises checked · **Applies to:** Windows Server 2022 and Windows 11

## Goal

Follow a connection from one computer to a working domain. Diagnose why a shared file becomes unreachable, and determine whether the problem is addressing, naming, access rights, or traffic controls.

## Single Markdown file

- [Offline copy](https://raw.githubusercontent.com/ajettesla/infra-handbook/main/02-windows/networking/docs/README.md)
- [Glossary](#glossary)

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

## First reading

Start at 1.1. A single Windows computer is enough for Part 1 and the inspection commands in Parts 2 and 3. Parts 4–7 build a private Windows Server 2022 and Windows 11 Pro lab. The lab uses invented names and addresses.

Already have a domain? Read the address plan. Use your own matching lab names for read-only checks. Skip creation steps for roles, zones and networks that already exist.

Working on an incident? Start with [the symptom table](#part-10-troubleshooting). Preserve the original information before changing a setting.

Test coverage. The local connection and route exercises run in [Windows PowerShell on GitHub Actions](https://github.com/ajettesla/infra-handbook/actions/runs/50952283659). Other examples show expected results. A syntax check cannot verify your hardware, domain, security policy or server roles.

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

## Part 2 The local network

### 2.1 Identify the parts before wiring them

An **adapter** is a connection point Windows can use. It can be a physical Ethernet card, a Wi-Fi radio or a virtual device. An **interface** is the connection as the operating system sees it. Its index is a number Windows uses in commands.

A **switch** joins devices on one local network. A **router** moves packets between networks. A **gateway** is the router a computer uses to reach another network.

Ethernet uses a **MAC address** [local link address] such as `00-15-5D-11-22-33`. A switch learns which port leads to a MAC address. The MAC identifies the next local destination. It can change when a virtual adapter is replaced.

A **virtual machine** (VM) is a computer running inside another computer. The outer computer is the host. Windows inside the VM is the guest. A virtual switch acts like a switch in software.

### 2.2 Choose an isolated lab

This book uses the existing [Windows lab plan](../../labs/docs/20-enterprise-network.md). You may use Hyper-V on Windows or KVM and GNS3 on Linux. Use **one** design. Keep the lab separate from the home or office network.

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

## Part 3 Addresses and paths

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

The [Get-LabPath.ps1 helper](https://github.com/ajettesla/infra-handbook/blob/main/02-windows/networking/scripts/Get-LabPath.ps1) combines the selected source address, route and interface cost. It expects one literal IP address. It performs no name resolution or remote connection.

```powershell
.\02-windows\networking\scripts\Get-LabPath.ps1 -Destination 127.0.0.1
.\02-windows\networking\scripts\Get-LabPath.ps1 -Destination ::1
.\02-windows\networking\scripts\Get-LabPath.ps1 -Destination 10.10.10.20
```

Run from the repository's top folder. The first two examples use loopback and [passed on a Windows runner](https://github.com/ajettesla/infra-handbook/actions/runs/50952283659). The last example assumes CL01 has its lab address. Expect the selected source to match that address. A next hop of `0.0.0.0` on a local IPv4 route means direct delivery.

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

## Part 4 Names and directory services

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
5. Complete installation and restart. Sign in using the lab domain administrator. Follow the [first DC instructions](../../active-directory/docs/09-active-directory.md#2-first-dc-on-a-clean-server-2022-vm) for the matching PowerShell alternative, permissions and recovery.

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

If you want evidence of the whole exercise, note the time first. For optional query logging prepare [Part 9](#part-9-network-evidence) before running the lookup.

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

## Part 5 Automatic settings

### 5.1 Who gave this computer its address?

| Setting | Typical value | Source |
|---|---|---|
| IPv4 address | Static or DHCP-assigned | Administrator or DHCP server |
| IPv4 prefix length | `/24` for lab, varies by deployment | DHCP or manual |
| Default gateway | `10.10.10.1` (if R1 exists) or blank | Router or blank |
| Preferred DNS | `10.10.10.10` (DC01) | Static or DHCP option 6 |
| Alternate DNS | Another reachable server | Static or DHCP option 6 |

### 5.2 Configure a pool and follow one lease

DHCP supplies an automatic address for a limited time. A scope is a range of addresses that the DHCP server can lease to clients. Authorization is required for a DHCP server to service a domain network.

**Create a DHCP scope** on DC01:

1. Open DHCP Manager.
2. Right-click IPv4 and select **New Scope**.
3. Enter the range `10.10.10.100–10.10.10.200`, a subnet mask of `255.255.255.0`, and a lease duration of 8 days.
4. Add options:
   - Option 3: Router `10.10.10.1` (if R1 exists)
   - Option 6: DNS server `10.10.10.10`
   - Option 15: DNS domain name `lab.example`
5. Activate the scope.

**Follow one lease** on CL01:

```powershell
# Renew the lease
ipconfig.exe /renew "Ethernet"

# View current configuration
ipconfig.exe /all

# Release and re-obtain
ipconfig.exe /release "Ethernet"
ipconfig.exe /renew "Ethernet"
```

### 5.3 Restore a disposable client to manual

Use the procedure in Part 3, Section 3.4. Choose **Obtain an IP address automatically** and **Obtain DNS server address automatically** in IPv4 properties. Check both choices.

### 5.4 DHCP authorization in AD

A DHCP server must be authorized in Active Directory before it can service domain networks. On an authorized DC:

```powershell
# Check authorization status
Get-DhcpServerv4AuthorizationState

# Authorize the DHCP server
Authorize-DhcpServer -ComputerName DC01 -Force
```

## Part 6 Domain access

### 6.1 Check time before interpreting a sign-in

Time synchronization is critical for Kerberos authentication. A difference of more than 5 minutes between the client and server clock can prevent sign-in.

```powershell
# Check time on DC01
w32tm /query /status

# Check time on CL01
w32tm /query /status

# Synchronize time
w32tm /resync /rediscover
```

### 6.2 Join a client to the domain

On CL01, join the machine to the `lab.example` domain.

```powershell
# Join the domain
Add-Computer -DomainName lab.example -Credential (Get-Credential) -Restart

# Verify the join
Get-ComputerInfo | Select-Object CsName, DomainRole, CsDomain
```

### 6.3 Read a shared file

After the client is joined, attempt to read the share.

```powershell
# Access the share
net use Z: \\FS01.lab.example\Reports /persistent:yes

# Verify access
Get-ChildItem -Path '\\FS01.lab.example\Reports'
```

## Part 7 Traffic controls

### 7.1 Which rule applied?

Windows Firewall and Windows Filtering Platform (WFP) decide whether a connection is allowed or blocked. Each rule has a profile (Domain, Private, Public), direction (inbound/outbound), action (allow/block), and filters (application, service, port, protocol, source, destination).

```powershell
# List inbound rules for the current profile
Get-NetFirewallRule -Enabled True -PolicyStore ActiveStore -Direction Inbound |
    Select-Object DisplayName, Profile, Direction, Action

# Find a specific rule
Get-NetFirewallRule -DisplayName 'Windows Time' -ErrorAction Stop |
    Select-Object DisplayName, Profile, Direction, Action, Enabled
```

### 7.2 Test a narrow rule and find the decision in the logs

```powershell
# Test a rule by disabling it temporarily
Disable-NetFirewallRule -DisplayName 'Windows Time' -ErrorAction Stop

# Check the decision after the change
Test-NetConnection -Port 123 -ComputerName time.windows.com

# Restore the rule
Enable-NetFirewallRule -DisplayName 'Windows Time' -ErrorAction Stop
```

### 7.3 Windows Firewall profiles

| Profile | When active | Default inbound action | Default outbound action |
|---|---|---|---|
| Domain | Domain controller joined | Allow | Allow |
| Private | Private network detected | Allow | Allow |
| Public | Public network detected | Block | Block |

### 7.4 Log firewall decisions

```powershell
# Enable firewall logging for a profile
Set-NetFirewallProfile -PolicyStore ActiveStore -Enabled True -LogBlocked True -LogAllowed True

# View logged events
Get-WinEvent -LogName 'Windows Firewall' -FilterHashtable @{ProviderName='Microsoft-Windows-Windows Firewall'} | Select-Object TimeCreated, Message
```

## Part 8 Other paths

### 8.1 Why do Wi-Fi, web, remote and virtual connections behave differently?

| Path | Considerations |
|---|---|
| Wi-Fi | May have different DNS, gateway, or metric. Compare adapter metrics before attributing issues. |
| Web | DNS, proxy, and Internet Explorer settings can affect connectivity. Check `netsh winhttp show proxy`. |
| Remote (RDP/WinRM) | Network level authentication, firewall rules, and listener configuration. Use `test-rdpconnection` or `test-wsman`. |
| Virtual (Hyper-V/VMware) | Virtual switch type, adapter connectivity, and MAC address filtering. Verify switch attachment. |

## Part 9 Network evidence

### 9.1 Enable selected logs and capture one lookup

| Log | Channel | How to enable |
|---|---|---|
| DNS Client | Microsoft-Windows-DNS-Client | `Set-DnsClientGlobalSetting -EnableCacheYes` |
| DHCP | Microsoft-Windows-DHCP-Client | Enable via Group Policy or `Set-DnsClientServerAddress -ResetServerAddresses` |
| Windows Firewall | Microsoft-Windows-Windows Firewall/Operational | `Set-NetFirewallProfile -Enabled True -LogBlocked True` |

### 9.2 Capture a DNS query

```powershell
# Enable query logging
Set-DnsClientGlobalSetting -EnableQueryLogging Yes

# Capture the query
Get-DnsClientCache | Where-Object Entry -like '*probe.lab.example*'

# Disable query logging
Set-DnsClientGlobalSetting -EnableQueryLogging No
```

## Part 10 Troubleshooting

### 10.1 Symptom table

| Symptom or state | Interpretation | Next check |
|---|---|---|
| Observed | At least one matching event exists | Compare the exact test record and collected copy |
| NoEvents | No match within the chosen window | Check time, filter, retention and whether the action occurred |
| Disabled | This destination is disabled | Check the recording policy and owner |
| ChannelMissing or RoleMissing | The expected log or service was unavailable | Confirm machine, installed role and shell |

### 10.2 Diagnose failures

1. Preserve the original information before changing a setting.
2. Check the most common causes first: addressing, naming, access rights, traffic controls.
3. Use the symptom table to identify the first missing result.
4. Restore the original settings after diagnosis.

### 10.3 Practise recovery

1. Reset the lab network configuration using the procedures in Parts 2–5.
2. Re-join the client to the domain if needed.
3. Re-enable any disabled audit policies or logging channels.

## Glossary

| Term | Definition |
|---|---|
| APIPA | Automatic Private IP Addressing, `169.254.0.0/16` fallback when DHCP fails |
| DACL | Discretionary Access Control List, ordered list of permission rules |
| DNS | Domain Name System, stores information under names |
| FQDN | Fully Qualified Domain Name, complete name with trailing dot (e.g., `FS01.lab.example.`) |
| GUID | Globally Unique Identifier, 128-bit value used to identify objects |
| IPsec | Internet Protocol Security, encryption and authentication for network traffic |
| LLMNR | Link-Local Multicast Name Resolution, port 5355, fallback name resolution |
| MAC | Media Access Control, local link address (e.g., `00-15-5D-11-22-33`) |
| NRPT | Name Resolution Policy Table, directs selected names to different resolvers |
| PID | Process ID, Windows identifier for a running program |
| SID | Security Identifier, Windows numeric name for a user or group |
| SRV | Service record, DNS record that lists service hosts and ports |
| TTL | Time to Live, DNS cache duration in seconds |
| UNC | Universal Naming Convention, network path format (`\\server\share`) |
| WFP | Windows Filtering Platform, traffic filtering infrastructure |
| WinRM | Windows Remote Management, remote command protocol |

## Sources and Next Steps

- [TCP listeners](https://learn.microsoft.com/en-us/dotnet/api/system.net.sockets.tcplistener) · Microsoft
- [Windows connection table](https://learn.microsoft.com/en-us/powershell/module/nettcpip/get-nettcpconnection) · Microsoft
- [Windows Sockets](https://learn.microsoft.com/en-us/windows/win32/winsock/) · Microsoft
- [Filtering layers](https://learn.microsoft.com/en-us/windows/win32/fwp/application-layer-enforcement--ale-) · Microsoft
- [Network drivers](https://learn.microsoft.com/en-us/windows-hardware/drivers/network/introduction-to-ndis-protocol-drivers) · Microsoft
- [Virtual switches](https://learn.microsoft.com/en-us/windows-server/virtualization/hyper-v/get-started/create-a-virtual-switch-for-hyper-v-virtual-machines) · Microsoft
- [IP configuration](https://learn.microsoft.com/en-us/powershell/module/nettcpip/get-netipconfiguration) · Microsoft
- [DNS Client](https://learn.microsoft.com/en-us/powershell/module/dnsclient/) · Microsoft
- [DHCP](https://learn.microsoft.com/en-us/powershell/module/nettcpip/) · Microsoft
- [Firewall](https://learn.microsoft.com/en-us/windows/security/operating-system-security/network-security/windows-firewall/) · Microsoft
- [Windows course map](../../overview/docs/01-course-map.md] · [Windows logging book](../../logging/docs/README.md]
