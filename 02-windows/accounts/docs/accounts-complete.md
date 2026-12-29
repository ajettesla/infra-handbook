# Windows accounts, identities, tokens and permissions — Complete book

**Chapter 04 — Accounts and permissions**

[← 03 PowerShell](../../powershell/docs/powershell-complete.md) · [Course map](../../overview/docs/overview-complete.md#reading-order) · [05 Windows services →](../../services/docs/services-complete.md)

> **Status:** expanded writing pass · Windows 11 and Windows Server 2022/2025 · 64-bit Windows PowerShell 5.1 for the local labs; PowerShell 7 where Windows modules support it · live Windows validation pending.

Priya can sign in to CL01, but she cannot write a report. An administrator can write it, and a Windows service can read it without anybody being signed in. Which account was used in each operation? Why did one succeed and the other fail? Follow the account database to the access token [the operating system's record of the acting identity], then the security descriptor [the information controlling access to an object].

First reproduce the problem using **only local accounts**. Later, apply the same method to domain accounts, services, scheduled tasks and network shares. An account is not a password, a group is not a permission, an administrator is not always elevated, and authentication is not authorization.

## Contents

| Part | What you will understand |
|---|---|
| [1 · Identity and authority](#1-identity-and-authority) | Account, SID, credential, profile, workstation and domain |
| [2 · Local users, groups and account lifecycle](#2-local-users-groups-and-account-lifecycle) | Native tools, account cmdlet parameters and local lab |
| [3 · Sign-in, sessions and access tokens](#3-sign-in-sessions-and-access-tokens) | Process and thread identity, logon sessions, impersonation |
| [4 · User Account Control and integrity levels](#4-user-account-control-and-integrity-levels) | Filtered/full tokens, elevation and integrity |
| [5 · User rights, privileges and security policy](#5-user-rights-privileges-and-security-policy) | Account policy, logon rights, effective policy inspection |
| [6 · Security descriptors, ACLs and access checks](#6-security-descriptors-acls-and-access-checks) | Rights, ACEs, inheritance, SDDL, ownership and access masks |
| [7 · Practical permission and account lifecycle lab](#7-practical-permission-and-account-lifecycle-lab) | Grant, verify, deny, compare and restore permissions |
| [8 · Service and scheduled task identities](#8-service-and-scheduled-task-identities) | SYSTEM, virtual accounts, service SIDs, local/network identity |
| [9 · Domain accounts and group design](#9-domain-accounts-and-group-design) | AD scopes, nested membership, AGDLP and domain authorization; later pass |
| [10 · Managed service accounts and protected identities](#10-managed-service-accounts-and-protected-identities) | sMSA/gMSA, KDS, host authorization, AdminSDHolder; later pass |
| [11 · Evidence, investigation and automation](#11-evidence-investigation-and-automation) | Account changes, access evidence and read-only inventory |
| [12 · Verification, troubleshooting and next steps](#12-verification-troubleshooting-and-next-steps) | Diagnose failed operations and continue through the course |

### Prerequisites

- A snapshot-capable disposable **CL01** Windows 11 Pro/Enterprise or Windows Server member/workgroup VM with console access. Parts 1–7 and local inspections in Parts 8 and 11 need no domain controller. Windows Home may lack management consoles.
- A known working local administrator (not the test accounts). The lab creates only `LabReader`, `LabControl`, `LabViewers` and a new `C:\ViewerLab`. If **any** name or path exists, choose another unused lab VM; do not reuse or delete existing resources.
- [Chapter 03 commands](../../powershell/docs/powershell-complete.md#61-permissions-ownership-and-accounts) for PowerShell objects, filtering and permissions. Each practical block states its shell and intended account.
- Do not create local accounts on a DC, change production group membership, deny sign-in rights, read credential storage, alter built-in account secrets, disable UAC or take ownership of protected system files.
- Parts 9–10 are the later domain pass. Read concepts now; run commands after [Chapter 10 AD DS](../../active-directory/docs/active-directory-complete.md) and the relevant service/storage lab.
- Logging is not a prerequisite. Optional event IDs are evidence to revisit in [Chapter 17](../../logging/docs/logging.md). Missing evidence is not proof an action failed or never happened.

## 1. Identity and authority

### 1.1 Account, credential, security principal, session and resource

An account is a persistent record; a credential is proof of identity; a security principal is the entity identified in authorization; a logon session is the result of authentication and policy decisions; a token is the security context under which an operation runs. A resource is the target object, such as a file, registry key, service, process, named pipe or directory object.

```mermaid
flowchart TD
    A["Account record: local SAM or domain AD DS"] --> B["Authentication and logon policy"]
    C["Credential supplied through approved sign-in"] --> B
    B -->|Success| L["LSA logon session and token"]
    B -->|Failure| F["No requested logon"]
    L --> P["Process / thread security context"]
    P --> R["Request specific resource rights"]
    S["Resource security descriptor and object policy"] --> R
    R -->|Allowed| H["Handle with granted access"]
    R -->|Denied| D["Access denied"]
```

| Question | Object or mechanism | Example |
|---|---|---|
| Who is registered? | Account | CL01\LabReader |
| How is the identity proven? | Credential | Password, smart card or approved key |
| What identifies the principal to the OS? | SID | S-1-5-21-...-1101 |
| Who has authenticated to this computer? | Logon session | Interactive, network or service logon |
| Who is performing this operation? | Access token | Process primary token or applicable thread impersonation token |
| May it perform the operation? | Authorization | Read data allowed; write data denied |
| What was recorded? | Audit evidence | Event when the appropriate policy and destination recorded it |

A person can own multiple accounts. One account can have multiple logon sessions; one session can produce many processes. A process may have a different security context from the user viewing its window. Even an authenticated session needs authorization to each resource. These separate concepts explain misleading statements such as “the user is an admin, so the service should work.”

### 1.2 Where identities and policy live

| Windows component | Purpose and important location | Inspect through |
|---|---|---|
| Security Accounts Manager (SAM) | Local user/group records and protected password-verification material; backing registry hive in `%SystemRoot%\System32\config\SAM` | LocalAccounts module, Computer Management, net user |
| Active Directory Domain Services (AD DS) | Directory account objects replicated among DCs; database commonly `%SystemRoot%\NTDS\ntds.dit` on DC, configurable | ADUC, AD Administrative Center, AD PowerShell |
| Local Security Authority (LSA) | Logon sessions, authentication coordination, local security policy and protected information | Supported logon APIs, whoami, secpol.msc, policy export |
| LSASS process (lsass.exe) | Hosts security authority functions and authentication packages; highly sensitive process | Normal OS inventory and authorized logs; never inspect memory or dump credential material |
| SECURITY and SYSTEM registry hives | Protected security and system configuration, not general-purpose password lists | Supported policy, service, registry and management interfaces |
| Profile service and profile directories | User environment/preferences and files, commonly `C:\Users`; user hive may be loaded under HKEY_USERS | Win32_UserProfile, System Properties |
| Credential Manager | Authorized stored credential targets for applications, separate from account database | Credential Manager UI; `cmdkey.exe /list` (target metadata, not secrets) |
| Service Control Manager (SCM) | Service registration, configured start identity and authorization | sc.exe, Win32_Service, services.msc |
| Resource manager | File server, NTFS, registry, etc. enforces resource rules | Get-Acl, icacls, role APIs |

These paths describe architecture; do not open, copy or edit protected credential databases or memory. A member retains its local SAM after domain join. A DC does not expose normal member-style local user management; its separate DSRM [Directory Services Restore Mode] administrator credential is for recovery. Group Policy can manage local settings, yet the member's local principal and AD principal are distinct.

```mermaid
flowchart LR
    subgraph CL["CL01 member / workstation"]
      SA["Local SAM: CL01 LabReader"]
      LS["LSA: local policy and logon sessions"]
      PF["Profile: user files/settings"]
      SA --> LS
      LS --> PF
    end
    subgraph DC["LAB domain controller"]
      AD["AD DS: LAB Priya, LAB CL01$"]
      K["Domain authentication service"]
      AD --> K
    end
    K -->|"Domain logon / trust"| LS
    LS --> T["Token on CL01"]
```

A workgroup uses independent local authorities. A domain supplies centralized directory identities and a computer trust relationship. A domain account may authenticate to a member, but that member still controls its local objects.

### 1.3 SID, RID, GUID, names and logon identifiers

A SID [security identifier] is not a username. For example:

```text
S-1-5-21-111111111-222222222-333333333-1107
  | | |        domain/machine value    | RID
  | | +-- subauthority
  | +---- identifier authority (NT Authority in this example)
  +------ revision
```

The three numeric components after 21 commonly identify the account domain; the final RID [relative identifier] identifies a principal within that domain. Not every SID follows that form: there are well-known, integrity, logon, service and other SIDs.

| Identifier | Where it matters | Example or rule |
|---|---|---|
| Local account name + authority | Name resolution | `CL01\LabReader`; `.\LabReader` at local sign-in |
| Domain SAM-compatible name | Domain resolution | `LAB\Priya` |
| UPN | Directory sign-in name | `priya@lab.example`; may differ from mailbox or DNS suffix |
| SID | Access lists, tokens, audit records | Stable for principal's lifetime; rename does not create a SID |
| RID | Last relative part of many account SIDs | 500 built-in Administrator, 501 Guest |
| ObjectGUID | Directory object identity across rename/move | Created in AD; generally stable until deletion/recreation |
| DN | Directory location | `CN=Priya,OU=People,DC=lab,DC=example` |
| SIDHistory | Approved migration history and additional historical SID matches | Sensitive attribute, not a general way to add privileges |
| Logon LUID | Locally unique logon-session ID | Hex Logon ID in Security events; scope to host and boot |
| Logon SID | SID particular to a logon session | Often S-1-5-5-X-Y; not itself the event-log hex LUID |
| Logon GUID | Optional cross-record identifier in supported authentication schemas | Ignore all-zero GUIDs; not universally present |

Read-only from 64-bit PowerShell:

```powershell
whoami.exe /user
$id = [System.Security.Principal.WindowsIdentity]::GetCurrent()
try {
    $id.Name
    $id.User.Value
    if ($id.User.AccountDomainSid) { $id.User.AccountDomainSid.Value }
    $id.User.Translate([System.Security.Principal.NTAccount]).Value
} finally { $id.Dispose() }

Get-LocalUser | Select-Object Name,SID,Enabled,PrincipalSource
Get-LocalGroup | Select-Object Name,SID
Get-LocalUser | Where-Object { $_.SID.Value -like '*-500' } |
    Select-Object Name,SID,Enabled
```

SID translation may fail for a deleted/unreachable identity. Preserve the SID and report name resolution as unknown. This lists the built-in local Administrator by RID instead of localized or renamed display name. Renaming Administrator does not change its identity. Deleting/recreating a practice user normally issues a new SID; a stale ACE can become an unresolved SID instead of granting the new user access.

### 1.4 Identity types and well-known principals

| Identity | Authority / scope | Role |
|---|---|---|
| Standard local user | Local SAM, one host | Workgroup or test identity |
| Local administrator | Local membership/rights on a member | Approved host administration |
| Domain user | AD DS | Person or conventional service user under domain policy |
| Domain computer account | AD DS | Machine authentication and secure channel; often ending in $ |
| Built-in Administrator | OS/domain, RID 500 | Recovery/admin under approved policy |
| Guest | OS/domain, RID 501 | Restricted guest functionality; leave defaults alone |
| DefaultAccount / WDAGUtilityAccount and other OS-managed users | OS-dependent | System-managed functions; do not repurpose or delete |
| LocalSystem | S-1-5-18 | Highly privileged machine service identity |
| LocalService | S-1-5-19 | Limited local service; anonymous network behavior by default |
| NetworkService | S-1-5-20 | Limited local service; machine authentication when supported |
| Virtual service account | SCM/service name and OS | Per-service local managed identity |
| sMSA / gMSA / dMSA | AD-managed workload accounts | Later pass; reduce manually managed service secrets |
| DSRM Administrator | DC recovery setup | Recovery only, separate from ordinary domain Administrator |
| KRBTGT | AD DS system account | Kerberos ticket-granting service; never use for applications |

| Well-known SID | Meaning |
|---|---|
| S-1-1-0 | Everyone (membership semantics depend on security context; not simply every anonymous user) |
| S-1-5-7 | Anonymous Logon |
| S-1-5-11 | Authenticated Users |
| S-1-5-4 / S-1-5-2 / S-1-5-6 | Interactive / Network / Service logon-related groups |
| S-1-5-32-544 | Built-in Administrators group |
| S-1-5-32-545 | Built-in Users group |
| S-1-5-32-546 | Built-in Guests group |
| S-1-5-32-555 | Remote Desktop Users |
| S-1-5-32-573 | Event Log Readers |

A group SID in a token does not imply it is enabled for allow access. The table is not an instruction to grant access to broad groups. Choose the intended role and verify its SID.

### 1.5 Profiles are not account records

```powershell
Get-CimInstance -ClassName Win32_UserProfile |
    Select-Object SID,LocalPath,Loaded,Special,LastUseTime
Get-LocalUser | Select-Object Name,SID,Enabled
```

The first command lists known profiles; the second lists local accounts. Do not join by folder name. A user who never signed in may have no profile. A deleted user's data can remain. A domain user may have a local profile without a local SAM account. The Default folder is a profile template, not the DefaultAccount system account. Roaming profiles and folder redirection can move selected settings or data. Removing a profile can destroy data and is not account revocation.

**Checkpoint:** Explain why CL01\Priya and LAB\Priya are different even if both use the same display name.

## 2. Local users, groups and account lifecycle

### 2.1 Discover commands and inspect existing accounts

Run on the disposable member/workgroup VM. LocalAccounts is unavailable in 32-bit PowerShell running on 64-bit Windows. Server Core uses the terminal; supported desktop editions also have Computer Management.

```powershell
$PSVersionTable.PSVersion
[Environment]::Is64BitProcess
Get-CimInstance Win32_ComputerSystem | Select-Object Name,Domain,PartOfDomain,DomainRole
Get-Module -ListAvailable Microsoft.PowerShell.LocalAccounts
Get-Command -Module Microsoft.PowerShell.LocalAccounts | Sort-Object Name
Get-Help New-LocalUser -Full
Get-LocalUser | Select-Object Name,SID,Enabled,PasswordLastSet,PasswordExpires,LastLogon
Get-LocalGroup | Select-Object Name,SID,Description
Get-LocalGroupMember -SID 'S-1-5-32-544' | Select-Object Name,SID,ObjectClass,PrincipalSource
net.exe user
net.exe localgroup
```

DomainRole 4 or 5 indicates a DC; stop the local-user lab there. Confirm this is your disposable CL01. Group names may be localized; SID selection is safer than guessing names. A local group may contain domain principals and unresolved SIDs. Read errors are not empty lists.

| Cmdlet | Principal parameter sets / use |
|---|---|
| Get-LocalUser | All users; `-Name` name/pattern selection; `-SID` immutable identity |
| New-LocalUser | `-Name`, `-Password <SecureString>`, `-FullName`, `-Description`, `-Disabled`, `-AccountExpires` or `-AccountNeverExpires`, password expiry/change options |
| Set-LocalUser | `-Name`, `-SID` or `-InputObject`; `-Password` authorized administrative reset; metadata/expiry |
| Rename-LocalUser | `-Name`, `-SID` or `-InputObject` with `-NewName` |
| Enable-LocalUser / Disable-LocalUser | Exact name, SID or LocalUser object |
| Remove-LocalUser | Exact name/SID/object; destructive |
| Get-LocalGroup | All groups, name or SID |
| New-LocalGroup / Set-LocalGroup | New name/description; modify approved existing group |
| Rename-LocalGroup / Remove-LocalGroup | Rename/delete exact group |
| Get-LocalGroupMember | `-Group`, `-Name` or `-SID` depending on parameter set; direct membership |
| Add-LocalGroupMember / Remove-LocalGroupMember | Identify group with `-Group`, `-Name` or `-SID`; `-Member` exact qualified account, SID or LocalPrincipal |

Use `Get-Command NAME -Syntax` for installed parameter sets. `-WhatIf` and `-Confirm` apply only where implemented. SecureString helps keep passwords out of command history, but a process must still handle the secret. Never put passwords in source, transcripts, reports or command arguments.

### 2.2 Native CMD utilities versus PowerShell objects

`net.exe` has native command families. Text output is useful at a console but localized and less convenient for structured automation. Read-only and syntax examples:

| Command | Operation |
|---|---|
| `net user` | List local users |
| `net user LabReader` | Inspect one local account once created |
| `net user LabReader *` | Prompt for approved administrative password reset |
| `net user <name> * /add` | Create local user with password prompt |
| `net user <name> /active:no` or `/active:yes` | Disable/enable exact local account |
| `net user <name> /delete` | Delete exact local user; irreversible identity change |
| `net localgroup` | List local groups |
| `net localgroup <group>` | Direct group members |
| `net localgroup <new-group> /add` | Create local group |
| `net localgroup <group> <computer\user> /add` | Add exact member |
| `net localgroup <group> <computer\user> /delete` | Remove exact member, not group |
| `net localgroup <group> /delete` | Delete exact group |
| `net accounts` | Read local account policy |
| `net accounts /domain` | Later, query domain account policy from authorized domain member |

The /domain option targets the domain where supported; it is not a formatting switch. Do not add it to the local lab. Use `net user /?` and `net localgroup /?`. Read `$LASTEXITCODE` immediately after a native call. For scripts prefer structured LocalAccounts/ActiveDirectory objects.

### 2.3 Password policy and account states

| State | Meaning | Inspection |
|---|---|---|
| Enabled/disabled | Administrator allows/prevents applicable new logons | Get-LocalUser.Enabled, AD Enabled |
| Locked out | Invalid-authentication threshold reached | Local user management console; AD LockedOut |
| Password expired | Credential age/forced change requires renewal | PasswordLastSet/PasswordExpires or AD PasswordExpired |
| Account expired | Account validity ended | AccountExpires / AccountExpirationDate |
| Password change not permitted | Policy/permission prevents owner changing password | UserMayChangePassword or AD setting |
| No recent observed logon | Only one source/window/attribute has no evidence | LastLogon properties plus logs |

A user changing their own password presents credentials through the approved change flow. An administrator reset differs and may affect EFS data or user-protected secrets. Do not induce account lockouts. Disabling/resetting an account is not guaranteed to close every existing session, handle or issued ticket.

`net accounts` reads minimum/maximum age, history, length and lockout settings. Later, domain default and fine-grained password policy [per-account/group policy selection] are addressed in Part 9 and Group Policy. Local and domain policy need not be the same.

### 2.4 Lab A — create two disposable identities and a role group

Run **once** from an approved elevated local administrator console on CL01. Keep this console for Part 7. No administrator-group memberships are added. LabReader is the positive control; LabControl is the negative control. Use distinct strong lab passwords; enter through prompt. Start with a snapshot.

```powershell
$computer = Get-CimInstance Win32_ComputerSystem
if ($computer.DomainRole -ge 4) { throw 'Do not run on a DC' }
$identity = [Security.Principal.WindowsIdentity]::GetCurrent()
$principal = [Security.Principal.WindowsPrincipal]::new($identity)
if (-not $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    throw 'Use the elevated local administrator lab console'
}
if (Get-LocalUser -ErrorAction Stop | Where-Object Name -in @('LabReader','LabControl')) {
    throw 'Existing lab user; choose a fresh VM'
}
if (Get-LocalGroup -ErrorAction Stop | Where-Object Name -eq 'LabViewers') {
    throw 'Existing lab group; choose a fresh VM'
}
$labRoot = 'C:\ViewerLab'
if (Test-Path -LiteralPath $labRoot) { throw 'Existing folder; choose a fresh VM' }
$labStart = Get-Date
$reader = New-LocalUser -Name LabReader -Password (Read-Host 'LabReader password' -AsSecureString) `
    -Description 'Handbook disposable reader' -ErrorAction Stop
$control = New-LocalUser -Name LabControl -Password (Read-Host 'LabControl password' -AsSecureString) `
    -Description 'Handbook disposable negative control' -ErrorAction Stop
$viewers = New-LocalGroup -Name LabViewers -Description 'Handbook report readers' -ErrorAction Stop
$usersSid = [System.Security.Principal.SecurityIdentifier]::new('S-1-5-32-545')
foreach ($u in @($reader,$control)) {
    $current = @(Get-LocalGroupMember -SID $usersSid -ErrorAction Stop)
    if ($current.SID.Value -notcontains $u.SID.Value) {
        Add-LocalGroupMember -SID $usersSid -Member $u -ErrorAction Stop
    }
}
Add-LocalGroupMember -SID $viewers.SID -Member $reader -ErrorAction Stop
$reader,$control | Select-Object Name,SID,Enabled
Get-LocalGroupMember -SID $viewers.SID | Select-Object Name,SID
```

Expected two distinct user SIDs, one group SID and LabReader alone in LabViewers. If a step fails, stop; inspect actual created objects and clean up only those created in this run, or revert the snapshot. Do not rerun blindly. Record exact SIDs privately. The initial administrator console owns `$reader`, `$control`, `$viewers`, `$labRoot` and `$labStart` for Part 7. If closed, resolve exact names and compare recorded SIDs before any cleanup. An account from a different authority is not an acceptable substitute.

GUI equivalent: Computer Management → Local Users and Groups → Users / Groups → New User / New Group → group properties → Add; select local computer as location. A group is a reusable role, but grants nothing until an object or policy assigns its SID rights.

### 2.5 Run a shell under the new user and verify identity

Use administrator console or ordinary interactive desktop with Secondary Logon available under approved policy. This launches a process as an authorized test identity, not elevation. Type the lab password at the native prompt.

```powershell
runas.exe /user:"$env:COMPUTERNAME\LabReader" "powershell.exe -NoProfile -NoExit"
```

In the **new LabReader** PowerShell window:

```powershell
whoami.exe /user
whoami.exe /groups
whoami.exe /priv
$env:USERNAME
$env:USERPROFILE
```

Expected CL01\LabReader with recorded SID; LabViewers appears with enabled membership. Do not rely on environment variables alone. If runas fails, inspect account state, Secondary Logon availability and effective logon rights. Do not relax policy merely for the example. Alternatively use console sign-in as `.\LabReader` then sign out. Never use /savecred for these exercises. /netonly is not equivalent: alternate credentials apply for network authentication while local context differs.

Close the test window; sign out if an interactive desktop was used. Part 7 repeats this after granting file access.

### 2.6 Lifecycle and maintenance command choices

```mermaid
flowchart LR
    A["Request and owner approval"] --> B["Provision unique account and groups"]
    B --> C["Test allowed and denied operations"]
    C --> D["Review status, assignments and use"]
    D --> E["Disable / revoke relevant sessions when appropriate"]
    E --> F["Review ownership and dependencies"]
    F --> G["Retire account and data under retention policy"]
```

Actual maintenance/cleanup is in Part 7. The following shows command types; do not run before completing the access lab.

```powershell
# Examples for disposable identity only, after verifying recorded SID:
# Set-LocalUser -SID $reader.SID -Description 'Temporary reader lab'
# Rename-LocalUser -SID $reader.SID -NewName LabReaderRenamed
# Set-LocalUser -SID $reader.SID -Password (Read-Host 'Replacement lab password' -AsSecureString)
# Disable-LocalUser -SID $reader.SID
# Enable-LocalUser -SID $reader.SID
# Remove-LocalGroupMember -SID $viewers.SID -Member $reader
# Remove-LocalUser -SID $reader.SID
# Remove-LocalGroup -SID $viewers.SID
```

Review service/task dependencies, memberships and data ownership before retirement. Deletion is not reversible disablement. Avoid password-never-expires as a convenience and do not set -NoPassword in these labs.

**Checkpoint:** The database contains LabReader and LabViewers. Nothing yet proves LabReader can read a particular file. That depends on the token and resource.


## 3. Sign-in, sessions and access tokens

<a id="identify-the-user-whose-permission-was-checked"></a>

### 3.1 What happens after a local sign-in

When Priya supplies credentials through a Windows sign-in interface, Winlogon/LogonUI and the credential provider participate in getting approved credential information to the authentication machinery. LSA in LSASS coordinates authentication packages, account validation and applicable policy. A successful logon produces the security context needed by processes. Winlogon and profile/session components prepare the desktop and start user processes for an interactive sign-in. Services and network logons can create contexts without a desktop or a normal profile.

```mermaid
sequenceDiagram
    participant U as User
    participant W as Winlogon / logon UI
    participant L as LSA and authentication package
    participant A as Local SAM
    participant K as Windows security subsystem
    participant P as User process
    U->>W: Approved credential input
    W->>L: Request local logon
    L->>A: Validate the local identity
    A-->>L: Account validation
    L->>L: Evaluate logon restrictions
    L->>K: Establish logon session / token context
    K-->>P: Primary token for process creation
    P->>K: Open resource with requested rights
    K-->>P: Granted handle or access denied
```

This is a simplified local sign-in flow, not every provider implementation. Domain Kerberos, NTLM, cached sign-in, smart cards and remote logon have different exchanges; [Chapter 11 Authentication](../../authentication/docs/authentication-complete.md) explains protocols. Here we study the resulting security context, not credential collection.

### 3.2 Sessions, logon types and processes

| Logon context | Common example | Typical evidence when enabled |
|---|---|---|
| Interactive (2) | Local console or applicable alternate-user process | 4624 type 2 on destination |
| Network (3) | SMB server authenticates remote client | 4624 type 3 on destination |
| Batch (4) | Task uses a batch logon | 4624 type 4 when applicable |
| Service (5) | SCM starts service under service logon | 4624 type 5 when applicable |
| Unlock (7) | Unlock existing workstation | 4624 type 7 depending on action |
| New credentials (9) | Separate outbound network credentials; local context remains | 4624 type 9 when applicable |
| Remote interactive (10) | Remote Desktop sign-in | 4624 type 10 on server |
| Cached interactive (11) | Member uses available cached domain logon data | 4624 type 11 when applicable |

Do not equate 4624 with successful application access. A network logon may succeed yet fail the SMB share or NTFS check. Service/task startup can reuse a security context. One process is not necessarily one new logon, and a terminal tab is not necessarily a new desktop session.

```powershell
whoami.exe /logonid
query.exe user
Get-CimInstance -ClassName Win32_LogonSession |
    Select-Object -First 15 LogonId,LogonType,AuthenticationPackage,StartTime
Get-CimInstance -ClassName Win32_Process -Filter "ProcessId=$PID" |
    Select-Object Name,ProcessId,ParentProcessId,SessionId,CreationDate
```

`query user` may fail or list no user depending on session and access; it does not list all service/network logons. The CIM logon session identifier is not PID. SessionId in the process query is a Windows session number, not a Security event Logon ID. `whoami /logonid` may display a logon SID; inspect representation rather than joining blindly to an event hex field. Preserve host, boot context, UTC time, provider, channel and RecordId when correlating.

### 3.3 Token fields and why they matter

A token is a kernel-protected security object. A process's primary token defines its normal context; a thread can temporarily impersonate another context [perform an authorized operation on behalf of a client]. The effective token for the requesting thread is used where applicable. Credentials and visible token fields are separate.

| Token information class | Question answered |
|---|---|
| TokenUser | Which principal SID is acting? |
| TokenGroups | Which SIDs and attributes are included (enabled, disabled, deny-only, logon SID, integrity flag)? |
| TokenPrivileges | Which privilege identifiers are present and enabled? |
| TokenOwner / TokenPrimaryGroup | Default owner and group SID used in applicable object creation |
| TokenDefaultDacl | Default access rules for object created without explicit descriptor, subject to object and inheritance rules |
| TokenStatistics / AuthenticationId | Token and associated logon-session identifiers |
| TokenType | Primary or impersonation token |
| TokenImpersonationLevel | How far an impersonation token can be used |
| TokenElevationType / TokenElevation | Default/full/limited context and elevation property according to UAC configuration |
| TokenIntegrityLevel / TokenMandatoryPolicy | Integrity SID and mandatory policy |
| TokenRestrictedSids | Extra restricting SIDs used by a restricted token |
| TokenSessionId | Windows session associated with token |
| TokenIsAppContainer / capabilities | Additional app isolation/capabilities where applicable |

The native API GetTokenInformation supplies these classes if the caller can query the token. This book uses read-only tools for the current identity, not token manipulation. Group membership in SAM/AD is input to token creation, not a live lookup of every membership at every file open. SIDs may be disabled or deny-only; a token may be restricted by the OS or application.

```mermaid
flowchart TD
    G["Account and applicable group memberships"] --> T["Access token"]
    P["User-right policy and logon type"] --> T
    I["Integrity, UAC and restrictions"] --> T
    T --> U["User and group SIDs + attributes"]
    T --> V["Privileges + enabled state"]
    T --> L["Logon, session and token type"]
    U --> A["Effective access evaluation"]
    V --> A
    L --> A
```

### 3.4 Read your token with whoami and .NET

Run in the LabReader window, normal administrator window and approved elevated administrator window separately. Compare actual outputs.

```powershell
whoami.exe
whoami.exe /user
whoami.exe /groups
whoami.exe /priv
whoami.exe /all
whoami.exe /groups /fo csv /nh

$identity = [System.Security.Principal.WindowsIdentity]::GetCurrent()
$principal = [System.Security.Principal.WindowsPrincipal]::new($identity)
try {
    [pscustomobject]@{
        Name = $identity.Name
        UserSID = $identity.User.Value
        AuthenticationType = $identity.AuthenticationType
        IsAuthenticated = $identity.IsAuthenticated
        IsSystem = $identity.IsSystem
        ImpersonationLevel = $identity.ImpersonationLevel
        EffectiveAdministrator = $principal.IsInRole(
            [System.Security.Principal.WindowsBuiltInRole]::Administrator)
    }
    $identity.Groups | Select-Object Value
} finally { $identity.Dispose() }
```

| whoami option | Use and limitation |
|---|---|
| no option | Qualified current identity |
| /user | User SID/name |
| /groups | Token groups, SIDs, attributes and integrity label |
| /priv | Present privileges and state, not authoritative policy |
| /all | Combined token details |
| /upn, /fqdn | Directory naming forms where supported |
| /claims | Claims when supported and present |
| /logonid | Logon-identification information; check actual form |
| /fo table, list, csv | Format compatible queries; /nh omits header for applicable formats |

Group attributes include Enabled, Enabled by default, Mandatory or Group used for deny only. A deny-only group cannot satisfy an allow ACE even if the account normally belongs; it can still match a deny ACE. WindowsPrincipal.IsInRole reflects the tested context, not all memberships or all possible elevated contexts. WindowsIdentity.Groups supplies SIDs, not all attributes, so use whoami /groups too. Events 4624/4672 describe a logon, not the current complete token.

### 3.5 Primary versus impersonation tokens

```mermaid
flowchart LR
    P["Service process primary token: service identity"] --> A["Background maintenance thread"]
    P --> B["Client request thread"]
    C["Authenticated client context"] -->|"Approved impersonation"| B
    A --> R["Open service-owned data"]
    B --> S["Open client's permitted resource"]
```

| Impersonation level | Meaning |
|---|---|
| Anonymous | Server cannot identify client as authenticated user context |
| Identification | Identify client and its security context, not ordinarily act as it |
| Impersonation | Act as client on local computer subject to authorization |
| Delegation | Act as client on remote systems when authentication and delegation configuration support it |

Configured StartName is not proof of the token used by a service request. A service can maintain state as primary identity and act for a client under an impersonation context. Do not assume a remote hop forwards credentials: [Remote management](../../remote-management/docs/remote-management.md) explains remoting boundaries; [Authentication](../../authentication/docs/authentication-complete.md) explains delegation.

Restricted tokens can disable privileges, mark SIDs deny-only and add restricting SIDs. When restricting SIDs are present, an additional restricting-SID access check is required in the applicable restricted-token model. Restrictions are not equivalent to account disablement. AppContainer isolation imposes additional capability and object-policy checks; a desktop app's allow ACL may not permit an isolated app.

**Checkpoint:** Membership changes need a fresh relevant token. Next compare another source of token differences: UAC.

## 4. User Account Control and integrity levels

### 4.1 Why a local administrator may still get access denied

User Account Control (UAC) changes how administrative desktop operations obtain an elevated context. In ordinary Admin Approval Mode, an administrator signs in with linked full and filtered token contexts. The desktop normally starts from the filtered one. An application requesting elevation may invoke an approved consent flow; a standard user normally needs authorized administrator credentials (or may be denied under policy).

```mermaid
flowchart TD
    A["Administrator signs in under Admin Approval Mode"] --> L["Linked full and filtered contexts"]
    L --> F["Filtered token: ordinary desktop"]
    L --> H["Full token: administrative context"]
    F --> N["Ordinary PowerShell or application"]
    F --> E["Elevation request"]
    E -->|"Approved"| H
    E -->|"Denied / cancelled"| X["No elevated process"]
    H --> Z["Elevated PowerShell or application"]
```

This is the ordinary administrator case, not every policy. Built-in Administrator and special UAC configurations may differ. UAC is not a substitute for separate standard accounts, restricted admin membership and application controls. Elevation does not switch user-mode code into kernel mode.

### 4.2 Compare normal and elevated contexts safely

Use the actual administrator of the disposable VM, not LabReader elevated with another user's password. Open ordinary PowerShell; run the read-only commands, then repeat in an approved elevated console.

```powershell
whoami.exe /user
whoami.exe /groups
whoami.exe /priv
$me = [System.Security.Principal.WindowsIdentity]::GetCurrent()
try {
    ([System.Security.Principal.WindowsPrincipal]::new($me)).IsInRole(
        [System.Security.Principal.WindowsBuiltInRole]::Administrator)
} finally { $me.Dispose() }
```

| Observation | Typical filtered administrator shell | Approved elevated administrator shell |
|---|---|---|
| User SID | Same underlying identity | Same when consenting as that admin |
| Administrators SID attribute | Usually deny-only | Usually enabled |
| Integrity label | Medium | High |
| Effective administrator role check | False | True |
| Privileges | Some absent/limited | Additional privileges may be present; not every one enabled |

If a standard user supplies a different administrator's credential, SID can differ entirely. Compare actual outputs. Remote administration also has additional filtering/policy; weakening registry protections to make remote admin work is not a sound fix.

For trusted approved code, `Start-Process powershell.exe -Verb RunAs` can request an elevated process. It invokes UAC policy, not an extension of the current token. Do not automate approval or disable prompts.

### 4.3 Mandatory Integrity Control

Mandatory Integrity Control (MIC) adds an object-label policy check distinct from DACL. Integrity levels appear in tokens and mandatory label ACEs in SACLs. An unlabeled object generally receives medium-integrity treatment. Policies can include no-write-up, no-read-up or no-execute-up; no-write-up is the common default.

| Common label | SID |
|---|---|
| Low | S-1-16-4096 |
| Medium | S-1-16-8192 |
| High | S-1-16-12288 |
| System | S-1-16-16384 |

A low-integrity process with an allow-write ACE may still fail writing a medium-integrity object. High integrity alone does not override DACL. These are not numeric Unix file permissions.

```mermaid
flowchart TD
    T["Token integrity level"] --> M{"Object label / policy permits request?"}
    O["Object label and requested rights"] --> M
    M -->|No| X["Access denied"]
    M -->|Yes| A["Other applicable authorization checks"]
    A --> R["Allow or deny"]
```

```powershell
whoami.exe /groups
icacls.exe "$env:TEMP"
```

The output may omit an explicit label for a normal medium object. `icacls /setintegritylevel` changes mandatory labels, not ordinary Read/Write ACEs; do not lower a system or app label to bypass restrictions. In the actual exercise use two ordinary medium-integrity test users to isolate the DACL decision. See [UAC](https://learn.microsoft.com/en-us/windows/security/identity-protection/user-account-control/how-user-account-control-works) and [Mandatory Integrity Control](https://learn.microsoft.com/en-us/windows/win32/secauthz/mandatory-integrity-control).

## 5. User rights, privileges and security policy

### 5.1 Four different kinds of permission

| Mechanism | Applied to | Example |
|---|---|---|
| Group membership | Principal's membership and token | LabReader joins LabViewers |
| Logon right | Whether account can log on in a context | Log on as a service |
| Privilege | System-level operation available to applicable token | SeBackupPrivilege |
| Object access right | Requested operation on object | FILE_READ_DATA permitted on a file |

Giving a user a directory's Read right does not allow RDP. Giving a service Log on as a service does not grant write to a file. Giving an administrator group membership does not mean all privileges are enabled in every running token.

```mermaid
flowchart TD
    A["Local / domain account policy"] --> L{"Allowed logon type?"}
    L -->|No| D["Logon denied"]
    L -->|Yes| T["Token with groups and assigned privileges"]
    G["Membership / user rights policy"] --> T
    T --> R{"Requested operation"}
    R -->|System operation| P["Privilege and operation-specific check"]
    R -->|Object access| O["Object access check"]
    P --> Z["Result"]
    O --> Z
```

### 5.2 Logon rights, grants and denials

The policy location is Computer Configuration → Windows Settings → Security Settings → Local Policies → User Rights Assignment. On a non-domain member/workgroup VM, `secpol.msc` shows local security policy. In a domain, relevant GPOs can control effective settings; inspect the actual source and change it through approved policy management rather than fighting local changes.

| Logon type | Allow right | Explicit deny right |
|---|---|---|
| Interactive local console | SeInteractiveLogonRight | SeDenyInteractiveLogonRight |
| Network access | SeNetworkLogonRight | SeDenyNetworkLogonRight |
| Remote Desktop | SeRemoteInteractiveLogonRight | SeDenyRemoteInteractiveLogonRight |
| Batch job | SeBatchLogonRight | SeDenyBatchLogonRight |
| Service | SeServiceLogonRight | SeDenyServiceLogonRight |

For applicable accounts, an explicit deny logon right overrides the corresponding allow assignment. This is a different rule from evaluation order of DACL ACEs. Built-in system service identities have special behavior; do not assume a named service-user logon-right rule applies identically to all built-ins. Membership of Remote Desktop Users is not sufficient: effective policy, enabled listener, NLA/authentication, network path and firewall must also permit the connection.

### 5.3 Privilege names, state and use

Privileges [system-level authorization capabilities] are assigned to accounts/groups by policy and become part of eligible tokens. A privilege may be absent, present disabled, or present enabled. An application can use applicable privileges in supported APIs under the required context; simply being granted one does not prove it was enabled or exercised. Do not enable powerful privileges for a demonstration.

| Privilege | Operational use / why review |
|---|---|
| SeChangeNotifyPrivilege | Bypass directory traverse checks; does not grant read on destination |
| SeBackupPrivilege | Approved backup semantics can permit certain reads despite ordinary DACL |
| SeRestorePrivilege | Approved restore semantics can permit certain writes/owner restoration |
| SeTakeOwnershipPrivilege | Take ownership of object where applicable; not automatic file-data access |
| SeSecurityPrivilege | Access/manage SACL and auditing; restrict assignments |
| SeDebugPrivilege | Debugging under additional process protections; sensitive |
| SeImpersonatePrivilege | Applicable service impersonation; restrict to needed workloads |
| SeAssignPrimaryTokenPrivilege | Certain primary-token assignment operations; not ordinary file permission |
| SeIncreaseQuotaPrivilege | Adjust process quotas in applicable contexts |
| SeLoadDriverPrivilege | Driver loading/unloading subject to platform controls |
| SeShutdownPrivilege | Shut down local system |
| SeRemoteShutdownPrivilege | Shut down a system remotely under applicable policy |
| SeTcbPrivilege / SeCreateTokenPrivilege | Highly trusted operating system capability; investigate unexpected assignments |

The Win32 symbolic name for remote shutdown is SE_REMOTE_SHUTDOWN_NAME; the string is SeRemoteShutdownPrivilege. Distinguish policy constant strings, token privilege state and actual API operation. Read only:

```powershell
whoami.exe /priv
```

Compare standard and elevated administrator windows from Part 4. A privilege can be missing in filtered token or be present but disabled in elevated token. Backup/restore APIs require appropriate semantics; do not interpret a failed ordinary file read as proof an approved backup service is incapable of reading it.

### 5.4 Inspect effective policy from the terminal

On the disposable member, use approved elevation. The export writes a fresh private temporary folder and does not change policy. Check return status; inspect only known files. The output can include sensitive membership and policy metadata, not credentials.

```powershell
$policyDir = Join-Path $env:TEMP ('HBPolicy-'+[guid]::NewGuid().ToString('N'))
$null = New-Item -ItemType Directory -Path $policyDir -ErrorAction Stop
try {
    $inf = Join-Path $policyDir 'rights.inf'
    $log = Join-Path $policyDir 'export.log'
    secedit.exe /export /mergedpolicy /cfg $inf /areas USER_RIGHTS /log $log
    if ($LASTEXITCODE -ne 0 -or -not (Test-Path -LiteralPath $inf)) {
        throw 'Policy export failed'
    }
    Get-Content -LiteralPath $inf |
        Select-String -Pattern '^Se(Interactive|DenyInteractive|Network|DenyNetwork|RemoteInteractive|DenyRemoteInteractive|Batch|DenyBatch|Service|DenyService)LogonRight\s*='
    Get-Content -LiteralPath $inf |
        Select-String -Pattern '^Se(Backup|Restore|Debug|Impersonate|Security|TakeOwnership)Privilege\s*='
    net.exe accounts
    # On a domain member, compare computer policy provenance:
    # gpresult.exe /scope computer /r
} finally { Remove-Item -LiteralPath $policyDir -Recurse -ErrorAction Stop }
```

secedit exports security template-style configuration; the [Privilege Rights] section contains entries of the form `SeServiceLogonRight = *S-1-5-...,...` (values depend on configuration). An absent setting is not automatically an empty effective assignment. Do not parse localized command output as definitive state. An exported merged policy and current token answer different questions; compare both, including GPO precedence, after policy refresh and a new logon. If export fails, the result is unknown.

| secedit operation/parameter | What it does |
|---|---|
| /export | Serialize selected security configuration |
| /mergedpolicy | Merge applicable local/domain security policy for export |
| /cfg path | Configuration file output for export, input for configure |
| /areas USER_RIGHTS | Restrict to user-right assignment area |
| /log path | Write command diagnostics |
| /validate template.inf | Validate template syntax; not an access-safety guarantee |
| /configure /db database /cfg template.inf /areas USER_RIGHTS | Applies selected settings; changes policy |
| /analyze /db database /cfg template.inf | Compares configuration using security database, distinct from applying |

Do not run /configure with a copied policy or a partial principal list blindly: a right's configured list can replace earlier assignments and lock out the system. For an approved isolated service/task lab, record original local/effective setting and policy source first, change only the exact right for the exact lab account through Local Security Policy or the owning GPO, verify no deny assignment, create a fresh logon and test, then restore the prior list and verify. If policy was undefined, preserve that distinction when restoring. For repeatable policy deployment use reviewed security templates/GPO in [Group Policy](../../active-directory/docs/group-policy.md), not an unvalidated command on production. For a concrete task/service right in its actual workload, use [Services](../../services/docs/services-complete.md) and [Task Scheduler](../../scheduled-tasks/docs/task-scheduler-reference.md).

**Checkpoint:** A service can pass the service logon right check but still fail to open a file. The next part shows that object-level decision.


## 6. Security descriptors, ACLs and access checks

<a id="3-read-a-security-descriptor"></a>

### 6.1 What a security descriptor contains

A securable object has security-related data maintained by its object manager or resource subsystem. The descriptor is not the file's actual contents. For example, NTFS secures a file, the Registry secures a key, SCM secures a service, and AD DS secures directory objects. They share general security concepts but define object-specific rights and rules.

```mermaid
flowchart TD
    SD["Security descriptor"] --> O["Owner SID"]
    SD --> G["Primary group SID"]
    SD --> D["DACL: discretionary access rules"]
    SD --> S["SACL: audit rules and other system ACEs"]
    SD --> F["Control flags: present, protected, auto-inherited"]
    D --> A1["ACE 1: principal, mask, type, inheritance"]
    D --> A2["ACE 2: principal, mask, type, inheritance"]
    S --> A3["Audit / mandatory integrity label and other system ACEs"]
```

| Field | Why it matters |
|---|---|
| Owner | Usually can read/change the DACL (owner-specific rules/privileges can affect this); not automatic content access |
| Primary group | Descriptor group SID; not the sole Unix-style group permission field |
| DACL | Discretionary Access Control List; ordered allow/deny entries |
| SACL | System Access Control List; audit ACEs and other system ACEs, including mandatory labels |
| Control flags | Whether ACL present, protected from inheritance, self-relative representation and auto-inheritance state |

Each ACE [Access Control Entry] contains a trustee (SID), access mask, ACE type and flags. Some object-specific entries identify directory object types/properties or contain conditions. A standard file allow ACE is not the same as an AD extended-right ACE or a service control ACE. SACL audit entries decide evidence, not ordinary allow access. Mandatory-label ACEs affect integrity. Reading or setting SACLs requires appropriate access/privilege.

Distinguish **null DACL** (DACL absent or null, discretionary access broadly allowed) from **empty DACL** (present but no entries, ordinary discretionary access not granted). Ownership, privileges, integrity and other checks can still apply. Never deliberately remove a DACL to solve a permission error.

### 6.2 Access masks: read, write and execute are composites

A caller passes a desired access mask to an operation such as CreateFile. The subsystem maps generic access bits to rights for the object type. For files:

| Right | Meaning |
|---|---|
| GENERIC_READ / GENERIC_WRITE / GENERIC_EXECUTE / GENERIC_ALL | High-level generic requests; mapped for specific object types |
| FILE_READ_DATA / FILE_LIST_DIRECTORY | Read file data / list directory entries (same bit interpreted by object type) |
| FILE_WRITE_DATA / FILE_ADD_FILE | Write file data / create file in directory |
| FILE_APPEND_DATA / FILE_ADD_SUBDIRECTORY | Append to file / create child directory |
| FILE_EXECUTE / FILE_TRAVERSE | Execute file / traverse directory |
| FILE_READ_ATTRIBUTES / FILE_WRITE_ATTRIBUTES | Read or change basic file attributes |
| FILE_READ_EA / FILE_WRITE_EA | Read/write extended attributes |
| DELETE | Delete object where operation and other requirements permit |
| FILE_DELETE_CHILD | Delete children via directory right; can affect deletion even if child lacks DELETE |
| READ_CONTROL | Read security descriptor information excluding SACL |
| WRITE_DAC | Modify DACL |
| WRITE_OWNER | Modify owner under applicable owner assignment rules |
| SYNCHRONIZE | Synchronize on an applicable object handle |
| ACCESS_SYSTEM_SECURITY | Access SACL when privilege/checks permit |
| MAXIMUM_ALLOWED | Request suitable maximum access; not identical to requesting a fixed set of bits |

Explorer displays convenient bundles, not individual masks. Read & execute and Modify contain several rights; Full control includes changing permissions and ownership subject to relevant rules. The ability to create a file is a directory operation; editing an existing file requests rights on the file. Deletion/rename can also involve the parent and share/open-handle conditions. Central access policies, conditional ACEs, reparse points, encryption, app authorization and filesystem/driver behavior may further affect an operation. Do not infer all behavior from one displayed R/W label.

Common icacls bundles: F (full), M (modify), RX (read/execute), R (read), W (write), D (delete). Advanced flags include RD, WD, AD, X, DE, DC, RC, WDAC, WO, RA, WA, REA, WEA, S. Use actual installed icacls help and object rights rather than guessing a mask or directly editing binary ACLs.

### 6.3 How Windows evaluates an access request

The following is a teaching model for an ordinary discretionary access check after the relevant object mapping. It omits specialized object-specific/conditional rules and application policies. Integrity, privileges, restricted tokens and owner rules may affect the overall check. Check the actual effective token and requested bits.

```mermaid
flowchart TD
    P["Process/thread asks to open object with desired access"] --> G["Effective token and generic rights mapping"]
    G --> M{"Applicable mandatory / special checks permit?"}
    M -->|No| NO["Denied"]
    M -->|Yes| D{"DACL present and non-null?"}
    D -->|No| YES["Discretionary check grants access"]
    D -->|Yes| E["Start with remaining requested rights"]
    E --> A{"Next applicable ACE?"}
    A -->|No and rights remain| NO
    A -->|Applicable deny intersects remaining rights| NO
    A -->|Applicable allow| R["Remove allowed rights from remaining set"]
    A -->|Nonmatching| A
    R --> Q{"All remaining rights satisfied?"}
    Q -->|No| A
    Q -->|Yes| YES
    YES --> H["Other applicable checks / granted access mask"]
```

In an ordinary fixed-mask check Windows examines applicable entries in DACL order. A relevant deny for still-requested bits can stop the check; an applicable allow can satisfy some bits; if all requested bits are granted, the check can finish successfully. If the list ends before all bits are satisfied, the request fails. A deny-only SID matches denies but not grants. A nonmatching ACE is skipped.

Canonical order [the normal ordering for ACEs] places explicit entries before inherited entries, with explicit denies before explicit allows and inherited entries ordered by inheritance level (deny before allow within each level). Do not memorize “deny always wins” as an absolute rule. Why? If an explicit allow fully satisfies a request before an inherited deny is reached, the earlier allow can be sufficient in that ordinary check. See [How AccessCheck works](https://learn.microsoft.com/en-us/windows/win32/secauthz/how-dacls-control-access-to-an-object) and [ACE order](https://learn.microsoft.com/en-us/windows/win32/secauthz/order-of-aces-in-a-dacl).

#### Work it out on paper

Assume LabReader belongs to LabViewers and Builtin Users with enabled SIDs. This is a synthetic example of only two access bits, not a live ACE configuration.

| Sequence | ACE | Request Read | Request Read + Write |
|---|---|---|---|
| 1 | Explicit allow Read for LabViewers | Read satisfied: can finish | Write remains |
| 2 | Inherited deny Read, Write for Users | Not reached for satisfied request | Deny matches remaining Write → denied |
| 3 | Inherited allow Write for Users | Not reached | Not reached after denial |

Now move a relevant deny to the first applicable position: Read is denied before any allow satisfies it. If only allow Read exists and Write is requested, implicit denial occurs; no explicit Deny ACE is required. Normal least-privilege design favors allowing the required role rather than adding widespread deny rules. When doing an effective-access test, match the requested operation, all memberships, order, inherited state, mandatory rules and share context.

### 6.4 Inheritance and propagation

A parent directory's ACE can apply to the directory itself and/or descendants. A child may contain explicit entries of its own plus inherited entries. Inheritance copy and protection determine how parent changes affect children.

```mermaid
flowchart TD
    A["C: ViewerLab parent DACL"] -->|"OI"| F["report.txt: file inherits applicable ACE"]
    A -->|"CI"| S["Subfolder: inherits container ACE"]
    S -->|"propagate if allowed"| N["Nested file/subfolder"]
    X["Protected child DACL"] -.->|"No new inherited ACEs"| N
```

| icacls flag | Meaning for directory ACE |
|---|---|
| (OI) | Object inherit, applies to inherited file/object entries |
| (CI) | Container inherit, applies to inherited directory/container entries |
| (IO) | Inherit only, entry not effective on this directory itself |
| (NP) | No propagate, limits further propagation |
| (I) | Display flag showing inherited ACE |

For example, `(OI)(CI)RX` on a directory can grant read/execute on the directory and appropriate descendants. Add (IO) if intended only for descendants; it does not grant on the parent itself. No explicit propagation flag means the ACE normally applies to this object, not automatically to all children.

In Explorer Advanced Security, Disable inheritance asks whether to copy inherited permissions as explicit entries or remove them. These are distinct. The equivalent icacls inheritance options are e (enable), d (disable and copy), r (disable and remove inherited ACEs); Microsoft current reference calls the switch /inheritancelevel:e|d|r, and installed help may also show /inheritance:e|d|r. In .NET, `SetAccessRuleProtection($true,$true)` protects and preserves inherited access by copying; `($true,$false)` protects and removes inherited rules. `($false,$false)` enables normal inheritance again (inspect existing explicit entries; it is not a full reset). Do not apply inheritance changes recursively to production.

A copy, move or new-object creation may produce different ACL behavior depending on tool, filesystem, volume and options. Validate actual child descriptor and effective access rather than assuming every move retains ACLs. See [Storage](../../storage/docs/storage-complete.md) for file-system and SMB specifics.

### 6.5 Read security descriptors with PowerShell and SDDL

Read a non-sensitive existing folder accessible to you; use the actual lab folder once created in Part 7.

```powershell
$path = $env:TEMP
$acl = Get-Acl -LiteralPath $path -ErrorAction Stop
$acl | Select-Object Owner,Group,AreAccessRulesProtected,AreAccessRulesCanonical,Sddl
$acl.Access | Select-Object IdentityReference,AccessControlType,FileSystemRights,IsInherited,InheritanceFlags,PropagationFlags
icacls.exe $path
```

Get-Acl returns a .NET security object; reading .Access returns access rules. Use `-LiteralPath` for exact paths and avoid wildcard writes. `-Audit` requests audit information if authorized; absence of data or denied access is not evidence that no SACL exists. Other providers have other rights types (e.g. RegistryRights). Inspect object type with Get-Member and use its correct access-rule API.

SDDL [Security Descriptor Definition Language] represents a security descriptor as text. The following sample is artificial, not a descriptor to apply:

```text
O:BAG:SYD:P(A;;FR;;;BU)(A;;FA;;;BA)
```

- O:BA = owner built-in Administrators.
- G:SY = primary group SYSTEM.
- D:P = DACL protected from ordinary inheritance.
- (A;;FR;;;BU) = allow, no flags, file generic read, trustee built-in Users.
- (A;;FA;;;BA) = allow, file all access, trustee Administrators.
- An S: segment represents a SACL when included; e.g. audit ACE type AU or mandatory label ML, according to actual schema.

An ACE generally separates type, flags, rights, object GUID, inherited-object GUID and SID with semicolons; optional condition/resource fields can add complexity. Decode the sample without applying it:

```powershell
$raw = [System.Security.AccessControl.RawSecurityDescriptor]::new(
    'O:BAG:SYD:P(A;;FR;;;BU)(A;;FA;;;BA)')
$raw.Owner.Value
$raw.Group.Value
$raw.ControlFlags
$raw.DiscretionaryAcl | Select-Object AceType,AceFlags,AccessMask,SecurityIdentifier
```

The decimal/hex mask and SID are more useful than localized display names for comparing state. The sample deliberately grants broad read to Users for decoding only; the real lab uses a narrow group.

### 6.6 icacls, takeown and Set-Acl command reference

| Tool / parameter | Meaning and boundary |
|---|---|
| `icacls path` | Read file/directory DACL |
| `/grant SID:perm` | Add rights to explicit grants for principal |
| `/grant:r SID:perm` | Replace prior explicit grants for principal; not every ACE |
| `/deny SID:perm` | Add explicit denial; also affects matching explicit grants; avoid routine use |
| `/remove:g SID` / `/remove:d SID` | Remove explicit grant / denial entries for principal as applicable |
| `/findsid SID` | Locate matching DACL entries in selected scope |
| `/verify` | Check ACL consistency/canonical ordering |
| `/save file` / `/restore file` | Save and restore DACLs; restore relative to directory used for saved paths |
| `/reset` | Reset matching DACLs to inherited defaults; does not restore arbitrary prior state |
| `/setowner principal` | Assign owner under applicable permissions |
| `/t`, `/c`, `/l`, `/q` | Recursive tree, continue on error, work on link itself, suppress success output |
| `takeown /f file` | Authorized owner change; /a selects Administrators group; not a data-access grant |
| `Get-Acl -LiteralPath path` | Return descriptor object |
| `Set-Acl -LiteralPath path -AclObject descriptor` | Apply descriptor as supported; verify owner and rules |
| .AddAccessRule / .SetAccessRule | Add or replace matching rule(s) in memory depending on method |
| .RemoveAccessRuleSpecific / .PurgeAccessRules | Remove matching ACE or rules for selected identity; changes in memory until Set-Acl |

Numeric SID input to icacls requires a leading asterisk, e.g. `"*S-1-5-32-545:R"`. Check with `icacls.exe /?`. Do not use /T, /C, /reset, takeown /r, or changes on a protected tree as a beginner experiment. /save is a DACL backup, not an owner/SACL/label/full data backup. In Part 7 change only a new lab folder and file; capture prior descriptor before each specific experiment.

### 6.7 Owner, open handles and the limits of policy changes

Taking ownership alone does not grant read/write of data. Owner normally has special ability to read and modify DACL, but OWNER RIGHTS ACEs and other rules can alter owner-specific behavior; privileges can also affect ownership operations. Restore exact original owner and access rules when doing authorized ownership maintenance. Never change owner of an operating-system file to make an installer work.

When a file open succeeds, the kernel returns a handle carrying granted access rights. Later changing a DACL generally affects **new opens**, not rights already granted to an open handle (some operations perform additional checks). Likewise, removing a group does not rewrite existing access tokens. An application may maintain network sessions or already-open resources.

```mermaid
sequenceDiagram
    participant R as LabReader process
    participant F as File resource
    participant A as Authorized lab admin
    R->>F: Open with READ requested
    F-->>R: Granted read handle
    A->>F: Change test-file DACL
    R->>F: Read using existing handle
    F-->>R: Existing granted access can remain
    R->>F: New open with READ requested
    F-->>R: New access check uses changed descriptor
```

This explains why revocation may require closing relevant sessions/handles and obtaining a fresh token, not just adjusting an ACL. See [the file-open story in Windows internals](../../internals/docs/internals-complete.md#follow-an-ordinary-file-open). The following lab demonstrates both boundaries on non-sensitive test data.

## 7. Practical permission and account lifecycle lab

### 7.1 Prepare a guaranteed private test folder

Return to the **original elevated CL01 administrator console** that created the two users/group in Part 2. Use NTFS on C: and confirm no C:\ViewerLab exists. Keep an elevated administrator console and VM snapshot. The script protects only the newly created folder, grants SYSTEM and Administrators FullControl, and LabViewers ReadAndExecute. Never run it against an existing folder.

```powershell
if ((Get-Volume -DriveLetter C -ErrorAction Stop).FileSystem -ne 'NTFS') {
    throw 'This exercise needs NTFS on C:'
}
if ($labRoot -ne 'C:\ViewerLab' -or (Test-Path -LiteralPath $labRoot)) {
    throw 'Expected the unused lab path'
}
if ((Get-LocalUser -Name LabReader -ErrorAction Stop).SID.Value -ne $reader.SID.Value -or
    (Get-LocalUser -Name LabControl -ErrorAction Stop).SID.Value -ne $control.SID.Value -or
    (Get-LocalGroup -Name LabViewers -ErrorAction Stop).SID.Value -ne $viewers.SID.Value) {
    throw 'Lab identities no longer match'
}
$null = New-Item -ItemType Directory -Path $labRoot -ErrorAction Stop
$folderAcl = Get-Acl -LiteralPath $labRoot -ErrorAction Stop
if (@($folderAcl.Access | Where-Object { -not $_.IsInherited }).Count -gt 0) {
    throw 'Unexpected explicit ACE on new folder; stop and inspect'
}
$folderAcl.SetAccessRuleProtection($true,$false)
$inherit = [System.Security.AccessControl.InheritanceFlags]'ContainerInherit,ObjectInherit'
$prop = [System.Security.AccessControl.PropagationFlags]::None
$allow = [System.Security.AccessControl.AccessControlType]::Allow
$adminSid = [System.Security.Principal.SecurityIdentifier]::new('S-1-5-32-544')
$systemSid = [System.Security.Principal.SecurityIdentifier]::new('S-1-5-18')
foreach ($sid in @($adminSid,$systemSid)) {
    $rule = [System.Security.AccessControl.FileSystemAccessRule]::new(
        $sid,[System.Security.AccessControl.FileSystemRights]::FullControl,$inherit,$prop,$allow)
    $folderAcl.AddAccessRule($rule)
}
$viewerRule = [System.Security.AccessControl.FileSystemAccessRule]::new(
    $viewers.SID,[System.Security.AccessControl.FileSystemRights]::ReadAndExecute,$inherit,$prop,$allow)
$folderAcl.AddAccessRule($viewerRule)
Set-Acl -LiteralPath $labRoot -AclObject $folderAcl -ErrorAction Stop
$reportFile = Join-Path $labRoot 'report.txt'
Set-Content -LiteralPath $reportFile -Value 'Artificial report data for Chapter 04' -Encoding UTF8 -ErrorAction Stop
Get-Acl -LiteralPath $labRoot | Select-Object Owner,AreAccessRulesProtected,AccessToString
(Get-Acl -LiteralPath $reportFile).Access | Select-Object IdentityReference,FileSystemRights,IsInherited
icacls.exe $labRoot
```

The new descriptor is based on the original object, preserving owner while removing inherited permissions from the new directory. The newly created file should inherit relevant permissions. The administrator and SYSTEM retain a recovery path; there should be no unexpected allow for the negative-control account. Stop if actual rights differ; do not widen the permissions on C:\ or enable Everyone FullControl.

The GUI equivalent for this exact new folder is Properties → Security → Advanced → Disable inheritance → Remove inherited permissions; keep/recreate the approved administrator and SYSTEM full control entries, add LabViewers Read & execute with scope This folder, subfolders and files. For safety, the script prepares the whole DACL before applying it once. Never remove administrator recovery access on a real folder.

### 7.2 Positive and negative access tests

From the original elevated administrator console launch a fresh LabReader shell (Part 2.5). In that **LabReader** shell:

```powershell
whoami.exe /user
whoami.exe /groups
Get-Content -LiteralPath 'C:\ViewerLab\report.txt' -ErrorAction Stop
# One actual write attempt; expected access denied:
try {
    New-Item -ItemType File -Path 'C:\ViewerLab\reader-unexpected-write.txt' -ErrorAction Stop
    Write-Warning 'Unexpected write success; stop and investigate'
} catch {
    $_ | Select-Object FullyQualifiedErrorId,Exception
}
```

Expected: report text read succeeds; creation denied. A different failure (not found, file exists, invalid path) is not the planned authorization result. The report and directory must exist and be accessible by the admin; compare exact failure type. Close window or leave only for subsequent handle/group tests.

Now launch a fresh **LabControl** shell using its own approved password:

```powershell
# In original admin terminal:
runas.exe /user:"$env:COMPUTERNAME\LabControl" "powershell.exe -NoProfile -NoExit"
```

In the **LabControl** window:

```powershell
whoami.exe /user
whoami.exe /groups
try {
    Get-Content -LiteralPath 'C:\ViewerLab\report.txt' -ErrorAction Stop
    Write-Warning 'Unexpected read success; stop and investigate'
} catch {
    $_ | Select-Object FullyQualifiedErrorId,Exception
}
```

Expected: LabControl lacks LabViewers SID and read is denied. Verify the exact failure. Close the LabControl shell. If either test unexpectedly succeeds, examine DACL, parent rights, groups, effective token and actual path before continuing. Never solve by adding explicit Deny everywhere.

| Test identity | Read report | Create new file | Explanation |
|---|---|---|---|
| LabReader (fresh standard context) | Allow | Deny | LabViewers grants RX, not creation |
| LabControl (fresh standard context) | Deny | Not necessary to attempt | No applicable allow from lab DACL |
| Approved elevated lab administrator | Allow | Allow | Explicit admin FullControl on lab path |

Use Explorer Advanced Security → Effective Access to choose the intended qualified account, evaluate actual file rights and compare with genuine test operations. Effective Access estimation does not necessarily include every network/application/conditional/session constraint; actual operation still matters.

### 7.3 Change one file DACL, inspect, and restore with icacls

The new file exists and admin retains FullControl. Save its DACL before altering **only this file**. This example grants LabControl read on the existing test file, then restores prior state. The parent still lacks a direct allow for LabControl; directory traversal may be permitted by SeChangeNotifyPrivilege, but access may still fail due to traversal/policy. Compare the actual file descriptor rather than promising that every path operation works. Do not grant directory-wide access.

```powershell
# Original elevated admin shell
$before = Get-Acl -LiteralPath $reportFile -ErrorAction Stop
$backupDir = Join-Path $env:TEMP ('HBACL-'+[guid]::NewGuid().ToString('N'))
$null = New-Item -ItemType Directory -Path $backupDir -ErrorAction Stop
$backup = Join-Path $backupDir 'report-acl.txt'
$grant = ('*'+$control.SID.Value+':R')
$saved = $false
Push-Location -LiteralPath $labRoot
try {
    icacls.exe 'report.txt' /save $backup
    if ($LASTEXITCODE -ne 0 -or -not (Test-Path -LiteralPath $backup)) { throw 'DACL save failed' }
    $saved = $true
    icacls.exe 'report.txt' /grant:r $grant
    if ($LASTEXITCODE -ne 0) { throw 'Grant failed' }
    (Get-Acl -LiteralPath $reportFile).Access |
        Select-Object IdentityReference,FileSystemRights,AccessControlType,IsInherited
    icacls.exe 'report.txt' /verify
    if ($LASTEXITCODE -ne 0) { throw 'DACL verification command failed' }
} finally {
    try {
        if ($saved) {
            icacls.exe '.' /restore $backup
            if ($LASTEXITCODE -ne 0) {
                throw "DACL restore failed; retain backup at $backupDir"
            }
        }
    } finally { Pop-Location }
}
$after = Get-Acl -LiteralPath $reportFile -ErrorAction Stop
if ($before.Sddl -ne $after.Sddl) {
    throw "Descriptor differs; inspect before/after and keep backup at $backupDir"
}
Remove-Item -LiteralPath $backupDir -Recurse -ErrorAction Stop
```

The saved path is relative to the directory where the file was specified; restore from that directory. Compare descriptor output before/after. This is a one-file DACL test, not complete data backup; the captured Get-Acl object can help restore the approved descriptor if needed. No new access is left for LabControl. If restoration fails, stop and recover from the VM snapshot or approved before-state, not a broad grant.

### 7.4 Demonstrate the existing-handle boundary

Optional two-console exercise after Part 7.3 succeeds. It proves the difference between an allowed handle and a subsequent open. Use LabReader's fresh ordinary shell; do not test against any real data.

In **LabReader**:

```powershell
$stream = [IO.File]::Open(
    'C:\ViewerLab\report.txt',[IO.FileMode]::Open,[IO.FileAccess]::Read,[IO.FileShare]::ReadWrite)
$stream.CanRead
```

Leave stream open. In the original **administrator** console capture and change only this file's DACL, not the folder:

```powershell
$handleBefore = Get-Acl -LiteralPath $reportFile -ErrorAction Stop
$handleChange = Get-Acl -LiteralPath $reportFile -ErrorAction Stop
# Copy inherited entries into explicit entries and remove only the lab role.
$handleChange.SetAccessRuleProtection($true,$true)
$handleChange.PurgeAccessRules($viewers.SID)
Set-Acl -LiteralPath $reportFile -AclObject $handleChange -ErrorAction Stop
(Get-Acl -LiteralPath $reportFile).Access | Select-Object IdentityReference,FileSystemRights,IsInherited
```

In **LabReader** compare existing handle and new open, then dispose:

```powershell
try {
    $stream.Position = 0
    $buffer = [byte[]]::new(64)
    $n = $stream.Read($buffer,0,$buffer.Length)
    [pscustomobject]@{ ExistingHandleBytes = $n }
    try {
        Get-Content -LiteralPath 'C:\ViewerLab\report.txt' -ErrorAction Stop
        Write-Warning 'Unexpected new-open success; record and inspect'
    } catch { $_ | Select-Object FullyQualifiedErrorId,Exception }
} finally { $stream.Dispose() }
```

Expected existing read handle can still read bytes; new open ordinarily fails after the DACL change. In administrator **always restore**, even if the observation differs:

```powershell
Set-Acl -LiteralPath $reportFile -AclObject $handleBefore -ErrorAction Stop
if ((Get-Acl -LiteralPath $reportFile).Sddl -ne $handleBefore.Sddl) {
    throw 'Restore differs; stop and inspect'
}
```

Test fresh LabReader read again, then close the handle/window. Do not assume all object types and operations retain permissions identically. This is a local NTFS test of a simple open/read. It explains why access revocation may also need session/handle handling.

### 7.5 Demonstrate the token-refresh boundary

Start a new LabReader shell and keep it open. In the **administrator** console remove the reader's exact SID from the disposable view group; do not change the file or folder DACL.

```powershell
Remove-LocalGroupMember -SID $viewers.SID -Member $reader -ErrorAction Stop
Get-LocalGroupMember -SID $viewers.SID
```

In the old **LabReader** shell:

```powershell
whoami.exe /groups
Get-Content -LiteralPath 'C:\ViewerLab\report.txt' -ErrorAction Stop
```

The existing token may retain the group and read still succeeds. Close that shell, then use a fresh actual sign-in or runas with credentials, inspect `whoami /groups` and test again. The rebuilt context should not include the role and the new open should fail. Do not compare a child inheriting the same old token. Record actual results. Restore membership in admin even if test differs:

```powershell
Add-LocalGroupMember -SID $viewers.SID -Member $reader -ErrorAction Stop
Get-LocalGroupMember -SID $viewers.SID | Select-Object Name,SID
```

Start a fresh LabReader context to verify read again. Close all test windows before maintenance/cleanup. If you use domain memberships later, cached tickets and remote sessions provide additional boundaries; the local token test alone does not prove their behavior.

### 7.6 Account rename, disable, and cleanup

After closing the test shells, in the original administrator console verify the recorded exact SIDs and check that both identities have no required services, tasks or logged-on desktops. This optional maintenance step uses only the LabControl negative-control account.

```powershell
$beforeUser = Get-LocalUser -SID $control.SID -ErrorAction Stop
if ($beforeUser.Name -ne 'LabControl') { throw 'Unexpected lab identity' }
if (Get-LocalUser | Where-Object Name -eq 'LabControlRenamed') { throw 'Rename target exists' }
Rename-LocalUser -SID $control.SID -NewName LabControlRenamed -ErrorAction Stop
try {
    Get-LocalUser -SID $control.SID | Select-Object Name,SID,Enabled
    Disable-LocalUser -SID $control.SID -ErrorAction Stop
    Get-LocalUser -SID $control.SID | Select-Object Name,SID,Enabled
} finally {
    Rename-LocalUser -SID $control.SID -NewName LabControl -ErrorAction Stop
    if ($beforeUser.Enabled) { Enable-LocalUser -SID $control.SID -ErrorAction Stop }
    else { Disable-LocalUser -SID $control.SID -ErrorAction Stop }
}
Get-LocalUser -SID $control.SID | Select-Object Name,SID,Enabled
```

Name changes but SID stays identical. Disablement changes account state, not all existing sessions; do not generate failed password attempts. Optionally reset only this disposable user's password via a secure prompt after verifying SID. A reset replaces credential material; unlike a description, the old password cannot be recovered or restored by reading a property.

**Before cleanup:** if you want optional evidence in Part 11, record lab SIDs and time window privately. The SIDs are still searchable in retained audit records even after deletion. Do not clear Security or other event logs. Stop if unexpected files, open handles, or dependencies exist. Revert the snapshot if lab partially failed and exact cleanup targets cannot be verified.

```powershell
# Original elevated administrator, exact identities from Part 2:
if ($labRoot -ne 'C:\ViewerLab' -or $reportFile -ne 'C:\ViewerLab\report.txt') {
    throw 'Unexpected path'
}
foreach ($u in @($reader,$control)) {
    $cur = Get-LocalUser -SID $u.SID -ErrorAction Stop
    if ($cur.Name -ne $u.Name) { throw 'User no longer matches recorded lab name' }
}
if ((Get-LocalGroup -SID $viewers.SID -ErrorAction Stop).Name -ne 'LabViewers') {
    throw 'Group no longer matches'
}
$rootItem = Get-Item -LiteralPath $labRoot -Force -ErrorAction Stop
if (-not $rootItem.PSIsContainer -or ($rootItem.Attributes -band [IO.FileAttributes]::ReparsePoint)) {
    throw 'Unexpected root object; stop and investigate'
}
$entries = @(Get-ChildItem -LiteralPath $labRoot -Force -ErrorAction Stop)
if ($entries | Where-Object {
    $_.PSIsContainer -or ($_.Attributes -band [IO.FileAttributes]::ReparsePoint) -or
    $_.Name -notin @('report.txt','reader-unexpected-write.txt')
}) { throw 'Unexpected content; stop and investigate' }
# Remove just verified synthetic files, and then the empty lab directory.
foreach ($entry in $entries) { Remove-Item -LiteralPath $entry.FullName -ErrorAction Stop }
Remove-Item -LiteralPath $labRoot -ErrorAction Stop
Remove-LocalGroupMember -SID $viewers.SID -Member $reader -ErrorAction Stop
Remove-LocalUser -SID $reader.SID -ErrorAction Stop
Remove-LocalUser -SID $control.SID -ErrorAction Stop
Remove-LocalGroup -SID $viewers.SID -ErrorAction Stop
Get-LocalUser | Where-Object Name -in @('LabReader','LabControl')
Get-LocalGroup | Where-Object Name -eq 'LabViewers'
Test-Path -LiteralPath $labRoot
```

Expected no matching users/groups and False for lab path. Profile creation during sign-in may leave disposable profiles; check Win32_UserProfile by recorded SID, do not delete real data. Reverting the disposable VM snapshot is the preferred complete reset if needed. Account cleanup does not erase already generated event records. Retain evidence under approved retention.

**Checkpoint:** A local identity, enabled group SID, matching DACL and fresh token together produced a verified positive/negative access test. Now apply the same model to services.


## 8. Service and scheduled task identities

### 8.1 Three questions before configuring any background workload

A service or scheduled task is a registered way to run work. A user account is not the service itself. Separate the operator who configures it, the principal the OS uses for startup, and the security context that actually performs the work.

```mermaid
flowchart TD
    O["Authorized operator"] --> A["SCM or Task Scheduler object authorization"]
    A --> C["Configured principal / logon method"]
    C --> P["Applicable logon policy"]
    P --> T["Process primary token"]
    T --> L["Local resource access via token"]
    T --> N["Network authentication identity"]
    T --> I["Possible authorized thread impersonation"]
    I --> R["Client-specific operation"]
```

| Identity | Local behavior | Typical network behavior on a domain member |
|---|---|---|
| LocalSystem (NT AUTHORITY\SYSTEM) | Extensive machine privileges | Computer account, e.g. LAB\FS01$ |
| LocalService (NT AUTHORITY\LOCAL SERVICE) | Limited local authority | Anonymous credentials by default |
| NetworkService (NT AUTHORITY\NETWORK SERVICE) | Limited local authority | Computer account where authentication supports it |
| Virtual service account (NT SERVICE\ServiceName) | OS manages credentials; service-specific local identity | Computer account where supported |
| Conventional local user | Defined local rights/groups | Cannot assume it has a domain identity; remote authentication depends on actual context |
| Conventional domain service user | Defined domain identity and local/resource permissions | Named domain identity |
| sMSA / gMSA / dMSA | Managed workload identity on approved hosts | Managed domain identity, subject to resource permissions |

Running as SYSTEM does not mean the service uses the interactive administrator's network identity. If FS01's computer account is granted broad remote access, multiple services using that machine identity may benefit. Prefer a narrow managed workload identity where separate accountability and the application support it. Service startup and identity are covered in [Chapter 05 — service identities and security](../../services/docs/services-complete.md#5-service-identities-and-security).

### 8.2 Inspect service object versus configured account versus runtime

```powershell
Get-Service -Name W32Time | Select-Object Name,DisplayName,Status,StartType
Get-CimInstance Win32_Service -Filter "Name='W32Time'" |
    Select-Object Name,State,StartMode,StartName,ProcessId,PathName
sc.exe qc W32Time
sc.exe queryex W32Time
sc.exe qsidtype W32Time
sc.exe showsid W32Time
sc.exe sdshow W32Time
```

| Tool / property | Meaning |
|---|---|
| sc.exe qc | Configured startup, binary path and logon account |
| sc.exe queryex | Runtime status and PID (when applicable) |
| sc.exe qsidtype | Configured service SID type |
| sc.exe showsid | Calculate/display the service SID corresponding to name; not proof it's present in a running token |
| sc.exe sdshow | Display the **service object's** security descriptor |
| Win32_Service.StartName | Configured logon identity |
| ProcessId | Running host PID if applicable; can be shared and can change |

A service SID is derived from a service name and can isolate resources belonging to that service even if its logon identity is shared. A service SID is not simply the account in StartName; a virtual service account may itself be the configured identity. SCM service SID type (NONE, UNRESTRICTED or RESTRICTED) determines applicable token behavior; restricted service configurations impose extra write restrictions. Do not change SID type in this book. Verify the service-specific configuration and actual resource use using the owning service lab.

Three independent decisions:

| Decision | Enforcement |
|---|---|
| Who may query/start/stop/reconfigure the service? | SCM service object DACL |
| Can this named account log on as the service? | Applicable account state and effective user-right policy |
| What can actual running service access? | Effective token, object integrity/DACL, resource and network identity |

A service descriptor's service-specific rights differ from file rights. Do not apply file ACL masks to service objects. A service PID may host several services; process ownership alone does not prove which service handled an operation.

### 8.3 Inspect scheduled task principal and logon method

```powershell
Get-ScheduledTask | Select-Object -First 15 TaskName,TaskPath,State,
    @{n='ConfiguredUser';e={$_.Principal.UserId}},
    @{n='LogonType';e={$_.Principal.LogonType}},
    @{n='RunLevel';e={$_.Principal.RunLevel}}
```

| Task principal option | What to understand |
|---|---|
| InteractiveToken | Work relies on an existing interactive logon context |
| Password | Named account and stored credential handling by scheduler; batch context and policy matter |
| S4U | Service for User logon choice; no stored password for that mode, limited network/credential-dependent resource access |
| ServiceAccount | Supported built-in service identity context |
| Group / applicable interactive group context | Group/principal semantics depend on task configuration |
| RunLevel Highest | Request highest available context for configured principal, not universal administrator access |

A task's configured principal, logon mode, run level, action and working directory form a startup contract. It can start under the right account and still fail to access a network path. `Get-ScheduledTaskInfo` supplies last run state, not proof of actual access token or useful work. See [Task Scheduler reference](../../scheduled-tasks/docs/task-scheduler-reference.md) for actual registration, logon-type limitations and task history.

### 8.4 Local and network resource checks

Suppose FS01 hosts a report service that reads a file on FS02. First inspect FS01's actual service context, then identify the principal authenticated to FS02. FS02 performs its own resource authorization; it does not simply reuse the client's local group list.

```mermaid
sequenceDiagram
    participant S as Service on FS01
    participant N as Authentication boundary
    participant F as SMB server on FS02
    participant D as Share and NTFS authorization
    S->>N: Connect using applicable network identity
    N->>F: Authenticated client context on server
    F->>D: Check share and requested file rights
    D-->>S: File operation allowed or denied
```

A share allow cannot override an NTFS deny for that request; both applicable checks must permit access. A local filesystem read may bypass the SMB share check entirely because the operation is not on the share. Query the resource server (after [Chapter 08 Storage & SMB](../../storage/docs/storage-complete.md) and [Chapter 09 Networking](../../networking/docs/networking.md)), not only the process that initiated connection.

On an authorized SMB server, read-only:

```powershell
# On the actual file server, only after the share lab is configured:
# Get-SmbShare -Name Reports
# Get-SmbShareAccess -Name Reports
# Get-SmbSession | Select-Object ClientComputerName,ClientUserName,NumOpens
# Get-SmbOpenFile | Select-Object -First 20 ClientComputerName,ClientUserName,Path,FileId
```

SMB sessions can reveal sensitive metadata; narrow queries to approved lab. Connection identity, share DACL, file DACL and the actual read/write test are separate observations. A local computer account working remotely does not mean local administrators on FS01 have the same direct permissions on FS02.

**Continue to Chapter 05 after the local track** if you have not yet built AD. Read the next two parts as a preview; their domain labs are explicitly a later pass.

## 9. Domain accounts and group design

> **Later pass:** after [Chapter 10 Active Directory](../../active-directory/docs/active-directory-complete.md). Do not install or promote a DC from this chapter; the AD chapter owns that implementation. The examples assume the established LAB domain, CL01 member and FS01 member/file server, not a production domain.

### 9.1 Directory object versus local resource authorization

A domain account is a directory object maintained by DCs. AD groups, computer accounts and password policies are centrally managed. A domain member still contains local group and resource rules. AD authenticating LAB\Priya does not automatically give Priya permission to reports on FS01.

```powershell
# Authorized AD management host with ActiveDirectory module
# Read-only after AD exists:
Get-ADDomain | Select-Object DNSRoot,NetBIOSName,DomainSID
$u = Get-ADUser -Identity priya -Properties UserPrincipalName,Enabled,LockedOut,PasswordExpired,PasswordLastSet,MemberOf -ErrorAction Stop
$u | Select-Object Name,SamAccountName,UserPrincipalName,SID,ObjectGUID,DistinguishedName,Enabled,LockedOut
Get-ADComputer -Identity FS01 -Properties DNSHostName,Enabled,PasswordLastSet |
    Select-Object Name,SID,ObjectGUID,DNSHostName,Enabled,PasswordLastSet
Get-ADPrincipalGroupMembership -Identity $u | Select-Object Name,GroupScope,GroupCategory,SID
```

Get-ADUser can use distinguished name, GUID, SID or SAM account name for supported identity lookup. A UPN can be queried with a reviewed Filter when not accepted by the Identity parameter; do not build LDAP filter text from untrusted input. `-Properties` explicitly requests additional properties; wildcard output can be large and expose sensitive directory metadata. For collection use `-SearchBase`, `-SearchScope`, bounded `-ResultSetSize` and explicit attributes as appropriate. A local-administrator shell cannot automatically administer AD.

### 9.2 Security groups, distribution groups, and scope

Security groups are usable as security principals for authorization; distribution groups are designed for distribution and do not grant ordinary resource access as security groups. A local computer group belongs to the machine SAM. A domain local group is a directory object, not a member server's local group. Builtin Local groups on DCs have special scope/type restrictions.

| Scope | Common allowed members | Permission destination |
|---|---|---|
| Global | Accounts and global groups in same domain | Resources in own and trusting domains, when suitable |
| Universal | Accounts, global/universal groups across same forest | Resources in forest/trusting domains where applicable |
| Domain local | Accounts and suitable global/universal groups from trusted domains; same-domain domain local groups | Resources in group's domain |
| Local member SAM group | Local principals, eligible domain/trusted principals | That member's local resources |

Group nesting has scope and trust constraints. Universal membership is represented in the global catalog with replication implications. Group expansion in the actual token may also include domain local membership on the resource side, logon-type groups, SID history subject to trust/filtering and local aliases.

### 9.3 AGDLP and why you should not grant access to individual users everywhere

AGDLP = Accounts → Global groups → Domain Local groups → Permissions. Global group expresses the business role; domain local group expresses a resource entitlement. In multi-domain forests an additional universal group may aggregate appropriate global roles (AGUDLP).

```mermaid
flowchart LR
    P["LAB Priya: account"] --> GG["GG_ReportReaders: global role"]
    Q["LAB Mina: account"] --> GG
    GG --> DL["DL_FS01_Reports_Read: domain local resource group"]
    DL --> S["Reports SMB share: Read"]
    DL --> F["Reports NTFS folder: Read & execute"]
```

When Priya leaves the role, remove membership of the global role according to approval instead of editing dozens of file ACLs. Keep ACLs associated with resource groups. After membership changes, use fresh sign-in/tickets and a new server session when required. For example, existing open handles can remain authorized.

The established AD/share labs create these groups. Use the actual groups from those labs; do not blindly create duplicates. After they exist, inspect:

```powershell
Get-ADGroup -Identity GG_ReportReaders -Properties Member |
    Select-Object Name,GroupScope,GroupCategory,SID,Member
Get-ADGroupMember -Identity GG_ReportReaders
Get-ADGroupMember -Identity DL_FS01_Reports_Read
Get-ADGroupMember -Identity DL_FS01_Reports_Read -Recursive |
    Select-Object Name,ObjectClass,SID
```

Direct membership answers which accounts or groups are explicitly in the group. Recursive membership generally expands nested membership to leaf principals; it can lose intermediate group paths and may be incomplete when trust/availability restricts resolution. `MemberOf` is a backlink for direct memberships and does not list the primary group in the normal way; don't assume it represents transitive token membership. For an entitlement review, preserve every intermediate edge and verify the actual token and target resource.

### 9.4 AD account and group cmdlet families

The commands belong to the domain implementation chapter. This table links identity operations to their exact purpose; run only against the established lab.

| Operation | ActiveDirectory commands and principal options |
|---|---|
| Inspect account | Get-ADUser -Identity/-Filter/-LDAPFilter; -Properties/-SearchBase; Get-ADComputer |
| Create | New-ADUser -Name/-SamAccountName/-Path/-AccountPassword/-Enabled; use disabled initial state when appropriate |
| Change metadata | Set-ADUser -Identity plus documented property parameters, or -Add/-Replace/-Clear reviewed attribute |
| Move/rename | Move-ADObject -Identity/-TargetPath, Rename-ADObject -Identity/-NewName; DN changes |
| Disable/enable | Disable-ADAccount / Enable-ADAccount -Identity |
| Reset/change password | Set-ADAccountPassword -Identity; -Reset/-NewPassword for authorized reset, old/new credential flow where applicable |
| Expiration | Set-ADAccountExpiration / Clear-ADAccountExpiration |
| Unlock | Unlock-ADAccount -Identity for authorized lockout recovery after cause investigated |
| Search states | Search-ADAccount -AccountDisabled/-LockedOut/-PasswordExpired/-AccountExpired with bounded scope |
| Create group | New-ADGroup -Name/-GroupScope/-GroupCategory/-Path |
| Member relationships | Add-ADGroupMember / Remove-ADGroupMember -Identity/-Members; Get-ADGroupMember -Recursive |
| Delete | Remove-ADUser / Remove-ADGroup -Identity; approved retirement only |
| Legacy tools | ADUC (dsa.msc), dsac.exe, dsquery/dsget where installed; prefer structured PowerShell |

An administrator can have delegated rights to ordinary users in one OU without broad domain rights. Test one authorized and one unauthorized ordinary OU object after AD labs. Do not use a privileged group as a shortcut around delegated access or a missing OU permission.

### 9.5 Lifecycle and password policy in a domain

```powershell
$u = Get-ADUser -Identity priya -ErrorAction Stop
Get-ADUser -Identity $u.ObjectGUID -Properties Enabled,AccountExpirationDate,LockedOut,PasswordExpired,PasswordLastSet,LastLogonDate |
    Select-Object Name,SID,Enabled,LockedOut,PasswordExpired,AccountExpirationDate,PasswordLastSet,LastLogonDate
Get-ADDefaultDomainPasswordPolicy |
    Select-Object MinPasswordLength,PasswordHistoryCount,MinPasswordAge,MaxPasswordAge,LockoutThreshold,LockoutDuration,LockoutObservationWindow
$pso = Get-ADUserResultantPasswordPolicy -Identity $u -ErrorAction Stop
if ($pso) { $pso | Select-Object Name,Precedence,MinPasswordLength,MaxPasswordAge,LockoutThreshold }
else { 'No fine-grained resultant policy returned; verify default domain policy' }
```

Account disablement, lockout, account expiration and password expiration are distinct. LastLogonDate derives from lastLogonTimestamp, which is replicated with delay; lastLogon is DC-specific. Neither is a complete use history. Use validated events, service dependencies, business ownership and retention before concluding dormancy. Do not test lockout by intentionally failing passwords.

Optional in later isolated AD lab: set a future expiration on an independently verified disposable disabled user via ADAC or Set-ADAccountExpiration, read it back, restore the exact original expiry (or Clear-ADAccountExpiration if none), verify. The sample Priya is for inspection, not automatic modification. See [Group Policy](../../active-directory/docs/group-policy.md) and [Advanced Group Policy](../../active-directory/docs/group-policy-advanced.md) for policy processing/results.

## 10. Managed service accounts and protected identities

### 10.1 Choose a workload identity

| Identity type | Password/key management | Host and workload considerations |
|---|---|---|
| Conventional local/domain service user | Owner/application secret rotation | Requires secure rotation and dependency inventory |
| Virtual account | OS-managed | Per-service local identity; typically machine's network identity |
| sMSA (standalone Managed Service Account) | AD-managed | Intended for one computer |
| gMSA (group Managed Service Account) | AD-managed | Authorized host(s), compatible workloads, domain/KDS prerequisites |
| dMSA (delegated Managed Service Account) | Windows Server 2025 capability, managed keys tied to authorized devices | Version-specific approved migration/new deployment; not a Server 2022 feature |

A gMSA allows compatible services to use the managed domain identity without an operator entering or routinely rotating its password. It does not make the account an admin, automatically grant logon rights, add network share access or create a service. Its authorized password-retrieval scope and SPNs must be tightly controlled. For newer dMSA, review [version-specific Microsoft guidance](https://learn.microsoft.com/en-us/windows-server/identity/ad-ds/manage/delegated-managed-service-accounts/delegated-managed-service-accounts-overview); this chapter does not implement a migration.

### 10.2 KDS and gMSA architecture

```mermaid
flowchart TD
    A["Authorized domain administrator"] --> K["KDS root key in AD infrastructure"]
    K --> DC["DC: managed password generation"]
    A --> G["gMSA directory object: svcReports"]
    G --> H["Allowed retrieval principals: approved FS01 computer"]
    H --> DC
    F["FS01 authenticated computer identity"] --> DC
    DC -->|"Authorized managed operation"| M["Local Windows service logon"]
    M --> T["Service token for LAB svcReports$"]
    T --> R["Explicit permitted local / network resources"]
```

KDS [Key Distribution Service] supports managed password generation. A root key must exist and be available to the appropriate DCs; replication safety interval is normally up to ten hours for a newly created root key. Do not backdate it or recreate/delete keys as a convenience. In established environments inspect current state and use approved operations. The retrieval authorization determines which hosts can use the gMSA; it is not the same as who has resource permission.

### 10.3 Later lab — install and validate a gMSA

Only after an authorized LAB domain, DNS/time, working AD replication, FS01 domain join, applicable functional levels, KDS root key and AD PowerShell tools exist. Use the designated lab account owner and a compatible workload with documented gMSA support. This is account preparation/validation; configure an actual service in Chapter 05 or the workload's own chapter. Do not read or export managed passwords.

On an authorized DC or management host with the KDS module installed:

```powershell
Get-Command Get-KdsRootKey -ErrorAction Stop
Get-KdsRootKey
# If new isolated lab has no root key, a domain owner may create it ONCE:
# Add-KdsRootKey -EffectiveImmediately
# Then allow required replication/safety interval; do not backdate it.
```

On the authorized host with the ActiveDirectory module:

```powershell
Get-Command New-ADServiceAccount,Get-ADServiceAccount -ErrorAction Stop
$computer = Get-ADComputer -Identity FS01 -ErrorAction Stop
if (Get-ADServiceAccount -Filter "Name -eq 'svcReports'" -ErrorAction Stop) {
    throw 'Account already exists; inspect instead of creating another'
}
# Proceed only after actual prerequisites and approved unused names are verified:
# New-ADServiceAccount -Name svcReports -DNSHostName svcReports.lab.example -PrincipalsAllowedToRetrieveManagedPassword $computer
# Get-ADServiceAccount -Identity svcReports -Properties PrincipalsAllowedToRetrieveManagedPassword |
#     Select-Object Name,SID,Enabled,PrincipalsAllowedToRetrieveManagedPassword
```

For multiple hosts use a reviewed dedicated security group of eligible computer accounts rather than a broad group. Record exact identity, retrieval scope and account owner. On authorized FS01 after the account exists, use an approved elevated host console with AD module:

```powershell
# Install-ADServiceAccount -Identity svcReports -ErrorAction Stop
# Test-ADServiceAccount -Identity svcReports
```

Expected True when test succeeds. False/error means inspect eligibility, DNS, secure channel, KDS root key availability/replication and applicable host prerequisites. True proves the host can validate the managed account, not that application startup or SMB/file access succeeded. Follow the actual service's supported management interface to configure LAB\svcReports$ with managed credentials, service logon rights and only required resource permissions. Do not enter a conventional password or directly read the managed secret.

Retirement: stop/remove approved workload dependency first; remove host association with Uninstall-ADServiceAccount on the host where appropriate, review retrieval groups and resource ACEs, then disable/remove only the verified disposable AD service account via approved domain operation. Do not touch KDS root keys. See [Microsoft gMSA](https://learn.microsoft.com/en-us/windows-server/identity/ad-ds/manage/group-managed-service-accounts/group-managed-service-accounts/manage-group-managed-service-accounts) and [KDS root key](https://learn.microsoft.com/en-us/windows-server/identity/ad-ds/manage/group-managed-service-accounts/group-managed-service-accounts/create-the-key-distribution-services-kds-root-key).

### 10.4 Privileged groups, delegated administration and AdminSDHolder

| Group | Why review it |
|---|---|
| Local Administrators | Host-specific broad authority |
| Backup Operators | Backup/restore rights can expose sensitive resources |
| Remote Desktop Users | Remote interactive access still requires policy and network path |
| Event Log Readers | Narrower read ability, but logs can contain sensitive business or identity information |
| Account Operators / Server Operators | Directory/domain administration capabilities depend on scope and default delegations |
| Domain Admins | Broad control in own domain |
| Enterprise Admins / Schema Admins | Specialized forest-wide/root-domain authority |

On a member, avoid localized group display names when reviewing well-known SIDs:

```powershell
$reviewSids = 'S-1-5-32-544','S-1-5-32-551','S-1-5-32-555','S-1-5-32-573'
foreach ($s in $reviewSids) {
    try {
        $g = Get-LocalGroup -SID $s -ErrorAction Stop
        $members = @(Get-LocalGroupMember -SID $g.SID -ErrorAction Stop)
        foreach ($member in $members) {
            [pscustomobject]@{Group=$g.Name;GroupSID=$s;Member=$member.Name;MemberSID=$member.SID;State='Known'}
        }
        if ($members.Count -eq 0) {
            [pscustomobject]@{Group=$g.Name;GroupSID=$s;Member=$null;MemberSID=$null;State='KnownEmpty'}
        }
    } catch {
        [pscustomobject]@{Group=$null;GroupSID=$s;Member=$null;MemberSID=$null;State='Unknown';Error=$_.FullyQualifiedErrorId}
    }
}
```

Review all applicable direct and nested assignments and actual administrative need. A group not present on a particular edition is not automatically a zero-member group.

AdminSDHolder is a protected security descriptor template in AD. SDProp periodically applies protection to applicable protected administrative objects; inheritance can be disabled. Moving an account to a different OU or removing it from a protected group does not automatically reconstruct its previous inherited permissions. The adminCount attribute can remain set after protection no longer applies, so it is an investigation clue, not a definitive current privilege test.

```mermaid
flowchart TD
    A["AdminSDHolder descriptor in domain"] --> S["SDProp protected-object processing"]
    G["Applicable protected group membership"] --> S
    S --> O["Protected user / group object DACL"]
    U["Ordinary OU delegation"] -.->|"Inheritance may not apply"| O
    R["Membership removal"] --> V["Review actual protection and delegated access"]
```

On an authorized AD management host, read-only:

```powershell
$dn = (Get-ADDomain).DistinguishedName
Get-ADObject -Identity ("CN=AdminSDHolder,CN=System,"+$dn) |
    Select-Object DistinguishedName,ObjectGUID
Get-ADUser -Filter 'adminCount -eq 1' -Properties adminCount -ResultSetSize 30 |
    Select-Object Name,SID,Enabled,adminCount
```

Inspect current protected-group membership and actual directory descriptor in AD tools. Do not change AdminSDHolder or flip adminCount simply to make an operation succeed. Use the approved protected-account recovery/delegation process in the AD security chapter and [Microsoft's protected accounts reference](https://learn.microsoft.com/en-us/windows-server/identity/ad-ds/plan/security-best-practices/appendix-c--protected-accounts-and-groups-in-active-directory).

## 11. Evidence, investigation and automation

### 11.1 Evidence starts at the correct authority

| Question | Where to inspect first |
|---|---|
| Was a local account created/changed? | Local machine's SAM and applicable Security audit evidence |
| Was a domain account or group modified? | AD properties and event evidence on DC processing change |
| Did an account log on to FS01? | FS01 logon records, DC authentication evidence where applicable |
| Did a service run using configured account? | SCM/configured identity, runtime process and actual workload result |
| Did an account gain file access? | Resource server's ACL, effective token, operation and applicable object-audit evidence |
| Did the record reach SIEM? | Source event first, then WEF/agent/collector and SIEM matching source record |

```mermaid
flowchart LR
    A["User / workload action"] --> B["Authority performs operation"]
    B --> C["Account, policy or object state changes"]
    B --> D{"Appropriate audit policy / conditions?"}
    D -->|Yes| E["Security event at relevant host"]
    D -->|No or unavailable| X["No matching observed event"]
    E --> F["Collection agent or WEF"]
    F --> G["Central collector / SIEM"]
    C --> H["Independent state verification"]
```

A state change and an event are separate; an event and SIEM receipt are separate. Event IDs only make sense together with channel, provider, event version, host and relevant field values. No proof of a particular event is claimed from these unexecuted labs.

### 11.2 Account and authorization event map

| Action | Security event ID(s) when appropriate policy and conditions apply | Main audit category / destination |
|---|---|---|
| User creation, enable, disable, delete | 4720, 4722, 4725, 4726 | User Account Management at authority |
| Password change attempt / reset attempt | 4723 / 4724 | User Account Management; examine outcome |
| User properties changed, rename | 4738 / 4781 | User Account Management |
| Account lockout / unlock | 4740 / 4767 | User Account Management; inspect appropriate authority |
| Computer account create/change/delete | 4741/4742/4743 | Computer Account Management on DC |
| Security-enabled local/domain-local group create/delete | 4731 / 4734 | Security Group Management |
| Member added/removed in local/domain-local group | 4732 / 4733 | Security Group Management |
| Member added/removed in global group | 4728 / 4729 | Security Group Management on DC |
| Member added/removed in universal group | 4756 / 4757 | Security Group Management on DC |
| SID history added / attempt fails | 4765 / 4766 | User Account Management, DC |
| Logon success / failure | 4624 / 4625 | Logon on destination; inspect logon type/outcome |
| Logoff / user-initiated logoff | 4634 / 4647 | Logoff |
| Explicit credential attempt | 4648 | Logon; not proof remote operation succeeded |
| Special privileges assigned to new logon | 4672 | Special Logon; not proof privilege used |
| User right assigned/removed | 4704 / 4705 | Authorization Policy Change |
| Applicable sensitive privilege use | 4673 / 4674 | Privilege Use, operation-specific conditions |
| Object handle request / use of audited access | 4656 / 4663 | Object Access category, correct subcategory and SACL/conditions |
| Object permissions changed | 4670 | Applicable object access/audit conditions |
| Directory object changes | 5136 | Directory Service Changes on DC with relevant SACL/conditions |

Event 4656 identifies an audited handle request, not necessarily a successful open. Event 4663 identifies use of an audited access right rather than a generic access-denied event. Event 4670 depends on applicable auditing; not every permission change is recorded.

In account-change events, Subject fields identify the actor or initiating security context; Target fields identify account/group acted upon. In membership events MemberSid may identify the added/removed member while TargetSid identifies the group. Do not confuse actor with target, treat EventID alone as an attack, or join host-local logon IDs across computers. For all event-specific fields, policy subcategories, sample XML and retention, see [Chapter 17 logging](../../logging/docs/logging.md) and [Chapter 18 collection](../../collection/docs/collection-complete.md).

### 11.3 Optional inspect-only: find local lab account changes

Run with authorized Security log read permission, after Part 7 and before normal retention expires. If you did not perform the local lab, skip rather than generating unrelated account changes. Record whether actual audit policy was enabled; inspect it read-only using auditpol, local policy and applicable GPO. Do not enable every audit category for a beginner test.

```powershell
auditpol.exe /get /category:*
Get-WinEvent -ListLog Security |
    Select-Object LogName,IsEnabled,RecordCount,LogMode,MaximumSizeInBytes
```

Use the original lab variables if available. The query is bounded by time and ID. Use named XML fields rather than string regex on the rendered message, which is localized and often ambiguous.

```powershell
$labSids = @($reader.SID.Value,$control.SID.Value,$viewers.SID.Value)
$ids = 4720,4722,4725,4726,4731,4732,4733,4734,4738,4781
try {
    $events = @(Get-WinEvent -FilterHashtable @{
        LogName='Security';ProviderName='Microsoft-Windows-Security-Auditing'
        Id=$ids;StartTime=$labStart;EndTime=(Get-Date)
    } -MaxEvents 500 -ErrorAction Stop)
    foreach ($e in $events) {
        $fields = @{}
        $xml = [xml]$e.ToXml()
        foreach ($d in $xml.Event.EventData.Data) {
            if ($d.Name) { $fields[[string]$d.Name] = [string]$d.'#text' }
        }
        if ($labSids -contains $fields['TargetSid'] -or
            $labSids -contains $fields['TargetUserSid'] -or
            $labSids -contains $fields['MemberSid']) {
            [pscustomobject]@{
                TimeUtc=$e.TimeCreated.ToUniversalTime()
                Host=$e.MachineName; EventId=$e.Id; RecordId=$e.RecordId
                Actor=$fields['SubjectUserName']; ActorSid=$fields['SubjectUserSid']
                Target=$fields['TargetUserName']; TargetSid=$fields['TargetSid']
                TargetUserSid=$fields['TargetUserSid']; MemberSid=$fields['MemberSid']
                SubjectLogonId=$fields['SubjectLogonId']
            }
        }
    }
} catch {
    if ($_.FullyQualifiedErrorId -like 'NoMatchingEventsFound*') {
        'No matches observed within this bounded query; check policy, source and retention'
    } else { throw }
}
```

The query may return no selected rows if the source filter matches other accounts but not the test SIDs. Treat the result as “observed/no selected match within the query,” not “no account change.” MaxEvents can exclude older records if more than 500 events match. On a busy system use smaller time windows, preserve actual query completeness and avoid exporting other users' data. Depending on schema, target SID may be in an event-specific field; inspect native XML and adjust correctly. For enabling auditing and matching specific records, continue to [the account-management audit exercise](../../logging/docs/logging.md#62-ad-accounts-computers-and-groups).

### 11.4 Read-only privileged-group review report

The Part 10 group query lists actual direct memberships with Known, KnownEmpty and Unknown states. For a machine inventory, collect only data approved for the investigation. Use a real host identity, exact SID, UTC and error state. Never export password verifiers, credential material, private keys or protected account databases.

```powershell
$now = [datetime]::UtcNow
$userReport = Get-LocalUser -ErrorAction Stop | ForEach-Object {
    [pscustomobject]@{
        Host=$env:COMPUTERNAME
        CollectedUtc=$now
        Name=$_.Name
        SID=$_.SID.Value
        Enabled=$_.Enabled
        PasswordLastSet=$_.PasswordLastSet
        AccountExpires=$_.AccountExpires
        LastLogon=$_.LastLogon
        State='KnownAccountRecord'
    }
}
$userReport | Format-Table Host,Name,SID,Enabled,State -AutoSize
# Only if approved: export structured objects to a new protected report path,
# not to a public repository or log containing secrets.
# $userReport | Export-Csv -LiteralPath <approved-new-file> -NoTypeInformation -Encoding UTF8
```

Failure of the read is visible; it is not converted to an empty list. LastLogon and PasswordLastSet are not complete proof of inactivity. Group inventory from Part 10 and token inspection from Part 3 answer different questions. For automation that collects members from many hosts, define expected hosts, permissions, timeouts, stale results, error states and report access; reuse [PowerShell automation and reliable reports](../../powershell/docs/powershell-complete.md#part-12-automation-scheduled-execution-and-reliable-reports).

### 11.5 Security review without confusing legitimate administration with misuse

| Observation | First verification |
|---|---|
| New local or domain account | Owning authority, change approval, SID, creation time and enabled state |
| Unexpected privileged membership | Direct/nested member, group scope, approving owner and fresh token/runtime evidence |
| User rights change | Exact right and target SID, policy owner, before/after and applicable event |
| Service starts as unexpected account | Compare configured principal, service SID, actual runtime identity and workload evidence |
| Unexpected ownership/DACL change | Exact object, before/after descriptor, actor and authorized maintenance |
| SIDHistory change | Approved migration, actual historical SID, trust filtering and matching directory records |
| Disabled account with continued access | Determine old session/token/ticket/handle, originating resource and revocation procedure |

Defensive review proceeds from state and verified evidence. Do not generate privileged memberships or take control of real accounts to test a detection. Credential-theft mechanisms, authentication hardening and protocol-specific evidence belong to [Authentication](../../authentication/docs/authentication-complete.md) and [Host security](../../security/docs/security-complete.md). The actual chapter-04 test is intentionally low privilege and only synthetic local data.

## 12. Verification, troubleshooting and next steps

### 12.1 Command and console map

| Need | GUI | PowerShell/native commands |
|---|---|---|
| Local users/groups | lusrmgr.msc / Computer Management | Get/New/Set-LocalUser, Get/New-LocalGroup, Get/Add/Remove-LocalGroupMember, net user/localgroup |
| Directory accounts/groups | ADUC (dsa.msc), ADAC (dsac.exe) | Get-ADUser, Get-ADGroup, Get-ADGroupMember, Get-ADPrincipalGroupMembership |
| Effective process token | Approved Process Explorer identity/security view | whoami /all, WindowsIdentity/WindowsPrincipal for current context |
| Local session/profile | System Properties > User Profiles, Task Manager Users | query user, Win32_LogonSession, Win32_UserProfile |
| Effective policy | secpol.msc, Group Policy Results | net accounts, secedit /export, gpresult /scope computer /r |
| File ACL/owner | Explorer > Security > Advanced > Effective Access | Get-Acl, Set-Acl, icacls, takeown for approved owner changes |
| Service/task identity | services.msc, taskschd.msc | sc.exe qc/qsidtype/sdshow, Win32_Service, Get-ScheduledTask.Principal |
| Share and remote sessions | Shared Folders, server administration | Get-SmbShareAccess, Get-SmbSession, Get-SmbOpenFile |
| Audit settings/evidence | Event Viewer, Local Security Policy, GPMC | auditpol /get, Get-WinEvent, wevtutil |

Use [Chapter 03 command discovery](../../powershell/docs/powershell-complete.md#111-find-every-command-available-to-your-windows-installation) to see exact installed parameter sets and core pipeline operations. Each role's later chapter owns its implementation, detailed event enablement and verification.

### 12.2 Troubleshoot by the first failing boundary

```mermaid
flowchart TD
    A["Access or startup failure"] --> B{"Correct account and authority?"}
    B -->|No| I["Resolve qualified name and SID"]
    B -->|Yes| C{"Successful intended logon?"}
    C -->|No| J["Check state, credential flow, logon rights and policy"]
    C -->|Yes| D{"Correct effective token/context?"}
    D -->|No| K["Check fresh token, groups, UAC, impersonation"]
    D -->|Yes| E{"Requested operation permitted by applicable resource checks?"}
    E -->|No| L["Inspect DACL, inheritance, owner, MIC and share rules"]
    E -->|Yes| F{"Workload / path / other requirements satisfied?"}
    F -->|No| M["Inspect application, service, file/path and network"]
    F -->|Yes| G["Verify the actual result and evidence"]
```

| Symptom | Common explanation | First action |
|---|---|---|
| Same name, different access | Different SID/authority or filtered/full token | whoami /user and /groups in actual contexts |
| New group membership ignored | Existing token/session/ticket | Fresh relevant sign-in, verify token; check remote session |
| Old access remains after DACL change | Existing handle retains granted rights | Test new open; handle/session lifecycle under approved policy |
| Deny appears inconsistent | ACE order, requested bits, deny-only groups or other policy | Inspect ordered ACEs, exact operation and token |
| Can edit file but not create folder | File Write differs from directory AddFile/AddSubdirectory | Inspect both object and parent |
| Can read but cannot delete | DELETE and parent DELETE_CHILD, open handles and share rules | Inspect requested rights and actual open state |
| Privilege present but operation fails | Disabled, missing applicability, integrity or object restriction | Inspect privilege state and correct operation API |
| Local file works, UNC denied | Separate network identity/share check | Inspect resource server session, share ACL and file ACL |
| Service logon fails | Account state, configured logon, policy, credentials or incompatible workload | Inspect StartName, applicable logon rights and service startup evidence |
| Task finishes but no report | Principal, working directory or app error | Compare task identity, result and produced file |
| Domain account can't be edited through delegation | Protected object, wrong OU, missing scoped permission | Verify actual membership, DACL and delegation |
| SID displayed rather than name | Deleted principal, unreachable authority or name translation failure | Preserve SID, verify authority, don't delete unresolved ACE blindly |
| Event absent | Policy disabled, wrong host/provider/ID/window, SACL missing, retention or collection loss | Verify source state, then audit and delivery path |

### 12.3 Acceptance checklist

Record actual observations privately using the course lab worksheet. Static documentation checks do not prove runtime success.

- [ ] Explain account vs credential vs token vs profile, local/domain names and SID.
- [ ] Inventory local users and groups by SID and distinguish a missing result from denied read.
- [ ] Compare LabReader and LabControl in actual fresh ordinary sessions.
- [ ] Compare ordinary/elevated administrator token without weakening UAC.
- [ ] Read local/effective user-right policy and understand present vs enabled privileges.
- [ ] Explain DACL vs SACL vs null/empty DACL, ACE order, integrity and owner.
- [ ] Verify read allowed/write denied for LabReader and read denied for LabControl on synthetic NTFS file.
- [ ] Restore one-file DACL test; optionally verify existing-handle and fresh-token boundaries.
- [ ] Verify rename retains SID and disable/enable does not recreate identity.
- [ ] Remove only recorded test identities/folder and preserve evidence.
- [ ] Inspect service/task configured identity without starting/stopping production.
- [ ] Later: inspect actual AD group scopes and membership, authorized gMSA host validation and protected identities; test resource and network identity separately.
- [ ] Later: match observed account changes on authority to audit record and collector using the correct event schema/fields.

### 12.4 Official references

- [Local accounts](https://learn.microsoft.com/en-us/windows/security/identity-protection/access-control/local-accounts) · [Security identifiers](https://learn.microsoft.com/en-us/windows/win32/secauthz/security-identifiers) · [Windows authentication architecture](https://learn.microsoft.com/en-us/windows-server/security/windows-authentication/windows-authentication-architecture)
- [LocalAccounts cmdlets](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.localaccounts/) · [net user](https://learn.microsoft.com/en-us/windows-server/administration/windows-commands/net-user) · [whoami](https://learn.microsoft.com/en-us/windows-server/administration/windows-commands/whoami)
- [Access tokens](https://learn.microsoft.com/en-us/windows/win32/secauthz/access-tokens) · [Restricted tokens](https://learn.microsoft.com/en-us/windows/win32/secauthz/restricted-tokens) · [UAC](https://learn.microsoft.com/en-us/windows/security/identity-protection/user-account-control/how-user-account-control-works) · [Mandatory integrity control](https://learn.microsoft.com/en-us/windows/win32/secauthz/mandatory-integrity-control)
- [Privilege constants](https://learn.microsoft.com/en-us/windows/win32/secauthz/privilege-constants) · [secedit export](https://learn.microsoft.com/en-us/windows-server/administration/windows-commands/secedit-export) · [Deny log on as a service](https://learn.microsoft.com/en-us/windows/security/threat-protection/security-policy-settings/deny-log-on-as-a-service)
- [Security descriptors](https://learn.microsoft.com/en-us/windows/win32/secauthz/security-descriptors) · [DACLs and ACEs](https://learn.microsoft.com/en-us/windows/win32/secauthz/dacls-and-aces) · [AccessCheck](https://learn.microsoft.com/en-us/windows/win32/secauthz/how-dacls-control-access-to-an-object) · [Order of ACEs](https://learn.microsoft.com/en-us/windows/win32/secauthz/order-of-aces-in-a-dacl) · [icacls](https://learn.microsoft.com/en-us/windows-server/administration/windows-commands/icacls)
- [Service user accounts](https://learn.microsoft.com/en-us/windows/win32/services/service-user-accounts) · [LocalService](https://learn.microsoft.com/en-us/windows/win32/services/localservice-account) · [Service security and rights](https://learn.microsoft.com/en-us/windows/win32/services/service-security-and-access-rights)
- [AD security groups](https://learn.microsoft.com/en-us/windows-server/identity/ad-ds/manage/understand-security-groups) · [Manage gMSAs](https://learn.microsoft.com/en-us/windows-server/identity/ad-ds/manage/group-managed-service-accounts/group-managed-service-accounts/manage-group-managed-service-accounts) · [Protected accounts](https://learn.microsoft.com/en-us/windows-server/identity/ad-ds/plan/security-best-practices/appendix-c--protected-accounts-and-groups-in-active-directory)
- [Advanced audit policy settings](https://learn.microsoft.com/en-us/windows-server/identity/ad-ds/plan/security-best-practices/advanced-audit-policy-configuration) · [4732 membership event](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/event-4732) · [4723 password change](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/event-4723)

**Next:** continue to [05 Windows services](../../services/docs/services-complete.md), where we follow a service from registration and startup to a verified operation. Return to Parts 9–10 after the domain exists. [Numbered Chapter 04 guide](../../04-accounts/README.md) · [Windows course map](../../overview/docs/overview-complete.md#reading-order).
