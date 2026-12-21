# Test host health before tuning the collector

Use Task Manager for a quick per-process view, `resmon.exe` for file paths, disk activity and network connections, and `perfmon.exe` for a repeatable counter set. On a VM compare the guest and hypervisor at the same time. Guest disk latency can rise because a different guest is using the same physical drive.

## Capture a one-minute baseline

These English counter names vary by language. Use `Get-Counter -ListSet *` to discover the installed names. Start from an authorized shell with access to performance counters. Use the same workload for the baseline and agent comparison. Save outputs privately.

```powershell
$counters = @(
    '\Processor(_Total)\% Processor Time',
    '\Memory\Available MBytes',
    '\Memory\Committed Bytes',
    '\Memory\Pages Input/sec',
    '\PhysicalDisk(_Total)\Avg. Disk sec/Read',
    '\PhysicalDisk(_Total)\Avg. Disk sec/Write',
    '\Network Interface(*)\Bytes Total/sec'
)
$samples = Get-Counter -Counter $counters -SampleInterval 2 -MaxSamples 30 -ErrorAction Stop
$samples.CounterSamples | Group-Object Path | ForEach-Object {
    $sorted = @($_.Group.CookedValue | Sort-Object)
    $stats = $sorted | Measure-Object -Minimum -Maximum -Average
    $rank = [int][Math]::Ceiling(0.95 * $sorted.Count)
    [pscustomobject]@{
        Counter=$_.Name;Samples=$stats.Count;Min=$stats.Minimum;Mean=$stats.Average
        P95=$sorted[$rank - 1];Max=$stats.Maximum
    }
}
```

P95 here is the nearest-rank 95th percentile [the value at or above 95 percent of observations]. Inspect invalid counter statuses and sample counts before comparing runs. Convert disk seconds to milliseconds by multiplying by 1,000. A read value of 0.044 means 44 ms. Compare the actual disk hosting the event log, event rate and outstanding requests. A single maximum cannot define a sustained storage issue.

## Watch the right process

```powershell
Get-CimInstance Win32_Service |
    Where-Object { $_.Name -match 'splunk|otel|observiq|bindplane' } |
    Select-Object Name,State,StartName,ProcessId
Get-CimInstance Win32_PerfFormattedData_PerfProc_Process |
    Where-Object { $_.Name -match 'splunk|otel|observiq|bindplane' } |
    Select-Object Name,IDProcess,PercentProcessorTime,WorkingSetPrivate,IOReadBytesPerSec,IOWriteBytesPerSec
Get-Service EventLog,WinRM
```

Select by verified service PID and child processes. Multiple instances can share a name. Sum per timestamp before computing minimum, average, p95 and maximum for a multi-process product. A process counter can exceed 100 percent across multiple logical CPUs. Record the processor count and normalization used. Divide working bytes by 1,048,576 for MiB. Do not compare working set with private committed bytes as if they were the same measurement.

| Symptom | Check together | Control |
|---|---|---|
| High CPU | Busy process, rule evaluation, XML rendering, signature update, host contention | Repeat with the same event mix and time window |
| Low available memory | Commit, page reads, cache and private bytes | Use RAMMap for memory distribution. A large cache can be reclaimable |
| Long delivery delays | Source clock, event rate, disk latency, backlog, errors and network throughput | Compare a fresh marker locally and downstream before and after the burst |
| Slow directory sign-in | Client DNS SRV lookup, site, clock, DC CPU, authentication time and replication | Time a repeatable `Resolve-DnsName` with `Measure-Command`. Record cache state. DNS timing alone is not logon latency |
| Service appears healthy yet no logs | Service state, active subscription, oldest available source record, newest downstream record and selection | Generate one in-scope marker and compare with an intentionally excluded event |

For a persistent incident create a limited Performance Monitor Data Collector Set with an explicit stop condition. Where installed, use Windows Performance Recorder for one approved, bounded trace and Windows Performance Analyzer to compare CPU, disk and process activity on a common timeline. Save the profile, duration and host conditions. Treat traces as sensitive. Use [delivery calculations](../../collection/docs/18-collection-quality.md) before changing queue or storage settings.

## Sources and next steps

- [RAMMap](https://learn.microsoft.com/en-us/sysinternals/downloads/rammap)
- [Windows Performance Recorder](https://learn.microsoft.com/en-us/windows-hardware/test/wpt/introduction-to-wpr)
- [Performance counters](https://learn.microsoft.com/en-us/windows/win32/perfctrs/about-performance-counters)
- [Forwarding performance](https://learn.microsoft.com/en-us/troubleshoot/windows-server/admin-development/configure-eventlog-forwarding-performance)
- [Windows course map](../../overview/docs/01-course-map.md) · [Windows logging book](../../logging/docs/README.md)

