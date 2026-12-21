# Windows Update activity

**How-to** · Advanced · Server 2022 lab  
[Course home](README.md) · [Lab status](README.md#test-status) · [Glossary](glossary.md)

Compare the update identifier, result and time with installed history. A scan need not install anything.

## Prerequisites

Use a planned update window and read-only access to the update history.

Use the same session as [the private output folder setup](01-log-types.md) for `$out`. Start with read access. Keep the service settings and any exports private. Only run optional changes in an isolated practice environment.

## Steps

Inspect the installed channel first. Follow [the channel procedure](18-server-sources.md) if it needs enabling. Use your own exact channel name.

| Source | Configure and generate | Look for |
|---|---|---|
| Windows Update | Check WindowsUpdateClient/Operational and the WindowsUpdateClient provider in System. Observe a scheduled scan or update. Use `Get-WindowsUpdateLog -LogPath "$out\WindowsUpdate.log"` for a point-in-time conversion of existing ETL traces | Compare update title, error code, KB and reboot state. System 19/20 commonly represent installation success/failure. A scan alone will not produce an installation result. Regenerate the text log for later activity |

```powershell
$logs = Get-WinEvent -ListLog '*WindowsUpdateClient*' -Force
$logs | Select-Object LogName,IsEnabled,RecordCount
foreach ($log in $logs | Where-Object { $_.IsEnabled -and $_.LogName -like '*/Operational' }) {
    Get-WinEvent -FilterHashtable @{LogName=$log.LogName;StartTime=(Get-Date).AddDays(-1)} -MaxEvents 15 |
        Select-Object TimeCreated,Id,ProviderName,RecordId,Message
}
```

## What you should see

Look for a record near the agreed time. Compare the update identifier, result and time with installed history. A scan need not install anything.

## If it goes wrong

Check update source, maintenance window, pending restart and the service on the affected host.

## Restore and verify

Return any temporarily enabled channel to its recorded state. Remove only disposable test output and keep the original job history.

## References

- [Printing events](https://learn.microsoft.com/en-us/answers/questions/4249740/how-to-get-print-start-and-end-time) (community example), [BITS](https://learn.microsoft.com/en-us/windows/win32/bits/about-bits), [Get-WindowsUpdateLog](https://learn.microsoft.com/en-us/powershell/module/windowsupdate/get-windowsupdatelog)

---

**Next** · [6.30 · Hyper-V host and guest events](hyper-v.md)
