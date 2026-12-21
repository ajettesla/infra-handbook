# Scheduled task changes and execution

**How-to** · Advanced · Server 2022 lab  
[Course home](README.md) · [Lab status](README.md#test-status) · [Glossary](glossary.md)

Registration records a task definition. An action can still fail when the task actually runs.

## Prerequisites

Use a member with the [scheduled report exercise](../../scheduled-tasks/docs/01-task-history.md) and Task Scheduler access.

Record the [starting settings](01-log-types.md) before any change. Use only your own isolated lab. Follow the domain policy owner for managed computers.

## Steps

1. For task definition changes select **Object Access → Audit Other Object Access Events**. Use Success and preserve required failures.
2. For runtime history inspect Task Scheduler → Enable All Tasks History and the Operational channel. This affects other tasks on the host too. Record its previous state first.
3. Run these local alternatives individually only on an unmanaged lab host.

```powershell
$name = 'Microsoft-Windows-TaskScheduler/Operational'
wevtutil.exe gl $name
auditpol.exe /get /subcategory:"Other Object Access Events"
$since = Get-Date
# Only for an approved local change
auditpol.exe /set /subcategory:"Other Object Access Events" /success:enable /failure:enable
wevtutil.exe sl $name /e:true
```

4. Register or update the harmless lab report using the linked exercise. Run it once. Compare the task path, instance identifier and output time.

```powershell
Get-WinEvent -FilterHashtable @{LogName='Security';Id=4698,4699,4700,4701,4702;StartTime=$since} |
    Select-Object TimeCreated,Id,RecordId,Message
Get-WinEvent -FilterHashtable @{LogName=$name;Id=100,102,200,201;StartTime=$since} |
    Select-Object TimeCreated,Id,RecordId,Message
```

## What you should see

4698 means creation, 4699 deletion, 4700 enable, 4701 disable and 4702 update. For a run compare 100 and 102 with 200 and 201 where available. Confirm a fresh output file.

## If it goes wrong

An existing task can run without a new registration. If the action failed, check principal, working directory, executable path and result code.

## Restore and verify

Use the task lab cleanup for the specific test task. Restore prior history state and flags. Confirm normal tasks remain scheduled.

## References

[4698](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/event-4698) · [Task exercise](../../scheduled-tasks/docs/01-task-history.md)

---

**Next** · [6.21 · Lock, unlock and clock changes](desktop.md)
