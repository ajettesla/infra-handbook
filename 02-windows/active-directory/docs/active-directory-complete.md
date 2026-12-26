# Active Directory Domain Services — From Scratch to Enterprise Administration

**Chapter 10 — Active Directory and Group Policy**

[← 09 Networking](../../networking/docs/networking.md) · [Course map](../../overview/docs/overview-complete.md#reading-order) · [11 Windows authentication →](../../authentication/docs/authentication-complete.md)

**Further study:** [Group Policy architecture and configuration](group-policy.md) · [Advanced Group Policy implementation](group-policy-advanced.md) · [AD Lightweight Directory Services](ad-lds.md) · [AD Rights Management Services](ad-rms.md). See the course map for prerequisites; complete the main path first if these labs require later chapters.

**On-premises identity book 1 of 3** · Start with [accounts](../../accounts/docs/accounts-complete.md) and [networking](../../networking/docs/networking.md); continue with [AD CS](../../certificates/docs/certificates-complete.md) and [AD FS](../../ad-fs/docs/ad-fs-complete.md).

**Scope:** On-premises Active Directory Domain Services (AD DS), Windows Server 2022 / 2025 and Windows 11 · **Revision:** December 2026  
**Status:** Learning handbook and proposed lab; commands have not been executed on a live Windows environment.  
**Audience:** Beginners, Windows administrators, network engineers and SOC/detection engineers.

This book uses one consistent, fictional environment. Read in order: concepts first, then deployment, then identity, authentication and authorization, then policy, replication, operations and security. Each chapter explains not only what to configure but what component performs the operation, the network protocol used, where information is stored and how to verify it.

This is the main on-premises AD DS reference. The established repository lab walkthrough follows the book. Choose one setup route and do not create the same objects twice. See [accounts](../../accounts/docs/accounts-complete.md), [authentication](../../authentication/docs/authentication-complete.md), and [networking](../../networking/docs/networking.md) for prerequisite mechanisms.

## Contents

1. Why Active Directory exists
2. Active Directory products and related services
3. Objects, schema, attributes and identifiers
4. Logical and physical architecture
5. Domain controller internals and directory storage
6. DNS, DC Locator, time and network communication
7. Build the first forest and DC
8. Join computers and create organizational units
9. Manage users, computers, groups and service accounts
10. Authentication from the Windows sign-in screen to a resource
11. LDAP and directory access
12. Authorization, access tokens, ACLs and administration
13. Group Policy from configuration to enforcement
14. Password policy, user lifecycle, LAPS and gMSA
15. Add a second domain controller; replication and SYSVOL
16. Sites, subnets, global catalog and RODC
17. FSMO roles, functional levels and DC lifecycle
18. Domains, trees, trusts and delegation
19. DNS and DHCP administration in a domain
20. AD CS and AD FS
21. Security architecture and hardening
22. Auditing, Windows event records and SIEM delivery
23. Troubleshooting by layer
24. Backup, object recovery, forest recovery and operations
25. Practice project, glossary, command reference and official documentation

---

# Part I — Understand the architecture before installing anything

## 1. Why Active Directory exists

Imagine an organization with 500 employees, 500 laptops, ten file servers and many applications. Without shared identity management, each server must maintain its own accounts and password rules. When an employee leaves, administrators must disable an account on every individual machine. There is no common system to discover the user, enforce policy, determine group membership or manage computer trust.

A Windows **workgroup** is a collection of independent computers. Each machine owns its local account database and decides who can sign in or access its resources. The same username on two workgroup computers does not automatically represent the same identity.

A **domain** is an administrative and identity environment in which computers and users can use accounts managed by a common directory. The Active Directory Domain Services role supplies that directory, authentication services and supporting administration mechanisms. A domain-joined machine still has its own local resources and local policy, but it also maintains a trusted relationship with a domain.

| Question | Workgroup | AD domain |
|---|---|---|
| Where is a user's account? | Local machine (local SAM) | AD DS domain directory, replicated among appropriate DCs |
| Who validates a domain sign-in? | Not applicable | Domain controller, or cached domain sign-in under applicable offline conditions |
| Who decides whether a file opens? | Resource-owning machine | Still the resource-owning machine, using the authenticated identity and permissions |
| How are laptops configured? | Individually/local policy | Central Group Policy plus other management systems |
| How is a user removed? | Disable local accounts individually | Disable domain account; consider existing sessions, tickets and separate application accounts |

AD is not just a database, not just a login server and not a network firewall.

**The five core responsibilities:**

- Identity: store users, computer accounts, groups and service identities.
- Authentication: prove an identity through mechanisms such as Kerberos and NTLM.
- Authorization information: provide group memberships and directory permissions that help services decide access.
- Directory discovery: enable applications and clients to find objects and services.
- Central administration: organize objects, delegate administration and supply Group Policy.

### 1.1 Authentication versus authorization

Authentication answers: **Who are you?** Authorization answers: **What may you do?**

A domain controller authenticates Priya and provides information about her security groups. A file server separately checks whether those group identities may read a file. Successful domain authentication does not confer administrator access or file access.

### 1.2 What is a Domain Controller (DC)?

A domain controller is a Windows Server promoted to serve an AD DS domain. It holds directory data, exposes directory services and participates in replication (copying changes between controllers). Most DCs are writable; a read-only domain controller is a special case.

You do not install an AD database on every laptop. A laptop becomes a domain member and contacts one of the available DCs. Multiple DCs may serve the same domain for availability and locality.

**Domain versus network topology.**

```mermaid
flowchart TD
    subgraph F["Forest"]
        subgraph D["lab.example domain"]
            OU["OU hierarchy and directory objects"]
            DC1["DC01: AD DS, DNS and KDC"]
            DC2["DC02: AD DS, DNS and KDC"]
            DC1 <-->|"AD replication"| DC2
            OU --> DC1
        end
    end
    subgraph SITE["Physical site and subnets"]
        CL["CL01 domain client"]
        FS["FS01 file server"]
        AP["APP01 application server"]
    end
    CL -->|"DC locator and authentication"| DC1
    FS --> DC1
    AP --> DC2
```

Logical membership is not physical network placement. A machine can be domain joined across routed networks or sites if required services are reachable.

## 2. Active Directory products and related services

The term Active Directory is used for several different technologies. They do not all provide the same function.

| Technology | Responsibility | Where it normally runs |
|---|---|---|
| AD DS | Domain identity, directory, Kerberos, domain join | On-premises Windows Server DCs |
| AD LDS | Lightweight LDAP directory for applications, without a traditional AD DS domain/KDC | Windows Server application directory role |
| AD CS | Certificate authority and certificate-related enrollment services | Dedicated Windows Server roles |
| AD FS | Federation [trusted exchange of identity assertions] and token issuance for applications | Federation servers, often with Web Application Proxy where required |
| AD RMS | Information rights management for supported content and clients | Separate role; evaluate modern alternatives |
| DNS | Name and service discovery | Windows DNS or appropriate DNS infrastructure |
| DHCP | Automatic IP configuration | Windows DHCP or other DHCP implementation |
| Group Policy | Configuration of domain users and computers | AD DS and SYSVOL; client-side processing |

A company can use AD DS without AD FS or AD CS. DNS is essential to correct AD DS operation, but DHCP is optional if all addresses are statically configured.

## 3. Objects, schema, attributes and identifiers

An AD directory is an organized collection of **objects**. Every object has a class and attributes (named properties).

- User: name, account name, department, enabled/disabled state, group relationships.
- Computer: machine account, DNS name, operating system information, service identifiers.
- Group: membership and group type/scope.
- OU: container for organizing objects and delegating administration.
- Group policy container: directory component of a GPO.
- Contact: directory information without being a normal sign-in account.

The **schema** defines the allowed object classes, attribute types and constraints. A schema change is forest-wide; never casually extend it in production. Some attributes are indexed for efficient searches; not every attribute is replicated to the global catalog.

### 3.1 Names of the same account

Suppose our employee Priya works in Finance.

| Identifier | Fictional value | Meaning |
|---|---|---|
| Display name | Priya Rao | Human-readable label |
| sAMAccountName | priya | Windows account name in the domain |
| Down-level logon name | LAB\priya | NetBIOS domain plus account name |
| User Principal Name (UPN) | priya@lab.example | User sign-in name; suffix can differ from AD DNS name |
| CN | Priya Rao | Common Name, one part of directory naming |
| DN | CN=Priya Test,OU=People,OU=Lab,DC=lab,DC=example | Distinguished Name, full LDAP directory path |
| objectGUID | Generated GUID | Stable identity for the life of the object |
| objectSid | Generated SID | Security identity used for access control |

A user's display name or DN may change. The security identity generally does not change when renaming or moving an object within the same domain. Deleting and recreating a similarly named user creates a different object identity; a cross-domain move changes the SID.

SID (Security Identifier) often has a domain SID plus a Relative Identifier (RID). A GUID is a globally unique identifier. These are not passwords.

### 3.2 Containers versus groups

An organizational unit (OU) is a location in the directory. A group is a collection of identities.

Priya can exist under one user OU and be a member of both Finance-Readers and VPN-Users. Moving her OU does not automatically add her to the Finance-Readers group. A policy linked to the Finance OU is different from permissions granted to the Finance-Readers group.

The built-in Users and Computers containers are usually CN containers, not OUs. GPOs cannot be linked directly to those containers; create appropriate OUs.

### 3.3 Explore objects after deployment

```powershell
Import-Module ActiveDirectory
Get-ADRootDSE
Get-ADDomain
Get-ADForest
Get-ADUser -Identity priya -Properties Department,UserPrincipalName,ObjectGUID,ObjectSID
```

RootDSE describes directory server capabilities and naming contexts. Query it before assuming the directory base DN. The final command becomes usable after the lab user is created in Chapter 9.

## 4. Logical and physical architecture

### 4.1 Forest, domain, tree and OU

```text
Forest (common schema, configuration and catalog)
|
+-- lab.example (forest root domain)
|   +-- OU=Lab
|   |   +-- OU=People
|   |   |   +-- OU=Finance
|   |   +-- OU=Workstations
|   |   +-- OU=Servers
|   |   +-- OU=Groups
|   +-- OU=Domain Controllers
|
+-- eu.lab.example (optional child domain)
|
+-- another.example.test (optional second tree root)
```

- Forest: one or more domains sharing schema, configuration and common forest infrastructure. Treat it as the primary AD security boundary.
- Domain: a directory partition, account administration and domain-specific policy. A child domain is not a strong isolation boundary against a malicious forest administrator.
- Tree: domains sharing a continuous DNS namespace.
- OU: logical container used to organize resources, assign policy and delegate rights.
- Trust: relationship that permits validation of identities across domains or forests, subject to access permissions.

Start with one forest and one domain unless a real requirement justifies extra complexity. Use separate forests when sufficiently independent security control is required, understanding that cross-forest connections can also create risk.

### 4.2 Physical topology

A **site** represents network connectivity, commonly a geographical location or well-connected network segment. A site may contain DCs from more than one domain. A domain may span many sites. Subnets map IP ranges to sites; site links represent connectivity for replication.

```text
Logical: Finance OU                  Physical: Site Bengaluru
         same domain                            10.10.10.0/24
               |                                     |
         Priya account --------------------- CL01 at that site
```

Sites do not assign business permissions. OUs do not route network traffic. Use both models for their respective purposes.

## 5. Domain controller internals and directory storage

### 5.1 What changes when a server is promoted?

Installing the AD DS role installs software. Promotion configures a particular directory instance and its role in a forest/domain. It creates or joins directory partitions, configures authentication and replication, and normally establishes DNS registration, SYSVOL and NETLOGON availability.

| Component | Responsibility |
|---|---|
| Active Directory Domain Services / NTDS | Directory engine, LDAP access, replication |
| LSASS | Windows security authority process; hosts critical security functionality |
| KDC | Kerberos ticket issuance on a DC |
| Netlogon | Domain secure channel and DC locator-related services |
| DNS Server (if installed) | AD service name resolution and DNS zones |
| DFS Replication (DFSR) | Modern SYSVOL replication |
| Windows Time | Time synchronization |
| AD Web Services (ADWS) | Management interface used by many AD PowerShell operations |

### 5.2 Where the data lives

| Store | Typical location | Purpose |
|---|---|---|
| AD database | C:\Windows\NTDS\ntds.dit | Directory database using Extensible Storage Engine |
| Database transaction logs | Configured NTDS log directory | Transaction recovery |
| SYSVOL | C:\Windows\SYSVOL | Domain policy files and scripts |
| NETLOGON share | Domain script subtree of SYSVOL | Common scripts and related domain resources |
| Event logs | C:\Windows\System32\winevt\Logs | Operational/security evidence, separate from NTDS database |
| Local SAM on a member | OS-managed local security database | Local accounts, separate from the domain directory |

Locations may be customized during installation. The database contains highly sensitive credentials and security information. Protect it, its backups and access to DCs. Do not copy it for ordinary health checks.

### 5.3 Naming contexts (directory partitions)

| Partition | Content | Replication scope |
|---|---|---|
| Domain | Users, computers, groups and domain-specific objects | DCs of that domain; selected attributes may also appear in GC replicas |
| Configuration | Sites, services and forest configuration | All forest DCs |
| Schema | Classes and attributes | All forest DCs |
| Application partitions | Service-specific data, including DNS partitions | Members selected for that partition |

A global catalog (GC) is not a separate database of all account secrets. It provides a full replica of its own domain's directory partition (subject to DC type) and partial replicas for other domains. A GC facilitates forest-wide searches and universal group membership processing.

### 5.4 SYSVOL is not the database

A GPO has information in the AD directory and files in SYSVOL. These follow different replication systems. Healthy AD replication does not guarantee healthy SYSVOL replication, and vice versa.

```powershell
Get-Service NTDS,Netlogon,Kdc,DFSR,W32Time,ADWS
Get-SmbShare -Name SYSVOL,NETLOGON
Get-ADRootDSE | Select-Object defaultNamingContext,configurationNamingContext,schemaNamingContext
```

Run on a promoted DC. The shares should exist once the DC is healthy and SYSVOL is ready.

## 6. DNS, DC Locator, time and network communication

### 6.1 Why DNS is necessary

A workstation cannot discover a DC merely from a business domain name. AD relies on DNS service records to discover which servers offer LDAP, Kerberos and other directory services.

- A/AAAA record: hostname to IP address.
- PTR record: IP to hostname (reverse lookup).
- SRV record: service, protocol, domain, target host, port and selection values.
- CNAME record: alias pointing to another DNS name.

Example: the client queries _ldap._tcp.dc._msdcs.lab.example; DNS returns candidate DC names and ports. Netlogon DC Locator helps choose a suitable DC (including site awareness via directory/DNS and locator responses), caches the selection, and supports rediscovery.

Do not configure a domain client to use a public DNS resolver as its alternate to internal AD DNS. Internal DNS should resolve AD zones, and use properly configured forwarders or recursion for external resolution.

```powershell
Resolve-DnsName -Type SRV _ldap._tcp.dc._msdcs.lab.example
Resolve-DnsName -Type SRV _kerberos._tcp.lab.example
Resolve-DnsName dc01.lab.example
nltest /dsgetdc:lab.example
nltest /dsgetsite
```

DNS must work from the client, not only on the DC. Failure to discover a DC can block logon, join, GPO and replication even while ping succeeds.

### 6.2 Network protocol map

| Function | Typical port | Transport | Explanation |
|---|---:|---|---|
| DNS | 53 | TCP/UDP | Name/service discovery and DNS operations |
| Kerberos | 88 | TCP/UDP | Authentication/ticket exchange |
| Windows Time/NTP | 123 | UDP | Time synchronization |
| RPC endpoint mapper | 135 | TCP | Discover RPC service endpoints |
| LDAP / CLDAP | 389 | TCP/UDP | Directory operations / connectionless locator queries |
| SMB | 445 | TCP | SYSVOL, NETLOGON, files and associated operations |
| Kerberos password change | 464 | TCP/UDP | Supported password operations |
| LDAPS | 636 | TCP | LDAP over TLS, valid certificate required |
| Global Catalog | 3268 | TCP | Forest-wide catalog LDAP |
| GC over TLS | 3269 | TCP | TLS-protected GC |
| ADWS | 9389 | TCP | AD management web services |
| Dynamic RPC | commonly 49152–65535 | TCP | RPC endpoints including applicable replication/management services |

This is not a universal firewall recipe. Required directions and ports depend on the service, role, Windows version, network segmentation and configuration. Validate Microsoft firewall guidance and actual paths. Never expose DC services directly to the public internet.

```powershell
Test-NetConnection dc01.lab.example -Port 389
Test-NetConnection dc01.lab.example -Port 445
Test-NetConnection dc01.lab.example -Port 9389
```

These test TCP connection establishment only, not LDAP signing, Kerberos success, permissions or replication. DNS/UDP needs a protocol-specific test.

### 6.3 Why time matters

Kerberos uses timestamps and ticket validity. A significant clock difference can prevent authentication. In a typical domain time hierarchy, members follow domain time sources and the forest-root PDC Emulator should have a reliable authorized upstream source. Avoid independently changing every client to arbitrary external time sources.

```powershell
w32tm /query /status
w32tm /query /source
w32tm /query /configuration
```

Check clock, time zone and synchronization separately. Event timestamps are often represented in UTC even if Event Viewer displays local time.

---

# Part II — Build the environment and administer identities

## 7. Lab: build the first forest and DC

### 7.1 Design

Use a private, disposable virtual network. These addresses are examples; adapt them to the actual isolated network and confirm uniqueness. If a router is not present, omit the default gateway instead of inventing one.

| Machine | Role | Address | DNS client |
|---|---|---|---|
| DC01 | Initial Windows Server 2022/2025 DC, DNS, GC | 10.10.10.10/24 | 10.10.10.10 (once DNS is installed) |
| DC02 | Second DC in same domain | 10.10.10.11/24 | DC01 during join/promotion |
| FS01 | Member file server | 10.10.10.20/24 | DC01, DC02 after ready |
| CL01 | Windows 11 Pro/Enterprise | 10.10.10.21/24 (initial static; switch to DHCP later) | DC01, DC02 after ready |

Forest/domain: lab.example; NetBIOS: LAB. This is a reserved example namespace, not a recommendation for production. In production choose an appropriate DNS namespace owned by the organization and plan naming and certificate requirements.

Use console access and separate strong passwords generated for this lab. Never embed credentials in commands or source control.

### 7.2 Prepare DC01

Use an elevated Windows PowerShell session on a fresh server. Check the interface, static address state, route, name and time.

```powershell
Get-NetAdapter
Get-NetIPConfiguration
Get-DnsClientServerAddress -AddressFamily IPv4
hostname
w32tm /query /status
```

Configure the intended NIC through Server Manager or Network Connections (IPv4 Properties). Example for a clean interface only, after verifying it has no conflicting IP configuration:

```powershell
# Replace Ethernet with the observed interface alias.
New-NetIPAddress -InterfaceAlias 'Ethernet' -IPAddress 10.10.10.10 -PrefixLength 24
Set-DnsClientServerAddress -InterfaceAlias 'Ethernet' -ServerAddresses 10.10.10.10
Rename-Computer -NewName 'DC01' -Restart
```

After reboot confirm the name and address. DNS resolution may not work until local DNS is installed and started. An isolated installation may require local role source media.

### 7.3 Install role and promote

**GUI route:** Server Manager → Add Roles and Features → Role-based installation → Active Directory Domain Services → Include management tools → Install. Then select Promote this server to a domain controller → Add a new forest → root domain lab.example → DNS server and GC → set a unique DSRM password → review paths, functional levels and prerequisite checks → install → reboot.

DSRM (Directory Services Restore Mode) is a special maintenance/recovery sign-in for a DC, not the ordinary domain administrator password. Store it securely.

**PowerShell equivalent:** choose this instead of doing the GUI promotion twice.

```powershell
Install-WindowsFeature AD-Domain-Services -IncludeManagementTools
$dsrm = Read-Host 'New unique DSRM password' -AsSecureString

Test-ADDSForestInstallation -DomainName 'lab.example' `
    -DomainNetbiosName 'LAB' -InstallDns `
    -SafeModeAdministratorPassword $dsrm
```

Read prerequisite messages. If blockers exist, fix them; do not bypass them. After successful evaluation:

```powershell
Install-ADDSForest -DomainName 'lab.example' `
    -DomainNetbiosName 'LAB' -InstallDns `
    -SafeModeAdministratorPassword $dsrm
```

Allow the normal restart. Do not assume installation automatically selected a particular functional level. Inspect actual forest/domain modes after promotion. Use a version plan compatible with every intended DC.

### 7.4 Verify before joining a client

```powershell
Get-ADDomain
Get-ADForest
Get-ADDomainController -Filter *
Get-WindowsFeature AD-Domain-Services,DNS
Get-SmbShare -Name SYSVOL,NETLOGON
dcdiag /test:Advertising
dcdiag /test:DNS
Resolve-DnsName -Type SRV _ldap._tcp.dc._msdcs.lab.example
Get-WinEvent -LogName 'Directory Service' -MaxEvents 20
```

Expected: domain and forest names correct, DNS resolution and DC advertisement working, required shares available. DNS diagnostic output requires interpretation; external internet forwarding may be unavailable in an intentionally isolated environment. Do not join further machines until local AD services are healthy.

### 7.5 Management consoles

| Console | Open with | Purpose |
|---|---|---|
| Active Directory Users and Computers | dsa.msc | Accounts, OUs and groups |
| Active Directory Administrative Center | dsac.exe | Administrative workflows including Recycle Bin |
| AD Domains and Trusts | domain.msc | Domain/trust administration |
| AD Sites and Services | dssite.msc | Sites, subnets, DC settings and replication |
| Group Policy Management | gpmc.msc | GPO configuration, links and reports |
| DNS Manager | dnsmgmt.msc | DNS server and zone management |
| Event Viewer | eventvwr.msc | Evidence and diagnostics |

On a Windows Server management host, install only necessary RSAT features; on compatible Windows client editions use the supported optional RSAT capabilities. Prefer administration from a secured management workstation instead of daily interactive use of DCs.

## 8. Join a computer and organize the domain

### 8.1 Create the lab OU structure

On DC01 or an authorized management workstation with AD tools:

```powershell
Import-Module ActiveDirectory
$base = (Get-ADDomain).DistinguishedName

New-ADOrganizationalUnit -Name 'Lab' -Path $base
$lab = "OU=Lab,$base"
'People','Workstations','Servers','Groups','Service Accounts' | ForEach-Object {
    New-ADOrganizationalUnit -Name $_ -Path $lab
}
New-ADOrganizationalUnit -Name 'Finance' -Path "OU=People,$lab"
Get-ADOrganizationalUnit -SearchBase $lab -Filter *
```

These commands are the manual route. Alternatively review and run [New-LabDirectory.ps1](https://github.com/ajettesla/infra-handbook/blob/main/02-windows/active-directory/scripts/New-LabDirectory.ps1) once on an empty lab; it creates the shared People, Groups, Workstations and Servers OUs, Priya and the Reports groups. If using the script, skip manual creation of those objects and add only any missing optional Finance and Service Accounts OUs when required. For department-filter labs set Priya’s Department to Finance if the script did not set it. These creation commands are intended for a fresh lab, not repeated blindly. Organizational units are typically protected from accidental deletion by default. Do not remove that protection on production OUs.

### 8.2 Domain join

On CL01, set IPv4 DNS to DC01, then check:

```powershell
Resolve-DnsName -Type SRV _ldap._tcp.dc._msdcs.lab.example
nltest /dsgetdc:lab.example
```

GUI (Windows domain-capable edition): System Properties → Computer Name → Change → Domain → lab.example → supply authorized join credentials → restart. To join directly into the lab Workstations OU, use:

```powershell
$cred = Get-Credential
Add-Computer -DomainName 'lab.example' `
 -OUPath 'OU=Workstations,OU=Lab,DC=lab,DC=example' `
 -Credential $cred -Restart
```

Use a properly delegated join account rather than a general domain admin where feasible. Modern join hardening affects reuse of existing computer objects; do not make broad exceptions or delete a production computer account to solve a join error.

A domain join creates or reuses a computer account and establishes a machine secret shared with AD. The machine's Netlogon secure channel allows domain operations. The machine account is commonly represented as CL01$.

Verify on the joined member server or client:

```powershell
(Get-CimInstance Win32_ComputerSystem).Domain
Test-ComputerSecureChannel -Verbose
nltest /sc_query:lab.example
```

Verify directory-side:

```powershell
Get-ADComputer CL01 -Properties DNSHostName,Enabled,LastLogonDate
```

A healthy secure channel is different from a user's successful interactive logon. It does not prove GPO has processed.

Join FS01 using the same process but target OU=Servers. Use a unique machine name and static/IP-managed DNS configuration. Never use Test-ComputerSecureChannel as a definitive DC health test; use DC diagnostics instead.

## 9. Manage users, computers and groups

### 9.1 Create an account

```powershell
$base = (Get-ADDomain).DistinguishedName
$lab = "OU=Lab,$base"
$pw = Read-Host 'Initial lab user password' -AsSecureString
New-ADUser -Name 'Priya Test' -GivenName Priya -Surname Test `
 -SamAccountName priya -UserPrincipalName 'priya@lab.example' `
 -Path "OU=People,$lab" -Department Finance `
 -AccountPassword $pw -Enabled $true -ChangePasswordAtLogon $true
Get-ADUser priya -Properties Department,Enabled,UserPrincipalName
```

If password policy rejects the password, use a compliant unique password; do not lower policy. Sign in to CL01 with LAB\priya or the UPN and complete the required password change. Do not use this ordinary account for domain administration.

### 9.2 Group types and scopes

Security groups can be used in permissions. Distribution groups primarily support distribution lists and are not security-enabled for access control.

| Scope | Typical permissible membership (same forest/trusted domains as applicable) | Permission design |
|---|---|---|
| Global | Accounts and global groups from its own domain | Represent job roles; can be granted access in trusting domains |
| Domain Local | Accounts and groups from permitted domains; subject to nesting restrictions | Assign permissions to resources in its own domain |
| Universal | Accounts, global and universal groups across the forest | Forest-wide role aggregation; affects GC replication |

A common single-domain pattern is **AGDLP**: Accounts → Global groups → Domain Local groups → Permissions. In multi-domain environments use AGUDLP where useful, adding universal groups. Do not add each employee directly to every folder.

```powershell
$groups = "OU=Groups,OU=Lab,$((Get-ADDomain).DistinguishedName)"
New-ADGroup -Name 'GG_ReportReaders' -GroupScope Global `
 -GroupCategory Security -Path $groups
New-ADGroup -Name 'DL_FS01_Reports_Read' -GroupScope DomainLocal `
 -GroupCategory Security -Path $groups
Add-ADGroupMember 'GG_ReportReaders' -Members priya
Add-ADGroupMember 'DL_FS01_Reports_Read' -Members 'GG_ReportReaders'
Get-ADGroupMember 'DL_FS01_Reports_Read' -Recursive
```

The group chain is directory-side membership. Existing Windows logon sessions and tickets may still have old group information. Sign out and back into CL01 for an unambiguous test; resource sessions may also need reconnecting.

### 9.3 Common operations and lifecycle

| Action | Tool example |
|---|---|
| Read user | Get-ADUser priya -Properties Enabled,Department |
| Update department | Set-ADUser priya -Department 'Finance' |
| Unlock | Unlock-ADAccount priya |
| Disable | Disable-ADAccount priya |
| Re-enable (authorized) | Enable-ADAccount priya |
| Reset password | Set-ADAccountPassword priya -Reset -NewPassword (Read-Host -AsSecureString) |
| Inspect group | Get-ADGroupMember GG_ReportReaders |
| Remove specific membership | Remove-ADGroupMember GG_ReportReaders -Members priya |
| Read inactive candidates | Search-ADAccount -AccountInactive -UsersOnly -TimeSpan 90.00:00:00 |

These are examples, not a sequence to run on the lab immediately. Read account state and approved request before changing anything. Inactivity output is not a safe deletion list: consider replicated last-logon approximation, service accounts, leaves, dependencies and retention requirements.

User lifecycle: request → unique identity → minimum rights → manager/owner approval → ongoing access review → disable on departure → revoke relevant existing sessions and application access → preserve data according to policy → delete only after approved retention.

### 9.4 Computer and service identities

A computer account authenticates the machine independently of the signed-in user. A service can run under LocalSystem, a virtual account, a local or domain account or a managed service account as supported. Different choices change which identity accesses network resources.

Use dedicated least-privilege service identities. Do not run server applications as Domain Admin. A standalone MSA (sMSA) is scoped to one computer; a gMSA can support multiple authorized hosts; Windows Server 2025 also introduces delegated MSA (dMSA), which has distinct migration and security prerequisites. Evaluate its current documentation before use. See Chapter 14 for gMSA.


---

# Part III — Follow identity, authentication and authorization end to end

## 10. Authentication: from the Windows sign-in screen to a file server

### 10.1 The Windows components

| Component | Responsibility |
|---|---|
| Winlogon | Interactive sign-in and session-related coordination |
| Credential provider | Collects supported sign-in credentials on the sign-in UI |
| LSA/LSASS | Security policy, logon processing, authentication packages |
| Security Support Provider Interface (SSPI) | Interface applications use to negotiate supported authentication |
| Negotiate | Selects an available suitable security mechanism, commonly Kerberos or NTLM |
| KDC on a DC | Issues Kerberos tickets |
| Netlogon | Supports domain secure channels and applicable DC-mediated validation |
| Resource server | Validates the authentication exchange and applies authorization rules |

This is a simplified model: Windows Hello for Business, smart cards, cached logon, and other mechanisms change some steps. Local and domain users may encounter different authentication paths even when using the same desktop.

### 10.2 Kerberos from scratch

Kerberos is an authentication protocol based on tickets. Its participants are a client, a service and the trusted Key Distribution Center (KDC). The KDC has two logical functions: the Authentication Service (AS) and Ticket Granting Service (TGS).

A **ticket** is cryptographically protected evidence issued for a particular purpose. A session key protects parts of a subsequent exchange. A TGT is for requesting service tickets, not permission to access every service.

**Kerberos: fresh ticket path, simplified.**

```mermaid
sequenceDiagram
    participant C as CL01 domain client
    participant K as DC01 KDC
    participant S as FS01 file server
    C->>K: AS-REQ with supported preauthentication
    K-->>C: AS-REP with TGT and client data
    C->>K: TGS-REQ with TGT for cifs/FS01
    K-->>C: TGS-REP with service ticket
    C->>S: SMB session setup with AP-REQ
    S-->>C: Mutual authentication when requested
    C->>S: Request Finance folder
    S->>S: Evaluate resource ACL
    S-->>C: Permitted or denied
    Note over C,K: Cached valid tickets may skip earlier exchanges
```

Step by step:

1. CL01 uses DNS and DC Locator to find a DC in LAB.
2. The client proves the domain user's identity to the KDC using the supported initial authentication method. In password-based Kerberos preauthentication, secret-derived keys are involved; the password is not simply sent as plaintext to the KDC.
3. The KDC returns a TGT protected for the ticket-granting service, plus client-side key information. The client retains the ticket within its security context.
4. To open a named SMB share, the client asks for a service ticket associated with an appropriate service principal name (SPN).
5. The KDC issues a service ticket protected for the service identity. The client presents it to FS01, along with an authenticator.
6. The service validates the exchange. Windows uses authorization data, including applicable group information, to build or evaluate a security context.
7. FS01 checks share and NTFS permissions. The operation may be denied even though Kerberos succeeded.

A **PAC** (Privilege Attribute Certificate) carries Windows authorization-related information in applicable Kerberos tickets. It is not a file permission list; resource authorization still occurs at the resource.

Ticket lifetime, renewal, caching and encryption types are governed by policy and platform support. Do not assume every file access issues fresh tickets or every successful service ticket means a resource was accessed.

### 10.3 SPN and key identities

A Service Principal Name associates a service endpoint with the AD account whose security identity is appropriate for that service. Examples include HOST/fs01.lab.example, LDAP/dc01.lab.example and HTTP/app01.lab.example. SMB typically uses CIFS service naming, which can also be serviced through applicable HOST mappings.

Kerberos requires the KDC and service to agree on the target principal and service key. Misregistered or duplicate SPNs can lead to failures; IP-address access or alias use can affect mechanism selection.

Read-only discovery:

```powershell
setspn -L FS01
setspn -Q HTTP/app01.lab.example
Get-ADComputer FS01 -Properties ServicePrincipalName
```

Do not register SPNs on guessed accounts. Identify the actual service identity, check uniqueness and follow the application deployment guide. Use the supported registration method with duplicate checking, approved change and rollback plan.

### 10.4 Kerberos lab (normal, authorized access)

After creating the share in Chapter 12, sign in as Priya on CL01. Use the FQDN consistently.

```powershell
whoami
whoami /groups
klist
Get-ChildItem '\\fs01.lab.example\Reports'
klist
```

Observe the existing TGT and any relevant service ticket. A cached ticket may already exist. On the DC, search the 4768/4769 events where corresponding auditing is enabled; on FS01, inspect 4624 logon type 3, share-access events and file-system auditing if configured. Compare user, service, source, host and time; do not join events merely because their IDs occur close together.

### 10.5 NTLM from scratch

NTLM is a challenge-response authentication protocol. The server provides a challenge; the client computes a response based on credential-derived information and protocol inputs. The server can validate local accounts locally or use appropriate domain validation through the secure channel for domain accounts.

**NTLM network authentication when applicable.**

```mermaid
sequenceDiagram
    participant C as Client
    participant S as Target server
    participant D as Domain controller
    C->>S: NTLM negotiation
    S-->>C: Challenge
    C->>S: Challenge response
    opt Domain account validation
        S->>D: Validate via Netlogon
        D-->>S: Validation result
    end
    S->>S: Authenticate and evaluate resource permissions
    S-->>C: Access result
```

NTLM supplies authentication, not universal encryption. It lacks several properties of modern Kerberos use and should be reduced where application compatibility allows. Windows may select NTLM for certain legacy, workgroup or name-resolution/SPN scenarios. A failure of Kerberos does not guarantee a fallback is allowed.

| Aspect | Kerberos | NTLM |
|---|---|---|
| Basis | Tickets, keys | Challenge-response |
| Typical domain infrastructure | KDC and DNS/SPN discovery | Server and applicable domain validation |
| Service identity | Target principal/SPN | Different mechanism; not the same service-ticket model |
| Mutual authentication | Supported | Not equivalent to Kerberos mutual authentication |
| Common log evidence | 4768, 4769 on DC; target 4624 | 4776 on validating authority; target 4624; NTLM diagnostics |

Do not deliberately downgrade authentication in production to demonstrate this. Audit actual mechanism usage before any restriction.

### 10.6 Interactive versus network logon

| Logon type in 4624 | Meaning (common) |
|---|---|
| 2 | Interactive console sign-in |
| 3 | Network logon |
| 4 | Batch |
| 5 | Service |
| 7 | Unlock |
| 9 | NewCredentials |
| 10 | RemoteInteractive (e.g. RDP) |
| 11 | CachedInteractive |

A user may sign into a laptop offline using cached domain logon information if permitted. This is not fresh authentication by a DC. Offline logon does not guarantee network access. Windows Hello for Business and smart-card authentication change the initial proof of identity; do not assume password-based behavior for them.

## 11. LDAP — read and modify the directory

LDAP (Lightweight Directory Access Protocol) is a protocol for directory operations. It is not the same as Kerberos: LDAP can use Kerberos/SASL for authentication, then perform directory queries. LDAP can also support other bind mechanisms. A bind is an authentication operation; search, modify, add and delete are directory operations authorized separately.

| Component of search | Example |
|---|---|
| Server | dc01.lab.example |
| Base DN | OU=Lab,DC=lab,DC=example |
| Scope | Base, OneLevel, Subtree |
| Filter | (&(objectCategory=person)(objectClass=user)(department=Finance)) |
| Attributes | distinguishedName, sAMAccountName, department |
| Result | Only permitted objects/attributes matching the criteria |

```powershell
$lab = "OU=Lab,$((Get-ADDomain).DistinguishedName)"
Get-ADUser -LDAPFilter '(&(objectCategory=person)(objectClass=user)(department=Finance))' `
 -SearchBase $lab -Properties Department |
 Select-Object SamAccountName,Department,DistinguishedName
```

AD PowerShell commonly communicates using AD Web Services (9389), even when a command accepts an LDAP filter. This exercise demonstrates directory query semantics, not proof of a direct LDAP network connection.

### 11.1 Direct LDAP inspection with ldp.exe

On a management host with AD tools: start ldp.exe → Connection → Connect → DC FQDN and port 389 → Connection → Bind using approved current logged-on credentials/Negotiate → View → Tree → enter the lab base DN → expand/query objects. Respect the server's signing/TLS requirements. For LDAPS after certificate setup, connect using 636 and SSL and validate the certificate chain, name and trust before binding.

Do not use cleartext simple binds with real credentials. For applications, use supported SASL or validated TLS as appropriate. LDAP signing protects integrity, sealing can provide confidentiality in applicable SASL contexts, TLS protects the connection, and channel binding ties applicable authentication to its TLS session. One does not blindly substitute for another.

### 11.2 Application versus Windows domain login

An application might query a user's group membership through LDAP to build its own authorization mapping. It may authenticate users with LDAP, Windows integrated authentication, or cloud tokens. Its decisions are still application-specific; simply being in AD does not give access to every application.

---

## 12. Authorization: tokens, ACLs, shares and delegation

**AGDLP and the effective permission decision.**

```mermaid
flowchart LR
    A["Account"] --> G["Global group"]
    G --> L["Domain local group"]
    L --> P["Share or NTFS permission ACE"]
    A --> T["Authenticated access token"]
    G --> T
    L --> T
    T --> E["Resource access check"]
    P --> E
    E --> R["Effective grant or denial"]
```

### 12.1 Access token

An access token is a Windows security structure associated with a process or thread. It contains the user SID, applicable group SIDs and other security attributes, including privileges and integrity information. Windows uses this context to evaluate operations.

Privileges (e.g. specific backup or time-setting rights) are not identical to permissions on an individual object. User Account Control (UAC) can affect administrator token elevation. Being a member of Administrators does not mean every unelevated process holds a fully elevated token.

```powershell
whoami /user
whoami /groups
whoami /priv
```

### 12.2 ACL anatomy

| Concept | Meaning |
|---|---|
| Security descriptor | Owner, access control information and related metadata |
| DACL | Discretionary access control list: allow/deny ACEs |
| SACL | System access control list: auditing rules and related system ACL information |
| ACE | Access control entry: identity, operation, allow/deny or audit flags, inheritance |
| Inheritance | Rules passed from parent to child where applicable |
| Effective access | Result of evaluating the request, token, ACLs and other restrictions |

An explicit deny can matter, but the statement “deny always wins” omits ACE ordering, inheritance and access-check details. Use effective-access tooling and test the precise operation.

### 12.3 Lab: secure the Reports folder using AGDLP

On FS01 as an authorized administrator, create an entirely new folder. Inspect existing path first and do not overwrite a real share or weaken existing ACLs.

```powershell
$folder = 'C:\Reports'
New-Item -ItemType Directory -Path $folder
Set-Content -Path "$folder\Welcome.txt" -Value 'Finance lab document'

# Inspect inherited NTFS permissions before changing them.
icacls $folder
```

In the lab folder → Properties → Security → Advanced, ensure SYSTEM and intended administrators retain their required access. Remove unintended inherited access only on this newly created isolated folder if necessary; document the initial descriptor. Add LAB\DL_FS01_Reports_Read with Read & execute, List folder contents and Read (as appropriate for a read-only group). Verify the final ACL.

```powershell
New-SmbShare -Name 'Reports' -Path $folder `
 -ReadAccess 'LAB\DL_FS01_Reports_Read' `
 -FullAccess 'BUILTIN\Administrators'
Get-SmbShareAccess -Name Reports
Get-Acl $folder | Format-List
```

The server's local Administrators group label can vary by language; verify local identifiers rather than blindly applying the string.

On CL01 sign in as Priya:

```powershell
Get-Content '\\fs01.lab.example\Reports\Welcome.txt'
```

Expected: permitted read. A write attempt against a disposable test filename should fail for the read-only identity. Test an authorized second ordinary test account without the Finance group; expected access denied assuming no unintended permission grants. Check group/token refresh and both layers of access.

**Why two ACLs?** The SMB share has its own permissions; the underlying filesystem has its own NTFS ACL. For network file access both need to allow the operation. Local access does not go through the SMB share ACL.

Cleanup only after other labs: remove the specific lab share and preserve/delete the lab folder only after confirming that it contains no required data. Never modify default administrative shares for this exercise.

### 12.4 Delegate AD administrative control without Domain Admin

Begin in ADUC → enable Advanced Features if needed → right-click the isolated Finance OU → Delegate Control → select a dedicated helpdesk group → choose only approved tasks (for example reset user passwords and require password change). Inspect the OU's Security → Advanced afterward. Use a separate ordinary helpdesk user and confirm that:

- The approved task succeeds for a separate temporary test user created in the Finance OU (not Priya in People).
- The same task is denied for an out-of-scope test user.
- The helper cannot change unrelated group membership, GPOs or sensitive admin accounts.

Do not grant GenericAll/Full Control merely for convenience. Review nested groups, ownership, inheritance and sensitive permissions. AdminSDHolder/SDProp protect certain privileged accounts/groups by applying protected ACL behavior; delegated OU rights may not apply to those objects. Do not edit AdminSDHolder to fix ordinary helpdesk access.

---

# Part IV — Centralized policy and managed identity

## 13. Group Policy: from configuration to enforcement

### 13.1 GPO architecture

A Group Policy Object (GPO) is a collection of configuration settings. It is not the OU, and creating a GPO does not necessarily cause a machine to apply it.

**Group Policy storage and client enforcement.**

```mermaid
flowchart TD
    A["Administrator using GPMC"] -->|"LDAP or RPC"| B["GPC metadata in AD"]
    A -->|"SMB"| C["GPT files in SYSVOL"]
    B --> D["AD replication between DCs"]
    C --> E["DFSR between DCs"]
    F["Client"] --> G["DC Locator"]
    G --> D
    G --> E
    D --> H["Read linked GPO metadata"]
    E --> I["Read policy files via SYSVOL share"]
    H --> J["Group Policy client evaluates applicability"]
    I --> J
    J --> K["Client-side extensions and local effective settings"]
```

Each GPO has a GUID. Directory metadata includes versioning and policy status; SYSVOL contains files under the domain Policies directory, typically a GUID-named folder. Registry-based policy can use Registry.pol; other extensions use other policy files. Do not manually edit these files.

Computer Configuration applies based on computer placement and scope (e.g. machine security settings). User Configuration applies based on user placement and scope under normal processing. Local policy exists even without domain membership.

### 13.2 Policy processing and precedence

Normal order: **LSDOU** — Local → Site → Domain → Organizational Units from parent to child. Later applicable conflicting settings commonly take precedence, but extension-specific behavior, enforced links, block inheritance and filters matter. On a given scope, link order 1 has highest usual link precedence.

| Mechanism | Effect |
|---|---|
| GPO link | Associates GPO with site/domain/OU |
| Link enabled | Whether this link is used |
| GPO status | Optionally disables user or computer configuration portion |
| Security filtering | Controls Read and Apply Group Policy eligibility |
| WMI filter | Conditions evaluated on target machine |
| Block inheritance | Blocks non-enforced inherited links |
| Enforced link | Resists lower-level overrides/block inheritance for its settings |
| Loopback Merge | Adds user settings based on computer OU after regular user list |
| Loopback Replace | Uses user policy list based on computer location instead of regular user location |
| Preferences | Configurations such as mapped drives; may persist when no longer in scope unless configured otherwise |

A Windows client reads and applies policy. A DC does not push every registry setting to each computer at the moment it is configured. Some changes require foreground processing, logoff/logon or restart. Background refresh typically occurs periodically with variation; do not assume an exact immediate interval.

### 13.3 Lab: create, link, apply and inspect

On GPMC choose Group Policy Objects → New → Lab-Workstation-Lock → Edit. In Computer Configuration → Policies → Windows Settings → Security Settings → Local Policies → Security Options, find **Interactive logon: Machine inactivity limit** and set a reasonable lab-only value, e.g. 900 seconds. This demonstrably changes a machine setting without disabling a security control. Keep access to the VM console.

Link Lab-Workstation-Lock to OU=Workstations,OU=Lab. Do not link it at the forest root or domain level. Inspect the default security filtering, computer settings enabled state and the CL01 object location.

PowerShell operations for the link (if not already created through UI):

```powershell
Import-Module GroupPolicy
New-GPO -Name 'Lab-Workstation-Lock'
New-GPLink -Name 'Lab-Workstation-Lock' `
 -Target 'OU=Workstations,OU=Lab,DC=lab,DC=example'
Get-GPO -Name 'Lab-Workstation-Lock'
Get-GPInheritance -Target 'OU=Workstations,OU=Lab,DC=lab,DC=example'
```

Edit the setting using GPMC as above. On CL01 run:

```powershell
gpupdate /target:computer /force
gpresult /r /scope computer
gpresult /h "$env:TEMP\ADLab-GPResult.html"
Get-WinEvent -LogName 'Microsoft-Windows-GroupPolicy/Operational' -MaxEvents 30
```

Use elevated PowerShell for full computer report. Confirm the setting and observed behavior. Inspect the report for applied and denied GPOs. If the setting requires a restart or new session, record that explicitly.

**Undo:** restore the original setting using approved policy changes, or remove the lab link and verify actual effective settings. Removing a policy link does not guarantee every locally persisted setting returns automatically; Group Policy Preferences and security settings can have persistence behavior. Remove the lab GPO only once it is no longer in use and backed up if needed.

### 13.4 GPO design at scale

Keep domain-level account policies intentional. Use separate, focused GPOs for workstation/server security, user settings, firewall, audit policy and software settings. Use a pilot OU, report comparison, rollback path and change approval. Avoid broad changes to Default Domain Policy and Default Domain Controllers Policy.

Administrative Templates (ADMX/ADML) define how settings are displayed and represented. An optional central store in SYSVOL allows administrators to use consistent definitions. Updating templates does not automatically change all existing policies.

### 13.5 GPO backup and auditing

```powershell
New-Item -ItemType Directory -Path C:\ADLab\GPOBackup
Backup-GPO -Name 'Lab-Workstation-Lock' -Path C:\ADLab\GPOBackup
Get-GPOReport -Name 'Lab-Workstation-Lock' -ReportType Html `
 -Path C:\ADLab\Lab-Workstation-Lock.html
```

Store backups securely. GPO backup is not forest recovery. Links, OU structure and external dependencies need separate documentation and recovery planning.

## 14. Password policy, LAPS and managed service accounts

### 14.1 Password and lockout policy

```powershell
Get-ADDefaultDomainPasswordPolicy
Get-ADFineGrainedPasswordPolicy -Filter *
Get-ADUserResultantPasswordPolicy priya
```

A null/no-result fine-grained policy result can mean the default domain password policy applies; inspect that default separately.

The domain account policy governs applicable domain account password requirements and lockout behavior. Linking an ordinary password GPO to a user OU does not automatically create a different domain password policy for those users. Fine-grained password policies (Password Settings Objects, PSOs) can target users or global security groups, with precedence rules. Use AD Administrative Center → domain → System → Password Settings Container → New Password Settings, and apply a lab-only approved policy to a dedicated test global group. Verify the resultant policy and remove the lab association after testing.

Prefer long unique passwords, compromised-password protection where supported, stronger sign-in authentication, and risk-based policy. Carefully design lockout thresholds to balance password guessing resistance and denial-of-service risk. Do not intentionally lock real accounts for testing; use a dedicated lab account and stop once the intended verification is achieved.

### 14.2 Windows LAPS

Windows Local Administrator Password Solution manages local administrator passwords on supported devices, optionally backing them up to AD DS in this course. It reduces the risk of one reused local password compromising many machines.

AD-backed deployment plan:

1. Verify OS updates and supported Windows LAPS capabilities; distinguish Windows LAPS from legacy Microsoft LAPS.
2. Plan schema update using authorized administrators and documented change approval; it is a forest-wide change.
3. Delegate computer self-permission to update appropriate attributes on the intended OU. Delegate password read only to a narrowly authorized support group.
4. Configure a GPO for Windows LAPS at Computer Configuration → Administrative Templates → System → LAPS, selecting backup directory, managed account, password settings and applicable encryption/protection settings.
5. Apply to a pilot workstation and examine the LAPS operational log and attribute metadata using approved management tools.
6. Test retrieval only through an authorized secure workflow; never export actual passwords to the SIEM, screenshots or transcripts.

Example read-only discovery:

```powershell
Get-Command -Module LAPS
Get-WinEvent -ListLog '*LAPS*'
```


**Optional concrete pilot commands** (only in the disposable forest after approval and a verified Windows LAPS module):

```powershell
# One-time forest schema extension; inspect and obtain authorization first.
Update-LapsADSchema
$ou = 'OU=Workstations,OU=Lab,DC=lab,DC=example'
Set-LapsADComputerSelfPermission -Identity $ou
Find-LapsADExtendedRights -Identity $ou
```

Create an approved password-reader security group in the lab and delegate it with Set-LapsADReadPasswordPermission targeting this OU only. For encrypted password backups, the designated decryption principal must also be configured appropriately; read permission is not automatically decrypt permission. Select supported encryption at the appropriate domain functional level and confirm client policy support. On CL01 run gpupdate and, if supported, Invoke-LapsPolicyProcessing from an authorized local administration session. Check the Windows LAPS operational channel and authorized management metadata without exposing the managed password. Treat password retrieval and post-use rotation as sensitive support operations.

Do not undo the schema extension by attempting to delete schema attributes. Restore/remove the pilot configuration and delegated permissions according to the documented plan; retain recovery access.

### 14.3 gMSA: group Managed Service Account

A gMSA is a domain service identity whose password management is handled by AD and supported hosts. It avoids administrators distributing static service passwords. It is not a standard interactive user account.

Conceptual flow: a KDS root key enables generation of managed passwords; the gMSA has an authorized set of hosts; an approved host retrieves the required managed password through the supported system mechanism; a compatible service runs using the gMSA.

Lab preparation (dedicated domain, suitable functional level and supported server):

```powershell
Get-KdsRootKey
# Create a KDS root key only if no suitable key exists and the change is approved.
# In a new lab, use Add-KdsRootKey -EffectiveImmediately and allow the
# documented convergence waiting period (up to 10 hours; verify healthy replication) before using it.
Get-ADServiceAccount -Filter *
```

Use a dedicated security group of eligible service hosts. Once the KDS prerequisite and convergence are satisfied:

```powershell
$base = (Get-ADDomain).DistinguishedName
New-ADGroup -Name 'GG-gMSA-Web-Hosts' -GroupScope Global `
 -GroupCategory Security -Path "OU=Groups,OU=Lab,$base"
Add-ADGroupMember 'GG-gMSA-Web-Hosts' -Members (Get-ADComputer FS01)
New-ADServiceAccount -Name 'svcLabWeb' `
 -DNSHostName 'svcLabWeb.lab.example' `
 -PrincipalsAllowedToRetrieveManagedPassword 'GG-gMSA-Web-Hosts'
```

On authorized FS01 install the AD PowerShell management tools if required, refresh machine group context as needed (planned restart if appropriate), then:

```powershell
Install-ADServiceAccount -Identity svcLabWeb
Test-ADServiceAccount -Identity svcLabWeb
```

Configure a compatible test service using the application's documented gMSA setup and account LAB\svcLabWeb$. Validation of account retrieval does not prove the application runs or has access to its resources. Check service identity, operation and logs. Grant only required application permissions. Remove the service dependency before removing the test gMSA; do not delete shared KDS root keys as lab cleanup.

---

# Part V — Scale Active Directory and keep it available

## 15. Add DC02 and understand replication

### 15.1 Why two domain controllers?

AD DS uses multi-master replication for most writable directory changes. The second DC is not merely a passive standby. It can authenticate users, process eligible directory writes, serve DNS when configured, and replicate changes. Some operations are intentionally coordinated by FSMO roles in Chapter 17.

A second DC improves availability but is not a backup: accidental deletions and malicious directory changes can replicate.

### 15.2 Deploy DC02

Prepare Windows Server DC02 at 10.10.10.11 with DNS pointing to DC01, correct time and network access. Check DNS/locator; join the domain as a member (authorized), restart, then install AD DS.

```powershell
Install-WindowsFeature AD-Domain-Services -IncludeManagementTools
$cred = Get-Credential
$dsrm = Read-Host 'DC02 unique DSRM password' -AsSecureString

Test-ADDSDomainControllerInstallation -DomainName 'lab.example' `
 -Credential $cred -InstallDns -SafeModeAdministratorPassword $dsrm
```

After successful prerequisites:

```powershell
Install-ADDSDomainController -DomainName 'lab.example' `
 -Credential $cred -InstallDns -SafeModeAdministratorPassword $dsrm
```

Use appropriately authorized credentials. Do not select a new forest. Allow restart and initial replication. In GUI: Promote → Add a domain controller to an existing domain → DNS/GC selection → site selection → DSRM → prerequisite review → install.

Once healthy, configure DCs' DNS client settings according to the approved multi-DC DNS plan and configure members to use both internal DNS servers. Do not point both DCs exclusively at an unavailable partner.

### 15.3 Replication internals

- **KCC** (Knowledge Consistency Checker) constructs replication topology and connection objects.
- **Connection object** defines a replication relationship for the receiving DC.
- **Naming context** determines which partition is replicated to which DCs.
- **USN** (Update Sequence Number) is a local monotonically increasing update number within a particular database invocation; it is not globally comparable across DCs.
- **Invocation ID** identifies a DC database replication incarnation. It matters for supported virtualization/restore safety.
- **High-watermark and up-to-dateness vector** track which updates a destination has received; they help avoid repeatedly replicating already known changes.
- **Attribute metadata** tracks originating controller/version/time information used for replication conflict resolution.

DCs generally pull replicated directory updates from appropriate partners. Intrasite change notifications support relatively fast propagation; intersite replication is affected by site-link schedules, cost, network and topology. Do not assume an exact time or that two concurrent changes always resolve using the most recent local clock.

AD directory replication uses DRS-based RPC mechanisms, not LDAP copying each row or SMB file-copying ntds.dit. SYSVOL uses DFS Replication separately.

### 15.4 Prove replication with a harmless change

```powershell
repadmin /replsummary
repadmin /showrepl DC01
repadmin /showrepl DC02
Get-ADReplicationFailure -Target 'lab.example' -Scope Domain
Get-ADDomainController -Filter * | Select-Object HostName,Site,IsGlobalCatalog,IsReadOnly
```

On a management host:

```powershell
$old = (Get-ADUser priya -Server DC01 -Properties Description).Description
$marker = "ADLab-replication-$([guid]::NewGuid())"
Set-ADUser priya -Server DC01 -Description $marker
Get-ADUser priya -Server DC01 -Properties Description
Get-ADUser priya -Server DC02 -Properties Description
repadmin /showobjmeta DC02 "CN=Priya Test,OU=People,OU=Lab,DC=lab,DC=example"
```

Wait for replication if necessary, compare actual marker on both DCs and inspect metadata. Restore original Description on DC01 (use -Clear Description when it was previously empty) and verify convergence again. Avoid forcing replication repeatedly when troubleshooting; inspect network, DNS, RPC and topology first.

### 15.5 Verify SYSVOL independently

```powershell
Get-ChildItem '\\dc01.lab.example\SYSVOL\lab.example\Policies'
Get-ChildItem '\\dc02.lab.example\SYSVOL\lab.example\Policies'
dcdiag /test:SysVolCheck
dcdiag /test:NetLogons
Get-WinEvent -LogName 'DFS Replication' -MaxEvents 30
```

Use an approved GPO version change to compare AD metadata and SYSVOL policy versions from both DCs. Do not create manual conflicting policy files. Use supported DFSR diagnostics (including backlog checks where available) if symptoms persist.

---

## 16. Sites, subnets, global catalog and RODC

Suppose a branch network is 10.20.20.0/24, connected to headquarters through a routed WAN. Create site records only when actual network topology supports them. A subnet object maps a network to a site for DC selection and replication planning; it does not configure IP routing or DHCP.

GUI: Active Directory Sites and Services → Sites → New Site (choose appropriate link) → Subnets → New Subnet → prefix and site. Review site links under Inter-Site Transports → IP, costs and schedules. Move DC server object into an appropriate site only when network placement is planned.

```powershell
Get-ADReplicationSite -Filter *
Get-ADReplicationSubnet -Filter *
Get-ADReplicationSiteLink -Filter *
```

In a test with real routed subnets, configure the existing HQ site/subnet before adding a branch; avoid duplicate/overlapping subnet definitions. Verify with nltest /dsgetsite and /dsgetdc on actual clients.

### Global catalog

GC supports forest-wide search and applicable universal group membership lookup. Use port 3268 or TLS-protected 3269 when appropriate; not all attributes exist in the partial attribute set. In a simple one-domain forest it is common for all writable DCs to be GCs. Plan GC placement for multi-domain/branch availability.

### Read-only domain controller (RODC)

An RODC is useful when a branch site has limited physical protection or constrained administration. It holds a read-only AD replica and does not accept general directory writes locally. Password Replication Policy (PRP) controls which secrets may be cached. Some credentials are not allowed to be cached; do not broadly expand caching. Writes are referred/handled through writable DCs as applicable.

Deploy a separate RODC only after an approved site/credential caching plan, a writable DC/DNS path and supported role selection. Verify IsReadOnly and PRP, test a dedicated user and branch connectivity, and document what happens when writable DCs are unavailable. RODC does not replace backup or forest security.

## 17. FSMO roles, functional levels and DC lifecycle

### 17.1 The five FSMO (Flexible Single Master Operations) roles

Most writes are multi-master, but specific operations require a known authority.

| Role | Scope | Responsibility | If unavailable |
|---|---|---|---|
| Schema Master | Forest | Coordinates schema changes | Schema changes affected; ordinary logons may still function |
| Domain Naming Master | Forest | Coordinates changes to forest domain/application partition namespace | Adding/removing relevant partitions/domains affected |
| RID Master | Domain | Allocates RID pools for security principal creation | Existing pools permit creation until exhausted |
| PDC Emulator | Domain | Key role in password-change coordination, time hierarchy, compatibility and administration | Specific time/password/management behavior affected; other DCs still authenticate in many cases |
| Infrastructure Master | Domain | Maintains certain cross-domain reference information | Cross-domain maintenance affected, depending on GC/forest configuration |

```powershell
netdom query fsmo
Get-ADForest | Select-Object SchemaMaster,DomainNamingMaster,ForestMode
Get-ADDomain | Select-Object PDCEmulator,RIDMaster,InfrastructureMaster,DomainMode
```

Do not confuse PDC Emulator with the sole primary DC of older single-master designs. A change in FSMO holder does not transfer all ordinary authentication traffic.

### Planned transfer versus seizure

A transfer moves the role cooperatively while the current holder is available. Seizure is an exceptional recovery step when the holder cannot return safely. Do not seize as a routine failover test.

For a planned lab transfer only after both DCs and replication are healthy, use the relevant MMC console or supported AD PowerShell command, e.g. transfer one approved role to DC02:

```powershell
Move-ADDirectoryServerOperationMasterRole -Identity DC02 `
 -OperationMasterRole PDCEmulator
netdom query fsmo
```

Confirm holder, time configuration and health; transfer back if that is the lab's original design. Production PDC changes require explicit time hierarchy and monitoring review. Do not add a force option merely because normal transfer fails.

### 17.2 Functional levels

Forest and domain functional levels control directory capabilities and supported DC operating-system combinations. They do not directly determine the versions of ordinary domain member computers. Windows Server 2025 supports newer directory capabilities; choose levels based on compatibility and documented prerequisites, not on the newest label.

```powershell
(Get-ADForest).ForestMode
(Get-ADDomain).DomainMode
```

Check supported upgrade/rollback paths, replication, backup, application compatibility and all DC versions before raising levels. Do not treat reduction as always possible.

### 17.3 Add, upgrade and retire DCs

Plan capacity, DNS, site, GC, FSMO, time, backups, patched OS and replication separately. A typical migration is: add healthy new supported DCs → verify full operation → transfer applicable FSMO roles → verify DNS and dependencies → gracefully demote retiring DCs using AD DS deployment tooling → remove stale DNS/site objects where appropriate.

Forced removal and metadata cleanup are recovery procedures, not normal retirement. Do not remove the last DC of a domain without an intentional domain-removal plan. Do not revert individual DC VM snapshots casually; supported virtualization safeguards do not replace AD-aware backup and recovery.

---

## 18. Domains, trees, trusts and delegation

### 18.1 Trusts

A trust allows one domain/forest to accept identity authentication from another through supported trust mechanisms. It does not automatically grant resource access.

If resource domain LAB trusts account domain PARTNER, users from PARTNER can be authenticated for access to appropriate LAB resources, assuming trust configuration allows it. LAB resource ACLs still determine authorization. Keep trust direction distinct from the direction in which a user accesses a resource.

| Trust | Typical behavior |
|---|---|
| Parent/child | Automatically established two-way transitive trust in forest |
| Tree-root | Automatic two-way transitive relationship within forest |
| Shortcut | Explicit optimization for selected domains in same forest |
| External | Explicit relationship, generally non-transitive |
| Forest | Explicit trust between forest roots; forest-wide trust path subject to settings |
| Realm | Trust with a Kerberos realm subject to configuration |

Transitive means the relationship can extend through applicable trust paths, not “every user gets every permission.” Selective authentication may require explicit allowance to authenticate to selected resources. SID filtering and trust security settings must not be disabled simply to fix access.

```powershell
Get-ADTrust -Filter * |
 Select-Object Name,Direction,TrustType,IntraForest,ForestTransitive,SelectiveAuthentication
nltest /domain_trusts
```

For a later multi-forest lab create a separate isolated forest, explicitly configure DNS resolution and an approved narrowly scoped trust in AD Domains and Trusts. Verify trust using supported wizard validation, then grant one dedicated group read permissions to one lab resource. Test both allowed and denied accounts. Removing a trust affects dependent users/apps; remove only the lab relationship with the owners' approval.

### 18.2 Kerberos delegation versus administrative delegation

Administrative delegation gives a person/group permission to perform directory operations (Chapter 12). Kerberos delegation concerns a service acting on behalf of a client to reach a downstream service.

Example: Priya authenticates to APP01; APP01 needs to access a database using Priya's identity. This is a multi-hop authentication problem. Constrained delegation limits approved downstream services; resource-based constrained delegation is configured on the receiving resource's security identity. Unconstrained delegation has broad exposure and should be avoided where feasible.

Inspect and govern delegation attributes and allowed service/host relationships as privileged configuration. Design with application owners, avoid broad or unnecessary delegation and audit changes. Do not assume enabling delegation is a generic fix for access denied.


---

# Part VI — Integrate the surrounding infrastructure

## 19. AD-integrated DNS and DHCP

### 19.1 DNS zones and replication

DNS is a separate service, and its records can be stored in different ways. A primary file-backed zone uses DNS server zone storage. An AD-integrated zone stores DNS data in AD and replicates it according to its selected replication scope. DNS on multiple writable DCs can accept appropriate updates and replicate them via directory replication. Secondary zones are read-only copies obtained through zone transfers.

The AD domain name and its DNS zones are closely related but are different entities. DomainDnsZones and ForestDnsZones are application partitions commonly used for AD-integrated DNS. _msdcs contains critical locator-related records.

On DC01:

```powershell
Get-DnsServerZone | Select-Object ZoneName,ZoneType,IsDsIntegrated,DynamicUpdate
Get-DnsServerResourceRecord -ZoneName 'lab.example' -RRType SRV
Get-DnsServerForwarder
```

In DNS Manager inspect Forward Lookup Zones, _msdcs and the domain zone, then Properties: Type, replication scope and dynamic updates. Secure dynamic updates authenticate eligible update requests. Do not allow nonsecure updates as an easy fix for AD registrations. DNS forwarding to external resolvers is separate from AD zone authority.

A reverse zone is useful for many administration/diagnostic workflows; not every AD operation requires a PTR record. Create a reverse zone only for an actual managed subnet, specify its intended replication and secure-update behavior, and check for existing zones before adding it.

### 19.2 DHCP in an AD domain

DHCP (Dynamic Host Configuration Protocol) supplies IP addresses and options to clients. It does not authenticate a Windows domain user; it can provide the correct DNS server and DNS suffix, enabling subsequent AD discovery.

**DHCP address assignment enables subsequent DNS discovery.**

```mermaid
sequenceDiagram
    participant C as DHCP client
    participant H as DHCP server
    participant D as Internal DNS
    C->>H: Discover
    H-->>C: Offer
    C->>H: Request
    H-->>C: Acknowledgement with lease and options
    C->>D: Query domain DC locator records
    D-->>C: Domain service records
    Note over C,D: Lease includes address, prefix, DNS and other configured options
```

A DHCP relay forwards appropriate requests between network segments; adding an AD site does not create a DHCP relay.

**Optional lab:** use a dedicated DHCP server VM DHCP01 (10.10.10.12, joined to LAB), with console access. Confirm no other DHCP service exists on the isolated virtual network. Reserve/avoid all static infrastructure addresses. Install Windows DHCP Server role and use authorized domain credentials to authorize the intended Windows DHCP server in AD as required.

```powershell
Install-WindowsFeature DHCP -IncludeManagementTools
Add-DhcpServerInDC -DnsName 'dhcp01.lab.example' -IPAddress 10.10.10.12
Add-DhcpServerv4Scope -Name 'ADLab' -StartRange 10.10.10.100 `
 -EndRange 10.10.10.180 -SubnetMask 255.255.255.0 -State InActive
Set-DhcpServerv4OptionValue -ScopeId 10.10.10.0 `
 -DnsServer 10.10.10.10,10.10.10.11 -DnsDomain 'lab.example'
```

Only include DC02 after it is healthy; specify option 003 Router only if a real router exists. Check the range, exclusions, reservations and server authorization before activation.

```powershell
Get-DhcpServerInDC
Get-DhcpServerv4Scope
Set-DhcpServerv4Scope -ScopeId 10.10.10.0 -State Active
Get-DhcpServerv4Lease -ScopeId 10.10.10.0
```

Use a separate disposable client for a dynamic lease test (avoid disconnecting administrative sessions). Inspect ipconfig /all and DNS SRV resolution. DHCP DNS updates and DNS record ownership need a documented design, especially with DHCP failover (distinct from AD replication). Remove only the lab scope and authorization after confirming no dependent devices. Never activate an unintended DHCP service on a shared physical network.

## 20. AD CS and AD FS

These technologies deserve their own deployment books. This chapter defines their interfaces and dependencies so the reader understands what they add to AD DS. They are not all prerequisites for Active Directory.

### 20.1 AD Certificate Services (AD CS)

A PKI (public key infrastructure) issues and validates certificates that bind a public key to an identity. The private key stays protected with the corresponding key holder.

| Component | Function |
|---|---|
| Certification authority (CA) | Signs certificates and maintains issuance/revocation information |
| Root CA | Trust anchor, often protected offline in planned enterprise infrastructure |
| Issuing CA | Issues certificates to eligible requesters under defined policy |
| Certificate template | Enterprise CA enrollment rules, subject/usage and permissions |
| CRL / OCSP | Mechanisms for checking revocation status |
| AIA/CDP | Information used for locating issuer certificates/revocation data |
| Enrollment/autoenrollment | Request and renew certificates for eligible users/computers |

**Certificate enrollment and subsequent TLS use.**

```mermaid
sequenceDiagram
    participant C as Computer
    participant A as Authorized CA
    participant P as TLS peer
    C->>C: Generate key pair
    C->>A: Enrollment request containing public key
    A-->>C: Issued certificate if authorized
    C->>P: Present certificate in applicable TLS flow
    P->>P: Validate chain, validity, name, usage and revocation as applicable
    C->>P: Prove possession of private key
```

AD-integrated enterprise CAs can use AD templates and permissions. Standalone CAs have a different enrollment model. Autoenrollment can use Group Policy; it does not issue every certificate to every user.

For LDAPS, a DC needs a suitable server authentication certificate, matching name, private key, trusted chain and supported configuration. Port 636 alone is not proof of valid TLS. Validate using ldp.exe or another approved TLS-aware client with hostname/certificate verification. Never bypass certificate validation to make LDAPS work.

**Deployment plan:** dedicated CA roles/hosts, offline-root strategy where appropriate, CA hierarchy and naming, issuance/revocation URLs, database/key backup, template and CA permissions, enrollment design, testing and lifecycle. Do not install a production CA on DC01 simply because it is convenient. Review certificate mapping requirements and supported strong binding for authentication scenarios.

**Read-only inventory:** on proper management hosts inspect certlm.msc, certsrv.msc (CA), certtmpl.msc (templates) as available; `certutil -store My` lists local machine personal certificates in the usual context, without exporting private keys. Review issuance/audit logs on the CA. Use an approved separate disposable PKI for enrollment tests and clean up certificates/test requests through normal procedures.

### 20.2 AD Federation Services (AD FS)

AD FS is a federation token service. It uses configured authentication and claims rules to issue signed tokens to trusted relying-party applications. A claim is an assertion about an identity (name, group or other attribute), not the user's password.

**Federated sign-in to an on-premises application.**

```mermaid
sequenceDiagram
    participant B as Browser
    participant A as Relying application
    participant F as AD FS
    participant D as AD DS
    B->>A: Request application
    A-->>B: Redirect with authentication request
    B->>F: Present authentication request
    F->>D: Authenticate or retrieve identity attributes as applicable
    D-->>F: Identity information
    F-->>B: Signed token with configured claims
    B->>A: Present token
    A->>A: Validate issuer, signature, audience and expiry
    A-->>B: Application decision
```

Typical terms: federation service name, relying party trust, claims provider trust, token signing certificate, service communications/TLS certificate, token-decryption certificate as applicable, Web Application Proxy for supported external access. SAML and WS-Federation differ from OAuth 2.0/OpenID Connect; supported protocols depend on service/application version and configuration.

Deployment belongs on dedicated supported servers with planned DNS, service accounts, certificates, federation farm availability, claims rules and relying-party trust. The app must validate tokens and implement its own access rules. AD FS can use AD as identity authority but issuing a token is not equivalent to the KDC issuing a Kerberos ticket.

For a safe lab, use a separate federation test application, inspect configured trusts with approved admin tooling, authenticate one test user and inspect only sanitized claims (never paste live tokens). Check AD FS Admin/auditing evidence and application's validation logs. Modern cloud authentication may be preferable to deploying new AD FS solely for cloud sign-in; evaluate requirements and supported migration.

# Part VII — Protect the directory and make its operations observable

## 21. Security architecture and hardening

AD is a high-value security control plane [management layer controlling other systems]. Whoever can modify privileged identities, trust or domain-wide policy may affect many machines. Protect the directory, the machines that administer it, backup systems, federation, certificate infrastructure and synchronization infrastructure.

### 21.1 Identify privileged control

| Area | Risk | Defensive measure |
|---|---|---|
| Forest privileged groups | Broad administrative authority | Very limited membership, separate admin identities, review changes |
| DC local/security administration | Control of AD data and runtime | Restrict privileged sign-in, use secured admin hosts, patch |
| GPO edit/link permissions | Broad configuration execution/control | Separate author/approver, review ACLs and links, backup |
| Replication permissions | Access to highly sensitive directory operations | Restrict to legitimate replication infrastructure and approved roles |
| CA / certificate templates | Authentication certificate issuance risk | Restrict templates and enrollment/management rights; review mappings |
| Service accounts and delegation | Excessive application identity privileges | gMSA, service-specific rights, regular review |
| DNS zone control | Service discovery manipulation | Secure updates, restrict DNS administration |
| Hybrid synchronization / federation | Cross-environment identity control | Dedicated hardened infrastructure, minimize rights, monitor |

Built-in Domain Admins, Enterprise Admins, Schema Admins, Administrators, Account Operators, Backup Operators and other privileged groups have different effective scopes and risks. Backup rights can be highly sensitive even if the account is not a Domain Admin. Treat access paths and nested memberships as part of the privilege review.

### 21.2 Harden without breaking authentication

1. Inventory versions, roles, dependencies, identities, GPOs and service accounts.
2. Establish tested AD-aware backup/recovery and separate emergency access.
3. Use dedicated admin identities and secured administration workstations; prevent administrative identities from routine browsing/email or ordinary user endpoints.
4. Apply supported OS updates, Microsoft security baselines and supported endpoint protection.
5. Segment DC networks, permit only required domain paths, protect management access, verify DNS/time/replication and avoid public exposure.
6. Evaluate LDAP signing and channel binding through client compatibility auditing, then enforce in pilots; version and new-versus-upgrade defaults differ.
7. Inventory NTLM usage and dependencies before restricting it. Prefer Kerberos or supported modern authentication; do not disable NTLM across the domain blindly.
8. Review supported Kerberos encryption types and account/service compatibility. Remove obsolete weak configurations through staged migration.
9. Protect service identities using gMSA where appropriate, managed passwords, approved SPNs and minimal delegation.
10. Deploy Windows LAPS, minimize local administrators, manage machine join rights, review inactive accounts and privileged memberships.
11. Forward auditing to secured external collectors; limit direct access to logs and data.
12. Test changes with pilot machines, rollback and independent authentication checks.

### 21.3 Defensive threat model

| Concern | Defensive detection/prevention |
|---|---|
| Password guessing and spraying | Correlate failure patterns by account, source and time; strong authentication, approved lockout design |
| Abnormal service-ticket activity | Review 4769 patterns, service account dependencies and encryption configuration; do not treat one event as proof |
| Suspicious directory replication-related access | Restrict replication rights; alert on unusual 4662 where audited with appropriate SACL; validate legitimate replication activity |
| Privileged group persistence | Watch group changes, account ownership and permission modifications; confirm change tickets |
| Unusual Kerberos ticket or authentication behavior | Correlate KDC, host and service evidence; monitor ticket policy and account state |
| Certificate-based identity abuse | Audit CA issuance, templates, mappings and privileged rights; approve sensitive requests |
| GPO or SYSVOL changes | Compare approved versions, directory changes, DFSR and client effective settings |
| Log tampering or collection outage | Monitor audit changes, clearing, channel/agent health, arrival timestamps and retention |

These are defensive monitoring scenarios, not exploitation instructions. Establish normal behavior and approved administrative workflows before labeling an operation malicious.

## 22. Audit Active Directory and forward evidence to a SIEM

Refer to the companion [Windows Logging book](https://github.com/ajettesla/infra-handbook/blob/main/02-windows/logging/docs/logging.md) for complete Windows logging fundamentals, channel handling, WEF and the larger event catalogue. Here we focus on AD-specific evidence.

### 22.1 What generates which log?

A single sign-in or administration operation may create evidence on multiple computers:

**One identity operation can produce evidence on several hosts.**

```mermaid
flowchart TD
    A["User activity in domain environment"] --> B["CL01: sign-in, policy and endpoint events"]
    A --> C["DC01 or DC02: KDC, NTLM and directory changes"]
    A --> D["FS01: network logon, share and file operations"]
    B --> E["Authorized channel reader or WEF"]
    C --> E
    D --> E
    E --> F["Collector or agent"]
    F --> G["SIEM raw and normalized records"]
```

The Windows Event Log service stores events published by providers in channels such as Security, System and operational channels. AD DS does not write every action to Security merely because the object exists. Audit policy, operation type, SACL, system settings and role matter.

| Signal | Provider/channel typically involved | Generated where |
|---|---|---|
| Domain logon / target access | Microsoft-Windows-Security-Auditing / Security | Computer where logon session is created |
| Kerberos ticket issuance | Security | DC handling KDC request |
| NTLM credential validation | Security | Authoritative validating computer, often DC for domain accounts |
| AD account/group changes | Security | DC accepting the audited directory change |
| Object attribute change | Security with DS audit and SACL | DC accepting the operation |
| Directory replication errors | Directory Service | Relevant DCs |
| DNS operation | DNS Server and documented diagnostic channels | DNS host |
| SYSVOL replication | DFS Replication | DCs |
| Group Policy client processing | Microsoft-Windows-GroupPolicy/Operational | Client/server applying GPO |
| Certificate authority events | Security (appropriate CA auditing) and relevant CA logs | CA host |
| Federation | AD FS/Admin and relevant Security auditing | AD FS server |
| Synchronization | Role-specific sync/agent logs, cloud audit/sign-in records | Connector and cloud service |

### 22.2 Enable the relevant audit policy

Use GPMC on the domain, create a scoped lab DC policy and link it to the Domain Controllers OU only in the isolated lab. Path: Computer Configuration → Policies → Windows Settings → Security Settings → Advanced Audit Policy Configuration → Audit Policies.

| Subcategory | Expected candidates | Typical audit choice |
|---|---|---|
| User Account Management | 4720, 4722, 4725, 4726, 4738, 4740 | Success; applicable failure as required |
| Computer Account Management | 4741, 4742, 4743 | Success |
| Security Group Management | 4728/4729, 4732/4733, 4756/4757 | Success |
| Kerberos Authentication Service | 4768, 4771 | Success/failure according to requirement |
| Kerberos Service Ticket Operations | 4769, 4770 | Success/failure according to requirement and volume |
| Credential Validation | 4776 | Success/failure |
| Logon | 4624, 4625 | Success/failure on applicable targets |
| Directory Service Changes | 5136, 5137, 5138, 5139, 5141 | Success + matching SACL |
| Directory Service Access | 4662 | Appropriate success/failure + SACL; careful volume |
| Audit Policy Change | 4719 | Success/failure as appropriate |
| Special Logon | 4672 | Success |

Select according to Microsoft guidance, established baseline and volume. Audit policy may be different on DCs and member servers. Evaluate advanced subcategory override of legacy category settings. Apply only in the lab using gpupdate, inspect effective policy with `auditpol /get /category:*` on the actual DC and target hosts. GPO configuration is not proof of effective policy.

### 22.3 SACL lab for 5136 and 4662

Enable the relevant Directory Service Changes success audit on DCs first. On ADUC → View → Advanced Features → locate the lab user's object → Properties → Security → Advanced → Auditing → Add. Choose the specific authorized lab admin (or test group), apply to this object, select Success and the relevant Write property such as Description. Confirm the audit ACE and avoid inheritance or broad auditing beyond the exercise.

```powershell
# On a management machine with AD tools:
$old = (Get-ADUser priya -Server DC01 -Properties Description).Description
$marker = "audit-$([guid]::NewGuid())"
Set-ADUser priya -Server DC01 -Description $marker
```

On DC01, with Security log read permission:

```powershell
$e = Get-WinEvent -FilterHashtable @{
    LogName='Security'; Id=5136; StartTime=(Get-Date).AddMinutes(-10)
}
$e | Where-Object { $_.ToXml() -like "*$marker*" } |
 Select-Object TimeCreated,Id,RecordId,MachineName,Message
```

A modification can yield related 5136 events for old and new values. Inspect named XML fields rather than message position. 4662 requires the appropriate Directory Service Access policy and a SACL matching the audited operation. Avoid auditing all reads across the domain. Restore original Description (clear if previously absent), remove only the new lab audit ACE and restore previous scoped policy as planned. Auditing is distinct from granting/denying the operation.

### 22.4 Core event reference

| ID | Meaning | Key interpretation |
|---|---|---|
| 4624 / 4625 | Successful / failed logon | Target host; account, logon type, package, source fields |
| 4648 | Explicit credential use attempt | Subject, target and process context; not proof of remote access |
| 4672 | Special privileges assigned to new logon | Identify account and privilege context; routine on system/admin logons |
| 4720 / 4722 / 4725 / 4726 | User created / enabled / disabled / deleted | Actor vs target account |
| 4723 / 4724 | Attempt to change / reset password | Outcome and authorization context |
| 4738 | User account changed | Fields and actor; not every attribute is fully described |
| 4740 | Account locked out | Caller computer when recorded; trace original failures |
| 4741 / 4742 / 4743 | Computer created / changed / deleted | Domain computer lifecycle |
| 4728 / 4729 | Member added to/removed from global security group | Group SID, member SID, actor |
| 4732 / 4733 | Member added to/removed from local security group | Local or domain-local context, appropriate host |
| 4756 / 4757 | Member added to/removed from universal security group | Group and member scope |
| 4768 / 4771 | TGT request / Kerberos preauthentication failure | DC KDC evidence; inspect status and version |
| 4769 / 4770 | Service ticket request / renewed ticket | Service, client, status; issuance is not resource use |
| 4776 | Computer attempted credential validation | NTLM-related validation at credential authority; inspect status |
| 4662 | Operation on directory object | Requires matching audit conditions; properties/access mask context |
| 5136 / 5137 / 5138 / 5139 / 5141 | Directory object modify/create/undelete/move/delete | Object identity, attributes, matching SACL |
| 4719 | System audit policy changed | Check authorized change and resulting policy |
| 1102 | Security audit log cleared | Investigate authorized maintenance vs suspicious activity |
| 5140 / 5145 | Share access / detailed share check | Resource server; applicable File Share/Detailed File Share policy |
| 4663 | An attempt was made to access an object (audited access used) | Relevant object auditing and SACL on the resource host |

Event definitions and fields depend on OS version and patches (particularly authentication fields). Implementation requires a verified raw record, provider, channel and correct version. Use [Microsoft Advanced Audit Policy](https://learn.microsoft.com/en-us/windows-server/identity/ad-ds/plan/security-best-practices/advanced-audit-policy-configuration) and the current event-specific references.

### 22.5 Read event XML and correlate safely

```powershell
$r = Get-WinEvent -FilterHashtable @{
 LogName='Security'; Id=4768,4769,4771,4776
 StartTime=(Get-Date).AddHours(-1)
} -MaxEvents 10
$r | Select-Object TimeCreated,Id,MachineName,RecordId
$r | Select-Object -First 1 | ForEach-Object { $_.ToXml() }
```

A Security log event has System fields (provider, event ID, computer, time, record ID) and event-specific named EventData fields. Record IDs are channel/source-local and can reset. Do not assume positional fields across versions.

For a group change event on a DC, the actor's SubjectLogonId may correlate with the same machine's 4624 TargetLogonId in the appropriate time/boot context. Do not join a CL01 logon ID to a DC logon ID directly, and do not treat a successful logon following failures as proof of compromise.

### 22.6 Forward to Bindplane, Splunk or Google SecOps

Collect from **all relevant DCs**, not only the PDC Emulator, along with file servers, clients as required, CA and federation servers as deployed. Operate with dedicated supported read permissions.

**Collection state and normalization are separate verification points.**

```mermaid
flowchart TD
    A["Original Windows event channels"] --> B{"Collection route"}
    B -->|WEF| C["Windows event collector"]
    B -->|Direct| D["Local collection agent"]
    C --> E["Receiver or collector agent"]
    D --> E
    E --> F["Filter, persistent cursor and queue"]
    F --> G["Secure transport to gateway or SIEM receiver"]
    G --> H["Raw ingested record"]
    H --> I["Parser maps provider fields"]
    I --> J["Normalized detection, dashboard and investigation"]
```

Avoid unintentionally collecting both the original events and their forwarded copies without deduplication. Preserve the original host, channel, provider, event ID/version, XML and timestamp when appropriate. For Google SecOps, confirm the current documented Windows Event log type and actual parsing behavior for the configured input, not a guessed label. Splunk source type and parsing similarly depend on configuration.

Use the harmless 5136 Description marker as end-to-end test:

1. Prove local DC record exists.
2. Confirm that actual agent/WEF subscription can access and match the record.
3. Confirm receiver arrival and agent health.
4. Search raw SIEM record by marker.
5. Inspect normalized actor, target object and modifier/attribute fields.
6. Test your detection query only after observing actual mapped fields.
7. Compare source timestamp, receiver-observed arrival and SIEM ingestion times separately.

If a log is missing, diagnose source generation, access, selection, transport, retention, parsing and query scope independently. The absence of an event is not automatically evidence of an attack or of no activity.

---

# Part VIII — Troubleshoot, recover and operate

## 23. Troubleshooting by layer

Do read-only diagnostics first; reproduce with a dedicated test identity. Record source host, time and exact operation. Do not indiscriminately restart services, delete computer accounts, reset passwords or force replication.

| Symptom | First checks | Next step |
|---|---|---|
| Domain cannot be found | ipconfig /all, SRV lookup, nltest /dsgetdc | Correct internal DNS, network and DC advertisement |
| Ping works but join fails | DNS, relevant TCP/RPC endpoints, clock, join rights | Read join error; inspect C:\Windows\debug\NetSetup.log |
| Trust relationship failed on member | Test-ComputerSecureChannel, DNS, clock, computer account | Approved repair with authorized credentials, verify second sign-in; don't delete account blindly |
| Kerberos fails | klist, FQDN, SPN, KDC logs, time | Validate service identity, encryption compatibility and account state |
| NTLM appears unexpectedly | Authentication package on target, naming/SPN and app | Audit compatibility; correct underlying cause before restricting |
| User accesses wrong resources | whoami /groups, nested groups, share and NTFS ACL | Obtain fresh authorized session and inspect effective access |
| Password works on one DC, not another | Identify authenticating DC, replication, PDC health | Diagnose DC replication and recent password change rather than repeatedly resetting |
| Account locks repeatedly | 4740 and correlated failures on DCs/targets | Check authorized service, scheduled task, mapped drive and saved credential dependencies |
| GPO doesn't apply | gpresult, OU, link, filtering, status, WMI, operational log | Check AD/SYSVOL version and actual client-side extension |
| AD change exists on only one DC | repadmin /showrepl, /replsummary, DNS/RPC/time | Isolate replication failure for specific naming context |
| SYSVOL missing | DFS Replication events, dcdiag /test:SysVolCheck | Follow supported SYSVOL recovery for cause; don't manually copy policy tree |
| LDAPS fails | TLS name/chain, private key, expiry, server configuration | Correct certificate/trust; never bypass validation |
| Missing SIEM log | Check original record → input → transport → raw SIEM → normalized fields | Fix failing boundary and generate fresh marker |

### A diagnostic sequence for a broken GPO

1. On the client: discover DC and verify DNS and secure channel.
2. Verify the computer/user object's actual OU; do not assume hostname equals OU.
3. Inspect GPO link, enabled status, security and WMI filters.
4. Review gpresult and GroupPolicy Operational for failed processing.
5. Compare GPO metadata on appropriate DC and access to SYSVOL using the actual required context.
6. If AD data inconsistent, diagnose directory replication. If policy files inconsistent, diagnose DFSR separately.
7. Verify effective setting and required reboot/session refresh. Do not declare success from gpupdate exit alone.

### Routine read-only health snapshot (DC)

```powershell
Get-ADDomainController -Filter *
netdom query fsmo
repadmin /replsummary
dcdiag /test:Advertising
dcdiag /test:DNS
dcdiag /test:SysVolCheck
w32tm /query /status
Get-WinEvent -LogName 'Directory Service' -MaxEvents 30
Get-WinEvent -LogName 'DFS Replication' -MaxEvents 30
```

Protect diagnostic output. It may disclose system names, security configuration and directory structure. Preserve output when escalating an incident.

## 24. Backup, recovery and operational maintenance

### 24.1 Different recovery scopes

| Situation | Appropriate recovery approach |
|---|---|
| User accidentally deleted | Recycle Bin if enabled before deletion, supported object recovery |
| GPO misconfiguration | Approved restore/repair using GPO backup plus link/dependency review |
| One DC fails; healthy partners exist | Rebuild or recover using supported AD-aware procedures |
| Directory data needs historical restoration | Authorized system-state recovery; distinguish non-authoritative and authoritative restoration |
| Forest-wide corruption/compromise | Tested forest recovery plan, isolated restoration and clean trusted infrastructure |

Recycle Bin is a forest-wide optional feature. It improves recovery of eligible deleted objects within applicable retention, but cannot recover an object deleted before the feature was enabled. Enabling it is irreversible through normal administrative tools. Do not enable merely as a casual production lab change.

### 24.2 Lab object recovery

In your disposable forest using authorized forest administration, confirm feature status:

```powershell
Get-ADOptionalFeature -Filter 'Name -like "*Recycle Bin*"' |
 Select-Object Name,EnabledScopes
```

If appropriate prerequisites are met and approved, enable through AD Administrative Center → domain/forest feature task → Enable Recycle Bin, following Microsoft requirements. Confirm that deletion/recovery is only tested against a newly created disposable account with no application dependencies.

Record the test account's GUID, DN, group memberships; delete that account through ADUC after verifying identity; open ADAC → Deleted Objects → select the exact object → Restore or Restore To as appropriate. Compare identity, membership and settings with the baseline. Verify replication on DC01/DC02. Do not use broad wildcard delete or restore commands against the domain.

### 24.3 System-state backup

On DCs, AD-aware system-state backups capture essential directory and operating system state. A file copy or VM checkpoint is not equivalent. Install Windows Server Backup where appropriate, choose a protected approved separate target, and confirm space, access and retention.

```powershell
Install-WindowsFeature Windows-Server-Backup
# Review approved backup target; E: is an example dedicated lab target only.
wbadmin start systemstatebackup -backuptarget:E:
wbadmin get versions
```

Verify backup success through Windows Server Backup interface/logs and recovery inventory. A version listing is not a restoration test. Keep protected, isolated backup copies with appropriately segregated credentials. Plan full-server/bare-metal recovery where required by the actual forest recovery plan.

### 24.4 Recovery principles

- Non-authoritative restore: restored data is brought up to date from healthy replication partners according to the supported procedure.
- Authoritative restore: selected eligible restored directory data is intentionally made authoritative using supported recovery methods; strict change control required.
- SYSVOL authoritative/non-authoritative recovery is distinct from AD database/object restore.
- Forest recovery: isolate the compromised forest, choose known-good backups, recover critical forest-root/domain controllers in the documented order, rebuild remaining capacity, reset/reestablish affected trust and credential material using approved recovery procedures, verify DNS/time/replication and validate dependent systems.

Do not connect a restored copy of a production DC to the live network just to see whether backup works. Conduct a documented isolated rehearsal. Use the [Microsoft forest recovery guide](https://learn.microsoft.com/en-us/windows-server/identity/ad-ds/manage/forest-recovery-guide/ad-forest-recovery-guide) for the exact recovery sequence and supported version; do not improvise a generic command list during a forest outage.

### 24.5 Operating cadence

| Cadence | Checks |
|---|---|
| Continuous | Replication, DNS, time, service health, log availability, backup alerts, privileged changes |
| Daily/weekly | Inspect failures, backup results, patch exposure, account lockouts, SIEM coverage |
| Monthly/quarterly | Privileged memberships, delegated ACLs, inactive accounts, service identities, GPO drift, trust and certificate expiry |
| Planned exercises | Restore rehearsal, DC outage test in nonproduction, authentication regression, documentation and runbook validation |

Measure recovery point objective (maximum acceptable data loss) and recovery time objective (target recovery duration). Two DCs, replication and a backup schedule are not sufficient until recovery is tested.

## 25. End-to-end practice project and reference

### 25.1 Capstone: onboard Finance, grant access, collect evidence, survive a planned change

Complete the chapters in order on the isolated four-VM lab:

| Stage | Task | Required evidence |
|---|---|---|
| 1 | Create forest, DC01 and DNS | dcdiag, SRV results, correct naming contexts |
| 2 | Create OU tree and join CL01/FS01 | Machine accounts, secure channel |
| 3 | Create Priya and group chain | Directory objects, membership, user logon |
| 4 | Create read-only share | Allowed read and denied write/non-member case |
| 5 | Observe Kerberos | Ticket evidence on client, applicable KDC and target log records |
| 6 | Apply scoped machine GPO | GPO report, actual setting and policy processing log |
| 7 | Promote DC02 | Healthy advertisement, replication and SYSVOL |
| 8 | Modify lab object and observe convergence | Marker on both controllers and replication metadata |
| 9 | Enable targeted object auditing | Real 5136 XML, actor and attribute |
| 10 | Forward to collector/SIEM | Original host/raw XML, arrival, parsed fields |
| 11 | Recover deleted test object and backup | Recovery test evidence, backup inventory |
| 12 | Clean up | Original settings restored, lab-specific shares/GPOs/subscriptions/objects removed where appropriate |

Maintain one lab evidence folder, with timestamps and screenshots/output stripped of passwords, ticket/token contents, sensitive SIDs and real environment details. When finished with the entire disposable forest, retire/remove the lab VMs according to the lab owner's plan instead of attempting random destructive cleanup in a domain.

### 25.2 Quick command reference

| Need | Command |
|---|---|
| Domain and forest | Get-ADDomain; Get-ADForest |
| Find DC | nltest /dsgetdc:lab.example |
| Find site | nltest /dsgetsite |
| DNS records | Resolve-DnsName -Type SRV _ldap._tcp.dc._msdcs.lab.example |
| DC health | dcdiag |
| Replication | repadmin /replsummary; repadmin /showrepl |
| FSMO | netdom query fsmo |
| Time | w32tm /query /status |
| User info | Get-ADUser priya -Properties Department |
| Group | Get-ADGroupMember GG_ReportReaders |
| Computer trust | Test-ComputerSecureChannel -Verbose (member) |
| Security token | whoami /all |
| Kerberos cache metadata | klist |
| SPN inventory | setspn -L FS01 |
| Policy refresh | gpupdate /force (target carefully) |
| Policy result | gpresult /h report.html |
| Effective audit | auditpol /get /category:* |
| Events | Get-WinEvent -LogName 'Directory Service' -MaxEvents 20 |
| Backup versions | wbadmin get versions |

### 25.3 Glossary

| Term | Meaning |
|---|---|
| AD DS | Active Directory Domain Services |
| DC | Domain controller |
| OU | Organizational unit |
| GC | Global catalog |
| GPO / GPC / GPT | Group Policy Object / Container / Template |
| DNS / SRV | Domain Name System / service locator resource record |
| LDAP | Directory access protocol |
| Kerberos / KDC | Ticket authentication protocol / Key Distribution Center |
| TGT / TGS | Ticket-granting ticket / Ticket Granting Service |
| SPN | Service Principal Name |
| NTLM | Windows challenge-response authentication family |
| SID / RID / GUID | Security identifier / relative identifier / globally unique identifier |
| DACL / SACL / ACE | Access control list / system audit-related list / individual entry |
| DSRM | Directory Services Restore Mode |
| FSMO | Flexible Single Master Operations |
| KCC / USN | Knowledge Consistency Checker / Update Sequence Number |
| DFSR | Distributed File System Replication |
| gMSA | Group Managed Service Account |
| LAPS | Local Administrator Password Solution |
| CA / PKI | Certification authority / public key infrastructure |
| Federation | Trust-based exchange of identity assertions |
| WEF / WEC | Windows Event Forwarding / Windows Event Collector |
| SIEM | Security Information and Event Management |

### 25.4 Official references and deeper guides

Use the current operating-system version selector and official command references before adapting commands to production.

- [AD DS overview](https://learn.microsoft.com/en-us/windows-server/identity/ad-ds/get-started/virtual-dc/active-directory-domain-services-overview)
- [Logical model](https://learn.microsoft.com/en-us/windows-server/identity/ad-ds/plan/understanding-the-active-directory-logical-model)
- [Install AD DS](https://learn.microsoft.com/en-us/windows-server/identity/ad-ds/deploy/Install-Active-Directory-Domain-Services--Level-100-)
- [DC location](https://learn.microsoft.com/en-us/windows-server/identity/ad-ds/plan/domain-controller-location)
- [Windows authentication architecture](https://learn.microsoft.com/en-us/windows-server/security/windows-authentication/windows-authentication-architecture)
- [Kerberos authentication overview](https://learn.microsoft.com/en-us/windows-server/security/kerberos/kerberos-authentication-overview)
- [NTLM overview](https://learn.microsoft.com/en-in/windows-server/security/kerberos/ntlm-overview)
- [LDAP signing](https://learn.microsoft.com/en-us/troubleshoot/windows-server/active-directory/enable-ldap-signing-in-windows-server)
- [LDAP channel binding](https://learn.microsoft.com/en-us/windows-server/identity/ad-ds/ldap-channel-binding)
- [Group Policy processing](https://learn.microsoft.com/en-us/windows-server/identity/ad-ds/manage/group-policy/group-policy-processing)
- [Group Policy loopback](https://learn.microsoft.com/en-us/troubleshoot/windows-server/group-policy/loopback-processing-of-group-policy)
- [Functional levels](https://learn.microsoft.com/en-us/windows-server/identity/ad-ds/plan/raise-domain-forest-functional-levels)
- [AD replication troubleshooting](https://learn.microsoft.com/en-us/troubleshoot/windows-server/active-directory/troubleshoot-adreplication-guidance)
- [Advanced audit policy](https://learn.microsoft.com/en-us/windows-server/identity/ad-ds/plan/security-best-practices/advanced-audit-policy-configuration)
- [Audit Directory Service Changes](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/audit-directory-service-changes)
- [Audit Directory Service Access](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/audit-directory-service-access)
- [Event 5136](https://learn.microsoft.com/windows/security/threat-protection/auditing/event-5136)
- [Event 4662](https://learn.microsoft.com/en-us/previous-versions/windows/it-pro/windows-10/security/threat-protection/auditing/event-4662)
- [Windows LAPS deployment in AD DS](https://learn.microsoft.com/en-us/windows-server/identity/laps/laps-scenarios-windows-server-active-directory)
- [gMSA management](https://learn.microsoft.com/windows-server/identity/ad-ds/manage/group-managed-service-accounts/group-managed-service-accounts/getting-started-with-group-managed-service-accounts)
- [KDS root key](https://learn.microsoft.com/en-us/windows-server/identity/ad-ds/manage/group-managed-service-accounts/group-managed-service-accounts/create-the-key-distribution-services-kds-root-key)
- [AD FS overview](https://learn.microsoft.com/windows-server/identity/active-directory-federation-services)
- [Forest recovery guide](https://learn.microsoft.com/en-us/windows-server/identity/ad-ds/manage/forest-recovery-guide/ad-forest-recovery-guide)
- [System-state backup](https://learn.microsoft.com/en-us/windows-server/identity/ad-ds/manage/ad-forest-recovery-backing-up-system-state)
- [Full-server backup](https://learn.microsoft.com/en-us/windows-server/identity/ad-ds/manage/forest-recovery-guide/ad-forest-recovery-backing-up-a-full-server)

### Validation and scope

This handbook covers the core architecture, deployment, management, authentication, policy, replication, security, logging and recovery of AD DS. Specialized technologies (full CA hierarchy deployment, AD FS farms, application-specific Kerberos delegation, multi-forest migration and forest recovery execution) need dedicated version-specific deployment runbooks; their relationship and design are explained here. Windows commands are proposed examples, not observed lab results. Verify prerequisites, current version, exact policy names, expected outcomes and rollback on disposable infrastructure before production use.

---

# Repository lab walkthrough and supplemental operational checks

The following established exercises are retained for the shared handbook topology. They are an alternate practical route or follow-up verification, not a second installation. If the preceding book already configured the role or lab objects, skip creation and repeat only read-only verification or explicitly planned isolated changes. Use the main book's current deployment steps, naming, and safety requirements.

# Active Directory and Group Policy

[Directory operations](#replication-trusts-delegation-and-gpo)

**Logging exercise** · [DC audit policy and user changes](../../logging/docs/logging.md#62-ad-accounts-computers-and-groups) · [Object audit rules for 5136 and 4662](../../logging/docs/logging.md#63-ad-object-changes-and-access)

> **Status:** draft · **Last tested:** pending Windows lab · **Applies to:** Windows Server 2022 and Windows 11
>
> **Files:** [`02-windows/active-directory/scripts/New-LabDirectory.ps1`](https://github.com/ajettesla/infra-handbook/blob/main/02-windows/active-directory/scripts/New-LabDirectory.ps1)

## Goal

Build a forest, join a client, create users and groups, scope policy and verify changes on a DC.

## Prerequisites

- Server 2022 with a fixed IP, a domain-capable client and a separate recovery password.
- [Windows lab overview](../../overview/docs/overview-complete.md) and [Windows networking book](../../networking/docs/networking.md).

## Steps

A workgroup asks each computer to maintain its own users. AD DS gives machines a shared identity directory, a way to locate authentication services and a mechanism to distribute policy. Applications query LDAP, clients request Kerberos tickets, and members use SMB for policy files. A DC can respond to one of those protocols while another fails.

### 1. The structure behind the consoles

- A **forest** is the top-level directory security boundary, with shared schema [definitions of object types and attributes] and configuration. A **domain** has a name, account database partition and domain policies. A tree shares a DNS naming hierarchy. A child domain is not a security wall against forest administrators.
- An **OU** groups objects for administration and policy links. A group collects identities for access. One user has one parent location and can belong to many groups. Built-in Users and Computers containers are normally CN containers, not OUs. You cannot link an OU GPO directly to them.
- A **site** groups well-connected network locations. Subnet records map clients to sites. A user can be in the Finance OU and the Hyderabad site simultaneously. Sites influence DC selection and replication [copying changes between DCs].
- A DC stores directory data in `NTDS.dit` with database transaction logs. SYSVOL separately holds policy files and scripts. NETLOGON exposes the scripts share. DFS Replication copies SYSVOL in modern domains. Directory replication health does not alone establish SYSVOL health.
- A naming context [replicated directory partition] can contain schema, forest configuration, a domain or application data such as DomainDnsZones and ForestDnsZones. A global catalog has full local domain data and selected attributes for the forest's other domains. A read-only DC limits local writable data and can cache allowed passwords according to its policy.

### 2. First DC on a clean Server 2022 VM

Confirm a unique static IP, recovery access, final machine name DC01, time and an isolated lab network. Use a new forest only in a new lab. A real organization should use an appropriate namespace it controls. `lab.example` is reserved for this example. The promotion changes the machine's role and restarts it.

1. Server Manager → Add roles and features → Role-based installation → DC01 → Active Directory Domain Services → include management tools. After installation choose Promote this server to a domain controller.
2. Choose Add a new forest → `lab.example`. Choose DNS Server and Global Catalog. Use Windows Server 2016 functional levels for this all-2022 exercise. Enter and securely save a unique DSRM recovery password.
3. Set the short NetBIOS domain name LAB. Review database, log and SYSVOL paths. In an isolated new forest without a parent DNS zone an automatic delegation warning may be expected. Investigate every other prerequisite failure before proceeding. Review script, install and restart.
4. Alternatively, use the following **instead of** the wizard. The command prompts before the planned restart.

```powershell
Install-WindowsFeature AD-Domain-Services -IncludeManagementTools
$forest = @{
    DomainName='lab.example'
    DomainNetbiosName='LAB'
    InstallDns=$true
    SafeModeAdministratorPassword=(Read-Host 'DSRM recovery secret' -AsSecureString)
}
Test-ADDSForestInstallation @forest
# Proceed only after reviewing the prerequisite results
Install-ADDSForest @forest
```

After restart sign in using the lab domain administrator for initial setup. Run the following before adding a client.

```powershell
Get-ADForest | Select-Object RootDomain, ForestMode, SchemaMaster, DomainNamingMaster
Get-ADDomain | Select-Object DNSRoot, DomainMode, PDCEmulator, RIDMaster, InfrastructureMaster
Get-ADDomainController -Filter * | Select-Object HostName, Site, IsGlobalCatalog
Get-SmbShare -Name SYSVOL,NETLOGON
dcdiag.exe /test:DNS
dcdiag.exe /test:Advertising /test:SysVolCheck
```

Resolve the LDAP and Kerberos SRV records in [Networking](../../networking/docs/networking.md#45-find-a-domain-controller-before-joining). If missing, check the DNS client on the DC, Netlogon, DNS Server and Directory Service logs before troubleshooting client passwords.

### 3. Organize computers and users

Choose **one** setup method. For the scripted lab below, start with no Lab OU [organizational unit, a container for directory objects]. If you already created it manually, skip the script. In `dsa.msc` check the Lab OU and its People, Groups, Workstations and Servers children. Use New → Organizational Unit only for missing containers. Keep accidental deletion protection. For manual setup create `priya` under People and the two security groups under Groups. Add Priya to the global `GG_ReportReaders` group, then nest it in domain-local `DL_FS01_Reports_Read`. Require an initial password change. Review existing objects before making changes.

**Scripted setup on an empty lab.** From a management shell with the AD module, review and run `02-windows/active-directory/scripts/New-LabDirectory.ps1` once. It creates the Lab OU tree, prompts for Priya’s initial password, creates the two security groups and checks nested membership.

```powershell
.\02-windows\active-directory\scripts\New-LabDirectory.ps1
```

The script stops if the lab OU or target names already exist. It does not roll back a partially completed setup. Check the results before retrying.

Direct membership should show the global group. Recursive output should include Priya. MemberOf alone does not fully expand nested groups or show the primary group. A failed initial password policy check may leave a disabled object. Inspect before retrying creation. Verify 4720, 4728 and 4732 on the DC that accepted the writes.

#### Join CL01 and FS01

Use a supported client edition. Rename before join if necessary and restart. Confirm DNS points only to the internal DNS service. On CL01 as local administrator run the following using credentials delegated to join machines into that OU. On FS01 substitute `OU=Servers`. Keep a local recovery administrator available.

```powershell
$join = @{
    DomainName='lab.example'
    OUPath='OU=Workstations,OU=Lab,DC=lab,DC=example'
    Credential=(Get-Credential -Message 'Authorized LAB join account')
}
Add-Computer @join -PassThru -Verbose
# After HasSucceeded is True and work has been saved
Restart-Computer
```

After restart run `Test-ComputerSecureChannel -Verbose` on the member, then sign in at the console as `LAB\priya` and change the initial password. Check `whoami /user`, `whoami /groups`, `$env:LOGONSERVER` and `klist.exe`. For join failures read `C:\Windows\debug\NetSetup.log`. Check pre-existing computer object ownership and join hardening before assuming a network problem. Do not remove and rejoin immediately. Preserve the error.

### 4. Manage, delegate and audit

```powershell
# Run against the same writable DC for before and after
$dc='DC01.lab.example'
$old=(Get-ADUser priya -Server $dc -Properties Description).Description
Set-ADUser priya -Server $dc -Description 'LAB-DIR-042'
Get-ADUser priya -Server $dc -Properties Description | Select-Object SID, ObjectGUID, Description
# After inspecting 5136 restore the original value
if ($null -eq $old) { Set-ADUser priya -Server $dc -Clear description }
else { Set-ADUser priya -Server $dc -Description $old }
```

Set the SACL first using [AD object auditing](../../logging/docs/logging.md#63-ad-object-changes-and-access). For normal administration, use `Disable-ADAccount`, `Enable-ADAccount`, `Unlock-ADAccount`, `Set-ADAccountExpiration`, `Set-ADAccountPassword -Reset` with a secure prompt, and `Set-ADUser -ChangePasswordAtLogon $true` against an approved identity. Unlocking without finding an old saved credential can cause immediate relock. Look at 4740 CallerComputerName and subsequent 4771, 4776 or 4625 failures. Check service, scheduled task, mapped drive and mobile clients. Review impact before resetting any application account.

For limited help desk rights create a global security group GG_LabHelpdesk. Right-click **People** → Delegate Control → select the group → Reset user passwords and force password change at next logon. Use a separate support user in that group. Test a disposable ordinary account inside People and verify an outside account is denied. Audit 4724 and the delegation ACL change. Remove the exact delegated entries through Advanced Security when the exercise ends. Delegating on an OU applies to its permitted descendants, unlike adding someone to Domain Admins.

Domain password and lockout rules normally come from domain-level account policy. A password policy linked only to a workstation OU can affect local accounts there. For different domain-user policies use fine-grained password settings in AD Administrative Center → System → Password Settings Container. Target users or global security groups. Inspect `Get-ADDefaultDomainPasswordPolicy` and `Get-ADUserResultantPasswordPolicy priya`. No resultant fine-grained object generally means the default applies.

### 5. Group Policy processing

In Group Policy Management create `LAB-Workstation-Audit` linked only to Workstations. Edit the computer-side Process Creation settings in [process creation logging](../../logging/docs/logging.md#36-record-process-creation-and-arguments). A GPO has a directory object and a file part in SYSVOL. Check both if one DC applies an older version.

- Processing normally runs local, site, domain, then parent to child OU. Lower link order wins among conflicting links at one location. Enforced links and blocked inheritance modify this. Settings can also accumulate.
- Computer policy follows the computer object. User policy normally follows the person. Loopback Merge appends the computer location's user policy. Replace uses that location's user list instead. Useful for shared kiosks.
- Security filtering needs appropriate Read and Apply Group Policy permissions. WMI filters query the target before applying. A slow query delays processing. ADMX defines policy options, ADML supplies translated text. Templates affect the editor, not proof of application.
- On CL01 run `gpupdate /target:computer /force`. Compare `gpresult /r /scope computer`, GroupPolicy/Operational, `auditpol /get /subcategory:"Process Creation"` and an actual 4688. Reboot or sign out if required. On FS01 verify the workstation-only setting did not apply.

### 6. A second DC, operations masters and recovery

Join DC02 with static addressing and internal DNS. Install AD DS, choose **Add a domain controller to an existing domain**, enter `lab.example`, set a separate DSRM password, select DNS and global catalog. After restart create a harmless description change on DC01 and query DC02 by name. Inspect `repadmin /replsummary`, `repadmin /showrepl`, `dcdiag /e` and DFS Replication events. A one-DC forest cannot demonstrate inter-DC replication.

Most writes are multi-master. Five FSMO [operations assigned to one owner at a time] roles avoid conflicting changes. Schema Master handles schema writes and Domain Naming Master handles forest domain changes. Per domain, RID Master allocates RID pools, PDC emulator coordinates password priority and time, Infrastructure Master updates cross-domain references. A lost RID Master need not halt creation immediately while pools remain. Transfer roles during planned changes. Seizing a role after permanent loss requires a recovery decision.

In Sites and Services define the subnet and site, then inspect KCC [automatic replication topology builder] connections and site links. Replication metadata records versions and originating changes. A USN [local update sequence number] is meaningful on its own DC. Deletion markers must replicate before cleanup. A long-disconnected DC needs health assessment before reintroduction.

A trust allows authentication across a boundary. If A trusts B, identities from B may be granted access to A resources. Permissions are still required. Forest trusts, external trusts, selective authentication and SID filtering affect reach and accepted identity data. Practice multi-domain administration only after one forest is stable. Enable AD Recycle Bin only after reviewing its irreversible forest-wide effect. It helps recover objects deleted after enablement. It does not replace a tested system-state backup or forest recovery procedure.
### 7. Recover a policy and a disposable directory user

Use Group Policy Management → Group Policy Objects → the lab GPO → Back Up. Choose a protected folder and add a comment with the test identifier. Use Manage Backups to inspect the backup. Restore returns a GPO to its original domain. Import Settings copies policy settings into a destination GPO and can replace existing destination settings. Use a new unlinked test GPO first. OU link order, placement and filtering decisions must be documented separately. A restored GPO that is never linked cannot affect CL01.

For object recovery open AD Administrative Center → forest domain and check whether Recycle Bin is enabled. Review forest functional level and replication health before considering Enable Recycle Bin. Once enabled it cannot be turned off. Practice only in a disposable forest where it is already enabled or the irreversible change is intended. Create a spare disabled user in People, record its SID, GUID, DN and memberships, and delete only that spare object. In Deleted Objects select the correct GUID → Restore. Restore To permits a different available container. Check the recovered object's identity and group memberships on both DCs. With the necessary auditing compare 5141 and 5138, and keep any associated account management records. A recreated name with a different SID is not the same recovery.

## Verify

Check SYSVOL and NETLOGON, test the member secure channel and identify which GPO provided the effective setting.

## Troubleshooting

| Symptom | Likely cause | Fix |
|---|---|---|
| GPO missing from reports | Wrong OU or filtering | Check computer placement, Read and Apply permissions and gpresult. |
| 5136 missing after an edit | Wrong DC or SACL | Pin the test write to DC01 and check the Description audit entry. |

## References

- Continue with [Kerberos, NTLM and LDAP](../../authentication/docs/authentication-complete.md).
- [Install Active Directory Domain Services on Windows Server](https://learn.microsoft.com/en-us/windows-server/identity/ad-ds/deploy/install-active-directory-domain-services--level-100-) · Microsoft
- [Naming Contexts and Directory Partitions - Win32 apps](https://learn.microsoft.com/en-us/windows/win32/ad/naming-contexts-and-partitions) · Microsoft
- [Group Policy processing for Windows](https://learn.microsoft.com/en-us/windows-server/identity/ad-ds/manage/group-policy/group-policy-processing) · Microsoft
- [New-ADUser (ActiveDirectory)](https://learn.microsoft.com/en-us/powershell/module/activedirectory/new-aduser?view=windowsserver2025-ps&viewFallbackFrom=winserver2012-ps) · Microsoft
- [Windows Authentication Concepts](https://learn.microsoft.com/en-us/windows-server/security/windows-authentication/windows-authentication-concepts) · Microsoft
- [AD and LDS diagnostic event logging - Windows Server](https://learn.microsoft.com/en-us/troubleshoot/windows-server/active-directory/configure-ad-and-lds-event-logging) · Microsoft
- [Flexible Single Master Operations roles in Windows Server](https://learn.microsoft.com/en-us/windows-server/identity/ad-ds/manage/understand-fsmo-roles) · Microsoft
- [Guidance for troubleshooting Active Directory replication - Windows Server](https://learn.microsoft.com/en-us/troubleshoot/windows-server/active-directory/troubleshoot-adreplication-guidance) · Microsoft
- [How to enable LDAP signing - Windows Server](https://learn.microsoft.com/en-us/troubleshoot/windows-server/identity/enable-ldap-signing-in-windows-server) · Microsoft
- [Delegation of Control in AD DS on Windows Server](https://learn.microsoft.com/en-us/windows-server/identity/ad-ds/manage/delegation-control-wizard) · Microsoft
- [Event ID 1644 when LDAP queries are run - Windows Server](https://learn.microsoft.com/en-us/troubleshoot/windows-server/active-directory/ldap-queries-run-slowly) · Microsoft
- [Back Up and Restore Group Policy in Windows](https://learn.microsoft.com/en-us/windows-server/identity/ad-ds/manage/group-policy/group-policy-backup-restore) · Microsoft
- [Enable Active Directory Recycle Bin in Windows Server](https://learn.microsoft.com/en-us/windows-server/identity/ad-ds/get-started/adac/active-directory-recycle-bin?src=ME_User_Academy) · Microsoft
# Replication, trusts, delegation and GPO

> **Status:** draft · **Last tested:** pending Windows lab · **Applies to:** Windows Server 2022 and Windows 11

## Goal

Build a forest, join a client, create users and groups, scope policy and verify changes on a DC. Identify where a directory update stopped: the write, the replication, or the token.

## Prerequisites

- One Windows member server or workstation with access to a lab domain.
- [Windows lab overview](../../overview/docs/overview-complete.md) and [Active Directory and Group Policy](#active-directory-and-group-policy).
- [AD accounts, computers and groups](../../logging/docs/logging.md#62-ad-accounts-computers-and-groups).

## Steps

Priya joins a group on DC01. DC02 still reports the old membership and FS01 still denies access. Check three things separately. Did the write succeed on DC01? Did the directory change reach DC02? Did Priya obtain a new token and a new network session?

### 1. Identify the data and the authority

A forest shares schema and configuration. A tree has a contiguous DNS namespace. Child domains and additional trees can coexist. An OU [organizational unit] can provide delegation and policy scope. A built-in container such as Users is different from an OU. A site describes network locality and can span domains. Define subnet objects for the actual routed prefixes in Active Directory Sites and Services.

| Component | Function | Operator evidence |
|---|---|---|
| NTDS.dit and ESE | Directory database managed by the Extensible Storage Engine. Transaction logs support consistency and recovery | Inspect Directory Service messages, free space and supported backups. Never treat a copied live database as a restore |
| Domain, configuration, schema and application partitions | Domain objects, forest services/sites, attribute definitions and selected replicated data such as DNS zones | Compare naming contexts with RootDSE on each DC |
| Global Catalog | Full replica of its own domain and selected attributes for other domains | A forest-wide search may omit a property available on the owning domain's LDAP service |
| RODC | Read-only DC for locations with specific physical risk. Password replication policy limits cached credentials | Check writable DC availability for updates and review cache eligibility separately |
| LSASS, KDC, Netlogon | Security processing, Kerberos tickets, DC location and secure channel functions | Compare authentication, DNS SRV records, site selection and member machine account health |
| SYSVOL and NETLOGON | Policy files and scripts shared from DCs. DFS Replication carries SYSVOL | Compare DFS Replication logs with the separate directory replication status |
| ADWS | Service used by AD PowerShell and Administrative Center | An LDAP query may work while AD cmdlets fail. Check ADWS and TCP 9389 |

```powershell
Get-ADForest | Format-List Domains, ForestMode, GlobalCatalogs, SchemaMaster, DomainNamingMaster
Get-ADDomain | Format-List DomainMode, PDCEmulator, RIDMaster, InfrastructureMaster
Get-ADRootDSE | Format-List defaultNamingContext, configurationNamingContext, schemaNamingContext, namingContexts
Get-ADDomainController -Filter * | Select-Object HostName, Site, IsGlobalCatalog, IsReadOnly
Get-ADReplicationSubnet -Filter * | Select-Object Name, Site
Get-ADReplicationSiteLink -Filter * | Select-Object Name, Cost, ReplicationFrequencyInMinutes
```

Functional levels govern supported directory features independently of the OS edition. Check compatibility before raising them. The forest's Schema Master controls schema changes and Domain Naming Master controls domain additions/removals. Each domain has a RID Master handing out identifier pools, a PDC Emulator important for time and password operations, and an Infrastructure Master maintaining relevant cross-domain references. Record owners before retiring a DC.

### 2. Prove replication

Use the [disabled-user exercise](../../logging/docs/logging.md#62-ad-accounts-computers-and-groups) and preserve `$u`. This test needs a healthy second DC with the same partition. Before cleanup compare the object by GUID.

```powershell
foreach ($node in 'DC01.lab.example', 'DC02.lab.example') {
    $obj = Get-ADUser -Identity $u.ObjectGUID -Server $node -Properties Description, whenChanged
    $obj | Select-Object ObjectGUID, DistinguishedName, whenChanged
    Get-ADReplicationAttributeMetadata -Object $obj.DistinguishedName -Server $node |
        Where-Object AttributeName -eq 'description' |
        Select-Object Server, Version, LastOriginatingChangeDirectoryServerIdentity, LastOriginatingChangeTime
}
repadmin.exe /replsummary
repadmin.exe /showrepl DC02
Get-ADReplicationFailure -Scope Domain -Target lab.example
dcdiag.exe /test:Advertising /test:SysVolCheck /test:NetLogons
```

The KCC [Knowledge Consistency Checker] builds replication connections. Within a site updates can trigger rapid notifications. Between sites check link costs, schedules and available partners. A USN [update sequence number] belongs to one database instance. Its invocation ID distinguishes that instance. Compare originating server, attribute version, originating time and replication status. Comparing raw local USNs on two DCs cannot establish which copy is newer.

A tombstone retains deletion information so other replicas can learn about it. A DC disconnected beyond retention may carry lingering objects [stale copies]. For replication blocks preserve the error, affected partition, last healthy partner and outage duration. Follow a supported recovery procedure before reconnecting a stale replica. Avoid forced synchronization as a first diagnostic.

### 3. Resolve membership and delegated rights

- A contact can provide directory address information without a logon account. A distribution group organizes recipients. Use security groups for resource permissions.
- AGDLP means accounts → global role group → domain local resource group → permission. AGUDLP inserts a universal group to combine roles across domains. Inspect direct, recursive and effective membership. Group scope controls which objects may be nested and where access can be granted.
- Standalone managed service accounts suit one host. A gMSA [group managed service account] supports approved hosts sharing a managed service identity. A dMSA [delegated managed service account] is a newer Server 2025 capability with additional prerequisites. Do not assume the Server 2022 lab supports it.
- In AD Administrative Center → System → Password Settings Container inspect password settings objects and precedence. Link fine-grained password policies to eligible users or global security groups. Verify `Get-ADUserResultantPasswordPolicy -Identity $u.ObjectGUID`. If none applies, check `Get-ADDefaultDomainPasswordPolicy`.
- Review the OU delegation wizard with an empty test group. Delegate one task such as editing a lab user's description. Test an allowed write in scope and an equivalent denied write on another test OU. Restore the value and remove only your delegated entries. Audit entries are separate. Check protection from accidental deletion before interpreting an access denial.
- AdminSDHolder and the SDProp process can reapply permissions to protected identities. Protected Users imposes authentication restrictions. These mechanisms serve different purposes. Review actual group history and security descriptors. Avoid experiments on privileged identities.

### 4. Follow a trust

A resource domain A that trusts account domain B can accept eligible B identities. Resource permissions are still required. A two-way trust supports both directions. Parent-child and tree-root trusts connect domains within a forest. A shortcut can shorten a path. Forest trusts connect forests without automatically trusting a third forest. External trusts target particular domains. Realm trusts can connect Kerberos realms. Transitivity determines how far a trust path extends.

Use Active Directory Domains and Trusts to inspect direction, type, selective authentication and name suffix routing. Inspect `Get-ADTrust -Filter * | Select-Object Name, Direction, TrustType, ForestTransitive, SelectiveAuthentication, SIDFilteringQuarantined, SIDFilteringForestAware`. SID filtering limits which identifiers from an outside authority can be honored. Selective authentication adds an allowed-to-authenticate check on selected computers. Review 4706, 4707, 4716, relevant Kerberos referrals and the target's 4624/4625. Never relax trust protections for a test.

### 5. Diagnose policy in five steps

1. In Group Policy Management select a single test computer OU. Check link status, order and the computer or user half. Normal processing is Local → Site → Domain → parent then child OU. At a container, link order 1 has higher precedence. Block inheritance and enforced links change this result.

2. Check Read and Apply Group Policy rights for the target, computer read requirements for retrieval, and any WMI filter result. Loopback in Merge adds user policies from the computer's location later. Replace uses the computer location's user list instead of the ordinary user list.

3. Check the editing templates. ADMX describes policy options and ADML supplies localized text. A Central Store under SYSVOL Policies\PolicyDefinitions affects editors. Copying a template alone does not deploy its settings.

4. Compare the Group Policy Container in AD with the Group Policy Template in SYSVOL. Check both versions, the link on the OU, DFS replication, script paths, software package read access and policy client events. Startup/shutdown scripts and logon/logoff scripts use different identities. Preferences can persist. Restricted Groups can replace existing membership. Pilot separately.

5. On the test computer run `gpupdate.exe /target:computer`, then `gpresult.exe /scope computer /r`. Check user scope in the actual user session. Use Resultant Set of Policy, GroupPolicy/Operational and a functional test. Compare `auditpol.exe /get /category:*`, firewall ActiveStore, Defender state, certificate enrollment and actual local groups. Some settings wait for startup or sign-in.

```powershell
Get-GPO -All | Select-Object DisplayName, Id, ModificationTime, GpoStatus
Get-GPInheritance -Target 'OU=Workstations, OU=Lab, DC=lab, DC=example'
Get-GPOReport -All -ReportType Html -Path "$out\gpos.html"
```

Use a new protected `$out` folder and the GroupPolicy module. A 5136 on the GPO or OU proves a specific directory change. It cannot prove a client received that setting. Compare the [object and file audit sources](../../logging/docs/logging.md#64-ad-scope-and-replication).

### 6. Retire a lab controller deliberately

Before normal demotion verify another writable DC, recent backups, DNS and Global Catalog availability, healthy replication and transferred role ownership. Repoint client DNS settings and dependencies. In Server Manager → Remove Roles and Features select AD DS → **Demote this domain controller**. Review prerequisites and stop at any warning about the last DC, remaining partitions or forced removal. Only proceed on a scheduled disposable secondary with a recovery plan. Check Sites and Services, DNS records, role owners, SYSVOL, sign-ins and replication afterward. Permanent loss of a DC follows the separate [forest recovery procedure](../../recovery/docs/recovery-complete.md).

## Verify

- The write succeeded on the originating DC (check 5136, whenChanged, attribute version).
- The change replicated to the partner DC (check `repadmin /replsummary`, attribute metadata on both).
- The user obtained a new token and a new network session (check 4624, `klist`, share access).
- Trust direction, type, selective authentication and SID filtering are inspected.
- GPO link order, security filtering, WMI filters and loopback are checked.
- The DC demotion prerequisites are verified before proceeding.

## Troubleshooting

| Symptom | Likely cause | First check |
|---|---|---|
| Write succeeded on DC01 but DC02 shows old value | Replication failure, lingering object, or wrong partition | `repadmin /replsummary`, `repadmin /showrepl`, attribute metadata on both DCs |
| Group membership changed but access still denied | Token not rebuilt, or resource group not updated | Sign out and back in, check effective membership, verify resource ACL |
| GPO not applied to client | Link order, security filtering, WMI filter, or loopback | `gpresult /r`, Group Policy Management, GroupPolicy/Operational |
| Trust authentication fails | Selective authentication, SID filtering, or name routing | `Get-ADTrust`, 4706/4707/4716, Kerberos referrals |
| AD cmdlets fail but LDAP works | ADWS not running or TCP 9389 blocked | Check ADWS service, firewall, and `Test-NetConnection -Port 9389` |
| DC demotion blocked | Last DC, remaining partitions, or role ownership | Check warnings, transferred roles, DNS, GC, and replication health |

## References

- [Replication concepts](https://learn.microsoft.com/en-us/windows-server/identity/ad-ds/get-started/replication/active-directory-replication-concepts) · Microsoft
- [Stale directory objects](https://learn.microsoft.com/en-us/troubleshoot/windows-server/active-directory/information-lingering-objects) · Microsoft
- [Operations master roles](https://learn.microsoft.com/en-us/windows-server/identity/ad-ds/manage/understand-fsmo-roles) · Microsoft
- [Delegated managed service accounts](https://learn.microsoft.com/en-us/windows-server/identity/ad-ds/manage/delegated-managed-service-accounts/delegated-managed-service-accounts-overview) · Microsoft
- [Protected groups](https://learn.microsoft.com/en-us/windows-server/identity/ad-ds/plan/security-best-practices/appendix-c--protected-accounts-and-groups-in-active-directory) · Microsoft
- [Group Policy processing](https://learn.microsoft.com/en-us/windows-server/identity/ad-ds/manage/group-policy/group-policy-processing) · Microsoft
- [Loopback](https://learn.microsoft.com/en-us/troubleshoot/windows-server/group-policy/loopback-processing-of-group-policy) · Microsoft
- [Planned DC removal](https://learn.microsoft.com/en-us/windows-server/identity/ad-ds/deploy/Demoting-Domain-Controllers-and-Domains--Level-200-) · Microsoft
- Continue with [Kerberos, NTLM and LDAP](../../authentication/docs/authentication-complete.md).
- [Windows course map](../../overview/docs/overview-complete.md#windows-course-map) · [Windows logging book](../../logging/docs/logging.md)

---

## Further operator reference: Group Policy and directory diagnostics

The main book covers OU design, AD replication, GPO and SYSVOL. For a separate, deeper operator reference, continue with [Group Policy architecture and configuration](group-policy.md), including GPC/GPT distinction, processing phases, local vs domain policy, WMI/security filtering, loopback and Preferences. For each GPO use actual client resultant policy, not only GPMC link state, and verify one workload action. See [native Windows tools](../../tools/docs/system-and-performance.md) for console and counter equivalents.

```powershell
Get-ADDomain
Get-ADForest
Get-ADDomainController -Filter * | Select Name,Site,IsGlobalCatalog
Get-ADReplicationPartnerMetadata -Target DC01 -Scope Server |
    Select Partner,LastReplicationSuccess,LastReplicationResult
Get-GPO -All | Select DisplayName,Id,GpoStatus
repadmin.exe /replsummary
```

Run on an authorized AD management host; failures may be DNS, RPC, permissions or roles, not a reason to force replication. Do not perform destructive metadata cleanup or seize roles without a recovery plan.
