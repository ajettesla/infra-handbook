# 09.01 — Network adapters, addressing and routing

[← Networking story](networking.md) · [Reading order](../../09-networking/README.md) · [09.02 Transport and capture →](transport-capture.md)

**Lab:** Windows 11 and Windows Server 2022/2025; use an elevated console on a disposable VM with console access for changes. Continue [Parts 2 and 3](networking.md#part-2-the-local-network). Examples are expected results, not live tests.

## 1. Follow a frame into Windows

Linux exposes links, addresses, routes and neighbors as distinct kernel objects. Windows exposes similar objects through different management interfaces. An adapter is not an IP address, a DNS server or a socket. An adapter can work without any usable IP configuration.

A network interface controller (NIC) receives signals and transfers frames to memory. A miniport driver exposes that device to NDIS (Network Driver Interface Specification), the contract among Windows network drivers. Filter drivers can observe or transform traffic. The TCP/IP stack handles routing and transport endpoints, and Windows Filtering Platform (WFP) evaluates traffic at several layers. Winsock is the programming interface for sockets.

```mermaid
flowchart TB
    A["Application"] --> B["Winsock / AFD socket support"]
    B --> C["TCP/IP stack and routing"]
    C <--> D["WFP classification layers"]
    C --> E["NDIS protocol bindings and filters"]
    E --> F["NIC miniport"]
    F --> G["Physical or virtual NIC"]
    G --> H["Ethernet switch"]
    H --> I["Next-hop host or router"]
```

The actual data path depends on driver bindings, offloads and virtual switches. Loopback need not touch the NIC. WFP is not one box after every packet; it has multiple points in the stack.

| Component | Inspect | What this does not prove |
|---|---|---|
| NIC | `Get-NetAdapter`, Status, LinkSpeed | Link up does not imply application connectivity |
| Driver/binding | `Get-NetAdapterBinding`, `Get-NetAdapterAdvancedProperty` | Enabled binding does not prove traffic traverses it |
| IP interface | `Get-NetIPInterface` | An interface can have multiple IP addresses/families |
| IP address | `Get-NetIPAddress` | No guarantee a route exists |
| Route/neighbor | `Get-NetRoute`, `Get-NetNeighbor` | Next hop reachable does not prove the destination listens |
| Socket | `Get-NetTCPConnection`, `Get-NetUDPEndpoint` | Listening is not external reachability |

### 1.1 Physical, logical and virtual identity

```powershell
Get-NetAdapter -IncludeHidden |
    Select-Object Name, InterfaceDescription, ifIndex, MacAddress, Status, LinkSpeed
Get-NetIPInterface |
    Select-Object InterfaceAlias, InterfaceIndex, AddressFamily,
        ConnectionState, Dhcp, InterfaceMetric, NlMtu
Get-NetAdapterBinding -Name '*' |
    Select-Object Name, DisplayName, ComponentID, Enabled
```

- `Name` / `InterfaceAlias` is an administrative label that may change.
- `InterfaceDescription` describes the device and driver; multiple adapters can be similar.
- `InterfaceIndex` identifies the interface on this machine now. Do not hard-code it across hosts or reinstallations.
- `MacAddress` identifies the link endpoint; virtual NICs may receive assigned MAC addresses.
- `ComponentID` such as `ms_tcpip` or `ms_tcpip6` identifies protocol bindings. Disabling a binding changes connectivity.
- An IP interface has separate IPv4 and IPv6 settings even when both share one adapter.

With a Hyper-V external switch the management operating system can use a `vEthernet` adapter through the virtual switch. The physical NIC is then an uplink, not necessarily the interface owning the IP. See [server roles](../../server-roles/docs/roles-operations.md).

### 1.2 Driver properties, counters and offloads

```powershell
Get-NetAdapterAdvancedProperty -Name '*'
Get-NetAdapterStatistics -Name '*'
Get-NetAdapterRss -Name '*'
Get-NetAdapterLso -Name '*'
Get-NetAdapterChecksumOffload -Name '*'
```

| Mechanism | Purpose | Diagnostic consequence |
|---|---|---|
| Receive Side Scaling (RSS) | Distribute receive work across CPUs | A single busy CPU may still limit a flow |
| Large Send Offload (LSO) | NIC segments larger TCP buffers | Host capture may show segments larger than the wire MTU |
| Checksum offload | NIC calculates/checks checksums | Outgoing capture before hardware calculation may show invalid checksums |
| Receive segment coalescing | Combines incoming segments | Host and physical switch captures may differ |
| Virtual LAN (VLAN) | Separates broadcast domains; optional 802.1Q tags | Same subnet on different VLANs may not communicate |

Measure counter differences rather than treating cumulative bytes as rates:

```powershell
$nic = Read-Host 'Exact lab adapter name'
$a = Get-NetAdapterStatistics -Name $nic
Start-Sleep -Seconds 5
$b = Get-NetAdapterStatistics -Name $nic
[pscustomobject]@{
    Adapter = $nic
    ReceivedBytesPerSecond = ($b.ReceivedBytes - $a.ReceivedBytes) / 5
    SentBytesPerSecond = ($b.SentBytes - $a.SentBytes) / 5
    ReceivedDiscards = $b.ReceivedDiscardedPackets - $a.ReceivedDiscardedPackets
}
```

Restart or counter reset invalidates a simple difference. Never disable offloads on a shared server just because a trace looks unusual.

## 2. Address, prefix, gateway and DNS

The prefix says which bits identify the network. IPv4 `10.10.10.23/24` has mask `255.255.255.0`, network `10.10.10.0` and normal broadcast `10.10.10.255`. A `/32` describes one address. A gateway is the next-hop router. A DNS server resolves names and need not be the gateway.

| Address | Example | Meaning |
|---|---|---|
| IPv4 loopback | `127.0.0.1` | Local stack |
| IPv4 link-local (APIPA) | `169.254.20.15/16` | Often appears if DHCP assignment fails; not normally routed |
| Private IPv4 | `10.10.10.23/24` | Local address plan, not automatically trusted |
| IPv6 loopback | `::1` | Local stack |
| IPv6 link-local | `fe80::...%12` | Local link; zone index distinguishes NICs |
| IPv6 unique local | `fd00:10:10::23/64` | Lab-only example local prefix |
| IPv6 global | `2001:db8::23` | Documentation example; real global prefixes are assigned |

```powershell
Get-NetIPConfiguration -All
Get-NetIPAddress -AddressFamily IPv4 |
    Format-Table InterfaceIndex, IPAddress, PrefixLength, PrefixOrigin, AddressState, SkipAsSource
Get-NetIPAddress -AddressFamily IPv6 |
    Format-Table InterfaceIndex, IPAddress, PrefixLength, PrefixOrigin, AddressState, PreferredLifetime
Get-NetIPInterface -AddressFamily IPv4
Get-DnsClientServerAddress
ipconfig.exe /all
```

Address states include Tentative (duplicate check in progress), Preferred (usable), Deprecated (avoid for new source selection), Duplicate (conflict), Invalid (unusable). DHCP addresses have lease lifetimes.

### 2.1 Which tool changes what?

Use `Get-Command -Module NetTCPIP` and `Get-Help New-NetIPAddress -Full`.

| Operation | PowerShell | Native equivalent |
|---|---|---|
| All settings | `Get-NetIPConfiguration -All` | `ipconfig /all` |
| Add IP | `New-NetIPAddress` | `netsh interface ipv4 add address` |
| Edit IP | `Set-NetIPAddress` | `netsh interface ipv4 set address` |
| Remove IP | `Remove-NetIPAddress` | `netsh interface ipv4 delete address` |
| Enable DHCP IPv4 | `Set-NetIPInterface -Dhcp Enabled` | `netsh interface ipv4 set address` with DHCP source |
| Set DNS | `Set-DnsClientServerAddress` | `netsh interface ipv4 set dnsservers` |
| Reset DNS server list | `Set-DnsClientServerAddress -ResetServerAddresses` | Automatic DNS settings |
| Interface metric | `Set-NetIPInterface -AutomaticMetric Disabled -InterfaceMetric ...` | `netsh interface ipv4 set interface` |
| Route | `Get/New/Set/Remove-NetRoute` | `route print/add/change/delete` |
| Neighbor | `Get-NetNeighbor` | `arp -a` (IPv4 only) |
| Renew lease | `ipconfig /renew` | Select adapter to avoid disrupting other paths |

See [Netsh contexts and syntax](../../tools/docs/netsh.md). Adding an IPv4 address with `New-NetIPAddress` can disable DHCP; resetting DNS to automatic does not guarantee identical settings. Capture original settings before editing.

### 2.2 Lab — additional IPv4 address without replacing the first

Use a dedicated static NIC in [Part 3](networking.md#part-3-addresses-and-paths), with DHCP disabled. Reserve an unused `10.10.10.240/24` in the isolated address plan, outside active DHCP allocations. Do not run on the management NIC. The additional address is active-store only.

```powershell
$idx = [uint32](Read-Host 'Interface index of dedicated static LAB NIC')
$alias = '10.10.10.240'
$ipif = Get-NetIPInterface -InterfaceIndex $idx -AddressFamily IPv4
$ipif | Format-List InterfaceAlias, Dhcp, ConnectionState
Get-NetIPAddress -InterfaceIndex $idx -AddressFamily IPv4
if ($ipif.Dhcp -ne 'Disabled') { throw 'Static isolated adapter required' }
if (Get-NetIPAddress -IPAddress $alias -ErrorAction SilentlyContinue) {
    throw 'Address already configured locally'
}
if ((Read-Host 'Confirm reserved unused LAB IP and console access (type LAB)') -ne 'LAB') {
    throw 'Cancelled'
}
$created = $null
try {
    $created = New-NetIPAddress -InterfaceIndex $idx -IPAddress $alias -PrefixLength 24 -SkipAsSource $true -PolicyStore ActiveStore -ErrorAction Stop
    Start-Sleep -Seconds 3
    Get-NetIPAddress -InterfaceIndex $idx -IPAddress $alias |
        Format-List IPAddress, AddressState, SkipAsSource, PrefixOrigin
    Read-Host 'Test from a second lab VM, then press Enter'
} finally {
    if ($created) { $created | Remove-NetIPAddress -Confirm:$false }
}
Get-NetIPAddress -InterfaceIndex $idx -AddressFamily IPv4
```

`SkipAsSource` prevents normal automatic source selection and DNS registration for that address; it does not prevent another host from trying to reach a bound service. Firewall and socket binding still matter. Confirm the alias is gone and original settings remain; after a partial error inspect and remove only the newly created exact address.

## 3. Routing: inspect before changing

Windows checks routes in the appropriate IP family and network compartment (separate networking context). Longest matching prefix wins first, then Windows prefers lower combined route/interface cost among suitable equivalent routes. Source selection and policy may constrain the result.

```mermaid
flowchart TD
    A["Destination IP"] --> B["Find matching prefixes"]
    B --> C["Choose longest prefix"]
    C --> D["Compare route + interface cost"]
    D --> E["Choose interface and source IP"]
    E --> F{"On-link?"}
    F -->|Yes| G["Resolve destination MAC"]
    F -->|No| H["Resolve gateway MAC"]
    G --> I["Send frame"]
    H --> I
```

| Prefix | Next hop | Cost | Destination 10.10.20.9 |
|---|---|---|---|
| 0.0.0.0/0 | 10.10.10.1 | 5 + 25 | Matches, less specific |
| 10.10.0.0/16 | 10.10.10.1 | 100 + 25 | Matches, less specific |
| 10.10.20.0/24 | On-link | 200 + 50 | Wins on prefix length |

```powershell
route.exe print -4
route.exe print -6
Get-NetRoute -AddressFamily IPv4 -PolicyStore ActiveStore |
    Format-Table DestinationPrefix, NextHop, InterfaceIndex, RouteMetric, InterfaceMetric
Get-NetRoute -AddressFamily IPv4 -PolicyStore PersistentStore
Get-NetRoute -DestinationPrefix '0.0.0.0/0'
Get-NetRoute -DestinationPrefix '::/0'
Find-NetRoute -RemoteIPAddress 10.10.10.10
Test-NetConnection -ComputerName 10.10.10.10 -DiagnoseRouting -InformationLevel Detailed
```

`Find-NetRoute` returns the local address and route objects. `0.0.0.0` or `::` as NextHop can indicate an on-link route. Persistent settings may not currently be active. `route -p add` persists a new IPv4 route; normal add does not. Avoid `route -f`, which removes multiple routes.

| Native option | Meaning |
|---|---|
| `route print 10.*` | Display matching IPv4 destinations |
| `route add destination mask mask gateway metric n if index` | Mutating: create route; verify mask, next hop and interface |
| `ping -4 -n 4 address` | Four IPv4 echo attempts |
| `ping -6 -n 4 address` | IPv6 echo; link-local may require zone index |
| `ping -4 -f -l 1472 address` | IPv4 packet-size test without fragmentation; 1472 + normal 28 header bytes = 1500 |
| `tracert -d -h 12 address` | Trace up to 12 hops, no reverse lookups |
| `pathping -n address` | Sample delay/loss; router ICMP rate limiting may mislead |
| `ipconfig /displaydns` | Inspect resolver cache |
| `ipconfig /flushdns` | Mutating: flush client cache, not server cache |

For route add/remove practice use the isolated experiment in [main Part 3](networking.md#part-3-addresses-and-paths). Never start troubleshooting by replacing the default route.

## 4. ARP, Neighbor Discovery and IPv6

For on-link IPv4, ARP asks for the destination MAC. For off-link destinations, ARP asks for the next-hop router's MAC. IPv6 uses ICMPv6 Neighbor Discovery (ND): Neighbor Solicitation and Advertisement replace ARP; Router Solicitation/Advertisement discover routers and prefixes; Duplicate Address Detection checks tentative addresses.

```powershell
arp.exe -a
Get-NetNeighbor -AddressFamily IPv4 |
    Format-Table ifIndex, IPAddress, LinkLayerAddress, State
Get-NetNeighbor -AddressFamily IPv6
Get-NetIPInterface -AddressFamily IPv6 |
    Format-Table InterfaceAlias, RouterDiscovery, Forwarding, NlMtu
Get-NetRoute -AddressFamily IPv6 -DestinationPrefix '::/0'
netsh.exe interface ipv6 show neighbors
```

| Neighbor status | Meaning |
|---|---|
| Reachable | Recently confirmed |
| Stale | Cached mapping not recently confirmed; may still work |
| Delay / Probe | Reachability validation in progress |
| Incomplete | Address resolution unfinished |
| Unreachable | Reachability validation failed |
| Permanent | Non-aging/static entry; inspect origin first |

Router advertisements can provide prefixes for stateless address autoconfiguration (SLAAC) and default routers. DHCPv6 may provide addresses and other settings; it is not the IPv6 default-gateway source. Blocking all ICMPv6 breaks core IPv6 functions. Do not disable IPv6 as a generic fix. Compare neighbor tables with managed-switch MAC/port/VLAN records; spoofed ARP or router advertisements may redirect traffic. Defensive controls include DHCP snooping, Dynamic ARP Inspection and IPv6 RA Guard where supported.

## 5. Troubleshooting and repeatable inventory

| Observation | Next question |
|---|---|
| Adapter Down | Cable/switch attached? Driver healthy? |
| Link up; link-local IPv4 | Is DHCP discover/offer on intended VLAN? |
| Duplicate address | Is address unique? |
| No expected route | Correct family, store, compartment and interface? |
| Neighbor Incomplete | Is next hop replying on right link? |
| Ping fails, TCP works | Is ICMP filtered? |
| Discards increasing | Compare NIC, switch, workload and driver counters |
| IPv4 works, IPv6 fails | Check ND, AAAA, IPv6 routes and firewall |

Run the [network inventory script](../scripts/Get-NetworkHealthSnapshot.ps1) from networking/scripts:

```powershell
.\Get-NetworkHealthSnapshot.ps1 -Destination 10.10.10.10 -IncludeSockets |
    ConvertTo-Json -Depth 7 |
    Set-Content -LiteralPath .\network-health.json -Encoding UTF8
```

The script reports per-section status and selected fields, not packets, Wi-Fi keys or credentials. It changes no settings and does not prove remote connectivity. Protect the JSON because it lists internal paths, addresses and ports. See [logging](../../logging/docs/logging.md) for preserving evidence.

**Check yourself:** why does the host use the router MAC but the final IP address? Why can a costly /24 beat a cheap /16? Why does LSO affect packet analysis?

**References:** [NDIS](https://learn.microsoft.com/en-us/windows-hardware/drivers/network/ndis-driver-stack) · [NetAdapter](https://learn.microsoft.com/en-us/powershell/module/netadapter/) · [NetTCPIP](https://learn.microsoft.com/en-us/powershell/module/nettcpip/) · [Find-NetRoute](https://learn.microsoft.com/en-us/powershell/module/nettcpip/find-netroute) · [New-NetIPAddress](https://learn.microsoft.com/en-us/powershell/module/nettcpip/new-netipaddress) · [IPv6 guidance](https://learn.microsoft.com/en-us/troubleshoot/windows-server/networking/configure-ipv6-in-windows)

[← Networking story](networking.md) · [09.02 Transport and capture →](transport-capture.md)
