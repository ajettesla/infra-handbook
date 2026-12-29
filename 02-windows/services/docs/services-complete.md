# Windows Services: From Startup to a Working Result

**Chapter 05 — Windows services**

[← 04 Accounts and permissions](../../accounts/docs/accounts-complete.md) · [Course map](../../overview/docs/overview-complete.md#reading-order) · [06 Task Scheduler →](../../scheduled-tasks/docs/scheduled-tasks-complete.md)

For hands-on command practice, see [Chapter 03 — terminal process, service and job commands](../../powershell/docs/powershell-complete.md#71-processes-services-and-background-work).

> **Status:** draft · **Applies to:** Windows 11 and Windows Server 2022

This chapter provides a complete guide to Windows services, from identifying a service and understanding its startup behavior to checking its work, reconstructing its history and recovering from failures. Follow one service from registration through startup to verified operation.

## Goal

Resolve a running service to its account, start type, process and state history. Explain which identity the service uses when it accesses a local or network resource.

## Prerequisites

- One Windows member server or workstation with an elevated console.
- [Windows lab overview](../../overview/docs/overview-complete.md) and [Server editions and first lab](../../basics/docs/01-server-basics.md).
- [Execution contexts](../../powershell/docs/powershell-complete.md#121-compare-execution-contexts) for the difference between a shell identity and a service identity.

## 0. What a daemon means on Windows

A daemon [background program providing a function] on Linux corresponds approximately to a Windows service, though not every background process is registered as one. A service is a managed unit with a name, configuration, state and control interface. A scheduled task runs in response to its own trigger; a startup application belongs to a user session; a driver may be registered for SCM management but executes in kernel mode or a supported driver host. Services usually run even with nobody signed in.

**Windows service startup and evidence.**

```mermaid
flowchart TD
    A["Boot or start request"] --> S["services.exe, Service Control Manager"]
    S --> C["Service database, config and dependencies"]
    C --> L["LSA service logon and token"]
    L --> E["Service executable or shared svchost"]
    E --> M["Service dispatcher and ServiceMain"]
    M --> R["Service reports state"]
    M --> W["Application work and resource access"]
    S --> H["SCM System events"]
    W --> P["Application or provider logs"]
```

Applications and management tools call the SCM API rather than launching a service executable like a desktop program. A Win32 service connects to SCM through its dispatcher, registers a service control handler and reports states such as START_PENDING, RUNNING and STOPPED. A program that does not implement a service interface may fail when registered as a service. A shared `svchost.exe` instance can host several services, each with a separate registration and potentially a separate service SID. A process ID is temporary and can change on restart.

### Where configuration, execution and evidence meet

| Layer | Where | Question |
|---|---|---|
| Registration | HKLM\SYSTEM\CurrentControlSet\Services\<name> (read-only inspection), SCM API | Which executable, identity and startup behavior? |
| Process | CIM, Task Manager, Process Explorer | Which live process and command line? |
| Identity | StartName, token, logon policy | What is allowed locally and remotely? |
| Dependency | SCM dependency graph; DNS, network, database may be implicit application dependencies | What must be ready? |
| Activity | Application endpoint, operational log, workload-specific command | Is it actually doing its job? |
| History | System SCM events and workload logs | Why did startup or work fail? |

Use supported service management tools to change settings rather than editing registry entries manually. A service running as SYSTEM may use the computer account on a domain network; a service running as NetworkService may also do so; LocalService generally offers anonymous credentials for outbound access. A gMSA uses its own domain principal and managed password. A configured account, service SID and process privileges are different layers. See [Accounts: service identities](../../accounts/docs/accounts-complete.md#8-service-and-scheduled-task-identities) for identity selection.

### Read only: inspect the startup contract

```powershell
sc.exe qc W32Time
sc.exe queryex W32Time
sc.exe qtriggerinfo W32Time
sc.exe qsidtype W32Time
sc.exe sdshow W32Time
Get-CimInstance Win32_Service -Filter "Name='W32Time'" |
    Select-Object Name,ServiceType,StartMode,State,StartName,PathName,ProcessId
Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Services\W32Time' |
    Select-Object ImagePath,Start,Type,ObjectName
Get-ScheduledTask | Select-Object -First 10 TaskName,TaskPath,State
```

`sdshow` returns the permissions on the service object, not on its executable or data folder. `qsidtype` reports its service SID setting, not the complete token. Compare with the [authentication guide](../../authentication/docs/authentication-complete.md) for logon type 5 and successful or failed service-account authentication. Do not alter built-in services during this read-only exercise.

## 1. Identify the Service

### 1.1 Separate the Program from Its Registration

Imagine a shop with a staff list and a sign-in sheet. A name can be on the staff list before anyone arrives.

A **registration** [saved instructions for starting a service] survives a reboot. A **process** [running copy of a program] lasts only until it exits. The **Service Control Manager** (SCM) starts during boot. It keeps the service list, handles requests and receives status reports.

A running service may have its own process or share one with other services. Windows can also manage drivers [software that works closely with the operating system]. The process checks here cover ordinary services.

### 1.2 Find the Same Entry Two Ways

1. On a desktop, press Windows+R and enter `services.msc`. Open **Windows Time**. Note the service name and current state. Close with **Cancel**.
2. Open Windows PowerShell. On Server Core, use the console directly. Run the commands in order in the same window.

```powershell
Get-Service -Name W32Time | Select-Object Name, DisplayName, Status
$svc = Get-CimInstance -ClassName Win32_Service -Filter "Name='W32Time'" -ErrorAction Stop
if ($null -eq $svc) { throw 'Windows Time was not found on this computer' }
$svc | Select-Object Name, State, StartMode, DelayedAutoStart, StartName, ProcessId, PathName
```

`Get-CimInstance` reads a Windows management record. `Win32_Service` selects the kind of record. The filter asks Windows for one internal name. The variable `$svc` holds that reading.

Illustrative output, shortened for one computer

```text
Name       : W32Time
State      : Running
StartMode  : Manual
StartName  : NT AUTHORITY\LocalService
ProcessId  : 2156
```

The display name can change with the Windows language. Use `W32Time` in commands. Your other fields may differ. If the state is **Stopped**, continue to Part 2 before deciding whether to start anything.

## 2. Follow Startup

### 2.1 Read the Start Rules

A **trigger** [event that prompts a start or stop] can explain the apparent puzzle in Part 1. Manual startup still allows a request from Windows, an application or another service.

| Setting | When Windows tries to start it | What to check |
|---|---|---|
| **Automatic** | During system startup | Whether a later failure stopped it |
| **Automatic with delayed start** | After the initial automatic group | Check `DelayedAutoStart` as well as `StartMode` |
| **Manual** | When requested, including a matching start trigger | Read triggers and required services |
| **Disabled** | Start requests are refused while disabled | Find the owner of the setting before considering a change |

```powershell
sc.exe qc W32Time
sc.exe qtriggerinfo W32Time
sc.exe qfailure W32Time
Get-Service -Name W32Time -RequiredServices
Get-Service -Name W32Time -DependentServices
```

Use `sc.exe` in full. In Windows PowerShell, `sc` can mean `Set-Content`, a file-writing command. Read the configuration with `qc`. Inspect triggers with `qtriggerinfo` and failure actions with `qfailure`. Empty lists are possible.

A **dependency** [another service needed for startup] has a direction. Required services must be available first. Dependent services may lose work if this one stops. A program can also need a database that the Windows service list never mentions.

### 2.2 Follow a Request Through Windows

```mermaid
flowchart TD
    A["Start requested"] --> B{"Allowed and enabled?"}
    B -->|No| C["Request refused"]
    B -->|Yes| D{"Required services ready?"}
    D -->|No| E["Check earlier failure"]
    D -->|Yes| F["Start under configured account"]
    F --> G{"Reports running?"}
    G -->|No| H["Check startup and logon errors"]
    G -->|Yes| I{"Useful result arrived?"}
    I -->|No| J["Read application evidence"]
    I -->|Yes| K["Check freshness and accuracy"]
```

**Start Pending** means startup is underway. During a long start, `CheckPoint` can advance as work progresses. `WaitHint` gives the estimated wait in milliseconds. Compare fresh readings. A single pending result cannot establish a hang.

**Running** means the service reported that state. **Stop Pending** means it is closing. **Stopped** can follow a normal exit or a failure. Record the exit code and time before taking action. If `ExitCode` equals 1066, also read `ServiceSpecificExitCode` and the application's documentation.

Recovery actions may restart a failed program before anyone checks. In **Services → Properties → Recovery**, read the first, second and later actions. Note the delay and when the failure count resets. Compare the previous failure time with the current process start.

### 2.3 Identify the Account that Does the Work

The person requesting a start and the account doing the work can differ. `StartName` identifies the configured account. A running process can still reflect an earlier configuration until restarted.

| Account | Local access | Identity normally seen by a remote domain server |
|---|---|---|
| **LocalSystem** | Broad rights on this machine | Computer account, such as `LAB\FS01$` |
| **NetworkService** | Limited rights | Computer account |
| **LocalService** | Limited rights | Usually anonymous |
| **Virtual account such as `NT SERVICE\Example`** | Permissions assigned to that service identity | Computer account |
| **Group managed service account (gMSA)** | Rights granted to the domain identity | Its own domain identity with a password maintained by the directory |

Separate three questions when access fails.

1. **Who may start or change the service?** Read the service permissions with `sc.exe sdshow W32Time` if authorized. It returns a compact security description. Permission to query status, start, and change configuration are separate.
2. **Can the configured account sign in?** Check **Local Security Policy → Local Policies → User Rights Assignment → Log on as a service**. Check the matching deny right and any domain policy. A deny assignment can override a grant.
3. **Can that account use its resources?** Check the program folder, configuration, certificate key and destination permissions. For a remote share check both share and file access. Local administrator access for the operator answers none of these questions.

A service working from a shared folder can fail when the operator's mapped drive disappears. Use the approved full network path. Grant only the required access to the correct identity. Keep program files writable only by trusted maintainers.

## 3. Check the Work

### 3.1 Match the Process Without Confusing a Shared Host

A **process ID** (PID) is a number that Windows can reuse after a program exits. Repeat the lookup when investigating a change. Never treat zero as a shared host.

```powershell
$now = Get-CimInstance Win32_Service -Filter "Name='W32Time'" -ErrorAction Stop
if ($null -eq $now) { throw 'Service missing' }
if ($now.State -eq 'Running' -and $now.ProcessId -gt 0) {
    $servicePid = [int]$now.ProcessId
    Get-Process -Id $servicePid -ErrorAction Stop | Select-Object Id, ProcessName, StartTime
    Get-CimInstance Win32_Service -Filter "ProcessId=$servicePid" |
        Select-Object Name, State, ProcessId
} else {
    $now | Select-Object State, ExitCode, ServiceSpecificExitCode, CheckPoint, WaitHint
}
```

Expect `W32Time` in the second result for a stable running service. `svchost.exe` is a Windows program that can host multiple services. Several rows with the same PID mean the process total cannot tell you which service used the processor. Avoid ending a shared host.

If the PID disappears, repeat both readings. If access to the start time is denied, record that limit. `$PID` already means the current PowerShell process.

### 3.2 Check the Clock Rather Than Relying on Its Icon

On a machine where Windows Time is running, use an authorized local console. Some checks require administrator rights.

```powershell
w32tm.exe /query /source
w32tm.exe /query /status
```

Look for **Source**, **Last Successful Sync Time** and any error. Compare with the approved time source and your site's expected interval. A virtual machine may use a host time provider. A local clock reading alone cannot confirm a recent match with the intended server.

In the opening case, check which source each machine used. A recent match with the wrong source can still mislead you. To confirm accuracy, compare with an independent approved reference and the allowed clock difference. Avoid changing the clock during an investigation.

## 4. Reconstruct History

### 4.1 Choose the Record for the Question

A **log** [saved history of activity] contains individual records. The **provider** [component writing records] gives meaning to each event number. Look on the computer hosting the service.

| Question | Log and provider | Event and limit |
|---|---|---|
| **Was a service installed?** | System, Service Control Manager | 7045 describes registration. It cannot show a successful start |
| **Which account requested installation?** | Security, Microsoft-Windows-Security-Auditing | 4697 with successful Security System Extension auditing. The subject can be a deployment tool's identity |
| **Did the startup type change?** | System, Service Control Manager | 7040 gives a change in start type. It does not describe every settings edit |
| **Did state change?** | Same System provider | 7036 where emitted. Check the actual state and time |
| **Did startup or recovery fail?** | Same System provider | Inspect 7000, 7001, 7009, 7011, 7031 and 7034 with their full messages |
| **Did the application do its work?** | Program or destination | Match a request, completed operation and time to independent output |

Read a short window. Adjust it to the observed problem. The initial results include other services.

```powershell
$since = (Get-Date).AddHours(-2)
$filter = @{
    LogName = 'System'
    ProviderName = 'Service Control Manager'
    Id = 7000,7001,7009,7011,7031,7034,7036,7040,7045
    StartTime = $since
}
$events = @(Get-WinEvent -FilterHashtable $filter -ErrorAction Stop)
$events | Sort-Object TimeCreated | Select-Object TimeCreated, Id, RecordId, Message
```

If PowerShell reports no matches, confirm the time and retained history. If it reports access denied, ask an authorized reader to check. After a successful query, open the matching entry in **Event Viewer → Windows Logs → System → Details → XML**. Compare the internal name and display name. Field names vary by event.

### 4.2 Enable Installation Evidence Only Where It Is Needed

Use a private, locally managed member computer. A domain administrator should set managed policy through [Group Policy](../../logging/docs/logging.md#33-apply-one-domain-audit-policy). The System records above are independent of this Security setting.

1. In an elevated console, run `auditpol.exe /get /subcategory:"Security System Extension"`. Record the exact success and failure settings. On another language build, find the local name with `auditpol.exe /list /subcategory:*`.
2. If success auditing is off and the lab permits it, run `auditpol.exe /set /subcategory:"Security System Extension" /success:enable`. Repeat the first check. Leave the failure setting alone.
3. Use an existing approved installation window for a supported lab application. Set `$since = Get-Date` just before it begins. If no installation is planned, inspect existing history instead. A restart will not create installation evidence.
4. On that host, compare the Security entry with System 7045 from the same period.

```powershell
Get-WinEvent -FilterHashtable @{LogName='Security'; Id=4697; StartTime=$since} |
    Select-Object TimeCreated, RecordId, Message
Get-WinEvent -FilterHashtable @{LogName='System'; ProviderName='Service Control Manager'; Id=7045; StartTime=$since} |
    Select-Object TimeCreated, RecordId, Message
```

Compare `SubjectUserName`, `ServiceName`, `ServiceFileName` and `ServiceAccount` in 4697. Match by machine, service, program and time. Record numbers belong to individual logs. They need not match.

If you alone enabled success for this lab, restore it with `auditpol.exe /set /subcategory:"Security System Extension" /success:disable`. Repeat `/get` and compare both flags. Leave any pre-existing setting in place. Keep sensitive program arguments out of shared notes.

## 5. Service Accounts and Their Network Identity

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

## 6. Shared Service Hosts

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

## 7. Controlled Change on a Lab Service

Use an existing, disposable application service on an isolated lab member. Do not select Windows Time (W32Time), core operating-system services or a service with dependent workloads. This exercise changes the startup contract only, not the running state. Record the original state and restore the exact startup type, including delayed automatic start.

```powershell
$name = Read-Host 'Name of your disposable application service'
if ($name -notmatch '^[A-Za-z0-9_.-]+$' -or $name -eq 'W32Time') {
    throw 'Select only your disposable application service.'
}
$before = Get-CimInstance Win32_Service -Filter "Name='$name'" -ErrorAction Stop
if (-not $before -or $before.StartMode -notin 'Auto','Manual','Disabled') {
    throw 'Service missing or unsupported startup mode.'
}
$regPath = "HKLM:\SYSTEM\CurrentControlSet\Services\$name"
$delayed = (Get-ItemProperty -LiteralPath $regPath -Name DelayedAutoStart -ErrorAction SilentlyContinue).DelayedAutoStart -eq 1
$original = switch ($before.StartMode) {
    'Auto' { if ($delayed) { 'delayed-auto' } else { 'auto' } }
    'Manual' { 'demand' }
    'Disabled' { 'disabled' }
}
$before | Select-Object Name, State, StartMode, StartName, PathName,
    @{n='DelayedAutoStart';e={$delayed}} |
    Export-Csv "$HOME\service-before.csv" -NoTypeInformation
sc.exe qc $name
$begin = Get-Date
$trial = if ($before.StartMode -eq 'Manual') { 'disabled' } else { 'demand' }
try {
    sc.exe config $name start= $trial
    if ($LASTEXITCODE -ne 0) { throw 'Startup change failed.' }
    sc.exe qc $name
    Get-WinEvent -FilterHashtable @{
        LogName='System'; ProviderName='Service Control Manager'
        Id=7040; StartTime=$begin
    } -ErrorAction SilentlyContinue | Select-Object TimeCreated, Message
}
finally {
    sc.exe config $name start= $original
    if ($LASTEXITCODE -ne 0) { throw 'Restore failed: check saved service-before.csv.' }
    sc.exe qc $name
    Get-CimInstance Win32_Service -Filter "Name='$name'" |
        Select-Object Name, State, StartMode, DelayedAutoStart
}
```

Compare the saved state, start mode and delayed flag with the final query. `sc.exe config` requires a space after `start=`. On a disabled service, changing startup type does not itself start the process; on a running service, changing its startup setting does not stop it. If an external actor changed the state, investigate separately; do not blindly restart. If the console was interrupted before `finally`, restore the saved mode manually. A service configuration event is evidence of a change, not proof the service produced its intended result.

## 8. Service Dependencies and Recovery

**Service failure and configured recovery.**

```mermaid
stateDiagram-v2
    [*] --> Stopped
    Stopped --> StartPending: allowed start request
    StartPending --> Running: reports running
    StartPending --> Stopped: start failure
    Running --> StopPending: requested stop
    StopPending --> Stopped: reports stopped
    Running --> UnexpectedExit: process fails
    UnexpectedExit --> StartPending: configured restart action
    UnexpectedExit --> Stopped: no restart or limit reached
```

A service can depend on other services. If a dependency fails, the dependent service may not start even when its own binary and account are correct.

```powershell
# Check dependencies
Get-Service -Name $name -RequiredServices | Select-Object Name, Status, DisplayName

# Check recovery actions
sc.exe qfailure $name
```

Recovery actions define what happens after a failure: take no action, restart the service, run a command, or reboot. Record the configured actions before testing. A restart of a core service can interrupt dependent work.

## 9. Log on as a Service Right

A service account must hold the **Log on as a service** user right. Without it, the Service Control Manager refuses to start the service even when the password is correct.

In a domain, a GPO can overwrite a local setting. Check which policy owns the right before changing it. An explicit deny overrides an allow.

## 10. Recover and Verify

### 10.1 Test One Change on a Disposable Application

Use a separate, vendor-supported lab application with a documented health check. Leave Windows Time, identity, networking and security services alone. Skip this exercise when you have no disposable service.

1. In `services.msc` record the application name, running state, start type, recovery policy and dependent services. Stop if others depend on it. Save the current application result and time.
2. Choose an initially running application that supports manual restarts. Use **Restart** once during an approved lab window. Observe the state changes and repeat the PID lookup with its internal name.
3. Request a fresh harmless application result. Compare the response time and content with the original. Check the service and application logs for that minute.
4. For a separate start-type exercise, record the exact old choice. If the product supports it, change **Automatic** to **Manual** and apply without restarting. Verify `StartMode` and check 7040. The process can keep running. Immediately restore the original choice, including any delayed start.
5. Confirm the original running state, start type and successful application response. If the restart failed, preserve the error and follow the vendor recovery instructions before making another change.

### 10.2 Locate the First Failure

| Observation | First check | Next move |
|---|---|---|
| **No matching service** | Internal name and target machine | Check installed role or product inventory |
| **Error 1058** | Disabled service or device | Check intended policy and owner |
| **Error 1068** | Required service failed | Find the earlier dependency error |
| **Error 1069** | Account logon failed | Check configured identity, rights and managed password access |
| **Error 1053** | Start or control request timed out | Compare progress, dependency timing and program logs |
| **Running, output stale** | Destination access, last application error and time | Test a fresh request through the intended path |
| **7045 exists, 4697 missing** | Policy at installation time, log retention and reading rights | Compare local Security history before checking a collected copy |

### 10.3 Check Your Reasoning

**A server shows Manual and Running. Is that inconsistent?** A trigger or another program may have asked for a start. Inspect the trigger list and earlier events.

**A service runs as NetworkService. Who installed it?** Its running identity cannot answer that. Inspect 4697 and the approved deployment record.

**The clock matched its source at 09:00. Did that prove a report ran at 09:01?** Check the [task run and file](../../scheduled-tasks/docs/scheduled-tasks-complete.md). A clock reading only helps compare times.

**Test scope.** The Windows check reads service information and dependencies. It leaves service settings unchanged. The restart, audit changes and application checks require a separate lab.

## 11. Service administration command map and troubleshooting layers

The SCM database stores startup settings separately from each running process. Use supported APIs rather than modifying the registry. A service name is case-insensitive; a display name is localized. Startup type, delayed startup, triggers, recovery actions, dependency graph, service object ACL and binary ACL are independent.

| Question / change | PowerShell | Native utility |
|---|---|---|
| Enumerate registrations | Get-Service; Get-CimInstance Win32_Service | sc.exe query type= service state= all |
| Configuration / process | Get-CimInstance Win32_Service | sc.exe qc NAME; sc.exe queryex NAME |
| Dependencies | (Get-Service NAME).ServicesDependedOn / DependentServices | sc.exe enumdepend NAME |
| Account / security | CIM StartName; effective user rights | sc.exe qsidtype NAME; sc.exe sdshow NAME |
| Start, stop, restart | Start-Service, Stop-Service, Restart-Service | sc.exe start; sc.exe stop |
| Pause/resume if accepted | Suspend-Service, Resume-Service | sc.exe pause; sc.exe continue |
| Startup type | Set-Service -StartupType | sc.exe config NAME start= demand |
| Recovery | read using native command | sc.exe qfailure NAME; sc.exe qfailureflag NAME |
| Trigger | inspect native command | sc.exe qtriggerinfo NAME |
| Create/remove custom service | New-Service; Remove-Service (PS 6+) | sc.exe create; sc.exe delete |

For modifications, first review local help (including version) and record state, account, startup type, dependencies and recovery. New-Service registers a service-compatible executable, not an arbitrary script. A service executable must implement the SCM contract or use a supported service-hosting product; use Task Scheduler for one-shot PowerShell programs. Never change built-in service accounts, recovery actions or ACLs as an experiment.

```powershell
Get-Command -Module Microsoft.PowerShell.Management -Noun Service
Get-Help Set-Service -Full
Get-Service W32Time | Format-List Name,DisplayName,Status,CanStop,CanPauseAndContinue,ServicesDependedOn,DependentServices
sc.exe qfailure W32Time
sc.exe qfailureflag W32Time
Get-CimInstance Win32_SystemDriver | Select-Object -First 12 Name,State,StartMode,PathName
```

The driver list is not the same as ordinary services. Some per-user service registrations have a user-specific suffix and exist only for particular sessions. Check the template and user context rather than treating a suffix as mysterious malware. For a service with no running PID, check SCM start events, start policy and logon failure; a running PID with no expected endpoint points to the application, not automatically SCM.

**Read-only cross-layer lab:** choose W32Time, record startup type and trigger, map process to its services with tasklist.exe /svc, open [Resource Monitor](../../tools/docs/system-and-performance.md) and filter the PID only if running. Query System SCM events during the time range; compare with Windows Time logs and w32tm /query /status. A shared svchost connection cannot automatically be attributed to W32Time solely by PID.

Reference: [Service Control Manager](https://learn.microsoft.com/windows/win32/services/service-control-manager), [Service functions](https://learn.microsoft.com/windows/win32/services/service-functions).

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

- [Service Control Manager](https://learn.microsoft.com/en-us/windows/win32/services/service-control-manager)
- [Service entry point](https://learn.microsoft.com/en-us/windows/win32/services/service-entry-point)
- [Service security and access rights](https://learn.microsoft.com/en-us/windows/win32/services/service-security-and-access-rights)


- [Service user accounts](https://learn.microsoft.com/en-us/windows/win32/services/service-user-accounts) · Microsoft
- [Configuring a service to run under a user account](https://learn.microsoft.com/en-us/windows/win32/services/configuring-a-service-to-run-under-a-user-account) · Microsoft
- [Group Managed Service Accounts overview](https://learn.microsoft.com/en-us/windows-server/security/group-managed-service-accounts/group-managed-service-accounts-overview) · Microsoft
- [4697: A service was installed in the system](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/event-4697) · Microsoft
- [Service Control Manager events](https://learn.microsoft.com/en-us/windows/win32/eventlog/service-control-manager-events) · Microsoft
- Continue with [Trace a task from registration to output](../../scheduled-tasks/docs/scheduled-tasks-complete.md).
- [Windows course map](../../overview/docs/overview-complete.md)
