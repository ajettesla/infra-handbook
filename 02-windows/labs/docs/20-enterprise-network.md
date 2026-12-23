# KVM and GNS3 enterprise lab

> **Status:** draft · **Last tested:** pending Windows lab · **Applies to:** Windows Server 2022 and Windows 11

## Goal

Prepare two isolated virtual machines for Windows Server 2022 and Windows 11. Build a routed five-VLAN network with separate segments for directory, workstations, DMZ, monitoring and administration.

## Prerequisites

- One Ubuntu host with KVM and libvirt installed.
- [Windows lab overview](../../overview/docs/00-index.md) and [Server editions and first lab](../../basics/docs/01-server-basics.md).
- [Windows networking book](../../networking/docs/00-index.md) for DNS, DHCP and routing context.

## Steps

Begin with [the single network](../../basics/docs/01-server-basics.md) on Ubuntu/KVM. DC01 uses 10.10.10.10/24. CL01 initially leases 10.10.10.100–180. R1 is 10.10.10.1. Run the following stages separately. The five-network plan changes client addressing. Retain one naming scheme throughout. CL01 means WIN11-01 and FS01 means FILE01 in the larger design.

### 1. Build a small, isolated test

1. In virt-manager choose an isolated network or the dedicated GNS3 virtual segment. A Linux bridge joins Ethernet ports. A TAP interface presents an Ethernet connection to a guest. A virtual switch can separate VLANs [logical network segments]. A routed boundary separates broadcasts. Attach **one** intended guest adapter to each segment.

2. Check the libvirt network's DHCP setting. Only one intended DHCP service should answer this lab scope. Do not bridge the lab DHCP server to the home or office LAN. Inspect `virsh net-list --all`, `ip -brief link` and `bridge link` on Ubuntu. Keep host management separate.

3. Give R1 an optional upstream NAT [network address translation] connection for approved updates. The host's Wi-Fi adapter stays upstream. Keep unsolicited inbound connections closed. Use a VM console for address changes. Confirm the current scope and DNS address with `ipconfig.exe /all`.

