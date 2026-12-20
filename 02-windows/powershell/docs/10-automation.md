# 10 · Schedule a report and detect stale output

> **Draft lab** · Windows 11 or Server 2022 · Run from the checkout root · Live test pending

Use the [registration walkthrough](../../registry/docs/07-registry-services-and-tasks.md). Keep code in a folder writable only by maintainers. Give the task identity read and execute access to the script and permission to create reports in a separate restricted folder. Confirm the selected engine, working directory, time zone, profile and maximum run time.

## Lab

```powershell
Get-ScheduledTask -TaskName LabChannelHealth | Select-Object TaskName,State,Principal
Get-ScheduledTaskInfo -TaskName LabChannelHealth | Select-Object LastRunTime,LastTaskResult,NextRunTime
$latest = Get-ChildItem C:\LabReports -File -Filter "$env:COMPUTERNAME-*.csv" |
    Sort-Object LastWriteTimeUtc -Descending | Select-Object -First 1
if (!$latest -or $latest.LastWriteTimeUtc -lt [datetime]::UtcNow.AddHours(-26)) {
    throw 'Missing or stale daily report'
}
$rows = @(Import-Csv -LiteralPath $latest.FullName)
if ($rows.Count -ne 2) { throw 'Incomplete report' }
$rows | Select-Object Identity,Computer,Channel,Enabled,Count
```

## Read the result and recover

Expect a fresh row for System and Application under the task account. Result code zero without a new report needs investigation. Compare the task start time, action exit and file creation. Point a duplicate test action at a nonexistent output directory to verify failure handling, then delete the duplicate. Keep an approved retention limit. See [task history](../../scheduled-tasks/docs/01-task-history.md).

## Reference

[Technical documentation](https://learn.microsoft.com/en-us/powershell/module/scheduledtasks/)

[Course index](00-index.md) · [09 · Parse Windows events by field name](09-events.md) · [11 · Test and protect scripts](11-quality.md)
