# Resource Monitor, RAMMap and VMMap: memory, disk and live resource usage

**Chapter 16 · Further study 16.05 — Diagnostic tools**

[Main lesson](system-and-performance.md) · [Course map](../../overview/docs/overview-complete.md#reading-order) · [← Previous](process-and-handles.md) · [Next →](performance-counters.md)

> Draft · isolated Windows VM · read [memory and drivers](../../internals/docs/kernel-drivers-memory.md). Work with a lab process, never sensitive process memory. Live test pending.

## 1. Memory accounting model

```mermaid
flowchart TD
    P["Process virtual address space"] --> R["Reserved ranges"]
    P --> C["Committed ranges"]
    C --> W["Resident working set"]
    C --> O["Nonresident pages backed by file / pagefile or other memory management"]
    W --> M["Physical RAM pages"]
    K["Kernel, drivers and page tables"] --> M
    F["Filesystem cache"] --> M
    M --> S["In use / modified / standby / free accounting"]
    S --> T["Task Manager and RAMMap"]
    C --> V["VMMap per-process region map"]
```

Virtual size includes reserved address space; committed private memory consumes commit charge, which represents a promise of backing storage, not necessarily RAM in use. System commit charge/limit depends on RAM and configured pagefiles (not a simple sum in every build). A working set is resident pages for a process and can include shared DLL pages; summing working sets double-counts shared pages. Private working set and private bytes answer different questions. Nonpaged pool must remain resident; paged pool can be pageable. Pagefile percent usage alone is not pressure.

| Metric | Unit / meaning |
|---|---|
| Committed x/y | total commit charge versus commit limit |
| Available memory | reclaimable/free physical memory |
| Standby | cached pages available for reuse |
| Modified | pages requiring appropriate writeback before reuse |
| Hard faults/sec | nonresident data must be retrieved, often from file or pagefile |
| Page faults/sec | soft as well as hard faults; not necessarily disk access |
| Private Bytes | process private committed memory |
| Working Set | physical resident process pages (incl shareable) |
| Paged / nonpaged pool | kernel allocations; not all attributable to user process |

Linux free / proc meminfo roughly overlaps Task Manager and system counters; RAMMap gives deeper physical-page attribution, VMMap per-process virtual allocations. Do not flush cache/empty standby lists merely because RAM is in use.

## 2. Resource Monitor by tab

Launch resmon.exe → Overview, check only your lab PID to narrow displayed panes. Uncheck to restore global view.

| Tab / pane | Fields | How to interpret |
|---|---|---|
| CPU → Processes | CPU, Average CPU, Threads, Status | sampled normalized CPU; compare wait/threads and host trend |
| CPU → Services | service, PID, average CPU | attribution may be difficult with shared process |
| CPU → Handles / Modules | named handles, DLL path | current state; search exact lab file, not historical |
| Memory | Commit, Working Set, Shareable, Private, Hard Faults/sec | compare resident versus commit and availability |
| Disk → Processes | Read/Write/Total B/sec | sample rate, not file size |
| Disk → Disk Activity | File, PID, I/O rate, Response Time (ms) | slow requests may involve cache, storage, network or filter |
| Disk → Storage | logical volume, active time, queue | map to physical disk/LUN; VM host may be limiting |
| Network → Activity | local process, remote address, byte rates | snapshots, not payload or long-term history |
| Network → TCP Connections | local/remote endpoint, latency/loss where available | TCP only; not app response time |
| Network → Listening Ports | address, protocol, PID, firewall display | listener is not proof of remote reachability |

Averages depend on tool window, cache and sampling. A fast cached read may not appear on physical disk activity. Use Procmon for access operations, and disk counters or WPR for actual I/O timing. Do not confuse disk queue with bytes/sec. Disk active time may be high with low throughput when servicing many small random requests.

## 3. RAMMap and VMMap

Use signed Microsoft Sysinternals binaries. RAMMap (elevated where required) shows physical RAM usage by category: Use Counts (including process private, mapped file, pools, page tables, driver locked), Processes (working sets), Priority Summary (standby priority), Physical Pages/Ranges, File Summary and File Details. Refresh deliberately; these views are snapshots. Saving a RAMMap snapshot may disclose file paths; keep restricted.

VMMap attaches to an approved process and classifies reserved, committed and resident regions as image, mapped file, heap, stack, private data and others. Choose the exact PID, not a sensitive system process. Select row to view region details; refresh after controlled allocation, Save native snapshot if authorized. VMMap does not establish ownership of all kernel allocations or prove confidentiality of a dump.

## 4. Bounded experiment

First capture baseline:
```powershell
Get-Process -Id $PID | Select Id,StartTime,WorkingSet64,PrivateMemorySize64,VirtualMemorySize64
Get-CimInstance Win32_OperatingSystem | Select TotalVisibleMemorySize,FreePhysicalMemory,TotalVirtualMemorySize,FreeVirtualMemory
Get-Counter -ListSet Memory | Select -ExpandProperty Paths
```

CIM fields above are typically KiB; verify provider units. In separate authorized shell on VM with free headroom, allocate and touch only 32 MiB then release; keep time for Resource Monitor and VMMap. Managed runtimes may retain committed heaps, so immediate return to baseline is not guaranteed.
```powershell
Write-Host "Lab PID $PID"
$buf = New-Object byte[] (32MB)
for ($i=0; $i -lt $buf.Length; $i+=4096) { $buf[$i] = 1 }
Get-Process -Id $PID | Select Id,WorkingSet64,PrivateMemorySize64
Start-Sleep -Seconds 20
$buf = $null
```

Observe before/during/after in VMMap, Resource Monitor, Task Manager and RAMMap. Close only that shell afterward. Compare private bytes and resident pages, then system available memory. Do not create artificial memory pressure on a shared server or disable pagefile. The experiment illustrates allocations but is not a leak test; a leak is sustained unreleased growth under repeated equivalent workload. Use a longer baseline, handle/thread counts, per-process memory and kernel pool counters.

## 5. Disk, memory and host/guest troubleshooting

```powershell
Get-PhysicalDisk | Select FriendlyName,HealthStatus,OperationalStatus,Size
Get-Volume | Select DriveLetter,FileSystem,Size,SizeRemaining
Get-Counter -ListSet 'PhysicalDisk','Memory','Process' | Select CounterSetName
Get-Counter -Counter '\Memory\Available MBytes','\Memory\Committed Bytes','\Memory\Commit Limit','\PhysicalDisk(_Total)\Avg. Disk sec/Transfer' -SampleInterval 2 -MaxSamples 5
```

English names only; use local counter paths. Disk seconds × 1000 = milliseconds. In Hyper-V/KVM, guest device is virtual; measure hypervisor physical storage and CPU separately. A guest sees vCPU and virtual disk, not the entire physical scheduling picture. See [15 Hyper-V](../../server-roles/docs/hyper-v.md).

| Symptom | Evidence to obtain before changing settings |
|---|---|
| Slow with apparently free RAM | CPU, physical/disk latency, network and application waits |
| Commit near limit | process private trends, pools, pagefile configuration, workload |
| Available low and hard faults high | actual paging, latency and pressure together |
| Standby high | cache may be healthy, compare available |
| Kernel pool growth | pool counters and authorized kernel diagnostics, [internals](../../internals/docs/kernel-drivers-memory.md) |
| Disk response slow for one process | per-file operations, storage device and host timeline |
| Network high but app slow | endpoint and packet timing, not just rate |

References: [RAMMap](https://learn.microsoft.com/en-us/sysinternals/downloads/rammap) · [VMMap](https://learn.microsoft.com/en-us/sysinternals/downloads/vmmap) · [Windows performance troubleshooting](https://learn.microsoft.com/en-us/troubleshoot/windows-server/performance/troubleshoot-performance-problems-in-windows).
