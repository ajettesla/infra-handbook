# Active Directory Lightweight Directory Services (AD LDS)

**Chapter 10 · Further study 10.07 — Active Directory and Group Policy**

[Main lesson](active-directory-complete.md) · [Course map](../../overview/docs/overview-complete.md#reading-order) · [← Previous further study](group-policy-advanced.md) · [Next further study →](ad-rms.md)

**Implementation project** · Windows Server 2022/2025 member server with Desktop Experience · isolated lab · live validation pending

Read [AD DS](active-directory-complete.md) first. AD LDS is an LDAP directory for applications; it is not another domain controller. This project makes the directory, sends requests to it and tests the boundary between operating-system identity and application identity.

## 1. Architecture: why a second directory?

| Component | AD DS | AD LDS |
|---|---|---|
| Identity namespace | Forest/domains, domain user and computer objects | Application naming contexts; multiple instances per machine |
| Authentication | Kerberos, NTLM, LDAP, domain logon | LDAP bind using supported Windows or directory credentials |
| Configuration/schema | Shared forest partitions | Shared by instances in one configuration set, not by all instances on a host |
| Group Policy, SYSVOL, DC locator | Yes | No |
| Storage | NTDS database and transaction logs | Instance-specific directory database and logs |
| Network | Standard DC services and ports | Per-instance LDAP and LDAP-over-TLS ports |

A naming context [an independently stored section of the directory] has a distinguished name (DN) such as DC=applab,DC=example. Its hierarchy does not automatically create a DNS zone or AD domain. An object has a class defining legal attributes, a DN giving its location, and a GUID identifying the object across moves. LDAP operations include bind, search, add, modify, delete and modify DN. Search scope can be base object, one level or subtree. The LDAP server performs authentication and checks the object's access control list before executing the operation.

**Independent LDAP directory instance.**

```mermaid
flowchart TD
    C["Application client"] --> P["DNS or hostname and instance TCP port"]
    P --> B["LDAP bind"]
    B --> A["Instance schema and object ACL"]
    A --> N["Application naming context"]
    N --> D["Instance database and logs"]
    B -.-> AD["Separate AD DS, for Windows credentials if used"]
    N <-->|"Replicated partitions"| R["Replica in same configuration set"]
```

RootDSE is a special entry at an empty DN that advertises server capabilities and naming contexts. A successful socket connection proves neither a successful bind nor permission to read the application partition.

## 2. Lab design and preflight

Use a new member VM LDS01; choose unused TCP 50000 (LDAP) and 50001 (LDAPS). Create an instance ApplabDirectory, application DN DC=applab,DC=example, and use current lab administrator only for setup. Do not expose LDAP on a public interface. If the role is not offered for the installed build, stop rather than installing a legacy binary. Run elevated Windows PowerShell 5.1:

```powershell
Get-ComputerInfo | Select-Object WindowsProductName,WindowsVersion,OsBuildNumber
Get-WindowsFeature ADLDS
Get-NetTCPConnection -State Listen | Where-Object LocalPort -in 50000,50001
Install-WindowsFeature ADLDS -IncludeManagementTools
Get-WindowsFeature ADLDS
```

If a restart is requested, restart only after checking console access. Server Manager > Tools > Active Directory Lightweight Directory Services Setup Wizard:

1. Select **A unique instance**; enter ApplabDirectory.
2. Enter LDAP 50000 and SSL 50001. The SSL number alone does not provision a certificate.
3. Create an application directory partition with DN DC=applab,DC=example.
4. Choose data/log paths dedicated to this instance (wizard defaults acceptable for lab); record the actual paths.
5. Choose the supported service account (Network Service is sufficient for a standalone lab); do not use a privileged domain user.
6. Assign a dedicated lab AD LDS administrators group or the setup administrator. Do not grant all Domain Users administration.
7. For this OU-only exercise, leave optional user schema LDIF imports off. For an application needing AD LDS user objects, import the vendor-required schema, e.g. MS-User.LDF or MS-InetOrgPerson.LDF, after reviewing dependencies and backup. Schema changes are configuration-set-wide; they are not ordinary OU changes.
8. Review, install, record instance and ports.

```powershell
Get-Service -Name 'ADAM_ApplabDirectory'
Get-NetTCPConnection -State Listen -LocalPort 50000,50001 -ErrorAction SilentlyContinue
Test-NetConnection localhost -Port 50000
Get-WinEvent -ListLog '*ADAM*' -ErrorAction SilentlyContinue |
    Select-Object LogName,RecordCount
```

The service name is generated from the instance name. A listener on 50001 is not proof that TLS can negotiate.

## 3. Explore the directory using tools

Open ldp.exe from the management tools. Connection > Connect, localhost, 50000, do not check SSL for this local exercise. Connection > Bind > Bind as currently logged on user. View > Tree, BaseDN DC=applab,DC=example. Use Browse > Search with base DN and filter (objectClass=*), subtree. Read RootDSE with blank Base DN and base scope; inspect schemaNamingContext, configurationNamingContext and namingContexts. Then use ADSI Edit > Connect to > select explicit distinguished name DC=applab,DC=example, computer localhost:50000. Do not choose the default domain naming context.

ADSI Edit is a low-level editor with no business-level validation beyond the directory schema. Never connect to the domain controller by accident. Create an organizationalUnit object with OU=Projects using the dedicated AD LDS connection, or use the following repeatable LDIF exercise instead (not both).

```powershell
$work = 'C:\LabADLDS'
New-Item -ItemType Directory -Path $work -ErrorAction Stop
@'
dn: OU=Projects,DC=applab,DC=example
changetype: add
objectClass: top
objectClass: organizationalUnit
ou: Projects
description: Handbook test container

'@ | Set-Content "$work\projects.ldf" -Encoding ASCII
ldifde -i -s localhost -t 50000 -f "$work\projects.ldf" -j $work
$LASTEXITCODE
ldifde -s localhost -t 50000 -d "DC=applab,DC=example" -r "(ou=Projects)" -l "distinguishedName,objectClass,description" -f "$work\export.ldf"
Get-Content "$work\export.ldf"
```

The first switch -i imports; without it LDIFDE exports. -d sets search base, -r supplies LDAP filter, -l limits attributes. Keep a trailing blank line in an LDIF record. Do not pass passwords in command arguments. Inspect local ldifde /? for the port switch and authentication options. The -s option identifies the server and -t sets the instance LDAP port.

For a real application, use an LDAP library, escaping special characters in filters and DNs separately. This PowerShell example uses the .NET LDAP API and integrated Windows authentication so no password is embedded. Explicitly request signing and sealing on the local Negotiate session; do not silently downgrade if it fails.

```powershell
Add-Type -AssemblyName System.DirectoryServices.Protocols
$id = [System.DirectoryServices.Protocols.LdapDirectoryIdentifier]::new('localhost',50000)
$conn = [System.DirectoryServices.Protocols.LdapConnection]::new($id)
try {
    $conn.AuthType = [System.DirectoryServices.Protocols.AuthType]::Negotiate
    $conn.SessionOptions.ProtocolVersion = 3
    $conn.SessionOptions.Signing = $true
    $conn.SessionOptions.Sealing = $true
    $conn.Bind()
    $req = [System.DirectoryServices.Protocols.SearchRequest]::new(
      'DC=applab,DC=example','(ou=Projects)',
      [System.DirectoryServices.Protocols.SearchScope]::Subtree,
      [string[]]@('distinguishedName','description'))
    $response = $conn.SendRequest($req)
    $response.Entries | ForEach-Object { $_.DistinguishedName }
} finally { $conn.Dispose() }
```

Expected: the Projects DN. If the bind fails, inspect the instance logs and Windows authentication; do not disable signing. Error 32 usually means no such object; 49 invalid credentials; 50 insufficient access; 65 schema/object-class violation. Check the directory endpoint, exact base, account and scope before blaming networking.

## 4. Authentication, TLS and authorization

* Bind with Windows credentials where supported; AD LDS can also hold application users when the relevant schema is imported. A directory user is not automatically a Windows user and cannot log on to Windows simply because LDAP authenticates it.
* For simple binds, require an encrypted LDAP connection; never send passwords over clear-text LDAP. Choose a CA-issued server certificate with Server Authentication EKU, valid dates, private key accessible to instance account, and DNS name matching LDS01's FQDN. Follow the instance's documented certificate-store procedure (service store or applicable computer store).
* Use ldp.exe with the actual DNS FQDN, 50001 and SSL checked. Confirm successful connection and bind with trusted CA on the client; a wrong name or untrusted issuer must fail. A TCP test alone is insufficient. Coordinate certificate renewal, private-key ACL and service restart.
* Use ADSI Edit on the specific application partition to inspect Roles containers and the object's Security page. Delegate only read on the intended subtree to an application service principal, not membership in Administrators. Validate inherited access on children; a service user may not need schema-write rights. Run a read as that identity and an attempted modification to the test OU: the expected outcome is a successful authorized read and a rejected unauthorized write. Use separate positive/negative accounts.
* Limit inbound firewall rules to named application hosts and approved LDAP transport. Never open both ports to every network. A read-only LDAP app should not get local admin.

## 5. Replication, backup and operations

Install a second instance using **A replica of an existing instance** only after DNS, account, port and connectivity checks. Use wizard parameters for the source host and instance-specific port; configuration/schema are replicated in a configuration set, and application partitions are selected during setup. Replication is not backup. Query both endpoints for the same test DN; change a harmless description once and wait for convergence. Never treat independent unique instances as replicas. Replication status can be inspected with AD replication tools that accept host:port; confirm supported syntax with repadmin /? and target the LDS endpoint, not DC01.

Inventory each instance: service identity, data/log locations, naming contexts, schema dependencies, cert thumbprint and expiry, authorized readers/writers, inbound/outbound peers and restore instructions. Use an instance-aware supported backup with VSS and validated restore; coordinate all database/log files, certificates/private-key export policy and configuration. Do not copy a running ESE database and call it a backup. Test restore on an isolated alternate instance per vendor/Microsoft instructions, never attach the same database to two running instances. Use [backup and recovery](../../recovery/docs/backup-bare-metal-forest.md) for evidence and recovery goals.

## 6. Troubleshooting ladder and rollback

| Symptom | First evidence | Next action |
|---|---|---|
| No listener | Get-Service; Get-NetTCPConnection | Confirm instance port and service health |
| TCP works, bind fails | ldp bind and instance logs | Check auth type, account, certificate and policy |
| Bind works, search empty | RootDSE; base-scope search | Fix base DN/filter or access |
| Add denied | Object class, ACL, LDIF error | Delegate minimal right / correct schema |
| TLS expires | Certificate store, client trust | Renew and verify with actual FQDN |
| Replica stale | Query both endpoints and replication logs | Check links, schedule, auth and partition membership |

Rollback the OU using the same authenticated explicit connection (ADSI Edit delete only OU=Projects; leave partition intact). Export it first if evidence is needed. Stop/uninstall the instance through Programs and Features/instance removal wizard only if it is the dedicated lab instance; remove the AD LDS role only if no other instance depends on it. Recheck service and listening ports; preserve logs. A production schema change is not undone by deleting a single object.

**Acceptance:** RootDSE enumerates the expected naming context; LDAP import and search work; negative permission test rejects a write; certificate validation is observed if TLS is deployed; record a restore test separately. None of these results have been executed in a Windows VM for this draft.

## 7. Instance storage, service identity and command-line lifecycle

AD LDS differs from AD DS in service isolation. Each installed instance has configuration, schema and application partition membership, its own service and LDAP/SSL port choices. Multiple instances in the same configuration set share replicated schema/configuration; independent unique instances do not share either. The host Windows account database remains independent. Each instance stores an ESE database (commonly adamntds.dit) and log/checkpoint files in its configured data/log paths. An instance service identity needs access to its own files and TLS private key; it should not own another application's data.

```powershell
Get-CimInstance Win32_Service -Filter "Name='ADAM_ApplabDirectory'" |
    Select Name,DisplayName,State,StartName,PathName,ProcessId
Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Services\ADAM_ApplabDirectory\Parameters'
Get-NetTCPConnection -State Listen -LocalPort 50000,50001 -ErrorAction SilentlyContinue |
    Select LocalAddress,LocalPort,OwningProcess
Get-ChildItem "$env:SystemRoot\ADAM" -Filter '*.ldf'
```

Protect output: service configuration and paths are sensitive. Match ProcessId and OwningProcess; do not guess a PID from an old snapshot. The AD LDS installer `adaminstall.exe` is typically in the ADAM directory after role install; run its built-in help to obtain answer-file options for the actual build. Its answer file describes Unique or Replica installation, instance name, local LDAP/SSL ports, partition DN, paths, service identity and administrator. Store any approved secret separately; never commit a plaintext answer file. Use the wizard's reviewed settings rather than guessing undocumented switches. Independently test a second instance only after ensuring its ports, service name and paths are different.

### 7.1 RootDSE and LDAP protocol test on explicit endpoint

From LDS01 itself (current authorized account). The AD cmdlet `Get-ADUser` normally uses ADWS for AD DS; do not assume an arbitrary LDS LDAP port exposes equivalent ADWS management. Use LDP, ADSI, or supported LDAP libraries as in [10.01](directory-engine-ldap.md). Read RootDSE directly through .NET:

```powershell
Add-Type -AssemblyName System.DirectoryServices.Protocols
$id = [System.DirectoryServices.Protocols.LdapDirectoryIdentifier]::new('localhost',50000)
$c = [System.DirectoryServices.Protocols.LdapConnection]::new($id)
try {
    $c.AuthType = [System.DirectoryServices.Protocols.AuthType]::Negotiate
    $c.SessionOptions.ProtocolVersion = 3
    $c.SessionOptions.Signing = $true
    $c.SessionOptions.Sealing = $true
    $c.Bind()
    $r = [System.DirectoryServices.Protocols.SearchRequest]::new(
        '', '(objectClass=*)',[System.DirectoryServices.Protocols.SearchScope]::Base,
        [string[]]@('namingContexts','schemaNamingContext','configurationNamingContext'))
    $response = $c.SendRequest($r)
    foreach ($entry in $response.Entries) {
        foreach ($attr in $entry.Attributes.AttributeNames) {
            [pscustomobject]@{Attribute=$attr;Values=@($entry.Attributes[$attr].GetValues([string]))}
        }
    }
} finally { $c.Dispose() }
```

Expected application naming context DC=applab,DC=example. No domain join or KDC is created by the LDS setup. A new application partition is not an AD DNS domain. For an application identity, distinguish Windows-integrated bind (Windows principal checked through appropriate OS/directory mechanisms) from an LDS-native user object that needs the relevant schema and authentication configuration. LDS-native credentials, roles, password policy, directory ACL and TLS validation must be designed together; never enroll existing domain credentials into an application LDAP store without approval.

## 8. LDS logging and performance

Discover actual instance log names and provider details; AD LDS does not necessarily use the DC's Directory Service channel. Registry category names/levels under the service Diagnostics key correspond to the instance, not NTDS. Scope changes to the exact instance and restore baseline as in [10.04](directory-audit-operations.md).

```powershell
Get-WinEvent -ListLog '*ADAM*','*ApplabDirectory*' -ErrorAction SilentlyContinue |
    Select LogName,IsEnabled,RecordCount,MaximumSizeInBytes,LogMode
$key = 'HKLM:\SYSTEM\CurrentControlSet\Services\ADAM_ApplabDirectory\Diagnostics'
if (Test-Path -LiteralPath $key) { Get-ItemProperty -LiteralPath $key }
```

An LDS instance may have event 1644 under applicable diagnostics for expensive/inefficient LDAP queries, independent of AD DS Security auditing. Verify event provider, channel, instance name and role. Audit policy for domain directory changes does not automatically turn every LDS application query into an AD DS 5136. Test specific application operation, role identity, ACL, logs and collector behavior. Keep application-facing authentication logs distinct from Windows sign-in evidence.

**References for deeper study:** [AD and LDS diagnostic logging](https://learn.microsoft.com/en-us/troubleshoot/windows-server/active-directory/configure-ad-and-lds-event-logging) · [LDAP application partitions](https://learn.microsoft.com/en-us/previous-versions/windows/desktop/adam/using-application-directory-partitions).


References: [AD LDS application directory partitions](https://learn.microsoft.com/en-us/previous-versions/windows/desktop/adam/using-application-directory-partitions) · [MS-ADTS specification](https://learn.microsoft.com/en-us/openspecs/windows_protocols/ms-adts/) · [LDAP API](https://learn.microsoft.com/en-us/dotnet/api/system.directoryservices.protocols.ldapconnection).
