# Users, groups and permissions

[Tokens and rights](#identify-the-user-whose-permission-was-checked)

> **Status:** draft · **Last tested:** pending Windows lab · **Applies to:** Windows Server 2022 and Windows 11

## Goal

Create local identities and design group-based access for a file server and a managed service.

## Prerequisites

- One workstation or member server for local users, with AD required only for the later exercises.
- [Windows lab overview](../../overview/docs/overview-complete.md) and [First Windows event](../../logging/docs/logging.md#21-find-your-first-windows-event) and [audit policy](../../logging/docs/logging.md#31-decide-which-actions-to-audit).

## 0. What an identity actually is

An account is a record identifying a person, computer or workload. A credential is proof of that identity (password, key or certificate). A security principal is an entity represented by a SID that can be assigned rights. A process is a running program; its token is the OS representation of the identity and permissions it can exercise. They are not interchangeable.

```text
Local sign-in       CL01 SAM ───┐
Domain sign-in      DC / AD DS ──┼─> local LSA logon session -> access token
Service startup     SCM + LSA ───┘                            |
                                                         process/thread
                                                              |
                                      resource ACL + user rights + integrity
                                                              |
                                                       allowed or denied
```

| Where to look | What is stored or managed | Native view |
|---|---|---|
| Local SAM (Security Accounts Manager) | Local users and groups, account information and protected password verifier | `Get-LocalUser`, `Get-LocalGroup`, lusrmgr.msc on a member |
| Active Directory database (NTDS.dit on DCs) | Domain objects, SIDs, group links and protected credential material | ADUC, ActiveDirectory PowerShell module, `Get-ADUser` |
| LSA (Local Security Authority) policy | Logon rights, security policy and logon sessions | secpol.msc, effective GPO, Security events |
| Local profiles | User settings and files, not account authority | `Get-CimInstance Win32_UserProfile` |
| Credential Manager | Credentials stored for later use by authorized applications | Control Panel > Credential Manager; `cmdkey.exe /list` lists targets, not passwords |
| SCM (Service Control Manager) | Service registration and configured start identity | services.msc, `sc.exe qc`, CIM |
| Resource security descriptor | Owner, DACL [access rules], SACL [audit rules] | `Get-Acl`, `icacls.exe` |

Do not directly copy or open protected account databases, credential files or LSA secrets. Use supported administration interfaces. A DC has no normal member-computer SAM user administration; its special DSRM recovery credential is distinct. A workgroup member trusts its own local database, while a domain member maintains its own local accounts **and** a domain machine trust. Identical names and passwords across hosts are not identical SIDs.

### Identity lifecycle

1. **Provision:** determine owning authority (local or domain), account purpose, unique name, initial credential and approved groups.
2. **Authenticate:** authority checks identity and account state; logon policy is evaluated.
3. **Authorize:** resource owner grants the minimum rights through groups, not by sharing an administrator account.
4. **Review:** check enabled status, last logon evidence, password expiry, owner, group scope, service dependencies and logon rights.
5. **Disable, then retire:** review service dependencies, file ownership, delegated roles and retention. Deleting and recreating an account does not restore its SID. Disable first when appropriate.

```powershell
# On a member, read only. Use 64-bit Windows PowerShell.
Get-LocalUser | Select-Object Name,SID,Enabled,PasswordExpires,LastLogon
Get-LocalGroup | Select-Object Name,SID
Get-LocalGroupMember -SID 'S-1-5-32-544'
whoami.exe /user
whoami.exe /groups
whoami.exe /priv

# On AD management host; existing lab.
Get-ADUser priya -Properties Enabled,LockedOut,PasswordExpired,PasswordLastSet,UserPrincipalName,MemberOf
Get-ADPrincipalGroupMembership priya | Select-Object Name,GroupScope,SID
Get-ADComputer FS01 -Properties DNSHostName,Enabled,PasswordLastSet
```

The account database and current token are different snapshots. Group changes may need a fresh logon, new Kerberos tickets or a recreated server session before they affect access. LastLogon is not a complete logon history; consult DC and destination evidence.

### Three independent decisions for services

| Decision | Controlled by |
|---|---|
| Who may start, stop or reconfigure the service? | SCM service object's security descriptor |
| Who may log on as a service? | Effective local/domain user-right policy (including deny rights) for the applicable account |
| What may the running service read, write or access remotely? | Process or thread token, service SID if present, filesystem/registry/share/application permissions, network identity |

A service SID (`NT SERVICE\W32Time` for example) is a per-service identity used in access control when configured, not simply the account named in StartName. A virtual account can itself be the configured identity, whereas a service SID may be added to a token belonging to another account. Read both separately in [Services](../../services/docs/services-complete.md).

An administrator group membership does not automatically make every process elevated. User Account Control (UAC) can start ordinary desktop programs with filtered tokens; an approved elevated process can have the higher-privilege token. A high-privilege token is still user-mode code, not kernel mode. Compare `whoami /all` in normal and approved elevated consoles. Do not disable UAC or change policy for the demonstration.

## Steps

At sign-in `.\Priya` selects the local machine. `LAB\Priya` selects the LAB domain. `priya@lab.example` is a UPN [user principal name, a directory sign-in name]. Matching passwords or display names cannot make two identities the same. Permissions store a SID [security identifier]. Recreating a deleted Priya produces a different SID and can leave unresolved numbers on old files.

### 1. Identify the authority

| Identity | Responsibility |
|---|---|
| Local user | SAM [local account database] of one workstation or member server. No centralized password synchronization by default. A DC does not offer normal member-style local user management. |
| Domain user | AD DS object replicated among DCs. Sign-in to members depends on account and host policy. |
| Computer | Domain member such as `LAB\FS01$` maintains a machine password and secure channel with the domain. A trailing dollar also occurs on managed accounts. |
| Built-in Administrator | Relative ID 500 in the local or domain SID. Renaming leaves the identity intact. Members of Administrators are separate accounts. |
| Guest, DefaultAccount, WDAGUtilityAccount | Guest has relative ID 501. The latter identities exist for OS-managed functions on applicable installations. Leave system-managed defaults alone. The Default profile folder is a template. |
| DSRM administrator | Separate recovery credential set during DC promotion for Directory Services Restore Mode. Protect and rotate through a recovery plan. |
| KRBTGT | Domain account whose keys protect ticket-granting tickets. Never use it as an application identity. |

A SID like `S-1-5-21-111-222-333-1107` has an authority and a domain or machine portion followed by RID 1107 [relative identifier]. `S-1-5-32-544` identifies built-in Administrators. ObjectGUID identifies a directory object across renames. Distinguished name (DN) describes its location and can change. SIDHistory can retain older SIDs after migration. Treat changes as high-impact permission changes.

### 2. Service identities

| Account | Local behavior | Typical network identity in a domain |
|---|---|---|
| LocalSystem, SYSTEM, S-1-5-18 | Extensive machine privileges. Used by core services. | Computer account |
| LocalService, S-1-5-19 | Limited local authority | Anonymous credentials by default |
| NetworkService, S-1-5-20 | Limited local authority | Computer account |
| Virtual account, `NT SERVICE\ServiceName` | OS manages credentials. Can grant resources to one service. | Computer account |
| Conventional domain service user | An owner must rotate the password and update dependencies. | Named domain user |
| sMSA / gMSA | Standalone managed service account on one host or group-managed account on authorized hosts. AD handles password changes. | Managed domain identity |

A service SID can isolate a service even when the underlying logon account is shared. A program running as SYSTEM on FS01 may appear as FS01$ at another file server. Giving that computer broad access can benefit several services. Prefer a managed identity when separate network accountability matters. A service needs **Log on as a service**. Password-backed scheduled tasks usually need **Log on as a batch job**. Explicit deny rights can override grants.

### 3. Local account lab on CL01 before joining

Open Computer Management → Local Users and Groups → Users → New User, or use 64-bit Windows PowerShell as local administrator. Verify the exercise names are unused. Do not run on a DC.

```powershell
$pw = Read-Host 'Unique lab password' -AsSecureString
New-LocalUser -Name LabReader -Password $pw -Description 'Local access lab'
New-LocalGroup -Name LabViewers -Description 'Read the lab folder'
Add-LocalGroupMember -Group LabViewers -Member "$env:COMPUTERNAME\LabReader"
Get-LocalUser -Name LabReader | Select-Object Name, SID, Enabled, LastLogon
Get-LocalGroupMember -Group LabViewers
Get-LocalGroup -SID 'S-1-5-32-544' | Get-LocalGroupMember
```

Create `C:\ViewerLab`. Properties → Security → Edit → Add → select the local machine → LabViewers → Read & execute. Check Advanced → Effective Access for LabReader. A parent might already grant Users read rights. Choose a private test folder while keeping administrative recovery access. Sign in as `.\LabReader`, run `whoami.exe /all`, read a prepared sample and try creating a file. Explain each result using all memberships.

```powershell
# Separate administrator maintenance examples
Set-LocalUser -Name LabReader -Description 'Temporary read-only account'
Set-LocalUser -Name LabReader -Password (Read-Host 'New password' -AsSecureString)
Disable-LocalUser -Name LabReader
Get-LocalUser -Name LabReader | Select-Object Name, Enabled
Enable-LocalUser -Name LabReader
```

A password change by its owner differs from a reset by an administrator. A forced reset can affect protected keys or EFS files. Disabling prevents new sign-ins as checks occur but may leave sessions or tickets active. Review sessions, data ownership, jobs and access before deletion. Remove the practice membership with `Remove-LocalGroupMember -Group LabViewers -Member "$env:COMPUTERNAME\LabReader"`. After removing test permissions use `Remove-LocalUser -Name LabReader` and `Remove-LocalGroup -Name LabViewers` only for disposable identities. Profile cleanup is separate.

### 4. A permission check from inside Windows

1. Authentication establishes an identity. The security subsystem builds a token containing user SID, group SIDs, privileges, restrictions, integrity level and logon session information.
2. A process has a primary token. A server thread may impersonate [temporarily act as] a client. UAC [User Account Control] typically gives an administrator a filtered desktop token and a full token for approved elevation. A standard user can supply another account's credentials.
3. Windows converts a request into specific rights. A DACL [ordered list of permission rules] contains ACEs [individual entries]. Windows checks applicable entries against outstanding requested rights. In normal order explicit denies precede explicit allows, then inherited entries follow. An explicit allow may satisfy a request before a later inherited deny. “Deny always wins” misses this ordering.
4. An empty DACL grants no ordinary access. A null DACL permits broad access. Never use a null DACL as a shortcut. Ownership, mandatory integrity controls and privileges also affect the result. A SACL specifies what to audit.
5. An open handle retains granted rights. Group changes do not rewrite existing access tokens. Sign out and back in for a clean membership test.

Compare `whoami /user`, `whoami /groups` and `whoami /priv` in normal and elevated windows. A disabled privilege in a token differs from a missing privilege. Backup, restore, debugging, taking ownership, loading drivers and managing auditing can each be powerful even outside Domain Admins.

### 5. Domain group design

Security groups participate in access checks. Distribution groups mainly address mail. A local machine group belongs to one member. A domain local group is an AD object.

| Scope | Members in a common design | Where used |
|---|---|---|
| Global | Users, computers and global groups from the same domain | Represent roles across trusting domains |
| Universal | Users, global groups and other universal groups in the forest | Combine roles across domains. Membership is shared through global catalogs. |
| Domain local | Suitable accounts or global/universal groups from trusted domains, plus same-domain domain locals | Grant access in the group's domain |

Use **AGDLP** [Accounts → Global → Domain Local → Permissions]. Add Priya to `GG_ReportReaders`, nest that in `DL_FS01_Reports_Read`, grant the latter read on share and folder. For multiple domains insert a universal group between global and domain local groups. Review direct and nested membership. The [AD lab](../../active-directory/docs/active-directory-complete.md) creates these groups.

Local Administrators manage one member. Domain Admins have domain-wide power. Enterprise Admins and Schema Admins in the forest root have specialized forest authority. Backup Operators can access sensitive material through backup rights. Event Log Readers is narrower but can expose secrets. Remote Desktop Users membership also needs an effective logon right and network path. Protected administrative objects can have permissions reset by the directory's AdminSDHolder protection process. Test limited administration against an ordinary account.

### 6. Managed service account exercise

Use a domain with working DNS and a KDS [Key Distribution Service] root key. On an authorized DC inspect `Get-KdsRootKey`. In a new lab with none, create one once with `Add-KdsRootKey -EffectiveImmediately`. Allow the replication safety interval, normally up to ten hours, before relying on it across DCs. Avoid backdating keys.

```powershell
# AD management host after FS01 joins
$computer = Get-ADComputer FS01
New-ADServiceAccount -Name svcReports -DNSHostName svcReports.lab.example -PrincipalsAllowedToRetrieveManagedPassword $computer
Get-ADServiceAccount svcReports -Properties PrincipalsAllowedToRetrieveManagedPassword
# On FS01 with AD PowerShell tools
Install-ADServiceAccount -Identity svcReports
Test-ADServiceAccount -Identity svcReports
```

Expect True on FS01. Configure a compatible test service through its management interface to use `LAB\svcReports$` with managed credentials. Grant only required rights. Successful password retrieval does not grant access to a share. Look for type 5 logon and a running service. Restrict who can change the authorized retrieval list.

## Verify

Compare the ordinary user's group SIDs with effective access and verify the expected read or write result.

## Troubleshooting

| Symptom | Likely cause | Fix |
|---|---|---|
| New group has no effect | The session has an old token | Sign out and sign in again as the test user. |
| Managed account test returns False | Host cannot retrieve its password | Check allowed computers, KDS readiness, DNS and time. |

## References

- [Windows authentication architecture](https://learn.microsoft.com/en-us/windows-server/security/windows-authentication/windows-authentication-architecture)
- [LocalService account](https://learn.microsoft.com/en-us/windows/win32/services/localservice-account)
- [Access tokens](https://learn.microsoft.com/en-us/windows/win32/secauthz/access-tokens)
- [Service security and access rights](https://learn.microsoft.com/en-us/windows/win32/services/service-security-and-access-rights)


- Continue with [Storage, file systems and SMB](../../storage/docs/storage-complete.md).
- [Local accounts](https://learn.microsoft.com/en-us/windows/security/identity-protection/access-control/local-accounts) · Microsoft
- [Active Directory Security Groups](https://learn.microsoft.com/en-us/windows-server/identity/ad-ds/manage/understand-security-groups?src=ME_User_Academy) · Microsoft
- [About Services - Win32 apps](https://learn.microsoft.com/en-us/windows/win32/Services/about-services) · Microsoft
- [Access Tokens - Win32 apps](https://learn.microsoft.com/en-us/windows/desktop/SecAuthZ/access-tokens) · Microsoft
- [Manage Group Managed Service Accounts](https://learn.microsoft.com/en-us/windows-server/security/group-managed-service-accounts/getting-started-with-group-managed-service-accounts) · Microsoft
- [How User Account Control works](https://learn.microsoft.com/en-us/windows/security/identity-protection/user-account-control/how-user-account-control-works) · Microsoft
- [Service User Accounts - Win32 apps](https://learn.microsoft.com/en-us/windows/win32/services/service-user-accounts?redirectedfrom=MSDN) · Microsoft
- [Order of ACEs in a DACL - Win32 apps](https://learn.microsoft.com/en-us/windows/win32/secauthz/order-of-aces-in-a-dacl) · Microsoft
- [New-LocalUser (Microsoft.PowerShell.LocalAccounts) - PowerShell](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.localaccounts/new-localuser) · Microsoft
- [Create a Key Distribution Service (KDS) Root Key](https://learn.microsoft.com/en-us/windows-server/security/group-managed-service-accounts/create-the-key-distribution-services-kds-root-key) · Microsoft
- [4723(S, F) An attempt was made to change an account's password. - Windows 10](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/event-4723) · Microsoft
# Identify the user whose permission was checked

> **Status:** draft · **Last tested:** pending Windows lab · **Applies to:** Windows Server 2022 and Windows 11

## Goal

Identify a local user, domain user and service by SID and show group membership. Compare the current token, share rules and file rules for the same user.

## Prerequisites

- One workstation or member server with local users, and AD required only for the later exercises.
- [Windows lab overview](../../overview/docs/overview-complete.md) and [Users, groups and permissions](#users-groups-and-permissions).
- [First Windows event](../../logging/docs/logging.md#21-find-your-first-windows-event) and [audit policy](../../logging/docs/logging.md#31-decide-which-actions-to-audit).

## Steps

Priya signs in to CL01, starts an elevated console and accesses Reports on FS01. The same display name can describe different accounts, and the same account can have several tokens [security contexts attached to a process or thread]. Inspect the decision on the computer that made it.

### 1. Name the identity precisely

| Identifier | Scope | Useful comparison |
|---|---|---|
| SID and RID | A SID identifies a Windows security principal. A typical account SID ends with its RID [relative identifier] following its local machine or domain SID | A name can be reused after deletion. A newly created account normally has a different SID |
| Well-known SID | S-1-5-18 is SYSTEM, S-1-5-19 Local Service, S-1-5-20 Network Service. S-1-5-32-544 identifies built-in Administrators | Localized display names vary. Group membership and token status still matter |
| ObjectGUID, ObjectSID, SIDHistory | GUID identifies a directory object across renames. Security principals have SIDs. SIDHistory can preserve earlier permission matches during migration | Check migration approval, trust filtering and 4765/4766 where applicable |
| UPN and sAMAccountName | User principal name typically looks like user@lab.example. A short name needs its authority, such as LAB\user | UPN suffix can differ from the DNS domain and mailbox address |
| DN and canonical name | `CN=Priya,OU=People,DC=lab,DC=example` and `lab.example/People/Priya` describe location | A move changes location. Join by stable identifier |
| Logon ID and logon GUID | A logon ID is local to a machine and boot period. A populated logon GUID can connect supported authentication events | Do not join zero GUIDs, display names or unrelated computers' logon IDs |

A local user belongs to the local SAM [account database]. A domain account is managed through AD. Check `whoami /user` in the user's session. A locally cached profile is a directory of preferences and files. Deleting a profile is different from deleting the account. A roaming profile copies selected state between machines and can introduce sign-in delays or conflicts.

### 2. Follow a token

The sign-in service issues a primary token for the user session. A server thread may use an impersonation token [the caller's context for an operation]. A restricted token can have privileges removed and extra limits. With User Account Control (UAC) in Admin Approval Mode, an administrator can start with a filtered token. Consent or another authorized credential can produce a different elevated context.

```powershell
# Inspect the current session identity
whoami.exe /all
whoami.exe /groups
whoami.exe /priv

# Check loaded profiles
Get-CimInstance Win32_UserProfile | Select-Object SID, LocalPath, Loaded, Special, LastUseTime

# Check a folder's security descriptor
(Get-Acl 'C:\LabAudit') | Format-List Owner, AreAccessRulesProtected, AccessToString
```

Use the [disposable folder](../../logging/docs/logging.md#615-ntfs-files-and-network-shares). Run the identity commands once normally and once in an approved elevated shell. Compare user SID, Administrators group attributes, privileges and integrity label. A deny-only group can match a denial without granting access. Low, medium, high and system integrity levels separate trust levels. Mandatory Integrity Control can prevent a lower-integrity writer from changing a higher-integrity object even with apparently permissive file rules.

### 3. Read a security descriptor

A security descriptor contains ownership, a DACL [access rules] and a SACL [audit and other system rules]. Each ACE [individual rule] has a principal, rights, type and scope. Windows evaluates applicable entries in order against remaining requested rights. Explicit entries normally precede inherited ones, with deny before allow in each applicable group. A blanket rule that every denial wins is unreliable.

```powershell
# Detailed ACE inspection
$acl = Get-Acl 'C:\LabAudit'
$acl.Access | Select-Object IdentityReference, AccessControlType, FileSystemRights, IsInherited, InheritanceFlags |
    Format-Table -AutoSize

# Check the audit rules (SACL)
$acl.Audit | Select-Object IdentityReference, AccessControlType, FileSystemRights |
    Format-Table -AutoSize
```

Check **Properties → Security → Advanced → Effective Access** and test as the intended user. Network shares impose a separate share access check. Compare a read and a write from the client.

### 4. Rights that deserve review

| Right | Operational reason and review question |
|---|---|
| SeBackupPrivilege / SeRestorePrivilege | Backup software can use special read or restore semantics. Restrict to approved agents and operators |
| SeTakeOwnershipPrivilege | Can take ownership. Verify resulting owner and permission changes separately |
| SeSecurityPrivilege | Manages auditing and Security log access. Ordinary readers should use delegated read access where possible |
| SeDebugPrivilege | Debugs processes subject to additional protections. Limit to approved support roles |
| SeImpersonatePrivilege | Lets authorized services act for authenticated clients. Review service need |
| SeLoadDriverPrivilege | Loads or unloads drivers subject to platform controls. Review signer and driver policy |
| SeTcbPrivilege / SeCreateTokenPrivilege | Highly trusted operating system functions. Investigate unexpected assignments |

Compare 4704/4705 (assignment), 4672 (sensitive privileges on a new logon) and 4673/4674 (applicable uses). A token containing a privilege, a currently enabled privilege and an actual operation are three different facts. After a group change create a fresh sign-in for the test. A policy refresh alone need not rebuild an existing token.

### 5. Compare tokens in normal and elevated contexts

```powershell
# Normal context
Write-Host "=== Normal context ===" -ForegroundColor Cyan
whoami.exe /user
whoami.exe /groups | Select-String "Administrators"
whoami.exe /priv | Select-String "SeBackup|SeDebug|SeTcb"

# Elevated context (run from an approved elevated console)
Write-Host "=== Elevated context ===" -ForegroundColor Yellow
whoami.exe /user
whoami.exe /groups | Select-String "Administrators"
whoami.exe /priv | Select-String "SeBackup|SeDebug|SeTcb"
```

Record the differences in user SID, group attributes and privileges. A filtered token and a full token can produce different access results for the same user.

### 6. Close the account lifecycle

Use [local users and managed identities](#users-groups-and-permissions) and [the DC group exercise](../../logging/docs/logging.md#62-ad-accounts-computers-and-groups). For AD check:

```powershell
# Domain user properties
Get-ADUser -Identity $u.ObjectGUID -Properties Enabled, AccountExpirationDate, LockedOut, `
    PasswordExpired, PasswordLastSet, LastLogonDate |
    Select-Object Name, Enabled, LockedOut, PasswordExpired, `
        AccountExpirationDate, PasswordLastSet, LastLogonDate

# Local user properties
Get-LocalUser -Name LabReader | Select-Object Name, Enabled, LastLogon, PasswordExpired
```

Lockout, administrative disablement, password expiry and account expiry have distinct causes. LastLogonDate derives from a replicated value that can lag. Check fresh events before concluding an account is dormant.

In AD Administrative Center open the disposable user's properties. Record the account expiration and restrictions. Set a future lab expiration on the disabled test identity, re-read it and restore the original. Compare 4738 with the attribute-specific rule for accountExpires. Use 4723 for password change attempts and 4724 for resets. Avoid creating a lockout for testing.

### 7. Review privileged group membership

Review membership in Administrators, Backup Operators and Remote Desktop Users separately. Remote Desktop also requires the logon right, no overriding denial, a listener and a permitted network path.

```powershell
# Check membership in sensitive groups
$groups = @('Administrators', 'Backup Operators', 'Remote Desktop Users', 'Event Log Readers')
foreach ($g in $groups) {
    Write-Host "`n=== $g ===" -ForegroundColor Magenta
    try {
        Get-LocalGroupMember -Group $g -ErrorAction Stop |
            Select-Object Name, PrincipalSource, ObjectClass | Format-Table -AutoSize
    } catch {
        Write-Host "Group not found or access denied" -ForegroundColor Yellow
    }
}
```

Protected administrative objects can have permissions reset by the directory's AdminSDHolder protection process. Test limited administration against an ordinary account.

## Verify

- The user SID, group SIDs and privileges are recorded in both normal and elevated contexts.
- The security descriptor shows the expected DACL and SACL entries.
- A controlled privilege comparison produces the expected difference.
- Account properties (enabled, locked, expired) are recorded before and after a change.
- Sensitive group membership is reviewed and documented.
- The disposable test account is removed after testing.

## Troubleshooting

| Symptom | Likely cause | First check |
|---|---|---|
| Same user, different access | Filtered vs full token, or inherited vs explicit ACE | Compare `whoami /groups` in normal and elevated shells |
| Deny appears to win | Evaluation order: explicit deny before explicit allow in the same group | Check ACE order in the DACL, not just the presence of deny |
| Group change has no effect | Existing token not rebuilt | Sign out and back in, or create a fresh session |
| Privilege listed but operation fails | Privilege disabled in token, or integrity level blocks it | Check `whoami /priv` for enabled state, check integrity labels |
| Remote desktop denied | Missing logon right, listener, or network path | Check User Rights Assignment, service status, and firewall |

## References

- [Access tokens](https://learn.microsoft.com/en-us/windows/desktop/SecAuthZ/access-tokens) · Microsoft
- [Privilege constants](https://learn.microsoft.com/en-us/windows/desktop/secauthz/privilege-constants) · Microsoft
- [Mandatory integrity control](https://learn.microsoft.com/en-us/windows/win32/secauthz/mandatory-integrity-control) · Microsoft
- [Security identifiers](https://learn.microsoft.com/en-us/windows/win32/secauthz/security-identifiers) · Microsoft
- [Protected accounts](https://learn.microsoft.com/en-us/windows-server/identity/ad-ds/plan/security-best-practices/appendix-c--protected-accounts-and-groups-in-active-directory) · Microsoft
- Continue with [Storage, file systems and SMB](../../storage/docs/storage-complete.md).
- [Windows course map](../../overview/docs/overview-complete.md#windows-course-map) · [Windows logging book](../../logging/docs/logging.md)

---

## Accounts and access: command and console map

| Need | GUI | PowerShell/native |
|---|---|---|
| Local accounts/groups on member | lusrmgr.msc | Get-LocalUser, Get-LocalGroup, Get-LocalGroupMember |
| Domain accounts/groups | dsa.msc, dsac.exe | Get-ADUser, Get-ADGroup, Get-ADGroupMember, Get-ADPrincipalGroupMembership |
| Current process/token | Task Manager Details / approved Process Explorer | whoami /all |
| Effective logon rights | secpol.msc, GPMC result | gpresult /scope computer /r; authorized policy export |
| File object ACL | Explorer Properties > Security Advanced | Get-Acl, icacls.exe |
| Service/task configured account | services.msc, taskschd.msc | CIM StartName, Get-ScheduledTask.Principal |
| Network access | Shared Folders on server | Get-SmbSession, Get-SmbShareAccess |
| User profile (not account) | System Properties > User Profiles | Get-CimInstance Win32_UserProfile |

A local group membership change is not necessarily reflected in an existing token. Do not delete a user profile to remove an account, nor recreate a user to retain old SID permissions. Use group-based least privilege, unique names and disabled/locked/expired status checks. For an inventory, output only account name, SID, enabled, group names and role ownership as permitted; do not export password material or recover credentials. On managed systems don't change account rights locally when GPO is the authority.

```powershell
# On normal member/workstation, approved elevated shell:
Get-LocalUser | Select Name,SID,Enabled,PasswordLastSet
Get-LocalGroupMember -SID 'S-1-5-32-544' | Select Name,SID,ObjectClass,PrincipalSource
whoami.exe /all
Get-CimInstance Win32_Service | Select -First 10 Name,StartName,State
Get-ScheduledTask | Select -First 10 TaskName,TaskPath,@{n='Principal';e={$_.Principal.UserId}}
```

Compare current account, effective token, configured principal and actual runtime identity. See [PowerShell commands](../../powershell/docs/command-reference.md), [task identity types](../../scheduled-tasks/docs/task-scheduler-reference.md) and [services](../../services/docs/services-complete.md).
