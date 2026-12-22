# Trace a service from configuration to events

> **Status:** draft · **Last tested:** pending Windows lab · **Applies to:** Windows Server 2022 and Windows 11

## Goal

Resolve a running service to its account, start type, process and state history. Explain which identity the service uses when it accesses a local or network resource.

## Prerequisites

- One Windows member server or workstation with an elevated console.
- [Windows lab overview](../../overview/docs/00-index.md) and [Server editions and first lab](../../basics/docs/01-server-basics.md).
- [Execution contexts](../../powershell/docs/13-execution-context.md) for the difference between a shell identity and a service identity.

## Steps

A service is not just a process. It has a registered configuration, a logon identity, a start mode and possibly a running process with its own token. When a service fails to reach a file share, the cause can be the service account, a missing permission, a logon right or a dependency. Reading only the process name will not tell you which of those failed.

### 1. Service accounts and their network identity

Every service runs under an account. The account determines local privileges and the credentials presented to remote systems.

| Account | Local rights | Network identity | Typical use |
|---|---|---|---|
| LocalSystem (SYSTEM, S-1-5-18) | Extensive machine privileges | Computer account | Core OS services, agents |
| LocalService (S-1-5-19) | Limited local authority | Anonymous by default | Low-privilege background work |
| NetworkService (S-1-5-20) | Limited local authority | Computer account | Services that need network access without a user password |
| Virtual account (`NT SERVICE\Name`) | OS-managed, isolated | Computer account | Grants a resource to one service without sharing a password |
| gMSA [group Managed Service Account] | Domain-managed password rotation | Named domain identity | Applications needing their own accountable domain identity |
| Conventional domain user | Password owned by an administrator | Named domain user | Legacy applications, test services |

A service SID can isolate a service even when the underlying logon account is shared. A program running as SYSTEM on FS01 appears as `FS01$` at another file server. Giving that computer account broad access can benefit several services at once. Prefer a managed identity when separate network accountability matters.

**Key rules:**

- A service needs **Log on as a service** user right. A password-backed scheduled task usually needs **Log on as a batch job**.
- An explicit deny right overrides a grant.
- Changing the account of a running service requires a restart.
- A gMSA password is maintained by AD. No human rotates it. Authorized hosts can read it through KRS [Key Distribution Service].

### 2. Inspect one service

Use an existing, harmless service for the first read. Windows Time (W32Time) is safe to inspect on any machine. Record the starting state before any change.

```powershell
# Identify the service and its configuration
$s = Get-CimInstance Win32_Service -Filter "Name='W32Time'"
$s | Select-Object Name, DisplayName, State, Status, StartMode, StartName, ProcessId, PathName

# Check the actual process if running
if ($s.ProcessId) {
    Get-Process -Id $s.ProcessId | Select-Object Id, ProcessName, Path, StartTime
}

# Service Control Manager configuration
sc.exe qc W32Time

# Failure actions and reset period
sc.exe qfailure W32Time
```

**What each field means:**

| Field | Question it answers |
|---|---|
| `State` | Is the service currently Running, Stopped, Paused or Stopped? |
| `StartMode` | Automatic, Automatic (Delayed Start), Manual, or Disabled? |
| `StartName` | Which account does the service log on as? |
| `ProcessId` | The PID of the running process, or zero if stopped |
| `PathName` | The executable or command the service manager launches |

### 3. Connect configuration to events

A service can generate events in multiple channels. The System channel records state changes from the Service Control Manager. The Security channel records installation when the right audit policy is active.

```powershell
$since = (Get-Date).AddDays(-1)

# State changes and start-mode changes from SCM
Get-WinEvent -FilterHashtable @{
    LogName='System'
    ProviderName='Service Control Manager'
    Id=7036,7034,7035,7040,7045
    StartTime=$since
} -MaxEvents 30 |
    Select-Object TimeCreated, Id, RecordId, Message

# Service installation (requires Audit Security System Extension)
Get-WinEvent -FilterHashtable @{
    LogName='Security'
    Id=4697
    StartTime=$since
} -MaxEvents 10 |
    Select-Object TimeCreated, Id, RecordId, Message
```

| Event ID | Channel | Meaning |
|---|---|---|
| 7036 | System | The service entered the running or stopped state |
| 7034 | System | The service terminated unexpectedly |
| 7035 | System | A service was sent a control message |
| 7040 | System | The start type changed |
| 7045 | System | A new service was installed |
| 4697 | Security | A service was installed (audit policy required) |

### 4. Shared service hosts

