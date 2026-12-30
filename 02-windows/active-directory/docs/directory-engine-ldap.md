# 10.01 — The AD directory engine, schema, LDAP and directory tools

[← 10.00 AD DS foundation](active-directory-complete.md) · [Chapter guide](../../10-active-directory/README.md) · [10.02 Identity lifecycle and delegation →](identity-lifecycle.md)

**Prerequisites:** [Chapter 09](../../networking/docs/networking.md), [AD DS foundation](active-directory-complete.md), disposable Server 2022/2025 domain DC01 and a member workstation with RSAT. Examples use lab.example; live validation pending. Do not export credential material or the live database.

## 1. What the directory stores and who reads it

AD DS is a distributed hierarchical database, an authorization system and a set of network services. NTDS runs within LSASS on a DC and uses the Extensible Storage Engine (ESE). It receives directory operations from LDAP and other interfaces, checks permissions and schema, then commits changes. The KDC and other authentication services use directory identity data. The directory is not identical to the authentication protocol.

```mermaid
flowchart TB
    A["AD cmdlets / ADAC"] --> W["AD Web Services TCP 9389"]
    B["LDAP application / LDP"] --> L["LDAP 389 or LDAPS 636"]
    C["Other DC"] --> D["DRS replication RPC"]
    K["KDC and security subsystem"] --> E["AD DS engine in LSASS"]
    W --> E
    L --> E
    D --> E
    E --> F["Schema, security checks and transactions"]
    F --> G["ESE database: ntds.dit"]
    F --> H["ESE transaction logs and checkpoint"]
    E --> I["Directory Service / Security event providers"]
    J["DFSR"] --> S["SYSVOL: separate files"]
```

ESE uses pages, indexes, a database cache and write-ahead logging. Recorded transactions support recovery after interruptions; changed database pages can be written later. Copying the live database alone does not produce a consistent restore set. Transaction logs are not Windows Event Logs or a readable user audit trail.

On DC01, elevated, inspect paths and disk capacity without opening the database:

```powershell
Get-Service NTDS,ADWS,Kdc,Netlogon,DFSR,W32Time
Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Services\NTDS\Parameters' |
    Select-Object 'DSA Database file','Database log files path','DSA Working Directory'
Get-Volume | Select-Object DriveLetter,FileSystemLabel,Size,SizeRemaining,HealthStatus
Get-SmbShare -Name SYSVOL,NETLOGON
```

`ntdsutil.exe` is a powerful maintenance utility with context menus (type `?` for context help; `quit` exits the context). Use supported backup/recovery procedures rather than ad-hoc file copies, repair or offline defragmentation. No database maintenance is required here. See [forest recovery](../../recovery/docs/backup-bare-metal-forest.md).

### 1.1 Naming contexts and replicas

A naming context (NC) is an independently replicated part of the directory tree, with its own replication set.

| Partition | Example | Replicas |
|---|---|---|
| Domain | DC=lab,DC=example | DCs in that domain; GC partial replicas elsewhere |
| Configuration | CN=Configuration,DC=lab,DC=example | Forest DCs |
| Schema | CN=Schema,CN=Configuration,DC=lab,DC=example | Forest DCs |
| Domain DNS application | DC=DomainDnsZones,DC=lab,DC=example | Enlisted DNS replicas |
| Forest DNS application | DC=ForestDnsZones,DC=lab,DC=example | Enlisted forest DNS replicas |

RootDSE is the special entry at the empty DN on each LDAP endpoint. It describes capabilities and naming contexts, not an ordinary domain object.

```powershell
Import-Module ActiveDirectory
$dc = 'DC01.lab.example'
$root = Get-ADRootDSE -Server $dc
$root | Format-List defaultNamingContext,configurationNamingContext,schemaNamingContext,
    namingContexts,dnsHostName,isGlobalCatalogReady,isSynchronized,supportedLDAPVersion,
    supportedControl,highestCommittedUSN
Get-ADForest -Server $dc | Select-Object RootDomain,Domains,ForestMode,GlobalCatalogs
Get-ADDomain -Server $dc | Select-Object DNSRoot,DistinguishedName,DomainMode,DomainSID
```

`highestCommittedUSN` belongs to this DC, not the domain. `isSynchronized` is not full partner-health evidence. GC ports 3268/3269 allow forest-wide search of the partial attribute set: attributes omitted from a remote-domain GC result may be present at the owning domain's full LDAP endpoint.

