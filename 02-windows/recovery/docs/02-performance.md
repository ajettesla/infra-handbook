# Measure host and collector health

> **Status:** draft · **Last tested:** pending Windows lab · **Applies to:** Windows Server 2022 and Windows 11

## Goal

Compare guest and hypervisor performance at the same time. Capture a repeatable baseline before and after an agent change. Identify whether high latency comes from the host, the guest, or the collector.

## Prerequisites

- One Windows member server or workstation with access to performance counters.
- [Windows lab overview](../../overview/docs/00-index.md) and [Boot and performance](../../internals/docs/02-boot-and-performance.md).
- [Forwarding reliability and parser checks](../../collection/docs/18-collection-quality.md) for delivery calculations.

## Steps

Use Task Manager for a quick per-process view, `resmon.exe` for file paths, disk activity and network connections, and `perfmon.exe` for a repeatable counter set. On a VM compare the guest and hypervisor at the same time. Guest disk latency can rise because a different guest is using the same physical drive.

### 1. Capture a one-minute baseline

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

### 2. Watch the right process

```powershell
# Identify collector services
Get-CimInstance Win32_Service |
    Where-Object { $_.Name -match 'splunk|otel|observiq|bindplane' } |
    Select-Object Name, State, StartName, ProcessId

# Check resource usage for those PIDs
Get-CimInstance Win32_PerfFormattedData_PerfProc_Process |
    Where-Object { $_.Name -match 'splunk|otel|observiq|bindplane' } |
    Select-Object Name, IDProcess, PercentProcessorTime, WorkingSetPrivate, IOReadBytesPerSec, IOWriteBytesPerSec

# Verify core services
Get-Service EventLog, WinRM
```

Select by verified service PID and child processes. Multiple instances can share a name. Sum per timestamp before computing minimum, average, p95 and maximum for a multi-process product. A process counter can exceed 100 percent across multiple logical CPUs. Record the processor count and normalization used. Divide working bytes by 1,048,576 for MiB. Do not compare working set with private committed bytes as if they were the same measurement.

### 3. Compare guest and host

On a virtual machine, guest metrics alone can mislead. A different guest on the same physical storage can raise latency without any change inside this VM.

1. Record the guest baseline using the counter set above.
2. On the hypervisor, check the physical disk hosting the guest virtual disk, CPU ready time, memory ballooning and network throughput for the same time window.
3. Compare the two timelines. If guest disk latency rose but the physical disk is healthy, check storage contention from other guests. If guest CPU is high but host CPU ready is low, the workload is genuinely busy inside the guest.

### 4. Persistent monitoring with Data Collector Sets

For a persistent incident create a limited Performance Monitor Data Collector Set with an explicit stop condition.

1. Open `perfmon.msc` → Data Collector Sets → User Defined → New → Data Collector Set.
2. Choose **Create manually** → Performance counter object.
3. Add the counters from step 1, plus any collector-specific counters.
4. Set the sample interval to five seconds and the duration to ten minutes.
5. Choose a restricted output directory and start the set.
6. Explicitly stop the set when the collection window ends.
7. Open the BLG [binary performance log] under Performance Monitor → Properties → Source → Log files.

Where installed, use Windows Performance Recorder for one approved, bounded trace and Windows Performance Analyzer to compare CPU, disk and process activity on a common timeline. Save the profile, duration and host conditions. Treat traces as sensitive.

### 5. Collector-specific health checks

Before tuning queue or storage settings, measure the actual delivery path.

```powershell
# Check event log channel health
Get-WinEvent -ListLog Security, System, Application |
    Select-Object LogName, IsEnabled, RecordCount, MaximumSizeInBytes,
        @{N='SizeMB';E={[math]::Round($_.FileSize / 1MB, 2)}}

# Check oldest and newest records in a channel
$oldest = Get-WinEvent -LogName Security -Oldest -MaxEvents 1
$newest = Get-WinEvent -LogName Security -MaxEvents 1
Write-Host "Oldest: $($oldest.TimeCreated)  Newest: $($newest.TimeCreated)"

# Check disk space for the log directory
Get-Volume | Where-Object DriveLetter | Select-Object DriveLetter, FileSystemLabel,
    @{N='FreeGB';E={[math]::Round($_.SizeRemaining / 1GB, 2)}},
    @{N='UsedGB';E={[math]::Round($_.Size / 1GB, 2)}}
```

Use [delivery calculations](../../collection/docs/18-collection-quality.md) before changing queue or storage settings. Compare a fresh marker locally and downstream before and after the burst.

## Verify

- The baseline counter set runs without errors and produces valid samples.
- Guest and host metrics are captured for the same time window.
- Collector process PIDs are verified before reading per-process counters.
- Disk latency is converted to milliseconds and compared with the actual disk.
- A Data Collector Set has an explicit stop condition and a restricted output path.
- Event log channels show expected size, retention and record counts.

## Troubleshooting

| Symptom | Check together | Control |
|---|---|---|
| High CPU | Busy process, rule evaluation, XML rendering, signature update, host contention | Repeat with the same event mix and time window |
| Low available memory | Commit, page reads, cache and private bytes | Use RAMMap for memory distribution. A large cache can be reclaimable |
| Long delivery delays | Source clock, event rate, disk latency, backlog, errors and network throughput | Compare a fresh marker locally and downstream before and after the burst |
| Slow directory sign-in | Client DNS SRV lookup, site, clock, DC CPU, authentication time and replication | Time a repeatable `Resolve-DnsName` with `Measure-Command`. Record cache state. DNS timing alone is not logon latency |
| Service appears healthy yet no logs | Service state, active subscription, oldest available source record, newest downstream record and selection | Generate one in-scope marker and compare with an intentionally excluded event |
| Guest latency high but host healthy | Storage contention from other guests, virtual disk controller type | Compare physical disk queue from the hypervisor for the same window |

## References

- [RAMMap](https://learn.microsoft.com/en-us/sysinternals/downloads/rammap) · Microsoft
- [Windows Performance Recorder](https://learn.microsoft.com/en-us/windows-hardware/test/wpt/introduction-to-wpr) · Microsoft
- [Performance counters](https://learn.microsoft.com/en-us/windows/win32/perfctrs/about-performance-counters) · Microsoft
- [Forwarding performance](https://learn.microsoft.com/en-us/troubleshoot/windows-server/admin-development/configure-eventlog-forwarding-performance) · Microsoft
- Continue with [Investigation workbook](../../labs/docs/19-investigation-workbook.md).
- [Windows course map](../../overview/docs/01-course-map.md) · [Windows logging book](../../logging/docs/README.md)