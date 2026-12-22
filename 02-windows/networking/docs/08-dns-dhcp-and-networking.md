# DNS, DHCP and time

[KVM and GNS3](../../labs/docs/20-enterprise-network.md) · [Ports and capture](09-protocols.md)

[Trace a DNS lookup](../../logging/docs/README.md#617-dns-changes-queries-and-debug-files) and [follow a DHCP lease](../../logging/docs/README.md#618-dhcp-lease-and-configuration-logging) on the client and server.

> **Status:** draft · **Last tested:** pending Windows lab · **Applies to:** Windows Server 2022 and Windows 11

## Start on one computer

A **listener** is a program waiting for a connection. The address `127.0.0.1` means this computer. A **port** is a number selecting a service. In Windows PowerShell 5.1, run the [local connection exercise](https://github.com/ajettesla/infra-handbook/blob/main/02-windows/networking/scripts/Test-LocalConnection.ps1) from your repository folder.

```powershell
.\02-windows\networking\scripts\Test-LocalConnection.ps1
```

Expect one listener, a connection shown from both ends, a reply of `reports-ok` and a cleanup check. The address never leaves your machine. This exercise needs no domain, router or firewall changes.

To inspect the selected route [path Windows plans to use], try the [read-only helper](https://github.com/ajettesla/infra-handbook/blob/main/02-windows/networking/scripts/Get-LabPath.ps1). It accepts a single IP address. It makes no connection.

```powershell
.\02-windows\networking\scripts\Get-LabPath.ps1 -Destination 127.0.0.1
```

## Goal

Configure a lab network and verify name resolution, lease assignment, DC discovery and time sources.

## Prerequisites

- An isolated VM switch and a single intended DHCP service. Complete the AD guide before domain authorization.
- [Windows lab overview](../../overview/docs/00-index.md) and [Registry, services and scheduled tasks](../../registry/docs/07-registry-services-and-tasks.md).

## Steps

A packet has to reach a server before credentials matter. A client with a working public website can still fail every domain join if its DNS resolver cannot locate the domain. Establish four facts on every VM first.

```powershell
Get-NetAdapter | Select-Object Name, Status, MacAddress, LinkSpeed
Get-NetIPConfiguration
Get-NetRoute -AddressFamily IPv4 | Sort-Object DestinationPrefix, RouteMetric
Get-DnsClientServerAddress
Get-NetConnectionProfile
ipconfig.exe /all
```

The prefix /24 puts 10.10.10.10 and 10.10.10.101 on the same IPv4 network. The sender resolves the next hop's link address through ARP. For a different network it normally sends to R1. A more specific route beats the default route. IPv6 uses neighbor discovery. Do not disable IPv6 as a general DNS fix. An address in 169.254.0.0/16 on a DHCP-configured client often means it did not obtain a lease. A ping failure alone can mean ICMP is blocked.

### 1. Static server address

On DC01 in `ncpa.cpl` → correct adapter → Properties → IPv4, set 10.10.10.10, mask 255.255.255.0, gateway 10.10.10.1 and preferred DNS 10.10.10.10 for the first DC hosting DNS. Use the VM console. Confirm no other VM uses the address. During initial setup external lookups may wait for DNS installation. Once available, configure all domain members to use internal AD-aware DNS. Add 10.10.10.11 only after DC02 is serving the zones. Public resolvers belong behind appropriate server forwarders, not as alternate AD client resolvers.

Create the first forest following [AD DS](../../active-directory/docs/09-active-directory.md) before the remaining domain-dependent steps. Use one DHCP server and the same switch initially.

### 2. A DHCP exchange

Discover asks for a server. Offer proposes an address. Request tells servers which offer the client selected. Acknowledgement supplies a lease [a time-limited address assignment] and options. DHCPv4 uses UDP 67 at the server and 68 at the client. At renewal a client normally tries its current server first, then broadcasts later if renewal fails. A reservation associates a client identifier with a known address. An exclusion removes addresses from dynamic allocation. Keep static servers outside the pool.

#### Build the scope on DHCP01

Join DHCP01 to the domain first using its static .12 address. In Server Manager install DHCP Server with management tools. Complete the post-install task for security groups and authorization using a suitably delegated account. Alternatively use the commands below for role installation, domain authorization and scope configuration. Complete any outstanding server post-install tasks. Do not duplicate an existing authorization.

```powershell
Install-WindowsFeature DHCP -IncludeManagementTools
Add-DhcpServerInDC -DnsName 'dhcp01.lab.example' -IPAddress 10.10.10.12
Get-DhcpServerInDC
Add-DhcpServerv4Scope -Name 'Lab clients' -StartRange 10.10.10.100 -EndRange 10.10.10.180 -SubnetMask 255.255.255.0 -State InActive
Set-DhcpServerv4OptionValue -ScopeId 10.10.10.0 -Router 10.10.10.1 -DnsServer 10.10.10.10 -DnsDomain lab.example
Get-DhcpServerv4OptionValue -ScopeId 10.10.10.0
Set-DhcpServerv4Scope -ScopeId 10.10.10.0 -State Active
Get-DhcpServerv4Binding
```

If using DC01 for the small lab, substitute its actual name and IP for the DHCP server identity. Use the DHCP console to verify the scope is active and authorized. Option 003 supplies the gateway, 006 the DNS servers and 015 the DNS suffix. Verify the server's interface binding. On CL01 choose automatic addressing and DNS. Run `ipconfig /renew` from its console. Check the **DHCP Server** field in `ipconfig /all` before accepting the result.

```powershell
Get-DhcpServerv4Lease -ScopeId 10.10.10.0 |
    Select-Object IPAddress, ClientId, HostName, AddressState, LeaseExpiryTime
Get-DhcpServerv4ScopeStatistics -ScopeId 10.10.10.0
Get-DhcpServerAuditLog
```

Convert a known test lease to a reservation through DHCP → IPv4 → Scope → Address Leases → Add to Reservation. Compare client identifier, not merely the displayed name. For a routed client subnet, create a separate nonoverlapping scope with that subnet's router and configure a DHCP relay on its gateway. Broadcasts do not normally cross a router. DHCP authorization controls participating Windows DHCP servers in AD. It cannot stop every other device answering on the switch.

DHCPv4 failover pairs two servers for supported scopes. Load balance splits client work. Hot standby holds a partner for failure. Check relationship state and configuration replication separately from lease synchronization. DHCPv6 behaves differently and uses different ports and scope mechanisms. Do not create two independent active overlapping pools.

#### Collect lease evidence

In `dhcpmgmt.msc` open IPv4 properties → General → Enable DHCP audit logging. Check Advanced and `Get-DhcpServerAuditLog` for location and limits. Read the file header under `%windir%\System32\dhcp` before parsing `DhcpSrvLog-*.log`. Files commonly rotate by weekday. Preserve before reuse. Collect these as text separately from the DHCP Server event channels. Record date convention, server time zone, IP, client identifier, host and transaction. A current lease is insufficient for attributing a week-old IP. Compare assignment, renewal, expiry or release and competing leases. Check DNS update failures separately.

### 3. DNS resolution and domain discovery

A Windows client can answer from its cache or hosts file before sending a query. A recursive resolver [server obtaining an answer for a client] checks its own zones, cache, conditional forwarders, general forwarders and applicable root hints. A negative answer may be cached. A zone is the part of the name tree managed by a server. An AD-integrated zone stores records in directory partitions and can replicate to other DNS DCs. A standard secondary receives a read-only transfer. A stub keeps information for locating authorities. A delegation assigns a child zone to another authority. A conditional forwarder directs queries for a suffix to specified resolvers.

| Record | Lab interpretation |
|---|---|
| A / AAAA | Host name to IPv4 / IPv6 |
| PTR | Reverse lookup to name. Can be missing or outdated. |
| SRV | Service target, port, priority and weight. Crucial for DC discovery. |
| CNAME | Alias. Consider the service's certificate and Kerberos SPN when using it. |
| SOA / NS | Zone authority information and authoritative name servers |
| MX / TXT / CAA | Mail routing, text assertions and restrictions on certificate issuance by participating CAs |

Open DNS Manager `dnsmgmt.msc` on DC01. Confirm forward zones for `lab.example` and forest locator data. Create a reverse lookup zone for 10.10.10 using AD integration and secure updates. Add a test A record `probe` for an unused lab address with its PTR. Configure approved forwarders on server Properties → Forwarders. Dynamic updates let clients or DHCP register records. Review record ownership when an update fails. Aging marks eligible dynamic data as stale, scavenging deletes eligible stale records. Review lease periods, refresh intervals and replication before scheduling cleanup.

```powershell
Resolve-DnsName -Name probe.lab.example -Type A -Server 10.10.10.10 -DnsOnly
Resolve-DnsName -Name 10.10.10.10 -Type PTR -Server 10.10.10.10
Resolve-DnsName -Name _ldap._tcp.dc._msdcs.lab.example -Type SRV
Resolve-DnsName -Name _kerberos._tcp.lab.example -Type SRV
Get-DnsClientCache
nltest.exe /dsgetdc:lab.example
```

A new reverse zone does not automatically backfill DC01's PTR. Query the probe address as a control. Inspect returned target names and resolve them too. An SRV response with an unreachable target still breaks discovery. DNSSEC validates signed DNS data. DNS over HTTPS protects the resolver connection. Neither fixes a missing private zone.

#### Observe configuration and query traffic separately

In Event Viewer → Applications and Services Logs → Microsoft → Windows → DNS-Server inspect Audit. For a short lab use View → Show Analytic and Debug Logs → Analytical → Properties → Enable logging. Set a bounded size and review the warning before changing trace state. Record a precise time, create a uniquely named temporary A record, query it from CL01 against DC01, then remove only that record. Expect changes in Audit and packet activity in Analytical. A cache hit on CL01 can explain no server query. The analytical data can be ETL. Confirm collector support before relying on it. DNS Manager → Server Properties → Debug Logging is a separate packet-oriented text facility. Select limited directions and types for brief diagnostics, then restore settings.

### 4. Time and port checks

Domain members normally follow the AD time hierarchy. The root forest PDC emulator [DC responsible for key domain coordination tasks] needs a reliable time source. Compare guest integration time and the domain source before forcing synchronization. `w32tm /query /source`, `w32tm /query /status` and `w32tm /monitor` help distinguish clock error from SIEM delay.

| Purpose | Typical destination ports |
|---|---|
| DNS, Kerberos, password change | TCP/UDP 53, 88, 464 respectively |
| LDAP, LDAP over TLS, global catalog | TCP 389, 636, 3268, 3269. UDP 389 can participate in discovery. |
| Time, SMB | UDP 123, TCP 445 |
| RPC | TCP 135 endpoint mapper followed by negotiated ports, often TCP 49152–65535 on modern systems |
| AD Web Services, WinRM, RDP | TCP 9389, TCP 5985/5986, TCP and potentially UDP 3389 |

These are troubleshooting clues. Limit rules to required paths and roles. `Test-NetConnection DC01.lab.example -Port 389` tests TCP reachability. It cannot verify an LDAP bind, a UDP query or Kerberos ticket issuance.
### 5. Distinguish name discovery, web proxy and transport failures

A short name like `FS01` can be expanded using a DNS suffix search list. Depending on the application and policy, local resolution can also involve LLMNR [link-local multicast name resolution] or older NetBIOS naming. mDNS [multicast DNS] supports local service discovery, commonly under .local. These mechanisms have different clients and scope. Disabling one does not automatically disable the others. Use fully qualified names in controlled domain tests to remove ambiguity.

```powershell
Get-DnsClientGlobalSetting
Get-DnsClient | Select-Object InterfaceAlias, ConnectionSpecificSuffix, RegisterThisConnectionsAddress
Get-Content "$env:SystemRoot\System32\drivers\etc\hosts"
Resolve-DnsName FS01.lab.example -Type A -DnsOnly -NoHostsFile
Test-NetConnection FS01.lab.example -Port 445 -InformationLevel Detailed
Get-NetNeighbor -AddressFamily IPv4
netsh.exe winhttp show proxy
```

Compare the explicit DNS result with the target address used by the application. A hosts entry or proxy can explain a mismatch. For managed networks evaluate **Computer Configuration → Administrative Templates → Network → DNS Client → Turn off multicast name resolution** after confirming DNS coverage. Capture before and after traffic only on the private lab segment. Never assume an absence in the DNS server log proves the client did not resolve the name.

A browser can use the user's Internet settings while a service uses WinHTTP or an application-specific proxy. WPAD [automatic web proxy discovery] can supply a PAC [script selecting proxies for destinations]. A service running as LocalSystem has a different user context. If browser access works but an update agent fails, compare proxy source, bypass list, service identity, certificate store and destination. HTTP 407 points to proxy authentication. HTTP 401 usually comes from the target authentication path. A TLS failure can occur before either response.

Schannel is a Windows TLS provider. Inspect System records from Schannel around the precise test time. Event details may indicate a handshake failure, incompatible negotiated parameters or certificate issue. Some applications use their own TLS implementation. For more detail on an isolated lab host, check the DWORD `EventLogging` in `HKLM\SYSTEM\CurrentControlSet\Control\SecurityProviders\SCHANNEL`. Record whether it was previously absent. The documented flags select errors (1), warnings (2) and informational/success records (4), combined when needed. A change requires restart. Restore the original state and plan the restart. Do not change allowed TLS versions as a logging shortcut.

A firewall allows or blocks a connection. IPsec [network-layer authentication and optional encryption] can additionally require a trusted peer. In `wf.msc` examine Connection Security Rules as well as inbound and outbound rules. `Get-NetIPsecMainModeSA` and `Get-NetIPsecQuickModeSA` show negotiated security associations [agreed protection parameters] when present. A connection can fail even with a matching port allow rule if IPsec requires a peer that cannot authenticate.

### 6. DHCP versus static configuration on Windows

Use `Get-NetIPConfiguration` and save adapter name, address state, route and DNS servers before changing anything. For a new private VM with a single unconfigured lab NIC, a console and no existing default gateway, the following is an alternative to the properties dialog. This example is for FS01 only. Replace the alias after checking it. Never run it on DC01 or through your only remote connection.

```powershell
$nic=Get-NetAdapter -Name 'Ethernet' -ErrorAction Stop
Get-NetIPConfiguration -InterfaceIndex $nic.ifIndex
# Confirm this is the intended new adapter with no competing static settings
New-NetIPAddress -InterfaceIndex $nic.ifIndex -IPAddress 10.10.10.20 -PrefixLength 24 -DefaultGateway 10.10.10.1
Set-DnsClientServerAddress -InterfaceIndex $nic.ifIndex -ServerAddresses 10.10.10.10
Get-NetIPConfiguration -InterfaceIndex $nic.ifIndex
```

To return a test client to DHCP, use the IPv4 properties dialog to select automatic address and automatic DNS, remove only superseded manual settings and verify the new lease and gateway. DHCP addressing and DNS source are separate choices. A stale manual DNS override can survive an otherwise successful address renewal.

## Verify

Identify the responding DHCP server and resolve both the LDAP SRV record and its target address.

## Troubleshooting

| Symptom | Likely cause | Fix |
|---|---|---|
| Internet works but domain join fails | Client uses public DNS | Point the client to the internal AD DNS server and repeat discovery. |
| No DNS query in the server log | Cached answer or different resolver | Use a unique test name and explicitly select the server. |

## References

- Continue with [Active Directory and Group Policy](../../active-directory/docs/09-active-directory.md).
- [Install and Configure DNS Server on Windows Server](https://learn.microsoft.com/en-us/windows-server/networking/dns/quickstart-install-configure-dns-server) · Microsoft
- [Get-DnsServerDiagnostics (DnsServer)](https://learn.microsoft.com/en-us/powershell/module/dnsserver/get-dnsserverdiagnostics?view=windowsserver2025-ps) · Microsoft
- [Install and configure DHCP Server on Windows Server](https://learn.microsoft.com/en-us/windows-server/networking/technologies/dhcp/quickstart-install-configure-dhcp-server) · Microsoft
- [Guidance for troubleshooting DHCP - Windows Server](https://learn.microsoft.com/en-us/troubleshoot/windows-server/networking/troubleshoot-dhcp-guidance) · Microsoft
- [DHCP failover in Windows Server](https://learn.microsoft.com/en-us/windows-server/networking/technologies/dhcp/dhcp-failover) · Microsoft
- [Configure firewall for AD domain and trusts - Windows Server](https://learn.microsoft.com/en-us/troubleshoot/windows-server/active-directory/config-firewall-for-ad-domains-and-trusts?web=1) · Microsoft
- [Windows Time Service Tools and Settings](https://learn.microsoft.com/en-us/windows-server/networking/windows-time-service/windows-time-service-tools-and-settings) · Microsoft
- [Enable DNS Logging and Diagnostics in Windows Server](https://learn.microsoft.com/en-us/windows-server/networking/dns/dns-logging-and-diagnostics) · Microsoft
- [Troubleshoot problems on the DHCP server](https://learn.microsoft.com/en-us/windows-server/troubleshoot/troubleshoot-problems-on-dhcp-server) · Microsoft
- [ADMX_DnsClient Policy CSP](https://learn.microsoft.com/en-us/windows/client-management/mdm/policy-csp-admx-dnsclient) · Microsoft
- [netsh winhttp](https://learn.microsoft.com/en-us/en/windows-server/administration/windows-commands/netsh-winhttp) · Microsoft
- [Windows Firewall](https://learn.microsoft.com/en-us/windows/security/operating-system-security/network-security/windows-firewall) · Microsoft
- [Enable Schannel event logging in Windows - Internet Information Services](https://learn.microsoft.com/en-us/troubleshoot/developer/webapps/iis/health-diagnostic-performance/enable-schannel-event-logging) · Microsoft