## 2. Schema, attributes, objects and identifiers

Every entry has attribute values. The schema defines classes, required and optional attributes, syntaxes, single/multi-value properties and containment. Structural classes define the kind of object; auxiliary classes can supply additional attributes. Definitions are themselves entries under the schema NC. Changes are forest-wide and long-lived; inspect only.

```powershell
Get-ADObject -Server $dc -SearchBase $root.schemaNamingContext -LDAPFilter '(lDAPDisplayName=user)' -Properties lDAPDisplayName,subClassOf,mustContain,mayContain,systemMustContain,systemMayContain
Get-ADObject -Server $dc -SearchBase $root.schemaNamingContext -LDAPFilter '(lDAPDisplayName=description)' -Properties lDAPDisplayName,attributeSyntax,oMSyntax,isSingleValued,searchFlags,isMemberOfPartialAttributeSet,schemaIDGUID
```

| Attribute | Meaning |
|---|---|
| objectClass | Class hierarchy; computer includes user in its hierarchy |
| objectCategory | Object category, used in efficient search filters |
| objectGUID | Stable identity across normal move/rename inside directory |
| objectSid | Security principal ID; name/GUID are not security tokens |
| distinguishedName | Location; changes on moving or renaming |
| sAMAccountName | Legacy name, domain-unique for principals |
| userPrincipalName | User sign-in name, not necessarily email |
| member / memberOf | Forward group membership link / backlink, not complete token membership |
| primaryGroupID | RID of primary group; often not in memberOf |
| userAccountControl | Bitmask of account properties |
| whenCreated / whenChanged | Object timestamps; local whenChanged does not establish originating time |
| uSNChanged | Local DC update number |
| lastLogon / lastLogonTimestamp | Per-DC logon / replicated approximate logon tracking |

Some attributes are constructed on query, some linked, some restricted or confidential. Ordinary users cannot read everything. Index flags affect search cost, not authorization. Do not indiscriminately run `-Properties *` against an entire enterprise.

### 2.1 Naming rules

For `CN=Priya Test,OU=People,OU=Lab,DC=lab,DC=example`, RDN (relative distinguished name) is `CN=Priya Test`, parent path is `OU=People,OU=Lab,DC=lab,DC=example`. CN, OU and DC are attribute names; DN is not a filesystem path. Rename changes RDN; move changes parent.

An RDN containing a comma needs DN escaping, e.g. `CN=Rao\, Priya,...`. A search filter has different escape rules. Use discovered DNs or GUIDs instead of building DNs from arbitrary user input.

## 3. PowerShell AD queries: from Get-ADUser to LDAP filters

Most ActiveDirectory cmdlets use ADWS even with LDAP filter syntax; this does not prove direct LDAP network activity.

```powershell
Get-Module -ListAvailable ActiveDirectory
Get-Command -Module ActiveDirectory | Sort-Object Name
Get-Help Get-ADUser -Full
$base = "OU=Lab,$($root.defaultNamingContext)"
Get-ADUser -Server $dc -SearchBase $base -Filter 'Enabled -eq $true' -Properties Department,LastLogonDate |
    Select-Object SamAccountName,Department,LastLogonDate,DistinguishedName
Get-ADUser -Server $dc -Identity priya -Properties Description |
    Select-Object ObjectGUID,DistinguishedName,Description
```

| Parameter | Meaning |
|---|---|
| -Identity | Known DN, GUID, SID or supported SAM account name |
| -Filter | Active Directory PowerShell expression language; not regex |
| -LDAPFilter | Raw LDAP filter syntax |
| -SearchBase | Root DN |
| -SearchScope Base | Only base object |
| -SearchScope OneLevel | Immediate children, not base |
| -SearchScope Subtree | Base + descendants |
| -Properties | Additional named attributes |
| -Server | Explicit DC, critical for comparing replicas |
| -ResultPageSize | Number requested per result page |
| -ResultSetSize | Total returned limit, not total matching count |
| -Credential | Securely prompted approved alternate identity |

LDAP uses prefix notation: operators appear before operands. `*` is substring wildcard or presence check, not regex. `(&(objectClass=user)(objectCategory=person))` excludes computer objects, whose class hierarchy includes user.

