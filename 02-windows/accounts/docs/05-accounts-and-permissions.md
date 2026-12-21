# Users, groups and permissions

[Tokens and rights](06-tokens-and-rights.md)

> **Status:** draft · **Last tested:** pending Windows lab · **Applies to:** Windows Server 2022 and Windows 11

## Goal

Create local identities and design group-based access for a file server and a managed service.

## Prerequisites

- One workstation or member server for local users, with AD required only for the later exercises.
- [Windows lab overview](../../overview/docs/00-index.md) and [First Windows event](../../logging/docs/README.md#21-find-your-first-windows-event) and [audit policy](../../logging/docs/README.md#31-decide-which-actions-to-audit).

## Steps

At sign-in `.\Priya` selects the local machine. `LAB\Priya` selects the LAB domain. `priya@lab.example` is a UPN [user principal name, a directory sign-in name]. Matching passwords or display names cannot make two identities the same. Permissions store a SID [security identifier]. Recreating a deleted Priya produces a different SID and can leave unresolved numbers on old files.

### 1. Identify the authority

| Identity | Responsibility |
|---|---|
| Local user | SAM [local account database] of one workstation or member server. No centralized password synchronization by default. A DC does not offer normal member-style local user management. |
| Domain user | AD DS object replicated among DCs. Sign-in to members depends on account and host policy. |
| Microsoft account | Personal online identity that can sign in to a client. |
| Microsoft Entra user | Identity in a cloud tenant [organization's cloud directory]. May be cloud-only or synchronized from AD. Device registration, Entra join and traditional domain join are separate states. |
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

Use **AGDLP** [Accounts → Global → Domain Local → Permissions]. Add Priya to `GG_ReportReaders`, nest that in `DL_FS01_Reports_Read`, grant the latter read on share and folder. For multiple domains insert a universal group between global and domain local groups. Review direct and nested membership. The [AD lab](../../active-directory/docs/09-active-directory.md) creates these groups.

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

- Continue with [Storage, file systems and SMB](../../storage/docs/06-storage-and-shares.md).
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
