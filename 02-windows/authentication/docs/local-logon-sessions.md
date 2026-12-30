# 11.01 — Local sign-in, LSA, logon sessions, tokens and cached domain sign-in

[← 11.00 Authentication foundation](authentication-complete.md) · [Chapter guide](../../11-authentication/README.md) · [11.02 Kerberos →](kerberos-ticket-lifecycle.md)

**Lab:** Windows 11 Pro/Enterprise or Server 2022/2025 with console access, a disposable local standard user and separate administrator. Start without a domain. Read [02 Internals](../../internals/docs/internals-complete.md) and [04 Accounts](../../accounts/docs/accounts-complete.md). Live validation pending.

## 1. A sign-in is more than a password check

Before touching Kerberos, ask four questions: who collects the credential? Who checks the claimed identity? Who constructs the local security context? Who owns the resource whose permissions will be checked?

```mermaid
sequenceDiagram
    participant U as User at secure desktop
    participant L as LogonUI / credential provider
    participant W as Winlogon
    participant A as LSA in LSASS
    participant S as Local SAM authority
    participant K as Kernel / token
    U->>L: Select local user and authenticate
    L->>W: Serialized credential
    W->>A: Logon request through security APIs
    A->>S: Validate local account and policy
    S-->>A: Validation result
    A->>A: Establish logon session (LUID)
    A->>K: Create primary access token
    W->>K: Launch user initialization/shell
    K-->>U: Desktop and authorized user processes
```

This is a conceptual password-based interactive path, not every function invocation. Credential providers serialize credential input for the appropriate authentication package; they are not the account authority. Winlogon coordinates secure sign-in/lock interactions. LSA (Local Security Authority), hosted within LSASS, coordinates authentication packages and local security policy. The SAM is the local account database. The kernel uses tokens in access checks. Userinit/profile loading and the shell follow successful interactive initialization; a valid credential can still fail to yield a usable desktop if a profile or shell fails.

| Process/service/component | Its responsibility | Inspection (read-only) |
|---|---|---|
| winlogon.exe | Coordinates interactive sign-in per relevant session | Get-Process winlogon |
| LogonUI.exe | Credential tile UI while needed | Transient process, do not terminate |
| lsass.exe | LSA security processing and authentication packages | Get-Process lsass; security configuration |
| SamSs (Security Accounts Manager) | Local SAM-related service | Get-Service SamSs |
| ProfSvc | User Profile Service | Get-Service ProfSvc |
| userinit.exe / explorer.exe | Initialize user session / default desktop shell on applicable GUI builds | Get-Process; profile/user logs |

On Server Core there may be no Explorer shell. Services, scheduled tasks and network logons can create logon sessions without interactive desktop UI. No need to access LSASS memory or protected registry data to study these components.

```powershell
Get-Process -Name winlogon,lsass,LogonUI,explorer -ErrorAction SilentlyContinue |
    Select Name,Id,SessionId
Get-Service SamSs,ProfSvc
Get-LocalUser | Select Name,Enabled,SID,LastLogon
Get-LocalGroup | Select Name,SID
```

Get-LocalUser applies to members/workstations; a domain controller does not provide the same independent local-user SAM administration. See [AD DS](../../active-directory/docs/directory-engine-ldap.md). A .\name sign-in selects local authority; DOMAIN\name or an appropriate domain UPN identifies a domain principal. Identical names are not identical SIDs.

## 2. Session, token, desktop session and credential are different

A successful authentication package creates an LSA logon session with a locally unique logon ID (LUID). Tokens reference that logon session. Multiple processes/threads can use tokens referring to it. A session remains while referenced; signing out does not prove every token reference immediately disappears. A Windows interactive session ID (e.g. 1) organizes desktops/processes, not the LUID. A user profile is a filesystem and registry environment, not an authentication authority.

```mermaid
flowchart TD
    A["Signed-in identity and authority"] --> B["LSA logon session: LUID"]
    B --> C["Primary token: user SID, groups, privileges"]
    B --> D["Other token referencing same logon session"]
    C --> E["Process 1"]
    C --> F["Process 2"]
    D --> G["Thread impersonation where applicable"]
    E --> H["Object access check"]
    F --> H
    G --> H
    I["Resource DACL, mandatory integrity, applicable policy"] --> H
```

| Identifier | Scope and meaning |
|---|---|
| SID | Account/group identity from an authority |
| Logon ID / AuthenticationId (LUID) | Specific local LSA session, compare within same host and boot |
| SessionId | Windows console/RDS interactive session number |
| PID | Process ID on this host at a point in time, can be reused |
| Token groups | Effective group list and attributes at token creation; membership changes can require a fresh logon |
| Privileges | System capabilities, may be disabled, enabled or absent |
| Integrity level | Mandatory integrity label, distinct from discretionary permissions |
| Logon GUID | Optional correlation identifier; zero/unavailable on some paths |

