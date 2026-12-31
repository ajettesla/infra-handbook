# Windows internals implementation: drivers, kernel diagnostics, memory and tracing

**Chapter 02 · Further study 02.01 — Windows internals**

[Main lesson](internals-complete.md) · [Course map](../../overview/docs/overview-complete.md#reading-order)

**Implementation project** · disposable Windows Server/client VM · no intentionally induced kernel crash · expanded writing pass · live test pending

Read [boot and performance](internals-complete.md), especially [the ordinary file-open story](internals-complete.md#follow-an-ordinary-file-open), before this implementation project. This chapter builds on that model by investigating drivers, memory and tracing rather than repeating startup and account-access labs. The OS is a layered execution system; diagnose the layer producing evidence before changing another layer.

## 1. User mode and kernel mode

**Call path from application to hardware.**

```mermaid
flowchart TD
    subgraph U["User mode"]
        A["Application"] --> N["Win32, .NET and ntdll"]
    end
    N -->|"System call"| E["Executive managers"]
    subgraph K["Kernel mode"]
        E --> S["Kernel scheduling and synchronization"]
        E --> I["I/O manager"]
        I --> D["Driver stacks"]
        D --> H["HAL and hardware interfaces"]
    end
    H --> P["Physical or virtual hardware"]
```

User-mode process has private virtual address space, handles, primary token, one or more threads and modules. Threads may impersonate a different token temporarily. Kernel-mode code runs with elevated processor privilege and may affect whole system. The Hardware Abstraction Layer hides aspects of hardware interrupts/architecture. I/O manager translates operations into requests to driver stacks; kernel driver faults can cause a bugcheck, while most user-mode faults affect a process.

A handle is an access-checked reference to an OS object (file, process, event, registry key). A DLL is mapped into process address space; a service may run in its own process or shared service host. A driver can be loaded as a kernel service, but not every service is a driver and not every driver has a process in Task Manager. Use driverquery, Get-CimInstance Win32_SystemDriver and Device Manager for driver state, not only Get-Process.

### 1.1 Processor privilege, interrupt level and thread priority are different

The CPU privilege boundary controls which instructions and addresses code can use. Windows on x64 ordinarily uses ring 3 for user mode and ring 0 for kernel mode. Switching privilege is not the same as switching threads; a system call can execute kernel code on behalf of the same thread and return. A context switch saves one thread's execution state and restores another's.

Interrupt request level (IRQL) is a Windows kernel mechanism for controlling which interrupts and categories of work can interrupt execution on a logical processor. It is separate from a thread's scheduler priority. Raising IRQL does not make an application faster. At higher IRQL, code cannot perform operations that could block or require pageable memory. The rules are driver development contracts, not settings for an administrator to tune.

| Mechanism | Role |
|---|---|
| PASSIVE_LEVEL | Ordinary thread execution; suitable kernel APIs may wait or access pageable data |
| APC_LEVEL | Certain asynchronous procedure call processing and synchronization |
| DISPATCH_LEVEL | DPCs and dispatcher-related execution; blocking and pageable access restricted |
| Device interrupt level (DIRQL) | Hardware interrupt handling; keep the work brief |
| Scheduler priority | Chooses a runnable thread; does not grant kernel-mode privilege |

```mermaid
sequenceDiagram
    participant H as Device
    participant I as Interrupt service routine
    participant D as DPC
    participant T as Thread or worker
    H->>I: Interrupt
    I->>I: Acknowledge and save necessary state
    I->>D: Queue deferred work
    I-->>H: Return
    D->>D: Finish time-critical processing
    D->>T: Signal completion or queue passive work
    T->>T: Resume application or service work
```

An interrupt informs the processor of a hardware event; an exception originates from execution (for example a page fault). An ISR may schedule a DPC for deferred work, while a passive-level worker can handle more expensive tasks requiring a wait. Devices can use DMA (direct memory access) to transfer data without the CPU copying every byte; drivers establish authorized mappings and coordinate completion. High interrupt/DPC time can therefore make a system feel slow even without high CPU use attributed to a particular user process.

**Observe, don't modify:** compare `\Processor(_Total)\% Interrupt Time` and `\Processor(_Total)\% DPC Time` (discover localized names first), then capture a WPR trace in section 6. Neither counter identifies a particular driver by itself. Virtual machines can also be affected by scheduling and I/O on the host.

## 2. Device discovery, driver store and driver stacks

**PnP driver package and I/O stack.**

```mermaid
flowchart TD
    A["Bus enumerates device and hardware IDs"] --> B["PnP ranks applicable signed packages"]
    B --> C["DriverStore staging and INF selection"]
    C --> D["Start device and load driver stack"]
    D --> I["Application I/O request"]
    I --> M["I/O manager and IRP"]
    M --> F["Optional upper filter"]
    F --> U["Function driver"]
    U --> L["Optional lower filter and bus driver"]
    L --> H["Device"]
    H -->|"Completion"| M
```

Plug and Play (PnP) enumerates bus devices using hardware and compatible IDs. Setup chooses a ranked signed driver package matching IDs and policy. INF describes install metadata, catalog signs package, SYS/DLL contains implementation; driver store stages trusted package before binding to device. A DriverStore package's published name oem42.inf is local to machine and not necessarily actual original INF name. SetupAPI logs installation decisions. Device may exist but have no suitable installed driver, be disabled, or have a failed device start.

WDM defines driver model interfaces; KMDF supports kernel drivers with framework, UMDF supports applicable user-mode driver classes. A device stack can include bus driver, functional driver, upper/lower filters. I/O Request Packets (IRPs) carry requests down stack, completion propagates up. Interrupt service routines (ISR) handle hardware events; deferred procedure calls (DPC) defer follow-up work. High DPC/ISR time can affect responsiveness without one obvious high-CPU user app. Driver signing/code integrity and supported architecture protect kernel trust; do not disable Secure Boot, HVCI or driver signing as workaround.

### 2.1 What is actually installed?

| Object | Example or location | Meaning |
|---|---|---|
| Hardware ID | Vendor/device IDs reported by bus | Matches eligible driver packages; several devices can share it |
| Device instance ID | Unique device instance path on the host | Identifies the enumerated instance, not the package |
| INF | `oem42.inf` (published name), vendor INF (original name) | Declarative installation instructions, models, services and copied files |
| Catalog | `.cat` | Signature and hashes for package integrity |
| Driver binary | Often `%SystemRoot%\System32\drivers\name.sys` | Executable code; some drivers also use DLLs |
| Driver store | `%SystemRoot%\System32\DriverStore\FileRepository` | Staged packages; managed by Windows, not a directory to edit |
| Driver service | `HKLM\SYSTEM\CurrentControlSet\Services\<service>` | Loading/configuration information, distinct from a user-mode service |
| Driver object / device object | Kernel runtime objects | Driver entry points and devices through which requests are handled |

A package can be staged without any device using it. Binding selects an applicable INF model/driver for a specific device. Starting the device is a separate operation. Windows ranks candidates based on matching IDs and other rank factors; date and version can resolve equally ranked candidates. A new version is not automatically the best match. One package can serve multiple instances; one stack can contain multiple drivers.

```mermaid
flowchart LR
    B["Bus reports IDs"] --> M["Match INF models"]
    S["Staged packages"] --> M
    M --> R["Rank applicable candidates"]
    R --> C["Select and bind"]
    C --> L["Load service and initialize stack"]
    L --> Q{"Device started?"}
    Q -->|Yes| A["Applications can use interfaces"]
    Q -->|No| E["Problem code and diagnostic evidence"]
```

### 2.2 Driver service configuration

Some drivers load before ordinary service applications are available. Start values in the service registry key describe intended loading phase, not necessarily the time of each device's arrival.

| `Start` value | Meaning |
|---|---|
| 0 | Boot-start driver, needed in the boot loading phase |
| 1 | System-start driver, loaded during kernel initialization |
| 2 | Automatic start |
| 3 | Demand start; PnP can load drivers as devices require them |
| 4 | Disabled |

Dependencies, load-order groups, PnP enumeration, boot-specific overrides and security policy can affect the actual result; do not change these values manually. `ImagePath` names a binary location; `Type` distinguishes service types. A driver can have a service entry but not be loaded. A loaded driver may serve several devices.

```powershell
# Read-only: native service manager and CIM views
sc.exe query type= driver state= all
Get-CimInstance Win32_SystemDriver |
    Select-Object Name,DisplayName,State,StartMode,PathName
# Choose an exact driver service name from the output:
$name = Read-Host 'Driver service name'
if ($name -notmatch '^[A-Za-z0-9_.-]+$') { throw 'Choose a simple exact name' }
sc.exe qc "$name"
Get-ItemProperty -LiteralPath "HKLM:\SYSTEM\CurrentControlSet\Services\$name" |
    Select-Object Start,Type,ImagePath,Group,DependOnService
```

The spaces after `type=` and `state=` are part of the native `sc.exe` syntax. In Windows PowerShell, `sc` may resolve to an alias rather than the native utility; always use `sc.exe`. The detailed service lifecycle belongs to [Chapter 05](../../services/docs/services-complete.md), and registry types and views belong to [Chapter 07](../../registry/docs/registry-complete.md).

### 2.3 Follow an I/O request through a stack

An I/O request packet has shared request state and a stack location for each participating driver. Major function codes describe the operation. Drivers may complete the request, forward it, or return pending while asynchronous work finishes. Completion status and information travel back toward the requester. A handle's granted access, device interface and the I/O request are different objects.

| Major operation | What it represents |
|---|---|
| IRP_MJ_CREATE | Open a file/device or create a file object; not necessarily create a new file |
| IRP_MJ_READ / WRITE | Read or write data through an applicable stack |
| IRP_MJ_DEVICE_CONTROL | Device-specific control operation (IOCTL), with documented input/output contract |
| IRP_MJ_CLEANUP | Last handle referencing a file object is closed, for cleanup of handle-associated work |
| IRP_MJ_CLOSE | File object is being released when references are gone |
| IRP_MJ_PNP / POWER | Device lifecycle and power transitions |

A cached file read may be satisfied without a physical disk request; fast I/O, mapped files and cache-manager paths complicate the simplified IRP picture. See [the open-file walkthrough](internals-complete.md#follow-an-ordinary-file-open). A file-system minifilter is not the same as a device upper/lower filter. Filter Manager attaches minifilter instances at defined altitudes for filesystem operations, enabling functions such as scanning or backup.

```powershell
# Elevated, read-only
fltmc filters
fltmc instances
fltmc volumes
```

Inspect filter names, instance counts, altitudes and attached volumes. The list does not prove that any filter observed a particular file open; use authorized file/trace evidence. Do not unload filters or change altitudes to troubleshoot blindly.

## 3. Driver inventory and troubleshooting lab

Use elevated PowerShell or Command Prompt on disposable guest:

```powershell
Get-PnpDevice -PresentOnly | Select Status,Class,FriendlyName,InstanceId
Get-PnpDevice -PresentOnly | Where-Object Status -ne 'OK'
pnputil /enum-devices /connected
pnputil /enum-drivers
driverquery /v /fo table
Get-CimInstance Win32_PnPSignedDriver |
    Select DeviceName,DriverVersion,DriverProviderName,InfName,IsSigned
Get-CimInstance Win32_SystemDriver |
    Select Name,State,StartMode,PathName
Get-WinEvent -ListLog '*Kernel-PnP*','*CodeIntegrity*' -ErrorAction SilentlyContinue
```

PnPUtil /enum-drivers enumerates third-party driver packages, not every inbox driver. Switch availability varies with build; pnputil /? first. Device Manager devmgmt.msc > View by connection > device Properties > General status, Driver version/signature, Details hardware IDs/instance ID, Events. Compare device ID and INF with %windir%\inf\setupapi.dev.log:

```powershell
Get-Item "$env:windir\inf\setupapi.dev.log"
Get-Content "$env:windir\inf\setupapi.dev.log" -Tail 100
Get-WinEvent -FilterHashtable @{LogName='System';StartTime=(Get-Date).AddHours(-1)} -ErrorAction SilentlyContinue |
    Where-Object ProviderName -match 'Kernel-PnP|Service Control Manager|Disk|stor'
```

If code 28/no driver, verify exact hardware ID, OS builds/architecture and vendor signed package. Code 10/start failure may be device/driver/resource/firmware. Use a known spare nonessential virtual device, not boot disk, host adapter or sole console adapter, for optional change. Obtain approved matching package and verify signatures/catalog through vendor procedure. Record old version and usable rollback, backup VM if appropriate. Stage a specific INF:

```powershell
# Optional only, replace path with approved matching signed package.
pnputil /add-driver C:\LabDrivers\approved.inf
# Installation binds eligible matching devices, not necessarily every staged driver.
# pnputil /add-driver C:\LabDrivers\approved.inf /install
```

Do not blindly install all drivers under a directory. Staging success is not device start. Verify signed driver version, PnP status, device functionality and SetupAPI. Roll back via Device Manager > Driver > Roll Back Driver if available and compatible; otherwise reinstall approved previous package with console and validated recovery. Removing published INF can affect multiple devices; do not use /force /uninstall or delete DriverStore contents manually. On production, coordinate reboot, maintenance and vendor support.

### 3.1 Learn the diagnostic commands and their output

| Command / option | Question answered |
|---|---|
| `pnputil /?` | Which options are installed on this Windows build? |
| `pnputil /enum-devices` | Which device instances does PnP enumerate? |
| `/connected` or `/disconnected` | Restrict enumeration by connection state |
| `/instanceid "<ID>"` | Select the exact device instance |
| `/problem` (with optional code where supported) | Identify devices reporting problems |
| `/drivers` | Show matching and installed driver information for device enumeration |
| `/deviceids`, `/stack`, `/services`, `/relations`, `/properties` | On supported builds, examine IDs, stack, service associations, parent/child relations and properties |
| `pnputil /enum-drivers` | List third-party packages staged in Driver Store |
| `/files`, `/class` | List package files or filter by class on supported builds |
| `driverquery /v /fo table` | Verbose driver inventory |
| `driverquery /fo csv` | Table-shaped output for export and parsing; localized headings |
| `driverquery /si` | Signed driver information (use separately from /v) |

Run `pnputil /?` rather than assuming every Windows 10/11 option exists on a given Windows Server release. Some newer options require particular releases. The verbs `/add-driver`, `/delete-driver`, `/disable-device`, `/restart-device` and `/scan-devices` can change device state and are not inventory commands. Export a specific package only with approval and adequate storage using `pnputil /export-driver oem42.inf C:\LabDrivers\Export` (use the actual published INF and create the export directory first). An export is not a full machine backup.

### 3.2 Correlate one device across PnP, CIM and SetupAPI

Read-only, select an ordinary lab device from the first output rather than assuming names match your machine:

```powershell
Get-PnpDevice -PresentOnly |
    Select-Object Status,Class,FriendlyName,InstanceId
$id = Read-Host 'Paste exact device instance ID'
$device = @(Get-PnpDevice -InstanceId $id -ErrorAction Stop)
if ($device.Count -ne 1 -or $device[0].InstanceId -ne $id) {
    throw 'Select one exact device'
}
$device | Format-List Status,Class,FriendlyName,InstanceId

$keys = @('DEVPKEY_Device_HardwareIds',
          'DEVPKEY_Device_DriverInfPath',
          'DEVPKEY_Device_Service',
          'DEVPKEY_Device_ProblemCode')
foreach ($key in $keys) {
    Get-PnpDeviceProperty -InstanceId $id -KeyName $key -ErrorAction Continue |
        Select-Object KeyName,Type,Data
}
Get-CimInstance Win32_PnPSignedDriver |
    Where-Object DeviceID -eq $id |
    Select-Object DeviceName,InfName,DriverVersion,DriverProviderName,IsSigned
# Use the /drivers option only if listed by pnputil /?
pnputil /enum-devices /instanceid "$id" /drivers
Select-String -LiteralPath "$env:windir\inf\setupapi.dev.log" `
    -SimpleMatch $id -Context 4,8
```

The SetupAPI log is a history of installation operations, not a continuously updated device health monitor. Examine the install section start/end, selected INF, matching/rank information, catalog/signing decisions and error/warning lines. The same instance ID can occur in several historical sections. An absent entry might reflect retention or a different install history. Package signature, device binding and successful load are three different checks. A standalone `Get-AuthenticodeSignature` result on a binary does not by itself verify a catalog-signed package.

| Device Manager problem code | First interpretation |
|---|---|
| 0 / no problem reported | No reported configuration problem; functionality still needs a test |
| 10 | Device cannot start; inspect driver, dependencies and hardware |
| 22 | Device disabled |
| 28 | Drivers not installed |
| 43 | Windows stopped device because it reported a problem |

Compare time with System and CodeIntegrity records, using provider names and messages rather than bare event IDs. Do not assume disabled means malicious, or a signed package means fault-free.

**Checkpoint:** explain why `pnputil /enum-drivers`, `Get-PnpDevice`, `Win32_SystemDriver` and `fltmc filters` return different lists. No configuration change is required for this correlation lab. More on tools: [Chapter 16](../../tools/docs/system-and-performance.md).

## 4. Virtual memory: the distinctions

**Virtual page residency and backing.**

```mermaid
flowchart TD
    A["Process virtual address space"] --> B{"Valid accessible mapping?"}
    B -->|No| C["Invalid access or reserved-only range"]
    B -->|Yes| D{"Page currently resident?"}
    D -->|Yes| E["Read or write physical memory"]
    D -->|No| F["Page fault handled by memory manager"]
    F --> G{"Does resolution require disk I/O?"}
    G -->|No| H["Soft fault, no disk read"]
    G -->|Yes| I["Hard fault from backing storage"]
    H --> E
    I --> E
```

| Measure | Meaning |
|---|---|
| Virtual address space | Range process can address, not actual RAM |
| Reserved memory | Address range reserved, not necessarily committed |
| Committed memory | Backing is promised by system (RAM/pagefile capacity) |
| Commit charge/limit | Total committed demand vs system commitment capacity |
| Working set | Pages currently resident for process, includes potentially shared pages |
| Private bytes | Process private committed virtual memory, not necessarily resident |
| Available memory | Memory usable without expensive reclaim, includes standby/free components |
| Standby list | Cached pages reclaimable for new use |
| Paged pool | Kernel allocations that can be paged when appropriate |
| Nonpaged pool | Kernel allocations must remain resident |
| Page fault | Referenced page not currently accessible in working set; not necessarily disk I/O |

A hard page fault needs data from disk-backed storage (pagefile or mapped file), soft fault can be resolved without disk read. Large file cache or working set alone is not a leak. Pagefile provides commitment and crash dump support subject to settings; disabling it to "improve RAM" can cause commit failures and impair diagnostics. Large virtual reservation doesn't imply physical allocation. Handle count growth, private bytes growth, nonpaged pool growth and I/O time tell different stories.

### 4.1 How the CPU translates an address

A virtual address is the number an instruction uses. The memory management unit (MMU) translates it through page tables maintained by the OS. A virtual page number selects a mapping; low-order bits identify the offset within a page. On a typical system with 4 KiB base pages, the offset occupies 12 bits. Larger pages exist; use the system page size rather than hard-coding it.

```mermaid
flowchart LR
    V["Virtual address"] --> N["Virtual page number"]
    V --> O["Offset within page"]
    N --> T{"TLB cached translation?"}
    T -->|Hit| P["Physical page frame + access permissions"]
    T -->|Miss| W["Walk page tables"]
    W --> Q{"Valid and permitted?"}
    Q -->|Yes| P
    Q -->|No| F["Exception / page fault"]
    F --> M["Memory manager resolves or rejects"]
    P --> A["Combine frame and offset"]
    O --> A
    A --> R["Physical memory access"]
```

The translation lookaside buffer (TLB) caches translations. A page-table entry contains mapping and protection state, with software-managed states for nonresident pages. A page-frame number (PFN) identifies a physical page frame in OS memory accounting. Two processes can refer to the same virtual address number yet map it to different physical frames; conversely, shared DLL or mapped-file pages can refer to the same underlying physical data in more than one process. In a VM, guest physical addresses also require host-side translation.

If a mapping is absent, the processor faults; Windows may resolve a valid demand-zero page, retrieve cached or disk-backed contents, handle copy-on-write, or reject an invalid/protected address. A valid mapping still has permissions. DEP restricts execution of nonexecutable pages; ASLR varies layout positions to make fixed address assumptions unreliable. These are not substitutes for the access checks introduced in the main lesson.

### 4.2 Reserve, commit, map, touch and release

| State or operation | What changes |
|---|---|
| Free | Virtual address range available to allocate |
| Reserve | Claims a virtual address range for later use; not accessible as allocated data |
| Commit private memory | Provides committed backing capacity; pages need not be resident yet |
| Touch | A valid read/write accesses a page; the first access may cause a demand-zero fault |
| Map section | Maps file/image/pagefile-backed data into a process; accounting depends on backing |
| Copy-on-write | A write to an applicable shared copy-on-write mapping produces a private copy |
| Decommit | Releases committed private pages but can retain reservation |
| Release | Releases the entire reserved allocation; addresses may later be reused |

A process uses different kinds of region: its image and DLLs, stacks, heaps, mapped files and other private allocations. A stack can reserve a range and commit more as it grows. A heap allocator can retain memory from which objects have been freed. Private committed bytes, mapped image bytes and working set therefore do not measure the same thing. Do not add every process's working set and call the sum total RAM use: shared pages would be counted several times.

```mermaid
flowchart LR
    F["Free range"] -->|"Reserve"| R["Reserved"]
    R -->|"Commit"| C["Committed, not necessarily resident"]
    C -->|"Access"| W["Resident pages"]
    W -->|"Working set trimming"| B["Nonresident or cached backing"]
    B -->|"Fault and resolve"| W
    C -->|"Decommit"| R
    W -->|"Decommit"| R
    B -->|"Decommit"| R
    R -->|"Release reservation"| F
```

### 4.3 System-wide page accounting

The memory manager keeps track of physical pages. In a simplified view, active/valid pages are in use, standby pages preserve cached data and can be reclaimed, modified pages generally need appropriate backing writes before reuse, free pages are available and zeroed pages are cleared for safe allocation. Memory compression on supported configurations can retain compressed contents in RAM rather than always reading/writing the pagefile. Exact counters and lists differ by build.

Paged pool and nonpaged pool serve kernel allocations. Nonpaged allocations must stay resident; their growth can reduce physical memory for everything else. File cache growth or a large standby list can be healthy and reclaimable. Look for sustained demand, falling available memory, increasing commit or increasing latency—not just a large "used" number.

### 4.4 What the pagefile does, and how to inspect it

Private committed allocations require commitment capacity. The commit limit generally reflects eligible RAM plus pagefile capacity minus overhead; it is not the same as installed RAM, nor the sum of all virtual address ranges. The pagefile can hold evicted modified private pages and support configured dump collection. Some mapped-file faults instead read the original file. A disabled or undersized pagefile can create commitment failures even with apparently spare physical RAM under particular workloads.

```powershell
Get-CimInstance Win32_ComputerSystem |
    Select-Object AutomaticManagedPagefile
Get-CimInstance Win32_PageFileUsage |
    Select-Object Name,AllocatedBaseSize,CurrentUsage,PeakUsage
Get-CimInstance Win32_PageFileSetting |
    Select-Object Name,InitialSize,MaximumSize
```

The usage and setting sizes use MB as documented for these CIM properties. Settings can be empty when no explicit pagefile settings exist. Check system commit and physical-memory counters separately. Do not change pagefiles in this project; plan sizing for peak measured commit and the required dump type rather than applying a fixed RAM multiplier.

| Performance counter | Meaning |
|---|---|
| `Memory\Available MBytes` | Available physical memory |
| `Memory\Committed Bytes` / `Commit Limit` | Demand versus system commitment capacity |
| `Memory\% Committed Bytes In Use` | Ratio of committed bytes to limit |
| `Memory\Page Faults/sec` | Soft plus hard faults; alone does not prove storage pressure |
| `Memory\Page Reads/sec` | Read operations used to resolve hard faults |
| `Memory\Pages Input/sec` | Pages read to resolve hard faults; multiple pages per I/O are possible |
| `Paging File(*)\% Usage` | Usage of pagefiles by instance; not I/O latency |
| `Process(*)\Private Bytes` | Private committed bytes by process |
| `Process(*)\Working Set` | Resident pages by process |
| `Memory\Pool Paged Bytes` / `Pool Nonpaged Bytes` | Paged and nonpaged pool usage |

Use `Get-Counter -ListSet Memory` and `Get-Counter -ListSet Process` to discover exactly installed names (localized). Counter instances can share display names; correlate process instances using ID Process, not name alone. For collection, sampling and interpretation see [main performance lesson](internals-complete.md#22-get-counter-options-counter-paths-and-data-objects).

## 5. Safe memory experiment

Use a fresh nonadmin PowerShell process on lab VM with ample free memory. Record baseline and start process ID; allocate at most 32 MiB and touch one byte per page to encourage presence. Do not repeatedly allocate to exhaustion. In separate console inspect system memory and process stats; localized counter names vary.

```powershell
Get-CimInstance Win32_OperatingSystem | Select TotalVisibleMemorySize,FreePhysicalMemory,TotalVirtualMemorySize,FreeVirtualMemory
Get-Process -Id $PID | Select Id,WorkingSet64,PrivateMemorySize64,VirtualMemorySize64,Handles,CPU
Get-Counter -ListSet Memory | Select -ExpandProperty Paths
Get-Counter '\Memory\Available MBytes','\Memory\Committed Bytes','\Memory\Commit Limit' -SampleInterval 1 -MaxSamples 5
```

In first new console:

```powershell
$before = Get-Process -Id $PID
$before | Select Id,WorkingSet64,PrivateMemorySize64,VirtualMemorySize64
$buffer = [byte[]]::new(32MB)
for ($i=0; $i -lt $buffer.Length; $i+=[Environment]::SystemPageSize) { $buffer[$i] = 1 }
Get-Process -Id $PID | Select Id,WorkingSet64,PrivateMemorySize64,VirtualMemorySize64
Read-Host 'Observe process working set and commit in second console, then Enter'
$buffer = $null
[GC]::Collect()
[GC]::WaitForPendingFinalizers()
Get-Process -Id $PID | Select Id,WorkingSet64,PrivateMemorySize64,VirtualMemorySize64
```

Garbage collection may keep managed heap committed and OS working set may not immediately shrink. Exiting this dedicated process is the definitive release of its private allocations. This proves accounting changes, not memory leak algorithm. Use Task Manager Details memory columns, Resource Monitor resmon.exe > Memory (commit, working set, hard faults/sec), Performance Monitor perfmon.exe with trend collection. VMMap shows process regions; RAMMap shows system physical memory usage; PoolMon (WDK tools) groups kernel pool tags. Obtain approved Microsoft Sysinternals/WDK tools and inspect licenses. Do not use RAMMap empty lists as routine tuning; it changes cache behavior and may hurt performance. For a suspected leak collect baseline and repeated samples under comparable workload, correlate private bytes/handle/pool tags and validate after appropriate app/driver fix.

```powershell
Get-Counter '\Memory\Pool Paged Bytes','\Memory\Pool Nonpaged Bytes','\Memory\Pages Input/sec' -SampleInterval 2 -MaxSamples 5
Get-Process | Sort-Object PrivateMemorySize64 -Descending |
    Select-Object -First 10 Name,Id,PrivateMemorySize64,WorkingSet64,Handles
```

Counters vary by language; Get-Counter -ListSet * enumerates exact names. Pages Input/sec is not a pure pagefile count. Compare trends, not arbitrary single thresholds.

### 5.1 Optional experiment: distinguish reservation from commitment

The managed-array test above includes .NET allocator behavior. This second test calls the Windows native memory API to distinguish reserve from commit inside **your own fresh local PowerShell process**. It allocates a bounded 8 MiB address range, commits 4 MiB, touches pages using the actual page size, and frees it in a finally block. It does not open other processes, execute allocated data or change system settings. On a restricted machine where dynamic compilation is blocked, use the preceding managed-array lab instead; do not bypass policy.

```powershell
Add-Type -TypeDefinition @'
using System;
using System.Runtime.InteropServices;
public static class HBMemoryNative {
    [DllImport("kernel32.dll", SetLastError = true)]
    public static extern IntPtr VirtualAlloc(IntPtr address, UIntPtr size,
                                             uint allocationType, uint protect);
    [DllImport("kernel32.dll", SetLastError = true)]
    [return: MarshalAs(UnmanagedType.Bool)]
    public static extern bool VirtualFree(IntPtr address, UIntPtr size,
                                          uint freeType);
}
'@
function Show-LabMemory([string]$Stage) {
    $p = Get-Process -Id $PID
    [pscustomobject]@{
        Stage = $Stage
        Id = $p.Id
        VirtualMiB = [math]::Round($p.VirtualMemorySize64 / 1MB, 2)
        PrivateMiB = [math]::Round($p.PrivateMemorySize64 / 1MB, 2)
        WorkingSetMiB = [math]::Round($p.WorkingSet64 / 1MB, 2)
    }
}
$region = [IntPtr]::Zero
try {
    Show-LabMemory 'Before'
    # MEM_RESERVE (0x2000), PAGE_READWRITE (0x04)
    $region = [HBMemoryNative]::VirtualAlloc(
        [IntPtr]::Zero, [UIntPtr]::new([uint64](8MB)), 0x2000, 0x04)
    if ($region -eq [IntPtr]::Zero) { throw 'Reservation failed' }
    Show-LabMemory 'Reserved 8 MiB'
    # MEM_COMMIT (0x1000), PAGE_READWRITE (0x04)
    $committed = [HBMemoryNative]::VirtualAlloc(
        $region, [UIntPtr]::new([uint64](4MB)), 0x1000, 0x04)
    if ($committed -eq [IntPtr]::Zero) { throw 'Commit failed' }
    Show-LabMemory 'Committed 4 MiB'
    for ($offset = 0; $offset -lt 4MB; $offset += [Environment]::SystemPageSize) {
        [Runtime.InteropServices.Marshal]::WriteByte($region, $offset, [byte]1)
    }
    Show-LabMemory 'Touched committed pages'
    Read-Host 'Observe your own process in VMMap or Task Manager; Enter to release'
}
finally {
    if ($region -ne [IntPtr]::Zero) {
        # MEM_RELEASE (0x8000) requires original reservation base, size zero.
        if (-not [HBMemoryNative]::VirtualFree($region, [UIntPtr]::Zero, 0x8000)) {
            Write-Warning 'Release failed; exit this dedicated lab shell'
        }
    }
}
Show-LabMemory 'After release'
```

Expected trend, not exact output: virtual range grows after reserve; private commitment rises after commit; touching pages tends to increase working set. Shell/runtime activity, caching, measurement timing and other memory activity can change all three numbers. Releasing the reservation removes the lab allocation. Close the dedicated shell when finished.

### 5.2 Select a tool for each memory question

| Tool | View or action | Interpretation |
|---|---|---|
| Task Manager | Details, select columns for commit size and working set | Quick per-process snapshot |
| Resource Monitor | Memory tab, Commit/Working Set/Shareable/Private/Hard Faults/sec | Compare process residency and recent faults |
| Performance Monitor | Counter instances and samples | Determine whether demand and pressure persist |
| VMMap | Select own lab PID; inspect type, size, committed and working set of regions | Distinguish private data, heaps, stacks, images and mapped files |
| RAMMap | Use Counts and Processes tabs; refresh under comparable workload | System physical-page use and lists, not just per-process allocations |
| PoolMon (WDK) | Read-only pool-tag accounting; consult installed help | Track pool tags and paged/nonpaged bytes; tags can be shared and are not proof of a culprit |

A leaking application may show growing private bytes after repeated identical work. A handle leak may show rising handle count while working set is stable. A driver-related leak may primarily grow nonpaged or paged pool. A cache can grow and later be reclaimed. Collect baseline, repeat comparable work and observe after idle/recovery; record timestamps and actual values. Do not clear system cache, empty working sets, force paging or induce resource exhaustion.

## 6. ETW, WPR and WPA trace project

### 6.1 The producer, controller and consumer relationship

Event Tracing for Windows (ETW) is a framework for collecting diagnostic events from user-mode and kernel-mode providers. A provider emits events when enabled for the relevant session and event selection. A controller starts/stops sessions and configures providers. Consumers read live events or saved traces. A provider may use a manifest with event IDs and fields, classic/WPP tracing, or TraceLogging with self-describing metadata. A provider GUID identifies the provider; an event ID alone does not identify events across providers. Level and keywords help select event classes, subject to each provider's implementation.

```mermaid
flowchart TD
    C["Controller: WPR / logman / ETW API"] -->|"Configure providers, level, keywords"| S["ETW session"]
    P["Application provider"] --> S
    K["Kernel provider"] --> S
    S --> B["Session buffers"]
    B -->|"Real-time delivery"| R["Live ETW consumer"]
    B -->|"Write trace"| F["ETL file"]
    F --> W["WPA analysis"]
    P -.->|"Separately configured event channels"| E["Windows Event Log service"]
    E --> V["EVTX channel files"]
```

The diagram shows separate configured delivery paths, not an assertion that every provider logs to both. Windows Event Log can use ETW infrastructure, but enabling a WPR profile does not necessarily create any corresponding Event Viewer entries. Read [Chapter 17 Logging](../../logging/docs/logging.md) for channels, audit policy, EVTX and event XML; read [Chapter 18 Collection](../../collection/docs/collection-complete.md) for remote collection.

| Data | Structure | Appropriate tool |
|---|---|---|
| ETL | ETW event records, timestamps, provider/event data and optional stacks | WPA, approved trace consumers |
| EVTX | Event Log channel records, event XML and rendering metadata | Event Viewer, Get-WinEvent, wevtutil |
| BLG | Performance counter samples and instance names | PerfMon, Import-Counter, relog |
| SetupAPI text | Install operation history | Get-Content, Select-String |

Events are buffered to limit overhead. When buffers cannot keep up, events can be lost. Clock basis, system load, provider selection, enabled stack collection and sampling frequency affect what appears. An absent event does not prove an operation never happened. A trace can contain file paths, identifiers and sensitive event data; scope to a disposable lab and keep evidence private.

### 6.2 Discover profiles and running sessions

```powershell
Get-Command wpr.exe -ErrorAction Stop
wpr -help
wpr -profiles
wpr -status
logman query providers
logman query -ets
```

`wpr -profiles` lists WPR recording presets present on this build. `wpr -status` reports recording state; explicitly inspect it rather than assuming an error means no session. `logman query providers` enumerates registered providers; `logman query -ets` lists live ETW sessions, including sessions unrelated to WPR. Do not stop or reconfigure any system or third-party session. WPA is part of the Windows Performance Toolkit (Windows ADK); WPR may already exist on the host. Use approved compatible versions.

| WPR command | Meaning |
|---|---|
| `wpr -profiles` | Discover available built-in profiles |
| `wpr -status` | Inspect current recording |
| `wpr -start <profile>` | Start an available profile with its configured default mode (commonly memory) |
| `wpr -start <profile> -filemode` | Record to disk rather than circular memory; only use with a bounded duration and capacity plan |
| `wpr -stop <path.etl>` | Finish recording and merge/save the trace |
| `wpr -cancel` | Discard current recording; only if your own session needs cancellation |

A memory-mode trace can overwrite older buffered events: it is suited to a short collection, not a promise of unlimited history. File mode increases disk use. Read the installed WPR help for profile variants, custom profiles and logging modes; provider and stack selection determine overhead.

### 6.3 Short recording with a controlled workload

Use elevated PowerShell on an approved disposable VM, with ample disk and an available `GeneralProfile` or `GeneralProfile.light` as listed by WPR. Before executing the script, run the discovery commands and verify that no other operator's WPR recording is active. If unsure, stop here without changing it.

```powershell
$recordingProfile = Read-Host 'Enter a listed general WPR profile'
if ($recordingProfile -notin @('GeneralProfile','GeneralProfile.light')) {
    throw 'Use a listed general profile for this lab'
}
$folder = Join-Path $env:TEMP ('HB-Trace-' + [guid]::NewGuid())
New-Item -ItemType Directory -Path $folder -ErrorAction Stop | Out-Null
$work = Join-Path $folder 'work.bin'
$etl = Join-Path $folder 'baseline.etl'
$started = $false
$stopped = $false
try {
    & wpr.exe -start $recordingProfile
    if ($LASTEXITCODE -ne 0) { throw 'WPR start failed; inspect current status' }
    $started = $true
    $start = Get-Date
    # A single local file write/read, no service or device changes.
    [IO.File]::WriteAllBytes($work, [byte[]]::new(1MB))
    Get-FileHash -LiteralPath $work -Algorithm SHA256
    Start-Sleep -Seconds 5
    $end = Get-Date
    & wpr.exe -stop $etl
    if ($LASTEXITCODE -ne 0) { throw 'WPR stop failed; inspect status' }
    $stopped = $true
    [pscustomobject]@{ PID=$PID; Start=$start; End=$end; Trace=$etl }
    Get-Item -LiteralPath $etl -ErrorAction Stop |
        Select-Object FullName,Length,LastWriteTime
}
finally {
    if ($started -and -not $stopped) {
        Write-Warning 'Inspect wpr -status; cancel only your own active recording'
    }
    if (Test-Path -LiteralPath $work) { Remove-Item -LiteralPath $work }
}
wpr -status
```

If stop fails, manually inspect WPR status and cancel **only your own** still-running recording if necessary. If start failed, do not cancel an existing session. Retain the trace in the dedicated directory if approved; do not confuse a file's existence with complete capture. The expected result is a trace with the workload interval and applicable process/CPU/file or disk activity; cache hits may mean no physical disk read.

### 6.4 Analyze the trace as a timeline

1. Open the ETL in WPA; inspect trace/system information, duration and available graphs. If the expected graph is absent, verify recording profile and provider selection.
2. Add Processes/System Activity and CPU Usage (Sampled). Select the recorded time interval and locate the exact process/PID. Group by process, thread, module and stack if captured.
3. Compare sample-based CPU execution with CPU Usage (Precise), when available. Precise uses context-switch information and helps inspect wait/runnable periods; sampled CPU estimates execution distribution. A count of samples is not an exact duration for every request.
4. Add Disk Usage and File I/O graphs if captured. Group by process, path/operation, disk and duration. A file operation may be cached, so File I/O and physical Disk Usage need not match one-to-one.
5. For system latency, inspect DPC/ISR graphs, module/function and duration; check whether activity coincides with the symptom. Use trusted matching symbols, and distinguish unresolved stacks from proven causes.
6. Record one hypothesis, relevant interval, process/thread or driver, counter/trace evidence, and an independent follow-up test. Inspect lost-event/trace statistics where available.

**Proves:** an enabled trace path captured some activity from the test interval. **Does not prove:** every operation was recorded, audit policy generated a Security event, or the named driver caused the problem. **Undo:** stop/cancel your own trace, delete only the created workload, retain or delete the ETL according to policy. No logging/audit policy changes are required.

## 7. Crash dumps and WinDbg (analysis only)

Bugcheck occurs when kernel cannot safely continue. Kernel dump types include small, kernel, automatic, active and complete depending on build/settings; dumps vary in data captured and backing requirements. User-mode dumps of a single process are different. Inspect system recovery configuration:

```powershell
Get-CimInstance Win32_OSRecoveryConfiguration | Format-List *
Get-Item "$env:windir\MEMORY.DMP" -ErrorAction SilentlyContinue
Get-ChildItem "$env:windir\Minidump" -ErrorAction SilentlyContinue
Get-WinEvent -FilterHashtable @{LogName='System';Id=1001} -MaxEvents 10 -ErrorAction SilentlyContinue |
    Select TimeCreated,ProviderName,Message
```

Event 1001 is used by multiple providers; verify provider and message. Event 41 Kernel-Power means prior shutdown wasn't clean, not proof defective PSU. System Properties > Advanced > Startup and Recovery controls dump settings; verify free disk, pagefile and type per documented support before altering. For this lab use an approved existing benign dump or an organization-authorized sanitized training dump; do not deliberately bugcheck computer. Treat full dumps as highly sensitive—they may contain secrets, application data and identifiers. Store secure, do not upload publicly.

Open dump in WinDbg File > Open dump file. Use trusted symbol source, store cache in approved folder, if offline use matching symbols. Debugger commands:

```text
.symfix
.reload
!analyze -v
.bugcheck
kv
lm
!thread
```

Some commands need kernel dump and data absent from small dumps. !analyze -v suggests a hypothesis, not proof a named driver is root cause. Compare stop code parameters, stack, module version/timestamp, hardware evidence and reproduction. For user-mode crash use .ecxr and stack when available; command semantics depend on dump type. Driver Verifier stresses drivers, can cause boot loops/bugcheck and is not a normal production diagnostic. Only a separate dedicated vendor-guided test with recovery console and backup, targeted drivers, verified disable plan; not enabled in this project.

### 7.1 Kernel stop versus application fault

```mermaid
flowchart TD
    X["Execution fault"] --> B{"Which boundary failed?"}
    B -->|User-mode exception| U["Application exception handling / termination"]
    U --> W["Windows Error Reporting, optional process dump"]
    B -->|Fatal kernel condition| K["Bugcheck: stop code and parameters"]
    K --> D{"Dump configuration and backing available?"}
    D -->|Yes| F["Crash dump written and recovered"]
    D -->|No| N["Dump missing or incomplete"]
    F --> A["WinDbg, symbols, stack and independent evidence"]
    W --> A
    N --> E["Use event, host and hardware evidence"]
```

An application can handle many exceptions; an unhandled exception can terminate a process without crashing Windows. A fatal kernel inconsistency can trigger a bugcheck. The stop code and parameters classify the condition, and the capture mechanism attempts to preserve data for offline diagnosis; it may fail if storage, dump configuration or backing capacity is insufficient. On subsequent startup a dump may be recovered to the configured file path.

| Dump type | What it is useful for | Limitation |
|---|---|---|
| Small | Stop code, limited stack/driver and crash context | Often insufficient for broader memory or other-thread analysis |
| Kernel | Kernel-mode memory and related state | Generally excludes ordinary user-mode pages |
| Automatic | Kernel dump content with automatic pagefile sizing policy | Still depends on supported configuration, backing and free disk |
| Active | Active memory selected for relevant crash analysis | Availability/data selection varies by OS |
| Complete | Physical system memory capture as supported/configured | High capacity and privacy impact |
| User-mode process dump | Application exception or hang analysis | Not a kernel bugcheck dump |

### 7.2 Read recovery and dump policy without changing it

```powershell
Get-CimInstance Win32_OSRecoveryConfiguration |
    Select-Object AutoReboot,DebugInfoType,DebugFilePath,MiniDumpDirectory,
                  OverwriteExistingDebugFile,WriteDebugInfo,WriteToSystemLog
Get-ItemProperty -LiteralPath 'HKLM:\SYSTEM\CurrentControlSet\Control\CrashControl' |
    Select-Object CrashDumpEnabled,DumpFile,MinidumpDir,DedicatedDumpFile,
                  FilterPages,AutoReboot,Overwrite
$wer = 'HKLM:\SOFTWARE\Microsoft\Windows\Windows Error Reporting\LocalDumps'
if (Test-Path -LiteralPath $wer) {
    Get-ItemProperty -LiteralPath $wer |
        Select-Object DumpFolder,DumpCount,DumpType
    Get-ChildItem -LiteralPath $wer | Select-Object PSChildName
}
```

Common `CrashDumpEnabled` values: 0 none, 1 complete (active dump also uses additional filtering configuration), 2 kernel, 3 small, 7 automatic. Do not edit based solely on these numbers. Confirm the corresponding System Properties dialog and Microsoft requirements for the exact OS. Dedicated dump-file and pagefile capacity, disk availability and recovery behavior matter. WER LocalDumps is separate policy for user-mode crash collection, with optional executable-specific subkeys. An absent LocalDumps key does not prove Windows has never reported an application failure. Application Error and Windows Error Reporting providers may supply application crash evidence; match provider, time and executable rather than assuming all event 1000/1001 records have one meaning.

### 7.3 WinDbg command grammar and workflow

Use only an existing approved dump. First record its file size, timestamp, source and hash with `Get-FileHash -Algorithm SHA256 -LiteralPath "<approved dump path>"`. The hash identifies those bytes, not the root cause or authenticity of the original source. In WinDbg, open the approved dump and load matching symbols. Symbols map addresses to function/module names and available types; wrong or absent symbols reduce confidence. Use an approved symbol cache/server or local matching symbols if offline. Avoid sharing the dump or symbol-server access details.

| WinDbg command | What you learn |
|---|---|
| `.sympath` | Current symbol search path |
| `.symfix` | Set a Microsoft symbol server path with default cache, subject to network policy |
| `.reload /f` | Force symbol loading; may require approved network/cache |
| `vertarget` | Target OS/build information (where available) |
| `!analyze -v` | Detailed analysis suggestion and available crash context |
| `.bugcheck` | Stop code and parameters (kernel dumps) |
| `k` / `kv` | Stack trace / stack with additional frame information |
| `lm` / `lmvm modulename` | Loaded modules / one module details |
| `!thread` | Current kernel thread details where captured |
| `!process 0 0` | Basic kernel process list where available |
| `.ecxr` | Set exception context in an applicable user-mode dump |

Do not execute arbitrary debugger scripts or inspect credential-bearing memory. Some commands are meaningful only in particular dump types. The `!analyze -v` "probably caused by" module may be the component that detected corruption, not the one that created it. For example, the documented DRIVER_POWER_STATE_FAILURE stop code (0x9F) can indicate a failed power transition; interpret its parameters using the official bugcheck documentation and compare device stack, power events, driver version and repeated evidence. A single stop code cannot prove a hardware defect.

### 7.4 Driver Verifier is not an ordinary inspection tool

Verifier changes driver execution checks and can deliberately bugcheck systems to reveal violations. Do not enable it in this lab. Read-only inventory commands (elevated if required) are `verifier /querysettings` and `verifier /query`; consult local help for support. A separate approved vendor-guided lab would need a known test target, backup, console and verified recovery. No kernel crash is induced in this book.

## 8. Trouble-to-evidence map

| Symptom | Start with | Deeper |
|---|---|---|
| Peripheral absent | PnP IDs/status, SetupAPI | driver match, bus, firmware, code integrity |
| Driver load fails | System/CodeIntegrity logs, signature | driver stack/vendor compatibility |
| App unresponsive | Task Manager, wait chain, process counters | WPR/WPA, approved process dump |
| High system latency | CPU/DPC, disk latency | ETW timeline and driver stacks |
| Memory low | Available + commit + process private bytes | VMMap, RAMMap, pool tags |
| Bugcheck | Dump metadata, event provider | symbol-matched analysis and repeated evidence |

### 8.1 Put the diagnostic chain together

A lab VM has become slow after adding a virtual device. Do not immediately remove a driver or increase RAM.

1. Confirm whether only one app or the whole OS is affected; record build, VM/host conditions, timestamps and baseline process counters.
2. Inspect PnP status, the selected INF and the driver service state. Compare SetupAPI install time with the symptom. Temporal order is a clue, not proof.
3. Compare available RAM, system commit, process private bytes, nonpaged pool, CPU DPC/ISR time and disk latency. If the main difference is high DPC/ISR time without rising commitment, investigate latency before assuming a memory leak.
4. Record one short authorized trace with a relevant profile. Correlate driver/module execution and the slow interval, accounting for missing stacks and lost trace events.
5. If an approved existing crash dump is available, classify it and inspect matching symbols and context. Compare independent findings; do not deliberately produce a bugcheck.
6. Only after evidence and change approval, evaluate a supported vendor update/rollback in a disposable VM. Repeat the same workload and compare the same measurements, verify device function, and document the restored state.

### 8.2 Evidence worksheet

| Record | What to write down |
|---|---|
| Identity | OS/build, architecture, VM type, driver instance ID and INF |
| Baseline | Time window, process PID/start time, memory/counter values, device state |
| Experiment | Exact command/profile, test duration, observed output, exit code |
| Correlation | Matching time window, device/service/module or process/thread |
| Limits | Missing counters, unsupported flags, absent symbols or trace loss |
| Restoration | Released allocation, trace ended, lab files cleaned, device state checked |

If a command returns no results, first verify permissions, installed build, provider/instance selection and time scope. Record actual observations instead of treating expected results as observed.

Cleanup: close memory test process, preserve approved ETL and notes, remove only lab trace files if permitted; roll back optional driver via supported tools and verify device. Do not alter dump policy, system caches or driver verification automatically.

**Acceptance:** inventory identifies exact driver, bounded allocation observed and released, short ETL captured and correlated with workload, optional existing dump classified. Live test pending.

## References and next lesson

- [PnPUtil syntax](https://learn.microsoft.com/en-us/windows-hardware/drivers/devtest/pnputil-command-syntax) · [WPR introduction](https://learn.microsoft.com/en-us/windows-hardware/test/wpt/introduction-to-wpr) · [WinDbg kernel dump analysis](https://learn.microsoft.com/en-us/windows-hardware/drivers/debugger/analyzing-a-kernel-mode-dump-file-with-windbg).

- [Windows I/O model](https://learn.microsoft.com/en-us/windows-hardware/drivers/kernel/overview-of-the-windows-i-o-model)
- [Servicing an interrupt](https://learn.microsoft.com/en-us/windows-hardware/drivers/wdf/servicing-an-interrupt)
- [Virtual address spaces](https://learn.microsoft.com/en-us/windows-hardware/drivers/gettingstarted/virtual-address-spaces)
- [VirtualAlloc](https://learn.microsoft.com/en-us/windows/win32/api/memoryapi/nf-memoryapi-virtualalloc) · [VirtualFree](https://learn.microsoft.com/en-us/windows/win32/api/memoryapi/nf-memoryapi-virtualfree)
- [Pagefile sizing](https://learn.microsoft.com/en-us/troubleshoot/windows-client/performance/how-to-determine-the-appropriate-page-file-size-for-64-bit-versions-of-windows)
- [VMMap](https://learn.microsoft.com/en-us/sysinternals/downloads/vmmap)
- [About ETW](https://learn.microsoft.com/en-us/windows/win32/etw/about-event-tracing)
- [WPR command-line options](https://learn.microsoft.com/en-us/windows-hardware/test/wpt/wpr-command-line-options)
- [Kernel-mode dump types](https://learn.microsoft.com/en-us/windows-hardware/drivers/debugger/varieties-of-kernel-mode-dump-files)

[← Main lesson](internals-complete.md) · [Chapter 02 guide](../../02-internals/README.md) · [Next: 03 PowerShell](../../03-powershell/README.md)

For hands-on measurement, see [16.05 RAMMap and VMMap](../../tools/docs/resource-memory.md), [16.11 device diagnostics](../../tools/docs/system-device-diagnostics.md) and [16.12 crash analysis](../../tools/docs/crash-dump-debugging.md).
