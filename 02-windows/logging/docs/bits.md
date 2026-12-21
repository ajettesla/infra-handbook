# Background transfer jobs

**How-to** · Advanced · Server 2022 lab  
[Course home](README.md) · [Lab status](README.md#test-status) · [Glossary](glossary.md)

Match job ID, owner and state transitions. A queued transfer may not have finished.

## Prerequisites

Use an approved internal HTTPS file and a private test folder.

Prepare the private `$out` folder and [save the original settings](01-log-types.md) in the same session. Use an isolated test environment.

## Steps

Inspect the installed channel first. Follow [the channel procedure](18-server-sources.md) if it needs enabling. Use your own exact channel name.

| Source | Configure and generate | Look for |
|---|---|---|
| BITS [Background Intelligent Transfer Service] | Enable installed Bits-Client/Operational. On a lab client use `Start-BitsTransfer -Source 'https://web01.lab.example/health.txt' -Destination "$out\health.txt" -DisplayName 'HandbookTest'` with an existing trusted internal file | Compare job ID, owner, remote and local names, completion and error messages. `Get-BitsTransfer` shows current jobs for the user. A finished job can disappear. A browser download may use a different service |

```powershell
$logs = Get-WinEvent -ListLog '*Bits-Client*' -Force
$logs | Select-Object LogName,IsEnabled,RecordCount
foreach ($log in $logs | Where-Object { $_.IsEnabled -and $_.LogName -like '*/Operational' }) {
    Get-WinEvent -FilterHashtable @{LogName=$log.LogName;StartTime=(Get-Date).AddDays(-1)} -MaxEvents 15 |
        Select-Object TimeCreated,Id,ProviderName,RecordId,Message
}
```

## What you should see

Look for a record near the agreed time. Match job ID, owner and state transitions. A queued transfer may not have finished.

## If it goes wrong

Check network policy, source availability and job owner before assuming a lost event.

## Restore and verify

Return any temporarily enabled channel to its recorded state. Remove only disposable test output and keep the original job history.

## References

- [Printing events](https://learn.microsoft.com/en-us/answers/questions/4249740/how-to-get-print-start-and-end-time) (community example), [BITS](https://learn.microsoft.com/en-us/windows/win32/bits/about-bits), [Get-WindowsUpdateLog](https://learn.microsoft.com/en-us/powershell/module/windowsupdate/get-windowsupdatelog)

---

**Next** · [6.29 · Windows Update activity](updates.md)