On modern Windows many services share one `svchost.exe` process. The process name alone does not identify which services run inside it.

```powershell
# Map PIDs to service names on a shared host
tasklist.exe /svc | Select-String "svchost"

# Or use CIM for structured output
Get-CimInstance Win32_Service |
    Where-Object { $_.ProcessId -eq (Get-Process -Name svchost -ErrorAction SilentlyContinue | Select-Object -First 1 -ExpandProperty Id) } |
    Select-Object Name, State, StartName, ProcessId
```

Counting host processes gives the wrong service count. Always map PID to service name before investigation.

### 5. Controlled change on a lab service

Use a disposable application service on an isolated lab member. Never change a core OS service on a working machine.

1. Record the current configuration:

```powershell
$name = 'W32Time'  # Replace with your lab service name
$before = Get-CimInstance Win32_Service -Filter "Name='$name'"
$before | Select-Object Name, State, StartMode, StartName, PathName, DelayedAutoStart |
    Export-Csv "$HOME\service-before.csv" -NoTypeInformation
```

2. Change one setting. For example, switch from Automatic to Manual:

```powershell
Set-Service -Name $name -StartupType Manual
Get-Service -Name $name | Select-Object Name, StartType, Status
```

3. Confirm the change took effect:

```powershell
sc.exe qc $name
Get-WinEvent -FilterHashtable @{
    LogName='System'
    ProviderName='Service Control Manager'
    Id=7040
    StartTime=(Get-Date).AddMinutes(-5)
} | Select-Object TimeCreated, Message
```

4. Restore the original setting:

```powershell
Set-Service -Name $name -StartupType Automatic
Get-Service -Name $name | Select-Object Name, StartType, Status
```

### 6. Service dependencies and recovery

A service can depend on other services. If a dependency fails, the dependent service may not start even when its own binary and account are correct.

```powershell
# Check dependencies
Get-Service -Name $name -RequiredServices | Select-Object Name, Status, DisplayName

# Check recovery actions
sc.exe qfailure $name
```

Recovery actions define what happens after a failure: take no action, restart the service, run a command, or reboot. Record the configured actions before testing. A restart of a core service can interrupt dependent work.

### 7. Log on as a service right

A service account must hold the **Log on as a service** user right. Without it, the Service Control Manager refuses to start the service even when the password is correct.

```powershell
# Check the effective right (requires secpol.msc or GPO)
# Local policy: secpol.msc → Local Policies → User Rights Assignment → Log on as a service
# Domain: gpmc.msc → Computer Configuration → Policies → Windows Settings → Security Settings → User Rights Assignment
```

In a domain, a GPO can overwrite a local setting. Check which policy owns the right before changing it. An explicit deny overrides an allow.

## Verify

- The configured binary path matches the actual running process.
- The start mode and account are recorded before and after any change.
- A state change appears in the System channel with the correct event ID.
- A startup-type change produces a 7040 record.
- The service reaches the expected state after a controlled restart.
- Dependencies are healthy and recovery actions are documented.

## Troubleshooting

| Symptom | Likely cause | First check |
|---|---|---|
| Service will not start | Missing logon right, wrong password, or dependency failure | `sc.exe qc` for the account, Event ID 7000 or 7001 in System |
| Service starts then stops | Application crash, missing file, or immediate exit | Check Application log, `PathName` exists, and the process PID appears briefly |
| No 4697 for a known installation | Audit Security System Extension not enabled | `auditpol.exe /get /subcategory:"Security System Extension"` |
| Shared host shows wrong service count | Multiple services in one svchost | Map PID to service name with `tasklist /svc` |
| Service runs but cannot reach a share | Computer account or gMSA lacks permission | Check the remote ACL for `DOMAIN\MachineName$` or the gMSA name |

## References

- [Service user accounts](https://learn.microsoft.com/en-us/windows/win32/services/service-user-accounts) · Microsoft
- [Configuring a service to run under a user account](https://learn.microsoft.com/en-us/windows/win32/services/configuring-a-service-to-run-under-a-user-account) · Microsoft
- [Group Managed Service Accounts overview](https://learn.microsoft.com/en-us/windows-server/security/group-managed-service-accounts/group-managed-service-accounts-overview) · Microsoft
- [4697: A service was installed in the system](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/event-4697) · Microsoft
- [Service Control Manager events](https://learn.microsoft.com/en-us/windows/win32/eventlog/service-control-manager-events) · Microsoft
- Continue with [Trace a task from registration to output](../../scheduled-tasks/docs/01-task-history.md).
- [Category index](../../overview/docs/00-index.md)