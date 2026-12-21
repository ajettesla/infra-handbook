# Measure volume, noise and cost

**Tutorial** · Intermediate · Server 2022 and Windows 11  
[Course home](README.md) · [Lab status](README.md#test-status) · [Glossary](glossary.md)

A short burst can fill a log even when the daily average looks safe. Measure a quiet window and a busy one.

## Prerequisites

Use a lab PC with System read access. This exercise changes no recording settings. Avoid a whole-day query on a busy server.

## Steps

### 1. Sample a bounded window

```powershell
$finish = Get-Date
$begin = $finish.AddMinutes(-10)
$query = @{LogName='System'; StartTime=$begin; EndTime=$finish}
$rows = @(Get-WinEvent -FilterHashtable $query -MaxEvents 2001 -ErrorAction Stop)
if ($rows.Count -gt 2000) { throw 'Window too busy. Shorten the period and repeat.' }
$rows | Group-Object ProviderName,Id | Sort-Object Count -Descending |
    Select-Object -First 5 Count,Name
$bytes = ($rows | ForEach-Object {
    [Text.Encoding]::UTF8.GetByteCount($_.ToXml())
} | Measure-Object -Sum).Sum
$seconds = ($finish - $begin).TotalSeconds
[pscustomobject]@{
    Records = $rows.Count
    EPS = [math]::Round($rows.Count / $seconds,3)
    SampleXmlBytes = $bytes
    RawGBPerDay = [math]::Round($bytes / $seconds * 86400 / 1e9,4)
}
```

EPS means events per second. The cap prevents an incomplete sample from looking like a full one. If no records match, verify access and choose a known active window. Record the interval, machine role and observed workload alongside each result.

### 2. Compare scenarios

| Example input | Calculation | Result |
|---|---|---|
| 50 EPS at 1,200 bytes | 50 × 1,200 × 86,400 | 5.184 GB per day before transport overhead |
| One hour disconnected | 50 × 1,200 × 3,600 | 216 MB waiting to send |
| Delivery at 75 EPS while 50 EPS still arrive | 180,000 waiting events ÷ 25 extra EPS | Two hours to catch up |

Bandwidth is actual transmitted bytes × 8 ÷ seconds. XML size, EVTX disk use, network traffic and billed volume can differ. Compare with destination measurements. Use the applicable charged units and contracted rate for a cost estimate.

### 3. Decide what to keep

For each frequent event list the investigation it supports, required fields and retention period. Preserve rare failures, policy changes and events needed to connect identities. Scope expensive network successes or debug traces to an approved pilot first. Compare a positive test and a near miss before and after a filter change.

## What you should see

A ranked list of providers and IDs and an estimate for that window. Repeated approved health checks may dominate. A high count alone does not make an event safe to discard.

## If it goes wrong

A blocked queue can hide load at the receiver. Compare the same time window on the source, agent and destination. Check time zones and duplicate routes before reducing coverage. Keep private samples outside the repository.

## References

[Collector comparison and loss checks](../../collection/docs/18-collection-quality.md) · [Microsoft Get-WinEvent](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.diagnostics/get-winevent?view=powershell-7.5)

---

**Next** · [5.1 · Why collect centrally](central-collection.md)