| Filter | Selection |
|---|---|
| `(department=Finance)` | Equality (matching rule depends on attribute) |
| `(description=*)` | Attribute present |
| `(cn=Pri*)` | Substring |
| `(&(objectCategory=person)(objectClass=user))` | Both |
| `(|(department=Finance)(department=HR))` | Either |
| `(!(description=*))` | Attribute absent |
| `(userAccountControl:1.2.840.113556.1.4.803:=2)` | Bitwise AND matching rule: disabled |
| `(memberOf:1.2.840.113556.1.4.1941:=DN)` | Matching-rule-in-chain on eligible DN links |

The last query is not a complete effective authorization token. Escape literal special characters in filter assertions: `*` → `\2a`, `(` → `\28`, `)` → `\29`, backslash → `\5c`, NUL → `\00`. Use a proper LDAP library for arbitrary Unicode/binary inputs; never concatenate untrusted expressions.

```powershell
Get-ADUser -Server $dc -SearchBase $base -LDAPFilter '(&(objectCategory=person)(objectClass=user)(userAccountControl:1.2.840.113556.1.4.803:=2))' -ResultSetSize 100 -Properties Description |
    Select-Object SamAccountName,Enabled,Description
Get-ADObject -Server $dc -SearchBase $base -SearchScope OneLevel -LDAPFilter '(objectClass=*)' |
    Select-Object Name,ObjectClass,DistinguishedName
```

Server-side filtering and required attributes reduce work compared to retrieving everything then using `Where-Object`. Use local filtering for computations the server cannot express, but bound the query first.

## 4. LDAP protocol operations and transport

```mermaid
sequenceDiagram
    participant A as LDAP application
    participant D as Directory endpoint
    A->>D: TCP and optional TLS negotiation
    A->>D: LDAP Bind with approved auth
    D-->>A: Bind result
    A->>D: Search base, scope, filter, attributes
    D-->>A: SearchResultEntry objects
    D-->>A: SearchResultDone
    A->>D: Authorized Modify, Add or Delete
    D-->>A: Operation result code
    A->>D: Unbind / close
```

LDAP messages use ASN.1 BER encoding and message IDs to correlate requests/replies. Operations include Bind, Search, Compare, Add, Modify, Delete, ModifyDN, extended operations and Unbind. A search can return multiple entries/references before a done result. Controls add capabilities such as paging. Limits, referrals, permissions and query time affect results. Successful bind is not blanket permission to write.

| Endpoint | Typical use |
|---|---|
| TCP 389 | LDAP, optionally protected by SASL signing/sealing or StartTLS |
| TCP 636 | TLS from connection start (LDAPS) |
| TCP 3268/3269 | Global Catalog / encrypted GC |
| TCP 9389 | AD Web Services |
| UDP 389 | Connectionless LDAP for DC locator, not ordinary search |

SASL (Simple Authentication and Security Layer) includes mechanisms such as Negotiate/Kerberos. Signing protects message integrity; sealing encrypts applicable SASL sessions; TLS supplies transport confidentiality and server identity checks; channel binding ties supported authentication to the TLS channel. They are not interchangeable. Never send passwords in a cleartext simple bind or bypass certificate validation.

### 4.1 LDP utility walkthrough

1. Launch `ldp.exe` from RSAT. Connection → Connect → exact DC FQDN, 389; for approved trusted LDAPS, use 636 with SSL.
2. Connection → Bind → current approved Windows identity; ensure required protection and stop if secure bind fails. No cleartext simple binds.
3. View → Tree → exact lab base. Browse → Search with filter `(objectClass=organizationalUnit)`, scope Subtree and attributes `distinguishedName,description`.
4. Inspect base, entries and result code. Repeat with scope Base and exact OU DN.
5. Disconnect. Do not modify schema or privileged objects.

### 4.2 Direct signed/sealed LDAP query with .NET

This is intentionally not ADWS. Use actual DC hostname/current credentials with Negotiate. Stop if required protection cannot be established.

```powershell
Add-Type -AssemblyName System.DirectoryServices.Protocols
$id = [System.DirectoryServices.Protocols.LdapDirectoryIdentifier]::new('DC01.lab.example',389)
$conn = [System.DirectoryServices.Protocols.LdapConnection]::new($id)
try {
    $conn.AuthType = [System.DirectoryServices.Protocols.AuthType]::Negotiate
    $conn.SessionOptions.ProtocolVersion = 3
    $conn.SessionOptions.Signing = $true
    $conn.SessionOptions.Sealing = $true
    $conn.Timeout = [TimeSpan]::FromSeconds(15)
    $conn.Bind()
    $query = [System.DirectoryServices.Protocols.SearchRequest]::new(
        'OU=Lab,DC=lab,DC=example','(objectClass=organizationalUnit)',
        [System.DirectoryServices.Protocols.SearchScope]::OneLevel,
        [string[]]@('distinguishedName','description'))
    $query.SizeLimit = 100
    $result = $conn.SendRequest($query)
    $result.Entries | ForEach-Object { $_.DistinguishedName }
} finally { $conn.Dispose() }
```

