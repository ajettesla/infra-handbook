# Windows Task Scheduler — From definition to verified workload

**Chapter 06 — Task Scheduler**

[← 05 Windows services](../../services/docs/services-complete.md) · [Course map](../../overview/docs/overview-complete.md#reading-order) · [07 Registry →](../../registry/docs/registry-complete.md)

> **Status:** expanded writing pass · Windows 11 and Windows Server 2022/2025 · local labs use Windows PowerShell 5.1 · live Windows validation pending.

Priya reads a daily report at 09:05. Yesterday it arrived, today the task says Ready and the last result is zero, but the report is stale. Is the task enabled? Did the scheduled time pass while the machine slept? Did it use the intended account, start a process, finish its actions, and write correct new data? A task is not a service continuously running in the background. Follow one report from registration through eligibility, logon, execution, exit and independent result.

The hands-on core is this book. After it, [06.01 XML, COM and event-driven implementation](task-scheduler-reference.md) builds an actual event-triggered task and expands calendar, XML and API operations that do not have simple PowerShell constructors. Existing script paths stay unchanged.

## Contents

| Part | Subject |
|---|---|
| [1 · Architecture and lifecycle](#1-architecture-and-lifecycle) | Schedule service, APIs, definition versus instance, files and cache |
| [2 · Discover and inspect tasks](#2-discover-and-inspect-tasks) | GUI, PowerShell, CIM, schtasks, COM and filter output |
| [3 · Definition and XML](#3-definition-and-xml) | Schema, registered path, components, status and version |
| [4 · Trigger mechanisms and time](#4-trigger-mechanisms-and-time) | Time, calendar, boot, logon, event, registration, idle and session triggers |
| [5 · Task identity and security](#5-task-identity-and-security) | Principals, logon types, batch rights, run level, task ACL |
| [6 · Actions, settings and conditions](#6-actions-settings-and-conditions) | Process command line, working directory, concurrency, retry and power |
| [7 · Prepare and test a workload](#7-prepare-and-test-a-workload) | Real report producer/checker, preflight and history options |
| [8 · Register, run and verify](#8-register-run-and-verify) | One timed and one demand run, comparison, change/restore |
| [9 · Logs, history and result codes](#9-logs-history-and-result-codes) | Operational/Security events, actual instance timeline, result decoding |
| [10 · Automation and administration](#10-automation-and-administration) | Command reference, inventory, export/import, deployment ownership |
| [11 · Troubleshooting and defensive review](#11-troubleshooting-and-defensive-review) | First failed boundary, missing outputs, safe investigation |
| [12 · Cleanup and verification](#12-cleanup-and-verification) | Exact scope, rollback, acceptance and next chapter |

### Prerequisites

- Disposable Windows 11 Pro/Enterprise or Server member/workgroup VM with local console and snapshot. An ordinary signed-in user for the report lab, and a separate approved elevated console **only** when inspecting or enabling optional system-wide audit/history and creating a test event source. Server Core: use terminal rather than requiring GUI. No DC/production changes.
- Local copy of this handbook with its scripts, in a directory accessible to the current ordinary account. Read [PowerShell execution contexts](../../powershell/docs/powershell-complete.md#121-compare-execution-contexts), [accounts and task identities](../../accounts/docs/accounts-complete.md#8-service-and-scheduled-task-identities) and [05 service architecture](../../services/docs/services-complete.md#1-service-architecture).
- All read-only examples inspect authorized tasks. All task mutations are limited to specifically created disposable GUID-named tasks under the root task path and uniquely named local output directories. Never change built-in Microsoft tasks. Do not substitute SYSTEM, elevate the action, disable protection, weaken ACLs, or pass passwords on command lines to solve a lab failure.
- Logging and auditing are not required to understand or execute a task. Optional history and audit policy are explained before registration, and [Chapter 17](../../logging/docs/logging.md) teaches their wider lifecycle. AD/gMSA/GPO/remote management references are later reading, not first-lab prerequisites.

## 1. Architecture and lifecycle

### 1.1 From cron to Task Scheduler

Linux has cron, at, systemd timers and other job schedulers; they trigger work at a time or event. Windows Task Scheduler similarly stores a definition, observes triggers, evaluates conditions, establishes the configured identity and starts an action. Do not equate every Windows scheduled task with a cron line: the Windows definition also describes account logon method, privileges, power, idle/network conditions, retry and concurrency policy.

| Mechanism | Who manages it | Duration and trigger |
|---|---|---|
| Windows service | Service Control Manager (SCM) | Registered service protocol, start/stop control; may be long-lived or demand-start |
| Scheduled task | Schedule service (Task Scheduler) | One or multiple actions triggered on a time/event/request; may run long or repeatedly |
| Interactive shell | User and terminal host | Depends on user session; no automatic scheduling |
| PowerShell job | PowerShell job infrastructure | Background job within supported execution/lifetime model |
| Application timer | Running application | Timer only works while application/host is available |
| Linux cron/systemd timer | cron daemon or systemd manager | Other OS's scheduling mechanism; compare concepts rather than translating options literally |

A task registered as automatic at startup is still a task, not an SCM service. An arbitrary executable or script can be launched by a task; it does not need ServiceMain or the Win32 service dispatcher. A task can start/stop a service if explicitly authorized, but that is a separate service-management action.

### 1.2 What actually runs

The **Task Scheduler service**, internal service name Schedule, is the Windows scheduling engine. Management tools connect to it: taskschd.msc, schtasks.exe, ScheduledTasks PowerShell module, the Task Scheduler 2.0 COM/API. They are interfaces to one managed task database, not competing scheduler engines. COM [Component Object Model: Windows interface technology] exposes objects and methods; CIM exposes a management provider representation that the module uses.

```mermaid
flowchart TD
    UI["taskschd.msc"] --> S["Schedule service"]
    CLI["schtasks.exe"] --> S
    PS["ScheduledTasks cmdlets / CIM provider"] --> S
    COM["Task Scheduler 2.0 COM / RPC"] --> S
    S --> DB["Registered definitions and folder security"]
    T["Clock, system or event subscription"] --> S
    DB --> CHECK["Trigger and conditions / settings"]
    CHECK --> L["Configured logon context and token"]
    L --> ACT["Exec process or supported COM handler"]
    ACT --> EX["Action result and completion"]
    ACT --> OUT["Report or actual workload"]
    S --> LOG["TaskScheduler Operational channel"]
    DB --> AUD["Security auditing when enabled"]
```

Inspect the service read-only:

```powershell
Get-Service -Name Schedule -ErrorAction Stop
Get-CimInstance Win32_Service -Filter "Name='Schedule'" -ErrorAction Stop |
    Select-Object Name,DisplayName,State,StartName,ServiceType,ProcessId,PathName
sc.exe qc Schedule
sc.exe queryex Schedule
```

The Schedule service account and hosting PID are not necessarily the task action's identity or PID. A task can start a process under a different token. The process tree varies by task type and OS build; do not use taskeng.exe or taskhostw.exe parent-name heuristics as definitive proof of scheduling. Use task instance and process evidence.

### 1.3 How registration and execution communicate

```mermaid
sequenceDiagram
    participant O as Operator
    participant C as Scheduler client API
    participant S as Schedule service
    participant L as Security authority
    participant P as Action process
    participant F as Workload output
    O->>C: Save TaskDefinition
    C->>S: Register exact task path with rights
    S->>S: Validate schema, principal and registration access
    S-->>O: Registered definition
    Note over S: Trigger becomes eligible
    S->>S: Check enabled, conditions, overlap
    S->>L: Obtain appropriate execution context
    L-->>S: Token or failure
    S->>P: Launch executable / invoke handler
    P->>F: Produce output
    P-->>S: Return action result
    S-->>O: Last run/result and history if recorded
```

| API object | What it represents |
|---|---|
| ITaskService | Connection to a scheduling service (local or authorized remote) |
| ITaskFolder | Folder path, task enumeration, registration and folder access |
| ITaskDefinition | Editable definition: triggers, actions, principal, settings |
| IRegisteredTask | Installed task, last/next run, XML, state, run/stop/security operations |
| IRunningTask | An individual running instance with instance GUID and engine information |
| ITriggerCollection / IActionCollection | Collections of definition components |
| ITaskSettings / IPrincipal | Execution policy and account specification |

The Schedule service receives registration and control through supported APIs including Task Scheduler remoting protocol (RPC). WS-Man is relevant for the module's remote CIM transport or PowerShell remoting, not the same protocol as native scheduler RPC. Use [remote management](../../remote-management/docs/remote-management.md) after prerequisites. A GUI Run click and Start-ScheduledTask send demand-start requests. Neither waits for successful application output.

### 1.4 Definition, eligible occurrence, instance, action and process

```mermaid
flowchart LR
    D["One registered definition: path and name"] --> T1["Monday trigger"]
    D --> T2["Demand start"]
    T1 --> R1["Run instance A"]
    T2 --> R2["Run instance B"]
    R1 --> A1["Action 1"]
    A1 --> A2["Action 2 if continued"]
    R2 --> B1["Action 1"]
    A1 --> P1["Process or handler"]
    B1 --> P2["Another execution context"]
```

There can be many triggers, many runs over time and several ordered actions per run. The definition persists while no instance exists; each instance can have its own GUID and one or more process/action records. Multiple-instance policy governs competing start requests. Even a single action can launch child processes, so process start and task completion do not automatically prove each child completed. Do not use PID alone as a permanent identifier: PIDs can be reused.

### 1.5 Where the registration lives

The scheduler manages files below %SystemRoot%\System32\Tasks (task definitions without normal .xml filename extensions) and implementation data in HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Schedule\TaskCache. These are inspection points, not supported file-based configuration. TaskCache format and file representations vary. Legacy Task Scheduler 1.0 .job concepts differ; target modern Task Scheduler 2.0 APIs. Never edit/cache-delete or copy task files to register tasks; use supported APIs.

```mermaid
flowchart TD
    API["Supported registration API"] --> S["Scheduler managed database"]
    S --> F["Task definition files below System32 Tasks"]
    S --> C["Registry TaskCache implementation data"]
    S --> A["Folder and task security, credentials handled separately"]
    S --> X["Export XML representation"]
    X --> R["Reviewed supported registration"]
    R --> API
```

Read-only, with permission:

```powershell
Get-Item -LiteralPath "$env:SystemRoot\System32\Tasks" -ErrorAction Stop |
    Select-Object FullName,Attributes
Get-Item -LiteralPath 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Schedule\TaskCache' -ErrorAction Stop
```

Access may be denied. Do not take ownership of protected storage. XML export is the supported representation of task definition, **not** a backup of all credentials, access control or execution history. Compare [registry chapter](../../registry/docs/registry-complete.md) when learning keys and ACLs. A file's existence alone cannot confirm an active registration.

## 2. Discover and inspect tasks

### 2.1 GUI and stable task path

Open taskschd.msc (desktop or approved remote administration). Task Scheduler Library is root. An internal path like \Microsoft\Windows\... identifies a folder; task name is final component. Same task name can exist in different folders, so always use both. Choose a task authorized to inspect, open Properties and close with Cancel.

| Tab | Information |
|---|---|
| General | Name, location, author metadata, principal, logon/session selection and highest run level |
| Triggers | Trigger definitions, advanced boundaries/delay/repetition |
| Actions | Program, arguments, working directory; supported action types |
| Conditions | Idle, power and network requirements |
| Settings | On-demand, missed starts, retry, time limit, overlapping instances, expired-task handling |
| History | Shared Operational channel view filtered to task |

Use Create Task (rather than Basic Task) for advanced options; do not register an extra duplicate lab via GUI if following CLI. Windows Server Core supports PowerShell/native/COM without GUI.

### 2.2 PowerShell discovery and object output

```powershell
Get-Command -Module ScheduledTasks | Sort-Object Name
Get-Command Get-ScheduledTask -Syntax
Get-Help Get-ScheduledTaskInfo -Full
Get-ScheduledTask | Group-Object State | Select-Object Name,Count
Get-ScheduledTask -TaskPath '\Microsoft\Windows\*' |
    Select-Object -First 15 TaskPath,TaskName,State
```

| Cmdlet and parameter | Meaning |
|---|---|
| Get-ScheduledTask -TaskName/-TaskPath | Query by internal name and folder; query patterns may be supported |
| Get-ScheduledTask -CimSession | Query authorized remote provider; error if unsupported/inaccessible |
| Get-ScheduledTaskInfo -InputObject | Retrieve timing/result/missed-run data for selected registration |
| Get-ScheduledTaskInfo -TaskName/-TaskPath | Exact registration lookup |
| -ThrottleLimit / -AsJob | Provider concurrency or background invocation, where supported; not task concurrency setting |
| -ErrorAction Stop | Make cmdlet errors explicit for automation; no-match and permission differ |
| Task.State | Observed state snapshot |
| Task.Principal/Triggers/Actions/Settings | Nested CIM objects representing components |
| TaskInfo.LastTaskResult | Last status/result value; not proof of workload completion |
| TaskInfo.NextRunTime | Reported next time-based start; absent/sentinel possible |
| TaskInfo.NumberOfMissedRuns | Scheduler-reported missed occurrences; not complete event history |

```powershell
# Review a readable task, not necessarily the first task overall.
$t = Get-ScheduledTask | Where-Object State -eq Ready | Select-Object -First 1
if ($t) {
    $t | Select-Object TaskPath,TaskName,State
    $t | Get-Member
    $t.Principal | Select-Object UserId,GroupId,LogonType,RunLevel
    $t.Triggers | Select-Object @{n='Type';e={$_.CimClass.CimClassName}},Enabled,StartBoundary,EndBoundary
    $t.Actions | Select-Object @{n='Type';e={$_.CimClass.CimClassName}},Execute,WorkingDirectory
    Get-ScheduledTaskInfo -InputObject $t -ErrorAction Stop |
        Select-Object LastRunTime,NextRunTime,LastTaskResult,NumberOfMissedRuns
}
```

The sample excludes Arguments because command lines can contain sensitive information. Read them privately for an approved exact task when needed. Use Get-Member and CIM class names to discover object properties rather than parsing Format-Table. Get-ScheduledTask may show only accessible registrations, not absolute complete inventory.

### 2.3 Native schtasks.exe query options

Schtasks syntax uses slash switches, unlike sc.exe's key= syntax. Use exact path in quotes. No argument list means it displays scheduling summary. Use `schtasks.exe /query /?` and other verb help for build-appropriate syntax.

```powershell
schtasks.exe /query /fo table
schtasks.exe /query /fo csv
# Avoid verbose exports on shared terminals; may expose arguments/identity.
# schtasks.exe /query /tn "\Folder\ExactTask" /v /fo list
# schtasks.exe /query /tn "\Folder\ExactTask" /xml
```

| /query option | Meaning |
|---|---|
| /TN full task path | Specific task (not just a display label) |
| /FO TABLE, LIST, CSV | Text layout; use CSV for approved native structured parsing |
| /V | Verbose additional fields, potentially sensitive |
| /NH | Omit column header for applicable output formats |
| /XML | XML definition output (specific task with /TN; options vary) |
| /HRESULT | Return scheduler-style HRESULT where supported |
| /S remote system | Explicit remote target, authorized management |
| /U and /P | Remote connection identity/credential options, not runtime principal; avoid plaintext |

Read `$LASTEXITCODE` immediately after a native call. A successful /query means query succeeded, not task succeeded. Native output column names/messages can be localized. Prefer typed CIM/COM for automation. XML export preserves definition better than a formatted list.

### 2.4 Read COM and runtime instances

```powershell
$scheduler = New-Object -ComObject 'Schedule.Service'
$scheduler.Connect()
$folder = $scheduler.GetFolder('\')
$folder.GetTasks(0) | Select-Object Name,Path,State,LastRunTime,LastTaskResult
# Flag 1 includes hidden tasks where the caller is authorized.
$folder.GetTasks(1) | Select-Object Name,Path,State
$scheduler.GetRunningTasks(0) |
    Select-Object Name,Path,InstanceGuid,State,CurrentAction,EnginePID
```

GetTasks enumerates one folder, not descendants; use GetFolders(0) to enumerate child folders and query them individually. Hidden flag does not bypass security. EnginePID may identify host engine, not necessarily action/child process. Running instance IDs and fresh timestamps are more valuable for correlation. Read-only COM objects release when host exits; use short-lived scripts, no mutation of built-in tasks. Advanced definition and file registration in [06.01](task-scheduler-reference.md).

### 2.5 Connect runtime to OS process and output

For a known authorized running task, compare RunningTasks with corresponding Scheduler event 129 or process creation telemetry. If you have a known current PID from precise evidence, inspect it, not all host processes.

```powershell
Get-CimInstance Win32_Process -Filter "Name='taskhostw.exe'" |
    Select-Object ProcessId,CreationDate,SessionId,ExecutablePath
# For a verified nonzero action PID, use:
# Get-CimInstance Win32_Process -Filter "ProcessId=1234" |
#     Select-Object ProcessId,CreationDate,ParentProcessId,SessionId,ExecutablePath
```

Task host name alone cannot associate a process with one registration. Accessing process token/command line requires permissions; don't elevate unnecessarily. See [process and connection mapping](../../services/docs/services-complete.md#42-map-registrations-to-pids-and-examine-runtime-context) and [network diagnostics](../../tools/docs/network-diagnostics.md). Task may produce no network traffic; only check network if the actual action needs it.

## 3. Definition and XML

### 3.1 Anatomy of a task definition

```mermaid
flowchart TD
    XML["Task XML and registered task object"] --> R["RegistrationInfo: name-related metadata"]
    XML --> T["Triggers: eligible requests"]
    XML --> P["Principals: identity and run level"]
    XML --> S["Settings: conditions, retries, overlap"]
    XML --> A["Actions: ordered work"]
    P --> A
    ACL["Task/folder ACL: management boundary"] --> XML
    A --> RES["Separate resource ACL and workload"]
```

| XML group | Example child values |
|---|---|
| RegistrationInfo | Author, URI, Description, Date, Source, optional security descriptor |
| Triggers | TimeTrigger, CalendarTrigger, BootTrigger, LogonTrigger, EventTrigger, etc. |
| Principals/Principal | UserId or GroupId, LogonType, RunLevel, optional process token SID/privileges |
| Settings | Enabled, AllowStartOnDemand, MultipleInstancesPolicy, ExecutionTimeLimit, power/network, idle, retry |
| Actions | Exec: Command, Arguments, WorkingDirectory; COM handler supported where registered |
| Task version / namespace | Schema version and default XML namespace; build-specific supported elements |

Metadata Author/Date can be supplied by a client; they are not trusted proof of actual creator. Folder/task DACL controls who may manage the definition; action resource access is checked separately under actual running token. Some task settings are omitted because defaults apply. Inspect the effective object and schema rather than inferring behavior from an absent node.

### 3.2 Read and inspect an exported definition

Use existing readable task or later lab. XML can contain arguments and contextual sensitive data, so process privately.

```powershell
$t = Get-ScheduledTask | Where-Object State -eq Ready | Select-Object -First 1
if ($t) {
    [xml]$xml = Export-ScheduledTask -TaskName $t.TaskName -TaskPath $t.TaskPath -ErrorAction Stop
    $ns = [Xml.XmlNamespaceManager]::new($xml.NameTable)
    $ns.AddNamespace('t','http://schemas.microsoft.com/windows/2004/02/mit/task')
    $xml.DocumentElement.GetAttribute('version')
    $xml.SelectNodes('/t:Task/t:Triggers/*',$ns) |
        Select-Object LocalName,StartBoundary,EndBoundary,Enabled
    $xml.SelectNodes('/t:Task/t:Principals/t:Principal',$ns) |
        Select-Object UserId,GroupId,LogonType,RunLevel
    $xml.SelectNodes('/t:Task/t:Actions/t:Exec',$ns) |
        Select-Object Command,WorkingDirectory
}
```

Default namespace means XPath must use a bound prefix; unqualified /Task/Actions may return no nodes even when XML exists. PowerShell XML object notation can be convenient, but namespace-aware selection is preferable for automation. Entity escaping (e.g., `&amp;` for ampersand in XML text) is distinct from command line quoting and PowerShell string interpolation.

### 3.3 Status versus last-run result

```mermaid
stateDiagram-v2
    [*] --> Ready: eligible registration exists
    Ready --> Queued: request held by applicable policy
    Ready --> Running: starts
    Queued --> Running: admitted
    Queued --> Ready: occurrence skipped or expires
    Running --> Ready: final state after completion or failure
    Ready --> Disabled: disable
    Disabled --> Ready: enable
    Ready --> [*]: unregister
```

| COM TASK_STATE value | State | Interpretation |
|---:|---|---|
| 0 | Unknown | Query did not establish defined state |
| 1 | Disabled | Registration disabled; not an eligible automatic start |
| 2 | Queued | Instances/requests queued |
| 3 | Ready | Not currently running, ready for applicable requests |
| 4 | Running | One or more instances executing |

Ready says nothing about success, and disabling may not terminate a currently running action. LastTaskResult refers to last reported status; NextRunTime can be absent on demand/event-only tasks; NumberOfMissedRuns is scheduler bookkeeping, not all events. UI timestamps are often local time; record actual UTC for comparison. For run-specific result use Operational history when available, plus independent output.

### 3.4 XML validation and import boundary

An XML file by itself is not a runnable task. Register-ScheduledTask -Xml and COM RegisterTask are registration APIs; export/import doesn't carry a retrievable password or all ACL/history. The API validates schema and registration rights, not whether a later executable can read its files. Never import unknown XML blind: inspect every action, principal, trigger, settings including registration triggers, and exact destination. A registration trigger can run on create or update, and an imported past time schedule may be immediately eligible depending on settings.

Study the full schema and controlled XML example in [06.01](task-scheduler-reference.md); first build and verify the ordinary-user report in this book. See [official schema](https://learn.microsoft.com/en-us/windows/win32/taskschd/task-scheduler-schema).

## 4. Trigger mechanisms and time

### 4.1 Families and selection

A trigger describes **when to request** work; conditions/settings determine whether and how it is admitted. Multiple triggers are alternative requests (OR), not logical AND. The number of actual runs depends on overlap, account availability and conditions.

| Trigger | Meaning | Main configuration method |
|---|---|---|
| Time (once) | One date/time | New-ScheduledTaskTrigger -Once -At |
| Calendar daily | Every N days | -Daily -DaysInterval |
| Calendar weekly | Weekdays and interval | -Weekly -DaysOfWeek -WeeksInterval |
| Calendar monthly/date | Selected months/days including last day where supported | GUI/XML/COM; schtasks monthly modifiers |
| Monthly weekday | First/second/last specified weekday in selected months | GUI/XML/COM; native monthly weekday syntax |
| Boot | System startup | -AtStartup; XML/COM delay |
| Logon | Specific user or eligible logon | -AtLogOn -User |
| Idle | Computer enters idle condition | GUI/XML/COM and native ONIDLE |
| Event | Matching channel XPath event | GUI/XML/COM, native ONEVENT |
| Registration | Registration/create/update when applicable | GUI/XML/COM |
| Session state change | Lock/unlock, console/remote connect/disconnect | GUI/XML/COM |
| Demand start | Explicit run request, no trigger required | Start-ScheduledTask / schtasks /run / COM Run |

Boot is not sign-in, unlock is not necessarily new logon, and RDP disconnect does not necessarily end the session; a trigger's user filter is independent of the task principal. A task that runs at logon need not run as the logging-on person. Choose the trigger based on workload requirement.

### 4.2 Time boundaries, local time and repetition

```mermaid
flowchart TD
    A["Clock reaches scheduled occurrence"] --> B{"Task and trigger enabled, in boundary?"}
    B -->|No| N["Not eligible"]
    B -->|Yes| D["Optional delay / random delay"]
    D --> R{"Conditions and overlap allow?"}
    R -->|No| Q["Queue, skip or eligible catch-up per policy"]
    R -->|Yes| P["Request instance start"]
    P --> RP["Repetition within duration if configured"]
```

- StartBoundary: earliest time or first schedule anchor; EndBoundary: stop accepting trigger after expiration.
- A local wall-clock time might move during daylight saving or manual clock changes. Some XML boundary values carry an offset or Z; preserve intent (daily local business time versus fixed UTC instant).
- RandomDelay distributes eligible starts over a range, while deterministic Delay is separately supported for trigger families (such as boot/logon/event). Do not confuse either with retry delay.
- Repetition.Interval is how often a trigger repeats during its repetition Duration. StopAtDurationEnd can stop instance at repetition end where supported. A new calendar occurrence and a repeated occurrence are distinct.
- StartWhenAvailable can allow eligible missed time-based starts; it does not replay all historical Application events. Sleep/wake/power and task conditions still apply.
- Expiration removes eligibility, not necessarily the registration; deletion is separate policy.

Example: one trigger at 09:00, interval 15 minutes, duration 60 minutes. It can request runs at 09:00 and subsequent intervals within that repetition window subject to boundary/implementation. A 20-minute action overlaps a later request: actual sequence depends on IgnoreNew/Queue/Parallel/StopExisting, not just arithmetic. Check NextRunTime and history on your installed build. Do not promise runs exactly at boundary or replay after downtime.

### 4.3 PowerShell trigger constructors (memory only)

```powershell
$at = (Get-Date).Date.AddDays(1).AddHours(9)
$daily = New-ScheduledTaskTrigger -Daily -At $at -DaysInterval 2
$weekly = New-ScheduledTaskTrigger -Weekly -At $at -DaysOfWeek Monday,Wednesday,Friday -WeeksInterval 1
$boot = New-ScheduledTaskTrigger -AtStartup -RandomDelay (New-TimeSpan -Minutes 1)
$logon = New-ScheduledTaskTrigger -AtLogOn -User ([Security.Principal.WindowsIdentity]::GetCurrent().Name)
$repeat = New-ScheduledTaskTrigger -Once -At (Get-Date).AddMinutes(5) -RepetitionInterval (New-TimeSpan -Minutes 15) -RepetitionDuration (New-TimeSpan -Hours 1)
$daily,$weekly,$boot,$logon,$repeat | Select-Object @{n='Type';e={$_.CimClass.CimClassName}},StartBoundary,Enabled,RandomDelay,Repetition
Get-Command New-ScheduledTaskTrigger -Syntax
```

| Parameter | Available family / role |
|---|---|
| -Once / -Daily / -Weekly | Mutually exclusive parameter sets, use -At as required |
| -At | DateTime for time-based schedules; build with Get-Date, avoid ambiguous dates |
| -DaysInterval | Daily interval |
| -WeeksInterval / -DaysOfWeek | Weekly interval and days |
| -RepetitionInterval / -RepetitionDuration | Commonly exposed by -Once parameter set; XML/COM for other families |
| -AtStartup | Boot trigger |
| -AtLogOn / -User | Logon trigger and optional user matching |
| -RandomDelay | Delay window where parameter set supports |
| -CimSession/-ThrottleLimit/-AsJob | Cmdlet invocation/provider options |

No registration occurs. Do not use -At with boot/logon or assume every option combines with every parameter set. Use local Get-Help; richer schema fields are configured using GUI/XML/COM. [06.01 calendar and event definitions](task-scheduler-reference.md) shows advanced families.

### 4.4 Event subscriptions versus polling

```mermaid
flowchart LR
    P["Application provider emits event"] --> L["Windows Event Log channel"]
    L --> Q["EventTrigger subscription: channel and XPath"]
    Q --> C{"Match?"}
    C -->|No| N["No request"]
    C -->|Yes| S["Schedule service checks execution settings"]
    S --> A["Action executes with its configured principal"]
    A --> O["Separate report output and scheduler history"]
```

An event trigger subscribes to an event query, not a loop that scans the entire log periodically. Provider, channel, EventID and optional XML data determine matching. It does not replay historical records just because the same query finds them. Validate a narrow XPath using Get-WinEvent -FilterXPath (single channel) or -FilterXml (structured QueryList). Use a unique synthetic source in [06.01](task-scheduler-reference.md), not a broad Security event or the task's own emitted event. A recursive subscription may create repeated launches and resource exhaustion. Use fixed arguments; do not execute untrusted event fields as commands.

Task Scheduler is not Windows Event Forwarding: it reacts to eligible local events, whereas forwarding delivers records to a collector. See [Windows logging](../../logging/docs/logging.md) and [collection](../../collection/docs/collection-complete.md).

## 5. Task identity and security

### 5.1 Distinguish creator, principal, effective process and authorized resource

```mermaid
flowchart TD
    O["Registrar or operator"] --> ACL["Task folder and registered-task ACL"]
    ACL --> D["Definition and management rights"]
    D --> P["Configured principal and logon type"]
    P --> L["Security authority or existing interactive token"]
    L --> T["Actual process primary token and possibly thread impersonation"]
    T --> C["Code/config read and execute"]
    T --> W["Data folder write"]
    T --> R["Remote resource authentication and authorization"]
    C --> H["Actual work"]
    W --> H
    R --> H
```

There are separate checks: rights to register/manage/demand-start a task; ability to obtain the principal's token; local code/config/output access; network and remote resource rights. The task registrar may be an installer, admin or ordinary account; it is not automatically the runtime user. A logon trigger account is not necessarily the principal. A Task Scheduler instance running as an administrator does not mean the task action is elevated. Check configured principal and actual execution token rather than the operator's shell.

### 5.2 All principal logon types

| COM value | PowerShell / XML idea | Execution context |
|---:|---|---|
| 0 None | None / unspecified | No explicit logon type; not a useful new task identity by itself |
| 1 Password | Password | Accepted account credentials at registration; can run without signed-in desktop, credential lifecycle matters |
| 2 S4U | S4U | No stored password; restricted noninteractive logon, no access to network or encrypted files through this mode |
| 3 InteractiveToken | Interactive / InteractiveToken | Uses existing interactive token; user must be logged on |
| 4 Group | Group | Group principal, applicable interactive member; not a universal unattended group logon |
| 5 ServiceAccount | ServiceAccount | Built-in LocalSystem, LocalService or NetworkService; managed accounts have their own supported registration requirements |
| 6 InteractiveTokenOrPassword | InteractiveOrPassword | Legacy fallback; avoid for new definitions |

The UI choice Run only when user is logged on maps to interactive-token behavior. Run whether user is logged on or not normally requires a supported noninteractive logon. The UI no stored password option maps to S4U for applicable users; it does **not** give equivalent network access to a password-backed logon. No passwords belong in XML exports, arguments, CLI history or output. RegisterTaskDefinition parameters can override credentials specified in the definition; compare saved principal after registration.

| Scenario | Select conceptually |
|---|---|
| Private desktop report, current user remains signed in | Interactive, Limited |
| Local unattended report no network/EFS requirement | Approved S4U identity if supported with required batch rights |
| Unattended product needing remote resources | Approved supported dedicated identity; secure credential provisioning or managed account |
| Domain-managed workload | gMSA where supported; AD host eligibility and task registration method verified separately |
| PC-wide maintenance | Approved least-privilege task identity, not automatically SYSTEM |

A task running as LocalSystem or NetworkService can use computer-account credentials on a domain network; LocalService usually presents anonymous credentials. Exact remote authorization still depends on protocol/configuration. gMSA is a domain-specific supported workflow, not a password-free shortcut; return after [AD identity design](../../accounts/docs/accounts-complete.md#10-managed-service-accounts-and-protected-identities). No domain is needed for first lab.

### 5.3 Batch logon, interactive logon and elevation

Conventional unattended task accounts need the applicable Log on as a batch job (SeBatchLogonRight) and must not have the matching deny right. The applicable policy owner may be local security or GPO. Scheduler/registration tools may assign this right in supported scenarios, but domain policy may supersede; always verify effective settings. Explicit deny takes precedence. Service logon right (SeServiceLogonRight) belongs to service context, not batch. Built-in service identities have special handling.

Inspect secpol.msc → Local Policies → User Rights Assignment, and read [Chapter 04 user rights](../../accounts/docs/accounts-complete.md#52-logon-rights-grants-and-denials). If a future approved dedicated account needs assignment, use the owning policy under change control, record original exact list and restore it after lab. Do not grant batch logon to Everyone or change deny policy simply to get a test running.

```mermaid
flowchart LR
    A["Account eligible for batch logon"] --> B["Check account state / credentials"]
    B --> C["Obtain logon token"]
    C --> D["RunLevel choice"]
    D --> E["Actual groups, privileges and integrity"]
    E --> F["ACL and application control checks"]
    F --> W["Workload executes or returns error"]
```

| RunLevel | Meaning |
|---|---|
| Limited (LUA in COM, LeastPrivilege in XML) | Run at least-privilege level for configured account/session |
| Highest (HighestAvailable in XML) | Request highest available privileges of eligible account; does not make standard user admin |

Run with highest privileges is not a fix for wrong paths or quoted arguments. Some built-in accounts have special run-level behavior; ordinary-user lab uses Limited. UAC split tokens and batch logon are distinct from folder ACL and program execution. See [Chapter 04 token and integrity model](../../accounts/docs/accounts-complete.md#4-user-account-control-and-integrity-levels).

Security 4624 (type 4 for applicable batch logon), 4625 failure and 4688 process creation can support attribution when auditing/conditions apply. An interactive-token task can reuse a logon session, so a new 4624 is not guaranteed for every run. Do not infer exact principal from a single logon ID across hosts.

### 5.4 PowerShell principal options and task permissions

```powershell
$who = [Security.Principal.WindowsIdentity]::GetCurrent().Name
$principalExample = New-ScheduledTaskPrincipal -UserId $who -LogonType Interactive -RunLevel Limited
$principalExample | Format-List *
Get-Command New-ScheduledTaskPrincipal -Syntax
```

| Option | Role |
|---|---|
| -UserId | Intended user or supported identity |
| -GroupId | Group-principal parameter set, distinct from UserId |
| -LogonType | User logon method; valid combinations matter |
| -RunLevel | Limited/Highest |
| -Id | Principal identifier referred to by Actions Context |
| -ProcessTokenSidType | Task process SID handling where supported |
| -RequiredPrivilege | Required privileges list for applicable task hardening configurations |
| -CimSession | Target provider context; does not specify runtime user |

ProcessTokenSidType and RequiredPrivilege are advanced hardening settings, not permission bypass. Only supported combinations of account/task compatibility work. They do not invent a privilege the account lacks; inspect actual token. Consult Task Scheduler task security documentation and approved product policy. This ordinary interactive lab uses defaults for those fields.

Task and folder security descriptors govern registration/modify/run/delete access; executable and working/output folder security are independent. A task run request can be allowed while the action has no permission to read its program. Read-only private COM inspection for an authorized exact task (replace with verified known task):

```powershell
$scheduler = New-Object -ComObject 'Schedule.Service'
$scheduler.Connect()
$root = $scheduler.GetFolder('\')
# 0x7 requests owner, group and DACL (not SACL).
$root.GetSecurityDescriptor(7)
# $registered = $root.GetTask('ExactAuthorizedName')
# $registered.GetSecurityDescriptor(7)
```

Treat SDDL as object-specific, not file permission text. See [Chapter 04 access checks](../../accounts/docs/accounts-complete.md#6-security-descriptors-acls-and-access-checks). SetSecurityDescriptor methods exist; do not replace task DACLs as a beginner. A task with a privileged account and user-writable script or directory may be a serious misconfiguration even if the task object itself is protected. Separate trusted code, least-privilege output and approved credentials.

## 6. Actions, settings and conditions

### 6.1 Action type and actual process command line

Modern tasks commonly use Exec (program action; COM TASK_ACTION_EXEC=0) or supported COM handler (TASK_ACTION_COM_HANDLER=5, registered CLSID implementation). Legacy email/message actions were deprecated/not supported on modern systems; use supported applications with approved notifications instead. Several actions can be saved in order (up to 32 in supported Task Scheduler 2.0 definitions); their launch/completion history is per action. Do not assume failed earlier action prevents subsequent work without checking actual behavior and application design.

```mermaid
flowchart LR
    T["Task instance"] --> P["Action 1: executable / handler"]
    P --> R["Action result"]
    R --> A["Next configured action if execution continues"]
    A --> E["Task completion status"]
    P --> O["Workload output"]
    A --> O
```

Exec separates Command (executable path), Arguments (single program-specific argument string) and WorkingDirectory (Start in). Use absolute paths and exact engine binary. A PowerShell script is not itself an executable; launch powershell.exe or pwsh.exe with -File. The action is not automatically a CMD or PowerShell parser. Shell operators such as pipes, redirects and environment syntax require the appropriate shell explicitly and must not be assembled from untrusted input. Prefer a reviewed script rather than nested command quoting.

| New-ScheduledTaskAction option | Correct use |
|---|---|
| -Execute | Full executable path, e.g. WindowsPowerShell\v1.0\powershell.exe |
| -Argument | Single argument string for that executable |
| -WorkingDirectory | Existing absolute directory; may otherwise differ from terminal |
| -Id | Optional identifier for action |
| -CimSession | Provider target, not actual runtime program |

```powershell
$engineExample = Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'
$demo = New-ScheduledTaskAction -Execute $engineExample -Argument '-NoProfile -NonInteractive -File "C:\Approved\Report.ps1"' -WorkingDirectory 'C:\Approved'
$demo | Select-Object Execute,Arguments,WorkingDirectory
```

This constructs a definition only; illustrative path does not exist. Do not register. Action path should not include arguments. PowerShell quoting in the outer shell builds a literal argument string; inner double quotes protect script/output paths containing spaces when engine parses. In XML, escape XML syntax; XML escaping does not replace native quoting.

### 6.2 Execution context, output and exit status

Engine flags for the report:

| Flag | Purpose |
|---|---|
| -NoProfile | Do not load PowerShell startup profiles; improves repeatability |
| -NonInteractive | No interactive prompts, errors instead if unsupported prompt |
| -File PATH | Interpret script file; pass script parameters after file path |
| -OutputDirectory PATH | Parameter of our script, not a generic powershell.exe flag |
| exit 0 / exit 1 | Explicit success/failure contract of child process |

Task Scheduler does not automatically save every stdout/stderr line to a log or CSV. The program must write its results and errors to approved output destinations (file, Application provider, product-specific logging). A PowerShell nonterminating error does not necessarily produce failing process exit; use ErrorActionPreference Stop or explicit catch/exit for a controlled script. Windows PowerShell and pwsh have different modules/quoting/runtime behavior; test chosen engine under the same principal. Do not add -ExecutionPolicy Bypass to defeat approved signing/policy. Do not assume user profiles/drive mappings, cwd, HKCU, network tokens or desktop windows are identical to the caller.

Example output vs state: a script can exit 0 but write to the wrong folder. A script may create a file then encounter a failure. Use explicit result code **and** verified output, timestamp, identity and data semantics.

### 6.3 Conditions and scheduler settings

Conditions have often separate enable flag and associated parameters. Check actual saved XML and GUI. These are admission/control rules; not proof actual external dependencies are healthy.

| GUI / XML setting | PowerShell constructor option or note |
|---|---|
| Task Enabled | -Disable sets initially disabled |
| Allow demand start | -DisallowDemandStart disables manual request |
| Stop if going on batteries / no start on batteries | -DontStopIfGoingOnBatteries, -AllowStartIfOnBatteries invert defaults |
| Run only if idle | -RunOnlyIfIdle, -IdleDuration, -IdleWaitTimeout, -DontStopOnIdleEnd, -RestartOnIdle |
| Network available | -RunOnlyIfNetworkAvailable, -NetworkId/-NetworkName for configured profile where supported |
| Wake computer | -WakeToRun requests wake; firmware, policies and power matter |
| Missed schedule | -StartWhenAvailable for eligible missed time-based schedules |
| Max run duration | -ExecutionTimeLimit TimeSpan; time limit 0 can mean unlimited; choose finite for lab |
| Restart on failure | -RestartCount / -RestartInterval; retry is not a periodic trigger |
| MultipleInstances | -MultipleInstances Parallel/Queue/IgnoreNew; StopExisting available through GUI/XML/COM where cmdlet enum does not expose it |
| Stop on time limit / hard termination | -DisallowHardTerminate controls hard termination policy, not guarantee about all child processes |
| Delete expired task after | -DeleteExpiredTaskAfter TimeSpan; only relevant when task/trigger expires |
| Priority | -Priority supported value; not CPU utilization cap |
| Hidden | -Hidden affects default view, not ACL or legitimate absence from inventory |
| Compatibility | -Compatibility version constraints; only if required by target |
| Unified scheduling engine | -UseUnifiedSchedulingEngine where supported; compatibility considerations |
| RemoteApp session | -DisallowStartOnRemoteAppSession where available |

Inspect local syntax for options and parameter types:

```powershell
Get-Command New-ScheduledTaskSettingsSet -Syntax
$settingsExample = New-ScheduledTaskSettingsSet -MultipleInstances IgnoreNew -ExecutionTimeLimit (New-TimeSpan -Minutes 5) -StartWhenAvailable -RestartCount 2 -RestartInterval (New-TimeSpan -Minutes 2)
$settingsExample | Format-List *
```

No task registered. Lab uses IgnoreNew, finite timeout and **no automatic retries** so exactly one new report can be verified. Keep default power rules; stay awake and plugged in. Do not set wake timers or change sleep/network settings for this exercise.

### 6.4 Multiple-instance policy and retry consequences

```mermaid
flowchart TD
    R["New eligible run request"] --> C{"Earlier instance still executing?"}
    C -->|No| START["Start"]
    C -->|Yes| P{"MultipleInstancesPolicy"}
    P -->|Parallel| PARA["Another instance concurrently"]
    P -->|Queue| QUE["Queue until admitted"]
    P -->|IgnoreNew| IGN["Do not start new instance"]
    P -->|StopExisting| STOP["Stop earlier and start new"]
```

| Policy | Effect | Workload implication |
|---|---|---|
| Parallel (COM 0) | Can execute more than one instance | Independent output, locking and downstream capacity needed |
| Queue (COM 1) | New instance after previous completes | Backlog of stale/delayed work possible |
| IgnoreNew (COM 2) | Ignore competing startup request | Appropriate for report where latest fresh result matters |
| StopExisting (COM 3) | Stop old instance, start new | May leave partially written data or incomplete operations |

Restart-on-failure is independent from repetition and multiple-instance policy. If a task performs nonrepeatable side effects (e.g., sending a notification, changing state), retries can duplicate operations. Use idempotent [safe to repeat] operations, unique run identifiers, durable checkpoints and bounded retries. A timeout isn't automatic cleanup of every child process or external transaction. Never use unbounded queue or blind retry to conceal stale output.

### 6.5 Linux comparison and scheduled service interaction

| Linux approach | Windows counterpart |
|---|---|
| crontab -l / list timers | Get-ScheduledTask, Get-ScheduledTaskInfo, schtasks /query |
| cron time expression | Calendar/time triggers, repetition |
| @reboot | Boot trigger |
| systemd timer Persistent | StartWhenAvailable for eligible missed time schedules; behavior differs |
| systemd timer randomized delay | RandomDelay where supported |
| run as specified account | Task principal/logon type/run level |
| stdout/stderr redirection | Application-owned outputs or explicit reviewed wrapper/script |
| flock to avoid overlap | MultipleInstancesPolicy plus application locks if several registrations/processes share resources |
| journalctl / cron log | Scheduler Operational and separate workload logs |

A recurring task may monitor an actual Windows service using a read-only workload probe ([Chapter 05](../../services/docs/services-complete.md#102-desired-state-bounded-monitoring-and-explicit-decisions)). A Running service is not a successful scheduled report. Avoid an automatic "restart everything" loop. Design deliberate health evidence and escalation.

## 7. Prepare and test a workload

### 7.1 Report contract and test identity

The handbook already contains two scripts: [ChannelHealth.ps1](../../powershell/scripts/ChannelHealth.ps1) reads metadata of System and Application channels, writes one new CSV per run and returns explicit exit code; [Test-ChannelReport.ps1](../scripts/Test-ChannelReport.ps1) checks exactly two distinct channels, time window, host/identity, filename and basic numeric/enabled fields. It exports no event message content. [Test-ReportExamples.ps1](../scripts/Test-ReportExamples.ps1) tests report generation and negative cases without registering tasks. Review files before execution. Do not claim record counts prove the whole event log pipeline or collector freshness.

```mermaid
flowchart LR
    A["Task action: powershell.exe"] --> S["ChannelHealth.ps1"]
    S --> G["Get-WinEvent -ListLog System/Application"]
    G --> T["UTC timestamp, account, host, two metadata rows"]
    T --> CSV["New private CSV per run"]
    CSV --> V["Test-ChannelReport.ps1"]
    V --> R["Verified data or explicit failure"]
    S --> X["Child exit code"]
```

The report is an ordinary read-only admin diagnostic, but writes a file. Use the intended ordinary user's interactive token. The script and output are owned by that ordinary account, never run them elevated or from a shared writable directory with other writers. For actual unattended privileged workload code must reside in a protected installer-controlled directory with only approved maintainers able to modify it; a separate output directory should be writable only by the necessary runtime identity.

### 7.2 Ordinary console preflight

On snapshot-capable local VM, open **non-elevated 64-bit Windows PowerShell 5.1**, move to repository top folder. Keep console through cleanup. Names are unique, output in your private LocalAppData. Record values privately. Stop if permission/policy prevents operations; do not change rights merely to continue.

```powershell
if ($PSVersionTable.PSEdition -ne 'Desktop' -or
    $PSVersionTable.PSVersion.Major -ne 5 -or -not [Environment]::Is64BitProcess) {
    throw 'Use ordinary 64-bit Windows PowerShell 5.1'
}
$wid = [Security.Principal.WindowsIdentity]::GetCurrent()
$wp = [Security.Principal.WindowsPrincipal]::new($wid)
if ($wp.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) { throw 'Use non-elevated console' }
$identity = $wid.Name
$identitySid = $wid.User.Value
$scriptPath = (Resolve-Path -LiteralPath '.\02-windows\powershell\scripts\ChannelHealth.ps1' -ErrorAction Stop).Path
$checker = (Resolve-Path -LiteralPath '.\02-windows\scheduled-tasks\scripts\Test-ChannelReport.ps1' -ErrorAction Stop).Path
$scriptHash = (Get-FileHash -LiteralPath $scriptPath -Algorithm SHA256 -ErrorAction Stop).Hash
$engine = Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'
if (-not (Test-Path -LiteralPath $engine -PathType Leaf)) { throw 'Engine missing' }
$tag = [guid]::NewGuid().ToString('N')
$taskName = "LabChannelHealth-$tag"
$taskPath = '\'
$fullName = $taskPath + $taskName
$outDir = Join-Path $env:LOCALAPPDATA $taskName
if (Test-Path -LiteralPath $outDir) { throw 'Existing output directory' }
$null = New-Item -ItemType Directory -Path $outDir -ErrorAction Stop
$taskName
$fullName
$outDir
$identity
$identitySid
$scriptHash
Get-Acl -LiteralPath $outDir | Select-Object Owner,AccessToString
```

Do not reuse an older output directory or task. If initial state conflicts, use fresh VM/name and cleanup only owned resources. Check parent directory and script hash against source; hash is change detection, not a trust guarantee. Never overwrite a task using -Force.

### 7.3 Standalone positive and negative check

```powershell
$begin = [DateTimeOffset]::UtcNow
& $engine -NoProfile -NonInteractive -File $scriptPath -OutputDirectory $outDir
$code = $LASTEXITCODE
$end = [DateTimeOffset]::UtcNow
if ($code -ne 0) { throw "Standalone script failed with exit $code" }
$first = @(Get-ChildItem -LiteralPath $outDir -File -Filter '*.csv' -ErrorAction Stop)
if ($first.Count -ne 1) { throw 'Expected exactly one standalone report' }
& $checker -LiteralPath $first[0].FullName -Since $begin -Until $end -ExpectedIdentity $identity
Import-Csv -LiteralPath $first[0].FullName |
    Select-Object Computer,Identity,Channel,Enabled,Count,CapacityBytes,Mode
```

Illustrative output, values depend on machine:

```text
Computer Identity  Channel     Enabled Count CapacityBytes
-------- --------  -------     ------- ----- -------------
CL01     LAB\Priya System      True    831   20971520
CL01     LAB\Priya Application True    312   20971520
```

Expect checker result Matched, one System row and one Application row. Some enabled channels can be empty. Filename and both row timestamps correspond to start time in UTC, not completion time. Negative case: require same existing file to be in tomorrow's time range; don't change OS clock.

```powershell
try {
    & $checker -LiteralPath $first[0].FullName -Since $end.AddDays(1) -Until $end.AddDays(2) -ExpectedIdentity $identity
    throw 'Unexpected acceptance of stale report'
} catch {
    if ($_.Exception.Message -notmatch 'Report timestamp outside') { throw }
    'Expected stale report rejection'
}
```

The standalone check proves script/engine/account work in this context. It does not prove Scheduler will launch it. Leave first valid file as baseline. Read-only [Test-ReportExamples.ps1](../scripts/Test-ReportExamples.ps1) adds synthetic negative cases (wrong host, account, timestamp, duplicate/missing rows etc.); run in separately approved test environment.

### 7.4 Optional history and audit before registration

Core lab works without history. An administrator may separately inspect/enable shared scheduler history and applicable Security auditing only on this disposable locally managed VM. These settings affect other tasks; on managed hosts use policy owner, not ad hoc commands. Record both initial success/failure flags and channel enabled state before change. Use a separate admin console; preserve its variables until Part 12. If you cannot obtain approved permissions, skip enablement and label evidence unavailable.

```powershell
# Separate administrator console:
$history = 'Microsoft-Windows-TaskScheduler/Operational'
$historyBefore = (Get-WinEvent -ListLog $history -ErrorAction Stop).IsEnabled
$historyBefore
wevtutil.exe gl $history
auditpol.exe /get /subcategory:"Other Object Access Events"
$from = Get-Date
```

Enable All Tasks History in GUI is shared Operational channel enablement. If history was disabled and this change is authorized:

```powershell
$changedHistory = $false
if (-not $historyBefore) {
    wevtutil.exe sl $history /e:true
    if ($LASTEXITCODE -ne 0) { throw 'History enable failed; inspect before proceeding' }
    $changedHistory = $true
}
Get-WinEvent -ListLog $history | Select-Object LogName,IsEnabled,RecordCount,MaximumSizeInBytes
```

For Security 4698–4702 the relevant subcategory is Other Object Access Events, Success. Localized subcategory names differ: use auditpol /list /subcategory:*; use the actual approved name. Only if success originally disabled and you are authorized to change local audit policy, set success **without** changing failure. Record changed status and verify both flags. If success already enabled, do not run mutation.

```
auditpol.exe /set /subcategory:"Other Object Access Events" /success:enable
auditpol.exe /get /subcategory:"Other Object Access Events"
```

If you changed success, restore success:disable after final deletion/evidence, even if lab fails. Never clear Security or Operational channel. If a policy refresh changes settings while lab runs, contact policy owner; do not blindly override. The optional admin console later queries the exact task and time range. Chapter 17 covers event retention and forwarding, including [advanced audit policy](../../logging/docs/logging.md#33-apply-one-domain-audit-policy).

## 8. Register, run and verify

### 8.1 Construct the registration objects

Return to the original ordinary shell. Stay signed in, awake and plugged in until timed run. No task register yet. Choose intentionally short finite time limit and IgnoreNew, no retry, no catch-up for this one-time occurrence.

```powershell
$arguments = '-NoProfile -NonInteractive -File "{0}" -OutputDirectory "{1}"' -f $scriptPath,$outDir
$working = Split-Path -Parent $scriptPath
$action = New-ScheduledTaskAction -Execute $engine -Argument $arguments -WorkingDirectory $working
$principal = New-ScheduledTaskPrincipal -UserId $identity -LogonType Interactive -RunLevel Limited
$settings = New-ScheduledTaskSettingsSet -MultipleInstances IgnoreNew -ExecutionTimeLimit (New-TimeSpan -Minutes 5)
$action | Select-Object Execute,Arguments,WorkingDirectory
$principal | Select-Object UserId,LogonType,RunLevel
$settings | Select-Object Enabled,MultipleInstances,ExecutionTimeLimit,StartWhenAvailable
```

Read the values; don't change credentials, enable wake or add unrestricted retries. The exact arguments are safe paths for this lab. GUI mapping: Create Task → General current user/logged-on only, no highest privileges; Triggers once; Actions Program/script=engine and Add arguments=arguments and Start in=working; Conditions/Settings as above; no duplicate registration.

### 8.2 Register exact task and inspect definition

Run these lines together just before intended trigger. Choose a future time; if registration fails, stop, inspect and do not change principal or replace existing. Check no existing matching registration including hidden where visible; creation uses no -Force. The GUID name reduces collision risk.

```powershell
if ($taskName -notmatch '^LabChannelHealth-[0-9a-f]{32}$' -or $taskPath -ne '\') {
    throw 'Unexpected lab name or path'
}
$preSvc = New-Object -ComObject 'Schedule.Service'
$preSvc.Connect()
$preFolder = $preSvc.GetFolder('\')
if ($preFolder.GetTasks(1) | Where-Object Name -eq $taskName) {
    throw 'Existing task: do not overwrite'
}
if ((Get-FileHash -LiteralPath $scriptPath -Algorithm SHA256 -ErrorAction Stop).Hash -ne $scriptHash) {
    throw 'Script changed'
}
$baseline = @((Get-ChildItem -LiteralPath $outDir -File -Filter '*.csv' -ErrorAction Stop).FullName)
$registeredAt = [DateTimeOffset]::UtcNow
$due = (Get-Date).AddMinutes(3)
$trigger = New-ScheduledTaskTrigger -Once -At $due
$definition = New-ScheduledTask -Action $action -Trigger $trigger -Principal $principal -Settings $settings -Description 'Disposable handbook report'
Register-ScheduledTask -TaskName $taskName -TaskPath $taskPath -InputObject $definition -ErrorAction Stop | Out-Null
$task = Get-ScheduledTask -TaskPath $taskPath -TaskName $taskName -ErrorAction Stop
$info = Get-ScheduledTaskInfo -InputObject $task -ErrorAction Stop
$priorLast = $info.LastRunTime
$info | Select-Object LastRunTime,NextRunTime,LastTaskResult,NumberOfMissedRuns
[xml]$saved = Export-ScheduledTask -TaskName $taskName -TaskPath $taskPath -ErrorAction Stop
$saved.Task.Principals.Principal | Select-Object UserId,LogonType,RunLevel
$saved.Task.Triggers.ChildNodes | Select-Object LocalName,StartBoundary,Enabled
$saved.Task.Actions.Exec | Select-Object Command,Arguments,WorkingDirectory
```

Expected next local start approximately due. XML may use SID instead of account name. Check saved action and principal after registration (API validates definition, not runtime). If the first captured LastRunTime is already on or after registration, the baseline was taken too late. Inspect the actual timed occurrence and independent report, or clean up and repeat in a fresh lab; do not launch an extra instance to make the next check pass. If registration changed unexpectedly, stop.

### 8.3 Guard the exact lab registration

Use same shell from Part 7. This guard compares exact name/path, actual account SID, limited interactive principal, sole action command/arguments/working path and source hash. It is not a comprehensive authorization check, but helps avoid mutation of another task.

```powershell
function Assert-HBTask {
    if ($taskName -notmatch '^LabChannelHealth-[0-9a-f]{32}$' -or $taskPath -ne '\' -or
        $outDir -ne (Join-Path $env:LOCALAPPDATA $taskName)) { throw 'Unexpected lab variables' }
    $t = Get-ScheduledTask -TaskName $taskName -TaskPath $taskPath -ErrorAction Stop
    if (@($t).Count -ne 1 -or $t.TaskName -ne $taskName -or $t.TaskPath -ne $taskPath) {
        throw 'Task identity differs'
    }
    $uid = [string]$t.Principal.UserId
    if ($uid -match '^S-1-') {
        $sid = ([Security.Principal.SecurityIdentifier]::new($uid)).Value
    } else {
        $sid = ([Security.Principal.NTAccount]::new($uid)).Translate([Security.Principal.SecurityIdentifier]).Value
    }
    if ($sid -ne $identitySid -or [string]$t.Principal.LogonType -ne 'Interactive' -or
        [string]$t.Principal.RunLevel -ne 'Limited' -or @($t.Actions).Count -ne 1 -or
        $t.Actions[0].Execute -ne $engine -or $t.Actions[0].Arguments -ne $arguments -or
        $t.Actions[0].WorkingDirectory -ne $working -or
        (Get-FileHash -LiteralPath $scriptPath -Algorithm SHA256 -ErrorAction Stop).Hash -ne $scriptHash) {
        throw 'Unexpected principal, action or source: inspect, do not operate'
    }
    $t
}
$null = Assert-HBTask
```

If actual version returns a different representation, inspect XML and compare semantic identity/values; do not relax guard blindly. For cleanup after partial failure, revert disposable snapshot if exact ownership is unclear.

### 8.4 Verify the timed run with deadline and data contract

A request/start, process exit and completed workload are separate. Wait for the scheduled occurrence without clicking Run. This function checks a newer last-run time and absence of running/queued state, exact one newly created file, and checker. It uses monotonic measurement for wait deadline and a one-second local display margin for compare. The checker requires UTC report start in valid range. A separate writer would invalidate experiment; keep all lab files private.

```powershell
function Wait-HBTaskReport {
    param([DateTime]$PreviousLast,[DateTimeOffset]$NotBefore,[string[]]$PriorFiles,[int]$TimeoutSeconds)
    $timer = [Diagnostics.Stopwatch]::StartNew()
    do {
        $current = Assert-HBTask
        $run = Get-ScheduledTaskInfo -InputObject $current -ErrorAction Stop
        if ($current.State -notin @('Running','Queued') -and
            $run.LastRunTime -gt $PreviousLast -and
            ([DateTimeOffset]$run.LastRunTime).AddSeconds(1) -ge $NotBefore) {
            if ($run.LastTaskResult -ne 0) { throw "Run result $($run.LastTaskResult)" }
            $new = @(Get-ChildItem -LiteralPath $outDir -File -Filter '*.csv' -ErrorAction Stop |
                Where-Object { $_.FullName -notin $PriorFiles })
            if ($new.Count -ne 1) { throw "Expected exactly one new report, found $($new.Count)" }
            $low = ([DateTimeOffset]$run.LastRunTime).AddSeconds(-1)
            & $checker -LiteralPath $new[0].FullName -Since $low -Until ([DateTimeOffset]::UtcNow) -ExpectedIdentity $identity
            return
        }
        Start-Sleep -Seconds 2
    } while ($timer.Elapsed.TotalSeconds -lt $TimeoutSeconds)
    throw 'No completed new run established before deadline'
}
Wait-HBTaskReport -PreviousLast $priorLast -NotBefore ([DateTimeOffset]$due) -PriorFiles $baseline -TimeoutSeconds 540
```

Expect Matched. The time limit allows the 3-minute wait and 5-minute execution limit plus a margin. If it fails, do not start a second test blindly. Observe exact state and history, script path and current session. The last status alone cannot establish which trigger initiated it; history provides trigger evidence in Part 9.

### 8.5 Manual launch and controlled enable/disable change

First confirm completed timed run and expected output. Task Start-ScheduledTask returns after requesting a start; it is not synchronous work completion.

```powershell
$t = Assert-HBTask
if ($t.State -in @('Running','Queued')) { throw 'Previous run not completed' }
$last = (Get-ScheduledTaskInfo -InputObject $t -ErrorAction Stop).LastRunTime
$filesBeforeManual = @((Get-ChildItem -LiteralPath $outDir -File -Filter '*.csv' -ErrorAction Stop).FullName)
if ($filesBeforeManual.Count -ne 2) { throw 'Expected standalone and timed reports' }
Start-Sleep -Seconds 2
$manualAt = [DateTimeOffset]::UtcNow
Start-ScheduledTask -TaskPath $taskPath -TaskName $taskName -ErrorAction Stop
Wait-HBTaskReport -PreviousLast $last -NotBefore $manualAt -PriorFiles $filesBeforeManual -TimeoutSeconds 330
```

Expect third file and a distinct run (different instance ID when history available); no new registration needed. Native equivalent for this exact lab is `schtasks.exe /run /tn $fullName` followed by the same independent verification, but **do not run it too** unless deliberately recording another expected baseline. Compare manual and timed trigger record; don't infer from output alone.

Controlled change of Enabled setting, only after all runs completed. Capture before-state and restore exact original. No modifications of old report data or trigger schedule.

```powershell
$t = Assert-HBTask
if ($t.State -in @('Running','Queued')) { throw 'Task active; wait or diagnose' }
$wasEnabled = [bool]$t.Settings.Enabled
if (-not $wasEnabled) { throw 'Unexpected disabled task' }
try {
    Disable-ScheduledTask -TaskPath $taskPath -TaskName $taskName -ErrorAction Stop | Out-Null
    Get-ScheduledTask -TaskPath $taskPath -TaskName $taskName | Select-Object TaskName,State
} finally {
    $null = Assert-HBTask
    if ($wasEnabled) { Enable-ScheduledTask -TaskPath $taskPath -TaskName $taskName -ErrorAction Stop | Out-Null }
    else { Disable-ScheduledTask -TaskPath $taskPath -TaskName $taskName -ErrorAction Stop | Out-Null }
}
$restored = Assert-HBTask
if ([bool]$restored.Settings.Enabled -ne $wasEnabled) { throw 'Enable restore differs' }
```

Check 4701/4700 if applicable; 142 is disable in Operational. Do not alter a production task. A disable operation does not necessarily terminate already executing processes; wait/stop separately if authorized. This expired once-trigger has no upcoming intended automatic occurrence; cleanup in Part 12. To practice XML event/recurrence on a **separate** task, use 06.01 after cleanup.

## 9. Logs, history and result codes

### 9.1 Which component generates which evidence?

```mermaid
flowchart TD
    A["Definition registration and mutation"] --> S["Schedule provider: Operational events"]
    A --> SEC["Security auditing: subject and task data"]
    T["Trigger / instance / action"] --> S
    T --> P["Process creation / logon auditing when enabled"]
    T --> W["Workload file or application log"]
    S --> EVT["Windows Event Log service: channel files"]
    SEC --> EVT
    P --> EVT
    EVT --> COL["Optional event forwarding / collector"]
    W --> F["Independent file validation / file collector"]
```

Task Scheduler History tab is a view of Microsoft-Windows-TaskScheduler/Operational, not a separate file per task. Security events identify audited registration mutations; process and logon auditing provide other evidence. Application output is produced by the workload, not the scheduling engine. Scheduler logs are structured Windows Event Log records persisted in configured EVTX channels, not plain text. Query with Get-WinEvent/wevtutil, don't Get-Content EVTX. Exported XML task definition is not an event log.

```powershell
Get-WinEvent -ListLog 'Microsoft-Windows-TaskScheduler/Operational' |
    Select-Object LogName,IsEnabled,LogMode,RecordCount,MaximumSizeInBytes,LogFilePath
wevtutil.exe gl 'Microsoft-Windows-TaskScheduler/Operational'
```

Channel enablement, retention/overwrite/auto-backup, read access and forwarding selection are separate. Enabling a channel later does not reconstruct history. See [log lifecycle](../../logging/docs/log-lifecycle.md) and [collection](../../collection/docs/collection-complete.md).

### 9.2 Operational event catalogue and task instance correlation

The following describes common events in **Microsoft-Windows-TaskScheduler/Operational**, provider Microsoft-Windows-TaskScheduler. Check provider metadata and actual event XML on your version; not every possible event appears for every execution. This is not an unconditional sequence.

| ID | Meaning / interpretation |
|---:|---|
| 100 | Task instance started |
| 101 | Task start failed, not whole task completion |
| 102 | Whole task instance completed, not each individual action |
| 103 | Action start failure where emitted |
| 106 | Task registered |
| 107 | Schedule-triggered task request/start indication |
| 108 | Event-triggered task indication where emitted |
| 110 | User/demand-triggered task indication |
| 111 | Task terminated |
| 118 | Computer startup-triggered task indication |
| 119 | Logon-triggered task indication |
| 129 | Task process created, inspect process ID and instance |
| 140 | Task registration updated |
| 141 | Task registration deleted |
| 142 | Task disabled |
| 200 | Individual action started |
| 201 | Individual action completed, inspect result code |
| 202 | Action failure where emitted |
| 203 | Individual action failed to start |

```mermaid
flowchart TD
    T["Eligible trigger: 107 schedule or 110 demand etc."] --> ST{"Instance starts?"}
    ST -->|No| F["101 start failure"]
    ST -->|Yes| I["100 instance started"]
    I --> A{"Action launches?"}
    A -->|No| AF["103 or 203 where emitted"]
    A -->|Yes| AS["200 action started"]
    AS --> AC["201 action completed and result"]
    AC --> M{"More actions?"}
    M -->|Yes| A
    M -->|No| FIN["102 task instance completed"]
    I -.-> TERM["111 termination if applicable"]
    AS --> OUT["Independent workload output"]
```

Event 100 is not proof an action executable actually opened; 200 is action-level; 201's code describes that action; 102 concerns task instance. A task with multiple actions can emit multiple 200/201 pairs. Do not reinterpret a 102 as task deletion or 101 as success. Inspect built-in provider definitions:

```powershell
$ids = 100,101,102,103,106,107,108,110,111,118,119,129,140,141,142,200,201,202,203
(Get-WinEvent -ListProvider 'Microsoft-Windows-TaskScheduler' -ErrorAction Stop).Events |
    Where-Object Id -in $ids | Sort-Object Id,Version | Select-Object Id,Version,Description
```

Descriptions may be localized or unavailable depending on message resources. Confirm field names by event XML. [NXLog supporting event map](https://docs.nxlog.com/integrations/os/windows-task-scheduler.html) and [Australian Cyber Security Centre SIEM guidance](https://www.cyber.gov.au/publication/priority-logs-for-siem-ingestion-practitioner-guidance) are additional references.

### 9.3 Security registration auditing and other sources

| ID | Security auditing meaning |
|---:|---|
| 4698 | Scheduled task created; TaskName, TaskContent where present |
| 4699 | Scheduled task deleted |
| 4700 | Scheduled task enabled |
| 4701 | Scheduled task disabled |
| 4702 | Scheduled task updated; new definition content where present |
| 4624 / 4625 | Applicable successful or failed logon; type 4 for batch when actually used |
| 4688 / 4689 | Process creation/termination with applicable policy; command line has separate auditing setting |
| 4657 | Registry value modified only with applicable policy and SACL; not comprehensive supported task-change auditing |
| 4670 | Permissions changed on audited objects where applicable |

4698–4702 require appropriate Other Object Access Events auditing before action. SubjectUserSid/SubjectUserName/SubjectDomainName/SubjectLogonId describe actor; TaskName identifies exact task path; TaskContent or TaskContentNew contains XML. Newer event versions may include client process IDs, parent process IDs or other registration-related fields. These are actor metadata, not runtime account. Inspect nested XML Principal, Triggers, Actions privately without exporting passwords/arguments to broad audiences.

Security logon and process records are independently configured. Event record IDs are per channel; different channel EventRecordID values don't join. A logon ID is host-local and boot/session-scoped. Compare machine, time, task name, task instance, actual process IDs/creation time and output. Do not assign all events to only one instance when several overlapping runs exist.

### 9.4 Query and decode exact lab records

In separate authorized history console, use initial $from and $history from Part 7.4 (or choose a narrow window if only inspecting existing). Paste full name safely; no broad wildcard mutation. This function reads named EventData using namespace-neutral XML node selection, handles fields absent, preserves no-match versus failure and does not expose TaskContent by default.

```powershell
# Admin/read-authorized console:
$fullName = Read-Host 'Paste full task path from ordinary console (leading backslash)'
if ($fullName -notmatch '^\\LabChannelHealth-[0-9a-f]{32}$') { throw 'Unexpected lab task path' }
function Find-HBLabTaskEvent {
    param([hashtable]$Filter,[string]$ExactName)
    try {
        $records = Get-WinEvent -FilterHashtable $Filter -ErrorAction Stop
    } catch {
        if ($_.FullyQualifiedErrorId -match '^NoMatchingEventsFound') { return }
        throw
    }
    foreach ($record in $records) {
        [xml]$doc = $record.ToXml()
        $fields = @{}
        foreach ($node in $doc.SelectNodes("//*[local-name()='EventData']/*[local-name()='Data']")) {
            $key = $node.GetAttribute('Name')
            if ($key) { $fields[$key] = $node.InnerText }
        }
        if ($fields['TaskName'] -ne $ExactName) { continue }
        $instance = $fields['TaskInstanceId']
        if (-not $instance) { $instance = $fields['InstanceId'] }
        [pscustomobject]@{
            Host = $record.MachineName
            Utc = $record.TimeCreated.ToUniversalTime()
            Channel = $record.LogName
            EventId = $record.Id
            RecordId = $record.RecordId
            InstanceId = $instance
            ActionName = $fields['ActionName']
            ResultCode = $fields['ResultCode']
            SubjectSid = $fields['SubjectUserSid']
            UserContext = $fields['UserContext']
        }
    }
}
$ops = @(Find-HBLabTaskEvent -Filter @{LogName=$history;StartTime=$from;Id=100,101,102,103,106,107,108,110,111,118,119,129,140,141,142,200,201,202,203} -ExactName $fullName)
$ops | Sort-Object Utc | Format-Table -AutoSize
$ops | Where-Object InstanceId | Group-Object InstanceId |
    Select-Object Name,Count,@{n='EventIds';e={($_.Group | Sort-Object Utc).EventId -join ','}}
Find-HBLabTaskEvent -Filter @{LogName='Security';Id=4698,4699,4700,4701,4702;StartTime=$from} -ExactName $fullName |
    Sort-Object Utc
```

If actual payload has UserData or different field names, inspect original Details → XML privately instead of loosening match. No event is proof only if channel/policy/retention/access/time and expected generation are demonstrated. A manual and timed run should have distinct instance history where available. Correlate exact action result and start/output time, not earliest/latest event from entire channel.

### 9.5 LastTaskResult, HRESULT and application exit code

```powershell
# Ordinary lab console
$t = Assert-HBTask
$info = Get-ScheduledTaskInfo -InputObject $t -ErrorAction Stop
$info | Select-Object LastRunTime,NextRunTime,LastTaskResult,NumberOfMissedRuns
# Preserve raw unsigned 32-bit representation even if exposed as signed.
$raw = [int64]$info.LastTaskResult
$u = [uint32]($raw -band 4294967295L)
'0x{0:X8}' -f $u
```

| Value | Likely interpretation in documented context |
|---|---|
| 0x00000000 (0) | Success result; this report's child explicitly exits 0 |
| 0x00000001 (1) | Could be application exit 1; our script deliberately uses it on failure |
| 0x00041300 | SCHED_S_TASK_READY |
| 0x00041301 | SCHED_S_TASK_RUNNING |
| 0x00041302 | SCHED_S_TASK_DISABLED |
| 0x00041303 | SCHED_S_TASK_HAS_NOT_RUN |
| 0x00041304 | SCHED_S_TASK_NO_MORE_RUNS |
| 0x00041306 | SCHED_S_TASK_TERMINATED |
| 0x8004130F | SCHED_E_ACCOUNT_INFORMATION_NOT_SET |
| 0x8004131F | SCHED_E_ALREADY_RUNNING |
| 0x80041320 | SCHED_E_USER_NOT_LOGGED_ON |
| 0x80070002 | HRESULT from Win32 error 2, commonly file not found |
| 0x80070005 | HRESULT from Win32 error 5, access denied |
| 0x8007052E | HRESULT from Win32 error 1326, logon failure |

The shown value can be a scheduler status, COM HRESULT, Win32 error encoded into HRESULT or program-defined exit status. High-bit HRESULT indicates failure in that API context, but arbitrary applications may return their own values. Decode only a documented HRESULT_FROM_WIN32 facility 7 as Win32 low word; don't reduce every 32-bit value to decimal low byte. Example `net.exe helpmsg 1326` translates Win32 error 1326, not arbitrary task exit. See [Microsoft error and success constants](https://learn.microsoft.com/en-us/windows/win32/taskschd/task-scheduler-error-and-success-constants). Check actual per-action code and local script logs. If last result was 0 but no fresh/valid report, investigation remains open.

## 10. Automation and administration

### 10.1 ScheduledTasks cmdlet operation map and options

```powershell
Get-Command -Module ScheduledTasks | Sort-Object Verb,Noun
Get-Command Register-ScheduledTask,Set-ScheduledTask,Unregister-ScheduledTask -Syntax
Get-Help Register-ScheduledTask -Full
```

| Operation | Cmdlet / parameter families |
|---|---|
| Enumerate | Get-ScheduledTask -TaskName/-TaskPath/-CimSession |
| Instance summary | Get-ScheduledTaskInfo -InputObject or name/path |
| Build components | New-ScheduledTaskAction, New-ScheduledTaskTrigger, New-ScheduledTaskPrincipal, New-ScheduledTaskSettingsSet |
| Assemble | New-ScheduledTask -Action/-Trigger/-Principal/-Settings/-Description; no registration |
| Register components | Register-ScheduledTask -TaskName/-TaskPath/-Action/-Trigger/-Principal/-Settings |
| Register definition | Register-ScheduledTask -InputObject plus name/path |
| Register XML | Register-ScheduledTask -Xml string plus exact name/path; review all settings before |
| Account-specific registration | -User/-Password supported by applicable sets; no plaintext usage in labs |
| Update | Set-ScheduledTask -InputObject or name/path, supported action/trigger/settings/principal changes |
| Export | Export-ScheduledTask -TaskName/-TaskPath or input object; returns XML text |
| Demand start | Start-ScheduledTask -TaskName/-TaskPath or -InputObject |
| Stop | Stop-ScheduledTask with exact registration; not general process-kill |
| Disable / enable | Disable-ScheduledTask / Enable-ScheduledTask exact name/path or input |
| Delete | Unregister-ScheduledTask exact name/path or input; -Confirm controls confirmation |
| Remote/concurrency | -CimSession/-ThrottleLimit/-AsJob where exposed; invocation, not scheduled-work background settings |

Register -Force may overwrite existing definition; never use in labs. -WhatIf/-Confirm availability depends on cmdlet and set; inspect local help, never assume -WhatIf performs validation of credentials or application. Set-ScheduledTask with -Trigger may replace complete trigger list; same with action list. Read exported definition before change. Registration may activate on-registration triggers, and future settings may trigger early. Avoid simultaneously deploying another task with same purpose.

### 10.2 Native schtasks management and schedule modifiers

Read `schtasks.exe /create /?`, /change /?, /query /?, /run /?, /end /?, /delete /?. Native grammar uses /TN full path, /TR task command line, /SC schedule, /MO modifier with type-specific semantics. Use API/PowerShell or XML for precise arguments and working directory rather than manually nesting shell quoting. Examples here are **syntax reference**, not commands to register additional tasks alongside the lab.

| /create schedule | Major options |
|---|---|
| MINUTE | /MO interval in minutes, /ST, /SD, /ED as applicable |
| HOURLY | /MO interval in hours |
| DAILY | /MO days, /ST time |
| WEEKLY | /MO weeks, /D weekdays, /ST |
| MONTHLY | /MO interval or ordinal modifiers, /D day/weekday as applicable, /M months |
| ONCE | /ST time, /SD date, no repeating calendar modifier |
| ONSTART | Operating system startup, optional /DELAY supported |
| ONLOGON | Logon trigger, applicable delay/identity rules |
| ONIDLE | /I idle minutes |
| ONEVENT | /EC channel and /MO XPath filter, support depends on version |

| Common switch | Role |
|---|---|
| /TN | Full registered folder/name |
| /TR | Executable command line including program-specific arguments |
| /ST, /SD, /ED | Start time, start date, end date; regional date formatting matters |
| /RI | Repetition interval, minutes where applicable |
| /ET or /DU | End time or duration; some sets exclusive |
| /K | Terminate at configured end/duration where applicable |
| /DELAY | Delay for supported startup/logon/event schedule types |
| /RU | Runtime user; distinguish /U for remote management credentials |
| /RP | Password option exists; never put it in command line |
| /IT | Interactive token behavior for supported user/schedule |
| /NP | No password stored for supported accounts, local-only execution restrictions |
| /RL LIMITED or HIGHEST | Run level; protect least privilege |
| /XML | Register reviewed XML instead of ordinary schedule construction |
| /F | Force overwrite/remove confirmation; avoid in lab |
| /Z | Delete task at completion of end schedule as applicable |
| /V1 | Legacy compatibility; not normal on modern Windows |
| /HRESULT | Return HRESULT format where supported |

Illustrative grammar: `schtasks.exe /create /tn "\ExampleReport" /tr "C:\Approved\Report.exe" /sc daily /mo 1 /st 09:00 /it /rl limited`. Illustrative path only; **do not run**. Native CLI's working directory is less direct than New-ScheduledTaskAction and XML; use explicit absolute paths and approved installer. Read the documented modifier restrictions for each schedule type (monthly ordinal versus numeric day/interval, locale). Our actual registration used typed DateTime and structured action options.

| Verb for exact verified task | Meaning |
|---|---|
| /query /tn NAME /v /fo list | inspect saved/runtime summary |
| /query /tn NAME /xml | export definition text |
| /run /tn NAME | demand request, still principal and applicable constraints |
| /end /tn NAME | end scheduled task instance(s) through scheduler, not necessarily all child work |
| /change /tn NAME /disable or /enable | change enablement |
| /change /tn NAME /tr ... /st ... /ri ... | limited field changes; inspect exact syntax |
| /delete /tn NAME | delete only exact owned registration; confirm |

Never run /delete /tn * or batch disable on a wildcard. Remote flags /S, /U, /P affect management connection, not principal; don't pass credentials on CLI. Check native code immediately and independently query configuration/output. [Official schtasks reference](https://learn.microsoft.com/en-us/windows/win32/taskschd/schtasks).

### 10.3 Inventory, comparison and deployment

Use [Get-TaskInventory.ps1](../scripts/Get-TaskInventory.ps1) from approved root checkout. It records metadata, including read status, not arguments/passwords. A read unavailable result is unknown, not stopped. Protect report because identity/name metadata may be sensitive.

```powershell
$inventory = (Resolve-Path '.\02-windows\scheduled-tasks\scripts\Get-TaskInventory.ps1').Path
$inventoryRows = @(& $inventory)
$inventoryRows | Group-Object State | Select-Object Name,Count
$inventoryRows | Where-Object { $_.ReadStatus -ne 'Read' } |
    Select-Object TaskPath,TaskName,ReadStatus
$inventoryRows | Where-Object { $_.Principal -and $_.RunLevel -eq 'Highest' } |
    Select-Object TaskPath,TaskName,Principal,State
```

This is review, not instruction to disable high-level tasks; many OS tasks require such identities. For recurring automation compare path and name, normalized principal SID, trigger, action, settings, enabled state and owning installer/change record. Keep previous approved XML and ACL/security separately; credentials held in approved provisioning mechanism. Compare before write, not unconditional -Force. Give only actual runtime permissions.

```mermaid
flowchart TD
    V["Reviewed versioned definition and ownership"] --> O["Inspect current exact task"]
    O --> C{"Expected configuration?"}
    C -->|Yes| H["Check next trigger and actual workload"]
    C -->|No| P["Review drift and change approval"]
    P --> B["Capture prior approved definition, ACL and recovery"]
    B --> R["Supported create/update on exact target"]
    R --> Q["Read back XML and principal"]
    Q --> H
    H --> E["Verify fresh result / rollback if needed"]
```

Versioned XML example, COM validation and non-overwriting registration in [06.01](task-scheduler-reference.md). Use product installers or [Group Policy Preferences](../../active-directory/docs/group-policy-advanced.md) after AD: Create, Update, Replace and Delete have different effects and item-level targeting; a policy-applied task can be overwritten or recreated on refresh. Do not have local script and GPO compete for same registration.

### 10.4 Remote administration and monitoring limitations

```mermaid
flowchart LR
    O["Authorized admin host"] --> N["schtasks /S or COM Connect"]
    O --> C["New-CimSession + ScheduledTasks"]
    O --> P["Invoke-Command"]
    N --> RPC["Scheduler RPC"]
    C --> WS["WS-Man or approved DCOM provider"]
    P --> WIN["Authorized WinRM endpoint"]
    RPC --> S["Target Schedule service"]
    WS --> S
    WIN --> S
```

Examples for later approved domain lab, deliberately commented:

```powershell
# schtasks.exe /query /s FS01 /fo list
# $cs = New-CimSession -ComputerName FS01 -ErrorAction Stop
# try { Get-ScheduledTask -CimSession $cs -ErrorAction Stop | Select TaskPath,TaskName,State }
# finally { Remove-CimSession -CimSession $cs }
# Invoke-Command -ComputerName FS01 -ScriptBlock { Get-ScheduledTask | Select TaskPath,TaskName,State }
```

Remote reachability not permission, and management identity not runtime identity. Use supported auth, firewall and delegated scope; do not disable security for a lab. A remote action path refers to the target host, not workstation. Compare target clocks and identity. See [Chapter 14](../../remote-management/docs/remote-management.md).

## 11. Troubleshooting and defensive review

### 11.1 Find the first missing boundary

```mermaid
flowchart TD
    A["Report missing or stale"] --> B{"Exact task registered?"}
    B -->|No| C["Check correct host, path, rights and installer"]
    B -->|Yes| D{"Trigger eligible?"}
    D -->|No| E["Time, boundary, subscription, disabled"]
    D -->|Yes| F{"Conditions, concurrency and principal allowed?"}
    F -->|No| G["Power / network / overlap / logon"]
    F -->|Yes| H{"Action launched?"}
    H -->|No| I["Path, quoting, executable, policy"]
    H -->|Yes| J{"Action exited as expected?"}
    J -->|No| K["Program error and code"]
    J -->|Yes| L{"Fresh valid result and intended destination?"}
    L -->|No| M["Output path, ACL, content, external dependencies"]
    L -->|Yes| N["Compare history and evidence"]
```

| Observation | First check / next move |
|---|---|
| Task missing | exact host/folder/name; read access; installer ownership |
| Ready and never ran | LastTaskResult, boundary, trigger type, session availability |
| NextRunTime blank/invalid | event-only/request-only, expired/disabled trigger; don't assume error |
| Timed run missing, manual works | time zone, power, idle, missed schedule, concurrency and logon availability |
| Start failed 101 | account or scheduler-related failure; inspect result and policy |
| Action failed to start 203 | actual path, working directory, quoting, executable and rights |
| LastTaskResult 0 but no correct output | script success contract, stale/wrong directory, data validation, actual run identity |
| Nonzero action code | documented application exit, per-action history; do not treat all as credential failure |
| Network share unavailable | principal/logon mode including S4U restriction, UNC path, DNS/share/NTFS rights |
| New report twice | multiple triggers, retry, duplicate task, manual start; compare instance IDs |
| Only 4698 available | registration evidence; check history and process/workload independently |
| No expected 4698 | success audit at registration, Security access/retention, exact name/time, no guarantee |
| History empty | shared channel state at run, log retention, read access, source/collector filters |
| Ready but output partial | action may have completed unsuccessfully or output incomplete; preserve evidence |
| Task Running too long | execution limit, worker progress, application lock/blocked external I/O; avoid killing arbitrary host |

If you need to test a failing script, use a reviewed local synthetic script with an explicit failure result under an ordinary identity; do not intentionally break production credentials, system task registration, network or power state. First run same harmless action independently under intended context (don't elevate), then schedule. Use exact task stop for scoped cleanup, not taskkill by wildcard.

### 11.2 Defensive scheduled-task review

Scheduled tasks execute without the operator repeatedly invoking the program. Unexpected registration/changes, unusual trigger timing, broad runtime privileges, changed scripts or writable paths can warrant investigation. None alone prove unauthorized activity.

| Signal | Verify safely |
|---|---|
| New unknown path/name | 4698/106, deployment record, creator metadata versus subject |
| Updated action or principal | 4702/140, current XML vs expected, actual action binary |
| Unexpected logon/startup/event trigger | trigger definition, owner purpose and relevant instance evidence |
| Privileged task with writable code | inherited folder/script ACLs, actual identity, approved package |
| Hidden task not seen in GUI | authorized full enumeration incl. hidden; compare OS documentation |
| Unplanned execution | 107/110/etc. and instance ID, process evidence and output |
| Repeated failures/retries | settings, exit code, actual destination, overlap |
| Removed registration | 4699/141 and owner; don't assume deletion erases file/process/log evidence |

Read authorized exact definition; inspect signer/hash/file owner and ACLs for the known application path using Get-AuthenticodeSignature, Get-FileHash and Get-Acl. Hash differences require context (legitimate update possible). Don't reproduce attack-specific tasks or manipulate TaskCache to hide registrations. See [detections](../../detections/docs/detections-complete.md) for investigation framework; [accounts](../../accounts/docs/accounts-complete.md) for access checks.

### 11.3 Explain before taking action

For Priya's stale report, prove if timed trigger occurred, distinguish manual demand start, compare instance identifier and action exit, check principal, then validate correct timestamp, identity, channel rows and destination. Evidence of registration or task state alone cannot settle the question. If event missing, report uncertainty, not "task never ran." Validate local generation before forwarding; lack of remote event could be missing local generation, collection filter, backlog or connectivity.

## 12. Cleanup and verification

### 12.1 Delete only the lab task

Return to ordinary original console. Before removal run Assert-HBTask. No existing task is authorized for deletion. Capture expected output and logs privately if needed. If running/queued, disable the task first, wait for completion or explicitly stop only this lab's own instance with Stop-ScheduledTask and verify bounded state. Never terminate Windows task host or unrelated processes. Do not delete while action could still be writing.

```powershell
$t = Assert-HBTask
$cleanupSvc = New-Object -ComObject 'Schedule.Service'
$cleanupSvc.Connect()
$cleanupFolder = $cleanupSvc.GetFolder('\')
$cleanupTask = $cleanupFolder.GetTask($taskName)
if ($cleanupTask.Path -ne $fullName) { throw 'Path mismatch' }
Disable-ScheduledTask -TaskPath $taskPath -TaskName $taskName -ErrorAction Stop | Out-Null
$t = Assert-HBTask
if ($cleanupTask.GetInstances(0).Count -gt 0 -or $t.State -in @('Running','Queued')) {
    Stop-ScheduledTask -TaskPath $taskPath -TaskName $taskName -ErrorAction Stop
    $timer = [Diagnostics.Stopwatch]::StartNew()
    do {
        Start-Sleep -Seconds 1
        $t = Assert-HBTask
        $cleanupTask = $cleanupFolder.GetTask($taskName)
    } while (($cleanupTask.GetInstances(0).Count -gt 0 -or $t.State -in @('Running','Queued')) -and
        $timer.Elapsed.TotalSeconds -lt 30)
    if ($cleanupTask.GetInstances(0).Count -gt 0 -or $t.State -in @('Running','Queued')) {
        throw 'Stop not confirmed'
    }
}
Unregister-ScheduledTask -TaskPath $taskPath -TaskName $taskName -Confirm:$false -ErrorAction Stop
if ($cleanupFolder.GetTasks(1) | Where-Object Name -eq $taskName) { throw 'Task still present' }
```

No matching task in authorized inventory indicates removal, but if query access fails, stop; do not treat errors as absence. Check GUI/COM for exact path. If uncertain after failure, revert snapshot. The intended report program spawns no external programs. For actual products, verify downstream jobs and child processes separately.

### 12.2 Remove only your report files and restore global settings

Keep evidence if desired. If removing lab output, verify exact GUID path, no reparse points and only expected CSV filenames. Do not recursively delete unknown files, or remove repository scripts. If contents unexpectedly differ, retain and inspect.

```powershell
if ($taskName -notmatch '^LabChannelHealth-[0-9a-f]{32}$' -or
    $outDir -ne (Join-Path $env:LOCALAPPDATA $taskName)) { throw 'Unexpected output path' }
$root = Get-Item -LiteralPath $outDir -Force -ErrorAction Stop
if (-not $root.PSIsContainer -or ($root.Attributes -band [IO.FileAttributes]::ReparsePoint)) {
    throw 'Unexpected directory'
}
$entries = @(Get-ChildItem -LiteralPath $outDir -Force -ErrorAction Stop)
$pattern = '^' + [regex]::Escape($env:COMPUTERNAME) + '-[0-9]{8}T[0-9]{9}Z\.csv$'
if ($entries | Where-Object {
    $_.PSIsContainer -or ($_.Attributes -band [IO.FileAttributes]::ReparsePoint) -or
    $_.Name -notmatch $pattern
}) { throw 'Unknown files; preserve and inspect' }
foreach ($file in $entries) { Remove-Item -LiteralPath $file.FullName -ErrorAction Stop }
Remove-Item -LiteralPath $outDir -ErrorAction Stop
Test-Path -LiteralPath $outDir
```

Expected False. If history/audit enabled, first query final deletion (Operational 141, Security 4699 where applicable) with Part 9.4 in administrative console. Restore only the shared settings you personally changed, even after failed registration. Compare original flags. If another policy or owner changed them in meantime, stop and consult owner.

```powershell
# Separate administrator console, only if this lab alone enabled history:
if ($changedHistory -and -not $historyBefore) {
    wevtutil.exe sl $history /e:false
    if ($LASTEXITCODE -ne 0) { throw 'History restoration failed; investigate' }
}
Get-WinEvent -ListLog $history | Select-Object LogName,IsEnabled
auditpol.exe /get /subcategory:"Other Object Access Events"
# Only if you changed success from disabled to enabled in Part 7.4:
# auditpol.exe /set /subcategory:"Other Object Access Events" /success:disable
# auditpol.exe /get /subcategory:"Other Object Access Events"
```

Restore success/failure flags exactly (we changed only success). Do not clear events, delete channel logs or reset whole audit policy. Snapshot revert is fallback on partial failure, not an excuse to leave changes on a shared host.

### 12.3 Acceptance and next step

| Acceptance | Evidence |
|---|---|
| Understand architecture | Explain Scheduler vs SCM, definition/instance/action/process |
| Understand time/event eligibility | List triggers and conditions, demonstrate in-memory definitions |
| Inspect identity | Actual principal/LogonType/RunLevel and verified report identity |
| Standalone script | Explicit exit and positive/negative checker |
| Timed run | Registration XML, actual scheduled request, one additional valid report |
| Manual comparison | Distinct run and one more fresh report |
| Config restore | Enabled state returned to original before deletion |
| Logs | Operational instance/action codes and applicable Security subject, or documented unavailable reason |
| Cleanup | Exact owned task/output removed, changed audit/history restored |
| Advanced project | [06.01](task-scheduler-reference.md) separately validates full XML, COM and one event-trigger run |

**Live validation pending.** No Windows VM was available for the writing expansion. Examples illustrate expected results, not captured output. Existing report tests are reusable, but actual scheduler registration, timing, principals, event history, COM and cleanup remain to be tested on Windows.

### 12.4 References

- [About Task Scheduler](https://learn.microsoft.com/en-us/windows/win32/taskschd/about-the-task-scheduler) · [Task Scheduler schema](https://learn.microsoft.com/en-us/windows/win32/taskschd/task-scheduler-schema) · [Task triggers](https://learn.microsoft.com/en-us/windows/win32/taskschd/task-triggers) · [Enumeration types](https://learn.microsoft.com/en-us/windows/win32/taskschd/task-scheduler-enumerated-types)
- [Task security contexts](https://learn.microsoft.com/en-us/windows/win32/taskschd/security-contexts-for-running-tasks) · [Principal LogonType](https://learn.microsoft.com/en-us/windows/win32/taskschd/principal-logontype) · [Batch logon right](https://learn.microsoft.com/en-us/windows/security/threat-protection/security-policy-settings/log-on-as-a-batch-job)
- [ScheduledTasks module](https://learn.microsoft.com/en-us/powershell/module/scheduledtasks/) · [New-ScheduledTaskTrigger](https://learn.microsoft.com/en-us/powershell/module/scheduledtasks/new-scheduledtasktrigger) · [New-ScheduledTaskSettingsSet](https://learn.microsoft.com/en-us/powershell/module/scheduledtasks/new-scheduledtasksettingsset) · [Schtasks](https://learn.microsoft.com/en-us/windows/win32/taskschd/schtasks)
- [Task Scheduler errors](https://learn.microsoft.com/en-us/windows/win32/taskschd/task-scheduler-error-and-success-constants) · [Security 4698](https://learn.microsoft.com/en-us/previous-versions/windows/it-pro/windows-10/security/threat-protection/auditing/event-4698) · [Windows Task Scheduler event reference](https://docs.nxlog.com/integrations/os/windows-task-scheduler.html)

**Next:** finish [06.01 event-triggered and XML/COM implementation](task-scheduler-reference.md), then [07 Registry](../../registry/docs/registry-complete.md). [Numbered Chapter 06 guide](../../06-scheduled-tasks/README.md) · [Windows course map](../../overview/docs/overview-complete.md#reading-order).
