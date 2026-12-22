# Trace a task from registration to output

> **Status:** draft · **Last tested:** pending Windows lab · **Applies to:** Windows Server 2022 and Windows 11

## Goal

Compare task registration, actual execution and a fresh output file. Explain which identity ran the task, which trigger started it and what the result proves.

## Prerequisites

- One Windows member server or workstation with Task Scheduler access.
- [Windows lab overview](../../overview/docs/00-index.md) and [Server editions and first lab](../../basics/docs/01-server-basics.md).
- [Registry, services and scheduled tasks](../../registry/docs/07-registry-services-and-tasks.md) for the initial task registration.
- [Execution contexts](../../powershell/docs/13-execution-context.md) for the difference between an interactive shell and a task principal.

## Steps

A scheduled task has a registered definition, a trigger, a principal and an action. A trigger makes a task eligible. The principal determines its access. The action determines what runs. A successful process launch still leaves the application result to verify. The task can run under a different identity than the one that registered it.

### 1. Task components and their evidence

Each component leaves a different trace. Reading only one source will miss the full picture.

| Component | What it controls | Where to look |
|---|---|---|
| Registration | Task name, path, description, author | Security 4698 (create), 4702 (update), 4701 (disable) |
| Trigger | Time, event, logon or schedule that makes the task eligible | Task Scheduler Operational 102 (action started), 201 (action completed) |
| Principal | Account, logon type, run level | Task definition XML, Security 4698 subject |
| Action | Executable, arguments, working directory | Task definition XML, process creation events |
| Conditions | Network, power, idle, deadline | Task definition XML, may prevent execution |
| Settings | History, multiple instances, restart on failure | Task definition XML, Operational channel |

### 2. Inspect one existing task

Start with a read-only check. The lab task `LabChannelHealth` is registered in the [Registry and tasks chapter](../../registry/docs/07-registry-services-and-tasks.md). If you have not completed that exercise, create a simple test task first.

```powershell
# Check the Operational channel state
$log = 'Microsoft-Windows-TaskScheduler/Operational'
Get-WinEvent -ListLog $log | Select-Object LogName, IsEnabled, RecordCount

# Inspect the task definition
$t = Get-ScheduledTask -TaskName LabChannelHealth -TaskPath '\'
$t | Select-Object TaskName, TaskPath, State, Description

# What runs and where
$t.Actions | Select-Object Execute, Arguments, WorkingDirectory

# Who runs it and with what rights
$t.Principal | Select-Object UserId, LogonType, RunLevel

# When it can run
$t.Triggers | Select-Object Enabled, StartBoundary, Repetition

# Conditions that might block execution
$t.Settings | Select-Object Enabled, AllowStartIfOnBatteries, StopIfGoingOnBatteries,
    ExecutionTimeLimit, RestartCount, RestartInterval
```

### 3. Run the task and follow the evidence

Record the time before starting. Wait for the task to finish before reading results.

```powershell
$since = Get-Date
Start-ScheduledTask -InputObject $t

# Wait for completion - check LastRunTime and LastTaskResult
Start-Sleep -Seconds 5
Get-ScheduledTaskInfo -InputObject $t |
    Select-Object LastRunTime, LastTaskResult, NextRunTime, NumberOfMissedRuns

# Operational channel events for this task
Get-WinEvent -FilterHashtable @{LogName=$log; StartTime=$since} |
    Where-Object { $_.Message -match 'LabChannelHealth' } |
    Select-Object TimeCreated, Id, RecordId, Message
```

| Event ID | Meaning |
|---|---|
| 100 | Task started |
| 101 | Task started from another source |
| 102 | Action completed |
| 200 | Task instance started |
| 201 | Task instance completed |
| 103 | Action started |
| 104 | Task registered or updated |
| 105 | Task updated |
| 106 | Task registered in the console |
| 107 | Task disabled or enabled |
| 108 | Task deleted or removed |
| 109 | Task disabled |
| 110 | Task enabled |
| 111 | Task launched manually |
| 112 | Task launch failed |
| 113 | Task launched on behalf of a user |
| 114 | Task launched from a trigger |
| 115 | Task launched as a separate process |
| 116 | Task launched as an in-process instance |
| 117 | Task launched as a service |
| 118 | Task launched as a scheduled job |
| 119 | Task launched as an event-driven job |
| 120 | Task launched as a logon-driven job |

The exact set depends on the Windows version. Record what your build emits.

### 4. Check the output file

A task can launch successfully and still produce no useful result. Verify the application output independently.

```powershell
# Check if the task wrote a file
$reportPath = 'C:\LabReports\channel-health.txt'
if (Test-Path $reportPath) {
    Get-Item $reportPath | Select-Object FullName, Length, LastWriteTime
    Get-Content $reportPath -TotalCount 20
} else {
    Write-Warning "Expected output file not found at $reportPath"
}
```

Compare the file timestamp with the task completion event. A file older than the run means the task did not write a fresh result.

### 5. Task registration evidence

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

### 6. Controlled test: change and restore

Use a disposable task on an isolated lab member. Never change a production task without authorization.

1. Record the current definition:

```powershell
$name = 'LabChannelHealth'
$before = Get-ScheduledTask -TaskName $name -TaskPath '\'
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
Enable-ScheduledTask -InputObject $before
Get-ScheduledTask -TaskName $name -TaskPath '\' | Select-Object State
```

5. Clean up the disposable task after testing:

```powershell
Unregister-ScheduledTask -InputObject $before -Confirm:$false
```

### 7. Task history and the Operational channel

Task Scheduler can keep per-task history. This is separate from the Operational channel and must be enabled.

```powershell
# Check if history is enabled for the task
Get-ScheduledTask -TaskName $name -TaskPath '\' |
    Select-Object TaskName, @{N='HistoryEnabled';E={$_.Settings.Enabled}}

# In Task Scheduler: select the task → Properties → Settings → "Place full task history in the custom log file"
# Or enable All Tasks History: Task Scheduler (local) → Action → Enable All Tasks History
```

When history is disabled, enabling it for an approved pilot allows future activity to be recorded. It cannot reconstruct prior runs.

### 8. Localized messages and raw XML

Event messages depend on the installed language. Filter on task name in raw XML when messages differ.

```powershell
Get-WinEvent -FilterHashtable @{LogName=$log; StartTime=(Get-Date).AddHours(-1)} |
    Where-Object { $_.ToXml() -match 'LabChannelHealth' } |
    Select-Object TimeCreated, Id, @{N='TaskName';E={[xml]$_.ToXml()} .Event.EventData.Data |
        Where-Object { $_.Name -eq 'TaskName' } | Select-Object -ExpandProperty '#text' }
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
- Continue with [Host protection and recovery](../../security/docs/17-protection-and-recovery.md).
- [Category index](../../overview/docs/00-index.md)