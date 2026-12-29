# Windows Services — From registration to verified workload

**Chapter 05 — Windows services**

[← 04 Accounts and permissions](../../accounts/docs/accounts-complete.md) · [Course map](../../overview/docs/overview-complete.md#reading-order) · [06 Task Scheduler →](../../scheduled-tasks/docs/scheduled-tasks-complete.md)

> **Status:** expanded writing pass · Windows 11 and Windows Server 2022/2025 · local labs use 64-bit Windows PowerShell 5.1 · live Windows validation pending.

Priya submits a report request. The report arrives late, although Services says the report service is **Running**. She asks whether restarting it will help. Before changing anything, trace the service from its saved registration to the Service Control Manager (SCM), the program, its token, resource access, work and logs. Then construct a tiny local service to see each boundary yourself. The example writes only synthetic heartbeat records [periodic signs of activity]; it never needs Active Directory, a network listener, a password stored in a script or a production service.

A service being installed, started, running, healthy and producing correct output are five different observations.

## Contents

| Part | Subject |
|---|---|
| [1 · Service architecture](#1-service-architecture) | Daemon, SCM, APIs, database, control protocol, session 0 |
| [2 · Discover and inspect services](#2-discover-and-inspect-services) | Services console, PowerShell, CIM, sc.exe, tasklist and filters |
| [3 · Startup, status and configuration](#3-startup-status-and-configuration) | Start types, pending states, startup/error configuration, registry layout |
| [4 · Processes, hosts and execution boundaries](#4-processes-hosts-and-execution-boundaries) | Own/shared hosts, svchost, per-user services, drivers, processes/sockets |
| [5 · Service identities and security](#5-service-identities-and-security) | Service logon, user rights, service SID, ACLs, service object rights |
| [6 · Build a real service](#6-build-a-real-service) | ServiceBase, executable contract, protected directories and bounded logs |
| [7 · Register, start and control the lab service](#7-register-start-and-control-the-lab-service) | Create, query, health check, stop, restart, startup-type restore |
| [8 · Dependencies, triggers and recovery](#8-dependencies-triggers-and-recovery) | Direction, ordering, event triggers, recovery configuration and failure handling |
| [9 · Logging and monitoring](#9-logging-and-monitoring) | SCM events, audit evidence, application file and event logs, rotation |
| [10 · Administration and automation](#10-administration-and-automation) | Desired-state checks, remote administration, reports, package lifecycle |
| [11 · Security review and troubleshooting](#11-security-review-and-troubleshooting) | Misconfiguration, evidence, common errors, workload failure boundaries |
| [12 · Lab teardown, verification and next steps](#12-lab-teardown-verification-and-next-steps) | Exact cleanup, acceptance checklist, references and next chapter |

### Prerequisites

- Disposable standalone/workgroup or domain-member Windows 11 Pro/Enterprise or Windows Server VM, with local console, known working administrator and snapshot. **Do not run modification labs on a domain controller or production system.** Keep one elevated Windows PowerShell 5.1 console for the lab. Windows Server Core may lack desktop consoles but supports terminal operations.
- Read [Chapter 02 processes and handles](../../internals/docs/internals-complete.md), [Chapter 03 service and background commands](../../powershell/docs/powershell-complete.md#71-processes-services-and-background-work), and [Chapter 04 service identities](../../accounts/docs/accounts-complete.md#8-service-and-scheduled-task-identities). Know how to inspect a process and compare the current token with file permissions.
- Parts 1–5 are read-only except where explicitly marked otherwise. W32Time is solely an inspection example. Do not restart, disable or edit Windows Time, networking, security, identity, built-in or vendor services to practice.
- For Parts 6–12, use only the chapter's new service `HBLabHeartbeat`, path `C:\HBServiceLab` and classic Application event source `HBLabHeartbeat`. If any exists, or if the lab was interrupted, stop and reconcile exact state, or revert snapshot. Do not erase a pre-existing registration, file or event source.
- Windows Event Log policy and forwarding are taught in [Chapter 17](../../logging/docs/logging.md) and [Chapter 18](../../collection/docs/collection-complete.md). These are not prerequisites; first verify actual local work. Domain account setup is a later [Chapter 10](../../active-directory/docs/active-directory-complete.md) lab.

## 1. Service architecture

### 1.1 What is a service, daemon or background job?

Linux normally gives a system service a unit file managed by systemd (or another init system). The unit describes when and how to start a program. In Windows, a service is an entry in the SCM database with an internal name, configuration and control/status interface. A Windows process is the running instance of an executable, not necessarily a service. A service can exist without a process; one process can host several services.

| Mechanism | Administrator controls it with | Lifecycle and identity |
|---|---|---|
| Windows service | Service Control Manager (SCM), services.msc, sc.exe, PowerShell | Machine-managed long-lived or demand-start workload; normally session 0 |
| Scheduled task | Task Scheduler, schtasks.exe, ScheduledTasks module | Run program on time, event or other trigger; configured principal and task instance |
| Interactive process | Windows desktop, shell, Start-Process | User session; not automatically a service |
| PowerShell job | Start-Job, Receive-Job, thread job/runspace | Host-specific background operation; lifetime depends on job model |
| Kernel/file-system driver service | SCM, PnP, kernel, supported installer | Driver lifecycle; kernel-mode or supported host, not an ordinary user-mode service |
| Per-user service | OS-created template/instance | Work in particular user context; created/removed as appropriate |

A console application that loops forever is not automatically a Windows service. It has no SCM protocol unless it was designed as a service or hosted by a supported wrapper. Conversely, a service need not continuously run: demand start, triggers, normal self-stop and shutdown are legitimate.

### 1.2 Where the components live

`services.exe` is the SCM process; it runs in user mode under a highly trusted system identity. It is started during boot, maintains the installed service database, processes service management requests, starts services in dependency order, and receives status updates. It is not the scheduler, kernel or the application doing the report work.

```mermaid
flowchart TD
    Boot["Windows boot"] --> S["services.exe: SCM"]
    Op["Administrator or application"] --> API["Service management API"]
    API -->|"Local or remote SCM protocol"| S
    S --> DB["Installed service database"]
    DB --- Reg["HKLM SYSTEM CurrentControlSet Services"]
    S --> ACL["Check caller's service-object access"]
    S --> LSA["Local security authority: service identity"]
    LSA --> Proc["Service process and token"]
    Proc --> Dispatch["Service dispatcher and control handler"]
    Dispatch -->|"Status and accepted controls"| S
    Proc --> Work["Actual application work"]
    Work --> Res["Files or network resources"]
    S --> Sys["System log: SCM events"]
    Work --> App["Application events or product log files"]
```

The SCM database is the supported interface; registry keys represent persistent configuration. Do not edit the registry to bypass management APIs or assume that every cached setting reloads immediately from disk. Some extended settings use private representations. The SCM operates independently of Windows Event Log: it can report lifecycle events, but it does not store every line of application output.

### 1.3 How a management command reaches the service

Think of `Start-Service` as an instruction to a controller, not a process launcher. The Windows API in the client library opens the SCM and a named service object; the server validates requested access. A remote SCM operation uses the Windows Service Control Manager Remote Protocol (MS-SCMR), based on RPC [remote procedure call]. A local request also goes through supported service management APIs. Availability of remote RPC, authentication and firewall policy is separate from WinRM.

```mermaid
sequenceDiagram
    participant O as Operator
    participant C as Service client API
    participant S as SCM
    participant A as Security authority
    participant P as Service process
    O->>C: Start-Service by internal name
    C->>S: Open SCM and named service with start right
    S->>S: Check ACL, configuration, dependencies
    S->>A: Establish configured logon context
    A-->>S: Appropriate token or error
    S->>P: Start executable or dispatch to existing host
    P->>S: Connect dispatcher and register control handler
    P-->>S: Start pending, then running
    C->>S: Query service state
    S-->>O: Current state, not workload result
```

| Win32 API | Role |
|---|---|
| OpenSCManager | Obtains a handle to a machine's SCM database with specified rights |
| OpenService | Obtains a handle to one named service, subject to its ACL |
| EnumServicesStatusEx | Enumerates services and runtime status, including PID where supported |
| QueryServiceConfig / QueryServiceConfig2 | Read base and extended configuration |
| QueryServiceStatusEx | Read current service status, PID and status fields |
| CreateService / ChangeServiceConfig | Install registration or change base configuration |
| ChangeServiceConfig2 | Change extended configuration (for example failure actions or triggers) |
| StartService / ControlService | Send start or other supported control request |
| DeleteService | Mark registration for deletion; removal may wait for handles and stop |
| CloseServiceHandle | Release management handles, not the service process itself |

These are function families, not instructions to implement a remote controller. Use supported cmdlets, native utilities, ServiceController or documented application installer. The exact rights, argument structure and availability are in the [Windows service functions reference](https://learn.microsoft.com/en-us/windows/win32/services/service-functions).

### 1.4 The program's contract with SCM

A Win32 service executable normally calls `StartServiceCtrlDispatcher` promptly to connect to SCM. SCM dispatches the appropriate ServiceMain entry on a thread. ServiceMain registers a handler (for example RegisterServiceCtrlHandlerEx), initializes the workload, reports its progress with SetServiceStatus and starts returning useful work. On a stop request, the handler tells the workload to finish and reports proper shutdown. A service must not block a control handler indefinitely. Long work belongs on worker threads or an asynchronous workload [work that can wait without blocking the calling thread].

```mermaid
flowchart LR
    A["Main executable entry"] --> B["StartServiceCtrlDispatcher"]
    B --> C["ServiceMain for named service"]
    C --> D["Register control handler"]
    D --> E["Report START_PENDING"]
    E --> F["Initialize resources"]
    F --> G["Report RUNNING"]
    G --> W["Worker threads perform useful work"]
    G --> H["Receive STOP or other accepted control"]
    H --> I["STOP_PENDING: cancel and drain"]
    I --> J["Release handles, report STOPPED"]
```

A .NET Framework ServiceBase program implements this protocol through its base class. Modern .NET Worker Service uses a supported Windows service lifetime integration. Neither is equivalent to executing a PowerShell script as the binary path. Part 6 uses ServiceBase to keep compilation self-contained on a supported Windows VM.

### 1.5 Session 0 and environment

User-mode services generally run in session 0, isolated from the ordinary interactive desktop. Their environment, working directory, profile loading and credentials differ from the operator's shell. Do not rely on interactive prompts, user interface windows, the operator's mapped Z: drive, shell aliases, current directory, or variables set in a logged-on user's window. Use approved absolute file paths, explicit app configuration and managed credentials. Do not set interactive service mode to solve missing UI access.

A service's token can use a different account than the caller of StartService. A network connection is not attributed to the operator merely because the operator started the service. See [Chapter 04 tokens](../../accounts/docs/accounts-complete.md#3-sign-in-sessions-and-access-tokens) and [Chapter 09 networking](../../networking/docs/networking.md).

**Checkpoint:** If services.msc shows Running, which component reported that? The service/SCM status boundary. It did not test that Priya's report arrived.

## 2. Discover and inspect services

### 2.1 GUI and internal names

Open `services.msc` (Server Core: use the terminal). Select Windows Time only to inspect. General shows display and internal name, path, status and startup type. Log On shows configured account; Recovery shows configured recovery actions; Dependencies shows the two directions. Close with Cancel. A localized display name can change; the service key name is case-insensitive and is the stable identifier within this machine.

| Tool | Best for | Limit |
|---|---|---|
| services.msc | Interactive service settings and state | No comprehensive process/resource attribution |
| Get-Service | Structured controller objects, status and dependencies | Configuration/identity fields vary by PowerShell version |
| Get-CimInstance Win32_Service | Configured path, user, state, PID, exit data | Snapshot; not all extended SCM settings |
| sc.exe | Direct native SCM query/config operations | Text output and native exit code; some output localized |
| tasklist.exe /svc | PID-to-service mapping | Does not measure service-specific CPU/network usage |
| Task Manager / Resource Monitor / Process Explorer | Runtime process, modules, token, connections | Shared process attribution requires more evidence |

All example outputs are illustrative, not captured from a Windows VM; compare your actual version and language.

### 2.2 Get-Service and its object model

```powershell
Get-Command -Module Microsoft.PowerShell.Management -Noun Service
Get-Help Get-Service -Full
Get-Command Get-Service -Syntax
Get-Service -Name W32Time -ErrorAction Stop | Get-Member
Get-Service -Name W32Time | Format-List Name,DisplayName,Status,CanStop,
    CanPauseAndContinue,ServicesDependedOn,DependentServices
Get-Service | Where-Object Status -eq Running |
    Sort-Object Name | Select-Object -First 15 Name,DisplayName,Status
Get-Service -Name 'w32*'
Get-Service | Group-Object Status | Select-Object Name,Count
```

| Get-Service parameter / property | Meaning |
|---|---|
| -Name | Internal service name; supports patterns in query contexts |
| -DisplayName | Display label; not stable across languages |
| -Include / -Exclude | Refine name patterns |
| -InputObject | Consume controller objects |
| -RequiredServices | Services on which named service depends |
| -DependentServices | Services that depend on named service |
| -ComputerName | Windows PowerShell 5.1 remote SCM option; not in newer PS versions |
| Status | Current enumerated service state, not application health |
| CanStop, CanPauseAndContinue | Current supported controls; permissions also matter |
| ServicesDependedOn, DependentServices | Collections of ServiceController objects |
| Refresh() | Refresh cached status/properties before repeated inspection |
| WaitForStatus(status, timeout) | Wait with bounded timeout; not a workload probe |

Illustrative: `Get-Service W32Time` can return Stopped or Running. `Get-Service` also includes some service instances that appear/disappear with sessions. Do not save a controller object indefinitely and call it current.

```powershell
$controller = Get-Service -Name W32Time -ErrorAction Stop
try {
    $controller.Refresh()
    $controller.Status
} finally { $controller.Dispose() }
```

Use structured objects until presentation. `Format-Table` emits formatting data, not the original service records. For automation export selected properties **before** formatting. See [Chapter 03 pipeline and filtering](../../powershell/docs/powershell-complete.md).

### 2.3 CIM: configuration and runtime fields

```powershell
Get-CimClass -ClassName Win32_Service -Namespace root/cimv2 |
    Select-Object -ExpandProperty CimClassProperties | Select-Object Name,CimType
$svc = Get-CimInstance -ClassName Win32_Service -Filter "Name='W32Time'" -ErrorAction Stop
if (-not $svc) { throw 'Windows Time not found' }
$svc | Select-Object Name,DisplayName,State,StartMode,DelayedAutoStart,
    StartName,PathName,ProcessId,ServiceType,ExitCode,ServiceSpecificExitCode,
    CheckPoint,WaitHint,AcceptStop,AcceptPause
```

| Win32_Service field | How to interpret |
|---|---|
| Name / DisplayName / Description | Stable name and human label/description |
| PathName | Configured command line; may contain arguments; not necessarily just the executable |
| StartName | Configured service account, not proof of current token |
| ServiceType | Own/shared process or other type |
| StartMode / DelayedAutoStart | Auto, Manual, Disabled and delayed flag where supported |
| State / Started | State snapshot / boolean; prefer full State for pending conditions |
| ProcessId | Runtime PID; stopped service usually zero; PID can be reused |
| ExitCode | Win32 status reported through SCM |
| ServiceSpecificExitCode | Interpret with ExitCode 1066 and vendor definitions |
| CheckPoint / WaitHint | Pending-operation progress and estimated wait (milliseconds) |
| AcceptStop / AcceptPause | Reported current acceptance, not permission grant |
| SystemName | Computer associated with this CIM result |

`-Filter` is WQL [WMI Query Language], evaluated by the provider, unlike `Where-Object` which filters after retrieval. Use a known literal internal name or correctly escaped validated input; do not concatenate arbitrary names into a WQL expression. `-Property` reduces requested properties; `-CimSession` uses a managed remote session (later). `Get-CimClass` inspects supported class methods/properties. Do not call methods just because they are present.

```powershell
Get-CimInstance Win32_Service -Filter "State='Running'" |
    Select-Object -First 15 Name,StartName,ProcessId,StartMode
Get-CimInstance Win32_Service -Filter "StartMode='Auto' AND State='Stopped'" |
    Select-Object Name,DisplayName,ExitCode
```

The latter list is a review queue, not a fault list: services may stop after completing work, after policy or by normal trigger design.

### 2.4 sc.exe grammar and read-only commands

Use `sc.exe`, not `sc`, because Windows PowerShell 5.1 can resolve sc to Set-Content. Native syntax is `sc.exe [server] verb [service] [options]`. For commands with `key=` options, the required space separates the key and value: `start= demand`, not `start=demand`. Native quoting differs among CMD, Windows PowerShell 5.1 and newer PowerShell. The lab deliberately uses an absolute binary path without spaces; later we explain how to quote paths with spaces correctly.

```powershell
sc.exe
sc.exe query
sc.exe query type= service state= all
sc.exe queryex W32Time
sc.exe qc W32Time
sc.exe qdescription W32Time
sc.exe qtriggerinfo W32Time
sc.exe qfailure W32Time
sc.exe qfailureflag W32Time
sc.exe qsidtype W32Time
sc.exe qprivs W32Time
sc.exe sdshow W32Time
sc.exe showsid W32Time
sc.exe enumdepend W32Time
```

Check `$LASTEXITCODE` directly after each important native invocation. On access denied or other errors, do not interpret missing output as an empty list.

| Native read command | Information and options |
|---|---|
| query NAME | Type, state, accepted controls, exit codes, checkpoint and wait hint |
| queryex NAME | Extended state, PID and flags |
| query type= service/driver/all state= active/inactive/all | Enumerate by kind and state; service default behavior differs from all |
| query type= service state= all bufsize= N ri= R | Larger enumeration buffer, resume index reported by prior truncated query |
| query group= GROUP | Filter by service load order group |
| qc NAME | Binary command line, start type, error control, account, required services, group/tag |
| qdescription NAME | Description |
| getkeyname DISPLAY / getdisplayname NAME | Convert between key and display name |
| enumdepend NAME | Dependent services; required services appear in qc |
| qtriggerinfo NAME | Trigger start/stop configuration |
| qfailure NAME / qfailureflag NAME | Failure actions, reset period, non-crash condition flag |
| qsidtype NAME / showsid NAME | Configured SID type / derived service SID |
| qprivs NAME | Required privileges setting where available |
| sdshow NAME | Service object's SDDL, subject to caller rights |

If enumeration reports more data, use the supplied buffer size and resume index, or use PowerShell/CIM instead. Service state values in native output can be compared to constants in Part 3, avoiding localized strings in automated parsers. The exact installed help is `sc.exe query` for query syntax and `sc.exe` for verbs. See [sc query](https://learn.microsoft.com/en-us/windows-server/administration/windows-commands/sc-query) and [service configuration using SC](https://learn.microsoft.com/en-us/windows/win32/services/configuring-a-service-using-sc).

### 2.5 One read-only inventory, several layers

```powershell
$readAt = Get-Date
$one = Get-CimInstance Win32_Service -Filter "Name='W32Time'" -ErrorAction Stop
$one | Select-Object Name,State,StartName,StartMode,ProcessId,PathName
if ($one.State -eq 'Running' -and $one.ProcessId -gt 0) {
    $servicePid = [int]$one.ProcessId
    Get-CimInstance Win32_Process -Filter "ProcessId=$servicePid" |
        Select-Object Name,ProcessId,CreationDate,ExecutablePath,CommandLine
    Get-CimInstance Win32_Service -Filter "ProcessId=$servicePid" |
        Select-Object Name,State,ProcessId
    tasklist.exe /svc /fi "PID eq $servicePid"
}
sc.exe qtriggerinfo W32Time
sc.exe qc W32Time
```

Record query time, host, boot/session context and PID with each result. The program command line can contain sensitive values or paths; restrict exports. Repeat the service and process lookup if the process disappears or changes. For a stopped service, do not query PID 0. Do not start the real Windows Time service merely to make the example match.

## 3. Startup, status and configuration

### 3.1 Service startup rules and boot ordering

The start setting describes **how** the service may be started; the current state describes **what it is doing now**. Boot/system are driver-oriented settings. Ordinary user-mode service auto start occurs during system startup under SCM, not by the desktop startup folder.

| Start DWORD | Native value | Win32_Service | Behavior |
|---|---|---|---|
| 0 | boot | Boot (drivers) | Boot loader loads applicable boot-start driver |
| 1 | system | System (drivers) | Kernel initialization loads applicable system-start driver |
| 2 | auto | Auto | SCM automatic start for ordinary services |
| 2 + DelayedAutoStart=1 | delayed-auto | Auto + delayed flag | After non-delayed automatic starts; no exact fixed start timestamp |
| 3 | demand | Manual | Start on request, required dependency or matching start trigger |
| 4 | disabled | Disabled | Start requests refused while disabled |

Automatic does not mean successfully started or permanently running. Manual with trigger start is not an extra Start DWORD. A dependency can cause a demand-start service to run before its dependent. Explicit start can bring a delayed-auto service forward. Boot order can also involve driver/load-order groups. Never change boot/system start of drivers to study this table. See the [drivers and kernel chapter](../../internals/docs/kernel-drivers-memory.md).

```mermaid
flowchart TD
    A["Boot"] --> B["Boot and system drivers"]
    B --> C["SCM starts automatic services"]
    C --> D["Start prerequisites when required"]
    D --> E["Non-delayed automatic startup progresses"]
    E --> F["Delayed automatic candidates"]
    G["Application request or matching trigger"] --> H["Demand or enabled service"]
    H --> D
    X["Disabled service"] --> Y["Start request refused"]
```

### 3.2 Status values, accepted controls and failure codes

```mermaid
stateDiagram-v2
    [*] --> Stopped
    Stopped --> StartPending: start accepted
    StartPending --> Running: initialization succeeds
    StartPending --> Stopped: initialization fails
    Running --> StopPending: stop requested
    StopPending --> Stopped: shutdown finishes
    Running --> PausePending: pause accepted
    PausePending --> Paused
    Paused --> ContinuePending: continue accepted
    ContinuePending --> Running
    Paused --> StopPending
    Running --> Stopped: unexpected exit or self-stop
```

| State constant | Number | What to do |
|---|---:|---|
| SERVICE_STOPPED | 1 | Check whether expected; inspect exit and start settings |
| SERVICE_START_PENDING | 2 | Compare checkpoint/wait hint and application initialization |
| SERVICE_STOP_PENDING | 3 | Check draining work; do not kill shared process |
| SERVICE_RUNNING | 4 | Test workload independently |
| SERVICE_CONTINUE_PENDING | 5 | Wait for supported resume operation |
| SERVICE_PAUSE_PENDING | 6 | Wait for supported pause operation |
| SERVICE_PAUSED | 7 | Program remains loaded but defines its own paused semantics |

Checkpoint should advance for meaningful progress during pending operations. WaitHint is a service's estimate in milliseconds, not guaranteed duration. A repeatedly unchanged checkpoint and expired estimates plus application evidence may indicate a hang. Do not use a single snapshot as proof. StartService may return before application readiness; poll with a deadline.

```powershell
sc.exe queryex W32Time
$svc = Get-CimInstance Win32_Service -Filter "Name='W32Time'" -ErrorAction Stop
$svc | Select-Object State,CheckPoint,WaitHint,ExitCode,ServiceSpecificExitCode,AcceptStop,AcceptPause,ProcessId
```

Win32 `ExitCode=1066` means the service reported a service-specific error; inspect the separate specific value. `net helpmsg 1053` or `[ComponentModel.Win32Exception]::new(1053).Message` translates a Win32 error locally, not every product-specific code.

### 3.3 Where configuration lives

Inspect only an existing registration. On the live system, `CurrentControlSet` resolves the control set being used; do not assume ControlSet001 is always active. Some fields may not be present because defaults, version, service type or config mechanism differ.

```powershell
$regPath = 'HKLM:\SYSTEM\CurrentControlSet\Services\W32Time'
Get-ItemProperty -LiteralPath $regPath |
    Select-Object ImagePath,Start,DelayedAutoStart,Type,ErrorControl,ObjectName,
        DependOnService,DependOnGroup,ServiceSidType,RequiredPrivileges
Get-ChildItem -LiteralPath $regPath | Select-Object PSChildName
reg.exe query "HKLM\SYSTEM\CurrentControlSet\Services\W32Time"
sc.exe qc W32Time
```

| Value or child | Type commonly seen | Purpose |
|---|---|---|
| ImagePath | REG_EXPAND_SZ or REG_SZ | Configured executable command line for user-mode service; driver path for drivers |
| Start | REG_DWORD | Start mode from Part 3.1 |
| DelayedAutoStart | REG_DWORD | Delayed automatic behavior when applicable |
| Type | REG_DWORD bit field | Service or driver type |
| ErrorControl | REG_DWORD | Startup error handling policy |
| ObjectName | REG_SZ | Configured account (where applicable) |
| DependOnService / DependOnGroup | REG_MULTI_SZ | Required service and load-order-group names |
| Group / Tag | REG_SZ / REG_DWORD | Ordering information, especially drivers |
| Description / DisplayName | REG_SZ or expandable/localized resource | User-facing labels |
| Parameters | Subkey | Product-defined configuration; may include ServiceDll for OS shared host |
| FailureActions, TriggerInfo, Security | Binary data/subkeys; actual layout varies | Extended SCM information; use query APIs rather than edit |
| ServiceSidType / RequiredPrivileges | DWORD / multi-string | Security settings; not the actual full process token |

No ordinary service password is stored as a simple readable ObjectName value. SCM and LSA handle protected credentials; never export security secrets or use registry editing as a password-management mechanism. See [Chapter 07 Registry](../../registry/docs/registry-complete.md).

### 3.4 Base configuration and field semantics

`sc.exe qc` displays base configuration; `sc.exe config` changes selected settings. Mutation examples below are a **reference**; perform only the lab in Part 7 or approved product procedures. Omitting a parameter normally keeps that setting; dependency changes replace the entire dependency list. Consult local help and save current configuration first.

| sc.exe create/config option | Values/use |
|---|---|
| type= own / share | Own executable process / shared-process capable program |
| type= kernel / filesys | Driver variants, not used in ordinary service lab |
| start= auto / delayed-auto / demand / disabled | Ordinary service startup choice |
| start= boot / system | Driver-specific startup, not a tuning tip |
| error= normal / ignore / severe / critical | OS startup error handling; not recovery actions |
| binpath= PATH | Complete command line including correctly quoted binary and separate arguments |
| obj= ACCOUNT | Configured service account; use supported secure credential mechanisms |
| password= | Native option exists; never put passwords in command lines, logs or scripts |
| depend= A/B | Replacement list of required service/group dependencies; check direction |
| group= / tag= | Load-order group and optional tag, typically driver-related |
| displayname= | Human label |
| description verb | Separate operation setting description |

The error control setting principally governs startup error handling and boot recovery behavior, not whether SCM restarts the application after a runtime crash. FailureActions is a separate extended configuration.

With paths containing spaces, distinguish the registry/SCM string from shell quoting. A correctly stored example is `"C:\Program Files\Vendor\Agent.exe" --service`. Only the executable path is quoted; arguments are separate. In PowerShell cmdlets that accept a path string such as New-Service, an outer single-quoted PowerShell string can contain these double quotes: `'"C:\Program Files\Vendor\Agent.exe" --service'`. Test the documented installer on an isolated VM and read back qc/PathName. Avoid improvised quoting or changing existing program paths.

**Checkpoint:** A running Manual/trigger service is not inconsistent. Changing its start type generally changes future starts, not existing status or token. Changing configuration does not show that a new process or correct application result exists.

## 4. Processes, hosts and execution boundaries

### 4.1 Own-process service versus shared process

SERVICE_WIN32_OWN_PROCESS (0x10) uses an executable serving its own registration. SERVICE_WIN32_SHARE_PROCESS (0x20) permits multiple service registrations to be hosted together. The latter is not a promise that several services actually share a PID.

```mermaid
flowchart LR
    subgraph Own["Own-process service"]
      A["Registration: HBLabHeartbeat"] --> P["HBHeartbeat.exe"]
      P --> W["One lab service workload"]
    end
    subgraph Shared["Shared-host capable OS services"]
      S1["Service A registration"] --> SV["svchost.exe instance"]
      S2["Service B registration"] --> SV
      SV --> D1["Service DLL A"]
      SV --> D2["Service DLL B"]
      SV --> T["Shared process token, memory and sockets"]
    end
```

Windows uses svchost.exe as an OS host for service DLLs. A service DLL contains code exposed through the service's documented entry contract. The registration can identify a group (for example `-k`), service-specific arguments (for example `-s`) and configuration including ServiceDll. The host loads appropriate modules, connects to SCM and dispatches service entry points. On modern Windows client builds many services are split into separate host instances; some remain grouped. Server and client configuration differ. Never decide based on process name or assume a particular host count proves compromise. Svchost is reserved for Windows' own services, not a generic script wrapper.

```powershell
Get-CimInstance Win32_Service -Filter "Name='W32Time'" |
    Select-Object Name,ServiceType,PathName,ProcessId,StartName
$paramPath = 'HKLM:\SYSTEM\CurrentControlSet\Services\W32Time\Parameters'
if (Test-Path -LiteralPath $paramPath) {
    Get-ItemProperty -LiteralPath $paramPath | Select-Object ServiceDll,ServiceMain
}
Get-CimInstance Win32_Process -Filter "Name='svchost.exe'" |
    Select-Object -First 10 ProcessId,CommandLine,ExecutablePath
```

Do not edit svchost group configuration or service DLL paths. A DLL in a protected OS folder is not proof of correct registration; validate integrity with supported tools.

### 4.2 Map registrations to PIDs and examine runtime context

```powershell
$rows = Get-CimInstance Win32_Service -Filter "State='Running'"
$rows | Where-Object ProcessId -gt 0 | Group-Object ProcessId |
    Sort-Object Count -Descending |
    Select-Object -First 10 @{n='PID';e={$_.Name}},Count,
        @{n='Services';e={($_.Group.Name -join ', ')}}
tasklist.exe /svc /fi "IMAGENAME eq svchost.exe"
```

| tasklist option | Purpose |
|---|---|
| /svc | Associate service names with processes |
| /fi "PID eq N" | Select PID; query again if it exits |
| /fi "IMAGENAME eq svchost.exe" | Filter by image name |
| /v | More process data where supported; not combined with all other options |
| /fo TABLE / LIST / CSV | Output layout, use CSV for native parsing where compatible |
| /nh | Suppress table/CSV header where supported |

```powershell
$pick = Get-CimInstance Win32_Service -Filter "Name='W32Time'" -ErrorAction Stop
if ($pick.State -eq 'Running' -and $pick.ProcessId -gt 0) {
    $servicePid = [int]$pick.ProcessId
    $proc = Get-CimInstance Win32_Process -Filter "ProcessId=$servicePid" -ErrorAction Stop
    if ($proc) {
        $proc | Select-Object ProcessId,CreationDate,ParentProcessId,SessionId,ExecutablePath,CommandLine
        Invoke-CimMethod -InputObject $proc -MethodName GetOwner |
            Select-Object ReturnValue,Domain,User
        Get-Process -Id $servicePid -ErrorAction Stop |
            Select-Object Id,ProcessName,CPU,WorkingSet64,Handles
        Get-CimInstance Win32_Service -Filter "ProcessId=$servicePid" |
            Select-Object Name,State
    }
}
```

Check GetOwner return value; missing owner may mean permission or process disappearance. Process Explorer's Security tab (authorized read) exposes actual token groups/privileges. Shared-host CPU, memory, modules and sockets are process metrics, not a particular service's metrics. Even when one service maps to one host, consider child processes and kernel work.

### 4.3 Processes and network connections

Start with a current PID and time; on applicable builds:

```powershell
$live = Get-CimInstance Win32_Service -Filter "Name='W32Time'" -ErrorAction Stop
if ($live.State -eq 'Running' -and $live.ProcessId -gt 0) {
    $servicePid = [int]$live.ProcessId
    Get-NetTCPConnection -OwningProcess $servicePid -ErrorAction SilentlyContinue |
        Select-Object State,LocalAddress,LocalPort,RemoteAddress,RemotePort,OwningProcess
    Get-NetUDPEndpoint -OwningProcess $servicePid -ErrorAction SilentlyContinue |
        Select-Object LocalAddress,LocalPort,OwningProcess
    Get-CimInstance Win32_Service -Filter "ProcessId=$servicePid" |
        Select-Object Name,State
}
```

Endpoint list is a snapshot, not every packet or historical connection. No rows can mean no endpoint, provider failure, access restrictions or timing; for automation distinguish no-match/failure. Use `netstat.exe -ano` for a native socket/PID snapshot; `-b` attempts component/executable information with additional privilege/time cost. [Network diagnostics](../../tools/docs/network-diagnostics.md) covers traces, and [performance tools](../../tools/docs/system-and-performance.md) covers Resource Monitor. Do not attribute an entire shared svchost's connections to W32Time.

On a host where Windows Time is running, `w32tm.exe /query /source` and `w32tm.exe /query /status` show reported source and synchronization status. Compare last successful sync, approved source and expected tolerance with an independent reference. A healthy clock does not prove a report worked.

### 4.4 Per-user services, drivers and host limits

Windows may create a per-user service instance from a template when a user signs in, with a suffix (a locally unique instance identifier). Session lifetime can affect its presence. Modern user service types include SERVICE_USER_SERVICE and SERVICE_USERSERVICE_INSTANCE flags. Do not rename or remove instances manually.

```powershell
Get-CimInstance Win32_Service |
    Where-Object Name -match '_[0-9a-fA-F]+$' |
    Select-Object -First 15 Name,DisplayName,ServiceType,StartName,State
Get-CimInstance Win32_SystemDriver |
    Select-Object -First 15 Name,State,StartMode,PathName,ServiceType
sc.exe query type= driver state= all
```

The suffix filter is a heuristic [rule of thumb], not definitive classification; inspect registration type and documented template. Kernel driver is not a child svchost; SCM supports driver management while kernel/PnP manages operation. Protected services may reject queries/controls even from administrators; do not disable protections for inspection. See [service host grouping](https://learn.microsoft.com/en-us/windows/application-management/svchost-service-refactoring), [per-user services](https://learn.microsoft.com/en-us/windows/application-management/per-user-services-in-windows) and [driver diagnostics](../../internals/docs/kernel-drivers-memory.md).

## 5. Service identities and security

### 5.1 Four separate permissions

```mermaid
flowchart TD
    O["Operator or deployment tool"] --> M["SCM / service object ACL"]
    M -->|"Allowed start or change?"| S["Service configuration"]
    S --> L["Configured account and service logon policy"]
    L -->|"Logon accepted?"| T["Process token, groups, privileges, service SID"]
    T --> B["Read / execute program and settings"]
    T --> DATA["Workload data ACL and local policy"]
    T --> REM["Remote authentication and remote resource ACL"]
    B --> W["Workload ready"]
    DATA --> W
    REM --> W
```

1. **Management access:** can the operator query/start/stop/change this registration?
2. **Service logon:** can SCM establish the configured identity?
3. **Program/local resources:** can the resulting context execute correct program and use intended data?
4. **Remote resources:** does the receiving server authorize the identity presented?

Administrative elevation or a valid credential answers none of the other questions automatically. A service can sign in then fail to open configuration. Some services impersonate a request's client on a thread; distinguish the process primary token from effective thread token.

### 5.2 Select a service account

| Account | Local authority | Common outbound Windows domain identity |
|---|---|---|
| LocalSystem (S-1-5-18) | Extensive machine rights | Computer account, if domain joined and applicable |
| LocalService (S-1-5-19) | Limited local rights | Anonymous credentials by default |
| NetworkService (S-1-5-20) | Limited local rights | Computer account |
| Virtual account NT SERVICE\ServiceName | Managed local identity scoped to a service | Computer account |
| Dedicated local user | Granted local rights and permissions; admin manages lifecycle | Context depends on protocol and credentials, not automatically domain user |
| Dedicated domain account | Named principal and separately granted rights | Its own domain account |
| gMSA | Domain-managed credentials; authorized hosts and workload permissions | Its own domain principal (name ends in $) |

Use [Chapter 04 service account details](../../accounts/docs/accounts-complete.md#8-service-and-scheduled-task-identities) and [managed service accounts](../../accounts/docs/accounts-complete.md#10-managed-service-accounts-and-protected-identities). KDS is **Key Distribution Service**; it supports managed password generation. Domain gMSA labs come after AD.

The lab uses LocalService and a service SID because its work is strictly local. Running as LocalSystem merely to solve a file access failure is a poor default. Choose the product's supported least-privilege identity. Changing configured logon account does not replace the token in an already running process.

### 5.3 Service logon right versus resource ACL

A conventional named service account requires the applicable **Log on as a service** right (SeServiceLogonRight) and must not be denied by SeDenyServiceLogonRight. Built-in identities have special handling; inspect actual policy rather than assigning broad rights. The service logon right grants no folder, socket or database permission. Interactive sign-in may be forbidden while service logon is permitted.

Open secpol.msc → Local Policies → User Rights Assignment to inspect, not change. A domain GPO may govern this. Explicit deny overrides matching allow. Expected service logon type is 5 when audit evidence applies. See [Chapter 04 user rights](../../accounts/docs/accounts-complete.md#52-logon-rights-grants-and-denials) and [Authentication](../../authentication/docs/authentication-complete.md).

For conventional accounts use supported install UI accepting credentials securely, or approved managed-account provisioning. Never put passwords in native command lines, ImagePath or plain-text scripts; do not use the operator's drive mappings. New-Service -Credential accepts PSCredential for supported password-based accounts. Verify policy and actual access from the intended account.

### 5.4 Service SID, token privileges and isolation

NT SERVICE\Name can also denote a **service SID** [stable security identifier derived from service name]. A service SID is not inherently the configured logon account. When enabled through SID type, it is added to the service's token and can be used on resource ACLs. This allows ACLs to distinguish a service running under shared LocalService from unrelated LocalService services (shared-host arrangements require more care).

| SID type | Meaning |
|---|---|
| NONE | SCM does not add service SID through this setting |
| UNRESTRICTED | SCM includes service SID in token as enabled group |
| RESTRICTED | Adds it and restricting SIDs, restricting eligible writes under restricted-token rules; shared process has constraints |

```powershell
sc.exe qsidtype W32Time
sc.exe showsid W32Time
sc.exe qprivs W32Time
sc.exe sdshow W32Time
```

A service SID normally begins S-1-5-80-. showsid computes/displays it; not proof actual token contains it. RequiredPrivileges allows SCM to limit privileges under supported conditions, potentially unioning shared-host requirements; it neither invents a privilege nor proves it was enabled/used. Do not alter privileges or SID type on existing services. Only the new lab service will use sidtype unrestricted while stopped before first start. Microsoft documents SID-type changes as taking effect at the next system startup, so plan the disposable VM reboot in Part 7.2. Successful data access and actual token inspection demonstrate intended configuration; qsidtype alone does not.

```mermaid
flowchart LR
    A["StartName: LocalService"] --> T["Service primary token"]
    S["SID type: unrestricted"] --> T
    T --> G["LocalService identity and ordinary groups/privileges"]
    T --> SID["HBLabHeartbeat service SID"]
    G --> B["Read and execute program"]
    SID --> F["Modify synthetic log folder"]
    Other["Unrelated LocalService process lacking SID"] --> X["No equivalent log-folder grant"]
```

Service SID grant is defense in depth, not isolation from a compromised admin or all shared-process conditions. Virtual account StartName and supplementary service SID may look similar but have different roles. See [SERVICE_SID_INFO](https://learn.microsoft.com/en-us/windows/win32/api/winsvc/ns-winsvc-service_sid_info).

### 5.5 Service object ACL versus executable and data ACL

A service registration is a securable object. sc.exe sdshow NAME returns SDDL; this ACL governs management access through SCM. Executable, parent folders, DLLs, configuration, logs and registry keys have separate ACLs. Query/stop permission does not permit editing a DLL; file write permissions can be dangerous even without ChangeConfig.

| Service right | Mask | SDDL mnemonic used in service DACLs |
|---|---:|---|
| SERVICE_QUERY_CONFIG | 0x0001 | CC |
| SERVICE_CHANGE_CONFIG | 0x0002 | DC |
| SERVICE_QUERY_STATUS | 0x0004 | LC |
| SERVICE_ENUMERATE_DEPENDENTS | 0x0008 | SW |
| SERVICE_START | 0x0010 | RP |
| SERVICE_STOP | 0x0020 | WP |
| SERVICE_PAUSE_CONTINUE | 0x0040 | DT |
| SERVICE_INTERROGATE | 0x0080 | LO |
| SERVICE_USER_DEFINED_CONTROL | 0x0100 | CR |
| DELETE | 0x00010000 | SD |
| READ_CONTROL | 0x00020000 | RC |
| WRITE_DAC | 0x00040000 | WD |
| WRITE_OWNER | 0x00080000 | WO |

These mnemonics are interpreted by the service access-mask mapping, not their directory-object names or file meanings. Generic rights map by object type. See [Chapter 04 ACE order and access checks](../../accounts/docs/accounts-complete.md#6-security-descriptors-acls-and-access-checks). A synthetic ACE `(A;;LCRP;;;SY)` permits query-status/start for SYSTEM; it is not a recommended descriptor replacement.

```powershell
$sd = & sc.exe sdshow W32Time
if ($LASTEXITCODE -ne 0) { throw 'Cannot read service security descriptor' }
$sd
Get-Acl -LiteralPath "$env:SystemRoot\System32\svchost.exe" |
    Select-Object Owner,AccessToString
Get-Acl -LiteralPath 'HKLM:\SYSTEM\CurrentControlSet\Services\W32Time' |
    Select-Object Owner,AccessToString
```

sc.exe sdset exists, but replacing affected authorization information can remove operator access or weaken security. Do not experiment on production SDDL or delegate ChangeConfig widely. Use reviewed product procedure or SCM APIs, save exact before/after descriptor and validate authorized and unauthorized access in a dedicated lab with independent recovery admin.

**Checkpoint:** Running but access denied? Check the actual service token and resource DACL, not the operator's group membership.

## 6. Build a real service

### 6.1 Architecture of our synthetic workload

Our service writes an ISO UTC timestamp, PID, runtime account and status to C:\HBServiceLab\logs\heartbeat.log every five seconds. It rotates at 64 KiB to one previous file, and writes lifecycle/error events to a registered Application log source. It takes no network input and launches no other command. This is a learning service, not a production agent or robust logging library.

```mermaid
flowchart TD
    S["SCM start"] --> M["ServiceBase.Run"]
    M --> START["OnStart: prove write access, record start"]
    START --> TH["One background thread"]
    TH --> W["Prepare UTC heartbeat"]
    W --> R{"Log size at threshold?"}
    R -->|Yes| ROT["Rotate current to previous; retain one"]
    R -->|No| APP["Append to current"]
    ROT --> APP
    APP --> WAIT["Wait 5 seconds or cancellation"]
    WAIT -->|Timeout| W
    S --> STOP["OnStop: signal cancellation, join worker"]
    WAIT -->|Cancelled| STOP
    STOP --> END["Record stop, release resources"]
    APP -->|I/O failure| ERR["Application error attempt, worker exits; heartbeat becomes stale"]
```

A worker failure need not immediately change service status. That is intentional here; a production service would implement explicit failure policy, bounded retry/backoff and observability [ability to understand actual behavior from evidence].

### 6.2 Prepare lab and protected layout

Run in original elevated 64-bit **Windows PowerShell 5.1**, not pwsh 7. Snapshot first. Confirm NTFS, no existing service/event source/root and no DC. Keep console and variables until teardown. If a step partially fails, inspect state or revert snapshot instead of rerunning blindly.

```powershell
if ($PSVersionTable.PSEdition -ne 'Desktop' -or
    $PSVersionTable.PSVersion.Major -ne 5 -or
    -not [Environment]::Is64BitProcess) {
    throw 'Use 64-bit Windows PowerShell 5.1'
}
$id = [Security.Principal.WindowsIdentity]::GetCurrent()
$principal = [Security.Principal.WindowsPrincipal]::new($id)
if (-not $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    throw 'Use an elevated lab console'
}
if ((Get-CimInstance Win32_ComputerSystem -ErrorAction Stop).DomainRole -ge 4) {
    throw 'Do not run lab on a DC'
}
if ((Get-Volume -DriveLetter C -ErrorAction Stop).FileSystem -ne 'NTFS') {
    throw 'Expected C: on NTFS'
}
$labName = 'HBLabHeartbeat'
$labRoot = 'C:\HBServiceLab'
$binDir = Join-Path $labRoot 'bin'
$logDir = Join-Path $labRoot 'logs'
$exe = Join-Path $binDir 'HBHeartbeat.exe'
$logFile = Join-Path $logDir 'heartbeat.log'
if (Test-Path -LiteralPath $labRoot) { throw 'Existing lab folder' }
if (Get-CimInstance Win32_Service -Filter "Name='HBLabHeartbeat'" -ErrorAction Stop) {
    throw 'Existing lab service'
}
if ([Diagnostics.EventLog]::SourceExists($labName)) {
    throw 'Existing classic event source'
}
$labStart = Get-Date
```

Create fresh directory with inherited ACL removed, SYSTEM and Administrators full control and LocalService read/execute. Service-specific Modify grant is added only to logs after registration. No broadly writable binary directory.

```powershell
$null = New-Item -ItemType Directory -Path $labRoot -ErrorAction Stop
$acl = Get-Acl -LiteralPath $labRoot -ErrorAction Stop
if (@($acl.Access | Where-Object { -not $_.IsInherited }).Count -gt 0) {
    throw 'Unexpected explicit ACE on new folder; inspect or revert snapshot'
}
$acl.SetAccessRuleProtection($true,$false)
$inherit = [Security.AccessControl.InheritanceFlags]'ContainerInherit,ObjectInherit'
$prop = [Security.AccessControl.PropagationFlags]::None
$allow = [Security.AccessControl.AccessControlType]::Allow
foreach ($value in 'S-1-5-18','S-1-5-32-544') {
    $sid = [Security.Principal.SecurityIdentifier]::new($value)
    $rule = [Security.AccessControl.FileSystemAccessRule]::new(
        $sid,[Security.AccessControl.FileSystemRights]::FullControl,$inherit,$prop,$allow)
    $acl.AddAccessRule($rule)
}
$localServiceSid = [Security.Principal.SecurityIdentifier]::new('S-1-5-19')
$readRule = [Security.AccessControl.FileSystemAccessRule]::new(
    $localServiceSid,[Security.AccessControl.FileSystemRights]::ReadAndExecute,
    $inherit,$prop,$allow)
$acl.AddAccessRule($readRule)
Set-Acl -LiteralPath $labRoot -AclObject $acl -ErrorAction Stop
$null = New-Item -ItemType Directory -Path $binDir,$logDir -ErrorAction Stop
icacls.exe $labRoot
icacls.exe $binDir
icacls.exe $logDir
```

Expected System/Administrators FullControl, LocalService ReadAndExecute. Compare actual SID and inheritance. A production installer should use secure atomic directory creation and hardened package/ACL management; this lab assumes an isolated VM without concurrent untrusted changes.

### 6.3 Implement the service program

This complete C# source uses ServiceBase to abstract the native dispatcher/status contract. Main hands execution to SCM-connected lifecycle; the constructor sets internal name and supported controls. OnStart checks output access before starting a thread; OnStop signals and waits a bounded interval. A console program without the callbacks would not fulfill the SCM contract.

Run in same console:

```powershell
$source = @'
using System;
using System.Diagnostics;
using System.Globalization;
using System.IO;
using System.Security.Principal;
using System.ServiceProcess;
using System.Threading;

public sealed class HBHeartbeat : ServiceBase
{
    private const string SourceName = "HBLabHeartbeat";
    private const string Current = @"C:\HBServiceLab\logs\heartbeat.log";
    private const string Previous = @"C:\HBServiceLab\logs\heartbeat.previous.log";
    private const long MaxBytes = 64 * 1024;
    private ManualResetEvent stop;
    private Thread worker;
    private readonly int pid = Process.GetCurrentProcess().Id;
    private string account;

    public HBHeartbeat()
    {
        ServiceName = SourceName;
        CanStop = true;
        CanPauseAndContinue = false;
        CanShutdown = true;
        AutoLog = false;
    }

    private static void Event(string message, EventLogEntryType kind, int id)
    {
        // Source is registered by the administrator, never here.
        try { System.Diagnostics.EventLog.WriteEntry(SourceName, message, kind, id); }
        catch (Exception) { /* File heartbeat is the primary probe. */ }
    }

    private void Record(string action)
    {
        if (File.Exists(Current) && new FileInfo(Current).Length >= MaxBytes)
        {
            if (File.Exists(Previous)) File.Delete(Previous);
            File.Move(Current, Previous);
        }
        string line = DateTimeOffset.UtcNow.ToString("o", CultureInfo.InvariantCulture) +
            " pid=" + pid + " account=" + account + " action=" + action +
            Environment.NewLine;
        File.AppendAllText(Current, line);
    }

    protected override void OnStart(string[] args)
    {
        using (WindowsIdentity identity = WindowsIdentity.GetCurrent())
            account = identity.Name;
        Record("start");
        Event("Handbook heartbeat service started.", EventLogEntryType.Information, 100);
        stop = new ManualResetEvent(false);
        worker = new Thread(Work) { IsBackground = true, Name = "HeartbeatWorker" };
        worker.Start();
    }

    private void Work()
    {
        try
        {
            do { Record("heartbeat"); } while (!stop.WaitOne(5000));
        }
        catch (Exception ex)
        {
            // Deliberately leave SCM status alone on worker error.
            Event("Heartbeat worker exited: " + ex.GetType().Name,
                  EventLogEntryType.Error, 102);
        }
    }

    private void Finish()
    {
        if (stop == null) return;
        stop.Set();
        if (worker != null && !worker.Join(10000))
            throw new TimeoutException("Heartbeat worker did not stop");
        try
        {
            Record("stop");
            Event("Handbook heartbeat service stopped.", EventLogEntryType.Information, 101);
        }
        finally
        {
            stop.Dispose();
            stop = null;
            worker = null;
        }
    }

    protected override void OnStop() { Finish(); }
    protected override void OnShutdown() { Finish(); }

    public static void Main()
    {
        ServiceBase.Run(new HBHeartbeat());
    }
}
'@
Add-Type -AssemblyName System.ServiceProcess -ErrorAction Stop
Add-Type -TypeDefinition $source -Language CSharp -ReferencedAssemblies 'System.dll','System.ServiceProcess.dll' -OutputAssembly $exe -OutputType ConsoleApplication -ErrorAction Stop
if (-not (Test-Path -LiteralPath $exe -PathType Leaf)) { throw 'Compilation failed' }
$exeHash = (Get-FileHash -LiteralPath $exe -Algorithm SHA256 -ErrorAction Stop).Hash
Get-Item -LiteralPath $exe | Select-Object Name,Length,FullName
Get-FileHash -LiteralPath $exe -Algorithm SHA256
icacls.exe $exe
```

Add-Type -OutputAssembly compiles source into an assembly file; -OutputType ConsoleApplication creates executable rather than DLL in Windows PowerShell 5.1. System.ServiceProcess supplies .NET Framework ServiceBase. PowerShell 7 and modern .NET tools differ; do not run compilation there. If security policy prevents compilation/execution, stop, retain error and use approved development VM or signed deployment; do not weaken application control.

| Code | What Windows sees |
|---|---|
| ServiceBase.Run | Dispatcher integration |
| ServiceName | Must match registration |
| OnStart | Handles initialization; receives start arguments |
| CanStop / CanPauseAndContinue / CanShutdown | Advertises control capability |
| ManualResetEvent | Thread-safe cancellation signal, not Windows Event Log |
| Thread/WaitOne | Bounded background loop without blocking SCM callback |
| WindowsIdentity.GetCurrent | Actual effective account for this code path |
| Record / File.AppendAllText | Application-owned data path, not SCM events |
| EventLog.WriteEntry | Classic Application event using named source |
| AutoLog=false | No automatic ServiceBase logging; ours explicitly writes events |
| OnStop / Finish | Signal, join with deadline, final record, release handle |

Worker is sole periodic writer; start/stop writes occur before launch/after join. Rollover checks size before append, so current file may exceed threshold by one record. Two files are not archival storage; concurrent readers/security products can interfere. EventLog writes are best effort; cannot replace health check. Lab avoids unbounded growth, secret logging and arbitrary command execution.

Record hash privately to verify the same executable. Do **not** launch EXE from shell: ServiceBase expects SCM. Modern .NET Worker Service or approved vendor wrapper is an alternative; use framework/product installer and contract.

## 7. Register, start and control the lab service

### 7.1 Prepare registration and logging source

Keep the same elevated console. The binary exists, protected and hashed. The service and classic Application source must still be absent. If you want optional Security 4697 evidence and the lab's policy already has successful Security System Extension auditing enabled, note the current policy and timestamp now. Otherwise do not enable policy merely to complete the service lab; Part 9 explains the optional setting. System 7045 is independent.

```powershell
if ($labName -ne 'HBLabHeartbeat' -or $exe -ne 'C:\HBServiceLab\bin\HBHeartbeat.exe') {
    throw 'Unexpected lab identity'
}
if ((Get-FileHash -LiteralPath $exe -Algorithm SHA256 -ErrorAction Stop).Hash -ne $exeHash) {
    throw 'Binary changed'
}
if (Get-CimInstance Win32_Service -Filter "Name='HBLabHeartbeat'" -ErrorAction Stop) {
    throw 'Service already exists'
}
if ([Diagnostics.EventLog]::SourceExists($labName)) { throw 'Source already exists' }
New-EventLog -LogName Application -Source $labName -ErrorAction Stop
if ([Diagnostics.EventLog]::LogNameFromSourceName($labName,'.') -ne 'Application') {
    throw 'Unexpected event log source mapping'
}
$installAt = Get-Date
sc.exe create $labName type= own start= demand error= normal binpath= $exe obj= 'NT AUTHORITY\LocalService' DisplayName= 'Handbook Heartbeat Lab'
if ($LASTEXITCODE -ne 0) { throw 'Registration failed; inspect, do not rerun blindly' }
sc.exe description $labName 'Disposable local synthetic heartbeat for Chapter 05'
if ($LASTEXITCODE -ne 0) { throw 'Cannot set description' }
sc.exe qc $labName
sc.exe queryex $labName
```

Expected created, STOPPED, demand start, own-process, configured LocalService account, recorded path. Event source registration can take time to become usable; it is separate from SCM. New-EventLog is classic Windows PowerShell 5.1, not the modern manifest provider API. Service creates neither its own authorization nor the source.

If native command quoting fails, read actual result and use documented local syntax. Do not accidentally omit obj= because default service account can be LocalSystem. Verify configuration before starting. For an actual product use its supported MSI/package/installer, which can also register source, privileges, files and dependencies.

### 7.2 Configure service SID, separate program and log ACLs

The following ensures only the new lab service receives an additional data grant. The process account LocalService already has RX on root and bin; only the service SID gets Modify on logs (not on executable or parent).

```powershell
$registered = Get-CimInstance Win32_Service -Filter "Name='HBLabHeartbeat'" -ErrorAction Stop
if (-not $registered -or $registered.State -ne 'Stopped' -or
    $registered.PathName -ne $exe -or
    $registered.StartName -notin @('NT AUTHORITY\LocalService','NT AUTHORITY\LOCAL SERVICE','LocalService')) {
    throw 'Incorrect registration; do not start'
}
sc.exe sidtype $labName unrestricted
if ($LASTEXITCODE -ne 0) { throw 'SID type change failed' }
sc.exe qsidtype $labName
sc.exe showsid $labName
$serviceIdentity = [Security.Principal.NTAccount]::new("NT SERVICE\$labName")
$serviceSid = $serviceIdentity.Translate([Security.Principal.SecurityIdentifier])
$serviceSid.Value
if ($serviceSid.Value -notmatch '^S-1-5-80-') { throw 'Unexpected service SID' }
$logAcl = Get-Acl -LiteralPath $logDir -ErrorAction Stop
$logRule = [Security.AccessControl.FileSystemAccessRule]::new(
    $serviceSid,[Security.AccessControl.FileSystemRights]::Modify,$inherit,$prop,$allow)
$logAcl.AddAccessRule($logRule)
Set-Acl -LiteralPath $logDir -AclObject $logAcl -ErrorAction Stop
icacls.exe $logDir
icacls.exe $exe
```

Verify actual ACL shows the SID grant under logs, not bin. Compare `sc.exe showsid` with translated SID. If translation or SID type configuration fails, stop. Do not grant LocalService or Everyone Modify as a workaround. See Chapter 04 for why a token's matching group matters. A hostile or substituted binary is not acceptable; the lab trusts the hash and protected paths.

**Plan a lab reboot before first start.** Microsoft documents a SID-type change taking effect on the next system startup. Although a newly created own-process service may acquire its configured SID without an earlier service token, use the documented boundary rather than assuming this. Only reboot the disposable VM, with console access and snapshot, while service is still Manual/Stopped. Record the exact following three values privately (no password):

```powershell
$exeHash
$labStart.ToUniversalTime().ToString('o')
$installAt.ToUniversalTime().ToString('o')
```

After a normal approved restart of the lab VM, return to an elevated 64-bit Windows PowerShell 5.1 console. Restore these exact variables and verify the recorded hash before continuing. Do not rerun Parts 6 or 7.1.

```powershell
$labName = 'HBLabHeartbeat'
$labRoot = 'C:\HBServiceLab'
$binDir = Join-Path $labRoot 'bin'
$logDir = Join-Path $labRoot 'logs'
$exe = Join-Path $binDir 'HBHeartbeat.exe'
$logFile = Join-Path $logDir 'heartbeat.log'
$exeHash = (Read-Host 'Recorded SHA256 before reboot').Trim()
if ($exeHash -notmatch '^[0-9A-Fa-f]{64}$' -or
    (Get-FileHash -LiteralPath $exe -Algorithm SHA256 -ErrorAction Stop).Hash -ne $exeHash) {
    throw 'Hash mismatch; do not start'
}
$labStart = [DateTimeOffset]::Parse((Read-Host 'Recorded lab UTC start')).LocalDateTime
$installAt = [DateTimeOffset]::Parse((Read-Host 'Recorded install UTC start')).LocalDateTime
$serviceSid = ([Security.Principal.NTAccount]::new("NT SERVICE\$labName")).Translate([Security.Principal.SecurityIdentifier])
sc.exe qc $labName
sc.exe qsidtype $labName
Get-Service -Name $labName -ErrorAction Stop
icacls.exe $logDir
```

Expected Manual/Stopped, same executable and account, configured unrestricted SID and protected ACL. If not, stop and inspect. No other services need startup changes. Reboot is a lab step, not a suggestion to reboot production for ordinary read-only inspection.

### 7.3 Start and prove actual work

Keep the same console. For all subsequent state/configuration changes use this guard first. It verifies the newly created identity and binary, requires an own-process lab registration and no unexpected dependent services. It does not replace reviewing exact current status, trigger and recovery before each change.

```powershell
function Assert-HBLabRegistration {
    if ($labName -ne 'HBLabHeartbeat' -or $exe -ne 'C:\HBServiceLab\bin\HBHeartbeat.exe') {
        throw 'Unexpected lab variables'
    }
    $r = Get-CimInstance Win32_Service -Filter "Name='HBLabHeartbeat'" -ErrorAction Stop
    if (-not $r -or $r.PathName -ne $exe -or
        $r.StartName -notin @('NT AUTHORITY\LocalService','NT AUTHORITY\LOCAL SERVICE','LocalService') -or
        (Get-ItemProperty -LiteralPath 'HKLM:\SYSTEM\CurrentControlSet\Services\HBLabHeartbeat' -Name Type -ErrorAction Stop).Type -ne 0x10 -or
        (Get-FileHash -LiteralPath $exe -Algorithm SHA256 -ErrorAction Stop).Hash -ne $exeHash) {
        throw 'Lab registration or binary changed'
    }
    $c = Get-Service -Name $labName -ErrorAction Stop
    try {
        if ($c.DependentServices.Count -ne 0) { throw 'Unexpected dependents' }
    } finally { $c.Dispose() }
}
```

```powershell
Assert-HBLabRegistration
$firstStart = Get-Date
Start-Service -Name $labName -ErrorAction Stop
$ctl = Get-Service -Name $labName -ErrorAction Stop
try {
    $ctl.WaitForStatus([ServiceProcess.ServiceControllerStatus]::Running,[TimeSpan]::FromSeconds(30))
} finally { $ctl.Dispose() }
sc.exe queryex $labName
$running = Get-CimInstance Win32_Service -Filter "Name='HBLabHeartbeat'" -ErrorAction Stop
$running | Select-Object Name,State,StartName,PathName,ProcessId,StartMode
if ($running.State -ne 'Running' -or $running.ProcessId -le 0) { throw 'Service not running' }
$servicePid = [int]$running.ProcessId
Get-CimInstance Win32_Process -Filter "ProcessId=$servicePid" |
    Select-Object Name,ProcessId,CreationDate,SessionId,ExecutablePath,CommandLine
Get-Content -LiteralPath $logFile -Tail 5 -ErrorAction Stop
```

Illustrative expected output:

```text
2026-01-15T10:10:00.0000000+00:00 pid=3216 account=NT AUTHORITY\LOCAL SERVICE action=start
2026-01-15T10:10:00.0270000+00:00 pid=3216 account=NT AUTHORITY\LOCAL SERVICE action=heartbeat
2026-01-15T10:10:05.0400000+00:00 pid=3216 account=NT AUTHORITY\LOCAL SERVICE action=heartbeat
```

Actual timestamps, account capitalization and PID differ. Verify two fresh samples **for the current PID**, not just presence of old logs. The following bounded probe waits for a fresh record after it starts and checks the status again. It deliberately does not treat a missing/partial record as healthy.

```powershell
function Test-HBServiceWork {
    $s = Get-CimInstance Win32_Service -Filter "Name='HBLabHeartbeat'" -ErrorAction Stop
    if (-not $s -or $s.State -ne 'Running' -or $s.ProcessId -eq 0) { return $false }
    $startUtc = [DateTimeOffset]::UtcNow
    $expectedPid = [int]$s.ProcessId
    $deadline = [Diagnostics.Stopwatch]::StartNew()
    do {
        Start-Sleep -Seconds 1
        if (-not (Test-Path -LiteralPath $logFile)) { continue }
        try {
            $lines = @(Get-Content -LiteralPath $logFile -Tail 12 -ErrorAction Stop)
        } catch { continue }
        foreach ($line in $lines) {
            if ($line -match '^([0-9T:+.Z-]+) pid=(\d+) account=.+ action=heartbeat$') {
                $stamp = [DateTimeOffset]::MinValue
                $valid = [DateTimeOffset]::TryParse($Matches[1],[Globalization.CultureInfo]::InvariantCulture,
                    [Globalization.DateTimeStyles]::None,[ref]$stamp)
                if ($valid -and [int]$Matches[2] -eq $expectedPid -and
                    $stamp -gt $startUtc -and $stamp -le [DateTimeOffset]::UtcNow) {
                    $again = Get-CimInstance Win32_Service -Filter "Name='HBLabHeartbeat'" -ErrorAction Stop
                    return ($again.State -eq 'Running' -and $again.ProcessId -eq $expectedPid)
                }
            }
        }
    } while ($deadline.Elapsed.TotalSeconds -lt 20)
    return $false
}
if (-not (Test-HBServiceWork)) { throw 'Fresh heartbeat not established' }
if (-not (Test-HBServiceWork)) { throw 'Second fresh heartbeat not established' }
```

This tests a bounded interval with a stable VM clock. It is not a complete production health check, which should test its particular workload and dependencies. Check Security tab in Process Explorer if available: compare identity and supplementary service SID against `Get-Acl`. A running process with no fresh output is an investigation, not proof of success.

### 7.4 PowerShell and native control operations

| Operation | PowerShell | sc.exe |
|---|---|---|
| Start | Start-Service -Name NAME -PassThru | start NAME; optional service start arguments |
| Stop | Stop-Service -Name NAME -PassThru | stop NAME |
| Restart | Restart-Service -Name NAME -PassThru | stop, wait for stopped, start, verify |
| Pause / resume | Suspend-Service / Resume-Service -Name NAME | pause / continue NAME |
| Refresh status | Get-Service; ServiceController.Refresh() | query/queryex NAME |
| Interrogate | API ControlService with supported code | interrogate NAME |
| Start mode | Set-Service -Name NAME -StartupType Manual/Automatic/Disabled | config NAME start= demand/auto/disabled/delayed-auto |
| Display/description | Set-Service -DisplayName/-Description | config displayname=, description |
| Register | New-Service -Name/-BinaryPathName/-DisplayName/-Description/-StartupType/-Credential/-DependsOn | create NAME with explicit config |
| Unregister | Remove-Service -Name NAME (PowerShell 6+) | delete NAME |

`Start-Service`, `Stop-Service`, `Restart-Service`, `Suspend-Service`, `Resume-Service` accept name or appropriate controller object and commonly -PassThru, -WhatIf and -Confirm; check local Get-Command -Syntax for each. -Force on Stop/Restart can affect dependent services; not a general timeout fix. -NoWait availability varies by edition. New-Service registers, not necessarily starts. Windows PowerShell 5.1 Set-Service supports a smaller startup-type set than current PS; use sc.exe delayed-auto when required. Newer versions allow additional options, check installed help. In 5.1 use sc.exe delete for approved custom removal, not Remove-Service.

```powershell
Get-Command Start-Service,Stop-Service,Restart-Service,Set-Service,New-Service -Syntax
Get-Help New-Service -Full
Get-Help Set-Service -Full
```

Run this **only against the lab**. First verify no dependents. No -Force and no killing a shared host.

```powershell
Assert-HBLabRegistration
$ctl = Get-Service -Name $labName -ErrorAction Stop
try {
    if ($ctl.DependentServices.Count -ne 0) { throw 'Unexpected dependents' }
    Stop-Service -Name $labName -ErrorAction Stop
    $ctl.WaitForStatus([ServiceProcess.ServiceControllerStatus]::Stopped,[TimeSpan]::FromSeconds(30))
    Get-Content -LiteralPath $logFile -Tail 5
    $stopLength = (Get-Item -LiteralPath $logFile -ErrorAction Stop).Length
    Start-Sleep -Seconds 7
    if ((Get-Item -LiteralPath $logFile).Length -ne $stopLength) { throw 'Unexpected writer' }
    sc.exe start $labName
    if ($LASTEXITCODE -ne 0) { throw 'Native start failed' }
    $ctl.WaitForStatus([ServiceProcess.ServiceControllerStatus]::Running,[TimeSpan]::FromSeconds(30))
} finally { $ctl.Dispose() }
if (-not (Test-HBServiceWork)) { throw 'No fresh work after start' }
```

A pause/resume lab is not supported by this particular executable (CanPauseAndContinue false). The command listing teaches options; do not expect pause to work by privilege alone. Compare PID, process creation time and log timestamps before/after restart; PID reuse is possible.

### 7.5 Change start type and restore exact before-state

Startup configuration is different from runtime state. The earlier exercise used Windows Time as a temptation; **never alter W32Time** to demonstrate this. Use the lab's own registration. Preserve the exact start mode including DelayedAutoStart if adapting an authorized vendor procedure. Below the lab must be Manual, since we created it demand-start; any other prior value is unexpected and stop.

```powershell
Assert-HBLabRegistration
$before = Get-CimInstance Win32_Service -Filter "Name='HBLabHeartbeat'" -ErrorAction Stop
if ($before.StartMode -ne 'Manual' -or $before.State -ne 'Running' -or $before.PathName -ne $exe) {
    throw 'Unexpected lab before-state'
}
try {
    sc.exe config $labName start= delayed-auto
    if ($LASTEXITCODE -ne 0) { throw 'Startup change failed' }
    sc.exe qc $labName
    Get-CimInstance Win32_Service -Filter "Name='HBLabHeartbeat'" |
        Select-Object Name,State,StartMode,DelayedAutoStart,ProcessId
    # Do not reboot. Configuration changed, existing process need not change.
} finally {
    sc.exe config $labName start= demand
    if ($LASTEXITCODE -ne 0) { throw 'Restore failed; restore demand startup before proceeding' }
}
$after = Get-CimInstance Win32_Service -Filter "Name='HBLabHeartbeat'" -ErrorAction Stop
if ($after.StartMode -ne $before.StartMode -or $after.State -ne $before.State) {
    throw 'Before/after differs; inspect'
}
if (-not (Test-HBServiceWork)) { throw 'Work check failed after configuration restore' }
```

Verify `qc` and DelayedAutoStart as applicable, compare PID and events; a 7040 event may record start-type change, not every extended-setting change. Avoid reboot during temporary configuration. If console interrupted, explicitly restore demand before proceeding. For any authorized pre-existing service, map Auto+delayed to delayed-auto, Auto without delayed to auto, Manual to demand, Disabled to disabled; do not always restore Automatic. Document original config in durable protected change record.

## 8. Dependencies, triggers and recovery

### 8.1 Dependency direction, order and readiness

```mermaid
flowchart LR
    C["Report agent service"] -->|"Requires"| B["Database client service"]
    B -->|"Requires"| A["Transport service"]
    A -->|"Start first"| O1["Stage 1"]
    B -->|"Start next"| O2["Stage 2"]
    C -->|"Start last"| O3["Stage 3"]
    C -.->|"Needs but SCM graph may not know"| R["Remote DB, DNS, share, certificate"]
```

Required services are prerequisites. Dependent services are the reverse. SCM evaluates configured dependencies when starting; stopping a required service with live dependents may be refused or cause impacts through management tools. The graph does not guarantee that actual network/application readiness follows Running. A service may depend on a service/load-order group; distinguish them. Circular dependency is invalid.

```powershell
$s = Get-Service -Name W32Time -ErrorAction Stop
try {
    $s.ServicesDependedOn | Select-Object Name,Status
    $s.DependentServices | Select-Object Name,Status
} finally { $s.Dispose() }
sc.exe qc W32Time
sc.exe enumdepend W32Time
Get-Service -Name W32Time -RequiredServices
Get-Service -Name W32Time -DependentServices
```

Use `New-Service -DependsOn @('PrerequisiteA','PrerequisiteB')` when registering a reviewed application. Native replacement grammar (illustration only, **not runnable lab names**) is `sc.exe config Consumer depend= PrerequisiteA/PrerequisiteB`. Do not append blindly; the list replaces existing requirements. Validate names, absence of cycles, approved readiness and hold exact prior list for rollback. Removing dependencies from an existing service to get it to start is not a diagnostic. Our one-service lab deliberately creates none; never tie it to a core OS service just for this experiment.

### 8.2 Trigger start/stop architecture and configuration

A service trigger is a condition known to SCM, not a scheduled task. SERVICE_TRIGGER_INFO contains an array of triggers; each has event type, subtype GUID, action (start or stop) and optional data. SCM tracks supported system events and dispatches control/start/stop requests. A service can additionally accept trigger event controls through supported native contract. Trigger behavior is not guaranteed in every resource/transition condition.

```mermaid
flowchart TD
    EV["Supported system event"] --> T["SCM trigger matching"]
    T --> C{"Matches registered trigger?"}
    C -->|No| N["No action"]
    C -->|Yes start| A["Check enabled/dependencies and start"]
    C -->|Yes stop| B["Request stop if applicable"]
    A --> S["Observe status and independent work"]
    B --> S
```

| Trigger family | Example meaning |
|---|---|
| IP address availability | First IP address becomes available / last goes away |
| Domain join/leave | Domain membership transition |
| Device interface arrival | Matching device interface GUID |
| Firewall port event | Supported specific port condition |
| Group policy change | Machine or user policy event |
| Network endpoint / custom ETW | Documented provider/subtype/data condition; application integration matters |

Manual with trigger can run automatically when the event matches; disabling it blocks starts even if trigger remains. Query with sc.exe qtriggerinfo; don't infer from startup type or edit binary registry blobs.

**Optional configuration-only lab**, no networking disruption: while heartbeat service is stopped and exact demand-start registration verified, add an IP-availability start trigger and query the metadata. Do not disconnect a real interface, simulate a domain event or test on a remote machine. The service may start if a matching event actually occurs; validate and stop it once the trigger is removed.

```powershell
Assert-HBLabRegistration
Stop-Service -Name $labName -ErrorAction Stop
$st = Get-Service -Name $labName
try { $st.WaitForStatus([ServiceProcess.ServiceControllerStatus]::Stopped,[TimeSpan]::FromSeconds(30)) }
finally { $st.Dispose() }
sc.exe qtriggerinfo $labName
# Proceed only if original trigger list is actually empty.
if ($LASTEXITCODE -ne 0) { throw 'Cannot read previous trigger list' }
if ((Read-Host 'Type EMPTY to confirm no prior triggers') -ne 'EMPTY') { throw 'Cancelled' }
try {
    sc.exe triggerinfo $labName start/networkon
    if ($LASTEXITCODE -ne 0) { throw 'Trigger configuration failed' }
    sc.exe qtriggerinfo $labName
} finally {
    sc.exe triggerinfo $labName delete
    if ($LASTEXITCODE -ne 0) { throw 'Trigger restore failed; inspect before continuing' }
}
sc.exe qtriggerinfo $labName
Get-Service -Name $labName
# A matching event could already have started it.
if ((Get-Service -Name $labName -ErrorAction Stop).Status -eq 'Stopped') {
    Start-Service -Name $labName -ErrorAction Stop
}
if (-not (Test-HBServiceWork)) { throw 'No fresh work after trigger test' }
```

Restores the original **empty** trigger list; not a safe rollback for existing services with complex triggers. Displayed metadata proves configuration, not delivery of a trigger. Supported syntax varies by event type; use local sc.exe triggerinfo help and [Microsoft Service Trigger Events](https://learn.microsoft.com/en-us/windows/win32/services/service-trigger-events). Do not remove existing OS triggers in pursuit of faster starts.

### 8.3 Recovery actions, failure count and non-crash flag

SCM can perform configured action after a service process fails to report STOPPED. If configured to include non-crash failures, a reported STOPPED with a nonzero Win32 exit code can also queue actions. A normal stop is not failure; a Running service with a dead worker may not trigger recovery at all.

```mermaid
flowchart TD
    E["Service stops or process exits"] --> C{"Reported STOPPED with success?"}
    C -->|Yes| N["Normal stop: no recovery"]
    C -->|No| F{"Crash or non-crash failure flag applies?"}
    F -->|No| N
    F -->|Yes| Count["Increment SCM failure count"]
    Count --> A["Select configured action by failure number"]
    A --> R["Delay then restart, run approved action, reboot or none"]
    R --> H["Check actual workload health"]
    Count --> Reset["Reset after configured failure-free period"]
```

| Setting | Meaning |
|---|---|
| First / second / subsequent failure | Ordered action sequence; last action repeats when failure count exceeds list |
| Reset period | Failure-free interval in seconds for counter reset (GUI often expressed in days) |
| Delay | Milliseconds in native API/CLI; minutes commonly shown in GUI |
| Restart service | SCM starts service again; not proof it becomes healthy |
| Take no action | No automatic correction |
| Run a program | Configured recovery command; significant security and reliability implications, not used here |
| Restart computer | Host-wide disruption; not used here |
| FailureActionsOnNonCrashFailures | Flag: include reported nonzero stopped status, not just unexpected process termination |

Read-only:

```powershell
sc.exe qfailure W32Time
sc.exe qfailureflag W32Time
sc.exe qfailure $labName
sc.exe qfailureflag $labName
```

Native configuration grammar: `sc.exe failure NAME reset= SECONDS actions= restart/MS/restart/MS`. Each action uses slash-separated action/delay; supported alternatives include run and reboot, which this lab avoids. `sc.exe failureflag NAME 0` disables inclusion of non-crash failures, 1 enables it on supported versions. In CMD, `actions= ""` is the documented empty action list; Windows PowerShell 5.1 can lose an empty native argument, so verify qfailure after any approved change. A single restart action repeats on later failures, not a one-restart cap. Do not use an endless restart loop as diagnosis.

### 8.4 Optional bounded recovery test on the disposable executable

Use desktop Services → Handbook Heartbeat Lab → Properties → Recovery, only after verifying no dependents and the baseline is no recovery actions. Set **First failure: Restart the Service**, **Second failure: Take No Action**, **Subsequent failures: Take No Action**, restart after 1 minute, reset fail count after 1 day, and leave non-crash actions unchecked. Apply and query `sc.exe qfailure HBLabHeartbeat` and qfailureflag; verify exact values. The GUI makes the bounded action sequence explicit; on Core, inspect only and defer the runtime test rather than using ambiguous native syntax. No command or reboot actions.

1. Verify fresh work with Test-HBServiceWork. Perform a normal stop using Stop-Service. Wait for stopped and check no unexpected restart after the configured delay. Then start and verify fresh heartbeat again.
2. For a controlled **unexpected exit** test, only on this newly built own-process service, record the exact current PID, image path, hash and process start time. Never stop a shared host or use a process name wildcard.
3. If authorized, perform the following single termination solely on that exact lab process. This is intentionally abrupt; the service writes only synthetic records and has no external dependencies. Retain failure evidence.

```powershell
Assert-HBLabRegistration
$crashAt = Get-Date
$s = Get-CimInstance Win32_Service -Filter "Name='HBLabHeartbeat'" -ErrorAction Stop
if ($s.State -ne 'Running' -or $s.PathName -ne $exe -or $s.ProcessId -le 0 -or
    (Get-FileHash -LiteralPath $exe -Algorithm SHA256).Hash -ne $exeHash) {
    throw 'Lab identity mismatch'
}
$targets = @(Get-CimInstance Win32_Service -Filter "ProcessId=$($s.ProcessId)" -ErrorAction Stop)
if ($targets.Count -ne 1 -or $targets[0].Name -ne $labName) { throw 'Not a sole lab service' }
$p = Get-Process -Id $s.ProcessId -ErrorAction Stop
try {
    if ($p.Path -ne $exe -or $p.HasExited) { throw 'Process image changed' }
    $oldStart = $p.StartTime
    $oldPid = $p.Id
    $confirm = Read-Host 'Type HBLabHeartbeat to terminate ONLY the verified disposable process'
    if ($confirm -ne $labName) { throw 'Cancelled' }
    $live = Get-CimInstance Win32_Service -Filter "Name='HBLabHeartbeat'" -ErrorAction Stop
    if ($live.State -ne 'Running' -or $live.ProcessId -ne $oldPid -or $p.HasExited -or
        $p.StartTime -ne $oldStart) { throw 'Process changed' }
    Stop-Process -InputObject $p -ErrorAction Stop
} finally { $p.Dispose() }
```

Wait up to 90 seconds, polling status, then verify a new process and fresh heartbeat. If any check fails, perform the recovery restoration below rather than repeating termination.

```powershell
$timer = [Diagnostics.Stopwatch]::StartNew()
$newProcess = $null
do {
    Start-Sleep -Seconds 3
    $current = Get-CimInstance Win32_Service -Filter "Name='HBLabHeartbeat'" -ErrorAction Stop
    if ($current.State -eq 'Running' -and $current.ProcessId -gt 0) {
        $candidate = Get-Process -Id $current.ProcessId -ErrorAction SilentlyContinue
        if ($candidate) {
            if ($candidate.StartTime -gt $oldStart -and $candidate.Path -eq $exe) {
                $newProcess = $candidate | Select-Object Id,StartTime,Path
            }
            $candidate.Dispose()
        }
    }
} until ($newProcess -or $timer.Elapsed.TotalSeconds -ge 90)
$newProcess
if (-not $newProcess -or -not (Test-HBServiceWork)) {
    Write-Warning 'Recovery result not established; restore recovery settings now'
}
```

SCM 7031/7034 may be emitted depending on outcome; query Part 9. A clean normal stop did not invoke recovery if observed as expected. A restart did not by itself prove the worker ran.

**Restore immediately:** on Recovery tab reset all three to Take No Action, non-crash unchecked, reset period as originally inspected where applicable. Query qfailure/qfailureflag. If any queued restart remains, allow it to finish on this isolated host, verify no further restart and then stop/start normally as needed. If uncertain or recovery got stuck, revert snapshot; do not leave recovery enabled. No multiple crash attempts. If a test was skipped, record it as skipped rather than successful.

## 9. Logging and monitoring

### 9.1 Who writes which record and where?

The Windows service is not a logging daemon by default. Windows Event Log service (EventLog) persists events emitted by providers; SCM is one such provider. A service program may emit classic Application events, structured manifest events/ETW, its own files, or application telemetry via a different mechanism. Standard output of an ordinary service is not automatically redirected to an event channel by SCM.

```mermaid
flowchart LR
    O["Operator and SCM control"] --> S["SCM provider"]
    O --> SEC["Security auditing, subject to policy"]
    P["Heartbeat service"] --> F["Application-owned heartbeat.log"]
    P --> E["Classic Application source"]
    S --> L["Windows Event Log service"]
    SEC --> L
    E --> L
    L --> EV["EVTX channels, configured retention"]
    F --> R["Application-owned rotation"]
    EV --> W["Local event query / approved forwarding"]
    R --> C["File tail agent or approved collector"]
```

| Observation | Source | Does not prove |
|---|---|---|
| Installed service | System SCM 7045 | Program ever ran |
| Installed by a subject | Security 4697 (audit prerequisite) | Subject is configured runtime account |
| Changed start mode | System 7040 where emitted | Program restarted or config is authorized |
| Running state | Query API, System state event where emitted | Fresh application output |
| Actual heartbeat | Our current log file and timestamp/PID | Genuine report delivery for another application |
| Worker error | Application source event 102 if emitted | Failure action automatically occurred |
| Authentication | Security logon events on relevant authority with audit | Resource access success |
| Collected copy | Collector destination | Complete local event generation or no loss |

System, Security and Application channels are commonly stored in EVTX files in %SystemRoot%\System32\Winevt\Logs (configuration can differ). Do not tail binary EVTX files with Get-Content; use Get-WinEvent or wevtutil. The lab heartbeat is ordinary text and uses Get-Content. [Chapter 17 Windows Logging](../../logging/docs/logging.md) teaches provider/channel/record XML, policy and event log lifecycle; [Chapter 18 collection](../../collection/docs/collection-complete.md) explains forwarding.

### 9.2 SCM System events and Security audit map

Provider and channel matter: numbers alone are not unique globally. The table lists common events; fields, generation and exact wording vary by Windows version and failure path. Read full record and status.

| Event | Provider / channel | Interpretation |
|---|---|---|
| 7000 | Service Control Manager / System | Service failed to start; read error |
| 7001 | SCM / System | Dependency startup failure |
| 7009 | SCM / System | Timeout waiting for service to connect |
| 7011 | SCM / System | Timeout waiting for service control response |
| 7022 | SCM / System | Hung on starting, when emitted |
| 7023 | SCM / System | Terminated with error |
| 7024 | SCM / System | Terminated with service-specific error |
| 7031 | SCM / System | Unexpected termination; typically includes corrective action |
| 7034 | SCM / System | Unexpected termination; inspect actual failure context |
| 7036 | SCM / System | Entered a reported state, where emitted |
| 7040 | SCM / System | Start type changed |
| 7045 | SCM / System | Service installed; configuration at registration |
| 4697 | Microsoft-Windows-Security-Auditing / Security | Service installed, with subject, applicable audit |
| 4624 / 4625 | Security Auditing / Security | Successful/failed logon (type 5 for service when applicable) |
| 4688 / 4689 | Security Auditing / Security | Process creation/termination with applicable policy |
| 4657 | Security Auditing / Security | Audited registry value modification, requires policy and SACL |
| 4670 / 4663 | Security Auditing / Security | Audited permission change / use of audited object access (conditions apply) |

For a shared svchost, restarting a service inside a process may not create a new PID or 4688. For startup-type change, 7040 is not a complete service configuration audit. There is no single universal Windows service-delete event equivalent to all installations: collect relevant management/deployment records, compare inventory and audit policy. See [Chapter 17 service installation and state](../../logging/docs/logging.md#619-service-installation-and-state).

```powershell
$windowStart = $labStart
$events = @()
$filter = @{
    LogName = 'System'
    ProviderName = 'Service Control Manager'
    Id = 7000,7001,7009,7011,7022,7023,7024,7031,7034,7036,7040,7045
    StartTime = $windowStart
}
try {
    $events = @(Get-WinEvent -FilterHashtable $filter -ErrorAction Stop)
    $events | Sort-Object TimeCreated |
        Select-Object TimeCreated,Id,RecordId,ProviderName,Message
} catch {
    Write-Warning ("System query: " + $_.Exception.Message)
}
```

The results contain other services. Open Event Viewer → Windows Logs → System → Details → XML and compare actual internal and display names. Use XML fields rather than localized Message text. For example, many SCM records use insertion names param1, param2 rather than ServiceName.

```powershell
function Convert-HBEventFields {
    param([Parameter(Mandatory,ValueFromPipeline)]$Event)
    process {
        [xml]$xml = $Event.ToXml()
        $data = [ordered]@{}
        $index = 0
        foreach ($item in $xml.Event.EventData.Data) {
            $index++
            $key = [string]$item.Name
            if (-not $key) { $key = "Data$index" }
            if ($data.Contains($key)) { $key = "$key-$index" }
            $data[$key] = if ($item -is [System.Xml.XmlElement]) { $item.InnerText } else { [string]$item }
        }
        [pscustomobject]@{
            Host = $Event.MachineName
            At = $Event.TimeCreated
            Id = $Event.Id
            RecordId = $Event.RecordId
            Fields = $data
        }
    }
}
$decoded = @($events | Convert-HBEventFields)
$decoded | Where-Object {
    $_.Fields.Values -contains $labName -or
    $_.Fields.Values -contains 'Handbook Heartbeat Lab'
} | Format-List
```

The generic function handles EventData, not arbitrary UserData/other structures. If filtering misses known records, inspect original XML, possible localization, record time and channel. SCM fields can use display name, internal name or data in other forms. Record numbers are local to each channel/log, not shared correlation IDs.

### 9.3 Optional installation auditing before the lab

Do this **before Part 7.1** on a fresh reset disposable locally managed VM if installation audit evidence is required. Do not reinstall to create history in production. Domain-managed audit policy should use approved GPO. Inspect the exact current success/failure flags; local display names can be localized.

```powershell
auditpol.exe /get /subcategory:"Security System Extension"
auditpol.exe /list /subcategory:*
Get-WinEvent -ListLog Security |
    Select-Object LogName,IsEnabled,RecordCount,LogMode,MaximumSizeInBytes
```

If policy explicitly permits and success is currently disabled, set only success flag: `auditpol.exe /set /subcategory:"Security System Extension" /success:enable`. Immediately re-read both flags and note exact before-state. Run Part 7.1 once. If **you changed** success from disabled to enabled, restore exactly with `auditpol.exe /set /subcategory:"Security System Extension" /success:disable` immediately afterward, even if registration fails. Check both flags; never reset pre-existing enabled policy or failure state. If no appropriate permission/policy/snapshot, skip enablement. See [logging audit policy](../../logging/docs/logging.md#33-apply-one-domain-audit-policy).

```powershell
try {
    Get-WinEvent -FilterHashtable @{LogName='Security';Id=4697;StartTime=$installAt} -ErrorAction Stop |
        Convert-HBEventFields | Where-Object { $_.Fields['ServiceName'] -eq $labName } |
        Format-List
} catch { Write-Warning ("Security query: " + $_.Exception.Message) }
```

Compare SubjectUserSid/SubjectUserName, SubjectLogonId, ServiceName, ServiceFileName, ServiceType, ServiceStartType and ServiceAccount where present. The subject represents installation actor (often deployment system), not necessarily the runtime identity. Match host, name, program and time against 7045; do not join unrelated hosts by logon ID. If 4697 is missing, check audit policy **at installation**, Security retention, read access, time window and success/failure. Current enablement does not recreate past records.

### 9.4 Application logs, tailing, rotation and collection

```powershell
Get-Content -LiteralPath $logFile -Tail 10
# Optional interactive observation; Ctrl+C exits viewer, not service:
Get-Content -LiteralPath $logFile -Tail 5 -Wait
```

Open a separate viewer console if using -Wait; close before rotation tests (file readers can hold handles). The service owns the file, not the viewer. A file-tail process can follow an old handle after rename depending on sharing, agent behavior and rotation approach. Test actual collector behavior rather than assuming Get-Content behaves like every Linux tail -F.

```powershell
try {
    Get-WinEvent -FilterHashtable @{
        LogName='Application'; ProviderName='HBLabHeartbeat'; Id=100,101,102
        StartTime=$labStart
    } -ErrorAction Stop | Select-Object TimeCreated,Id,LevelDisplayName,Message
} catch { Write-Warning ("Application query: " + $_.Exception.Message) }
```

Our custom events are 100 (start), 101 (stop), 102 (worker failed). Their meaning belongs to HBLabHeartbeat provider, not Windows' generic event catalogue. Even when classic message description is missing, inspect event data/actual source and source registration. Message formatting resource problems do not necessarily mean event is absent.

```mermaid
flowchart LR
    A["Application record"] --> B{"Current size >= 64 KiB?"}
    B -->|No| C["Append line to current"]
    B -->|Yes| D["Delete previous if present"]
    D --> E["Rename current to previous"]
    E --> F["Append line to new current"]
    C --> H["File collector keeps offset / identity"]
    F --> H
    H --> G["Receiver confirms expected record"]
```

**Controlled rotation test:** only with own service and exact log files, no active file tail viewer. Stop and verify Stopped. Artificially increase current file with a bounded synthetic padding line, start and inspect current and previous. This does not wait hours for heartbeats to exceed threshold; it tests the size branch. It does not emulate every rotation failure.

```powershell
Assert-HBLabRegistration
Stop-Service -Name $labName -ErrorAction Stop
$ctl = Get-Service -Name $labName
try { $ctl.WaitForStatus([ServiceProcess.ServiceControllerStatus]::Stopped,[TimeSpan]::FromSeconds(30)) }
finally { $ctl.Dispose() }
if ($logFile -ne 'C:\HBServiceLab\logs\heartbeat.log') { throw 'Unexpected log path' }
$prev = Join-Path $logDir 'heartbeat.previous.log'
foreach ($f in @($logDir,$logFile,$prev)) {
    if (Test-Path -LiteralPath $f) {
        if ((Get-Item -LiteralPath $f -Force).Attributes -band [IO.FileAttributes]::ReparsePoint) {
            throw 'Unexpected reparse point'
        }
    }
}
if ((Get-Item -LiteralPath $logFile).Length -gt 130KB) { throw 'Unexpected file size' }
Add-Content -LiteralPath $logFile -Value ('LAB-ROTATION-PADDING ' + ('x' * 65536)) -Encoding ascii -ErrorAction Stop
Start-Service -Name $labName -ErrorAction Stop
if (-not (Test-HBServiceWork)) { throw 'Fresh work not established after rotation' }
Get-Item -LiteralPath $logFile,$prev -ErrorAction Stop |
    Select-Object Name,Length,LastWriteTimeUtc
Get-Content -LiteralPath $logFile -Tail 3
```

Expected previous contains artificially enlarged file and new current has fresh start/heartbeat. Actual permission error, handle sharing or failed deletion produces different evidence; stop and diagnose. Do not pad actual application logs. The artificial line is not a valid heartbeat, and a production collector would need size limits and proper parsing.

| Logs | Owner of rotation/retention | Appropriate control |
|---|---|---|
| System/Application/Security EVTX | Event Log channel service | Maximum size, retention, auto-backup policy using Event Viewer/wevtutil/approved GPO |
| Product text files | Application or approved external rotation tool | Product documented size/time policies and reopen behavior |
| Lab heartbeat file | Our program | 64 KiB threshold plus one previous file, before-append checks |
| Exported EVTX archive | Archive/storage lifecycle | Approved retention, access, integrity and disposal policy |
| Forwarded logs | Collector and destination | Buffer/offset, retry, deduplication and storage lifecycle |

EVTX channels are not ordinary logrotate-managed text files. Inspect with `wevtutil gl System`, `wevtutil gl Application`, `Get-WinEvent -ListLog System,Application,Security`; see [Chapter 17 log lifecycle](../../logging/docs/log-lifecycle.md) for configuration and export. Do not clear Windows logs as cleanup. Windows Event Forwarding transports Windows event records; ordinary text log forwarding requires a file collector or supported application integration. [Collection](../../collection/docs/collection-complete.md) covers the end-to-end transport separately.

### 9.5 Correlation: follow one service change end to end

```mermaid
sequenceDiagram
    participant O as Administrator
    participant SCM as SCM
    participant P as New process
    participant L as Local logs
    participant M as Monitor
    O->>SCM: Register service
    SCM-->>L: System 7045
    SCM-->>L: Security 4697 if audited
    O->>SCM: Start request
    SCM->>P: Start under service identity
    P-->>SCM: Running
    P-->>L: Application 100 and start file record
    P-->>L: Fresh heartbeat with UTC and PID
    M->>L: Compare expected time, host, PID and provider
    M->>SCM: Confirm current status
    M-->>O: Independent work evidence or explicit gap
```

Build a timeline on one host: registration actor/time, config and expected binary hash, process creation/time/identity, state, fresh output, expected destination and any failures. Record UTC or convert consistently. A log time is generation time, while collector arrival may be delayed. Keep original records and do not compare collector arrival as though it were native timestamp.

For W32Time inspect source/status rather than synthetic heartbeat. For a real logging agent, a Running icon and local queue write do not prove delivery to SIEM: send approved uniquely marked synthetic record through its documented input, confirm local acceptance, queue/export success and exact receiver record. Use separate checks for each stage.

## 10. Administration and automation

### 10.1 Inventory and export without confusing failures with empty lists

This read-only example exports selected low-sensitivity service fields to a new temporary file. It excludes full command lines because arguments can contain secrets, and does not assume all Auto/Stopped rows are problems.

```powershell
$reportName = Join-Path $env:TEMP ('service-inventory-'+[guid]::NewGuid().ToString('N')+'.csv')
$when = (Get-Date).ToUniversalTime().ToString('o')
$all = @(Get-CimInstance Win32_Service -ErrorAction Stop)
$all | Sort-Object Name | Select-Object @{n='ObservedUtc';e={$when}},
    SystemName,Name,DisplayName,State,StartMode,DelayedAutoStart,StartName,
    ServiceType,ProcessId,ExitCode,ServiceSpecificExitCode |
    Export-Csv -LiteralPath $reportName -NoTypeInformation -Encoding UTF8 -ErrorAction Stop
$reportName
Import-Csv -LiteralPath $reportName | Group-Object State | Select-Object Name,Count
# Delete only this private temporary report when no longer required:
# Remove-Item -LiteralPath $reportName -ErrorAction Stop
```

Collecting inventory and remediating inventory are separate operations. Validate product owner, desired configuration and change approval. Group-Object can summarize by account/name/state; Where-Object can select expected names. PowerShell CSV values are strings when imported; type-convert numeric values. Never parse formatted table display as reliable data.

### 10.2 Desired state, bounded monitoring and explicit decisions

An idempotent [repeatable without unwanted additional change] service check compares intended state against observed state and performs only an approved needed action. For a vendor service, the intended state may be Manual/Stopped, Running after trigger, or Automatic. Do not blindly start all stopped automatic services. A service may report healthy only after an independent endpoint test.

```mermaid
flowchart TD
    I["Read intended configuration"] --> O["Observe actual name, state, start mode and identity"]
    O --> D{"Matches intended config?"}
    D -->|No| REVIEW["Record difference; owner approves remediation"]
    D -->|Yes| RUN{"Should be running now?"}
    RUN -->|No| GOOD["Expected idle"]
    RUN -->|Yes and stopped| ACT["Approved bounded start, then observe"]
    RUN -->|Yes and running| H["Fresh workload check"]
    ACT --> H
    H -->|Pass| GOOD2["Verified service work"]
    H -->|Fail| ESC["Preserve evidence and escalate; no restart loop"]
```

Only in our running lab, create a read-only monitor (not a permanent task). The deadline and single result distinguish unknown provider access from false workload health.

```powershell
try {
    $desired = 'Manual'
    $current = Get-CimInstance Win32_Service -Filter "Name='HBLabHeartbeat'" -ErrorAction Stop
    if (-not $current) { throw 'Expected service missing' }
    $healthy = $false
    if ($current.State -eq 'Running') { $healthy = Test-HBServiceWork }
    [pscustomobject]@{
        ObservedUtc = [DateTimeOffset]::UtcNow.ToString('o')
        Name = $current.Name
        DesiredMode = $desired
        ActualMode = $current.StartMode
        ConfigMatches = ($current.StartMode -eq $desired -and $current.PathName -eq $exe)
        State = $current.State
        Healthy = $healthy
        Outcome = 'Observed'
    }
} catch {
    [pscustomobject]@{Name=$labName;Outcome='Unknown';Error=$_.Exception.Message}
}
```

When turning this into a periodic check, use Task Scheduler in Chapter 06 or monitored orchestration, with bounded runtime, appropriate credential, exit code, output file ACL and retention. For repeated checks over many hosts, throttle concurrency, avoid storing passwords and respect change windows. Do not use endless restart loops or classify lack of privileges as stopped.

### 10.3 Remote service administration: protocols are not interchangeable

```mermaid
flowchart TD
    C["Approved administrator workstation"] --> A["sc.exe or 5.1 Get-Service -ComputerName"]
    C --> B["New-CimSession + Win32_Service"]
    C --> PS["PowerShell Remoting"]
    A --> RPC["Remote SCM RPC and auth"]
    B --> CIM["WS-Man or approved DCOM"]
    PS --> WIN["WinRM authorized endpoint"]
    RPC --> R["Target machine SCM"]
    CIM --> PR["WMI service provider"]
    WIN --> LO["Target executes supported local query"]
    PR --> R
    LO --> R
```

Remote SCM needs the target reachable and allowed management rights. CIM sessions default to WS-Man for remote hosts, or use authorized DCOM option; PowerShell remoting uses an authorized endpoint. Opening a firewall port or disabling security is not a fix for unauthorized management. Read-only alternatives for an already authorized lab host:

```powershell
# Examples for an established lab server; leave commented until Chapter 14.
# sc.exe \\FS01 queryex W32Time
# Get-Service -ComputerName FS01 -Name W32Time   # Windows PowerShell 5.1
# $cs = New-CimSession -ComputerName FS01 -ErrorAction Stop
# try {
#     Get-CimInstance -CimSession $cs -ClassName Win32_Service -Filter "Name='W32Time'" -ErrorAction Stop
# } finally { Remove-CimSession -CimSession $cs }
# Invoke-Command -ComputerName FS01 -ScriptBlock { Get-Service -Name W32Time }
```

See [Chapter 14 remote management](../../remote-management/docs/remote-management.md) for WS-Man, WMI/CIM, DCOM/RPC, PowerShell session authentication, endpoints and evidence. A successful network connection does not grant service rights or prove actual execution. Use least-privilege approved access, with validated remote host identity. Do not change remote service settings from this beginner example.

### 10.4 Package/install, upgrade and retirement

A vendor installer is usually responsible for more than SCM registration: signed files, dependencies, configuration, service identity, security descriptors, service-specific certificate/registry setup, upgrade/rollback and uninstall. Manually using sc.exe create is appropriate for the lab; it is not a substitute for installing an arbitrary vendor agent.

| Phase | Verification |
|---|---|
| Before | Approved package, version/hash/signature, compatibility, account/access, backup and maintenance window |
| Stage | Protected install path, least-privilege data path, product config, source/channel registration |
| Register | Internal name/args, start mode/triggers, dependencies, SID, required privileges, recovery |
| Start | Status and actual PID/auth context, application readiness and workload/output |
| Change/upgrade | Capture prior config/data, orderly stop/drain, verify signed new binary and settings |
| Rollback | Use documented installer rollback and compatible data/config restore, independent health check |
| Retire | Stop approved workload, remove service through product uninstaller, archive logs and remove only owned resources |

Services can be installed by MSI/service tables or another supported package, upgraded without deleting registration, and marked for deletion if open handles remain. DLL and binary versions matter separately from service description. See [Chapter 01 Windows packaging and servicing](../../basics/docs/windows-packaging-servicing.md). Use proper installation and removal of OS roles/features; don't sc delete system services.

## 11. Security review and troubleshooting

### 11.1 Defensive review of service changes

Service configuration is a valuable audit surface because automatic or demand-start workloads run under configured identity independently of interactive users. Unauthorized new or modified services, weak binary directory permissions, unexpected accounts or arguments, and altered recovery settings deserve investigation. Do not demonstrate abuse of real services; use the normal authorized lifecycle lab as a known-good baseline.

```mermaid
flowchart TD
    A["Service registration or configuration change"] --> P["Check change ticket/package owner"]
    A --> I["Compare inventory and expected path/account"]
    I --> B["Inspect executable hash/signature and protected ACLs"]
    I --> D["Check service ACL, SID and recovery settings"]
    A --> E["Compare SCM, Security and process events"]
    B --> Q["Correlate with actual process and workload"]
    D --> Q
    E --> Q
    P --> Q
    Q --> R["Document expected change or investigate with owner"]
```

| Review signal | Why important | Safe verification |
|---|---|---|
| New or altered service | Could be update, deployment or unauthorized change | 7045/4697, inventory, change owner, signer |
| Unexpected binary command line or directory | Wrong program/argument, writable path | qc, PathName, exact process path, hash, signer, parent ACL |
| Unquoted path with spaces | Ambiguous executable-path resolution; configuration risk | Compare stored syntax against approved installer; do not create candidate executables |
| New privileged account | Broad rights beyond workload need | StartName, actual token, user rights, approved role |
| Unexpected service controller ACL | Unauthorized control/config risk | sdshow, reviewed baseline, Chapter 04 access mask |
| Unexpected DLL/host relationship | Could be OS update or unwanted module | SCM/host map, protected file/hash, product documentation |
| Unexpected recovery command | May execute privileged follow-up action | qfailure and supported recovery baseline |
| Running without expected workload | Health failure, worker not producing output | independent workload probe and application evidence |

No single field or event proves malicious intent. Compare expected version, source and actual operation, and protect command-line/identity exports. Verify an exact known path with `Get-AuthenticodeSignature -LiteralPath $path` (some legitimate files are catalog-signed or unsigned; interpret product baseline), `Get-FileHash -Algorithm SHA256 -LiteralPath $path` and `Get-Acl -LiteralPath $path`. Do not naively split an ImagePath at the first space. Use known product paths, actual process executable path and correct command-line parsing. The lab binary is deliberately locally compiled and unsigned; record hash and owner, not a claim that unsigned is safe in production.

### 11.2 Locate the first failure boundary

```mermaid
flowchart TD
    A["Requested useful workload"] --> R{"Registration present?"}
    R -->|No| I["Check product/role installation and host/name"]
    R -->|Yes| S{"Start allowed?"}
    S -->|No| P["Check management ACL and intended start policy"]
    S -->|Yes| D{"Dependencies and logon pass?"}
    D -->|No| C["Resolve first prerequisite or identity error"]
    D -->|Yes| X{"Correct executable and dispatcher?"}
    X -->|No| F["Inspect path, packaging, timeout and application control"]
    X -->|Yes| T{"SCM Running?"}
    T -->|No| E["Inspect status/exit and logs"]
    T -->|Yes| W{"Fresh useful work?"}
    W -->|No| L["Inspect local/remote permissions, worker, DNS/config, output"]
    W -->|Yes| Y["Check destination and time"]
```

| Native error / symptom | Meaning or common condition | First move |
|---|---|---|
| 2 / 3 | File/path not found | Confirm exact intended binary/config path and installer |
| 5 | Access denied | Identify failing boundary (management ACL, token, file ACL, protection); do not grant blanket rights |
| 1053 | Service did not respond to start/control in time | Check dispatcher, pending checkpoint and app initialization |
| 1056 | Instance already running | Query actual status; don't launch another binary |
| 1058 | Service disabled or no enabled associated device | Check intended policy/device; no blind enabling |
| 1060 | Service not installed / named registration not found | Internal name, correct host and role |
| 1061 | Cannot accept control at this time | Pending status, accepted control bits and bounded wait |
| 1062 | Service not started | Confirm desired state, triggers and previous error |
| 1066 | Service-specific error | ServiceSpecificExitCode + vendor docs |
| 1067 | Process terminated unexpectedly | Preserve error, Application logs and recovery status |
| 1068 | Dependency service/group failed | Required service and earlier event |
| 1069 | Service logon failure | Account, credential lifecycle, applicable user rights |
| 1072 | Marked for deletion | Close management handles, stop named service, verify deletion; reboot only approved if required |
| 1073 | Service already exists | Do not overwrite; inspect ownership |
| 1075 | Dependency absent or marked for deletion | Check exact required registration and supported installer |
| Running, output stale | Health boundary failed | Fresh actual operation, worker/permissions/destination |
| 7045 but no 4697 | Audit or history gap | Policy at install, channel retention, rights/time |
| Multiple services on PID | Shared host | Avoid ending process; consult host map and per-service evidence |

Error codes are examples, not diagnoses. Use native exit code, SCM state and event/worker evidence together. Do not increase global timeouts, disable protections, modify dependencies or change service account until root cause is identified and approved.

### 11.3 Negative test without disrupting another service

Our earlier lab proved correct fresh work after start, no new writes after stop, service account from actual log line, and startup config restoration. A simple negative test compares one known nonexistent registration with the actual lab registration using read-only queries.

```powershell
$missingName = 'HBDoesNotExist_'+([guid]::NewGuid().ToString('N'))
sc.exe query $missingName
$nativeCode = $LASTEXITCODE
"Native exit code: $nativeCode"
Get-CimInstance Win32_Service -Filter "Name='HBLabHeartbeat'" -ErrorAction Stop |
    Select-Object Name,State,ProcessId
```

Expected native error 1060 for the unused random name. An authorization or provider failure is not equivalent to missing registration. A service-specific negative probe for a real product should use a harmless documented request and separate permission test identities, not alter production ACLs or intentionally cause outages.

**Question:** Priya's report stopped processing, SCM says Running, the previous restart created a new PID and System shows 7036. What is missing? A fresh report outcome, actual service account/permissions, application error and destination checks. Restart history alone is insufficient.

## 12. Lab teardown, verification and next steps

### 12.1 Remove only what this lab created

Before removal run Assert-HBLabRegistration in the original console, then verify trigger list restored empty, recovery restored no action, start mode demand, no dependents; close any tail viewers and Services console. If any identity/hash/path no longer matches, **stop and use the snapshot** rather than guessing. Keep evidence privately if needed; do not clear System/Application/Security history. A read after source removal may lose friendly message formatting; original records remain. If preserving evidence, export the required records first through Chapter 17.

```powershell
if ($labName -ne 'HBLabHeartbeat' -or $labRoot -ne 'C:\HBServiceLab' -or
    $exe -ne 'C:\HBServiceLab\bin\HBHeartbeat.exe') { throw 'Unexpected lab paths' }
$root = Get-Item -LiteralPath $labRoot -Force -ErrorAction Stop
if (-not $root.PSIsContainer -or ($root.Attributes -band [IO.FileAttributes]::ReparsePoint)) {
    throw 'Unexpected lab root'
}
foreach ($dir in @($binDir,$logDir)) {
    $obj = Get-Item -LiteralPath $dir -Force -ErrorAction Stop
    if (-not $obj.PSIsContainer -or ($obj.Attributes -band [IO.FileAttributes]::ReparsePoint)) {
        throw 'Unexpected lab directory'
    }
}
$svc = Get-CimInstance Win32_Service -Filter "Name='HBLabHeartbeat'" -ErrorAction Stop
if (-not $svc -or $svc.PathName -ne $exe -or
    (Get-FileHash -LiteralPath $exe -Algorithm SHA256 -ErrorAction Stop).Hash -ne $exeHash) {
    throw 'Registration or binary changed'
}
$ctl = Get-Service -Name $labName -ErrorAction Stop
try {
    if ($ctl.DependentServices.Count -ne 0) { throw 'Unexpected service dependencies' }
    if ($ctl.Status -ne 'Stopped') {
        Stop-Service -Name $labName -ErrorAction Stop
        $ctl.WaitForStatus([ServiceProcess.ServiceControllerStatus]::Stopped,[TimeSpan]::FromSeconds(30))
    }
} finally { $ctl.Dispose() }
sc.exe delete $labName
if ($LASTEXITCODE -ne 0) { throw 'Delete failed; inspect before file removal' }
$limit = [Diagnostics.Stopwatch]::StartNew()
do {
    $remaining = Get-CimInstance Win32_Service -Filter "Name='HBLabHeartbeat'" -ErrorAction Stop
    if (-not $remaining) { break }
    Start-Sleep -Seconds 1
} while ($limit.Elapsed.TotalSeconds -lt 20)
if ($remaining) { throw 'Still registered/marked for deletion; close handles and inspect' }
Get-CimInstance Win32_Process -Filter "Name='HBHeartbeat.exe'" -ErrorAction Stop |
    Select-Object ProcessId,ExecutablePath
```

Do not proceed if the lab process still exists, any recovery restart is queued, or registration state is unclear. DeleteService can mark for deletion until outstanding handles close; no registry deletion workaround. Use snapshot if necessary.

```powershell
# Verify no lab process and no other unexpected process with this distinctive image name.
if (Get-CimInstance Win32_Process -Filter "Name='HBHeartbeat.exe'" -ErrorAction Stop) {
    throw 'Process still exists; inspect before cleanup'
}
if ([Diagnostics.EventLog]::SourceExists($labName)) {
    if ([Diagnostics.EventLog]::LogNameFromSourceName($labName,'.') -ne 'Application') {
        throw 'Event source changed'
    }
    Remove-EventLog -Source $labName -ErrorAction Stop
}
# Check exact expected children; do not recursively delete an unknown tree.
$top = @(Get-ChildItem -LiteralPath $labRoot -Force -ErrorAction Stop)
if ($top.Count -ne 2 -or ($top | Where-Object {
    $_.Name -notin @('bin','logs') -or -not $_.PSIsContainer -or
    ($_.Attributes -band [IO.FileAttributes]::ReparsePoint)
})) { throw 'Unexpected top-level content' }
$bins = @(Get-ChildItem -LiteralPath $binDir -Force -ErrorAction Stop)
$logs = @(Get-ChildItem -LiteralPath $logDir -Force -ErrorAction Stop)
if ($bins.Count -ne 1 -or $bins[0].Name -ne 'HBHeartbeat.exe' -or
    (($bins + $logs) | Where-Object {
        $_.PSIsContainer -or ($_.Attributes -band [IO.FileAttributes]::ReparsePoint)
    }) -or ($logs | Where-Object { $_.Name -notin @('heartbeat.log','heartbeat.previous.log') })) {
    throw 'Unexpected files; retain and inspect'
}
foreach ($f in ($bins + $logs)) { Remove-Item -LiteralPath $f.FullName -ErrorAction Stop }
Remove-Item -LiteralPath $binDir,$logDir -ErrorAction Stop
Remove-Item -LiteralPath $labRoot -ErrorAction Stop
Test-Path -LiteralPath $labRoot
Get-CimInstance Win32_Service -Filter "Name='HBLabHeartbeat'" -ErrorAction Stop
[Diagnostics.EventLog]::SourceExists($labName)
```

Expected False for path/source, no service. If compiled assembly remains locked by the PowerShell compiler/host, close the relevant original host and inspect exact paths/hash from recorded evidence before approved cleanup, or revert snapshot. Partial failure requires inspection or snapshot rollback, not blindly rerunning the original create script. No system service or network settings were changed. If optional audit policy was changed, compare both flags with recorded original.

### 12.2 Acceptance checklist

| Acceptance item | Evidence to capture |
|---|---|
| Distinguished service/daemon, process, scheduled task | Explain own/shared process, session, SCM ownership |
| Read actual configuration | qc, Win32_Service, status, startup, trigger, recovery and account |
| Mapped runtime process | Current PID, creation time, actual executable and host/service mapping |
| Explained security layers | SCM ACL, logon right, token/SID, file/remote authorization |
| Built and registered own-process lab | Source, hash, protected path, demand-start, LocalService, SID type |
| Verified start/stop and work | Actual Running plus two fresh heartbeats; stopped means no new writes |
| Restored exact config | Original demand start, empty triggers and recovery baseline |
| Tested optional recovery | One verified own-process failure, bounded restart and fresh result, or explicitly skipped |
| Verified logging | SCM events where present, application records, file/rotation, policy-dependent Security event |
| Teardown | Absent only created service and source/folders; retained logs |

**Lab status:** static writing only. No Windows VM was available for the current expansion. Expected output is illustrative, including compilation, service logon, service SID ACL, recovery, EventLog and cleanup results. Capture real results before marking this validated.

### 12.3 Official references and next chapter

- [Service control manager](https://learn.microsoft.com/en-us/windows/win32/services/service-control-manager) · [Service startup](https://learn.microsoft.com/en-us/windows/win32/services/service-startup) · [ServiceMain](https://learn.microsoft.com/en-us/windows/win32/services/service-servicemain-function) · [Service control handler](https://learn.microsoft.com/en-us/windows/win32/services/service-control-handler-function) · [Service functions](https://learn.microsoft.com/en-us/windows/win32/services/service-functions)
- [Win32_Service](https://learn.microsoft.com/en-us/windows/win32/cimwin32prov/win32-service) · [SC config](https://learn.microsoft.com/en-us/windows-server/administration/windows-commands/sc-config) · [SC query](https://learn.microsoft.com/en-us/windows-server/administration/windows-commands/sc-query) · [SC delete](https://learn.microsoft.com/en-us/windows-server/administration/windows-commands/sc-delete) · [New-Service Windows PowerShell 5.1](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.management/new-service?view=powershell-5.1)
- [Service user accounts](https://learn.microsoft.com/en-us/windows/win32/services/service-user-accounts) · [Service security and access rights](https://learn.microsoft.com/en-us/windows/win32/services/service-security-and-access-rights) · [SERVICE_SID_INFO](https://learn.microsoft.com/en-us/windows/win32/api/winsvc/ns-winsvc-service_sid_info)
- [Service trigger events](https://learn.microsoft.com/en-us/windows/win32/services/service-trigger-events) · [Failure actions](https://learn.microsoft.com/en-us/windows/win32/api/winsvc/ns-winsvc-service_failure_actionsa) · [Non-crash flag](https://learn.microsoft.com/en-us/windows/win32/api/winsvc/ns-winsvc-service_failure_actions_flag) · [SC failure](https://learn.microsoft.com/en-us/previous-versions/windows/it-pro/windows-server-2012-r2-and-2012/cc742019(v=ws.11))
- [.NET Framework Windows services](https://learn.microsoft.com/en-us/dotnet/framework/windows-services/) · [Add-Type Windows PowerShell 5.1](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.utility/add-type?view=powershell-5.1) · [Logging service information](https://learn.microsoft.com/en-us/dotnet/framework/windows-services/how-to-log-information-about-services)
- [Security 4697](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/event-4697) · [Advanced audit policy](https://learn.microsoft.com/en-us/windows-server/identity/ad-ds/plan/security-best-practices/advanced-audit-policy-configuration)

**Next:** [06 Task Scheduler](../../scheduled-tasks/docs/scheduled-tasks-complete.md). The service kept doing work while the system controlled its lifecycle. A scheduled task instead asks Task Scheduler to start a program at a defined trigger and under a defined principal, with different status, history, run-instance and exit-code semantics.

[Numbered Chapter 05 guide](../../05-services/README.md) · [Windows course map](../../overview/docs/overview-complete.md#reading-order)
