# Task Scheduler — Architecture, configuration and automation reference

**Chapter 06 · Further study 06.01 — Task Scheduler**

[Main lesson](scheduled-tasks-complete.md) · [Course map](../../overview/docs/overview-complete.md#reading-order)

> Draft; applies to Windows 11 and Windows Server 2022/2025. All changes are for disposable VMs only. Live lab test pending. Start with [the first report](scheduled-tasks-complete.md).

## 1. What schedules, registers and runs a task?

Windows Task Scheduler is a service named Schedule, not the CPU scheduler described in [internals](../../internals/docs/internals-complete.md). The CPU scheduler selects threads; Task Scheduler schedules a program or supported COM handler. It runs without a desktop, but a specific task may require an interactive user. Task Scheduler 2.0 exposes a COM [Component Object Model, Windows interface] API. MMC, schtasks.exe and the ScheduledTasks PowerShell module are clients of the same scheduler, not independent scheduling engines.

**Task registration and execution boundaries.**

```mermaid
flowchart TD
    A["Task Scheduler UI, schtasks, PowerShell or COM"] --> B["Schedule service"]
    B --> C["Registered definition, folder and ACL"]
    C --> D["Time, event or other trigger"]
    D --> E{"Conditions, settings and concurrency allow start?"}
    E -->|No| X["Delay, skip or queue per definition"]
    E -->|Yes| F["Principal logon context through LSA"]
    F --> G["Process or COM handler"]
    G --> H["Exit result and task history"]
    G --> I["Independent workload output"]
```

Task XML is a portable definition format. The live registration is maintained by Scheduler, with files under %SystemRoot%\System32\Tasks and implementation data in TaskCache under HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Schedule. These are inspection points, not supported configuration file interfaces. A raw file copy does not safely register a task; editing TaskCache can corrupt it. Use export/import and supported registration APIs; preserve ACLs and credentials separately. Windows may run built-in or per-user tasks; don't delete or change them to practice.

```powershell
Get-Service Schedule
Get-CimInstance Win32_Service -Filter "Name='Schedule'" | Select Name,State,StartName,ProcessId
Get-Command -Module ScheduledTasks | Sort-Object Name
Get-ScheduledTask | Group-Object State
(Get-ScheduledTask | Select-Object -First 1).CimClass.CimClassName
```

## 2. Definition components and task state

**Task state as observed by the manager.**

```mermaid
stateDiagram-v2
    [*] --> Ready: enabled task registered
    Ready --> Queued: trigger held by policy
    Ready --> Running: eligible trigger
    Queued --> Running: start permitted
    Queued --> Ready: occurrence expires or is skipped
    Running --> Ready: action completes
    Ready --> Disabled: administrator disables
    Disabled --> Ready: administrator enables
    Ready --> [*]: unregister
```

| XML element / GUI tab | What it stores | Examples |
|---|---|---|
| RegistrationInfo | Description, author, URI, source, date | Documentation metadata, not trusted proof of who created it |
| Triggers | Eligible events and boundaries | Daily, logon, session change, event |
| Principals | User/group identity, logon type, run level | InteractiveToken, Password, S4U, ServiceAccount |
| Settings | Scheduler policy and conditions | WakeToRun, StartWhenAvailable, MultipleInstancesPolicy, execution limit |
| Actions | Ordered actions (exec or COM handler on modern versions) | Executable, arguments, working directory |
| Registered task security | Who can inspect, modify or start it | Folder/task DACL, not the action process's token |

A registered task can be Disabled, Ready, Queued or Running. A definition can remain Ready after success or failure; NextRunTime and LastTaskResult refer to scheduling history, not whether an output is complete. A running task may spawn several child processes. Do not equate state Ready with success. A task path such as \Microsoft\Windows\... and TaskName together identify the registration. Unique instance IDs distinguish runs or activities; do not identify a run by name alone.

Read one task (replace names with an authorized known task; no changes):

```powershell
$task = Get-ScheduledTask | Where-Object State -eq Ready | Select-Object -First 1
if ($task) {
    $task | Format-List TaskName,TaskPath,State
    $task.Principal | Format-List *
    $task.Triggers | Format-List *
    $task.Actions | Format-List *
    $task.Settings | Format-List *
    $task | Get-ScheduledTaskInfo | Format-List *
    [xml]$xml = Export-ScheduledTask -TaskName $task.TaskName -TaskPath $task.TaskPath
    $xml.Task.RegistrationInfo
    $xml.Task.Triggers
    $xml.Task.Actions
}
```

Do not publish exported definitions: arguments, paths or identities may be sensitive. No credential passwords are restored by importing XML.

## 3. Trigger families and time behavior

| Trigger | Eligibility | GUI / PowerShell support | Common issue |
|---|---|---|---|
| Once | One time and date | New-ScheduledTaskTrigger -Once -At | start already passed |
| Daily | Every N days | -Daily -DaysInterval | time zone/daylight saving |
| Weekly | Days and interval | -Weekly -DaysOfWeek -WeeksInterval | local clock |
| Monthly/calendar | Monthly date or nth weekday | GUI or XML/COM | months lacking a chosen day |
| At startup | Boot, with optional delay | -AtStartup | network/storage may not be ready |
| At logon | User or any user sign-in | -AtLogOn -User | logon is not always unlock |
| Idle | Eligible when machine idle | GUI / XML/COM | load may prevent start |
| On event | Matching event log XPath subscription | GUI / XML/COM | channel disabled, query wrong or recursive |
| On registration | After task is registered/updated | GUI / XML/COM | import/update can cause immediate run |
| Session state change | Connect/disconnect, lock/unlock | GUI / XML/COM | session association |

A trigger has Enabled, StartBoundary, EndBoundary, optionally delay/random delay and repetition. Repetition interval is measured within its duration; an execution longer than the interval encounters the multiple instance rule. Do not confuse intervals with retries. Review local time zone, DST and server clock; record observed next-run time. A power state, expired boundary or disabled trigger can prevent a run. StartWhenAvailable can catch up eligible missed time-based schedules; it does not guarantee replay of every missed event trigger.

```powershell
$at = (Get-Date).Date.AddDays(1).AddHours(9)
$daily = New-ScheduledTaskTrigger -Daily -At $at -DaysInterval 1
$weekly = New-ScheduledTaskTrigger -Weekly -At $at -DaysOfWeek Monday,Wednesday,Friday -WeeksInterval 1
$boot = New-ScheduledTaskTrigger -AtStartup
$logon = New-ScheduledTaskTrigger -AtLogOn -User ([Security.Principal.WindowsIdentity]::GetCurrent().Name)
$repeat = New-ScheduledTaskTrigger -Once -At (Get-Date).AddMinutes(5) -RepetitionInterval (New-TimeSpan -Minutes 15) -RepetitionDuration (New-TimeSpan -Hours 1)
$daily,$weekly,$boot,$logon,$repeat | Format-List *
```

This constructs definitions in memory; no tasks registered. Get-Help New-ScheduledTaskTrigger -Full shows supported parameter sets; not every XML feature has a PowerShell constructor.

## 4. Identity, rights and action context

| LogonType | How it runs | Network / EFS |
|---|---|---|
| Interactive | Existing signed-in user | Same session availability, subject to token and policy |
| Password | Scheduler requests a logon using accepted credentials | Account's network rights, password lifecycle matters |
| S4U | No stored password, non-interactive | No network or encrypted file access in this mode |
| ServiceAccount | Built-in service account; managed account support depends on environment | SYSTEM/NetworkService normally computer identity on domain network; LocalService generally anonymous |
| Group | Applicable interactive group principal | Depends on actual interactive member |
| InteractiveOrPassword | Legacy compatibility option; avoid for new designs | Depends on active logon choice |

The account used to register the task is not necessarily the account running it. Batch logon typically needs SeBatchLogonRight and must not be denied; GPO can supersede local rights. Service logon right (SeServiceLogonRight) is not batch logon. HighestAvailable does not make an ordinary account an administrator. UAC and account policy still matter. Do not run as SYSTEM by default; grant read/execute only to the actual account on protected code, write access only to output. Keep code, output, secrets and working directory separate; do not include passwords in task arguments or command history. gMSA requires AD prerequisites and supported task registration; verify in a separate lab using approved service identity.

Use an explicit path to powershell.exe or pwsh.exe (different engine and modules), an absolute script path, explicit quoting, and working directory. -NoProfile skips user startup configuration; -NonInteractive fails rather than prompting; -File runs a script. Do not add -ExecutionPolicy Bypass to conceal signing/policy issues. A GUI application's window may not be accessible in a noninteractive session. Do not rely on mapped drives, current directory, HKCU or user profile availability.

## 5. Settings and conditions

| Setting | Meaning |
|---|---|
| DisallowStartIfOnBatteries / StopIfGoingOnBatteries | Power conditions |
| RunOnlyIfIdle / IdleSettings | Workload idle criteria |
| RunOnlyIfNetworkAvailable | Eligible connection, not proof remote service is reachable |
| WakeToRun | Request wake where supported |
| StartWhenAvailable | Allow eligible missed time-based start |
| AllowDemandStart | Permit Start-ScheduledTask / Run |
| ExecutionTimeLimit | Bound run duration; child behavior needs application design |
| RestartCount / RestartInterval | Retry on failure, not periodic scheduling |
| MultipleInstancesPolicy | Parallel, Queue, IgnoreNew or StopExisting |
| DeleteExpiredTaskAfter | Delete expired registrations under specified conditions; not normal log cleanup |

Choose IgnoreNew for a non-overlapping report. Queue can accumulate stale reports. Parallel needs independent output and concurrency control. StopExisting can interrupt file writes. Retry operations must be safe to repeat and avoid duplicate side effects.

```powershell
$settings = New-ScheduledTaskSettingsSet -StartWhenAvailable -MultipleInstances IgnoreNew -ExecutionTimeLimit (New-TimeSpan -Minutes 5) -RestartCount 2 -RestartInterval (New-TimeSpan -Minutes 2)
$settings | Format-List *
```

This only constructs settings. Leave battery/wake defaults unless the workload explicitly requires different behavior.

## 6. GUI and CLI: same definition, different views

In taskschd.msc, choose Task Scheduler Library > Create Task, not Basic Task when advanced options matter. For the existing report lab choose current user and limited rights in General, Daily in Triggers, the full engine path and script arguments in Actions, verify Conditions/Settings, save, right-click Run if allowed, and inspect Last Run Result plus new output. Use Export to save a private XML definition. Delete only the task created by you after proof. If using the PowerShell lab, do not create a second task with the same purpose.

| Goal | ScheduledTasks cmdlet | schtasks.exe equivalent |
|---|---|---|
| List / inspect | Get-ScheduledTask; Get-ScheduledTaskInfo | /query /tn "\name" /v /fo list |
| Define pieces | New-ScheduledTaskAction, Trigger, Principal, SettingsSet | /create options or XML |
| Combine in memory | New-ScheduledTask | construct XML |
| Register | Register-ScheduledTask | /create /tn "\name" /xml file.xml |
| Export | Export-ScheduledTask | /query /tn "\name" /xml |
| Update | Set-ScheduledTask | /change (limited fields) |
| Enable/disable | Enable-ScheduledTask / Disable-ScheduledTask | /change /enable or /disable |
| Demand start/stop | Start-ScheduledTask / Stop-ScheduledTask | /run or /end |
| Remove | Unregister-ScheduledTask | /delete /tn "\name" |

Use exact path/name; never /delete /tn * or mass disable. Inspect Get-Help and schtasks /? on the installed version. Most cmdlets accept a CIM session for remote targets; remote creation and rights must be authorized. Do not pass passwords on the command line.

## 7. Daily unattended-quality report (interactive lab identity)

Follow the first report lab to get scriptPath and outDir. This alternative uses the same safe report under the current interactive user and does not run when signed out. Choose a unique name. No task created until Register-ScheduledTask.

```powershell
$engine = "$env:SystemRoot\System32\WindowsPowerShell\v1.0\powershell.exe"
$scriptPath = (Resolve-Path '.\02-windows\powershell\scripts\ChannelHealth.ps1').Path
$name = 'LabDailyHealth-' + [guid]::NewGuid().ToString('N')
$outDir = Join-Path $env:LOCALAPPDATA $name
New-Item -ItemType Directory -Path $outDir -ErrorAction Stop | Out-Null
$who = [Security.Principal.WindowsIdentity]::GetCurrent().Name
$arg = '-NoProfile -NonInteractive -File "{0}" -OutputDirectory "{1}"' -f $scriptPath,$outDir
$action = New-ScheduledTaskAction -Execute $engine -Argument $arg -WorkingDirectory (Split-Path $scriptPath)
$trigger = New-ScheduledTaskTrigger -Daily -At (Get-Date).Date.AddDays(1).AddHours(9)
$principal = New-ScheduledTaskPrincipal -UserId $who -LogonType Interactive -RunLevel Limited
$settings = New-ScheduledTaskSettingsSet -ExecutionTimeLimit (New-TimeSpan -Minutes 5) -MultipleInstances IgnoreNew
Register-ScheduledTask -TaskName $name -TaskPath '\' -Action $action -Trigger $trigger -Principal $principal -Settings $settings -ErrorAction Stop
Get-ScheduledTaskInfo -TaskName $name -TaskPath '\'
Start-ScheduledTask -TaskName $name -TaskPath '\'
```

Starting is asynchronous. Wait for the task to finish; inspect state, last run and newest CSV, then validate with Test-ChannelReport.ps1 as in the main lab. Never count an old file as fresh. Inspect the XML before changing settings; save privately with an explicit encoding. Use Enable/Disable-ScheduledTask for a reversible pause. To clean up, if still running wait for completion (or stop your own approved task); disable and unregister only the exact GUID-named task, then retain or remove only its lab output under your retention policy.

## 8. Event-triggered task: GUI, XML and COM

Event triggers use a query over a channel (not the displayed text), and do not replay arbitrary historical entries. Use a uniquely named Application source plus event ID 731 in a disposable VM. Test the XPath first. Do not trigger on the task's own output or on broad event classes.

```xml
<QueryList>
  <Query Id="0" Path="Application">
    <Select Path="Application">*[System[Provider[@Name='HandbookTaskLab'] and EventID=731]]</Select>
  </Query>
</QueryList>
```

In the GUI, Create Task > Triggers > New > On an event > Custom > New Event Filter > XML > Edit query manually, paste that query. Keep the existing report action, interactive principal and limited rights; choose IgnoreNew and short execution limit. In an elevated lab console generate eventcreate.exe /L APPLICATION /T INFORMATION /ID 731 /SO HandbookTaskLab /D "Manual lab trigger". Confirm it is locally present using Get-WinEvent -FilterHashtable @{LogName='Application';ProviderName='HandbookTaskLab';Id=731} -MaxEvents 1. Then confirm new task history and new output. Generate a control with a different ID 732: it must not start a matching run. Event creation may create a source registration; leave it for the disposable lab or remove only the lab source using approved classic event source tooling after checking dependencies.

Task Scheduler exports XML with a default namespace, for example:

```xml
<EventTrigger>
  <Enabled>true</Enabled>
  <Subscription>&lt;QueryList&gt;&lt;Query Id="0" Path="Application"&gt;&lt;Select Path="Application"&gt;*[System[Provider[@Name='HandbookTaskLab'] and EventID=731]]&lt;/Select&gt;&lt;/Query&gt;&lt;/QueryList&gt;</Subscription>
</EventTrigger>
```

This fragment belongs inside Triggers, not a standalone task. The escaped subscription becomes XML text after parsing. Prefer exporting the GUI-created exact task and inspecting it rather than inventing unsupported schema elements. The COM API exposes more settings than module constructors. Read-only illustration:

```powershell
$svc = New-Object -ComObject 'Schedule.Service'
$svc.Connect()
$root = $svc.GetFolder('\')
$root.GetTasks(0) | Select-Object Name,Path,State,LastRunTime,LastTaskResult
# Definition only, no registration:
$definition = $svc.NewTask(0)
$eventTrigger = $definition.Triggers.Create(0) # TASK_TRIGGER_EVENT
$eventTrigger.Subscription = '<QueryList><Query Id="0" Path="Application"><Select Path="Application">*[System[Provider[@Name=''HandbookTaskLab''] and EventID=731]]</Select></Query></QueryList>'
$eventTrigger.Enabled = $true
$definition.XmlText
```

Do not register partial XML returned above. COM TaskFolder.RegisterTaskDefinition requires a valid principal, actions, settings, registration flags and logon type. Use official schema and documented API; export/import of a validated task is usually simpler.

## 9. History, result codes and health

The Operational channel records scheduler activity when enabled. Security auditing of Other Object Access Events yields registration changes (4698 created, 4699 deleted, 4700 enabled, 4701 disabled, 4702 updated) where configured. Operational 100/102 concern start/completion; 200/201 action start/completion; 101 or 203 may indicate failures; inspect provider version and XML rather than matching only IDs. Use 129 or matching process telemetry where available. Application output and process creation evidence are independent. Batch logon 4624 type 4 is relevant only when such a logon actually happened.

```powershell
Get-WinEvent -ListLog 'Microsoft-Windows-TaskScheduler/Operational'
Get-WinEvent -FilterHashtable @{LogName='Microsoft-Windows-TaskScheduler/Operational';StartTime=(Get-Date).AddHours(-1)} -MaxEvents 20 |
    Select TimeCreated,Id,RecordId,Message
Get-ScheduledTaskInfo -TaskPath '\' -TaskName $name
```

A LastTaskResult of 0 often means the action exited successfully, not that the report is correct. 0x41301 may indicate running, 0x41303 not yet run, 0x80070002 file not found, 0x8007052E logon failure; confirm context and whether the value is scheduler status, Win32/HRESULT [Windows error representation] or executable exit code. Use explicit exit in scripts. Do not flatten all nonzero codes to the same diagnosis.

| First missing stage | Check |
|---|---|
| Registration | exact path, definition permissions, API and logs |
| Trigger | enabled, boundaries, time, event query |
| Eligible but not started | power/idle/network, overlap, logon |
| Action launch | executable path, quoting, Start in, token, policy |
| Action failure | exit code, program stderr or private log, resource ACL |
| Result missing | wrong output directory or stale file, script content |
| Missing history | channel enabled before action, retention, permissions, forwarding |

## 10. Automation and versioned definitions

Inventory without exporting secrets: use [Get-TaskInventory.ps1](https://github.com/ajettesla/infra-handbook/blob/main/02-windows/scheduled-tasks/scripts/Get-TaskInventory.ps1) from an authorized PowerShell console. Save the CSV in a restricted output folder. Review differences against a known expected list; don't automatically delete unexpected tasks. For deploying a task across machines use a versioned reviewed script/definition, exact name and path, explicit principal; first compare current definition and verify supported attributes, update only when drift is approved, retain prior XML and registration rights separately. GPO Preferences Scheduled Tasks can create/update/replace/delete and item-level target; a local task may be overwritten at refresh. Do not run both competing owners. Roll back by restoring the approved definition/credentials and verifying a new result, not by deleting unrelated tasks.

References: [Task Scheduler](https://learn.microsoft.com/windows/win32/taskschd/about-the-task-scheduler), [task triggers](https://learn.microsoft.com/windows/win32/taskschd/task-triggers), [task schema](https://learn.microsoft.com/windows/win32/taskschd/task-scheduler-schema), [ScheduledTasks module](https://learn.microsoft.com/powershell/module/scheduledtasks/), [schtasks](https://learn.microsoft.com/windows-server/administration/windows-commands/schtasks).
