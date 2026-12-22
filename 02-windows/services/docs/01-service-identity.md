# Windows services from startup to a working result

Two computers show **Windows Time** as running. One last matched its clock to a time source yesterday. The other did so a minute ago. Which clock would you trust when comparing sign-in records?

A **service** [background program managed by Windows] can work while nobody is signed in. Windows can tell you whether it started. To find out whether the work succeeded, check the result the program was meant to deliver.

Use Windows 11 or Windows Server 2022. Parts 1–3 use read-only checks in Windows PowerShell 5.1. Start with an ordinary account. Part 4 separates existing logs from optional administrator changes on a private lab computer.

## Contents

| Part | Question | Result |
|---|---|---|
| [1 · Identify](#part-1-identify-the-service) | Which name does Windows use? | Find one service and read its settings |
| [2 · Follow startup](#part-2-follow-startup) | Who starts it and who can control it? | Explain accounts, dependencies and restart behavior |
| [3 · Check the work](#part-3-check-the-work) | What is running now? | Match a process to the service and check its actual output |
| [4 · Reconstruct history](#part-4-reconstruct-history) | Did someone install, change or start it? | Find the right log and check recording settings |
| [5 · Recover](#part-5-recover-and-verify) | What is the first failed check? | Choose a repair, verify it and undo a lab change |

## Part 1 Identify the service

### 1.1 Separate the program from its registration

Imagine a shop with a staff list and a sign-in sheet. A name can be on the staff list before anyone arrives.

A **registration** [saved instructions for starting a service] survives a reboot. A **process** [running copy of a program] lasts only until it exits. The **Service Control Manager** (SCM) starts during boot. It keeps the service list, handles requests and receives status reports.

A running service may have its own process or share one with other services. Windows can also manage drivers [software that works closely with the operating system]. The process checks here cover ordinary services.

### 1.2 Find the same entry two ways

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

[Microsoft service manager](https://learn.microsoft.com/en-us/windows/win32/services/service-control-manager) · [Fields in Win32_Service](https://learn.microsoft.com/en-us/windows/win32/cimwin32prov/win32-service)

## Part 2 Follow startup

### 2.1 Read the start rules

A **trigger** [event that prompts a start or stop] can explain the apparent puzzle in Part 1. Manual startup still allows a request from Windows, an application or another service.

| Setting | When Windows tries to start it | What to check |
|---|---|---|
| Automatic | During system startup | Whether a later failure stopped it |
| Automatic with delayed start | After the initial automatic group | Check `DelayedAutoStart` as well as `StartMode` |
| Manual | When requested, including a matching start trigger | Read triggers and required services |
| Disabled | Start requests are refused while disabled | Find the owner of the setting before considering a change |

```powershell
sc.exe qc W32Time
sc.exe qtriggerinfo W32Time
sc.exe qfailure W32Time
Get-Service -Name W32Time -RequiredServices
Get-Service -Name W32Time -DependentServices
```

Use `sc.exe` in full. In Windows PowerShell, `sc` can mean `Set-Content`, a file-writing command. Read the configuration with `qc`. Inspect triggers with `qtriggerinfo` and failure actions with `qfailure`. Empty lists are possible.

A **dependency** [another service needed for startup] has a direction. Required services must be available first. Dependent services may lose work if this one stops. A program can also need a database that the Windows service list never mentions.

### 2.2 Follow a request through Windows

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

[Service states](https://learn.microsoft.com/en-us/windows/win32/services/service-status-transitions) · [Service triggers](https://learn.microsoft.com/en-us/windows/win32/services/service-trigger-events) · [System error codes](https://learn.microsoft.com/en-us/windows/win32/debug/system-error-codes--1000-1299-)

### 2.3 Identify the account that does the work

The person requesting a start and the account doing the work can differ. `StartName` identifies the configured account. A running process can still reflect an earlier configuration until restarted.

| Account | Local access | Identity normally seen by a remote domain server |
|---|---|---|
| LocalSystem | Broad rights on this machine | Computer account, such as `LAB\FS01$` |
| NetworkService | Limited rights | Computer account |
| LocalService | Limited rights | Usually anonymous |
| Virtual account such as `NT SERVICE\Example` | Permissions assigned to that service identity | Computer account |
| Group managed service account (gMSA) | Rights granted to the domain identity | Its own domain identity with a password maintained by the directory |

Separate three questions when access fails.

1. **Who may start or change the service?** Read the service permissions with `sc.exe sdshow W32Time` if authorized. It returns a compact security description. Permission to query status, start, and change configuration are separate.
2. **Can the configured account sign in?** Check **Local Security Policy → Local Policies → User Rights Assignment → Log on as a service**. Check the matching deny right and any domain policy. A deny assignment can override a grant.
3. **Can that account use its resources?** Check the program folder, configuration, certificate key and destination permissions. For a remote share check both share and file access. Local administrator access for the operator answers none of these questions.

A service working from a shared folder can fail when the operator's mapped drive disappears. Use the approved full network path. Grant only the required access to the correct identity. Keep program files writable only by trusted maintainers.

[Service accounts](https://learn.microsoft.com/en-us/windows/security/identity-protection/access-control/service-accounts) · [Service access rights](https://learn.microsoft.com/en-us/windows/win32/services/service-security-and-access-rights) · [Managed accounts](https://learn.microsoft.com/en-us/windows-server/identity/ad-ds/manage/group-managed-service-accounts/group-managed-service-accounts/group-managed-service-accounts-overview)

## Part 3 Check the work

### 3.1 Match the process without confusing a shared host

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

### 3.2 Check the clock rather than relying on its icon

On a machine where Windows Time is running, use an authorized local console. Some checks require administrator rights.

```powershell
w32tm.exe /query /source
w32tm.exe /query /status
```

Look for **Source**, **Last Successful Sync Time** and any error. Compare with the approved time source and your site's expected interval. A virtual machine may use a host time provider. A local clock reading alone cannot confirm a recent match with the intended server.

In the opening case, check which source each machine used. A recent match with the wrong source can still mislead you. To confirm accuracy, compare with an independent approved reference and the allowed clock difference. Avoid changing the clock during an investigation.

[Windows Time tools](https://learn.microsoft.com/en-us/windows-server/networking/windows-time-service/windows-time-service-tools-and-settings) · [Time in a Windows domain](../../networking/docs/README.md#61-check-time-before-interpreting-a-sign-in)

## Part 4 Reconstruct history

### 4.1 Choose the record for the question

A **log** [saved history of activity] contains individual records. The **provider** [component writing records] gives meaning to each event number. Look on the computer hosting the service.

| Question | Log and provider | Event and limit |
|---|---|---|
| Was a service installed? | System, Service Control Manager | 7045 describes registration. It cannot show a successful start |
| Which account requested installation? | Security, Microsoft-Windows-Security-Auditing | 4697 with successful Security System Extension auditing. The subject can be a deployment tool's identity |
| Did the startup type change? | System, Service Control Manager | 7040 gives a change in start type. It does not describe every settings edit |
| Did state change? | Same System provider | 7036 where emitted. Check the actual state and time |
| Did startup or recovery fail? | Same System provider | Inspect 7000, 7001, 7009, 7011, 7031 and 7034 with their full messages |
| Did the application do its work? | Program or destination | Match a request, completed operation and time to independent output |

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

### 4.2 Enable installation evidence only where it is needed

Use a private, locally managed member computer. A domain administrator should set managed policy through [Group Policy](../../logging/docs/README.md#33-apply-one-domain-audit-policy). The System records above are independent of this Security setting.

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

[Microsoft event 4697](https://learn.microsoft.com/en-us/previous-versions/windows/it-pro/windows-10/security/threat-protection/auditing/event-4697) · [Installation and state evidence](../../logging/docs/README.md#619-service-installation-and-state)

## Part 5 Recover and verify

### 5.1 Test one change on a disposable application

Use a separate, vendor-supported lab application with a documented health check. Leave Windows Time, identity, networking and security services alone. Skip this exercise when you have no disposable service.

1. In `services.msc` record the application name, running state, start type, recovery policy and dependent services. Stop if others depend on it. Save the current application result and time.
2. Choose an initially running application that supports manual restarts. Use **Restart** once during an approved lab window. Observe the state changes and repeat the PID lookup with its internal name.
3. Request a fresh harmless application result. Compare the response time and content with the original. Check the service and application logs for that minute.
4. For a separate start-type exercise, record the exact old choice. If the product supports it, change **Automatic** to **Manual** and apply without restarting. Verify `StartMode` and check 7040. The process can keep running. Immediately restore the original choice, including any delayed start.
5. Confirm the original running state, start type and successful application response. If the restart failed, preserve the error and follow the vendor recovery instructions before making another change.

### 5.2 Locate the first failure

| Observation | First check | Next move |
|---|---|---|
| No matching service | Internal name and target machine | Check installed role or product inventory |
| Error 1058 | Disabled service or device | Check intended policy and owner |
| Error 1068 | Required service failed | Find the earlier dependency error |
| Error 1069 | Account logon failed | Check configured identity, rights and managed password access |
| Error 1053 | Start or control request timed out | Compare progress, dependency timing and program logs |
| Running, output stale | Destination access, last application error and time | Test a fresh request through the intended path |
| 7045 exists, 4697 missing | Policy at installation time, log retention and reading rights | Compare local Security history before checking a collected copy |

### 5.3 Check your reasoning

**A server shows Manual and Running. Is that inconsistent?** A trigger or another program may have asked for a start. Inspect the trigger list and earlier events.

**A service runs as NetworkService. Who installed it?** Its running identity cannot answer that. Inspect 4697 and the approved deployment record.

**The clock matched its source at 09:00. Did that prove a report ran at 09:01?** Check the [task run and file](../../scheduled-tasks/docs/01-task-history.md). A clock reading only helps compare times.

**Test scope.** The Windows check reads service information and dependencies. It leaves service settings unchanged. The restart, audit changes and application checks require a separate lab.

[Windows course map](../../overview/docs/01-course-map.md) · [Execution context](../../powershell/docs/README.md#71-compare-execution-contexts) · [Service detection exercise](../../detections/docs/02-event-sequences.md)
