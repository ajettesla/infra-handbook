# 10.03 — DC locator, replication, sites, trusts and controller lifecycle

[← 10.02 Identity lifecycle](identity-lifecycle.md) · [Chapter guide](../../10-active-directory/README.md) · [10.04 Directory evidence and operations →](directory-audit-operations.md)

**Lab:** private lab.example forest with two healthy writable DCs, DC01 (10.10.10.10) and DC02 (10.10.10.11). Follow [main deployment](active-directory-complete.md#15-add-dc02-and-understand-replication) first. Tests use disposable objects, no forced forest-wide sync, no production trust or role seizure. Live Windows validation pending.

## 1. Finding a domain controller is a network operation

A member's Netlogon service uses DC locator: locate appropriate SRV and address records, evaluate candidate DC capabilities via an LDAP locator ping and cache an appropriate DC. Site-aware selection depends on the client IP/subnet mapping. It is not the same as choosing a DNS server. A client can query DC01's DNS service, authenticate with DC02, and access FS01.

```mermaid
sequenceDiagram
    participant C as Member / Netlogon
    participant N as Internal DNS
    participant D as Candidate DC
    participant S as Resource server
    C->>N: Site/general SRV lookup
    N-->>C: Candidate DC hostnames
    C->>N: A/AAAA lookup
    N-->>C: Addresses
    C->>D: CLDAP locator request
    D-->>C: Site/capability information
    C->>D: Kerberos or approved domain operation
    C->>S: Resource authentication
```

```powershell
Resolve-DnsName -Name '_ldap._tcp.dc._msdcs.lab.example' -Type SRV -Server 10.10.10.10
Resolve-DnsName -Name '_kerberos._tcp.lab.example' -Type SRV -Server 10.10.10.10
nltest.exe /dsgetsite
nltest.exe /dsgetdc:lab.example
nltest.exe /dclist:lab.example
Get-ADDomainController -Discover -DomainName lab.example
Get-ADDomainController -Filter * |
    Select HostName,IPv4Address,Site,IsGlobalCatalog,IsReadOnly,OperationMasterRoles
```

| Tool/option | Meaning |
|---|---|
| `nltest /dsgetdc:lab.example` | Locator result and flags/capabilities |
| `nltest /dsgetdc:lab.example /force` | Force locator rediscovery, not AD replication; use on lab only |
| `nltest /dsgetsite` | Member's current site |
| `nltest /sc_query:lab.example` | Inspect member secure channel |
| `nltest /domain_trusts` | Enumerate visible trust relationships |
| `Test-ComputerSecureChannel` | Member secure channel, not general DC health |
| `w32tm /query /status` | Time source, status |
| `w32tm /query /configuration` | Effective time configuration |

Run the locator checks on the affected host, not only DC01. Site may be wrong if client subnets are missing/overlapping. An SRV record alone does not prove LDAP, Kerberos or SMB can connect. Refer to [DNS/DHCP](../../networking/docs/dns-dhcp-implementation.md) and [routing](../../networking/docs/interfaces-routing.md).

## 2. Directory replication: a pull of change metadata, not file copies

A DC database has an invocation ID identifying its current replication incarnation and a local USN (update sequence number). A DC commits an originating change, increments its local change number and associates attribute replication metadata. A destination pulls changes via DRS Remote Protocol over authenticated RPC. The KCC builds connection objects; a receiving DC has inbound replication connections. A site topology may have bridgehead servers and an intersite topology generator.

```mermaid
sequenceDiagram
    participant W as Admin
    participant A as DC01
    participant B as DC02
    W->>A: Write description
    A->>A: Commit local change, version and USN
    A-->>B: Change notification (where applicable)
    B->>A: Request updates for naming context
    A-->>B: Changed values and originating metadata
    B->>B: Commit local replica update
    W->>B: Read by GUID
    B-->>W: Replicated value
```

The high-watermark is a destination's progress through changes provided by a specific source. An up-to-dateness vector records originating progress from known invocation IDs, avoiding unnecessary repeated replication of updates received through other partners. Local USNs cannot be numerically compared across hosts.

| Metadata | Meaning |
|---|---|
| Attribute version | Number of originating changes for attribute, not global sequence |
| Originating DSA | Directory server that originated update |
| Originating change time | Timestamp used with version/other metadata in resolution |
| Originating USN | Number at originating invocation |
| Local USN | Update number at the observing DC |
| Linked-value metadata | Individual linked changes, e.g. eligible group member values |

Ordinary attribute conflicts resolve via version, originating time and a deterministic server identity tie-breaker. Simultaneous writes can produce surprising results; avoid relying on last observation time. Linked-value replication treats eligible links separately, so modifying one group member does not have to replicate every other member value. Replication is partition-specific. A successful domain NC sync does not guarantee DNS application partition or SYSVOL health.

### 2.1 Repadmin and cmdlets, option by option

```powershell
repadmin.exe /replsummary
repadmin.exe /showrepl DC02
repadmin.exe /showrepl DC02 /verbose
repadmin.exe /showrepl * /csv
Get-ADReplicationPartnerMetadata -Target DC02 -PartnerType Inbound -Partition '*' |
    Select Server,Partner,Partition,LastReplicationAttempt,LastReplicationSuccess,LastReplicationResult,ConsecutiveReplicationFailures
Get-ADReplicationFailure -Target lab.example -Scope Domain
Get-ADReplicationConnection -Filter * |
    Select Name,ReplicateFromDirectoryServer,ReplicateToDirectoryServer,EnabledConnection
```

| Option | What it proves |
|---|---|
| `/replsummary` | Summary of replication age/failure by source/destination |
| `/showrepl DC02` | Inbound partner and partition results on DC02 |
| `/verbose` | More details, useful for diagnosing partner/partition |
| `/csv` | Machine-readable output; preserve original report |
| `/showobjmeta DC02 DN` | Metadata for one object at one replica |
| `/showutdvec DC02 NC` | Per-originating invocation progress for the named partition |
| `/queue DC02` | Current queued replication requests |
| `/syncall`, `/replicate` | Mutating: request replication; not health diagnosis |
| `/kcc` | Recompute topology; not ordinary first-line troubleshooting |

Interpret sample result: DC02 has inbound DC01 for domain NC, last success 10:02 UTC, result 0, failure count 0. This proves the named partnership successfully replicated previously; it does not prove every object now matches. Another NC may have an error.

### 2.2 Lab — create one marker and compare both replicas

Use the healthy lab with DC02 already promoted. Create a uniquely named disabled user on DC01; do not write Priya. Check actual object presence before editing.

```powershell
$primary = 'DC01.lab.example'
$secondary = 'DC02.lab.example'
$d = Get-ADDomain -Server $primary
if ($d.DNSRoot -ne 'lab.example') { throw 'Private lab only' }
$ou = "OU=People,OU=Lab,$($d.DistinguishedName)"
$sam = 'repl-' + [guid]::NewGuid().ToString('N').Substring(0,12)
$u = New-ADUser -Name $sam -SamAccountName $sam -Path $ou -Enabled $false -Server $primary -Description 'Initial' -PassThru -ErrorAction Stop
try {
    Read-Host 'Wait for normal replication of new account, then Enter'
    Get-ADUser -Identity $u.ObjectGUID -Server $secondary -ErrorAction Stop
    $marker = 'Repl-' + [guid]::NewGuid().ToString('N')
    Set-ADUser -Identity $u.ObjectGUID -Server $primary -Description $marker -ErrorAction Stop
    foreach ($dc in $primary,$secondary) {
        Get-ADUser -Identity $u.ObjectGUID -Server $dc -Properties Description |
            Select ObjectGUID,Description
    }
    Read-Host 'Wait for normal replication and then press Enter'
    foreach ($dc in $primary,$secondary) {
        Get-ADUser -Identity $u.ObjectGUID -Server $dc -Properties Description |
            Select ObjectGUID,Description
        Get-ADReplicationAttributeMetadata -Object $u.DistinguishedName -Server $dc -Properties description |
            Select AttributeName,Version,LastOriginatingChangeDirectoryServerIdentity,LastOriginatingChangeTime,LastOriginatingChangeUsn,LocalChangeUsn
    }
    repadmin.exe /showobjmeta DC02 $u.DistinguishedName
} finally {
    Remove-ADUser -Identity $u.ObjectGUID -Server $primary -Confirm
}
```

Expected: both descriptions eventually match and originating metadata aligns; local USNs may differ. Do not expect a guaranteed delay. If DC02 never sees the object, preserve error and inspect topology, RPC/DNS/permissions and partner health. Deletion replicates too; verify the GUID no longer appears as a live object on both. AD Recycle Bin/tombstone retention is not backup.

## 3. Sites, subnets and replication links

OU describes administrative placement; site describes network placement. A subnet object maps a real routed prefix to a site. Site links describe permitted replication network paths, cost preferences, schedules and frequency; they don't create routes, VPNs or VLANs. KCC builds topology based on these records.

```mermaid
flowchart LR
    H["HQ site / subnet 10.10.10.0/24"] --> A["DC01"]
    H --> B["DC02"]
    A <-->|"Intrasite replication"| B
    H <-->|"Site link: cost, interval and schedule"| Z["Branch site / subnet 10.20.20.0/24"]
    Z --> C["Branch DC / RODC if deployed"]
```

```powershell
Get-ADReplicationSite -Filter *
Get-ADReplicationSubnet -Filter * | Select Name,Site
Get-ADReplicationSiteLink -Filter * | Select Name,SitesIncluded,Cost,ReplicationFrequencyInMinutes
Get-ADReplicationConnection -Filter *
Get-ADDomainController -Filter * | Select HostName,Site,IsReadOnly,IsGlobalCatalog
```

| Cmdlet | Purpose |
|---|---|
| `New-ADReplicationSite -Name ...` | Create site object |
| `New-ADReplicationSubnet -Name prefix -Site ...` | Map actual CIDR to site |
| `New-ADReplicationSiteLink -Name ... -SitesIncluded ... -Cost ... -ReplicationFrequencyInMinutes ...` | Link site topology |
| `Set-ADReplicationSiteLink` | Change link parameters |
| `Move-ADDirectoryServer -Identity ... -Site ...` | Move logical placement, not physical host |
| `Remove-ADReplicationSubnet/SiteLink/Site` | Remove objects only after dependency review |

**Design practice:** provision an isolated routed branch per [Chapter 09](../../networking/docs/firewall-vpn-routing.md), then use Sites and Services to create a new site and unique actual subnet, choose its site link and create a matching DC site assignment only if a branch DC really exists. Record old site/link membership first. From branch member, `nltest /dsgetsite` and locator output should reflect subnet mapping. Compare KCC connection topology and replication schedule, then undo only created records after moving any lab DC back safely; do not delete default link or production subnets. A one-site forest cannot demonstrate intersite WAN behavior.

## 4. Global Catalog, RODCs and FSMO roles

GCs hold normal local domain data and partial replicas of other domains, subject to DC type. They answer forest searches, support universal group membership handling, and enable many services to locate objects. GC availability and replication are different from ADWS availability. RODCs have read-only directory partitions and filtered/controlled secrets; password replication policy controls allowed/denied caching.

```powershell
Get-ADForest | Select SchemaMaster,DomainNamingMaster,GlobalCatalogs,ForestMode
Get-ADDomain | Select PDCEmulator,RIDMaster,InfrastructureMaster,DomainMode
netdom.exe query fsmo
Get-ADDomainController -Filter * | Select HostName,OperationMasterRoles,IsGlobalCatalog,IsReadOnly
```

| Role | Scope | If offline |
|---|---|---|
| Schema Master | Forest | Schema changes unavailable |
| Domain Naming Master | Forest | Certain domain/partition additions/removals unavailable |
| RID Master | Domain | Existing pools can still allocate until depleted |
| PDC Emulator | Domain | Password-priority/lockout convergence, time and legacy functions impacted |
| Infrastructure Master | Domain | Relevant cross-domain references may lag in applicable topology |

Do not seize roles merely because one query fails. Planned transfer via `Move-ADDirectoryServerOperationMasterRole -Identity ... -OperationMasterRole ...` after checking target DC health; seizure after permanent loss is a recovery decision using supported procedures. Verify both forest/domain owner reads and DC health. Functional levels govern AD feature compatibility; do not raise them simply because a server OS was updated. See [forest recovery](../../recovery/docs/backup-bare-metal-forest.md).

For a deployed private RODC, inspect the password replication policy without retrieving passwords:

```powershell
$rodc = Get-ADDomainController -Filter * | Where-Object IsReadOnly | Select-Object -First 1
if ($rodc) {
    Get-ADDomainControllerPasswordReplicationPolicy -Identity $rodc.HostName -Allowed
    Get-ADDomainControllerPasswordReplicationPolicy -Identity $rodc.HostName -Denied
}
```

Allow-list and actual cached state differ; only approved branch identities should qualify. Do not cache administrative credentials for convenience. Validate logon and separate writable operations against correct DC; plan outages and credential recovery with branch threat model.

## 5. Trust relationships and authorization across domains

A trust lets a resource domain accept authentication from another domain. If LAB trusts PARTNER, eligible PARTNER principals may authenticate to LAB resources, subject to trust constraints. ACLs still decide access. Trust direction is often confused with traffic direction.

```mermaid
flowchart LR
    U["PARTNER user"] --> A["PARTNER authentication"]
    A --> T["Trust path to LAB"]
    T --> R["LAB resource server"]
    R --> X{"Resource ACL + trust constraints"}
    X -->|Allowed| S["Access"]
    X -->|Not allowed| N["Denied"]
```

| Trust | Scope |
|---|---|
| Parent-child / tree-root | In-forest automatically established transitive relationships |
| Shortcut | Optimize selected in-forest trust path |
| External | Usually non-transitive across domains |
| Forest | Between root domains; paths subject to trust configuration |
| Realm | Kerberos realm relationship, configured direction/transitivity |

```powershell
Get-ADTrust -Filter * |
    Select Name,Direction,TrustType,IntraForest,ForestTransitive,SelectiveAuthentication
nltest.exe /domain_trusts
```

Selective authentication can require Allowed to Authenticate permission on target computers. SID filtering governs acceptance of identity SIDs from other boundaries. Do not turn it off to make a lab work. A child domain is not a security boundary from forest administrators. For actual trust creation, use two independently approved disposable forests, configure DNS conditional forwarding and time, verify network/forest compatibility, use AD Domains and Trusts wizard from resource and account perspectives, validate both sides, and test one narrowly scoped resource ACL with allowed and denied users. Do not create a trust to an unapproved network. Remove only the lab relationship after checking dependencies.

## 6. Diagnostics, recovery decisions and native tools

```powershell
dcdiag.exe /s:DC02 /test:Advertising /test:Services /test:Replications /test:SysVolCheck /test:NetLogons
dcdiag.exe /s:DC02 /test:DNS
Get-WinEvent -LogName 'Directory Service' -MaxEvents 30 |
    Select TimeCreated,Id,LevelDisplayName,ProviderName
Get-WinEvent -LogName 'DFS Replication' -MaxEvents 30 |
    Select TimeCreated,Id,LevelDisplayName
```

| Error/symptom | Separate checks |
|---|---|
| 1722 RPC unavailable | DNS, RPC endpoint/ports, firewall, service, return path |
| 8452 NC being removed/not replicated | Partner topology, partition membership, demotion status |
| 8453 replication access denied | Authentication/time, secure channel, permissions, correct target |
| 2042 replication blocked after excessive age | Preserve outage duration and metadata; supported stale-replica recovery before rejoin |
| 1988 lingering object warning/block | Preserve affected NC, object and source; use supported cleanup plan |
| SYSVOL/NETLOGON missing | DFSR initial sync, shares, domain readiness; not just repadmin |
| User update visible but denied access | Fresh token/ticket/session, resource-side permission and trust |

dcdiag tests include read-only and potentially mutating options; do not run `/fix` or registration tests without understanding side effects. `/e` tests forest-wide and can be slow. Check specific DC and test first. Before retiring DC: verify partners, roles, DNS/GC, clients, SYSVOL, backup and no dependencies; use supported graceful demotion, then inspect metadata and DNS cleanup. Do not reintroduce old VM snapshots without supported safeguards and recovery procedure.

**Check yourself:** why does an originating USN differ from a destination local USN? Why can a site link be healthy in AD while the WAN is broken? Why is an added DC not a backup?

**References:** [Replication and topology PowerShell](https://learn.microsoft.com/en-us/windows-server/identity/ad-ds/manage/powershell/advanced-active-directory-replication-and-topology-management-using-windows-powershell--level-200-) · [Replication troubleshooting](https://learn.microsoft.com/en-us/troubleshoot/windows-server/active-directory/troubleshoot-adreplication-guidance) · [FSMO roles](https://learn.microsoft.com/en-us/windows-server/identity/ad-ds/manage/understand-fsmo-roles) · [DC locator](https://learn.microsoft.com/en-us/windows-server/identity/ad-ds/manage/dc-locator)

[← 10.02 Identity lifecycle](identity-lifecycle.md) · [10.04 Directory evidence and operations →](directory-audit-operations.md)
