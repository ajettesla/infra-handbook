# Size a channel and choose how it fills

**How-to** · Intermediate · Server 2022 and Windows 11  
[Course home](README.md) · [Lab status](README.md#test-status) · [Glossary](glossary.md)

A busy computer can replace the evidence you need before a collector reconnects. Measure how many hours your log can hold.

## Decide what must survive

**Retention** means how long you can still retrieve a record. **Rotation** means what happens as storage fills. **Archiving** means keeping completed files separately. A fixed file size buys different amounts of time on quiet and busy machines.

| Setting | When the maximum is reached | Operational cost |
|---|---|---|
| Circular | Replace the oldest records first | Older evidence can disappear |
| Retain without automatic backup | Keep old entries and stop accepting new ones when full | Someone must handle capacity before it fills |
| AutoBackup | Save a full log and start another where supported | Archived files require space, access controls and cleanup |

The capacity is measured in bytes. One KiB is 1,024 bytes. One MiB is 1,024 KiB. **EPS** means events per second. A busy minute can be more important than the daily average.

## Prerequisites

Use a disposable lab computer. Inspect live channels read-only first. Changing size requires authorization and a protected copy of existing records.

## Steps

### 1. Read capacity and the surviving window

```powershell
$name = 'Application'
$old = Get-WinEvent -ListLog $name -ErrorAction Stop
$old | Format-List LogName,LogMode,FileSize,MaximumSizeInBytes,RecordCount,IsEnabled
wevtutil.exe gl $name
if ($old.RecordCount -gt 0) {
    Get-WinEvent -LogName $name -Oldest -MaxEvents 1 | Select-Object TimeCreated,RecordId
}
```

Record original maximum bytes, retention, autoBackup and free space. Use a representative period and a busy period. File allocation can stay flat during overwrite. Compare surviving times and record rates as well.

### 2. Estimate the window

An example workload produces 20 events per second at 1,200 bytes each. This is an estimate before storage overhead.

```powershell
$bytesPerSecond = 20 * 1200
[math]::Round($bytesPerSecond * 86400 / 1e9,4)
[math]::Round(512MB / $bytesPerSecond / 3600,2)
```

The result is 2.0736 decimal GB per day and 6.21 hours in 512 MiB [536,870,912 bytes]. A seven-hour outage exceeds that example. Account for bursts and the time required to catch up.

### 3. Choose a full-log behavior

Open the channel's **Properties** in Event Viewer. The size field uses KB. The `wevtutil` size switch uses bytes.

| Event Viewer choice | Retention and auto-backup | When full |
|---|---|---|
| Overwrite as needed | false, false | Oldest records are replaced |
| Archive when full | true, true | Windows saves a full log and continues. Monitor archive space |
| Do not overwrite | true, false | New records can be lost until space is available. Review special Security log behavior separately |

Changing modes is optional. For this test leave both choices intact. Use one owner for size, either a managed policy or the local setting.

### 4. Increase a lab log and verify

On an unmanaged practice host use the same session. This example increases Application to 64 MiB only when smaller. Skip it when policy controls size. Use at least 1 MiB in multiples of 64 KiB.

```powershell
$previous = [long]$old.MaximumSizeInBytes
$target = 64MB
if ($previous -lt $target) {
    wevtutil.exe sl $name "/ms:$target"
    if ($LASTEXITCODE -ne 0) { throw 'Log resize failed' }
}
Get-WinEvent -ListLog $name | Select-Object LogName,MaximumSizeInBytes,LogMode
```

## What you should see

If increased, the maximum is `67108864` and the mode is unchanged. If already larger, the original maximum remains. This is a practice value. Base real sizes on the measured gap.

## If it goes wrong

A size that changes back can mean policy is controlling it. Inspect computer policy and the approved channel configuration. If archives grow, check disk space and the approved transfer or deletion process. Never clear a shared log as a test.

## Restore and verify

Check the current value and [export required records](protect-logs.md) first. A reduction can lose history. Only on this disposable Application log, if you increased it and no other setting changed, return the saved size through Properties. Alternatively use `wevtutil.exe sl $name "/ms:$previous"`. Reread `wevtutil.exe gl $name`. Confirm the original size, mode and a fresh event.

## References

[Microsoft wevtutil commands](https://learn.microsoft.com/en-us/windows-server/administration/windows-commands/wevtutil) · [Measure collection overhead](../../collection/docs/18-collection-quality.md)

---

**Next** · [4.2 · Protect evidence and investigate gaps](protect-logs.md)
