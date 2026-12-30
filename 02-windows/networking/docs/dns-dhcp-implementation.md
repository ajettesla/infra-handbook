# 09.03 — DNS and DHCP client/server implementation

[← 09.02 Transport and capture](transport-capture.md) · [Reading order](../../09-networking/README.md) · [09.04 Firewall and VPN →](firewall-vpn-routing.md)

**Prerequisites:** the private Windows Server DNS and DHCP lab in [Parts 4 and 5](networking.md#part-4-names-and-directory-services). Learn name resolution before Active Directory. Client commands work on Windows 11; server cmdlets require the roles or RSAT modules. Changes below are only for the designated disposable lab. Live validation pending.

## 1. DNS is a distributed database, not just IP lookup

A stub resolver is the client-side component that asks a configured recursive resolver for an answer. That resolver can answer from cache, an authoritative local zone or another resolver. When resolving an external name without forwarding, it can follow referrals from root to top-level domain to an authoritative server. Authoritative servers hold zone data; they do not need to recurse to answer questions about their zones.

```mermaid
sequenceDiagram
    participant A as Application
    participant C as Windows DNS client
    participant R as Recursive resolver
    participant ROOT as Root
    participant T as TLD
    participant Z as Authoritative server
    A->>C: Resolve name
    C->>R: Recursive query
    Note over R: Cache miss, no local zone or forwarder
    R->>ROOT: Ask about name
    ROOT-->>R: TLD referral
    R->>T: Ask about name
    T-->>R: Authoritative referral
    R->>Z: Ask for record
    Z-->>R: Answer + TTL
    R-->>C: Cached answer
    C-->>A: Address
```

A domain namespace is a tree of names; a zone is the administrative portion hosted by a server. Delegation at a child zone uses NS records and sometimes glue addresses so resolvers can locate authoritative servers. A Windows AD-integrated zone stores data in Active Directory rather than only a conventional zone file; writable DCs hosting the zone can update it, and replication scope matters.

| Type | Purpose | Example |
|---|---|---|
| A / AAAA | IPv4 / IPv6 address | fs01.lab.example → 10.10.10.20 |
| CNAME | Alias to canonical name | reports → fs01.lab.example |
| PTR | Reverse address-to-name | 20.10.10.10.in-addr.arpa → fs01 |
| NS | Authoritative nameserver | lab.example → dc01 |
| SOA | Zone authority, serial and timers | Primary server, serial, refresh |
| SRV | Service discovery with priority, weight and port | _ldap._tcp.dc._msdcs.lab.example |
| MX | Mail exchanger with preference | Mail server |
| TXT | Application-defined text | Verification records |

TTL (time to live) controls cache lifetime. A negative answer such as NXDOMAIN can also be cached; creating the missing record does not immediately erase an existing negative cache. SERVFAIL means resolution failed (for example upstream failure), whereas NOERROR with an empty answer can mean the name exists but requested record type is absent.

### 1.1 Inspect client resolution step by step

```powershell
Get-DnsClient
Get-DnsClientServerAddress
Get-DnsClientGlobalSetting
Get-DnsClientCache
Get-DnsClientNrptPolicy
ipconfig.exe /displaydns
Resolve-DnsName -Name 'fs01.lab.example' -Type A
Resolve-DnsName -Name 'fs01.lab.example.' -Type A -Server 10.10.10.10 -DnsOnly
Resolve-DnsName -Name 'lab.example' -Type SOA -Server 10.10.10.10 -DnsOnly -TcpOnly
Resolve-DnsName -Name '_ldap._tcp.dc._msdcs.lab.example' -Type SRV -Server 10.10.10.10 -DnsOnly
```

| Option | Meaning |
|---|---|
| `-Name` | Query owner name; trailing dot makes it absolute |
| `-Type` | Specific RR type, e.g. A, AAAA, SRV, PTR, SOA |
| `-Server` | Query designated resolver for comparison |
| `-DnsOnly` | Restrict resolution to DNS, not LLMNR or NetBIOS |
| `-NoHostsFile` | Do not use local hosts file |
| `-CacheOnly` | Inspect client cache without remote query |
| `-TcpOnly` | Use TCP DNS |
| `-NoRecursion` | Request non-recursive query; server may return referral |

Check `C:\Windows\System32\drivers\etc\hosts` for local overrides and connection-specific suffixes for short names. NRPT (Name Resolution Policy Table) can direct name-specific resolution, including VPN scenarios. Applications may use their own resolver or DNS over HTTPS (DoH); check OS and application policy. DoH encrypts DNS transport but does not make a false response trustworthy. DNSSEC provides validation of signed DNS data, not encryption.

```powershell
nslookup.exe -type=SRV _ldap._tcp.dc._msdcs.lab.example 10.10.10.10
nslookup.exe -type=SOA lab.example 10.10.10.10
nslookup.exe
```

Inside interactive nslookup, enter `server 10.10.10.10`, `set type=AAAA`, a name, then `exit`. Unlike normal application resolution, nslookup is a direct DNS diagnostic and does not establish that hosts-file/cache/other client behavior matches. DNS commonly uses UDP/53; truncated replies may trigger TCP retry. TCP/53 is also essential for zone transfers and large replies; allow appropriate paths, not arbitrary DNS exposure.

## 2. DNS server architecture and configuration stores

```powershell
Get-Service -Name DNS
Get-DnsServerZone
Get-DnsServerForwarder
Get-DnsServerRootHint
Get-DnsServerRecursion
Get-DnsServerDiagnostics
Get-DnsServerResourceRecord -ZoneName 'lab.example'
```

| Zone type | Storage/behavior |
|---|---|
| File-backed primary | Writable zone file, typically under DNS server directory |
| AD-integrated primary | Directory partitions; secure dynamic updates available |
| Secondary | Read-only copy received via authorized transfer (AXFR/IXFR) |
| Stub | Essential authority records to find a zone's servers |
| Conditional forwarder | Send matching names to specified resolvers, optionally stored in AD |
| Reverse | in-addr.arpa (IPv4) / ip6.arpa (IPv6), PTR records |

Forwarding all names and conditional forwarding are distinct. A server with recursion disabled answers authoritative questions but does not perform ordinary recursion. Restrict zone transfers to designated peers. A split namespace can present different answers internally and externally. Do not configure domain clients with arbitrary public resolvers as a secondary DNS server: AD location depends on internal SRV and zone data.

### 2.1 Command structure

| Action | Server cmdlet and major parameters |
|---|---|
| Create standalone zone | `Add-DnsServerPrimaryZone -Name ... -ZoneFile ... -DynamicUpdate None` |
| Create directory-integrated zone | `Add-DnsServerPrimaryZone -Name ... -ReplicationScope Domain` (AD prerequisite) |
| Create A record | `Add-DnsServerResourceRecordA -ZoneName ... -Name ... -IPv4Address ... -TimeToLive ...` |
| Create alias | `Add-DnsServerResourceRecordCName -ZoneName ... -Name ... -HostNameAlias ...` |
| Read record types | `Get-DnsServerResourceRecord -ZoneName ... -RRType A` |
| Edit record | `Set-DnsServerResourceRecord -NewInputObject ... -OldInputObject ... -ZoneName ...` |
| Delete exact record | `Remove-DnsServerResourceRecord -ZoneName ... -InputObject ...` |
| Conditional forwarder | `Add-DnsServerConditionalForwarderZone -Name ... -MasterServers ...` |
| Manage aging | `Get-DnsServerZoneAging`, `Set-DnsServerZoneAging` |
| DNS diagnostics | `Get-DnsServerDiagnostics`, `Set-DnsServerDiagnostics` |

Dynamic updates are separate from query access. A client or DHCP server finds a writable authoritative zone via SOA, then updates eligible records. AD-integrated secure updates authenticate the updater and check directory permissions on the record. A pre-existing record owned by another security identity can prevent updates. Configure DHCP DNS update credentials using a dedicated least-privilege account according to domain design; never place credentials into scripts/log exports. Aging tracks eligible dynamic record timestamps and scavenging removes stale records under configured policy. Static records generally do not age automatically; review current intervals before enabling cleanup.

### 2.2 Lab — build and remove an isolated authoritative zone

On the private DNS server, use a unique file-backed `.test` zone. Do not alter lab.example, default forwarding, or production AD zones.

```powershell
$zone = 'net-' + ([guid]::NewGuid().ToString('N').Substring(0,12)) + '.test'
if (Get-DnsServerZone -Name $zone -ErrorAction SilentlyContinue) { throw 'Zone exists' }
$created = $false
try {
    Add-DnsServerPrimaryZone -Name $zone -ZoneFile ($zone + '.dns') -DynamicUpdate None -ErrorAction Stop
    $created = $true
    Add-DnsServerResourceRecordA -ZoneName $zone -Name 'host' -IPv4Address '10.10.10.20' -TimeToLive (New-TimeSpan -Minutes 2)
    Add-DnsServerResourceRecordCName -ZoneName $zone -Name 'alias' -HostNameAlias ("host." + $zone + '.')
    Get-DnsServerResourceRecord -ZoneName $zone |
        Format-Table HostName, RecordType, TimeToLive, RecordData
    Resolve-DnsName -Name ("host." + $zone) -Server 127.0.0.1 -Type A -DnsOnly
    Resolve-DnsName -Name ("alias." + $zone) -Server 127.0.0.1 -Type A -DnsOnly
    Read-Host "Query host.$zone from CL01 using DC01, then press Enter"
} finally {
    if ($created) { Remove-DnsServerZone -Name $zone -Force }
}
Get-DnsServerZone -Name $zone -ErrorAction SilentlyContinue
```

Expected A answer is `10.10.10.20`, alias points to host; the record need not correspond to a running application. Check server audit before and after deletion (see section 4). Confirm only the unique zone was removed. Client cache may retain the answer temporarily; do not clear all shared caches. If a command failed after a partial create, inspect the exact unique zone and remove it only if it is yours.

## 3. DHCP assigns configuration, not trust

DHCPv4 commonly uses UDP/67 server and UDP/68 client. A client initially lacks an address and can broadcast a Discover. The Offer proposes an address and options; Request identifies the selected proposal; ACK commits the lease (NACK rejects the request). DHCP is not merely a single broadcast; renewals can be unicast. A relay forwards requests across layer-3 boundaries and sets gateway-address information (giaddr) to identify the client subnet; relay agent information (option 82) may supply circuit information for policy.

```mermaid
sequenceDiagram
    participant C as DHCP client
    participant R as Relay (if remote subnet)
    participant S as DHCP server
    C->>R: Discover, transaction ID
    R->>S: Forward with giaddr
    S-->>R: Offer address + options
    R-->>C: Offer
    C->>R: Request
    R->>S: Selected server and address
    S-->>R: ACK or NACK
    R-->>C: Lease result
    Note over C,S: Later renew / rebind / expire
```

Transaction ID correlates messages; client identifier may differ from displayed MAC. Offered address, requested IP, server identifier and lease time identify negotiation. Typically T1 occurs at 50% of lease (renew with original server), T2 at 87.5% (rebind with any suitable server) unless configured differently. If lease expires, address cannot continue in normal use. DHCPv6 has different message structure (Solicit/Advertise/Request/Reply), identifiers DUID/IAID, and UDP 546/547; IPv6 default gateway comes from router advertisements.

### 3.1 Scopes, options and policies

A DHCPv4 scope defines the served subnet and address pool. Exclusion prevents allocation of addresses in a range; a reservation assigns a selected address to a specific client identifier. An active lease records allocation; a reservation is not proof its client is online.

| Option ID | Configuration |
|---|---|
| 1 | Subnet mask |
| 3 | Router |
| 6 | DNS servers |
| 15 | DNS domain name |
| 51 | Lease time |
| 53 | DHCP message type |
| 54 | Server identifier |
| 58 / 59 | T1 / T2 timers |
| 61 | Client identifier |
| 82 | Relay agent information |

Server options provide defaults, scope options override applicable server values, and reservation-specific values are more specific. Policy-based assignment adds condition and processing-order decisions (scope and server policies, classes); inspect matching policy and effective returned options, rather than assuming one flat option list.

```powershell
Get-Service -Name DHCPServer
Get-DhcpServerInDC
Get-DhcpServerv4Scope
Get-DhcpServerv4ScopeStatistics
Get-DhcpServerv4OptionValue
Get-DhcpServerv4OptionValue -ScopeId 10.10.10.0
Get-DhcpServerv4ExclusionRange -ScopeId 10.10.10.0
Get-DhcpServerv4Reservation -ScopeId 10.10.10.0
Get-DhcpServerv4Lease -ScopeId 10.10.10.0
Get-DhcpServerv4Policy -ScopeId 10.10.10.0
Get-DhcpServerv4Failover
Get-DhcpServerv4DnsSetting -ScopeId 10.10.10.0
Get-DhcpServerAuditLog
```

| Task | Principal cmdlet and parameters |
|---|---|
| New inactive scope | `Add-DhcpServerv4Scope -Name ... -StartRange ... -EndRange ... -SubnetMask ... -State InActive` |
| Set router/DNS | `Set-DhcpServerv4OptionValue -ScopeId ... -Router ... -DnsServer ... -DnsDomain ...` |
| Exclude addresses | `Add-DhcpServerv4ExclusionRange -ScopeId ... -StartRange ... -EndRange ...` |
| Reserve | `Add-DhcpServerv4Reservation -ScopeId ... -IPAddress ... -ClientId ... -Name ...` |
| Remove reservation | `Remove-DhcpServerv4Reservation -IPAddress ...` |
| Activate/deactivate | `Set-DhcpServerv4Scope -ScopeId ... -State ...` |
| Inspect failover | `Get-DhcpServerv4Failover` (IPv4 failover partners, state, mode, scopes) |
| Export configuration | `Export-DhcpServer -File ... -Leases`; protect output and verify restore in a separate lab |

AD authorization for Windows DHCP servers is administrative control; it does not cryptographically validate all DHCP packets. Switch DHCP snooping and controlled relay/uplink paths reduce rogue-server exposure. Failover synchronizes partner lease state and can balance load or operate hot standby; it is not a generic DHCPv6 solution and does not remove the need for backup and configuration validation.

### 3.2 Lab — compare a client's actual lease with server configuration

Do this first without changing the server. At CL01:

```powershell
ipconfig.exe /all
Get-NetIPInterface -AddressFamily IPv4
Get-DnsClientServerAddress -AddressFamily IPv4
Get-NetRoute -DestinationPrefix '0.0.0.0/0'
```

On DC01 query the actual address shown on CL01 (not an arbitrary existing lease):

```powershell
$clientIp = [ipaddress](Read-Host 'CL01 IPv4 lease address')
Get-DhcpServerv4Lease -IPAddress $clientIp |
    Format-List IPAddress, ScopeId, ClientId, HostName, AddressState, LeaseExpiryTime
Get-DhcpServerv4OptionValue -ScopeId 10.10.10.0
```

Compare the server's identifier, client ID, address, subnet, expiry and options with the client. Follow the main book reservation and inactive-scope exercises to configure a different allocation. For a renewal in an isolated VM console only, `ipconfig /renew "LAB"` (replace LAB with exact adapter name); do not release your management connection. Check `ipconfig /all` afterwards and server lease state. A renewal may not change DNS or IP.

## 4. DNS and DHCP event production and storage

```mermaid
flowchart LR
    A["DNS query / response"] --> B["DNS Analytical ETW channel"]
    C["DNS zone/record change"] --> D["DNS Audit channel"]
    E["DHCP lease allocation/renewal"] --> F["DHCP audit text files"]
    G["DHCP service/configuration events"] --> H["DHCP Windows Event channels"]
    B --> I["Select, collect, parse"]
    D --> I
    F --> I
    H --> I
```

| Source | Record | Meaning |
|---|---|---|
| DNS Server Audit | 513 / 514 | Zone deletion / zone settings updated |
| DNS Server Audit | 515 / 516 | Record creation / deletion |
| DNS Server Audit | 519 / 520 | Dynamic update records |
| DNS Server Analytical | 256 / 257 / 258 | Query received / successful response / failure response |
| DHCP audit CSV | 10 / 11 / 12 | New lease / renew / release (not Windows Event IDs) |
| DHCP audit CSV | 13 / 14 / 15 | Conflict / scope full / denied |

Discover available channels rather than assuming a workstation and server have the same providers.

```powershell
Get-WinEvent -ListLog '*DNS*' |
    Select-Object LogName, IsEnabled, RecordCount, MaximumSizeInBytes
Get-WinEvent -ListLog '*DHCP*' |
    Select-Object LogName, IsEnabled, RecordCount, MaximumSizeInBytes
Get-WinEvent -FilterHashtable @{
    LogName = 'Microsoft-Windows-DNSServer/Audit'
    Id = 513,514,515,516,519,520
    StartTime = (Get-Date).AddHours(-1)
} -MaxEvents 50
Get-DhcpServerAuditLog | Format-List *
```

Analytical logging is separate and may be high-volume. See [main Part 9](networking.md#part-9-network-evidence) for enablement, direct-channel query limitations and restoration. DHCP audit files typically live under `%SystemRoot%\System32\dhcp\DhcpSrvLog-*.log`; inspect actual audit configuration and each CSV header, not a fixed positional scheme. IPv6 audit files use a separate naming convention. Text rotation/overwrite, event-channel retention, forwarding and SIEM ingestion are distinct; read [log lifecycle](../../logging/docs/log-lifecycle.md). Retain DHCP timestamp, server, client identifier, assigned IP and action; correlate with DNS updates separately. One DNS audit event does not establish the same client's query history.

## 5. Diagnose the first failed step

| Symptom | Evidence-first investigation |
|---|---|
| DNS answer from old address | Compare explicit server, TTL, client cache and AD replication |
| DNS NXDOMAIN after record created | Negative cache vs authoritative zone; check exact owner/type |
| SRV record absent | DC DNS registration, correct AD-integrated zone and replication |
| A record updated but PTR missing | Reverse zone, DHCP/client update settings and record ACL |
| APIPA | Discover/offer on correct VLAN, relay, scope free addresses |
| Lease obtained, internet/domain inaccessible | Actual option 3/6/15, routes and internal DNS |
| DNS and DHCP audit not matching | Different producers, timing, identifiers and record types |

**References:** [DNS server module](https://learn.microsoft.com/en-us/powershell/module/dnsserver/) · [DNS client module](https://learn.microsoft.com/en-us/powershell/module/dnsclient/) · [Dynamic update troubleshooting](https://learn.microsoft.com/en-us/troubleshoot/windows-client/networking/troubleshooting-dns-dynamic-update-issues) · [DNS logging](https://learn.microsoft.com/en-us/windows-server/networking/dns/dns-logging-and-diagnostics) · [DHCP server module](https://learn.microsoft.com/en-us/powershell/module/dhcpserver/) · [DHCP server events](https://learn.microsoft.com/en-us/windows-server/networking/technologies/dhcp/dhcp-server-events) · [DHCP failover](https://learn.microsoft.com/en-us/windows-server/networking/technologies/dhcp/dhcp-failover)

[← 09.02 Transport and capture](transport-capture.md) · [09.04 Firewall and VPN →](firewall-vpn-routing.md)
