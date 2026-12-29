# Windows Internals: Boot, Processes and Performance

**Chapter 02 — Windows internals**

[← 01 Installation and Windows basics](../../basics/docs/01-server-basics.md) · [Course map](../../overview/docs/overview-complete.md#reading-order) · [03 PowerShell →](../../powershell/docs/powershell-complete.md)

**Further study:** [Drivers, kernel diagnostics and memory](kernel-drivers-memory.md). See the course map for prerequisites; complete the main path first if these labs require later chapters.

> **Status:** expanded writing pass · live Windows test pending · **Applies to:** Windows Server 2022 and Windows 11

This chapter builds the Windows internals foundation, from boot through process life cycle to performance monitoring. Follow the journey from power-on to a running service, then trace an ordinary file open and process lifetime before measuring performance.

## 0. The operating system beneath services and authentication

An operating system manages CPU execution, memory, devices, files, users, security and communication. Windows separates privileged kernel code from ordinary user-mode programs. Even an elevated administrator application remains a user-mode process; it requests kernel operations through documented interfaces.

**User-mode and kernel-mode responsibilities.**

```mermaid
flowchart TD
    subgraph U["User mode"]
        A["Application, PowerShell, service or LSASS"]
        A --> B["Win32 APIs, RPC and system libraries"]
    end
    B -->|"System call for kernel work"| K["Kernel executive"]
    subgraph M["Kernel mode"]
        K --> S["Scheduler and memory manager"]
        K --> O["Object manager and security reference monitor"]
        K --> I["I/O manager"]
        I --> F["File system, network and device drivers"]
    end
    F --> H["Hardware or virtual devices"]
```

| Component | Responsibility |
|---|---|
| Kernel and scheduler | Schedule threads for CPU time, coordinate execution and interrupts |
| Memory manager | Virtual addresses, physical pages, mapping, paging and committed memory |
| Object manager | Represents OS objects (processes, files, events) and manages handles |
| Security reference monitor | Enforces relevant access checks in kernel; LSA manages user-mode security and login policy |
| I/O manager and drivers | Route read/write operations to file systems, devices and network drivers |
| Service Control Manager | User-mode service registration, control and status; not a kernel scheduler |
| LSASS | Hosts local security authority functions; not a directory database on every workstation |

A **process** is a running program with its own address space, handles and primary access token. A **thread** is an execution path inside a process; it may temporarily use an impersonation token [identity used on behalf of another caller]. A **handle** is a reference to an OS object with specified access rights. A PID identifies the running instance, not the executable forever.

When PowerShell reads a file, an API requests a file handle using the current effective security context. Windows checks requested rights against the file's security descriptor [metadata with the owner, access rules and audit/system rules], then routes approved I/O through the file system and storage stack. A network share adds SMB and a remote server access check. The program does not write directly to disk hardware.

### 0.1 Windows NT architecture: which component owns each decision?

The word kernel is used in two ways: the privileged operating-system side in general, and the narrower scheduler/interrupt/synchronization component inside the Windows kernel image. The Windows Executive contains managers providing higher-level OS services. In current Windows these components work together in kernel mode; diagrams with separate boxes represent responsibilities, not independent services that must each have a PID.

| Component | Main responsibility | What the administrator can inspect |
|---|---|---|
| Executive object manager | Named objects, references, handle lifetime and access rights | Process Explorer / Handle, process handle count |
| Process and thread management | Create/terminate processes and threads, manage execution resources | Task Manager, Process Explorer, CIM |
| Security reference monitor | Kernel authorization and related auditing decisions | Access tokens, ACLs, Security events when auditing applies |
| Memory manager | Virtual address translation, commit, working sets and physical page management | VMMap, RAMMap, memory counters |
| I/O manager | Route requests to devices/filesystems, manage I/O completion | Procmon, device and file I/O ETW |
| Cache manager | Shared system file caching coordinated with filesystem and memory manager | File I/O and cache counters |
| Configuration manager | Registry hive/key/value management | Registry APIs and Registry-related diagnostics |
| PnP and power managers | Device lifecycle, power and system transition coordination | Device Manager, PnPUtil, powercfg |
| Kernel and HAL | Thread dispatch, low-level exceptions, interrupts and hardware abstraction | CPU and DPC/ISR traces, approved kernel dumps |

A Windows service is not a synonym for any executive manager. Services.exe is the Service Control Manager (SCM), in user mode. It manages service configurations, starts and communicates with service processes, and participates in driver-service management. LSASS is a user-mode security authority process; its existence does not mean every access check is made by LSASS. The kernel performs applicable access checks using already established security context. See [05 Services architecture](../../services/docs/services-complete.md#1-service-architecture) and [04 Accounts](../../accounts/docs/accounts-complete.md).

### 0.2 What really happens during a system call?

Consider Get-Content reading a local file. PowerShell uses its provider and .NET or native Windows libraries. A Win32 API such as CreateFileW opens the file; internal user-mode libraries can call a native service interface in ntdll.dll. When kernel work is required, the processor uses its controlled system-call entry mechanism. The kernel receives arguments, checks the caller's mode and permissions, and dispatches the operation. The exact implementation and system-call numbering vary by build and architecture; direct syscall numbers are not stable application interfaces. Many Win32 API calls complete their work in user mode without entering the kernel at all.

```mermaid
sequenceDiagram
    participant A as PowerShell or application
    participant B as Win32 and user libraries
    participant N as Native system service interface
    participant K as Kernel and executive
    participant D as Filesystem or device stack
    A->>B: Request file open
    B->>N: Prepare native request
    N->>K: Controlled processor mode transition
    K->>K: Validate request and check access
    K->>D: Dispatch file open if applicable
    D-->>K: Result
    K-->>N: Status and returned handle if successful
    N-->>B: Translate result to supported API contract
    B-->>A: File object or reported error
```

A mode switch is not automatically a thread context switch. A context switch changes which thread runs on a logical CPU; one thread can enter kernel mode and return without being replaced. A blocking system call can put the requesting thread into a wait and allow another thread to run. Hardware interrupts and CPU exceptions are other paths into the kernel, not application system calls. On a virtual machine the hypervisor can mediate device or processor operations; that is another boundary, not the same as NT user/kernel mode.

| Term | Meaning | Example |
|---|---|---|
| API | Supported programming interface | Win32 ReadFile |
| System call | Controlled request to the kernel | Native file I/O service |
| RPC [remote procedure call] | Interface to request a service in another process or machine | SCM management request |
| DLL | Shared library mapped into a process | kernel32.dll |
| Exception | Exceptional processor/runtime condition | A page fault or invalid memory access |
| Interrupt | Hardware or software notification to processor | Device completion notification |

A .NET exception reported by PowerShell might wrap a Win32 error or originate purely in the runtime. Do not assume every exception is an OS crash. Kernel details are deliberately separated from stable user APIs; use documented cmdlets and APIs, not hard-coded internal structure offsets.

### 0.3 Where execution and configuration live

On Windows, `%SystemRoot%\System32\ntoskrnl.exe` is the kernel image (normally loaded at boot); user-mode libraries and tools also reside in System32. The filename or disk path alone does not prove which instance is executing. A process has an image mapping and address space. A driver can have a corresponding SYS file and service configuration, but its runtime state is not necessarily represented by a separate user-mode PID.

Configuration commonly comes from Registry hives and files. The SYSTEM hive contains machine boot and service configuration; `HKLM\SYSTEM\CurrentControlSet` is the active control set view. Read it with supported tools, not direct binary hive writes. User-mode applications can read configuration, call services, or access files and devices according to their access context. Startup order is not determined by filename order in System32. For paths and WOW64 views read [01 Basics](../../basics/docs/01-server-basics.md) and [07 Registry](../../registry/docs/registry-complete.md).

### Memory and CPU interpretation

- Working set: memory pages currently resident in RAM for the process; shared pages can appear in more than one process's working set.
- Private bytes: committed private virtual memory, not necessarily currently resident in RAM.
- Commit: memory commitments supported by RAM or paging files; compare system commit charge with commit limit.
- Page fault: memory page lookup requiring resolution; many are resolved without disk access. Hard faults require retrieval from storage, which may be a mapped file or pagefile.
- CPU usage: time spent executing threads over a sampling interval. A thread waiting for I/O may be slow with little CPU usage.

```powershell
Get-Process -Id $PID | Select-Object Id,ProcessName,Handles,CPU,WorkingSet64,PrivateMemorySize64
(Get-Process -Id $PID).Threads | Select-Object -First 5 Id,ThreadState
Get-CimInstance Win32_OperatingSystem | Select-Object TotalVisibleMemorySize,FreePhysicalMemory
Get-CimInstance Win32_Service | Where-Object ProcessId -eq $PID
Get-Counter '\Memory\Committed Bytes','\Memory\Commit Limit','\Processor(_Total)\% Processor Time' -SampleInterval 2 -MaxSamples 3
```

Performance counter paths are localized on non-English installations; browse available sets with `Get-Counter -ListSet *`. CPU in Get-Process is accumulated processor seconds, not the same measure as sampled percentage. The last CIM service query can legitimately return nothing: the PowerShell process is not necessarily a registered service.

### From operation to log

An operation is not automatically an event. A provider [component publishing diagnostic data] emits an event when its instrumentation and settings permit it. ETW (Event Tracing for Windows) provides event infrastructure; event logs store selected provider events in configured channels. Security auditing also requires relevant policy and sometimes an object's SACL. See [Windows logging](../../logging/docs/logging.md). Correlate PID plus host, process start time and event time; PIDs can be reused.

## 1. From Power-On to the First Desktop

**Modern UEFI Windows boot path.**

```mermaid
flowchart TD
    F["UEFI firmware and boot entry"] --> B["Windows Boot Manager and BCD"]
    B --> L["Windows OS loader"]
    L --> K["Kernel, HAL and boot drivers"]
    K --> S["Session Manager"]
    S --> W["Wininit and system processes"]
    W --> M["Service Control Manager and LSA"]
    S --> G["Interactive session and Winlogon"]
    G --> A["Authentication"]
    A --> D["User shell or desktop"]
```

### 1.1 From firmware to kernel initialization

Windows startup is a series of ownership changes. The boot manager is not the kernel; the kernel is not the interactive desktop.

| Phase | What is executed or read | Failure evidence |
|---|---|---|
| Power-on / POST | Physical or virtual firmware initializes hardware and chooses a boot device | No Windows event may exist yet; inspect VM console/firmware |
| EFI boot selection | UEFI reads boot entry and EFI System Partition (ESP); Windows Boot Manager ordinarily at `\EFI\Microsoft\Boot\bootmgfw.efi` | Firmware boot menu, verified GPT/ESP layout |
| BCD selection | Boot Manager reads Boot Configuration Data and chooses loader or recovery entry | BCD store and observed boot error |
| OS loader | `winload.efi` loads required kernel, SYSTEM hive and boot-start components for normal UEFI boot | Loader error, boot disk/controller, recovery evidence |
| Kernel initialization | NT kernel, executive and HAL initialize memory, processors, I/O, security and remaining boot-start drivers | Bugcheck or boot diagnostics if available; system may not have initialized logging |
| Session initialization | `smss.exe` initializes Windows sessions and launches required user-mode initialization processes | System events, startup trace if available |
| System session | `wininit.exe` initiates system-session services, including SCM and LSASS; configured services start based on dependencies/triggers | SCM status/logs, service-specific logs |
| Interactive logon | Session-specific Winlogon and credential provider UI; LSASS/authentication package validates credentials; user token/profile initialized | Logon audit, profile and policy logs |
| User workload | User shell and applications start in user's session, subject to policy/configuration; Explorer is not required for Server Core workload health | Process/session view, user profile/shell/app evidence |

Legacy BIOS/MBR uses different boot paths (`bootmgr` and `winload.exe` for conventional BIOS startup). Resume from hibernation uses a resume path, and Windows Recovery Environment (WinRE) is a distinct boot environment. Do not conflate a warm restart, sleep/resume, Fast Startup and a cold boot. The disk layout and boot environment are created in [01.01 Deployment](../../basics/docs/windows-deployment.md).

```mermaid
flowchart TD
    A["Power on: firmware / POST"] --> B{"Boot entry and system partition found?"}
    B -->|No| E["Firmware / disk layout diagnosis"]
    B -->|Yes| C["Boot Manager reads BCD"]
    C --> D{"Normal Windows or recovery?"}
    D -->|Recovery| R["WinRE: distinct environment"]
    D -->|Normal| L["winload: kernel and boot components"]
    L --> K["Kernel initialization: executive / drivers"]
    K --> S["Session Manager"]
    S --> W["System session: Wininit, SCM, LSASS"]
    S --> I["Interactive session: Winlogon"]
    I --> P["Authentication, profile, user shell"]
    W --> V["Service workload can run without desktop"]
```

### 1.2 Four boot protection controls, not one switch

| Protection | What it does | What it does not establish |
|---|---|---|
| Secure Boot | Firmware and boot-chain signature trust checks | All running software is approved |
| Trusted Boot | Windows verifies startup components as it starts | No runtime compromise is possible |
| ELAM | Early launch anti-malware evaluates other boot-start drivers according to policy | Every subsequent driver/service is harmless |
| Measured Boot | Records boot measurements in TPM-linked evidence for evaluation | Merely measuring means blocking an unwanted component |

A TPM also supports protected key operations and BitLocker scenarios. BitLocker recovery is not a Windows password reset. Changing UEFI firmware, Secure Boot, TPM or boot settings can affect key release. The lab is read-only: do not change security policy, disable signing or clear TPM. Obtain recovery information only through the approved owner process when authorized, not by exporting secrets into the course notes.

### Goal

Locate a startup problem and connect a running service to its process, CPU, memory and disk activity. Build a startup timeline and separate a planned restart from an unexpected power loss.

### Record the OS and initial boot state

A Server Core guest can run a healthy directory service with no Explorer desktop. Its boot, service session and interactive logon are separate milestones. For the [initial installation](../../basics/docs/01-server-basics.md), record edition, installation type, build, activation and installed features independently. Use Windows 11 Pro for domain labs and Server 2022 for roles. Treat Windows 10, Server 2016/2019 and newer builds as compatibility cases. Check servicing status and installed capabilities before copying policy or expecting a channel.

```powershell
Get-ComputerInfo -Property WindowsProductName,WindowsInstallationType,OsBuildNumber
Get-CimInstance Win32_OperatingSystem | Select-Object Caption,Version,LastBootUpTime
cscript.exe //Nologo "$env:windir\system32\slmgr.vbs" /xpr
Get-ChildItem Env: | Where-Object Name -in 'SystemRoot','COMPUTERNAME','USERDOMAIN','PROCESSOR_ARCHITECTURE'
Get-WindowsFeature | Where-Object Installed
```

Use the last command on Server with ServerManager. Use `Get-WindowsOptionalFeature -Online` in an elevated client shell. A process inherits a copy of environment variables at launch. Compare the current shell with a fresh one after a change. Avoid exporting all environment variables because they may contain credentials.

### 1.3 Read BCD as a data store

BCD stores objects and elements describing boot applications and their properties. `bcdedit.exe` is a command-line editor/reader for the selected store; `bcdboot.exe` creates or repairs boot-environment files from an installed Windows directory. `reagentc.exe` controls recovery configuration. They do different work.

Use elevated PowerShell on the disposable installed OS:

```powershell
bcdedit.exe /?
bcdedit.exe /enum "{bootmgr}"
bcdedit.exe /enum "{current}"
bcdedit.exe /enum all /v
reagentc.exe /info
```

Quote braces when using PowerShell. The `{bootmgr}` object describes Windows Boot Manager; `{current}` usually identifies the loader entry for the currently running Windows; `{default}` identifies the configured default, which need not be current. `/v` displays identifiers in full form instead of friendly aliases. The current system store is selected by default; `/store path` explicitly opens another verified store, such as the offline file in the lab ESP.

Illustrative output, not from a live machine:

```text
Windows Boot Loader
-------------------
identifier              {current}
device                  partition=C:
path                    \Windows\system32\winload.efi
osdevice                partition=C:
systemroot              \Windows
```

`device` and `osdevice` indicate where loader and OS components are resolved; in recovery the mounted drive letters may differ from normal Windows. `path` identifies the boot application, not the desktop executable. An object existing in BCD does not prove all files and the backing disk are healthy. An encrypted volume may not be readable until unlocked through an authorized recovery process.

| BCD operation | Meaning and boundary |
|---|---|
| `/enum [type or ID]` | Read objects |
| `/enum firmware` | Inspect firmware-related entries when supported |
| `/v` | Full identifiers |
| `/store path` | Target a particular BCD store |
| `/export path` | Backup system BCD store to a protected path; not a full OS backup |
| `/import path` | Restore/replace system BCD; write, not routine |
| `/set` / `/deletevalue` / `/delete` | Change/remove data; can make startup fail |
| `/create` / `/copy` | Create/copy an entry; no guarantee it can boot |

Do not experiment with boot rewrites on the working guest. Use the new blank deployment target in [01.01](../../basics/docs/windows-deployment.md). If troubleshooting an offline disk, use recovery and known backups; first verify partition type, expected boot files and disk identity. Never apply legacy BIOS boot-repair steps to UEFI simply because the firmware reports a boot error.

### 1.4 Startup and restart evidence by source

```powershell
Get-CimInstance -ClassName Win32_OperatingSystem |
    Select-Object LastBootUpTime, Caption, BuildNumber
Get-WinEvent -ListLog '*Diagnostics-Performance*','*Kernel-Boot*','*CodeIntegrity*' -ErrorAction SilentlyContinue |
    Select-Object LogName, IsEnabled, RecordCount
Get-WinEvent -FilterHashtable @{LogName='System'; StartTime=(Get-Date).AddDays(-1)} -MaxEvents 500 |
    Where-Object ProviderName -in 'Microsoft-Windows-Kernel-Boot','Microsoft-Windows-Kernel-General','Service Control Manager' |
    Select-Object -First 25 TimeCreated,ProviderName,Id,Message
```

The last query is deliberately limited to 500 recent System records before filtering; it is a quick inspection, not a complete time-range export. Use native filter-hashtable provider/time filtering for targeted work. A Diagnostics-Performance Operational channel (where installed/enabled) can expose boot and shutdown timing including boot duration; event schema and availability vary by client/server/build. Inspect its actual XML before interpreting fields. An event log start time indicates a logging milestone, not the instant power reached the machine. Hypervisor event times, firmware observations, loader message, Windows boot time and first login can describe different clocks/stages. Compare time first.

### Localize a Boot Problem

| Stage | Mechanism and evidence | Next safe check |
|---|---|---|
| **Firmware** | BIOS starts legacy boot code. UEFI selects an EFI application. Secure Boot validates trusted boot components | Check VM firmware, boot disk order and `msinfo32.exe`. `Confirm-SecureBootUEFI` requires suitable firmware and elevation |
| **Boot manager** | Windows Boot Manager reads BCD [boot configuration data] and selects a loader. On UEFI this is normally winload.efi for a normal start | Read `bcdedit.exe /enum "{current}"`. A missing disk controller driver can make the system volume unavailable |
| **Loader and kernel** | Loader brings in the kernel and initial drivers. Trusted Boot verifies successive startup components. ELAM [early launch antimalware] evaluates boot drivers. Measured Boot records measurements using the TPM [trusted platform module] for later checking | Review `Get-Tpm` and boot/CodeIntegrity evidence. Record recovery key custody before considering firmware changes |
| **Services** | Session Manager starts system sessions. Service Control Manager evaluates service types, triggers and dependencies | Compare System 7000, 7001, 7009, 7031 and application logs. A timeout is a symptom |
| **User** | A credential provider gathers input, LSASS checks identity, a profile loads and the interactive shell starts | Compare Security 4624 with User Profile Service and GroupPolicy logs. A successful logon can precede a broken desktop |

Secure Boot checks trusted startup signatures. Trusted Boot continues validation inside Windows. ELAM [early-launch antimalware] classifies early drivers. Measured Boot records measurements in the TPM [protected hardware or virtual security component] so another system can evaluate the startup state. Recording a measurement and blocking an untrusted component are separate actions. BitLocker can depend on those measurements. Before planned firmware changes, confirm the recovery key is available outside the VM.

#### Read-Only Lab

Open `msinfo32` and record BIOS Mode, Secure Boot State and installed memory. In an administrator console compare `Get-Tpm`, `Get-Disk` and `reagentc /info`. The last command checks Windows Recovery Environment registration. If a normal boot fails, use Startup Repair from recovery first, review recent updates and drivers, and confirm volume letters inside recovery. Safe Mode loads fewer drivers and services. A successful Safe Mode start narrows the cause without identifying a particular driver. Avoid changing BCD on the only working copy.

### 1.5 Sessions and what happens before a user logs in

Session 0 is isolated for services in modern Windows. Interactive local or RDP logons use other session IDs. The initial Session Manager creates session infrastructure (including CSRSS, the client/server runtime subsystem) and starts session-specific processes; some temporary startup instances exit. Wininit initializes system-session processes, while Winlogon manages interactive logon and secure desktop workflows. Credential providers gather sign-in information; LSASS and associated authentication packages perform authentication according to the account type and configuration. A domain controller can participate in a domain logon, but the workstation uses its own local token/session for resource access. Read [AD](../../active-directory/docs/active-directory-complete.md) and [authentication](../../authentication/docs/authentication-complete.md) for the exact protocol flows.

```mermaid
flowchart TD
    S["Session manager"] --> Z["Session 0: system services"]
    Z --> W["Wininit"]
    W --> SCM["SCM: services.exe"]
    W --> LSA["LSASS"]
    S --> I["Interactive session"]
    I --> WL["Winlogon / credential UI"]
    WL --> LSA
    LSA --> WL
    WL --> U["User profile and initial user processes"]
    U --> E["Desktop shell or alternate shell"]
```

The arrows show responsibility/communication, not a literal immutable parent-process tree. On current builds process families, startup conditions and protected details vary. A session ID is not a SID, a logon ID, a PID or a network connection ID. A user may have multiple sessions; one service can operate with no interactive user.

```powershell
query session
Get-Process -Id $PID | Select-Object Id,SessionId,StartTime,ProcessName
Get-CimInstance Win32_Process |
    Where-Object Name -in 'smss.exe','wininit.exe','services.exe','lsass.exe','winlogon.exe','explorer.exe' |
    Select-Object Name,ProcessId,ParentProcessId,SessionId,CreationDate
```

`query session` displays current session information on supported systems; local help and permissions determine available data. For RDP, do not terminate sessions or change server policy in this read-only lab. Missing Explorer on Server Core is expected. Do not terminate critical system processes to test the diagram.

### Follow an Ordinary File Open

A process supplies a virtual address space, executable image, handles [references to open objects] and a security token. Its threads execute instructions. An application calls a Windows API, often through a DLL [shared library]. A system call crosses into kernel mode. Windows Executive managers implement functions such as object naming, security, memory and I/O. The kernel schedules threads. The HAL [hardware abstraction layer] separates machine-specific details. Filesystem, filter and device drivers take part in an I/O request.

An allowed open returns a handle with a granted access mask [the permitted operations]. The effective process or thread token supplies SIDs [security identifiers] and privileges; the file's security descriptor supplies its owner and DACL [discretionary access control list, the ordered permission rules]; the SACL [system access control list] contains audit and other system rules. A later write uses the handle's granted rights. Changing the DACL generally does not revoke rights on an already-open handle. A new open is checked against the current permissions; operation-specific security checks and other restrictions may still apply. Read [the accounts permission check](../../accounts/docs/accounts-complete.md#6-security-descriptors-acls-and-access-checks) for the exact ACE [access control entry] order and token behavior.

```mermaid
flowchart LR
    A["Application asks to open file"] --> B["Token + requested rights"]
    D["File security descriptor"] --> C{"Access check"}
    B --> C
    C -->|Granted| H["Handle with granted rights"]
    C -->|Denied| X["Access denied"]
    H --> I["Read or write within handle rights"]
    D --> N["DACL later changes"]
    N --> R["New open uses current DACL"]
```
A handle number can be reused. Compare host, process lifetime, logon ID, object and time across 4656, 4663 and 4658. A DLL loaded into the process shares that process's context. It has no separate PID simply because it is a distinct file.

Virtual address space may be backed by files, RAM or paging storage. Working set measures pages currently resident. Commit measures promised backing for committed memory. A page fault can be satisfied without disk access. Compare available memory, committed bytes, page reads and disk time before attributing slow response to the page file.

### 1.6 Objects, handles, access and lifetime

Windows has objects representing processes, threads, files, events, mutexes, sections, registry keys and other resources. The object manager maintains lifetime through references; handle tables associate process-local handle values with objects and granted access. Some object types support names in a managed namespace. A handle is not a pointer to a file's bytes; an integer value is not a global object identity.

| Concept | Description |
|---|---|
| Object reference | Internal reference used by OS components to keep a resource alive |
| Handle | Value in caller's handle table associated with an object/access |
| Requested access | Operations a caller asks to perform when opening |
| Granted access | Rights recorded for a successful handle |
| Share mode | Which additional read/write/delete opens are allowed concurrently, distinct from DACL |
| Handle inheritance | Eligible handles passed to a new child only under the creation rules |
| Close | Releases the caller's handle reference; underlying object may still live while referenced |

A file open can fail because of security permissions, incompatible share modes, missing path, application policy, filesystem or device errors. `Access denied` and `sharing violation` are different failure classes. Permissions control *who* can request access. Sharing controls compatible simultaneous opens. Closing one handle does not necessarily terminate the object or invalidate other handles.

**Lab: open one private file and observe sharing.** Use a newly created temporary directory and a normal PowerShell session. Do not change an ACL or open another user's files.

```powershell
$lab = Join-Path $env:TEMP ('HBHandle-' + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $lab | Out-Null
$file = Join-Path $lab 'message.txt'
Set-Content -LiteralPath $file -Value 'Handbook file handle'
$stream = [System.IO.File]::Open(
    $file, [IO.FileMode]::Open, [IO.FileAccess]::Read, [IO.FileShare]::Read
)
try {
    $stream | Select-Object CanRead,CanWrite,Length,Position
    $stream.ReadByte()
    # The existing read handle permits other readers, not an incompatible writer.
    try {
        $writer = [IO.File]::Open($file,[IO.FileMode]::Open,
            [IO.FileAccess]::Write,[IO.FileShare]::ReadWrite)
        $writer.Dispose()
        Write-Warning 'Unexpected write-open success; inspect actual result'
    } catch {
        $_.Exception.Message
    }
} finally {
    $stream.Dispose()
}
Set-Content -LiteralPath $file -Value 'After closing the read handle'
Get-Content -LiteralPath $file
Remove-Item -LiteralPath $file
Remove-Item -LiteralPath $lab
```

Expected: CanRead true and CanWrite false; a new incompatible writer generally observes a sharing error while the first handle is open; after disposal the same user's new write succeeds. The test demonstrates handle permissions and compatible sharing, not a DACL modification or kernel vulnerability. If a second open fails for a different reason, record the actual exception/inner exception instead of treating all failures as sharing violations. To observe the live handle, pause before disposal and search the unique lab filename in Resource Monitor CPU → Associated Handles or approved Process Explorer; verify the PID first. Never use Handle's close-handle function on another process: doing so can corrupt application state.

### 1.7 File I/O: cached, direct, synchronous and asynchronous

After opening, a read or write is a separate request. The I/O manager, filesystem and optional filters cooperate; the cache manager and memory manager can serve cached data without new device I/O. When storage is needed, requests go through filesystem/volume/storage drivers to a device or virtual controller. Completion propagates back. A network path adds the redirector/SMB and remote server filesystem; see [08 Storage](../../storage/docs/storage-complete.md) and [09 Networking](../../networking/docs/networking.md).

```mermaid
flowchart TD
    A["Application file handle"] --> B["Read / write request"]
    B --> C["I/O manager, file object and filesystem"]
    C --> F["Filesystem filters if applicable"]
    F --> D{"Cache can satisfy request?"}
    D -->|Yes| M["RAM / cached pages"]
    D -->|No| V["Volume and storage stack"]
    V --> H["Physical or virtual disk"]
    M --> R["Return data or completion"]
    H --> R
```

| I/O behavior | Meaning |
|---|---|
| Synchronous | Calling thread waits for operation completion before return |
| Asynchronous/overlapped | Caller can continue and receive result later through supported completion mechanism |
| Buffered or cached | OS/driver memory can satisfy or absorb work |
| Non-cached | Specific supported file open flags request avoidance of normal file data caching; alignment requirements can apply |
| Write-through/flush | Request stronger propagation of writes through supported layers, not unconditional physical survival of every sudden power loss |
| Memory-mapped file | Virtual page access is connected to file-backed section; page faults and cache/flush behavior matter |

Not every I/O request becomes a physical disk operation, and not every driver operation is initiated by a specific user process. File read bytes, process I/O counters and storage throughput represent different scopes. The kernel project explains IRPs and completion in greater depth. Procmon observes supported file, Registry and process/thread operations with results; it is not a physical disk analyzer.

### Recognize the Process Family

| Process | Normal job and useful distinction |
|---|---|
| **System, smss.exe** | Kernel work and Session Manager. Some startup parents exit early |
| **csrss.exe, wininit.exe** | Windows subsystem work in sessions, then system-session initialization by wininit |
| **winlogon.exe, LogonUI.exe** | Interactive session and credential UI. Multiple interactive sessions can produce multiple instances |
| **lsass.exe, services.exe** | Local security and authentication, and service control. Use supported security logs and service queries |
| **svchost.exe, taskhostw.exe** | Host groups of services or task components. Identify hosted workload before attributing behavior |
| **explorer.exe, dwm.exe** | User shell and desktop composition. Check session owner |
| **spoolsv.exe, WmiPrvSE.exe** | Printing and WMI provider hosting. Check print queue or WMI Activity |
| **dllhost.exe, conhost.exe, RuntimeBroker.exe** | COM component host, console host and app permission broker. Check parent and session |
| **MsMpEng.exe** | Defender Antivirus engine where active. Protected process details can be inaccessible |

```powershell
Get-CimInstance Win32_Process |
    Where-Object Name -in 'explorer.exe','svchost.exe','WmiPrvSE.exe','powershell.exe' |
    Select-Object Name,ProcessId,ParentProcessId,SessionId,CreationDate,ExecutablePath
tasklist.exe /svc
Get-Process -Id $PID | Select-Object Id,Handles,WorkingSet64,PrivateMemorySize64
[Environment]::Is64BitOperatingSystem
[Environment]::Is64BitProcess
```

Find your own shell. Compare its start time to the supposed parent's. A newer parent with the same number indicates reuse. Use Security 4688 or Sysmon 1 for historical relationships. Check path, signature and account together. Missing path access or a familiar name cannot establish trust. WOW64 [the compatibility layer for 32-bit programs on 64-bit Windows] affects file and [Registry views](../../registry/docs/registry-complete.md).

### 1.8 How a process and its first thread are created

The PE (Portable Executable) format describes Windows executable images, including headers, sections, entry point, import information and architecture. A DLL can be mapped by multiple processes; pages of the image can be shared while writable per-process state remains distinct. A PE file on disk is not the same object as an executing process. Signatures help validate publisher/content but do not prove a workload is authorized.

A typical CreateProcess operation creates the process object, address space and initial thread, sets up inherited or supplied environment, command line and token according to the API, maps the executable, and allows loader initialization of required libraries before application code begins. The process environment block (PEB) and thread environment block (TEB) are user-mode bookkeeping structures; kernel process/thread objects hold privileged state. Layout/internal fields are build dependent; do not treat offsets as stable interfaces.

```mermaid
flowchart TD
    P["Parent requests process creation"] --> K["Kernel creates process and initial thread objects"]
    K --> V["Address space, executable image, token and handles"]
    V --> L["User-mode loader initializes modules"]
    L --> T["Application entry point"]
    T --> C["Creates more threads or child processes as needed"]
    C --> X["Thread/process termination"]
    X --> Z["Resources released as references are closed"]
```

A child generally receives the initiating identity by default, but services, scheduled tasks, UAC and explicit process-creation APIs can establish a different context. Parent PID recorded at creation is not a proof of current parent or authorization. PIDs and TIDs can be reused. A parent can exit while the child remains alive; a child can be managed through a job object [OS object grouping processes and imposing supported limits]. Process exit status is application-defined.

### 1.9 Tasklist, Get-Process and CIM: three views

```powershell
tasklist.exe /?
tasklist.exe /fi "PID eq $PID"
tasklist.exe /v /fi "PID eq $PID" /fo list
tasklist.exe /m /fi "PID eq $PID"
tasklist.exe /svc /fi "IMAGENAME eq svchost.exe"
Get-Help Get-Process -Full
Get-Process -Id $PID | Select-Object Name,Id,StartTime,SessionId,HandleCount,CPU
Get-CimInstance Win32_Process -Filter "ProcessId=$PID" |
    Select-Object ProcessId,ParentProcessId,CreationDate,SessionId,ExecutablePath
```

| Tasklist option | Meaning |
|---|---|
| `/fi "PID eq 1234"` | Filter by PID; use actual current PID |
| `/fi "IMAGENAME eq name.exe"` | Filter by executable image name, not unique identity |
| `/fi "SESSION eq 1"` | Filter numerical session |
| `/v` | Verbose process information; some fields inaccessible |
| `/svc` | Hosted service names |
| `/m [module]` | Loaded modules, optionally only processes using specified DLL |
| `/fo TABLE/LIST/CSV` | Display/serialization; option compatibility differs by mode |
| `/nh` | No heading for compatible formats |
| `/s` / `/u` / `/p` | Remote target/credentials; avoid password on command line and use approved management path |

`/m`, `/svc` and `/v` are alternative modes; read installed help before combining options. CIM is useful for structured properties, parent PID and creation time; some fields are protected. `Get-Process` returns .NET Process objects, useful for performance properties and modules; specify `-Id` or `-Name`. `-IncludeUserName`, `-Module`, `-FileVersionInfo` have particular parameter sets, output types and access requirements. Do not confuse their returned objects or force access to protected processes.

```powershell
Get-Process -Id $PID | Get-Member
(Get-Process -Id $PID).Modules |
    Select-Object -First 8 ModuleName,FileName
Get-CimInstance Win32_Service |
    Where-Object ProcessId -gt 0 |
    Group-Object ProcessId |
    Sort-Object Count -Descending |
    Select-Object -First 5 Name,Count
```

Module inventory for another process can fail because of bitness or security restrictions. The services query groups services with assigned PIDs; startup/shutdown may change mapping between queries. A Win32_Service PID of zero normally means no running service process. Processes and service configurations must be joined by actual PID and checked in the same time window.

### 1.10 Process lifecycle lab with a single owned child

This experiment is limited to your own disposable PowerShell child, which sleeps and exits. It needs no elevated rights and launches no external downloaded code. Use Windows PowerShell 5.1.

```powershell
$exe = (Get-Command powershell.exe -CommandType Application).Source
$child = Start-Process -FilePath $exe -ArgumentList '-NoProfile','-Command','Start-Sleep -Seconds 25' -PassThru
try {
    $child | Select-Object Id,StartTime,ProcessName
    Get-CimInstance Win32_Process -Filter "ProcessId=$($child.Id)" |
        Select-Object ProcessId,ParentProcessId,CreationDate,SessionId,ExecutablePath
    tasklist.exe /fi "PID eq $($child.Id)"
    Get-Process -Id $child.Id | Select-Object Id,CPU,Handles,WorkingSet64
    Wait-Process -InputObject $child -Timeout 35 -ErrorAction Stop
    $child.Refresh()
    $child | Select-Object Id,HasExited,ExitCode
} finally {
    $child.Refresh()
    if (-not $child.HasExited) {
        Stop-Process -InputObject $child
    }
    $child.Dispose()
}
```

Illustrative interpretation: the observed child has an image path, identity, session, PID, creation time and resources while alive; after exit its PID is no longer an identity to assume safe for reuse. The child may exit before a slow query; record that race instead of selecting an unrelated PID. A sleeping process is not consuming CPU continuously, yet can still own memory and handles.

Native termination syntax: `taskkill /pid N` selects an actual PID; `/im name.exe` targets image name and may match several; `/fi` further filters; `/t` includes children; `/f` forcefully terminates. Remote termination and forced termination have significant effects. Do not use wildcard, tree or force-kill experiments on Windows components or shared services. In PowerShell, prefer `Stop-Process -InputObject` for the owned test child, and graceful app/service-specific shutdown for real workloads. `Wait-Process` waits for termination rather than suspending it. `Start-Process -Wait` waits for its launched process tree according to documented behavior. For event history, use actual enabled Security 4688/4689 or Sysmon process events rather than reconstructing a nonexistent historical child from tasklist.

For restart evidence, continue to [shutdown, updates and failures](#3-shutdown-updates-and-failures).

### 1.11 How threads run: scheduling, priorities and waits

An OS schedules threads, not executable names. A process can contain one or many threads; its priority class contributes to each thread's base priority, and Windows can dynamically boost certain priorities according to scheduling policy. Threads can execute on different logical processors, respect affinity and processor-group constraints, and can wait for resources. Real-time priorities can starve normal OS work; they are not a performance troubleshooting remedy.

```mermaid
stateDiagram-v2
    [*] --> Ready
    Ready --> Running: selected by scheduler
    Running --> Ready: preempted or time slice
    Running --> Waiting: waits for I/O or synchronization
    Waiting --> Ready: wait satisfied
    Running --> Terminated: exit
    Terminated --> [*]
```

Simplified states; actual Windows thread state includes other transitional cases. The scheduler saves/restores execution context during a context switch. A blocked thread does not use processor time simply because it has high priority. Interrupt/DPC activity and CPU affinity can change available execution time. A logical processor is the hardware execution context visible to Windows, not necessarily one physical core.

```powershell
Get-CimInstance Win32_Processor |
    Select-Object Name,NumberOfCores,NumberOfLogicalProcessors
$p = Get-Process -Id $PID
$p | Select-Object Id,PriorityClass,BasePriority,TotalProcessorTime,UserProcessorTime,PrivilegedProcessorTime
$p.Threads | Select-Object -First 10 Id,BasePriority,CurrentPriority,ThreadState
$p.Threads | Where-Object ThreadState -eq 'Wait' |
    Select-Object -First 5 Id,ThreadState,WaitReason
```

WaitReason is only meaningful/available for threads in Wait state, and the state can change between queries. A transient exception or missing data does not establish a broken thread. Base priority vs current priority, priority class, thread CPU time and sampled system CPU are different properties. Avoid high/realtime priority, affinity changes and forced thread suspension in this lab.

**Synchronization vocabulary.** An event signals a condition; a mutex coordinates exclusive ownership; a semaphore controls access to a count of resources; a critical section coordinates threads in a process. A thread can wait for I/O completion, timer, message, lock or another object. A deadlock [participants waiting on each other without progress] is different from ordinary waiting or CPU saturation. Resource Monitor CPU → Analyze Wait Chain or Task Manager Details → Analyze wait chain (where available) can show some supported wait dependencies. A wait-chain snapshot is not an exhaustive graph of all kernel locks. Do not end a system process simply because it appears in a chain.

## 2. Memory, CPU and Disk Activity

### Working Set and Commit

The working set is the process's pages currently in RAM, including shared pages. Private bytes measure committed private virtual memory. Commit [memory Windows promises to back] is limited by physical memory and page files with system overhead. A page file supports commit and certain crash dumps. A hard fault is a page read from disk, sometimes from a mapped executable. It does not establish a failing disk. Keep page file management automatic until measurements justify changing it.

### 2.1 Measurement model: read the unit before the value

A rate depends on a sample interval. Cumulative counters need two observations to compute a rate. Gauge values report state at the moment sampled. Some counters derive values from more than one underlying reading; the cooked value is calculated by the counter infrastructure. A process's accumulated CPU time in seconds cannot be compared directly with Task Manager's percentage.

| Signal | Scope/unit | What it fails to establish alone |
|---|---|---|
| `Processor(_Total)\% Processor Time` | Machine-wide busy percentage per sample | Which workload is responsible |
| `Process(*)\% Processor Time` | Classic per-process execution across logical processors | Exact latency or work completed |
| `System\Processor Queue Length` | Threads ready for CPU (sample) | A universal saturation threshold |
| `System\Context Switches/sec` | Context switches across system | Whether the switches are bad |
| `Memory\Committed Bytes` | System committed memory bytes | Physical residency |
| `Memory\Available MBytes` | Memory available for reuse, in MiB as reported by counter | Total commit or cache leak |
| `PhysicalDisk\Avg. Disk sec/Read` | Mean time per read (seconds) | Storage latency of every request or exact root cause |
| `PhysicalDisk\Disk Reads/sec` | Read operations per second | Bytes or latency |
| `Process\IO Read Bytes/sec` | I/O bytes attributed to process | Pure physical-disk bytes; can include other types of I/O |

If a process accumulates 1.5 CPU seconds in a 2-second interval, it averaged 75% of one logical processor; for four logical processors this is 18.75% of total nominal capacity. Hypervisor scheduling and processor frequency/load influence interpretation; this is not a measure of CPU frequency. To estimate this for your current shell:

```powershell
$p1 = Get-Process -Id $PID
$t1 = Get-Date
$c1 = $p1.TotalProcessorTime.TotalSeconds
Start-Sleep -Seconds 2
$p2 = Get-Process -Id $PID
$elapsed = ((Get-Date) - $t1).TotalSeconds
$cpuDelta = $p2.TotalProcessorTime.TotalSeconds - $c1
[pscustomobject]@{
    LogicalProcessors = [Environment]::ProcessorCount
    OneLogicalCpuPercent = [math]::Round(100 * $cpuDelta / $elapsed,2)
    NominalTotalPercent = [math]::Round(100 * $cpuDelta / $elapsed / [Environment]::ProcessorCount,2)
}
```

The shell mostly waits; its CPU delta may be very low. The clock measurement is approximate and includes instrumentation; don't use this as a precise profiler. For higher resolution and attribution use performance counters and ETW. Record host clock, same workload, duration, OS build, processor count, VM host pressure and event/input rate. For Bindplane/Splunk comparisons ensure equal ingest/processing workload and independent event-delivery evidence; low resource usage can reflect dropped or stalled data rather than efficiency.

#### Performance Monitoring

1. In Task Manager → Details add PID, user name, command line and elevated status. Sort by CPU. A snapshot can miss a one-second spike.
2. Open `resmon.exe`. On CPU select one process. Check associated handles for an open test file. On Disk compare the path, read/write rate and response time. On Network compare the local port with the remote address. On Memory compare working set, private memory and hard faults per second.
3. Open `perfmon.msc` → Data Collector Sets → User Defined → New → Create manually → Performance counter. Add the counters below, use five-second samples for ten minutes, choose a restricted output directory, start and explicitly stop the set. Open the BLG [binary performance log] under Performance Monitor → Properties → Source → Log files.
4. Repeat under an identical test workload. Compare equivalent periods on the Ubuntu host and guest. A host competing for disk time can slow down a guest with low CPU use.

```powershell
$counters = @(
 '\Processor(_Total)\% Processor Time'
 '\Memory\Available MBytes'
 '\Memory\Committed Bytes'
 '\Memory\Commit Limit'
 '\PhysicalDisk(_Total)\Avg. Disk sec/Read'
 '\PhysicalDisk(_Total)\Avg. Disk sec/Write'
 '\PhysicalDisk(_Total)\Current Disk Queue Length'
)
Get-Counter -Counter $counters -SampleInterval 5 -MaxSamples 12
```

Counter names are localized. `Get-Counter -ListSet *` lists the installed sets. Multiply seconds per operation by 1,000 for milliseconds. A guest reporting 0.044 seconds per read reports 44 ms. Compare queue length, throughput and the host before deciding whether storage is limiting performance. For Splunk versus Bindplane record `Process(*)\ID Process` alongside CPU and working set. Classic per-process CPU counters can exceed 100% across cores. Divide by logical processor count only for a whole-machine percentage. Compare the same event rate and filters. A process working set sum can double-count shared memory.

### 2.2 Get-Counter options, counter paths and data objects

Performance counters are numeric measurements exposed by Windows and participating products. PDH [Performance Data Helper] and PerfMon/PowerShell consume them. Counters differ from per-event ETW tracing: counters summarize sampled behavior, while trace events can describe individual operations and timing with appropriate profiles.

```text
\Object(Instance)\Counter
\Processor(_Total)\% Processor Time
\Memory\Available MBytes
\\AuthorizedComputer\Processor(_Total)\% Processor Time
```

`Object` (also called a counter set) groups measures, the instance chooses one entity or aggregation, and the counter names the measurement. Some sets have no instance. Paths and units can be localized. Do not assume a Process instance name permanently represents a PID; instance names can be reused or have e.g. `#1` suffixes, and naming rules vary by build.

```powershell
Get-Help Get-Counter -Full
Get-Counter -ListSet Processor,Memory,System |
    Select-Object CounterSetName,Description
(Get-Counter -ListSet Process).PathsWithInstances | Select-Object -First 15
$c = Get-Counter -Counter '\Processor(_Total)\% Processor Time' -SampleInterval 2 -MaxSamples 3
$c | Select-Object Timestamp
$c.CounterSamples | Select-Object Path,InstanceName,CookedValue,Status
```

| Parameter | Meaning |
|---|---|
| `-ListSet` | Discover sets and their supported paths |
| `-Counter` | One or more exact paths/wildcards |
| `-SampleInterval` | Seconds between samples |
| `-MaxSamples` | Stop after bounded number |
| `-Continuous` | Continue until interrupted; avoid unattended indefinite capture |
| `-ComputerName` | Authorized remote counter provider, subject to permissions/network; not equivalent to PowerShell remoting |
| `CounterSamples` | Children of each timestamped sample-set object |
| `CookedValue` | Calculated value in defined counter units |
| `Status` | Counter collection status; nonzero statuses need interpretation, not silent zero substitution |

Example use PID mapping in the same sample set:

```powershell
$sample = Get-Counter -Counter '\Process(*)\ID Process','\Process(*)\% Processor Time' -SampleInterval 2 -MaxSamples 2 |
    Select-Object -Last 1
$idSample = $sample.CounterSamples |
    Where-Object { $_.Path -like '*\id process' -and $_.CookedValue -eq $PID }
$sample.CounterSamples |
    Where-Object { $_.Path -like '*\% processor time' -and $_.InstanceName -in $idSample.InstanceName } |
    Select-Object InstanceName,CookedValue,Status
```

This example uses English names and local Process counter set. The same instance identifier for that sample can map to its CPU counter. If instance disappears or status is invalid, discard that observation and record the gap; do not assign it to a different process. Prefer PID-aware sets when available. Counter visibility can require elevation and permissions.

### 2.3 Save and analyze a bounded performance recording

Using Windows PowerShell 5.1, verify Import/Export-Counter availability (different PowerShell releases differ). Use a new private lab folder and short samples. A BLG stores sampled counters; it is not an EVTX event log or an ETL trace.

```powershell
$lab = Join-Path $env:TEMP ('HBPerf-' + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $lab | Out-Null
$path = Join-Path $lab 'baseline.blg'
Get-Counter -Counter '\Processor(_Total)\% Processor Time','\Memory\Available MBytes' -SampleInterval 2 -MaxSamples 6 |
    Export-Counter -Path $path -FileFormat BLG
Import-Counter -Path $path -Summary
$data = Import-Counter -Path $path
$rows = foreach ($set in $data) {
    foreach ($s in $set.CounterSamples) {
        [pscustomobject]@{
            Timestamp = $set.Timestamp
            Path = $s.Path
            Value = $s.CookedValue
            Status = $s.Status
        }
    }
}
$rows | Group-Object Path | ForEach-Object {
    $m = $_.Group | Where-Object Status -in 0,1 |
        Measure-Object Value -Minimum -Maximum -Average
    [pscustomobject]@{ Path=$_.Name; Count=$m.Count; Min=$m.Minimum; Max=$m.Maximum; Average=$m.Average }
}
$rows | Export-Csv -LiteralPath (Join-Path $lab 'samples.csv') -NoTypeInformation
```

Review path and status; only use valid samples according to the counter API. Grouping by path is intentionally separate: do not average CPU percent and available memory in the same calculation. For reproducibility keep original BLG, counter list, interval, sample count, observed workload and actual timestamp. Import-Counter filters by path/time/counter and summary. A CSV generated from object data is an analysis output, whereas BLG is the original measurement. Delete the test artifacts only after review.

### 2.4 Native performance commands: typeperf, logman and relog

| Utility | Job | Important options |
|---|---|---|
| `typeperf.exe` | Capture or print performance counter data | `-q` list counters, `-qx` include instances, `-cf file` counter file, `-si` interval, `-sc` sample count, `-f` format, `-o` output |
| `logman.exe` | Create/manage Data Collector Sets and trace sessions | `query`, `create counter`, `start`, `stop`, `delete`, `export`/`import` |
| `relog.exe` | Convert/filter existing counter logs | `-?`, `-f` format, `-o` output, `-b`/`-e` time range |

```powershell
typeperf.exe -qx Processor
typeperf.exe '\Processor(_Total)\% Processor Time' -si 2 -sc 5
logman.exe query
logman.exe create counter /?
relog.exe /?
```

Use installed help for supported settings. For a new private data collector (admin on disposable VM), record only a bounded CPU/memory sample. Do not modify an existing collector or stop a trace made by someone else.

```powershell
$name = 'HBPerf-' + [guid]::NewGuid().ToString('N')
$folder = Join-Path $env:TEMP $name
New-Item -ItemType Directory -Path $folder | Out-Null
logman.exe create counter $name -c '\Processor(_Total)\% Processor Time' '\Memory\Available MBytes' -si 00:00:02 -rf 00:00:20 -f csv -o (Join-Path $folder 'sample')
if ($LASTEXITCODE -ne 0) { throw 'Collector creation failed' }
try {
    logman.exe start $name
    if ($LASTEXITCODE -ne 0) { throw 'Collector start failed' }
    Start-Sleep -Seconds 22
    logman.exe query $name
} finally {
    # Only stop/delete this unique collector. Stop can report already stopped.
    logman.exe stop $name
    logman.exe delete $name
}
Get-ChildItem -LiteralPath $folder
```

`-c` selects counters; `-si` controls interval; `-rf` bounds run duration; `-f csv` selects format; `-o` chooses output path. Check status and output filenames; run duration can be affected by service startup, permissions and provider errors. A successful command exit is necessary but not sufficient; confirm the samples were written and the collector no longer exists. Retain evidence and remove only the dedicated lab folder when appropriate. For more UI/tool workflows see [16 Diagnostic tools](../../tools/docs/system-and-performance.md).

### 2.5 Diagnose a slow machine without a magic threshold

First confirm workload and expected latency. Then compare CPU execution/queue, available and committed memory, hard-page reads, disk latency/IOPS/throughput, network activity and application-specific logs across the same window.

Example: a 44 ms average disk read latency with high queue length during a collection burst may indicate storage waiting. It does not identify the cause without comparing device/host utilization, throughput, cache and application I/O. The average can hide short spikes; report duration, median/p95 or other percentiles when sufficient valid samples exist. A p95 of interval averages is not p95 of individual requests. An agent at low CPU may be blocked on I/O or network rather than healthy.

| Observation | Correlate next |
|---|---|
| CPU near capacity and sustained ready threads | Per-PID usage, sampled stacks, workload/input rate |
| Low CPU with long wait | Wait chain, I/O and network timing |
| Commit approaching limit | Process private bytes, pool usage, pagefile/dump policy |
| Available memory low and repeated hard reads | Actual disk time, cache/working set, physical host capacity |
| Disk latency spike | Disk operations/bytes, host volume, I/O trace |
| Many handles increasing over same workload | Handle types/owned objects and application behavior |
| High interrupt/DPC time | Device driver evidence and CPU trace, not a process kill |

## 3. Shutdown, Updates and Failures

Restart performs a full Windows restart. On eligible clients Fast Startup can preserve kernel state across shutdown. Use Restart for driver and boot comparisons.

### Reconstruct a Restart

```powershell
Get-WinEvent -FilterHashtable @{
    LogName='System'; Id=12,13,41,1001,1074,6005,6006,6008
    StartTime=(Get-Date).AddDays(-3)
} | Sort-Object TimeCreated | Select-Object TimeCreated,ProviderName,Id,Message
Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Control\CrashControl' |
    Select-Object CrashDumpEnabled,DumpFile,MinidumpDir
```

A planned shutdown often shows User32 1074 with a process, actor and reason. EventLog 6006/6005 refer to the event service. Kernel-Power 41 and EventLog 6008 can follow an unclean shutdown. Neither identifies the original fault. Check bugcheck reporting, dump availability, hypervisor logs and update history. A sudden loss of power may leave no dump. Keep memory images restricted.

Compare Reliability Monitor (`perfmon /rel` where installed), System and Application errors, WindowsUpdateClient events, `C:\Windows\Logs\CBS\CBS.log` for component servicing and `C:\Windows\Logs\DISM\dism.log` for image servicing. `DISM.exe /Online /Cleanup-Image /ScanHealth` examines the component store. `sfc.exe /verifyonly` checks protected files. Capture evidence before repair changes the machine. Crash dumps can contain private information. Store them with restricted access.

### 3.1 Shutdown and restart are controlled transitions

A graceful shutdown requests applications and services to stop, permits shutdown notifications according to policy, flushes applicable filesystem/cached data, and ends the OS session. Forced shutdown can interrupt work. Restart starts Windows again without relying on normal Fast Startup hybrid shutdown behavior. Sleep and hibernation differ: sleep retains state in memory or platform-specific supported standby, while hibernation preserves state in a hibernation file and powers down more extensively. Platform and policy determine available states.

```powershell
powercfg.exe /a
powercfg.exe /getactivescheme
powercfg.exe /requests
powercfg.exe /lastwake
Get-CimInstance Win32_OperatingSystem | Select-Object LastBootUpTime
```

`powercfg /a` reports available sleep states, `/getactivescheme` active power plan, `/requests` current power requests, `/lastwake` last wake source if known. These are queries; use admin rights when required. Power state control/failure is not proof of an application crash. Do not change power policy or disable hibernation as an arbitrary troubleshooting step. For restart syntax read [01 Basics](../../basics/docs/01-server-basics.md).

### 3.2 Interpret restart events by provider

| Event provider / ID (System channel, typical) | Evidence | Not proof |
|---|---|---|
| Microsoft-Windows-Kernel-General / 12 and 13 | OS startup/shutdown records when present | Physical power-button time |
| User32 / 1074 | Requested shutdown/restart and caller/reason when recorded | Every task/service cleanly completed |
| EventLog / 6005 and 6006 | Event Log service start/stop | Entire system start/stop |
| Microsoft-Windows-Kernel-Power / 41 | Prior shutdown not clean | Power supply failure or exact initiating cause |
| EventLog / 6008 | Report of previous unexpected shutdown | Which driver or service caused it |
| Microsoft-Windows-WER-SystemErrorReporting / 1001 (where present) | Bugcheck reporting and dump context | Every 1001 event means a kernel crash |
| Service Control Manager / 7000/7001/7009 etc. | Service startup/dependency/timeout failure | Firmware or disk root cause |
| Service Control Manager / 7031/7034 | Unexpected service termination under applicable conditions | Every process termination or malicious behavior |

Event IDs are not globally unique. Confirm provider, event version and XML. Event 41 is normally recorded on a subsequent start; inspect associated data and independent VM/UPS/system history. A nonzero bugcheck value is a clue, not a definitive root cause. A shutdown request followed by an unexpected loss does not prove the request completed. Capture the actual last records, time zone/UTC and missing evidence.

**Optional lab:** On the isolated VM with console and all work saved, perform one normal planned Restart through UI or appropriate command, then query the prior ten minutes of System events by provider, build a table of TimeCreated, ProviderName, Id and RecordId. Compare LastBootUpTime before/after. Do not induce a power loss, disable boot recovery or crash the system for practice. For recovery triage use [02.01 crash analysis](kernel-drivers-memory.md#7-crash-dumps-and-windbg-analysis-only).

## 4. Windows diagnostics and deeper execution boundaries

**Choose diagnostic evidence by execution layer.**

```mermaid
flowchart TD
    A["Observed symptom"] --> B{"Layer?"}
    B -->|App or service| C["Process, service and specific logs"]
    B -->|CPU or memory| D["PerfMon counters and process data"]
    B -->|Disk or device| E["Device Manager, storage and driver logs"]
    B -->|Timing or kernel| F["ETW trace or authorized dump"]
    C --> V["Compare timestamp and independent evidence"]
    D --> V
    E --> V
    F --> V
```

A Windows thread transitions between user and kernel mode when needed; protected OS objects are referenced through handles and granted rights. User-mode service processes can have kernel-mode driver dependencies. Interrupts notify CPU of events; deferred procedure calls (DPCs) defer some interrupt-related work; sustained interrupt/DPC time may point to driver/device load, not a particular application. Context switches occur when scheduling moves execution between threads. Do not change scheduler or memory tuning before a baseline.

| Observable | Mechanism | Tool |
|---|---|---|
| Thread state and CPU | scheduler samples, CPU time | Task Manager Details, Process Explorer, PerfMon, WPR |
| Handles / modules | object references / loaded image sections | Resource Monitor, Process Explorer, Handle |
| Virtual/physical memory | address spaces, commit, working set, page faults | RAMMap, VMMap, Get-Counter |
| I/O | file/device requests, latency, throughput | Resource Monitor Disk, Procmon, WPR/WPA |
| Network endpoints | sockets, owning PID, local/remote ports | Resource Monitor Network, TCPView, Get-NetTCPConnection |
| Boot | firmware, loader, kernel, services, session | msinfo32, bcdedit read-only, System events |

Read [built-in tools](../../tools/docs/system-and-performance.md), [advanced diagnostics](../../tools/docs/sysinternals.md), and [network tools](../../tools/docs/network-diagnostics.md) for precise workflows. When examining an observed PID, obtain StartTime and scope to the same host and time. A snapshot of running processes is not historical evidence. If diagnosing boot, distinguish firmware/BitLocker recovery, loader, driver, SCM service and interactive session; do not casually edit boot settings or reset keys.

```powershell
Get-Process -Id $PID | Select Id,StartTime,Threads,Handles,CPU,WorkingSet64,PrivateMemorySize64
Get-CimInstance Win32_SystemDriver | Group-Object State
Get-Counter -ListSet System
Get-WinEvent -FilterHashtable @{LogName='System';StartTime=(Get-Date).AddHours(-1)} -MaxEvents 10 |
    Select TimeCreated,ProviderName,Id
```

Compare units and sampling windows. Inspect actual counter names on localized systems. Confirm suspected driver or kernel problems with approved trace and memory-dump analysis; do not dump sensitive process memory as practice.

## Advanced hands-on project

Continue to [02.01 drivers, kernel diagnostics and advanced memory management](kernel-drivers-memory.md) in this order:

1. [Device discovery and stacks](kernel-drivers-memory.md#2-device-discovery-driver-store-and-driver-stacks) — connect the ordinary file open to driver requests.
2. [Virtual memory](kernel-drivers-memory.md#4-virtual-memory-the-distinctions) — connect process counters to physical memory and mapped pages.
3. [Trace project](kernel-drivers-memory.md#6-etw-wpr-and-wpa-trace-project) and [dump analysis](kernel-drivers-memory.md#7-crash-dumps-and-windbg-analysis-only) — collect deeper evidence instead of guessing a root cause.

Return to the [numbered Chapter 02 guide](../../02-internals/README.md) and continue with [03 PowerShell](../../03-powershell/README.md).

## Verify

- Edition, installation type, build, activation and installed features are recorded independently.
- Each boot stage is localized with the appropriate evidence.
- A file open is traced through handle, rights and I/O path.
- Process family and session ownership are identified.
- Current shell resources and architecture are checked.
- A restart is reconstructed with event IDs, dump settings and timeline.
- A measured disk latency is converted from seconds to milliseconds.

## Troubleshooting

| Symptom | Likely cause | Fix |
|---|---|---|
| No bootable device | Firmware, boot order, or missing storage driver | Check `msinfo32`, VM firmware, boot disk order, `bcdedit /enum` |
| Safe Mode works but normal start fails | Third-party driver or service | Compare loaded drivers and services, check System 7000/7001/7009 |
| Logon succeeds but desktop is broken | Profile load error, shell policy, or Explorer crash | Compare Security 4624 with User Profile Service and GroupPolicy logs |
| Service host PID changes frequently | Multiple services in one svchost, or rapid restart | Map PID to service name with `tasklist /svc`, check 7031/7034 |
| Unexpected shutdown with no dump | Power loss, hardware fault, or dump disabled | Check `CrashDumpEnabled`, hypervisor logs, update history |
| Handle reuse confuses timeline | Handle number reused after close | Compare host, process lifetime, logon ID, object and time across 4656/4663/4658 |
| CPU exceeds 100 percent | Process counter spans multiple cores | Compare counter type and logical processor count. |
| No startup events | The guest failed before logging started | Check VM firmware, disk attachment and controller first. |

## References

- [User mode and kernel mode](https://learn.microsoft.com/en-us/windows-hardware/drivers/gettingstarted/user-mode-and-kernel-mode)
- [Virtual address spaces](https://learn.microsoft.com/en-us/windows-hardware/drivers/gettingstarted/virtual-address-spaces)
- [Windows authentication architecture](https://learn.microsoft.com/en-us/windows-server/security/windows-authentication/windows-authentication-architecture)
- [Processes and threads](https://learn.microsoft.com/en-us/windows/desktop/ProcThread/about-processes-and-threads) · Microsoft
- [Object handles](https://learn.microsoft.com/en-us/windows-hardware/drivers/kernel/object-handles) · Microsoft
- [Boot protection](https://learn.microsoft.com/en-us/windows/security/operating-system-security/system-security/secure-the-windows-10-boot-process) · Microsoft
- [Windows recovery environment](https://learn.microsoft.com/en-us/windows-hardware/manufacture/desktop/windows-recovery-environment--windows-re--technical-reference) · Microsoft
- [Troubleshoot performance problems in Windows - Windows Server](https://learn.microsoft.com/en-us/troubleshoot/windows-server/performance/troubleshoot-performance-problems-in-windows) · Microsoft
- [About Services - Win32 apps](https://learn.microsoft.com/en-us/windows/win32/Services/about-services) · Microsoft
- [Introduction to the page file - Windows Client](https://learn.microsoft.com/en-us/windows/client-management/introduction-page-file) · Microsoft
- [Event ID 41 The system has rebooted without cleanly shutting down first - Windows Client](https://learn.microsoft.com/en-us/windows/client-management/troubleshoot-event-id-41-restart) · Microsoft
- [Windows course map](../../overview/docs/overview-complete.md#windows-course-map) · [Windows logging book](../../logging/docs/logging.md)

- [Windows boot troubleshooting](https://learn.microsoft.com/en-us/troubleshoot/windows-client/performance/windows-boot-issues-troubleshooting)
- [Scheduling priorities](https://learn.microsoft.com/en-us/windows/win32/procthread/scheduling-priorities)
- [Tasklist](https://learn.microsoft.com/en-us/windows-server/administration/windows-commands/tasklist) · [Taskkill](https://learn.microsoft.com/en-us/windows-server/administration/windows-commands/taskkill)
- [Get-Counter](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.diagnostics/get-counter) · [Typeperf](https://learn.microsoft.com/en-us/windows-server/administration/windows-commands/typeperf) · [Logman create counter](https://learn.microsoft.com/en-us/windows-server/administration/windows-commands/logman-create-counter)
