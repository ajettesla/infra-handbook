# Just Enough Administration (JEA): delegated PowerShell administration

**Chapter 03 · Further study 03.04 — PowerShell**

[Main lesson](powershell-complete.md) · [Course map](../../overview/docs/overview-complete.md#reading-order) · [← Previous further study](dsc.md) · [Next further study →](runspaces.md)

**Implementation project** · isolated domain-joined Windows Server member VM, Windows PowerShell 5.1 · live test pending

JEA lets a user authenticate and execute only a defined set of administrative operations under a controlled endpoint. It is not a replacement for AD group design, authorization, auditing, or patching. Read [PowerShell language and engine](language-and-engine.md).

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

## 3. Create least-privilege module and run-as group

The first exercise exposes only a fixed read-only W32Time status query. Create a unique local group with no added rights; configure virtual account to use that group rather than local Administrators. Ordinary authenticated service status reads should work; if not, inspect ACL and grant only requested service-query right in a separate reviewed exercise, not local admin.

```powershell
$localGroup = 'JEA_LabReadOnly'
New-LocalGroup -Name $localGroup -Description 'Dedicated lab JEA virtual account group'
$moduleRoot = Join-Path $env:ProgramFiles 'WindowsPowerShell\Modules\HandbookJEA'
if (Test-Path $moduleRoot) { throw 'Existing module: stop' }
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

## 4. Create .pssc and register

```powershell
$root = 'C:\LabJEA'
New-Item -ItemType Directory -Path $root -ErrorAction Stop
$transcripts = Join-Path $root 'Transcripts'
New-Item -ItemType Directory -Path $transcripts | Out-Null
# Restrict transcript folder to SYSTEM, local Administrators and permitted writer identity.
# Use Advanced Security to verify no lab operator can modify/delete transcripts.
$map = @{ 'LAB\GG_JEA_LabOperators' = @{ RoleCapabilities = 'HandbookLabClock' } }
$pssc = Join-Path $root 'HandbookLab.pssc'
New-PSSessionConfigurationFile -Path $pssc -SessionType RestrictedRemoteServer -RunAsVirtualAccount -RunAsVirtualAccountGroups $localGroup -RoleDefinitions $map -TranscriptDirectory $transcripts
Test-PSSessionConfigurationFile -Path $pssc
Get-Content $pssc
```

Before registration, set ACL on C:\LabJEA to protect configuration and transcripts; grant the specified virtual-account group only the minimum writer access to dedicated transcript folder required by the implementation. Operators must not have direct modify permission; ensure transcript creation works; use protected centralized collection where appropriate. Check current role group lookup using Get-ADGroup from a management host. Replace LAB with real lab NetBIOS name. RestrictedRemoteServer defaults to restricted session behavior and NoLanguage, and exposes a small required set of session commands.

```powershell
Register-PSSessionConfiguration -Name 'HandbookLab' -Path $pssc
Get-PSSessionConfiguration -Name 'HandbookLab' | Format-List *
Get-PSSessionCapability -ConfigurationName 'HandbookLab' -Username 'LAB\jeatest'
```

Substitute the actual test account; command lists show effective role capability. Inspect endpoint permission, connection identity and transcript. If registration requests restart, confirm only isolated lab. Do not replace Microsoft.PowerShell default endpoint.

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

## 6. How to extend safely

Example constrained cmdlet capability syntax: VisibleCmdlets can have @{ Name='Get-Service'; Parameters=@{ Name='Name'; ValidateSet='W32Time','EventLog' } }. This limits the specified parameter values, but command invocation without the parameter may still expose broader results; a fixed wrapper is clearer. When granting a write action (e.g. restart a specific test service), grant the run-as local group appropriate service-specific rights, map a validated wrapper to a distinct role, and test a permitted operation and an out-of-scope operation before rollout. Do not give service-control rights to arbitrary services. Do not make default virtual account an administrator just to fix access denied. For an endpoint with remote network resource requirements, assess gMSA and Kerberos identity design; use separately reviewed least-privilege access, not CredSSP as a casual workaround.

Deployment: package role module signed/reviewed, verify file hashes, endpoint ACLs, module uniqueness and role intersections, test with actual nonadmin identities. Canary endpoint on a test host, maintain change-controlled versions, monitor transcripts and session configuration drift. Review every externally callable function for command injection [untrusted input being interpreted as executable code] and path/argument validation; never run Invoke-Expression on user strings.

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
