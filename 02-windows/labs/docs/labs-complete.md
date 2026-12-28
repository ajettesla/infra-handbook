# Windows Labs: Investigation Workbook and Enterprise Network Lab

**Chapter 23 — Integrated lab workbook**

[← 22 Backup and recovery](../../recovery/docs/recovery-complete.md) · [Course map](../../overview/docs/overview-complete.md#reading-order)

> **Status:** draft · **Applies to:** Windows Server 2022 and Windows 11

This chapter provides two lab exercises: an investigation workbook for testing complete workflows from authorized actions to events, and an enterprise network lab for building isolated virtual machines with routed VLANs.

## Part 1: Investigation Workbook

### Goal

Test a complete workflow from an authorized action to its local event, collected copy and detection.

### Prerequisites

- Use the earlier chapters to prepare the machines required by each selected exercise.
- [Windows lab overview](../../overview/docs/overview-complete.md) and [Additional server roles and cloud identity](../../server-roles/docs/server-roles-complete.md).

### Steps

These are repeatable lab plans, not recorded experimental results. Work through one row at a time. Do not mark an exercise passed until the evidence supports it. If a component is unavailable, record that as an untested dependency.

### 1. Keep a lab notebook

Copy this block into a new Markdown note for each experiment.

```text
Test ID and UTC start/end
OS edition, revision and role on each machine
Operator SID, test user SID, computer name and source IP
Expected decision and machine making it
Original policy, channel state and additional audit entry
Single configuration change and effective verification
Positive action and comparison action
Original event channel, provider, ID, version, record number
Important raw XML fields and missing fields
Collector, route, destination and timestamps
Rule result, competing explanation and follow-up evidence
Cleanup, restored settings and remaining items
```

Use unique marker values without real passwords or customer identifiers. Retain sensitive raw evidence separately with access controls.

### 2. Exercise sequence

| Exercise | Action | Evidence needed before proceeding |
|---|---|---|
| A · Inventory | Compare one local and one elevated shell on CL01. | Same or different SID, integrity and privileges explained. |
| B · Boot | Save work and restart the guest. | Boot time, startup service, last clean restart requester if recorded. |
| C · Storage | Extend only a new lab volume. | Before/after disk, partition and file sizes. Hash unchanged. |
| D · Process | Enable 4688 then separately command-line inclusion. | Show a process record and demonstrate field presence. Respect existing policy. |
| E · Registry | Change SampleLevel with a targeted audit entry. | Security 4657 with path, account, old and new values. |
| F · Automation | Run ChannelHealth manually then via Task Scheduler. | 4698 if configured, task instance completion and fresh CSV with intended identity. |
| G · Network | Obtain a lease and resolve a DC locator record. | DHCP server address, lease interval, DNS server and SRV target. |
| H · AD | Create a test user, groups and membership. | Actor and member SIDs, scope, writing DC and effective user token. |
| I · Directory auditing | Change the test user's description once. | 5136 attribute, previous and new values when available, one logical change counted. |
| J · Share | Read, then try writing a new file as the read group. | Separate authentication, share check and any file check. |
| K · Management | Query CIM from approved and unauthorized users. | Client, transport, namespace and actual result. Record absent events honestly. |
| L · Federation and PKI | Issue a test certificate, then sign into a configured relying application. | Distinct CA request ID, AD FS activity and application session. No invented link between unrelated certificates. |
| M · Collection | Deliver five individually marked commands. | Count per marker at source, collector and each SIEM. |
| N · Recovery | Restore a known file to an alternate folder. | Hash, ACL, normal-user access and measured recovery duration. |

### 3. Worked case 1 · Priya can read but cannot save

Assume FS01's share DACL grants Read while its NTFS DACL grants Modify through an additional group. Priya successfully reads a report and then tries to save a new file. Her editor reports Access denied.

1. Confirm `whoami /all` on CL01 in the actual user session. Compare `Get-SmbConnection`. The server may be using credentials established earlier.
2. Resolve the exact file server name and inspect `klist`. A cached CIFS ticket can explain no fresh 4769. Look for a 4624 type 3 at the beginning of the server session, not necessarily at the instant of the save.
3. On FS01 inspect `Get-SmbShareAccess Reports`. Read allows the first operation. Creation requires additional rights. A failed 5145 with the relative path and requested access can indicate the share denied a new operation before NTFS saw it.
4. Compare the NTFS Effective Access and the file SACL. No denied file system record is required for a request stopped at the share. Conversely, a share check can succeed while NTFS blocks the create. A 4656 failure under matching auditing can help there.
5. Decide whether the observed denial is intended. For the read-only exercise, it is. Changing permissions to “fix” this would break the requirement. If a writer role is approved, grant a separate group the required rights at both layers and test it independently.

### 4. Worked case 2 · ADFS 1203 is missing

Start with an actual failed credential check. A failed application authorization after a valid login is a separate case. Identify the farm node handling the request and confirm the time window against the proxy and RP. Check AD FS/Admin and Security separately. Verify Generate security audits, Application Generated failure auditing, the Federation Service failure checkbox and the audit level. Confirm a policy refresh preserved the settings.

If the raw Security record exists, export a single XML sample. Find the same computer, event time and provider in the receiver. A source XPath limited to Microsoft-Windows-Security-Auditing can exclude AD FS audit records in the same Security channel. Check whether the parser populated person and source IP fields before grouping. If a trusted proxy is the observed source, avoid a rule that treats the proxy as one person or device.

### 5. Worked case 3 · Write detection acceptance criteria

For a proposed rule that counts at least ten failed validations for the same account and source in ten minutes, use **synthetic rows** to check grouping without repeated sign-in failures. These are test expectations rather than recommended universal thresholds.

| Input within one evaluation interval | Expected interpretation |
|---|---|
| Nine distinct 1203 requests for Priya from 192.0.2.10 | Below the stated threshold |
| Ten distinct matching requests | One qualifying group if the fields are trusted |
| Nine requests plus a second copy of the ninth | Should remain nine after source duplicate handling |
| Ten names with one failure each from a single source | Different pattern. Review a separate many-user rule. |
| Ten failures with blank source | Data quality case. Do not group unknown sources into one artificial address. |
| Ten failures from one proxy for unrelated clients | Validate forwarded origin before attributing the cluster |
| Ten events spanning more than ten minutes with no qualifying ten-minute interval | Should not qualify under a rolling ten-minute design |

Decide whether the engine uses fixed or overlapping intervals. Test boundary times explicitly. Record how a retry, duplicated delivery, same name in a second domain and clock skew affect grouping. A legitimate password change can produce repeated failures from a stale job. Compare user agent, endpoint, caller, successful follow-up, service owner and previous behavior. Map only verified fields to YARA-L or SPL.

### 6. Worked case 4 · One DC edit, two records

A prior description “Support” becomes “Support East”. Two 5136 records may describe a value removed and a value added. Inspect the same DC, target ObjectGUID, attribute, actor and operation correlation value. Retain both rows as evidence. Report one logical modification if the identifiers support that interpretation. When correlation values are absent, mark time-based grouping as an inference [a conclusion drawn from incomplete evidence]. A second edit inside the same second could otherwise be merged incorrectly.

### 7. Worked case 5 · Collection delay with an outlier

A source says 10:00:00.800 UTC. Google ingestion says 10:00:02.100 UTC. The measured delay is 1.300 seconds. A Splunk index time stored as 10:00:00 would yield −0.800 seconds using the fractional source time. This is compatible with second precision. A delay of minus two hours needs an entirely different investigation. Compare raw timestamp, parser time zone, NTP, historical imports and the host clock. Preserve negative values in a separate quality report.

For each host, route and channel report count, minimum, median, p95 [the delay at or below which about 95 percent of observations fall] and maximum. Include the sample window. If a collector loses the slowest records, the surviving p95 can improve while reliability worsens. Reconcile expected marker counts before drawing a performance conclusion.

### 8. Completion standard

Keep one positive sample, one control case and one failure explanation for every deployed detection. A missing field is a finding. Distinguish “absent on the source”, “received but unparsed”, “parsed differently”, “visible in search but outside rule conditions” and “detected but not turned into a case”. Store configuration proof alongside the expected event. The same event ID on a different provider or host can mean a different decision.

## Verify

Keep a positive result, a comparison case and an explanation for missing fields. Document any untested dependency.

## Troubleshooting

| Symptom | Likely cause | Fix |
|---|---|---|
| A count exceeds the number of actions | Duplicates or paired changes | Compare source records and operation identifiers before grouping. |
| A delay is negative | Clock offset or timestamp precision | Compare UTC values, fractional seconds and source time synchronization. |

## References

- [4624(S) An account was successfully logged on. - Windows 10](https://learn.microsoft.com/en-us/previous-versions/windows/it-pro/windows-10/security/threat-protection/auditing/event-4624) · Microsoft archive
- [4769(S, F) A Kerberos service ticket was requested. - Windows 10](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/event-4769) · Microsoft
- [5136(S) A directory service object was modified. - Windows 10](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/event-5136) · Microsoft
- [5145(S, F) A network share object was checked to see whether client can be granted desired access. - Windows 10](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/event-5145) · Microsoft
- [Troubleshoot Active Directory Federation Services with events and logging](https://learn.microsoft.com/en-us/windows-server/identity/ad-fs/troubleshooting/ad-fs-tshoot-logging) · Microsoft
- [Collect Microsoft Windows Event logs | Google Security Operations | Google Cloud Documentation](https://docs.cloud.google.com/chronicle/docs/ingestion/default-parsers/winevtlog) · docs.cloud.google.com

---

## Part 2: KVM and GNS3 Enterprise Lab

### Goal

Prepare two isolated virtual machines for Windows Server 2022 and Windows 11. Build a routed five-VLAN network with separate segments for directory, workstations, DMZ, monitoring and administration.

### Prerequisites

- One Ubuntu host with KVM and libvirt installed.
- [Windows lab overview](../../overview/docs/overview-complete.md) and [Server editions and first lab](../../basics/docs/01-server-basics.md).
- [Windows networking book](../../networking/docs/networking.md) for DNS, DHCP and routing context.

### Steps

Begin with [the single network](../../basics/docs/01-server-basics.md) on Ubuntu/KVM. DC01 uses 10.10.10.10/24. CL01 initially leases 10.10.10.100–180. R1 is 10.10.10.1. Run the following stages separately. The five-network plan changes client addressing. Retain one naming scheme throughout. CL01 means WIN11-01 and FS01 means FILE01 in the larger design.

### 1. Build a small, isolated test

1. In virt-manager choose an isolated network or the dedicated GNS3 virtual segment. A Linux bridge joins Ethernet ports. A TAP interface presents an Ethernet connection to a guest. A virtual switch can separate VLANs [logical network segments]. A routed boundary separates broadcasts. Attach **one** intended guest adapter to each segment.

2. Check the libvirt network's DHCP setting. Only one intended DHCP service should answer this lab scope. Do not bridge the lab DHCP server to the home or office LAN. Inspect `virsh net-list --all`, `ip -brief link` and `bridge link` on Ubuntu. Keep host management separate.

3. Give R1 an optional upstream NAT [network address translation] connection for approved updates. The host's Wi-Fi adapter stays upstream. Keep unsolicited inbound connections closed. Use a VM console for address changes. Confirm the current scope and DNS address with `ipconfig.exe /all`.

4. Follow [server address, domain DNS and DHCP setup](../../networking/docs/networking.md#33-set-the-first-server-address). Confirm name resolution and time before joining CL01. Keep an installation image, initial settings and a tested recovery method. Use supported backups for directory state.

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

Network Location Awareness and domain detection influence the firewall profile. Check DNS and domain connectivity if DomainAuthenticated is missing. A failed ping may mean ICMP filtering. A successful TCP test proves a transport connection only. Inspect the [protocol table](../../networking/docs/networking.md#65-map-requests-to-the-right-destination) before testing an application.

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

In DHCP Manager inspect lease duration, exclusions, reservations, policies, DNS settings and failover on both partners. Check `Get-DhcpServerv4DnsSetting -ScopeId $scope` on DHCP01. A client can obtain an IP while the service fails to update a record it does not own. Match actual client ID, lease interval and update result in [DNS logs](../../logging/docs/logging.md#617-dns-changes-queries-and-debug-files) · [DHCP logs](../../logging/docs/logging.md#618-dhcp-lease-and-configuration-logging). Conflict and declined addresses require checking static assignments, competing servers and exclusions. See [restore testing](../../recovery/docs/recovery-complete.md) before changing the database.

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
- [Windows course map](../../overview/docs/overview-complete.md#windows-course-map) · [Windows logging book](../../logging/docs/logging.md]

---

*This chapter consolidates investigation workbook exercises and enterprise network lab into one complete guide for hands-on Windows lab work.*

---

## End-to-end operating system and automation capstone

**Run a lab from preflight to evidence and rollback.**

```mermaid
flowchart TD
    A["Define hypothesis and target lab host"] --> B["Record baseline and permissions"]
    B --> C["Apply one authorized test change"]
    C --> D["Observe local workload"]
    D --> E["Collect local log evidence"]
    E --> F["Verify delivery and parsed fields if configured"]
    F --> G["Run negative control"]
    G --> H["Undo test change"]
    H --> I["Record final state, outcome and unresolved gaps"]
```

Work backwards from a failed result to the layer that owns it. Use one VM first, then the domain lab. Keep records private, not in Git.

| Exercise | Action | Independent proof |
|---|---|---|
| OS tools | Observe a private temporary file and process using Resource Monitor | PID + time + disk operation; explain why cached I/O might not appear |
| Network tools | Open temporary loopback endpoints | Get-NetTCPConnection, netstat and Resource Monitor/TCPView; listener removed afterward |
| PowerShell | Produce a structured command catalog and report | correct host/engine and unavailable value distinct from zero |
| Scheduled task | Run approved report twice with non-overlap | exact TaskPath/Name, instance evidence, new output, expected identity |
| Event log | Inspect circular/retain/autobackup without forcing full | current policy, oldest/recent event, free disk |
| Archive | Export Application/System to restricted folder | manifest SHA256 and readable EVTX, source history unchanged |
| Recovery | Read exported log on separate authorized analysis host | verify hash and file query |
| Failure control | Supply nonexistent channel to health report, wrong folder in isolated task | unknown or failure and no false success |

Follow [tools](../../tools/docs/system-and-performance.md), [network diagnostics](../../tools/docs/network-diagnostics.md), [PowerShell](../../powershell/docs/powershell-complete.md#13-powershell-execution-architecture-terminal-host-engine-and-os), [Task Scheduler](../../scheduled-tasks/docs/task-scheduler-reference.md) and [log lifecycle](../../logging/docs/log-lifecycle.md). Keep a record of starting state, command, expected result, observed result, UTC, evidence location, undo and what the observation does not prove. Mark each exercise untested until performed. Do not clear live logs, disable security or force a production outage to obtain evidence.
