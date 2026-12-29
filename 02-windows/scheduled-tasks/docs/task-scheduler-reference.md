# 06.01 — Task Scheduler XML, COM and event-driven implementation

[← Main Task Scheduler book](scheduled-tasks-complete.md) · [Numbered guide](../../06-scheduled-tasks/README.md) · [07 Registry →](../../registry/docs/registry-complete.md)

> **Status:** expanded implementation project · Windows 11 and Windows Server 2022/2025 · Windows PowerShell 5.1 · live Windows validation pending.

The main book taught one timed and one manual report. Here we learn the APIs and schema that express features missing from simple PowerShell constructors, then register a distinct event-triggered report. Use a fresh disposable member/workgroup VM (or clean up Part 12 of the main lab first), an ordinary local console and a separate approved local administrator for the synthetic Application event source. No domain, no production tasks, no secret arguments or elevated workload.

| Section | Purpose |
|---|---|
| [1 · XML schema and time examples](#1-xml-schema-and-time-examples) | Full definition skeleton, repetition, calendar and system triggers |
| [2 · COM object model](#2-com-object-model) | Properties, methods, constants and registration constraints |
| [3 · Event subscription design](#3-event-subscription-design) | XML XPath, source and event matching |
| [4 · Build and register actual event task](#4-build-and-register-actual-event-task) | Exact own task, protected scope, XML validation |
| [5 · Positive and negative event tests](#5-positive-and-negative-event-tests) | Nonmatching record, matching event, actual output |
| [6 · Export, change and restore](#6-export-change-and-restore) | Unicode encoding, review, exact lifecycle |
| [7 · Advanced operational designs](#7-advanced-operational-designs) | Recurring, unattended, multi-action and deployment |
| [8 · Teardown and acceptance](#8-teardown-and-acceptance) | Remove only created resources and verify |

## 1. XML schema and time examples

### 1.1 Definition structure and encoding

Task Scheduler 2.0 XML namespace is http://schemas.microsoft.com/windows/2004/02/mit/task. The Task element contains schema version and grouped definition. Some builds export newer versions and more defaults. Validate with target OS; do not change version merely to make an unsupported element accepted. Below is an illustrative minimal full definition with placeholder user/path and time (not a runnable task). It is interactive, limited, finite and disabled for review. A real registration uses known principal, absolute paths and correct schema.

```xml
<?xml version="1.0" encoding="UTF-16"?>
<Task version="1.2" xmlns="http://schemas.microsoft.com/windows/2004/02/mit/task">
  <RegistrationInfo>
    <Description>Reviewed sample; not a live registration</Description>
  </RegistrationInfo>
  <Triggers>
    <TimeTrigger>
      <StartBoundary>2030-01-15T09:00:00</StartBoundary>
      <Enabled>true</Enabled>
    </TimeTrigger>
  </Triggers>
  <Principals>
    <Principal id="ReportUser">
      <UserId>LAB\ExampleUser</UserId>
      <LogonType>InteractiveToken</LogonType>
      <RunLevel>LeastPrivilege</RunLevel>
    </Principal>
  </Principals>
  <Settings>
    <MultipleInstancesPolicy>IgnoreNew</MultipleInstancesPolicy>
    <DisallowStartIfOnBatteries>true</DisallowStartIfOnBatteries>
    <StopIfGoingOnBatteries>true</StopIfGoingOnBatteries>
    <StartWhenAvailable>false</StartWhenAvailable>
    <AllowStartOnDemand>true</AllowStartOnDemand>
    <Enabled>false</Enabled>
    <ExecutionTimeLimit>PT5M</ExecutionTimeLimit>
  </Settings>
  <Actions Context="ReportUser">
    <Exec>
      <Command>C:\Approved\Report.exe</Command>
      <Arguments>--report</Arguments>
      <WorkingDirectory>C:\Approved</WorkingDirectory>
    </Exec>
  </Actions>
</Task>
```

The encoding declaration describes **bytes on disk**; .NET strings are text and an API accepting XML text doesn't require writing a file first. Export-ScheduledTask often produces XML declaring UTF-16. When saving it, preserve compatible encoding (Windows PowerShell 5.1 Set-Content -Encoding Unicode, not blindly Out-File with another encoding). An XML declaration that says UTF-16 while the file is UTF-8 can fail parsing. Do not store a password in XML; registration credential arguments and security descriptor are separate. Some XML nodes are optional and the target supplies defaults. A syntactically valid document can still fail on unsupported principal or action.

```mermaid
flowchart TD
    D["Reviewed definition object"] --> X["Serialize to XML text"]
    X --> V["Schema validation on target"]
    V -->|Pass| R["Create with exact path and account"]
    V -->|Fail| E["Inspect schema, version, field type"]
    R --> Q["Export actual registered XML"]
    Q --> C["Compare normalized semantics"]
    C --> H["Only then prove fresh execution"]
```

### 1.2 ISO 8601 duration, calendar and repetition

Dates use XML dateTime representation; an offset/Z means fixed time reference, no offset is local clock context. Durations use ISO 8601 [standard timestamp/duration notation]: PT5M five minutes, PT1H one hour, P1D one day, PT30S thirty seconds. Months in duration are not fixed minutes. XML scheduling semantics and supported ranges differ by setting. Always inspect target NextRunTime.

Fragments below are examples for **inside Triggers**, not standalone tasks and not intended for import without review.

```xml
<TimeTrigger>
  <Repetition>
    <Interval>PT15M</Interval>
    <Duration>PT1H</Duration>
    <StopAtDurationEnd>false</StopAtDurationEnd>
  </Repetition>
  <StartBoundary>2030-01-15T09:00:00</StartBoundary>
  <EndBoundary>2030-01-15T12:00:00</EndBoundary>
  <Enabled>true</Enabled>
</TimeTrigger>
```

A repetition interval/duration defines trigger requests inside a window. StopAtDurationEnd is a separate stop condition. See [Repeating a Task](https://learn.microsoft.com/en-us/windows/win32/taskschd/repeating-a-task) for precise edge conditions; don't infer actual number of instances from interval alone. A daily calendar with repetition repeats the window on each eligible day.

```xml
<CalendarTrigger>
  <StartBoundary>2030-01-15T09:00:00</StartBoundary>
  <Enabled>true</Enabled>
  <ScheduleByDay><DaysInterval>2</DaysInterval></ScheduleByDay>
</CalendarTrigger>
<CalendarTrigger>
  <StartBoundary>2030-01-15T08:00:00</StartBoundary>
  <Enabled>true</Enabled>
  <ScheduleByWeek>
    <WeeksInterval>1</WeeksInterval>
    <DaysOfWeek><Monday/><Wednesday/><Friday/></DaysOfWeek>
  </ScheduleByWeek>
</CalendarTrigger>
<CalendarTrigger>
  <StartBoundary>2030-01-01T08:00:00</StartBoundary>
  <Enabled>true</Enabled>
  <ScheduleByMonth>
    <DaysOfMonth><Day>1</Day><Day>15</Day></DaysOfMonth>
    <Months><January/><April/><July/><October/></Months>
  </ScheduleByMonth>
</CalendarTrigger>
<CalendarTrigger>
  <StartBoundary>2030-01-01T08:00:00</StartBoundary>
  <Enabled>true</Enabled>
  <ScheduleByMonthDayOfWeek>
    <Weeks><Week>1</Week></Weeks>
    <DaysOfWeek><Monday/></DaysOfWeek>
    <Months><January/><February/><March/><April/><May/><June/>
      <July/><August/><September/><October/><November/><December/></Months>
  </ScheduleByMonthDayOfWeek>
</CalendarTrigger>
```

Last-day and last-week variants are available through corresponding calendar trigger fields/GUI/COM. A date like 31st doesn't occur in every month. First Monday is not always first day. Use GUI to preview or save/export a uniquely named **disabled** sample if needed; compare definition and actual future runs; don't register all fragments at once. Calendar trigger is one of daily, weekly, monthly or monthly-by-weekday schedule per trigger.

### 1.3 Boot, logon, registration, idle and session fragments

```xml
<BootTrigger>
  <Enabled>true</Enabled>
  <Delay>PT2M</Delay>
</BootTrigger>
<LogonTrigger>
  <Enabled>true</Enabled>
  <UserId>LAB\ExampleUser</UserId>
  <Delay>PT30S</Delay>
</LogonTrigger>
<RegistrationTrigger>
  <Enabled>true</Enabled>
  <Delay>PT1M</Delay>
</RegistrationTrigger>
<IdleTrigger><Enabled>true</Enabled></IdleTrigger>
<SessionStateChangeTrigger>
  <Enabled>true</Enabled>
  <UserId>LAB\ExampleUser</UserId>
  <StateChange>SessionUnlock</StateChange>
</SessionStateChangeTrigger>
```

StateChange choices include ConsoleConnect/ConsoleDisconnect, RemoteConnect/RemoteDisconnect, SessionLock/SessionUnlock. Trigger UserId is match criterion, not principal's account. Boot trigger requires appropriate registration rights; do not configure startup or logon tasks for persistent arbitrary code. Registration trigger is especially important when updating/importing: it can request a run on create/update. Read all triggers before any real mutation. Idle trigger depends on idle detection; RunOnlyIfIdle is a condition that can constrain other trigger families. Some trigger settings are not exposed as New-ScheduledTaskTrigger parameters. Use schema and COM for those.

### 1.4 Settings XML and real deployment review

| XML | Approved design decision |
|---|---|
| MultipleInstancesPolicy | Parallel, Queue, IgnoreNew or StopExisting |
| StartWhenAvailable | Catch-up eligibility for supported missed time starts |
| IdleSettings/Duration/WaitTimeout/StopOnIdleEnd/RestartOnIdle | Idle-specific state transitions and conditions |
| RestartOnFailure/Interval/Count | Bounded retries in response to failure |
| ExecutionTimeLimit | Finite run deadline, PT0S can mean unlimited |
| RunOnlyIfNetworkAvailable + NetworkSettings | Approved network availability condition, not actual service health |
| DisallowStartIfOnBatteries/StopIfGoingOnBatteries/WakeToRun | Power behavior; review operational implications |
| DeleteExpiredTaskAfter | Definition lifetime, not log rotation |
| AllowStartOnDemand | Permit demand-run requests |
| Enabled / Hidden / Compatibility | Eligibility, default presentation, schema capability |

Normalize semantic values rather than comparing XML whitespace/order naively. Read saved effective settings, not just requested fields. A different definition can overwrite a safe principal/action, or add an enabled registration trigger. Do not import remote/unknown XML blindly. A DACL export via registered task COM (security information flags 7 for owner/group/DACL) is distinct from XML and should be protected. See [Task Scheduler schema](https://learn.microsoft.com/en-us/windows/win32/taskschd/task-scheduler-schema).

## 2. COM object model

### 2.1 Connect, inspect and build memory objects

```mermaid
flowchart TD
    S["Schedule.Service"] --> F["GetFolder: ITaskFolder"]
    S --> N["NewTask: ITaskDefinition"]
    F --> R["GetTask / GetTasks: IRegisteredTask"]
    R --> RD["Definition and Xml properties"]
    R --> RUN["Run / Stop / GetInstances"]
    N --> P["Principal"]
    N --> T["Triggers.Create(type)"]
    N --> A["Actions.Create(type)"]
    N --> SET["Settings"]
    N --> X["XmlText"]
    X --> F
```

```powershell
$svc = New-Object -ComObject 'Schedule.Service'
$svc.Connect()
$svc.Connected
$root = $svc.GetFolder('\')
$root.GetFolders(0) | Select-Object Name,Path
$root.GetTasks(1) | Select-Object Name,Path,State
$def = $svc.NewTask(0)
$def.RegistrationInfo.Description = 'In-memory sample only'
$tt = $def.Triggers.Create(1) # TIME
$tt.StartBoundary = (Get-Date).AddHours(1).ToString('yyyy-MM-ddTHH:mm:ss')
$tt.Repetition.Interval = 'PT15M'
$tt.Repetition.Duration = 'PT1H'
$tt.Repetition.StopAtDurationEnd = $false
$def.XmlText
```

No registration and no valid complete action/principal here. COM Collections often have 1-based indexing; Count and Item(index) represent elements; Create appends; Clear/Remove mutate the in-memory definition, not live task until approved registration/update. Avoid changing a live object or using its Enabled property as a scratchpad.

### 2.2 Constants and control methods

| TASK_TRIGGER_TYPE2 | Value |
|---|---:|
| EVENT | 0 |
| TIME | 1 |
| DAILY | 2 |
| WEEKLY | 3 |
| MONTHLY | 4 |
| MONTHLYDOW | 5 |
| IDLE | 6 |
| REGISTRATION | 7 |
| BOOT | 8 |
| LOGON | 9 |
| SESSION_STATE_CHANGE | 11 |
| CUSTOM_TRIGGER_01 | 12, reserved implementation behavior; not a general public custom-trigger tutorial |

| Other enum family | Values used here |
|---|---|
| TASK_ACTION_TYPE | EXEC 0, COM_HANDLER 5; legacy actions not used |
| TASK_LOGON_TYPE | InteractiveToken 3 (see main book for all types) |
| TASK_RUNLEVEL_TYPE | LUA 0, HIGHEST 1 |
| TASK_INSTANCES_POLICY | Parallel 0, Queue 1, IgnoreNew 2, StopExisting 3 |
| TASK_STATE | Unknown 0, Disabled 1, Queued 2, Ready 3, Running 4 |
| TASK_ENUM_FLAGS | Hidden 1; only authorized visible scope |

Registration flags:

| TASK_CREATION | Decimal | Effect |
|---|---:|---|
| VALIDATE_ONLY | 1 | Validate task XML syntax/schema without registration; not combined with create/update |
| CREATE | 2 | Create new; rejects existing registration |
| UPDATE | 4 | Update an existing registration (review all fields) |
| CREATE_OR_UPDATE | 6 | Create or overwrite existing; not lab default |
| DISABLE | 8 | Register as disabled with supported creation flag |
| DONT_ADD_PRINCIPAL_ACE | 16 | Advanced ACL behavior; do not use to evade authorized managed access |
| IGNORE_REGISTRATION_TRIGGERS | 32 | Suppress registration-trigger activation for applicable registration operation, not all other triggers |

Read method signatures in [RegisterTaskDefinition](https://learn.microsoft.com/en-us/windows/win32/taskschd/taskfolder-registertaskdefinition), [RegisterTask](https://learn.microsoft.com/en-us/windows/win32/taskschd/taskfolder-registertask) and [TASK_CREATION](https://learn.microsoft.com/en-us/windows/win32/api/taskschd/ne-taskschd-task_creation). The caller, definition account, registration credential arguments and security descriptor can differ; registration credentials can override the principal. Validate-only does not prove a future logon, action or work. In this project use CREATE only; no update and no credential string.

| Method | Meaning |
|---|---|
| ITaskService.Connect | Connect to scheduling service; authorized remote options exist |
| ITaskFolder.RegisterTaskDefinition | Register typed definition |
| ITaskFolder.RegisterTask | Register XML string |
| ITaskFolder.GetTask/GetTasks | Inspect registration(s) in folder |
| IRegisteredTask.Run / RunEx | Demand start; RunEx supports flags/session context; don't use to bypass constraints |
| IRegisteredTask.GetInstances | Enumerate instances of that registration |
| IRegisteredTask.Stop | Stop its running instances through scheduler |
| IRunningTask.Stop | Stop one instance where supported |
| ITaskFolder.DeleteTask | Remove exact registration with authorized management rights |
| GetSecurityDescriptor / SetSecurityDescriptor | Management security; read approved descriptor only in this chapter |

## 3. Event subscription design

### 3.1 What subscription matches

```mermaid
flowchart LR
    E["Administrator creates synthetic event"] --> L["Application channel"]
    L --> XP["QueryList XPath provider + EventID"]
    XP --> M{"Provider exact and event 731?"}
    M -->|No: event 732| N["No matching request"]
    M -->|Yes| R["Event trigger request"]
    R --> P["Interactive limited principal"]
    P --> A["Existing approved report script"]
    A --> O["New file and independent checker"]
```

Use a unique source HBTaskEvent- plus random GUID created in classic Application log, event ID 731 positive, 732 negative. The report action reads metadata and never writes matching event. The source is not a registered task's provider; separate Event Log service and Scheduler Operational provider. No event data becomes executable arguments.

Example structured event query (source placeholder):

```xml
<QueryList>
  <Query Id="0" Path="Application">
    <Select Path="Application">*[System[Provider[@Name='HBTaskEvent-EXAMPLE'] and EventID=731]]</Select>
  </Query>
</QueryList>
```

Inside Task XML, EventTrigger Subscription contains serialized QueryList text and must escape XML angle brackets/ampersands. The COM Subscription property accepts the raw QueryList string; serialization handles escaping. Do not double-escape. EventTrigger.ValueQueries can extract values by XPath and expose named substitution variables in supported action fields, but never pass untrusted payload as a shell command or privileged path. Our fixed action ignores event data. For more complex queries, test against actual XML with Get-WinEvent -FilterXml; don't match localized Message text.

## 4. Build and register actual event task

### 4.1 Prepare ordinary account and unique paths

Use new ordinary Windows PowerShell 5.1 console at repository root. The main lab must be complete; no task from it reused. Ensure local console, snapshot, no production/DC, machine stays awake and signed in. Prepare exact paths and output directory. The script already passed standalone verification in the main book.

```powershell
if ($PSVersionTable.PSEdition -ne 'Desktop' -or $PSVersionTable.PSVersion.Major -ne 5 -or
    -not [Environment]::Is64BitProcess) { throw 'Use ordinary 64-bit Windows PowerShell 5.1' }
$wid = [Security.Principal.WindowsIdentity]::GetCurrent()
if ([Security.Principal.WindowsPrincipal]::new($wid).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    throw 'Use ordinary, non-elevated console'
}
$identity = $wid.Name
$identitySid = $wid.User.Value
$tag = [guid]::NewGuid().ToString('N')
$name = "LabEventHealth-$tag"
$sourceName = "HBTaskEvent-$tag"
$fullName = '\' + $name
$out = Join-Path $env:LOCALAPPDATA $name
$engine = Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'
$scriptPath = (Resolve-Path '.\02-windows\powershell\scripts\ChannelHealth.ps1' -ErrorAction Stop).Path
$checker = (Resolve-Path '.\02-windows\scheduled-tasks\scripts\Test-ChannelReport.ps1' -ErrorAction Stop).Path
$scriptHash = (Get-FileHash -LiteralPath $scriptPath -Algorithm SHA256 -ErrorAction Stop).Hash
$arguments = '-NoProfile -NonInteractive -File "{0}" -OutputDirectory "{1}"' -f $scriptPath,$out
$working = Split-Path -Parent $scriptPath
if (Test-Path -LiteralPath $out) { throw 'Output directory already exists' }
$null = New-Item -ItemType Directory -Path $out -ErrorAction Stop
$name
$sourceName
$out
$identity
$scriptHash
```

Record name/source/hash/time privately. Check output folder ACL. No action should be elevated, and no source registration by ordinary action code.

### 4.2 Create test event source with separate administrator

In separate admin console, use exact source printed above; no real provider names. Confirm absent with SourceExists and create classic source only on disposable VM. If exists (unlikely collision), stop rather than reusing or removing it. Record source ownership for cleanup. Source registration may require a short time to propagate to Event Log service.

```powershell
$sourceName = Read-Host 'Paste the exact generated HBTaskEvent source'
if ($sourceName -notmatch '^HBTaskEvent-[0-9a-f]{32}$') { throw 'Invalid lab source name' }
if ([Diagnostics.EventLog]::SourceExists($sourceName)) { throw 'Existing source: do not change' }
New-EventLog -LogName Application -Source $sourceName -ErrorAction Stop
if ([Diagnostics.EventLog]::LogNameFromSourceName($sourceName,'.') -ne 'Application') {
    throw 'Source registration mismatch'
}
$sourceCreated = $true
$eventLabStart = Get-Date
```

Do not write either event yet. Optional history/auditing can be enabled by the same approved method as [main Part 7.4](scheduled-tasks-complete.md#74-optional-history-and-audit-before-registration). Keep original and changed flags; restore after deletion. No need to enable for the core positive/negative file check.

### 4.3 Construct complete definition and inspect serialized XML

Return to original ordinary console. Use COM to build schema-valid definition on installed target, no file manipulation of TaskCache. Confirm source existence administered separately; do not use elevated registration to solve permission errors.

```powershell
$svc = New-Object -ComObject 'Schedule.Service'
$svc.Connect()
$root = $svc.GetFolder('\')
if ($root.GetTasks(1) | Where-Object Name -eq $name) { throw 'Existing task' }
$query = '<QueryList><Query Id="0" Path="Application"><Select Path="Application">*[System[Provider[@Name=''{0}''] and EventID=731]]</Select></Query></QueryList>' -f $sourceName
[xml]$queryDoc = $query
$queryDoc.QueryList.Query.Select
$definition = $svc.NewTask(0)
$definition.RegistrationInfo.Description = 'Disposable event-driven synthetic report'
$definition.Principal.UserId = $identity
$definition.Principal.LogonType = 3 # InteractiveToken
$definition.Principal.RunLevel = 0  # LUA
$definition.Settings.Enabled = $true
$definition.Settings.MultipleInstances = 2 # IgnoreNew
$definition.Settings.ExecutionTimeLimit = 'PT5M'
$definition.Settings.StartWhenAvailable = $false
$definition.Settings.AllowDemandStart = $false
$definition.Settings.DisallowStartIfOnBatteries = $true
$definition.Settings.StopIfGoingOnBatteries = $true
$eventTrigger = $definition.Triggers.Create(0)
$eventTrigger.Id = 'SyntheticEvent'
$eventTrigger.Enabled = $true
$eventTrigger.Subscription = $query
$exec = $definition.Actions.Create(0)
$exec.Id = 'Report'
$exec.Path = $engine
$exec.Arguments = $arguments
$exec.WorkingDirectory = $working
$xmlText = $definition.XmlText
[xml]$doc = $xmlText
$ns = [Xml.XmlNamespaceManager]::new($doc.NameTable)
$ns.AddNamespace('t','http://schemas.microsoft.com/windows/2004/02/mit/task')
$doc.SelectNodes('/t:Task/t:Triggers/*',$ns) | Select-Object LocalName,Enabled
$doc.SelectSingleNode('/t:Task/t:Triggers/t:EventTrigger/t:Subscription',$ns).InnerText
$doc.Task.Principals.Principal | Select-Object UserId,LogonType,RunLevel
$doc.Task.Actions.Exec | Select-Object Command,Arguments,WorkingDirectory
$doc.Task.Settings | Select-Object Enabled,AllowStartOnDemand,MultipleInstancesPolicy,ExecutionTimeLimit
```

This generates the **complete XML for the actual lab**, including target schema version/default namespace and escaped subscription. Read prior to registration. No time/calendar/logon/registration triggers, no demand start, no elevated principal. In GUI equivalent Create Task → General logged-on only, no highest; Triggers → On an event → Custom → New Event Filter → XML → Edit query manually, paste raw QueryList; Actions set same explicit executable/arguments/working directory, Settings disable demand start, bounded limit, no retry/IgnoreNew. Use either GUI or COM method, not both.

### 4.4 Validate and register only new task

Validate-only syntax does not register and does not prove runtime account/action. Use flags 1 then 2 (rather than update or create-or-update), explicit same current user, no password for interactive token, default descriptor. If validation returns an exception, inspect; do not switch to SYSTEM.

```powershell
if ($name -notmatch '^LabEventHealth-[0-9a-f]{32}$' -or $sourceName -ne ('HBTaskEvent-' + $name.Substring('LabEventHealth-'.Length))) {
    throw 'Lab name/source mismatch'
}
$null = $root.RegisterTask($name,$xmlText,1,$identity,$null,3,$null)
if ($root.GetTasks(1) | Where-Object Name -eq $name) { throw 'Unexpected existing registration' }
$registeredAt = [DateTimeOffset]::UtcNow
$r = $root.RegisterTask($name,$xmlText,2,$identity,$null,3,$null)
$r | Select-Object Name,Path,State,LastRunTime,LastTaskResult
[xml]$actual = $r.Xml
$actual.Task.Triggers.EventTrigger.Subscription
$actual.Task.Actions.Exec | Select-Object Command,Arguments,WorkingDirectory
$actual.Task.Principals.Principal | Select-Object UserId,LogonType,RunLevel
$beforeLast = $r.LastRunTime
```

The API may normalize the account to SID and schema formatting. Compare saved subscription and actual principal/action; check exactly one EventTrigger, no other triggers, AllowDemandStart false and initially no output. If registration is refused due to folder rights or account requirements, skip and preserve error rather than change a pre-existing task.

## 5. Positive and negative event tests

### 5.1 Negative control (event 732)

In the admin console, after ordinary account confirmed registration, write **only** negative event:

```powershell
if (-not $sourceCreated -or [Diagnostics.EventLog]::LogNameFromSourceName($sourceName,'.') -ne 'Application') {
    throw 'Lab source not verified'
}
Write-EventLog -LogName Application -Source $sourceName -EventId 732 -EntryType Information -Message 'Negative control: must not request a report' -ErrorAction Stop
Get-WinEvent -FilterHashtable @{LogName='Application';ProviderName=$sourceName;Id=732;StartTime=$eventLabStart} -MaxEvents 1 -ErrorAction Stop |
    Select-Object TimeCreated,ProviderName,Id,RecordId
```

In ordinary console, stay signed in, wait 15 seconds, verify actual task via COM query and no report/last-run change. This is an observed negative window, not proof no future run under every condition. If unexpectedly started, stop; inspect query/other writers; do not emit positive until diagnosis.

```powershell
Start-Sleep -Seconds 15
$r = $root.GetTask($name)
$r | Select-Object State,LastRunTime,LastTaskResult
if ($r.LastRunTime -ne $beforeLast -or $r.State -in @(2,4) -or
    @(Get-ChildItem -LiteralPath $out -Force -ErrorAction Stop).Count -ne 0) {
    throw 'Unexpected negative-control run or output'
}
```

### 5.2 Positive control (event 731)

Admin console, record UTC and actual channel record. Keep query narrow by exact source ID. Generate exactly once, no automatic loop or broad live trigger.

```powershell
$positiveAt = [DateTimeOffset]::UtcNow
Write-EventLog -LogName Application -Source $sourceName -EventId 731 -EntryType Information -Message 'Positive synthetic event requests one report' -ErrorAction Stop
$xpath = "*[System[Provider[@Name='$sourceName'] and EventID=731]]"
$ev = Get-WinEvent -LogName Application -FilterXPath $xpath -MaxEvents 1 -ErrorAction Stop
$ev | Select-Object TimeCreated,ProviderName,Id,RecordId
if ($ev.TimeCreated.ToUniversalTime() -lt $positiveAt.UtcDateTime.AddSeconds(-1)) { throw 'Unexpected older event' }
$positiveAt.ToString('o')
```

This proves matching record exists locally, not that the subscription delivered a request. Paste recorded UTC in original ordinary console:

```powershell
$positiveAt = [DateTimeOffset]::Parse((Read-Host 'Paste UTC time printed by administrator'))
if ($positiveAt -lt $registeredAt -or $positiveAt -gt [DateTimeOffset]::UtcNow) { throw 'Invalid event window' }
$timer = [Diagnostics.Stopwatch]::StartNew()
do {
    Start-Sleep -Seconds 2
    $r = $root.GetTask($name)
    if ($r.LastRunTime -gt $beforeLast -and $r.State -notin @(2,4)) { break }
} while ($timer.Elapsed.TotalSeconds -lt 330)
if ($r.State -in @(2,4) -or $r.LastRunTime -le $beforeLast -or
    ([DateTimeOffset]$r.LastRunTime).AddSeconds(1) -lt $positiveAt -or $r.LastTaskResult -ne 0) {
    throw 'No verified successful new event-driven completion'
}
$files = @(Get-ChildItem -LiteralPath $out -File -Filter '*.csv' -ErrorAction Stop)
if ($files.Count -ne 1) { throw 'Expected exactly one positive report' }
& $checker -LiteralPath $files[0].FullName -Since $positiveAt.AddSeconds(-1) -Until ([DateTimeOffset]::UtcNow) -ExpectedIdentity $identity
```

Expected Matched, one fresh file, correct host/account and two channel rows. If no matching run: inspect actual saved Subscription via exported XML, exact source registration and XPath, interactive session, power conditions and allowed account. Do not broaden subscription or start manually to conceal a failed positive. History where enabled: 108 event-trigger indication, 100 start, 200/201 action, 102 completion (actual provider version), exact full path and instance. Use [main XML event query](scheduled-tasks-complete.md#94-query-and-decode-exact-lab-records), adapting the exact-name guard to LabEventHealth-GUID, never selecting both labs. A local event's RecordId may not appear directly in scheduler record; correlate source ID/time, single request and output, not assume shared record ID.

## 6. Export, change and restore

### 6.1 Save a reviewed XML copy and inspect differences

The event task is now known, exact GUID path. Export to a **new** file in the unique output folder, with explicit encoding. This demonstrates definition backup; XML is not credential backup or permission backup. No import of this enabled subscription into another registration — a duplicate would react to same event.

```powershell
$copyPath = Join-Path $out 'task-definition.xml'
if (Test-Path -LiteralPath $copyPath) { throw 'Existing export' }
$actualXml = $root.GetTask($name).Xml
# Marshal to an XML document and ensure the output declaration matches UTF-16.
[xml]$copyDoc = $actualXml
$decl = $copyDoc.FirstChild
if ($decl -is [Xml.XmlDeclaration]) {
    $decl.Encoding = 'utf-16'
} else {
    $null = $copyDoc.InsertBefore($copyDoc.CreateXmlDeclaration('1.0','utf-16',$null),$copyDoc.DocumentElement)
}
$copyDoc.Save($copyPath)
[xml]$readback = Get-Content -LiteralPath $copyPath -Raw -Encoding Unicode -ErrorAction Stop
$readback.DocumentElement.GetAttribute('version')
$readback.Task.Triggers.EventTrigger.Subscription
Get-FileHash -LiteralPath $copyPath -Algorithm SHA256
```

XmlDocument.Save uses the assigned encoding declaration, and this example reads back UTF-16 LE explicitly. Use an XML parser rather than assume raw byte comparison. Verify against registered definition; do not compare hashed XML across versions without considering canonicalization [normalization of equivalent representations]. If changing approved task, save baseline ACL through GetSecurityDescriptor(7) in restricted location and credential provisioning plan; don't copy to shared repository.

### 6.2 Registration XML import is a change

```mermaid
flowchart TD
    A["Export known definition"] --> V["Review schema and all actions/triggers"]
    V --> P["Validate intended principal and task ACL"]
    P --> C{"Exact name absent?"}
    C -->|Yes| R["Create-only registration with valid context"]
    C -->|No| X["Stop: require explicit reviewed update/rollback"]
    R --> B["Read back saved XML and state"]
    B --> H["Fresh run and independent result"]
```

The lab already registered XML via COM; alternative equivalent supported cmdlet is Register-ScheduledTask -Xml STRING -TaskName NAME -TaskPath PATH with appropriate principal/credential handling; schtasks /create /tn NAME /xml file.xml uses file. Do not execute both. For a separately approved test, change to fresh exact name, distinct output and distinct synthetic source or disabled definition, validate first, never -Force by default. Registration trigger and missed calendar hazards need review. Import does not restore prior history, password, host-local ACL or external dependencies. TASK_UPDATE is not backup; updating another owner's registration is an operational change.

For exact event lab, a reversible enable/disable may be inspected but not necessary: task has no further intended synthetic events. Avoid leaving event subscription enabled after lab; tear down below.

## 7. Advanced operational designs

### 7.1 Recurring workload design

For daily reporting at 09:00, use a daily trigger rather than a five-minute retry loop. If catch-up matters, choose StartWhenAvailable and verify real sleep/wake behavior in private lab. For short-period task, use a repetition interval with actual end boundary/overlap rules; avoid starting a million concurrent processes. A long-running collector generally belongs in a supported service rather than endless repeat task. StopExisting may truncate output, Queue may accumulate late work, Parallel requires safe concurrency, IgnoreNew drops competing occurrences. Use unique output names and retention policy, not repeated overwrites of a single normal report.

In memory only (not registration):

```powershell
$tomorrow = (Get-Date).Date.AddDays(1).AddHours(9)
$daily = New-ScheduledTaskTrigger -Daily -At $tomorrow -DaysInterval 1
$policy = New-ScheduledTaskSettingsSet -MultipleInstances IgnoreNew -ExecutionTimeLimit (New-TimeSpan -Minutes 5) -StartWhenAvailable
$plan = New-ScheduledTask -Action (New-ScheduledTaskAction -Execute $engine -Argument $arguments -WorkingDirectory $working) -Trigger $daily -Principal (New-ScheduledTaskPrincipal -UserId $identity -LogonType Interactive -RunLevel Limited) -Settings $policy
$plan.Triggers | Select StartBoundary,Enabled,DaysInterval
```

Daily interactive principal works only while user signed in. A requirement for unattended operation means redesign principal/rights and output. Do not merely change run level.

### 7.2 Unattended context and controlled account transition

Use approved dedicated ordinary service/task identity, appropriate batch logon policy, read/execute on protected code, write to separate output, no interactive prompts. Compare S4U (no stored password and no network/EFS), conventional password-backed batch logon (secure UI or supported product provisioning), and gMSA (after AD and eligible host). On GUI, General → Change User or Group, Run whether user logged on or not, supported logon choice; Do not store password option is not equivalent to full network token. Review task ACL and exact identity. Highest available is not a substitute for batch right and resource permission.

Before deploying unattended context: copy only approved non-privileged script to protected code dir, configure its actual ACL, create new private output and explicit UNC only if required, test actual principal (don't use operator's session as proxy), verify type 4 when audited and actual report identity. For rights changes use [accounts policy](../../accounts/docs/accounts-complete.md#52-logon-rights-grants-and-denials), preserve before-state, no broad grants. gMSA prerequisites [Chapter 04](../../accounts/docs/accounts-complete.md#10-managed-service-accounts-and-protected-identities). Do not store credentials in .ps1/XML, /RP or -Password command history. This book does not administer domain accounts before AD; local interactive event project is sufficient.

### 7.3 Multi-action and dependency workflow

Task Scheduler has ordered action collection, not a general DAG [directed workflow graph] engine with transactional failure/rollback. To enforce "only after validation" for multiple command steps, use one reviewed idempotent wrapper script, explicit errors/exit and bounded external calls. Separate task instance and all child process evidence. A COM handler action uses a registered CLSID and compatible handler; it is not an arbitrary DLL path. Use documented installer for supported handlers; never register unknown CLSID or load unknown module for this lab.

```mermaid
flowchart LR
    T["Trigger"] --> W["Reviewed wrapper action"]
    W --> A["Produce report"]
    A --> C{"Verify schema/time/identity"}
    C -->|Pass| B["Return success and approved next step"]
    C -->|Fail| E["Write private error and return nonzero"]
```

Do not chain tasks by broad completion event without exact task/source/action matching, duplicate protection and bounded recursion. Task completion code alone is not sufficient to release external financial/administrative actions. See [Chapter 03 error handling and scripting](../../powershell/docs/powershell-complete.md) and [service monitoring](../../services/docs/services-complete.md#102-desired-state-bounded-monitoring-and-explicit-decisions).

## 8. Teardown and acceptance

### 8.1 Delete exact event task and output

In original ordinary console, ensure no more synthetic events are generated. Verify exact name/source, stored hash, actual registration/action/principal and sole event subscription. Use COM GetTask, no broad deletion. Disable, stop only own instances if active, wait bounded; delete only after stopped. If any mismatch or partial failure, revert snapshot instead of guessing. A disabled state doesn't necessarily mean zero running instances; inspect GetInstances.

```powershell
if ($name -notmatch '^LabEventHealth-[0-9a-f]{32}$' -or $out -ne (Join-Path $env:LOCALAPPDATA $name) -or
    (Get-FileHash -LiteralPath $scriptPath -Algorithm SHA256 -ErrorAction Stop).Hash -ne $scriptHash) { throw 'Unexpected lab identity' }
$r = $root.GetTask($name)
$live = $r.Definition
$uid = [string]$live.Principal.UserId
$sid = if ($uid -match '^S-1-') { ([Security.Principal.SecurityIdentifier]::new($uid)).Value }
    else { ([Security.Principal.NTAccount]::new($uid)).Translate([Security.Principal.SecurityIdentifier]).Value }
if ($r.Path -ne $fullName -or $sid -ne $identitySid -or $live.Principal.LogonType -ne 3 -or
    $live.Principal.RunLevel -ne 0 -or $live.Actions.Count -ne 1 -or $live.Triggers.Count -ne 1 -or
    $live.Actions.Item(1).Path -ne $engine -or $live.Actions.Item(1).Arguments -ne $arguments -or
    $live.Actions.Item(1).WorkingDirectory -ne $working -or $live.Triggers.Item(1).Type -ne 0 -or
    $live.Triggers.Item(1).Subscription -ne $query) { throw 'Unexpected saved definition; inspect' }
$r.Enabled = $false
if ($r.GetInstances(0).Count -gt 0) {
    $r.Stop(0)
    $clock = [Diagnostics.Stopwatch]::StartNew()
    do { Start-Sleep -Seconds 1 } while ($r.GetInstances(0).Count -gt 0 -and $clock.Elapsed.TotalSeconds -lt 30)
}
if ($r.GetInstances(0).Count -gt 0) { throw 'Instances still active' }
$root.DeleteTask($name,0)
if ($root.GetTasks(1) | Where-Object Name -eq $name) { throw 'Registration still present' }
```

Retain evidence privately or remove only recognized artifacts after verified absence. No recursion into unknown directories:

```powershell
$dir = Get-Item -LiteralPath $out -Force -ErrorAction Stop
if (-not $dir.PSIsContainer -or ($dir.Attributes -band [IO.FileAttributes]::ReparsePoint)) { throw 'Unexpected directory' }
$items = @(Get-ChildItem -LiteralPath $out -Force -ErrorAction Stop)
$pat = '^' + [regex]::Escape($env:COMPUTERNAME) + '-[0-9]{8}T[0-9]{9}Z\.csv$'
if ($items | Where-Object {
    $_.PSIsContainer -or ($_.Attributes -band [IO.FileAttributes]::ReparsePoint) -or
    ($_.Name -ne 'task-definition.xml' -and $_.Name -notmatch $pat)
}) { throw 'Unexpected content; inspect' }
foreach ($f in $items) { Remove-Item -LiteralPath $f.FullName -ErrorAction Stop }
Remove-Item -LiteralPath $out -ErrorAction Stop
Test-Path -LiteralPath $out
```

In separate administrator console, after ordinary console confirms deletion, query final evidence if desired; remove only classic source created in this project. Event history remains; source removal may affect friendly message lookup. Do not delete Application log.

```powershell
if (-not $sourceCreated -or $sourceName -notmatch '^HBTaskEvent-[0-9a-f]{32}$' -or
    [Diagnostics.EventLog]::LogNameFromSourceName($sourceName,'.') -ne 'Application') {
    throw 'Unexpected source: stop'
}
Remove-EventLog -Source $sourceName -ErrorAction Stop
[Diagnostics.EventLog]::SourceExists($sourceName)
```

Restore optional history/audit settings only if actually changed by you, exactly per [main cleanup](scheduled-tasks-complete.md#122-remove-only-your-report-files-and-restore-global-settings). If event source creation partially failed or ownership not established, inspect or revert snapshot; never remove a source by name pattern.

### 8.2 Acceptance criteria

- Full XML serialized, inspected, validated and registered create-only with interactive limited principal.
- Negative event 732 actual record present, no matching instance/output in observed window.
- One positive 731 actual record present and one fresh verified report for correct account/host.
- Actual Operational per-instance/action events where available (or documented gaps), not inferred from record IDs.
- Export maintained encoding; exact saved registration removed; only test output/source removed; no existing tasks or audit policy left altered.

These are proposed lab checks. Windows live execution (COM registration, event source propagation, trigger delivery, result verification, cleanup) is pending. XML fragments are educational illustrations; the actual task XML is generated on target and schema validated before use.

### 8.3 Official references

- [Task Scheduler schema](https://learn.microsoft.com/en-us/windows/win32/taskschd/task-scheduler-schema) · [Calendar trigger month](https://learn.microsoft.com/en-us/windows/win32/taskschd/taskschedulerschema-schedulebymonth-calendartriggertype-element) · [Monthly weekday](https://learn.microsoft.com/en-us/windows/win32/taskschd/taskschedulerschema-schedulebymonthdayofweek-calendartriggertype-element) · [Repeating a task](https://learn.microsoft.com/en-us/windows/win32/taskschd/repeating-a-task)
- [Task Scheduler enumerations](https://learn.microsoft.com/en-us/windows/win32/taskschd/task-scheduler-enumerated-types) · [RegisterTask](https://learn.microsoft.com/en-us/windows/win32/taskschd/taskfolder-registertask) · [RegisterTaskDefinition](https://learn.microsoft.com/en-us/windows/win32/taskschd/taskfolder-registertaskdefinition) · [TASK_CREATION](https://learn.microsoft.com/en-us/windows/win32/api/taskschd/ne-taskschd-task_creation)
- [ValueQueries](https://learn.microsoft.com/en-us/windows/win32/taskschd/taskschedulerschema-valuequeries-eventtriggertype-element) · [Security contexts](https://learn.microsoft.com/en-us/windows/win32/taskschd/security-contexts-for-running-tasks)

Continue to [07 Registry](../../registry/docs/registry-complete.md), where the system's configuration database, types, keys, last-write behavior and supported tools are explained. Do not edit the Scheduler cache manually. [Course map](../../overview/docs/overview-complete.md#reading-order).
