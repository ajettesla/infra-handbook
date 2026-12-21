# Print jobs and queues

**How-to** · Advanced · Server 2022 lab  
[Course home](README.md) · [Lab status](README.md#test-status) · [Glossary](glossary.md)

Match the server, queue, job and submitting user. A spooler record does not prove paper reached the tray.

## Prerequisites

Use a dedicated test queue. Job titles and usernames can be sensitive.

Record the [starting settings](01-log-types.md) before any change. Use only your own isolated lab. Follow the domain policy owner for managed computers.

## Steps

Inspect the installed channel first. Follow [the channel procedure](18-server-sources.md) if it needs enabling. Use your own exact channel name.

| Source | Configure and generate | Look for |
|---|---|---|
| Print server | Enable PrintService/Operational on the print server. Send a one-page test to a permitted queue on the selected print server | 307 for a completed print job on applicable builds. Compare queue, owner, time and size. Review PrintService/Admin for faults. A local PDF printer can bypass the server. Treat document names as sensitive |

```powershell
$logs = Get-WinEvent -ListLog '*PrintService*' -Force
$logs | Select-Object LogName,IsEnabled,RecordCount
foreach ($log in $logs | Where-Object { $_.IsEnabled -and $_.LogName -like '*/Operational' }) {
    Get-WinEvent -FilterHashtable @{LogName=$log.LogName;StartTime=(Get-Date).AddDays(-1)} -MaxEvents 15 |
        Select-Object TimeCreated,Id,ProviderName,RecordId,Message
}
```

## What you should see

Look for a record near the agreed time. Match the server, queue, job and submitting user. A spooler record does not prove paper reached the tray.

## If it goes wrong

Check which server owns the queue and whether printing occurred directly on the client.

## Restore and verify

Return any temporarily enabled channel to its recorded state. Remove only disposable test output and keep the original job history.

## References

- [Printing events](https://learn.microsoft.com/en-us/answers/questions/4249740/how-to-get-print-start-and-end-time) (community example), [BITS](https://learn.microsoft.com/en-us/windows/win32/bits/about-bits), [Get-WindowsUpdateLog](https://learn.microsoft.com/en-us/powershell/module/windowsupdate/get-windowsupdatelog)

---

**Next** · [6.28 · Background transfer jobs](bits.md)
