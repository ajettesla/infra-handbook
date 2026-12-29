# Windows Scheduled Tasks: From Definition to Verified Report

**Chapter 06 — Task Scheduler**

[← 05 Windows services](../../services/docs/services-complete.md) · [Course map](../../overview/docs/overview-complete.md#reading-order) · [07 Registry →](../../registry/docs/registry-complete.md)

**Further study:** [Architecture, triggers, XML and automation](task-scheduler-reference.md). See the course map for prerequisites; complete the main path first if these labs require later chapters.

> **Status:** draft · **Applies to:** Windows 11 and Windows Server 2022

A scheduled task is not a continuously managed SCM service. Compare the [service lifecycle](../../services/docs/services-complete.md#1-service-architecture) and [service identity boundary](../../services/docs/services-complete.md#5-service-identities-and-security) before reading the task principal and run history.

This chapter provides a complete guide to Windows Task Scheduler, from reading a task definition to verifying one run, troubleshooting and restoring the lab. Follow one local report from its definition to the two rows it must produce, understanding every stage along the way.

## Study in two passes

This hands-on book is the first exercise. Then read [Task Scheduler architecture, triggers, XML and automation](task-scheduler-reference.md) for all trigger families, process launch, the COM API, task XML, task identities, command reference, event-driven jobs and management of recurring tasks. See [PowerShell language and engine](../../powershell/docs/powershell-complete.md#13-powershell-execution-architecture-terminal-host-engine-and-os) for scripts and [log lifecycle automation](../../logging/docs/log-lifecycle.md) for a recurring administrative workload.

## Goal

Trace a task from registration to output. Explain which identity ran the task, which trigger started it and what the result proves.

## Prerequisites

- One Windows member server or workstation with Task Scheduler access.
- [Windows lab overview](../../overview/docs/overview-complete.md) and [Server editions and first lab](../../basics/docs/01-server-basics.md).
- [Registry, services and scheduled tasks](../../registry/docs/registry-complete.md) for the initial task registration.
- [Execution contexts](../../powershell/docs/powershell-complete.md#121-compare-execution-contexts) for the difference between an interactive shell and a task principal.

## 1. Read a Task

### 1.1 Separate the Definition from Each Run

Open `taskschd.msc` on a desktop. Pick a task you may inspect under **Task Scheduler Library**. Leave its settings unchanged.

| Tab | Meaning | Possible surprise |
|---|---|---|
| **General** | Principal [identity used for the work] and rights | The author who saved the task may be another person |
| **Triggers** | Events that make the task eligible | A time can pass while the computer sleeps |
| **Actions** | Program, arguments and starting folder | A relative path can point to a different folder |
| **Conditions** | Requirements such as power, network or idle time | Battery power may prevent a start |
| **Settings** | Missed starts, time limit, retry and overlap rules | A previous run can prevent another instance [one execution] |
| **History** | Recorded activity, when enabled | A previously disabled history has no earlier entries to recover |

A daily trigger follows a schedule. A boot trigger follows system startup. A logon trigger follows a user sign-in. An event trigger uses a log query. Test an event query against a saved record first. Avoid any condition that the task's own output can repeatedly trigger.

```mermaid
flowchart TD
    A["Time or event"] --> B{"Eligible now?"}
    B -->|No| C["Check conditions and missed starts"]
    B -->|Yes| D{"Account and action available?"}
    D -->|No| E["Check sign-in and paths"]
    D -->|Yes| F["Program runs"]
    F --> G{"Exit code successful?"}
    G -->|No| H["Read program error"]
    G -->|Yes| I{"Fresh and complete result?"}
    I -->|No| J["Check destination and content"]
    I -->|Yes| K["Compare run history"]
```

### 1.2 Pick the Identity First

Start with **Run only when user is logged on**. This uses an existing interactive session [the user's signed-in desktop]. The exercise will fail if you sign out before the trigger.

An unattended job needs a supported sign-in method. A password-backed task can fail after a password change. Service for User (S4U) stores no password and cannot access network resources or encrypted files. For a domain workload, check whether a managed service account fits the program. Confirm **Log on as a batch job** and any deny policy when using batch sign-in.

Use full paths, including for network shares. A drive mapped in your desktop session may be absent in another session. Keep passwords out of arguments and exported task definitions.

## 2. Prepare the Report

### 2.1 Keep Code and Results Separate

Download the handbook and open its top folder. Review the two scripts before use. Follow your organization's script policy.

- **ChannelHealth.ps1** reads the **System** and **Application** logs. It writes one CSV [table stored as text] per run. It never exports message text.
- **Test-ChannelReport.ps1** reads one file. It checks the recorded time, expected account and computer, row names, basic values and filename.

On this private lab, the task runs under the same ordinary user who owns the files. Keep **Run with highest privileges** off. For a shared deployment, use a protected code directory such as `C:\LabScripts`. Only trusted maintainers should write there. Give the task account read and execute rights. Grant the required output rights separately on a private folder such as `C:\LabReports`. Review inherited rights on both.

In the ordinary window, create a unique output directory. The script stays in its original location. Keep the handbook in a local folder with no other writers.

```powershell
$scriptPath = (Resolve-Path -LiteralPath '.\02-windows\powershell\scripts\ChannelHealth.ps1' -ErrorAction Stop).Path
$checker = (Resolve-Path -LiteralPath '.\02-windows\scheduled-tasks\scripts\Test-ChannelReport.ps1' -ErrorAction Stop).Path
$engine = "$env:SystemRoot\System32\WindowsPowerShell\v1.0\powershell.exe"
$identity = [Security.Principal.WindowsIdentity]::GetCurrent().Name
$tag = [guid]::NewGuid().ToString('N')
$taskName = "LabChannelHealth-$tag"
$outDir = Join-Path $env:LOCALAPPDATA $taskName
$null = New-Item -ItemType Directory -Path $outDir -ErrorAction Stop
$taskName
$outDir
$identity
```

Write down the exact name and directory privately for cleanup. A different name on each attempt protects existing tasks.

### 2.2 Prove the Script Works on Its Own

Run the program in a separate PowerShell process. The report script exits with a numeric result. Save that number before running any other program.

```powershell
$begin = [DateTimeOffset]::UtcNow
& $engine -NoProfile -NonInteractive -File $scriptPath -OutputDirectory $outDir
$code = $LASTEXITCODE
$end = [DateTimeOffset]::UtcNow
if ($code -ne 0) { throw "Standalone script failed with exit $code" }
$first = @(Get-ChildItem -LiteralPath $outDir -File -Filter '*.csv')
if ($first.Count -ne 1) { throw 'Expected a single standalone report' }
& $checker -LiteralPath $first[0].FullName -Since $begin -Until $end -ExpectedIdentity $identity
Import-Csv -LiteralPath $first[0].FullName | Select-Object Computer, Identity, Channel, Enabled, Count
```

Illustrative output from the last command

```text
Computer Identity  Channel     Enabled Count
-------- --------  -------     ------- -----
CL01     LAB\Mina  System      True    831
CL01     LAB\Mina  Application True    312
```

Expect `Matched` and two distinct channels. Counts change. An enabled channel can be empty. UTC [a shared time standard] avoids confusion across local time zones. The filename and both rows use the same start time.

Try a deliberate mismatch without changing the clock. Check the same file against tomorrow's time window.

```powershell
& $checker -LiteralPath $first[0].FullName -Since $end.AddDays(1) -Until $end.AddDays(2) -ExpectedIdentity $identity
```

Expect the error `Report timestamp outside the requested run`. Continue only after the original check passes and this one fails. The valid file is now the old report that the scheduled run must replace with a new result.

## 3. Choose What to Record

### 3.1 Inspect Existing Recording Settings

In the administrator window, before registration, inspect two independent sources.

```powershell
$history = 'Microsoft-Windows-TaskScheduler/Operational'
$historyBefore = (Get-WinEvent -ListLog $history -ErrorAction Stop).IsEnabled
$historyBefore
auditpol.exe /get /subcategory:"Other Object Access Events"
$from = Get-Date
```

Record the history setting and both audit flags. On a localized system find the matching name with `auditpol.exe /list /subcategory:*`. Preserve this window for Part 6.

| Source | When to use it | What must be active before the test |
|---|---|---|
| **TaskScheduler/Operational** | Follow registration and individual action runs | Enable All Tasks History or enable this channel |
| **Windows Security** | Attribute changes to a user or service | Advanced Audit Policy → Object Access → Audit Other Object Access Events → Success |
| **Report directory** | Check the actual output | Program has permission to create files and read the result |

### 3.2 Enable Missing Evidence Only in a Local Trial

History affects every task on this computer. Task definitions can include sensitive arguments. Keep logs private. On managed computers request the change from the [policy owner](../../logging/docs/logging.md#33-apply-one-domain-audit-policy).

On a private, locally managed lab, run only the lines needed for missing settings. Record what you changed.

```powershell
if (!$historyBefore) { wevtutil.exe sl $history /e:true }
Get-WinEvent -ListLog $history | Select-Object LogName, IsEnabled
# Only if success was previously off and the local trial is authorized
auditpol.exe /set /subcategory:"Other Object Access Events" /success:enable
auditpol.exe /get /subcategory:"Other Object Access Events"
```

Expect `IsEnabled=True` and success auditing. Leave failure auditing as found. Older activity cannot be reconstructed by enabling a log later.

## 4. Register and Run

### 4.1 Prepare One Timed Request

Return to the ordinary window. Keep the machine awake and plugged in. Review these values before registering. Choose a quiet time when the current user will stay signed in.

```powershell
$arguments = '-NoProfile -NonInteractive -File "{0}" -OutputDirectory "{1}"' -f $scriptPath,$outDir
$action = New-ScheduledTaskAction -Execute $engine -Argument $arguments -WorkingDirectory (Split-Path $scriptPath)
$principal = New-ScheduledTaskPrincipal -UserId $identity -LogonType Interactive -RunLevel Limited
$settings = New-ScheduledTaskSettingsSet -MultipleInstances IgnoreNew -ExecutionTimeLimit (New-TimeSpan -Minutes 5)
$action | Select-Object Execute, Arguments, WorkingDirectory
```

`-NoProfile` skips user startup scripts. `-NonInteractive` prevents the program from waiting for answers. `IgnoreNew` skips a new request while an earlier instance runs. The time limit bounds one attempt.

For the graphical equivalent, use **Create Task**. Map the executable, argument string and working directory to **Program/script**, **Add arguments** and **Start in**. A repeating report could use **Daily at 09:00**. Decide whether to catch up a missed start, retry failures or skip overlapping runs. Use only the one-time registration below for this exercise.

### 4.2 Save and Check the Definition

```powershell
$registeredAt = [DateTimeOffset]::UtcNow
$due = (Get-Date).AddMinutes(3)
$trigger = New-ScheduledTaskTrigger -Once -At $due
$definition = @{
    TaskName = $taskName
    TaskPath = '\'
    Action = $action
    Principal = $principal
    Trigger = $trigger
    Settings = $settings
}
$created = Register-ScheduledTask @definition -ErrorAction Stop
$task = Get-ScheduledTask -TaskPath '\' -TaskName $taskName -ErrorAction Stop
$task = Get-ScheduledTaskInfo -InputObject $task
$task | Select-Object LastRunTime, NextRunTime, LastTaskResult
[xml]$saved = Export-ScheduledTask -TaskPath '\' -TaskName $taskName
$saved.Task.Principals.Principal | Select-Object UserId, LogonType, RunLevel
$saved.Task.Triggers.ChildNodes | Select-Object LocalName, StartBoundary, Enabled
$saved.Task.Actions.Exec | Select-Object Command, Arguments, WorkingDirectory
```

Expect the next local start about three minutes ahead. XML [text with named elements] reveals what was saved. Compare the full path, quotes and account. Windows may store the account as a numeric security identifier. Check `whoami.exe /user` for comparison.

If registration fails, stop. Do not replace a task, switch to SYSTEM or raise the run level. Keep the error. Clean up the trial files and restore any settings.

Wait for the chosen time **without clicking Run**. A manual launch would answer a different question.

## 5. Verify One Run

**A completed task is not necessarily a successful workload.**

```mermaid
flowchart TD
    A["Task triggered or started"] --> B["Task instance history"]
    B --> C{"Action launched?"}
    C -->|No| D["Check account, conditions and path"]
    C -->|Yes| E["Exit result and completion time"]
    E --> F{"Expected output present?"}
    F -->|No| G["Check action output and script errors"]
    F -->|Yes| H["Validate contents and record result"]
```

### 5.1 Match the Output to the Time Window

After the due time, run this check in the ordinary window. If the task still shows Running, wait for completion and check again. Do not start another instance.

```powershell
$task = Get-ScheduledTask -TaskPath '\' -TaskName $taskName -ErrorAction Stop
$info = Get-ScheduledTaskInfo -InputObject $task
$info | Select-Object LastRunTime, LastTaskResult, NumberOfMissedRuns
if ($task.State -in 'Running','Queued' -or $info.LastRunTime -lt $due.AddSeconds(-1)) {
    throw 'No completed run for this trigger yet'
}
if ($info.LastTaskResult -ne 0) { throw "Check result $($info.LastTaskResult) before accepting output" }
$new = @(Get-ChildItem -LiteralPath $outDir -File -Filter '*.csv' |
    Where-Object { $_.FullName -ne $first[0].FullName })
if ($new.Count -ne 1) { throw 'Expected exactly one additional file' }
$window = ([DateTimeOffset]$info.LastRunTime).AddSeconds(-1)
& $checker -LiteralPath $new[0].FullName -Since $window -Until ([DateTimeOffset]::UtcNow) -ExpectedIdentity $identity
```

The one-second margin accounts for time displayed in whole seconds. This exercise assumes one scheduled run, a stable clock and no other writers. If two new reports appear, inspect both. Picking the newest can hide an unexpected retry.

A result of zero means this action reported success. The checker adds evidence about the file. Neither proves which trigger fired. A copied or edited CSV is also possible. Compare the history next.

### 5.2 Read the Exact Task Path in the Logs

Copy only the task name printed in Part 2 into the administrator window when prompted. Keep the initial `$from` and `$history` values. The root task path starts with one backslash.

```powershell
$fullName = '\' + (Read-Host 'Paste the LabChannelHealth name without a leading slash')
function Find-LabTaskEvent {
    param([hashtable]$Filter)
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
            $fields[$node.GetAttribute('Name')] = $node.InnerText
        }
        if ($fields['TaskName'] -ne $fullName) { continue }
        $instance = $fields['TaskInstanceId']
        if (!$instance) { $instance = $fields['InstanceId'] }
        [pscustomobject]@{
            Time = $record.TimeCreated
            Log = $record.LogName
            Event = $record.Id
            Record = $record.RecordId
            Instance = $instance
            Result = $fields['ResultCode']
        }
    }
}
Find-LabTaskEvent @{LogName=$history; StartTime=$from} | Sort-Object Time
Find-LabTaskEvent @{LogName='Security'; Id=4698,4699,4700,4701,4702; StartTime=$from} | Sort-Object Time
```

Use a short window on the lab host. The query compares named XML fields to avoid searching translated message text. If the local provider uses another layout, inspect **Details → XML** and compare its actual fields.

| Stage | Possible record | What to compare |
|---|---|---|
| **Task saved** | Security 4698 and Operational 106 | Subject who registered it, task path, saved action and principal |
| **Definition changed** | Security 4702 | Updated XML, account, action and trigger |
| **Enabled or disabled** | Security 4700 or 4701 | Direction of the change and subject |
| **Task started** | Operational 100 | Path, run identity and instance identifier |
| **Program began and finished** | Operational 200 and 201 | Same instance, action and result code where present |
| **Task finished** | Operational 102 | Same instance and completion time |
| **Registration removed** | Security 4699 | Deleting subject and exact path |

Use the trigger message and time to distinguish a timed request from a manual one. Record numbers identify entries within a log. They do not connect two logs. Some entries have no instance field. Keep them separate when the link is uncertain.

### 5.3 Compare with a Manual Launch

After verifying the timed run, save the existing filenames and last start. In the ordinary window run `Start-ScheduledTask -TaskPath '\' -TaskName $taskName` once. The command requests a start and can return before completion.

Wait for a new last start and a completed state. Verify a third file against the new start time using the checker. For this comparison, exclude **both** earlier files. Rerun the two Part 5.2 queries. Expect a new run identifier where available. Starting an existing task requires no new 4698.

To practise change tracking, use only this disposable task. In its **Triggers** tab, move the time to tomorrow, apply and check 4702. Restore the original trigger, then disable and enable once. Check 4701 and 4700. Delete the task in Part 6 before leaving the lab.

## 6. Troubleshoot and Restore

### 6.1 Find the First Missing Result

| Symptom | Check first | Next action |
|---|---|---|
| **Task saved, no start** | Trigger, enabled state, local time and signed-in user | Inspect battery, idle and sleep conditions |
| **Manual run works, automatic run missing** | Trigger history and missed runs | Compare the scheduled time and overlap rule |
| **Action never opens** | Absolute path, quotes, directory and account rights | Run the same action with the same account |
| **Action starts, no report** | Output folder, write rights and exit code | Reproduce outside the scheduler with the same arguments |
| **Two rows, checker rejects file** | Exact channel names, identity, computer and UTC stamp | Check duplicate channels or mixed runs |
| **History exists, Security is empty** | Active audit policy at registration time | Compare a later approved definition change |
| **File exists, no matching run** | Standalone report or old output | Compare the embedded time and previous list of files |

For a safe failure test, run the standalone script with `-OutputDirectory` pointing to an unused, nonexistent subfolder. Expect exit code 1 and no new report. Keep the real output folder unchanged.

### 6.2 Remove Only This Registration

In the ordinary shell confirm that the saved action points to your unique lab directory. Skip this step if registration failed.

```powershell
$owned = Get-ScheduledTask -TaskPath '\' -TaskName $taskName -ErrorAction Stop
if ($owned.State -in 'Running','Queued') { throw 'Wait for the active run' }
if ($taskName -ne "LabChannelHealth-$tag" -or $owned.Actions.Count -ne 1 -or
    $owned.Actions[0].Execute -ne $engine -or $owned.Actions[0].Arguments -ne $arguments) {
    throw 'Definition changed. Review the task before removal'
}
Unregister-ScheduledTask -TaskPath '\' -TaskName $taskName -Confirm
Get-ScheduledTask -TaskPath '\' | Where-Object TaskName -eq $taskName
Get-ChildItem -LiteralPath $outDir -Force
```

Confirm only the expected name. The follow-up lookup should return no task. In the administrator window, repeat the Security query and check for 4699. Retain required evidence privately. Remove only the CSV files created here and the empty directory. Leave unrelated files alone.

### 6.3 Restore Logging and Check Your Diagnosis

If you enabled success auditing solely for this lab, run `auditpol.exe /set /subcategory:"Other Object Access Events" /success:disable`. If history was initially off and you enabled it, run `wevtutil.exe sl $history /e:false`. Repeat the starting checks. Do not clear either log.

**What did Mina miss?** A successful status and an existing file can describe different runs. Compare the scheduled window, run identifier, file timestamp, account, machine and both expected rows before accepting today's result.

**What if the report is correct but 4698 is absent today?** The definition may have been saved earlier. Search for today's execution separately.

**Test scope.** The [Windows example test](https://github.com/ajettesla/infra-handbook/blob/main/02-windows/scheduled-tasks/scripts/Test-ReportExamples.ps1) runs the local report, checks a valid file and eight invalid samples, and prepares a task in memory. Registration, timed execution, audit policy changes and cleanup require a separate interactive lab.

## Components and Evidence

Each component leaves a different trace. Reading only one source will miss the full picture.

| Component | What it controls | Where to look |
|---|---|---|
| Registration | Task name, path, description, author | Security 4698 (create), 4702 (update), 4701 (disable) |
| Trigger | Time, event, logon or schedule that makes the task eligible | Task Scheduler Operational 102 (action started), 201 (action completed) |
| Principal | Account, logon type, run level | Task definition XML, Security 4698 subject |
| Action | Executable, arguments, working directory | Task definition XML, process creation events |
| Conditions | Network, power, idle, deadline | Task definition XML, may prevent execution |
| Settings | History, multiple instances, restart on failure | Task definition XML, Operational channel |

## Task Components and Event IDs

### Task Registration Events

Task definition changes require **Object Access → Audit Other Object Access Events** to produce Security records.

```powershell
# Check the audit policy
auditpol.exe /get /subcategory:"Other Object Access Events"

# Look for registration and update events
Get-WinEvent -FilterHashtable @{
    LogName='Security'
    Id=4698, 4699, 4700, 4701, 4702
    StartTime=(Get-Date).AddHours(-1)
} | Select-Object TimeCreated, Id, RecordId, Message
```

| Event ID | Meaning |
|---|---|
| 4698 | A scheduled task was created |
| 4699 | A scheduled task was deleted |
| 4700 | A scheduled task was enabled |
| 4701 | A scheduled task was disabled |
| 4702 | A scheduled task was updated |

The subject in these events is the account that registered or changed the task, not necessarily the principal that runs it.

### Task Operational Events

The following IDs belong to the `Microsoft-Windows-TaskScheduler/Operational` channel, not the Security log. Confirm messages and schema on your installed build.

| Event ID | Meaning |
|---|---|
| 100 | Task instance started |
| 101 | Task failed to start |
| 102 | Whole task instance completed |
| 106 | Task registration created |
| 107 | Task triggered by the schedule |
| 110 | Task triggered by a user |
| 111 | Task terminated |
| 129 | Task process created |
| 140 | Task registration updated |
| 141 | Task registration deleted |
| 142 | Task disabled |
| 200 | Individual action started |
| 201 | Individual action completed; inspect its result code |
| 203 | Individual action failed to launch |

```mermaid
flowchart LR
    T["Trigger 107 or 110"] --> S{"Task starts?"}
    S -->|No| F["101 start failure"]
    S -->|Yes| R["100 task started"]
    R --> A{"Action launches?"}
    A -->|No| E["203 action launch failure"]
    A -->|Yes| B["200 action started"]
    B --> C["201 action completed; check result"]
    C --> D["102 task completed"]
```

Multiple actions may produce multiple 200/201 pairs in one task instance. A completed task is not proof the report is correct: inspect the per-action result, task instance identifier and output. A terminated or interrupted run need not follow this sequence.

Inspect the installed event provider (read-only; message text is localized):

```powershell
$ids = 100,101,102,106,107,110,111,129,140,141,142,200,201,203
(Get-WinEvent -ListProvider 'Microsoft-Windows-TaskScheduler').Events |
    Where-Object { $_.Id -in $ids } |
    Select-Object Id, Version, Description
```

See [Task Scheduler event reference](https://docs.nxlog.com/integrations/os/windows-task-scheduler.html) and confirm the provider metadata on your target Windows build.

## Controlled Test: Change and Restore

Use a disposable task on an isolated lab member. Never change a production task without authorization.

1. Record the current definition:

```powershell
$name = 'LabChannelHealth'
$before = Get-ScheduledTask -TaskName $name -TaskPath '\'
$wasEnabled = $before.Settings.Enabled
$before | Export-Clixml "$HOME\task-before.xml"
$before.Triggers | Format-List *
$before.Settings | Format-List *
```

2. Change one setting. For example, disable the task:

```powershell
Disable-ScheduledTask -InputObject $before
Get-ScheduledTask -TaskName $name -TaskPath '\' | Select-Object State
```

3. Confirm the change in events:

```powershell
Get-WinEvent -FilterHashtable @{
    LogName='Security'
    Id=4701
    StartTime=(Get-Date).AddMinutes(-5)
} | Select-Object TimeCreated, Message
```

4. Restore the original setting:

```powershell
if ($wasEnabled) { Enable-ScheduledTask -InputObject $before }
else { Disable-ScheduledTask -InputObject $before }
Get-ScheduledTask -TaskName $name -TaskPath '\' | Select-Object State
```

5. Clean up the disposable task after testing:

```powershell
Unregister-ScheduledTask -InputObject $before -Confirm:$false
```

## Task History and the Operational Channel

The History tab filters the shared Task Scheduler Operational channel to the selected task. Enable All Tasks History in the console enables that channel for future activity; it is not an independent history setting per task. Task Settings.Enabled controls whether a task itself is enabled.

```powershell
# Inspect the shared channel, not the task's Enabled setting
$log = 'Microsoft-Windows-TaskScheduler/Operational'
Get-WinEvent -ListLog $log | Select-Object LogName, IsEnabled, RecordCount, MaximumSizeInBytes
```

When history is disabled, enabling it for an approved pilot allows future activity to be recorded. It cannot reconstruct prior runs.

## Localized Messages and Raw XML

Event messages depend on the installed language. Filter on task name in raw XML when messages differ.

```powershell
$log = 'Microsoft-Windows-TaskScheduler/Operational'
$taskPath = '\LabChannelHealth'
Get-WinEvent -FilterHashtable @{LogName=$log; StartTime=(Get-Date).AddHours(-1)} |
    ForEach-Object {
        $event = $_
        $data = @{}
        foreach ($field in ([xml]$event.ToXml()).Event.EventData.Data) {
            $data[[string]$field.Name] = [string]$field.'#text'
        }
        if ($data.TaskName -eq $taskPath) {
            [pscustomobject]@{
                TimeCreated = $event.TimeCreated
                Id = $event.Id
                TaskName = $data.TaskName
                InstanceId = if ($data.TaskInstanceId) { $data.TaskInstanceId } else { $data.InstanceId }
                ResultCode = $data.ResultCode
            }
        }
    }
```

## Verify

- The task definition, principal, trigger and action are recorded before any change.
- A run produces matching Operational events: start, action and completion.
- The output file exists and its timestamp matches the completion event.
- A registration or update produces the expected Security event when auditing is active.
- The original setting is restored after a controlled change.
- The disposable task is removed after testing.

## Troubleshooting

| Symptom | Likely cause | First check |
|---|---|---|
| Task does not run | Disabled, conditions not met, or trigger not fired | `Get-ScheduledTaskInfo` for `LastTaskResult`, check `Enabled` and conditions |
| Task runs but no output | Wrong working directory, missing file, or application error | Compare `WorkingDirectory` with the actual path, check Application log |
| No 4698 for a known registration | Audit Other Object Access Events not enabled | `auditpol.exe /get /subcategory:"Other Object Access Events"` |
| Operational channel empty | Channel disabled or history not enabled | `Get-WinEvent -ListLog` for `IsEnabled`, check Task Scheduler settings |
| Task runs as wrong user | Principal differs from registrant | Compare `$t.Principal.UserId` with the Security 4698 subject |
| Missed runs | Machine off, battery, or network condition | Check `NumberOfMissedRuns` and `Settings` conditions |

## References

- [Task Scheduler start page](https://learn.microsoft.com/en-us/windows/win32/taskschd/task-scheduler-start-page) · Microsoft
- [Scheduled task events](https://learn.microsoft.com/en-us/windows/win32/taskschd/task-scheduler-events) · Microsoft
- [4698: A scheduled task was created](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/event-4698) · Microsoft
- [4702: A scheduled task was updated](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/event-4702) · Microsoft
- [Task Scheduler operational channel](https://learn.microsoft.com/en-us/windows/win32/taskschd/task-scheduler-operational-channel) · Microsoft
- Related lesson: [Host protection and recovery](../../security/docs/security-complete.md).
- [Windows course map](../../overview/docs/overview-complete.md)

---

*This chapter consolidates task definition, registration, execution verification, evidence collection, troubleshooting and restoration into one complete guide for Windows Task Scheduler administration.*