4. Follow [server address, domain DNS and DHCP setup](../../networking/docs/00-index.md#33-set-the-first-server-address). Confirm name resolution and time before joining CL01. Keep an installation image, initial settings and a tested recovery method. Use supported backups for directory state.

### 2. Expand only when a lesson needs it

| Segment and gateway | Systems and suggested starting RAM | Purpose |
|---|---|---|
| VLAN 10, 10.10.10.0/24, .1 | DC01 .10 and DC02 .11 (4 GB each), DHCP01 .12 (2 GB), FS01 .20 (2–4 GB), CA01 .30 and ADFS01 .40 (4 GB each), APP01 .60, NPS01 .70 (2 GB) | Directory and application services |
| VLAN 20, 10.10.20.0/24, .1 | CL01 and CL02 (4–6 GB each), DHCP .100–.180 | Workstations |
| VLAN 30, 10.10.30.0/24, .1 | WAP01 .10 and WEB01 .20 (2–4 GB each) | DMZ [separate network for outward-facing lab services]. Use a simulated external client |
| VLAN 40, 10.10.40.0/24, .1 | WEC01 .50 (4 GB) and Monitor01 .60 (8 GB starting budget) | Forwarding, Bindplane and Splunk. WEC01 was 10.10.10.50 in the small plan |
| VLAN 50, 10.10.50.0/24, .1 | Dedicated administration station | Restrict management sources |

RAM figures are planning estimates. Measure host swap, vCPU contention and storage time under load. Run DC01 and CL01 first, add FS01 for share access, DC02 for replication, CA01 for enrollment or ADFS01 plus APP01 for sign-in. Start WEC01 before the forwarding exercises. Simultaneous heavy roles can distort timing on a laptop.

In GNS3 use separate isolated switches with routed interfaces, or switch access ports plus an 802.1Q trunk with tagged router subinterfaces. Put one .1 gateway on each segment. Configure DHCP relay only on the client-facing router interface. For Cisco IOS in that interface's configuration the helper is `ip helper-address 10.10.10.12` if DHCP01 is the active server. Substitute .10 when DC01 is still serving leases. Verify with `show ip interface brief`, `show ip route` and `show ip interface`. Check permitted helper protocols on the actual router image.

### 3. Stage the second scope

On the authorized DHCP server under a DHCP administrator, inspect `Get-DhcpServerv4Scope` first. Create a **new inactive** scope only if the client segment is unused. Existing scopes require a separate change review.

```powershell
$server = 'DHCP01.lab.example'
$scope = '10.10.20.0'
$existing = @(Get-DhcpServerv4Scope -ComputerName $server -ErrorAction Stop)
if ($existing.ScopeId -contains [ipaddress]$scope) { throw 'Review existing scope.' }
Add-DhcpServerv4Scope -ComputerName $server -Name 'Lab VLAN 20' -StartRange 10.10.20.100 -EndRange 10.10.20.180 -SubnetMask 255.255.255.0 -State InActive -ErrorAction Stop
Set-DhcpServerv4OptionValue -ComputerName $server -ScopeId $scope -Router 10.10.20.1 -DnsDomain 'lab.example' -DnsServer 10.10.10.10
Get-DhcpServerv4OptionValue -ComputerName $server -ScopeId $scope
```

Confirm the relay address points to the correct server, the route exists both ways, clients receive only internal AD resolvers and no competing server answers. In DHCP Manager activate just this scope. Move CL02 first using the console. Check the lease, gateway, DNS suffix, DC discovery and a test share before moving CL01. Leave the old path intact until checks pass. For rollback return the pilot to its old virtual switch, renew there and deactivate only the unused new scope. If moving WEC01, update DNS, route limits, authorized addresses and collector health first.

### 4. Find the failing hop

```powershell
Get-NetAdapter
Get-NetAdapterBinding -Name 'Ethernet' | Where-Object Enabled
Get-NetIPConfiguration
Get-NetConnectionProfile
Get-NetRoute -AddressFamily IPv4 | Sort-Object DestinationPrefix, RouteMetric
Get-NetRoute -AddressFamily IPv6 | Select-Object -First 8
Find-NetRoute -RemoteIPAddress 10.10.10.10
Get-NetNeighbor -AddressFamily IPv4
Resolve-DnsName -Type SRV _ldap._tcp.dc._msdcs.lab.example
Test-NetConnection DC01.lab.example -Port 389 -InformationLevel Detailed
nltest.exe /dsgetsite
```

A /24 keeps the first 24 address bits as the network. CL02 resolves the gateway's address with ARP for remote IPv4 traffic. IPv6 uses Neighbor Discovery. Longest matching prefix wins before metric. A default route is the fallback. For a static route exercise preview `New-NetRoute -DestinationPrefix 10.10.40.0/24 -InterfaceAlias Ethernet -NextHop 10.10.20.1 -PolicyStore ActiveStore -WhatIf` on VLAN 20. A working default gateway already provides this path when the router knows the destination.

Network Location Awareness and domain detection influence the firewall profile. Check DNS and domain connectivity if DomainAuthenticated is missing. A failed ping may mean ICMP filtering. A successful TCP test proves a transport connection only. Inspect the [protocol table](../../networking/docs/00-index.md#65-map-requests-to-the-right-destination) before testing an application.

### 5. Decision points in DNS and DHCP

| Decision | Configure and verify |
|---|---|
| Name ownership | A primary zone is writable. An AD-integrated zone can have multiple writable DCs. A secondary receives a read-only transfer. A stub maintains the information needed to find authoritative servers. Delegate a child at the parent with its NS records and required address glue |
| Resolver path | The client asks recursively. The server checks authoritative data and cache, then may forward or follow iterative referrals from root hints. Use conditional forwarding for an agreed namespace. Keep client resolvers on domain DNS. Split DNS can give internal clients an internal answer and outside clients the proxy address |
| Record types | A/AAAA hold IPv4/IPv6, PTR reverses an address, CNAME aliases another name, NS points to a nameserver, SOA carries authority and timing, MX directs mail, SRV locates services, TXT stores text and CAA names allowed certificate issuers. Check server and tooling support for record types |
| Protection | Secure dynamic updates check who may change an AD record. DNSSEC validates signed answers. DNS over HTTPS protects a resolver connection. They solve different problems. Confirm effective resolver policy and expected visibility before enabling encrypted DNS |
| Old data | Aging uses no-refresh and refresh periods. Scavenging removes eligible stale records when enabled. Compare record timestamps with lease length before enabling cleanup. Keep transfer peers restricted to approved secondaries |
| Address policy | An exclusion withholds addresses. A reservation associates an address with a client ID. A DHCP policy selects options based on conditions. A superscope groups logical scopes on a shared physical network. Routed segments normally use separate scopes and relay |
| Renewal | Discover, Offer, Request, Acknowledge is initial IPv4 allocation. A lease generally attempts renewal at T1, then rebinding at T2. Client requests can be unicast. Check server identifier and times before calling a missing broadcast an error |
| Availability | DHCP failover pairs IPv4 scopes in load balance or hot standby mode. Verify partner state, time and replication of changed options. Use consistent dedicated DNS update credentials where needed. DHCPv6 uses different exchanges and ports. IPv6 default routers come from router advertisements |

### 6. Observe one change

In DNS Manager inspect the lab zone's type, dynamic updates, replication scope and transfer settings. Compare `Get-DnsServerZone`, `Get-DnsServerForwarder`, `Get-DnsServerRootHint` and `Get-DnsServerQueryResolutionPolicy`. Query the same test record against each active DC, then compare cached answers with `Get-DnsClientCache`. A hosts file or application resolver can change the client result.

In DHCP Manager inspect lease duration, exclusions, reservations, policies, DNS settings and failover on both partners. Check `Get-DhcpServerv4DnsSetting -ScopeId $scope` on DHCP01. A client can obtain an IP while the service fails to update a record it does not own. Match actual client ID, lease interval and update result in [DNS logs](../../logging/docs/00-index.md#617-dns-changes-queries-and-debug-files) · [DHCP logs](../../logging/docs/00-index.md#618-dhcp-lease-and-configuration-logging). Conflict and declined addresses require checking static assignments, competing servers and exclusions. See [restore testing](../../recovery/docs/01-restore-drills.md) before changing the database.

## Verify

- The lab network is isolated from the home or office LAN.
- Only one intended DHCP service answers the lab scope.
- Each VLAN has one gateway and the correct systems attached.
- DHCP relay points to the correct server and routes exist both ways.
- Clients receive only internal AD resolvers and no competing server answers.
- A pilot client move is verified with lease, gateway, DNS suffix, DC discovery and a test share.
- DNS and DHCP changes are observed in the appropriate logs.

## Troubleshooting

| Symptom | Likely cause | First check |
|---|---|---|
| Client gets no address | Relay missing, scope inactive, or competing server | Check `ipconfig /all`, DHCP relay config, scope state, and `virsh net-list` |
| Client gets address but cannot resolve | Wrong DNS server or resolver path | Check `Get-NetIPConfiguration`, `Resolve-DnsName`, and DNS zone replication |
| Cross-VLAN traffic fails | Missing route, firewall, or relay | Check `Get-NetRoute`, `Find-NetRoute`, router config, and firewall profile |
| DHCP renewal fails | T1/T2 timing, unicast vs broadcast, or server identifier | Check lease times, server identifier, and packet capture |
| DNS record not updated | Client ID mismatch, secure updates, or scope DNS setting | Check `Get-DhcpServerv4DnsSetting`, client ID, and DNS zone settings |
| DomainAuthenticated missing | DNS or domain connectivity issue | Check DNS resolution, DC discovery, and `nltest /dsgetsite` |

## References

- [Windows service ports](https://learn.microsoft.com/en-us/support/windows-server/networking/service-overview-and-network-port-requirements) · Microsoft
- [DHCP failover](https://learn.microsoft.com/en-us/windows-server/networking/technologies/dhcp/dhcp-failover) · Microsoft
- [DHCP scopes](https://learn.microsoft.com/en-us/windows-server/networking/technologies/dhcp/dhcp-scopes) · Microsoft
- [DNS dynamic updates](https://learn.microsoft.com/en-us/windows-server/networking/dns/dynamic-update) · Microsoft
- [Encrypted DNS clients](https://learn.microsoft.com/en-us/windows-server/networking/dns/doh-client-support) · Microsoft
- [DNSSEC](https://learn.microsoft.com/en-us/windows-server/networking/dns/dnssec-overview) · Microsoft
- Continue with [Investigation workbook](19-investigation-workbook.md).
- [Windows course map](../../overview/docs/01-course-map.md) · [Windows logging book](../../logging/docs/00-index.md)