# 10 · Schedule a report and detect stale output

> **Status:** draft · **Last tested:** pending Windows lab · **Applies to:** Windows Server 2022 and Windows 11

## Goal

Schedule a daily report using a registered task. Detect stale or incomplete output. Confirm the selected engine, working directory, time zone, profile and maximum run time.

## Prerequisites

- One Windows member server or workstation with a registered scheduled task.
- [Windows lab overview](../../overview/docs/00-index.md) and [09 · Parse Windows events by field name](09-events.md).
- [Registration walkthrough](../../registry/docs/07-registry-services-and-tasks.md) for task setup.

## Steps

Use the [registration walkthrough](../../registry/docs/07-registry-services-and-tasks.md). Keep code in a folder writable only by maintainers. Give the task identity read and execute access to the script and permission to create reports in a separate restricted folder. Confirm the selected engine, working directory, time zone, profile and maximum run time.

### 1. Inspect the scheduled task

```powershell
Get-ScheduledTask -TaskName LabChannelHealth | Select-Object TaskName, State, Principal
```

`Get-ScheduledTask` shows the task definition. Compare `TaskName`, `State` and `Principal` with the expected task configuration. The principal determines which account runs the task.

### 2. Check task execution history

```powershell
Get-ScheduledTaskInfo -TaskName LabChannelHealth | Select-Object LastRunTime, LastTaskResult, NextRunTime
```

`Get-ScheduledTaskInfo` shows the last run time, last task result and next run time. A result code of zero without a new report needs investigation. Compare the task start time, action exit and file creation.

### 3. Detect stale or missing reports

```powershell
$latest = Get-ChildItem C:\LabReports -File -Filter "$env:COMPUTERNAME-*.csv" |
    Sort-Object LastWriteTimeUtc -Descending | Select-Object -First 1
if (!$latest -or $latest.LastWriteTimeUtc -lt [datetime]::UtcNow.AddHours(-26)) {
    throw 'Missing or stale daily report'
}
```

`Get-ChildItem` finds the latest report file. `Sort-Object LastWriteTimeUtc -Descending` sorts by write time. The `if` statement throws an error if the report is missing or older than 26 hours.

### 4. Validate report completeness

```powershell
$rows = @(Import-Csv -LiteralPath $latest.FullName)
if ($rows.Count -ne 2) { throw 'Incomplete report' }
$rows | Select-Object Identity, Computer, Channel, Enabled, Count
```

`Import-Csv` reads the report. The `if` statement throws an error if the report does not have exactly 2 rows. `Select-Object` shows the key fields.

### 5. Test failure handling

Point a duplicate test action at a nonexistent output directory to verify failure handling, then delete the duplicate. Keep an approved retention limit. See [task history](../../scheduled-tasks/docs/01-task-history.md).

## Verify

- The scheduled task is registered with the correct principal.
- `Get-ScheduledTaskInfo` shows the last run time and result code.
- The latest report is found and is not stale.
- The report has exactly 2 rows for System and Application.
- The report shows `Identity`, `Computer`, `Channel`, `Enabled` and `Count`.
- Failure handling is tested with a nonexistent output directory.

## Troubleshooting

| Symptom | Likely cause | First check |
|---|---|---|
| Task not found | Wrong task name or not registered | Check `Get-ScheduledTask` output and task registration |
| Last task result not zero | Script error, permissions, or wrong engine | Compare task start time, action exit, and file creation |
| Report missing or stale | Task not running or output directory wrong | Check `Get-ScheduledTaskInfo`, task trigger, and output path |
| Report incomplete | Script error or partial write | Compare row count with expected channels |
| Report has wrong fields | Script changed or wrong report selected | Compare `Select-Object` output with expected fields |
| Failure handling not triggered | Duplicate action not configured or wrong path | Check duplicate action configuration and output directory |

## References

- [Get-ScheduledTask](https://learn.microsoft.com/en-us/powershell/module/scheduledtasks/get-scheduledtask) · Microsoft
- [Get-ScheduledTaskInfo](https://learn.microsoft.com/en-us/powershell/module/scheduledtasks/get-scheduledtaskinfo) · Microsoft
- [Task Scheduler](https://learn.microsoft.com/en-us/windows/win32/taskschd/task-scheduler-start-page) · Microsoft
- Continue with [11 · Test and protect scripts](11-quality.md).
- [Course index](00-index.md)