Expected: immediate child OUs such as People and Workstations. Production applications must implement paging cookies, timeouts and referrals deliberately and use trusted TLS where required.

### 4.3 LDAP result codes

| Code | Meaning | Investigate |
|---|---|---|
| 0 | Success | Actual returned objects and intended operation |
| 3 / 4 | Time / size limit exceeded | Query, scope, limit, paging |
| 8 | Strong authentication required | Signing/TLS/auth policy |
| 10 | Referral | Naming context, approved referral handling |
| 32 | No such object | Exact base/DN and replica |
| 49 | Invalid credentials | Identity, auth method, domain state |
| 50 | Insufficient access | ACL, token and scope |
| 53 | Unwilling to perform | Role, policy, object state and diagnostic |
| 65 | Object class violation | Required attributes, legal class |
| 68 | Entry already exists | Exact DN; never blindly overwrite |

AD diagnostic details may be sensitive. Compare result codes with Directory Service and Security events where configured.

## 5. Native directory tools

| Tool | Use |
|---|---|
| dsa.msc | AD Users and Computers; daily objects, ACL via Advanced Features |
| dsac.exe | AD Administrative Center; task UI and PowerShell history |
| adsiedit.msc | Low-level editor; inspect exact naming context |
| ldp.exe | Direct LDAP protocol diagnostics |
| dsquery / dsget | Legacy RSAT text output, check availability |
| ldifde | LDAP Data Interchange Format import/export |
| csvde | CSV export/add import, not general modification or password tool |
| dsacls | Directory ACL inspection by exact DN without edit switches |
| repadmin / dcdiag / nltest | Replication, health and locator; [10.03](replication-topology.md) |

Bounded direct export in the private lab (read only, new protected path):

```powershell
$work = Join-Path $env:TEMP ('ADexport-' + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $work | Out-Null
ldifde.exe -s $dc -d $base -p onelevel -r '(objectClass=organizationalUnit)' -l 'distinguishedName,objectClass,description' -f "$work\ous.ldf"
if ($LASTEXITCODE -ne 0) { throw 'Export failed' }
Get-Content -LiteralPath "$work\ous.ldf"
```

`-s` server, `-d` base DN, `-p` scope, `-r` LDAP filter, `-l` attribute allowlist, `-f` file. `-i` changes export to import. LDIF records use DN and attribute lines; modification records specify changetype and operations, blank lines separate entries. A text export is not system-state backup and does not include complete security settings. Delete only your private lab export after review.

## 6. LDAP logging and compatibility

Read [10.04 Directory evidence](directory-audit-operations.md) to distinguish provider diagnostics from Security auditing. LDAP Interface events 2886–2889 relate to signing/cleartext bind behavior; 1644 represents selected expensive, inefficient or long-running searches when configured. They do not record all directory queries. LDAP channel binding events depend on policy and patch level. New Server 2025 deployments require signing by default; upgrades may preserve previous settings. Plan application compatibility and audit before enforcement.

**Check yourself:** why can Get-ADUser work while LDP fails? Why can a GC result omit an attribute present on a domain DC? Why isn't local uSNChanged comparable across DCs? What does successful LDAP bind actually authorize?

**References:** [MS-ADTS protocol specification](https://learn.microsoft.com/en-us/openspecs/windows_protocols/ms-adts/) · [ActiveDirectory module](https://learn.microsoft.com/en-us/powershell/module/activedirectory/) · [LDAP signing](https://learn.microsoft.com/en-us/windows-server/identity/ad-ds/ldap-signing) · [LDAP channel binding](https://learn.microsoft.com/en-us/windows-server/identity/ad-ds/ldap-channel-binding) · [LDAP .NET API](https://learn.microsoft.com/en-us/dotnet/api/system.directoryservices.protocols.ldapconnection)

[← 10.00 AD DS foundation](active-directory-complete.md) · [10.02 Identity lifecycle and delegation →](identity-lifecycle.md)
