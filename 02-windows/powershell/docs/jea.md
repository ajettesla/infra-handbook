# Just Enough Administration (JEA): delegated PowerShell administration

**Chapter 03 · Further study 03.02 — PowerShell**

[Main lesson](powershell-complete.md) · [Course map](../../overview/docs/overview-complete.md#reading-order) · [← Previous further study](dsc.md) · [Next further study →](runspaces.md)

**Implementation project** · isolated domain-joined Windows Server member VM, Windows PowerShell 5.1 · expanded writing pass · live test pending

JEA lets a user authenticate and execute only a defined set of administrative operations under a controlled endpoint. It is not a replacement for AD group design, authorization, auditing, or patching. Read [PowerShell language and engine](powershell-complete.md#13-powershell-execution-architecture-terminal-host-engine-and-os).

## 1. Execution and trust model

**JEA separates access, available commands and execution identity.**

```mermaid
flowchart TD
    A["Support user"] -->|"WinRM and Kerberos"| B["Named PowerShell endpoint"]
    B --> C{"Endpoint ACL permits connection?"}
    C -->|No| X["Deny"]
    C -->|Yes| D["RoleDefinitions map group membership"]
    D --> E["Role capability file"]
    E --> F["Restricted commands and parameters"]
    F --> I["Run-as identity and resource ACL"]
    I --> R["Command result or denial"]
    R --> L["Protected transcript and event logs"]
```

A session configuration (.pssc) describes transport endpoint behavior, identity and roles. A role capability (.psrc) is placed under a module's RoleCapabilities directory and defines visible commands, aliases, providers, functions and allowed parameters. Roles combine across group membership; test the union of permissions. A virtual account is temporary and by default highly privileged (especially on domain controllers); never casually deploy JEA on a DC. A gMSA is an alternative for designed network-resource access, with separate delegation and logging requirements. Restrict command exposure and run-as rights independently.

JEA is not a safe place to expose arbitrary script blocks, unchecked file paths, module import, executable launch, generic process/registry modification, or unrestricted parameters that can act as code. Do not expose wildcard cmdlet sets. A permitted wrapper should validate input and use an explicit fixed operation.

### 1.1 Four distinct authorization decisions

The connecting identity must authenticate to WinRM. The endpoint security descriptor must allow access. Session role mapping selects command exposure. Finally, the effective run-as identity needs the exact resource rights required by each authorized operation. Satisfying one of these decisions does not imply the others. Endpoint permission should not be confused with local Administrators membership.

```mermaid
sequenceDiagram
    participant U as Connecting user
    participant W as WinRM
    participant E as Named endpoint
    participant R as Role capability
    participant O as OS resource
    U->>W: Authenticate with domain identity
    W->>E: Check endpoint connection permission
    E->>R: Resolve matching roles and allowed commands
    R-->>E: Fixed allowed operation
    E->>O: Invoke under designated run-as identity
    O-->>E: Access check and result
    E-->>U: Serialized result or denial
```

| Identity option | Appropriate question |
|---|---|
| Connecting user | Does the user already have the required local/remote rights? |
| Virtual account | Is a temporary local identity sufficient, with explicitly limited local group membership? |
| gMSA | Does a designed domain-managed service identity need remote resource access? |
| Fixed privileged account | Not a general default; shared high privileges harm accountability |

Virtual accounts are ephemeral local accounts for eligible member machines; their default rights differ on DCs. Specifying local groups limits their default administrative membership. Network resources may see the computer account for a local virtual account; don't assume the connecting user's Kerberos ticket is forwarded. gMSA requires AD support and delegated access (later accounts and AD chapters) and shared identity logs must still tie each action to the connecting user. JEA cannot protect against an existing local admin who can modify endpoint files.

| File/configuration | Contains |
|---|---|
| .psrc role capability | Visible cmdlets/aliases/functions/external commands/providers and trusted definitions |
| .pssc session configuration | SessionType, language mode, run-as settings, role definitions and transcript directory |
| .psm1 / .psd1 | Trusted module code and metadata, where roles are discoverable |
| Registered endpoint | WinRM/PowerShell configuration and access permission |
| Transcript/event records | Evidence of the connected user, commands/session and execution context if recorded |

## 2. Build the lab identity and preflight

Use JEA01 member VM, LAB domain (substitute your actual NetBIOS name), dedicated domain group LAB\GG_JEA_LabOperators containing a nonadmin test account, and a separate administrator. Create group in the lab OU through AD Users and Computers or approved AD tooling. Do not add test user to local Administrators or Remote Management Users unless separately needed. Confirm normal admin access via console. Endpoint registration can restart WinRM and affect existing sessions; use isolated VM.

```powershell
$PSVersionTable
Get-Service WinRM
Test-WSMan localhost
Get-PSSessionConfiguration | Select Name,Permission
Get-Command New-PSRoleCapabilityFile,New-PSSessionConfigurationFile,Register-PSSessionConfiguration
```

If WinRM is not configured, Enable-PSRemoting -Force only on this approved lab member after inspecting current profile/listener/firewall. Review exact changes and preserve existing configuration for rollback. Use Kerberos over domain joined systems; do not add wildcard TrustedHosts or bypass identity verification.

### 2.1 Plan who can do what before registering

| Account/group | Expected role |
|---|---|
| Separate lab administrator | Create and remove endpoint, control module/configuration ACL and evidence |
| LAB\GG_JEA_LabOperators | Connection through named test endpoint and fixed clock-status wrapper only |
| JEA_LabReadOnly | Virtual run-as account membership, no admin membership |
| Separate unauthorized test user | Negative test; cannot connect |
| SYSTEM / admin evidence owner | Protect transcript/config and audit, not shared operator write access |

Map each row to actual AD identities from [Chapter 04](../../accounts/docs/accounts-complete.md) and [Chapter 10](../../active-directory/docs/active-directory-complete.md) before continuing. Check current WinRM and host profile/listeners using [14.03 WinRM](../../remote-management/docs/winrm-wsman.md) and apply the named endpoint in [14.07 delegated automation](../../remote-management/docs/delegated-automation.md). A role group can be valid but inaccessible due to endpoint ACL; a user can belong to more than one allowed group, which may broaden the union of visible commands. Do not grant membership in broad local groups simply to bypass negative tests.

```powershell
Get-PSSessionConfiguration | Select-Object Name,Permission
Get-Command New-PSRoleCapabilityFile -Syntax
Get-Command New-PSSessionConfigurationFile -Syntax
Get-Command Register-PSSessionConfiguration -Syntax
Get-Command Get-PSSessionCapability -Syntax
Get-LocalGroup | Select-Object Name,SID
```

This is a Windows PowerShell 5.1 member-server project; LocalAccounts can be missing in 32-bit Windows PowerShell on x64. No DC is used. Capture existing endpoint names, WinRM status and applicable listeners/firewall configuration before any registration.

## 3. Create least-privilege module and run-as group

The first exercise exposes only a fixed read-only W32Time status query. Create a unique local group with no added rights; configure virtual account to use that group rather than local Administrators. Ordinary authenticated service status reads should work; if not, inspect ACL and grant only requested service-query right in a separate reviewed exercise, not local admin.

```powershell
$localGroup = 'JEA_LabReadOnly'
if (Get-LocalGroup -Name $localGroup -ErrorAction SilentlyContinue) { throw 'Existing local group: stop' }
if (Get-PSSessionConfiguration -Name HandbookLab -ErrorAction SilentlyContinue) { throw 'Existing endpoint: stop' }
$moduleRoot = Join-Path $env:ProgramFiles 'WindowsPowerShell\Modules\HandbookJEA'
if (Test-Path -LiteralPath $moduleRoot) { throw 'Existing module: stop' }
if (Test-Path -LiteralPath 'C:\LabJEA') { throw 'Existing configuration folder: stop' }
New-LocalGroup -Name $localGroup -Description 'Dedicated lab JEA virtual account group' -ErrorAction Stop
$roleDir = Join-Path $moduleRoot 'RoleCapabilities'
New-Item -ItemType Directory -Path $roleDir -Force | Out-Null
New-Item -ItemType File -Path "$moduleRoot\HandbookJEA.psm1" | Out-Null
New-ModuleManifest -Path "$moduleRoot\HandbookJEA.psd1" -RootModule 'HandbookJEA.psm1' -ModuleVersion '1.0.0' -Author 'Handbook lab'
$roles = @(
    @{
        Name = 'Get-LabClockStatus'
        ScriptBlock = {
            Microsoft.PowerShell.Management\Get-Service -Name 'W32Time' |
                Microsoft.PowerShell.Utility\Select-Object Name,Status,StartType
        }
    }
)
New-PSRoleCapabilityFile -Path "$roleDir\HandbookLabClock.psrc" -VisibleFunctions 'Get-LabClockStatus' -FunctionDefinitions $roles
Get-Content "$roleDir\HandbookLabClock.psrc"
Get-Acl $moduleRoot | Format-List
```

Module directory and all role files must be administrator-controlled, not writable by users connecting to the endpoint. Name role uniquely to avoid ambiguous role lookup. The wrapper's script block is trusted administrator-authored code; the user gets no ability to change it or select another service. Inspect effective execution and transcript, not merely file contents.

### 3.1 Understand the role-capability command options

| Parameter/property | Meaning |
|---|---|
| `-Path` | Output exact .psrc under reviewed module RoleCapabilities folder |
| `-VisibleCmdlets` | Explicit cmdlet names or reviewed parameter restrictions |
| `-VisibleFunctions` | Names of functions exposed to connecting user |
| `-FunctionDefinitions` | Administrator-authored trusted function definitions |
| `-VisibleAliases` | Allowed alias exposure; verify resulting target |
| `-VisibleExternalCommands` | Native command exposure; generally avoid because parameter restriction is limited |
| `-VisibleProviders` | Exposed provider surface; avoid general file/registry visibility |
| `-ModulesToImport` | Approved module dependencies, version controls as supported |

Role capability files are configuration data, not a security sandbox for arbitrary functions. A role definition with an unrestricted process, shell, module import, filesystem or generic command evaluator can expose rights outside the intended operation. The fixed wrapper in this chapter returns only selected status properties. Review every parameter, positional/mandatory/default behavior, wildcard handling and output type. Restrict run-as rights separately. A versioned manifest and hashes are useful integrity records, but ACLs and change control determine who can modify them.

```powershell
Get-Item -LiteralPath (Join-Path $moduleRoot 'HandbookJEA.psd1') |
    Select-Object FullName,Length,LastWriteTimeUtc
Get-FileHash -LiteralPath (Join-Path $roleDir 'HandbookLabClock.psrc') -Algorithm SHA256
Get-Acl -LiteralPath $moduleRoot | Select-Object Owner,AccessToString
Get-Acl -LiteralPath (Join-Path $roleDir 'HandbookLabClock.psrc') | Select-Object Owner,AccessToString
```

Do not proceed if the module root existed first, if other users can modify the code/config, or if another module publishes an identically named role file. Read-only ACL inspection does not guarantee effective rights; verify actual nonadmin identity and inheritance with the account chapter and local ACL tools.

## 4. Create .pssc and register

```powershell
$root = 'C:\LabJEA'
if (Test-Path -LiteralPath $root) { throw 'Existing directory: stop' }
New-Item -ItemType Directory -Path $root -ErrorAction Stop
# Only this new lab folder: remove inherited access, grant SYSTEM and Administrators.
# SIDs avoid localized built-in group names.
icacls.exe $root /inheritance:r /grant:r '*S-1-5-18:(OI)(CI)F' '*S-1-5-32-544:(OI)(CI)F'
if ($LASTEXITCODE -ne 0) { throw 'Lab folder ACL update failed: inspect from console' }
$transcripts = Join-Path $root 'Transcripts'
New-Item -ItemType Directory -Path $transcripts -ErrorAction Stop | Out-Null
Get-Acl -LiteralPath $root | Select-Object Owner,AccessToString,AreAccessRulesProtected
Get-Acl -LiteralPath $transcripts | Select-Object Owner,AccessToString
$map = @{ 'LAB\GG_JEA_LabOperators' = @{ RoleCapabilities = 'HandbookLabClock' } }
$pssc = Join-Path $root 'HandbookLab.pssc'
New-PSSessionConfigurationFile -Path $pssc -SessionType RestrictedRemoteServer -RunAsVirtualAccount -RunAsVirtualAccountGroups $localGroup -RoleDefinitions $map -TranscriptDirectory $transcripts
Test-PSSessionConfigurationFile -Path $pssc
Get-Content $pssc
```

Before registration verify the new directory and inherited transcript ACL. Microsoft documents that automatic JEA transcript files are written by Local System, which requires read/write access; the connecting operator and the limited virtual-account group do not need direct transcript access. The lab ACL intentionally grants SYSTEM and Administrators on only the new dedicated root; review any remaining explicit ACEs and prove standard users cannot read/modify files. Do not loosen permissions to troubleshoot transcript creation. Use protected centralized collection where appropriate. Check current role group lookup using Get-ADGroup from a management host. Replace LAB with real lab NetBIOS name. RestrictedRemoteServer defaults to restricted session behavior and NoLanguage, and exposes a small required set of session commands.

```powershell
Register-PSSessionConfiguration -Name 'HandbookLab' -Path $pssc
Get-PSSessionConfiguration -Name 'HandbookLab' | Format-List *
Get-PSSessionCapability -ConfigurationName 'HandbookLab' -Username 'LAB\jeatest'
```

Substitute the actual test account; command lists show effective role capability. Inspect endpoint permission, connection identity and transcript. If registration requests restart, confirm only isolated lab. Do not replace Microsoft.PowerShell default endpoint.

### 4.1 Session configuration and registration options

| Option | Purpose |
|---|---|
| New-PSSessionConfigurationFile -SessionType RestrictedRemoteServer | Use the constrained session behavior and essential commands |
| -RunAsVirtualAccount / -RunAsVirtualAccountGroups | Temporary account and explicitly limited groups |
| -GroupManagedServiceAccount | Alternate designed service identity; mutually distinct run-as model |
| -RoleDefinitions | Map actual principal identities to role capabilities |
| -TranscriptDirectory | Automatic session transcript target where supported |
| Test-PSSessionConfigurationFile -Path | Validate file format, not full effective permissions |
| Register-PSSessionConfiguration -Name/-Path | Register named endpoint; potential WinRM restart |
| Get-PSSessionConfiguration -Name | Read registered endpoint and permission |
| Get-PSSessionCapability -ConfigurationName/-Username | Inspect effective command capability for a real identity |
| Unregister-PSSessionConfiguration -Name | Remove the specified endpoint, not global remoting |

For session configuration files, restricted language mode and a small default command set are part of the design; do not add a general shell or arbitrary script-execution capability. Get-PSSessionCapability checks available commands, but cannot prove all wrappers are safe or every resource access will succeed. Run tests from the actual connecting identity. If the expected endpoint already exists, stop instead of using Force. Test explicit permissions before registration and verify registered permission afterward. Endpoint configuration and role module are separate objects; backing file permission matters for both.

## 5. Test from another member client

Sign in as the nonadmin test user (fresh session after group change). In Windows PowerShell:

```powershell
$s = New-PSSession -ComputerName JEA01 -ConfigurationName HandbookLab -Authentication Kerberos
Invoke-Command -Session $s -ScriptBlock { Get-Command }
Invoke-Command -Session $s -ScriptBlock { Get-LabClockStatus }
Invoke-Command -Session $s -ScriptBlock { Get-Service -Name Spooler }
Invoke-Command -Session $s -ScriptBlock { Get-ChildItem C:\ }
Remove-PSSession $s
```

Only fixed wrapper and necessary infrastructure commands should be exposed. The last two attempts should be denied/unrecognized; they are non-destructive negative tests. Also try connecting using a separate account not in the role group: endpoint access should fail. Verify the operator cannot access the normal admin endpoint just because JEA works. If any negative test unexpectedly succeeds, unregister test endpoint and review role intersections, module collision, parameters and endpoint ACL. On JEA01:

```powershell
Get-ChildItem C:\LabJEA\Transcripts -File -Recurse |
    Select Name,Length,LastWriteTime
Get-WinEvent -LogName 'Microsoft-Windows-WinRM/Operational' -MaxEvents 20
Get-WinEvent -ListLog '*PowerShell*' | Select LogName,RecordCount
```

Transcript should associate connecting user and commands; role execution may be under virtual identity. Treat logs as sensitive, require retention and secure write access. Correlate with authentication and endpoint registration changes. No credentials in transcript examples.

### 5.1 Verification matrix: positive and negative tests

Use a **fresh, approved test session** for each identity; membership/token changes may not affect an already authenticated session. Retain only private sanitized evidence. For denied commands, expect no success result and appropriate command-not-found/authorization error; do not infer the exact error text is identical across versions.

| Test | Expected result | Evidence |
|---|---|---|
| Test-WSMan server | Management transport responds | Server/transport identity, not authorization |
| Operator -> HandbookLab | Connects with Kerberos | Session computer/configuration and user |
| Get-Command | Only intended role and necessary infrastructure | Compare effective command list |
| Get-LabClockStatus | Returns W32Time status | One fixed wrapper result |
| Get-Service -Name Spooler | Unavailable or denied | Error, no service query result |
| Get-ChildItem C:\ | Unavailable or denied | Error, no directory listing |
| Unauthorized user -> HandbookLab | Cannot connect | Connection denial and applicable logs |
| Operator -> normal admin endpoint | Denied unless independently authorized | Verify no unintended privileges |
| Operator -> role/module/transcript files | No modification rights | Actual ACL/effective access checks |
| Admin -> transcript | Approved reader can retrieve evidence | Time, connecting user, session correlation |

Close the session in a finally block even when a negative test raises a terminating error. For example, from the correct nonadmin account:

```powershell
$s = New-PSSession -ComputerName JEA01 -ConfigurationName HandbookLab -Authentication Kerberos -ErrorAction Stop
try {
    Invoke-Command -Session $s -ScriptBlock { Get-LabClockStatus } -ErrorAction Stop
    try {
        Invoke-Command -Session $s -ScriptBlock { Get-Service -Name Spooler } -ErrorAction Stop
        Write-Warning 'Unexpected exposure; stop and review endpoint'
    } catch {
        [pscustomobject]@{Test='Out-of-role command';Result='Error';ErrorId=$_.FullyQualifiedErrorId}
    }
} finally {
    Remove-PSSession -Session $s
}
```

An Error result alone is not enough: confirm the command was rejected because it was not exposed, rather than because the remote server was unavailable. Compare known permitted result in the same session and actual logs. If a disallowed operation succeeds, halt deployment and review role mapping/union, unexpected default commands, trusted wrapper implementation and run-as controls. Do not attempt increasingly powerful commands to "test" a questionable endpoint in production.

## 6. How to extend safely

Example constrained cmdlet capability syntax: VisibleCmdlets can have @{ Name='Get-Service'; Parameters=@{ Name='Name'; ValidateSet='W32Time','EventLog' } }. This limits the specified parameter values, but command invocation without the parameter may still expose broader results; a fixed wrapper is clearer. When granting a write action (e.g. restart a specific test service), grant the run-as local group appropriate service-specific rights, map a validated wrapper to a distinct role, and test a permitted operation and an out-of-scope operation before rollout. Do not give service-control rights to arbitrary services. Do not make default virtual account an administrator just to fix access denied. For an endpoint with remote network resource requirements, assess gMSA and Kerberos identity design; use separately reviewed least-privilege access, not CredSSP as a casual workaround.

Deployment: package role module signed/reviewed, verify file hashes, endpoint ACLs, module uniqueness and role intersections, test with actual nonadmin identities. Canary endpoint on a test host, maintain change-controlled versions, monitor transcripts and session configuration drift. Review every externally callable function for command injection [untrusted input being interpreted as executable code] and path/argument validation; never run Invoke-Expression on user strings.

### 6.1 Traceability and operational ownership

The connected user, the temporary run-as identity, WinRM listener and endpoint name are different evidence fields. Capture the connection time and endpoint, authorized group mapping, wrapper name, run-as design, protected transcript and resource-level evidence (e.g. SCM or Security events where enabled). PowerShell script-block, module and transcription records depend on configured policies and engine; absence of one event is not proof the action didn't occur. Correlate with [Windows logging](../../logging/docs/logging.md) and [collection](../../collection/docs/collection-complete.md). Treat transcripts as sensitive — keep evidence separate from user-writable script/output locations and verify retention.

A JEA rollout should change one authorized task at a time. Start with read-only workflow, prove denial of unrelated operations and validate transcript attribution. Only then design a scoped write operation with delegated rights on that exact resource, test ShouldProcess/parameter validation if applicable, and verify independent state. Keep a process for revoking group membership/endpoint access and reviewing effective roles before deploying a new version.

## 7. Troubleshooting and rollback

| Symptom | Evidence |
|---|---|
| WinRM unreachable | DNS, Test-WSMan, network profile, listener/firewall |
| Access denied before command | Authentication, endpoint Permission, group membership/token |
| Wrapper not visible | Module location, .psrc name, role mapping, effective capability |
| Wrapper access denied | Run-as group and service ACL; do not escalate blindly |
| Transcript missing | Directory exists, permissions, endpoint transcription settings |
| User has unexpected commands | Effective roles, duplicate names, trusted modules, endpoint type |

Close lab sessions, unregister only HandbookLab (WinRM may restart), verify endpoint absent, then remove unique module/pssc/local group after preserving protected transcripts. Do not disable existing WinRM/remoting or remove unrelated groups. Revert any lab-specific firewall/listener changes from baseline with console.

```powershell
Unregister-PSSessionConfiguration -Name HandbookLab -Confirm
Get-PSSessionConfiguration | Select Name,Permission
# Inspect these exact paths and group before optional deletion:
Get-Item 'C:\Program Files\WindowsPowerShell\Modules\HandbookJEA'
Get-LocalGroup -Name JEA_LabReadOnly
```

**Acceptance:** allowed read works, denied commands and denied account fail, run-as group is not admin, transcript is created and protected. Live lab test pending.

References: [JEA overview](https://learn.microsoft.com/en-us/powershell/scripting/security/remoting/jea/overview) · [role capabilities](https://learn.microsoft.com/en-us/powershell/scripting/security/remoting/jea/role-capabilities) · [session configuration cmdlet](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.core/new-pssessionconfigurationfile).

Further read: [JEA security considerations](https://learn.microsoft.com/en-us/powershell/scripting/security/remoting/jea/security-considerations) · [session configuration design](https://learn.microsoft.com/en-us/powershell/scripting/security/remoting/jea/session-configurations) · [effective session capability](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.core/get-pssessioncapability).