The primary token is used for process identity. A thread can impersonate a client using an impersonation token: anonymous, identification, impersonation and delegation levels reflect what can be done with the security context. Local impersonation doesn't automatically enable a remote double-hop. UAC elevation can use a linked elevated token for an admin; it does not turn an ordinary user into an administrator unless approved admin credentials/authority are used. An elevated process may also start under a different account. See [04 Accounts](../../accounts/docs/accounts-complete.md) for ACL evaluation.

### 2.1 Terminal inspection

```powershell
whoami.exe
whoami.exe /user
whoami.exe /groups
whoami.exe /priv
whoami.exe /logonid
whoami.exe /all
whoami.exe /upn
query.exe user
query.exe session
Get-Process -Id $PID | Select Name,Id,SessionId
[System.Security.Principal.WindowsIdentity]::GetCurrent() |
    Select Name,AuthenticationType,IsAuthenticated,ImpersonationLevel,User
```

`whoami /user` returns current token SID, not all identities of the logged-in operator. `/groups` includes attributes (enabled/deny-only etc.); `/priv` lists privileges and status; `/logonid` displays a logon SID (not the numeric Security LogonId field); `/all` combines selected token data. `/upn` may fail for a local user. query user and session enumerate interactive sessions, not every LSA logon. The .NET name/authentication type describes the current Windows identity, not every remote authentication protocol.

## 3. Logon types: explain which component requested the token

Security 4624/4625 identify the logon operation, not necessarily physical presence. Types are Microsoft event semantics; some paths generate additional logon events and type 0 may be system context.

| Type | Name | Typical requester | What it doesn't prove |
|---|---|---|---|
| 2 | Interactive | Winlogon; console or interactive credentialed process | User physically at keyboard |
| 3 | Network | SMB/HTTP integrated/RPC etc. | Full desktop or local password entry |
| 4 | Batch | Scheduled task running appropriate account using batch logon | Every task runs under type 4 |
| 5 | Service | SCM starting service under configured account | Service is healthy |
| 7 | Unlock | Unlock of interactive session | Newly created desktop |
| 8 | NetworkCleartext | Package receives clear-form password; carrier may be TLS | Password crossed network in plaintext |
| 9 | NewCredentials | New logon with existing local identity and alternate outbound credentials | Alternate credentials already validated remotely |
| 10 | RemoteInteractive | RDP/Terminal Services session | A preceding type 3 is the actual desktop |
| 11 | CachedInteractive | Cached domain logon | DC online and current password checked |
| 12 / 13 | CachedRemoteInteractive / CachedUnlock | Internal cached variants | Common on all systems |

Rights (SeInteractiveLogonRight, SeNetworkLogonRight, SeBatchLogonRight, SeServiceLogonRight, SeRemoteInteractiveLogonRight and corresponding deny rights) are separate from password correctness. A requested type may fail with STATUS_LOGON_TYPE_NOT_GRANTED. Account rights can be governed by GPO; inspect effective configuration, do not broadly assign all rights. See [Group Policy](../../active-directory/docs/group-policy.md).

## 4. Labs from local user to domain member

### 4.1 Create one local standard user and compare sessions

On a disposable non-DC VM only, administrator shell:

```powershell
$name = 'LabAuth-' + [guid]::NewGuid().ToString('N').Substring(0,8)
$pw = Read-Host 'Unique temporary lab password' -AsSecureString
$local = New-LocalUser -Name $name -Password $pw -Description 'Handbook authentication lab'
Get-LocalUser -Name $name | Select Name,Enabled,SID
$users = Get-LocalGroup -SID 'S-1-5-32-545'
if (-not (Get-LocalGroupMember -Group $users | Where-Object SID -eq $local.SID)) {
    Add-LocalGroupMember -Group $users -Member $local
}
```

Check whether creation already resolved group membership; if already a member, do not add again. Keep separate administrator console available. Record the generated local name/SID and start time. Sign in at a separate VM console as .\generated-name; observe `whoami /user`, `/groups`, `/priv`, `/all`. Open another PowerShell process and compare SID and session. Lock/unlock the test desktop. Sign out from the test user when finished, using separate admin shell for logs and cleanup.

```powershell
$since = (Get-Date).AddHours(-1)
Get-WinEvent -FilterHashtable @{LogName='Security';Id=4624,4625,4634,4647,4800,4801;StartTime=$since} -MaxEvents 100 |
    Select TimeCreated,Id,RecordId,MachineName
```

