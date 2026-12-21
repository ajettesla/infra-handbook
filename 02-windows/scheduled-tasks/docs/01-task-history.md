# Trace a task from registration to output

[Execution context](../../powershell/docs/13-execution-context.md)

> **Draft lab** · Windows Server 2022 · Live test pending

Follow the [lab registration](../../registry/docs/07-registry-services-and-tasks.md). A trigger makes a task eligible. The principal determines its access and the conditions determine whether it can start. A successful process launch still leaves the application result to verify. Check All Tasks History in Task Scheduler and note its prior setting.

## Lab

```powershell
$log = 'Microsoft-Windows-TaskScheduler/Operational'
Get-WinEvent -ListLog $log | Select-Object LogName,IsEnabled,RecordCount
$t = Get-ScheduledTask -TaskName LabChannelHealth -TaskPath '\'
$t.Actions | Select-Object Execute,WorkingDirectory
$t.Principal | Select-Object UserId,LogonType,RunLevel
$since = Get-Date
Start-ScheduledTask -InputObject $t
# Wait for the task to finish before running the next commands
Get-ScheduledTaskInfo -InputObject $t
Get-WinEvent -FilterHashtable @{LogName=$log;StartTime=$since} |
    Where-Object Message -Match 'LabChannelHealth' | Select-Object TimeCreated,Id,RecordId
```

## Read the result and recover

Compare launch, action and completion records with the [fresh report check](../../powershell/docs/10-automation.md). When history is disabled, enable it for an approved pilot before rerunning. It cannot reconstruct prior activity. Filter on TaskName in raw XML when localized messages differ.

Security 4698 and 4702 need Other Object Access Events auditing. Change only the test start time, inspect the update, restore it and unregister the disposable task after testing. Restore the previous history setting if it was changed solely for this lab.

## Reference

[Technical documentation](https://learn.microsoft.com/en-us/windows/win32/taskschd/task-scheduler-start-page)

[Category index](../../overview/docs/00-index.md)