Audit Logon/Logoff and Other Logon/Logoff Events as needed; [11.06](authentication-evidence.md) explains filters. Expect 4624 type 2 for initial console sign-in and possible lock/unlock/logoff evidence depending on policy/runtime. This does not establish a Kerberos TGT. Delete only your exact user after sign-out using `Remove-LocalUser -SID $local.SID` (if kept in admin session). The user profile may remain; review the exact lab profile and remove via supported profile management only if needed, not by deleting arbitrary folders.

### 4.2 RunAs, alternate outbound credentials and elevation

`runas.exe /?` lists supported modes. On isolated member, use the existing disposable local user from previous exercise:

```powershell
# Substitute exact generated local username, type its password at the prompt.
# runas.exe /user:.\LabAuth-xxxxxxxx "cmd.exe /k whoami /all"
```

RunAs (Secondary Logon service) normally starts a process under another user, unlike UAC elevation of current administrator. `/profile` loads profile (default), `/noprofile` skips profile load, `/netonly` uses a different identity only for outbound credentials; local whoami still reports original identity. It can create type 9 and explicit-credential events without proving outbound success. `/savecred` persists credentials and is not part of this lab; avoid it. `/smartcard` uses compatible smart-card credentials where supported. Prefer ordinary test accounts, not privileged alternate credentials.

| Situation | Read-only check |
|---|---|
| Local standard process | whoami /all |
| UAC elevated process | Compare account SID and integrity/privilege attributes |
| Alternate account process | Compare whoami /user to original shell |
| Outbound authentication | Check destination's logon and actual service outcome, not only local shell |

## 5. Domain interactive and cached sign-in

After joining CL01 using [10.00 AD lab](../../active-directory/docs/active-directory-complete.md), an online domain session typically involves DC locator, domain policy and Kerberos or another appropriate authentication path. Machines have their own trust/secure channel; the domain is the account authority. Offline cached domain sign-in uses permitted local verification information for previously successful domain sign-ins; this is not a reusable Kerberos ticket, not Credential Manager and not a copy of the AD database. It cannot prove current DC account state or issue fresh domain tickets. Cached identity/policy can differ from current directory.

```mermaid
flowchart TD
    U["DOMAIN user selects sign-in"] --> D{"DC reachable and usable?"}
    D -->|Yes| A["Validate with domain authority"]
    D -->|No| C{"Eligible cached interactive verifier?"}
    C -->|Yes| O["Local offline sign-in"]
    C -->|No| F["Sign-in fails"]
    A --> T["Local token; domain resources separately authenticate"]
    O --> T
```

Policy: Computer Configuration → Windows Settings → Security Settings → Local Policies → Security Options → Interactive logon: Number of previous logons to cache (in case domain controller is not available). Inspect effective policy with gpresult; do not set zero on a laptop without recovery access/impact review. An offline sign-in is different from workstation unlock using an existing session.

**Optional isolated experiment:** CL01 has a previously successfully signed-in ordinary domain lab user and an independent tested local admin. From console, sign out, disconnect only CL01's private lab NIC via hypervisor (do not disconnect remote management), then attempt the approved domain sign-in. Record whether cached logon succeeds according to actual settings. Do not change policy or password to force a result. Compare 4624/logon type, DC event presence and `klist` in that current session. Reconnect virtual NIC and verify network/DC locator, log off/on and test expected resource access. Never perform on a shared endpoint.

```powershell
whoami.exe /user
$env:LOGONSERVER
klist.exe
nltest.exe /dsgetsite
nltest.exe /dsgetdc:lab.example
```

LOGONSERVER is useful context, not proof the current specific request reached that DC. Cached sign-in, cached tickets, saved credentials, SSO and persistent SMB sessions have distinct lifetimes.

**Check yourself:** why can the same SID have multiple LUIDs? Why is a type 3 network logon not an interactive desktop? Why may cached logon succeed while a password reset on the DC has not been checked locally?

**References:** [Windows credentials processes](https://learn.microsoft.com/en-us/windows-server/security/windows-authentication/credentials-processes-in-windows-authentication) · [LSA logon sessions](https://learn.microsoft.com/en-us/windows/win32/secauthn/lsa-logon-sessions) · [4624 fields](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/event-4624) · [whoami](https://learn.microsoft.com/en-us/windows-server/administration/windows-commands/whoami)

[← 11.00 Foundation](authentication-complete.md) · [11.02 Kerberos →](kerberos-ticket-lifecycle.md)
