# Windows Registry — From configuration database to verified application behavior

**Chapter 07 — Registry**

[← 06 Task Scheduler](../../scheduled-tasks/docs/scheduled-tasks-complete.md) · [Course map](../../overview/docs/overview-complete.md#reading-order) · [08 Storage, file systems and SMB →](../../storage/docs/storage-complete.md)

> **Status:** expanded writing pass · Windows 11 and Windows Server 2022/2025, x64 · examples use Windows PowerShell 5.1 unless indicated · live Windows validation pending.

Priya's report service reads a configuration setting that says "30 seconds", but the application continues to use 60 seconds after an administrator changes it. The administrator sees the new number in Registry Editor. Which program read it? Which account and registry view did it use? Was the value a number or a string? Did it cache the old data? Was the change written to disk, did the audit policy record it, and will a policy refresh overwrite it?

We will build a harmless report-configuration key, inspect it with each major interface, read and update its typed values, demonstrate an application that reloads configuration, and prove who changed a narrowly audited test value. The [07.01 implementation project](registry-implementation.md) then builds a Win32 change watcher, compares explicit 32/64-bit views, and performs a binary hive recovery drill.

## Contents

| Part | Subject |
|---|---|
| [1 · Registry architecture](#1-registry-architecture) | Database, Configuration Manager, handles, in-memory and on-disk lifecycle |
| [2 · Namespace, hives and views](#2-namespace-hives-and-views) | Root mappings, hive files, user profile, control sets, WOW64 and virtualization |
| [3 · Keys and typed values](#3-keys-and-typed-values) | Types, raw and expanded data, absent/default, timestamps |
| [4 · Terminal with reg.exe](#4-terminal-with-regexe) | Help, lookup, filtering, editing, copy, compare and backup commands |
| [5 · PowerShell Registry provider](#5-powershell-registry-provider) | Items vs properties, typed objects, filtering, create/update/delete and comparison |
| [6 · Identity and access checks](#6-identity-and-access-checks) | DACL, SACL, inherited access, permitted rights and controlled test |
| [7 · Application configuration and changes](#7-application-configuration-and-changes) | Real reader, caching, reload, key ownership, service/task context |
| [8 · Auditing and observation](#8-auditing-and-observation) | Event generation, SACL, auditpol, 4657 lab, Procmon and Sysmon |
| [9 · Windows components and configuration owners](#9-windows-components-and-configuration-owners) | Service, startup, policy, networking, certificates and supported interfaces |
| [10 · Backup, migration and rollback](#10-backup-migration-and-rollback) | Typed snapshot, .reg vs binary hive, compare, exact restore |
| [11 · Administration, troubleshooting and security](#11-administration-troubleshooting-and-security) | Inventory, remote boundaries, defensive review and escalation |
| [12 · Cleanup, validation and next step](#12-cleanup-validation-and-next-step) | Remove only lab resources, acceptance and linked reading |

**Prerequisites:** Disposable VM with console and snapshot. Use your ordinary account for Parts 1–7 and 10. Keep a separate elevated console for the optional audit and advanced HKLM labs. Do not modify existing machine, profile, security, startup or service keys. Run each code block in order in the stated console; retain the variables and evidence. If a guard fails or scope is unclear, stop and use the disposable snapshot. The books on [PowerShell objects and pipeline](../../powershell/docs/powershell-complete.md), [security descriptors and access checks](../../accounts/docs/accounts-complete.md#6-security-descriptors-acls-and-access-checks), [services](../../services/docs/services-complete.md), and [Task Scheduler](../../scheduled-tasks/docs/scheduled-tasks-complete.md) are the prior reading. Active Directory, GPO and logging are later topics, not prerequisites.

## 1. Registry architecture

### 1.1 Why Windows has a registry

The registry is a hierarchical database of configuration, not a single settings file, process, Windows service, event log, or list of running applications. Programs can also use JSON, XML, databases, environment variables, service APIs or their own files. An entry in the registry is data; a program must interpret it. A driver, service, desktop application, policy agent or user profile component may read the same database but own different parts.

| Linux analogy | Windows registry concept | Important difference |
|---|---|---|
| /etc/app.conf | HKLM application configuration | Database values have explicit types; application may use files instead |
| ~/.config/app | HKCU application configuration | User hive must be available for that identity |
| stat | RegQueryInfoKey | Registry last-write is key metadata rather than a separate timestamp for each value |
| cat / grep | reg query / PowerShell provider and object filters | Values have name, type and data; text formatting can hide type |
| chmod / getfacl | Registry key DACL / Get-Acl | Rights apply to registry keys, not their backing files |
| inotify | RegNotifyChangeKeyValue | Re-read affected state; it is not a complete event history |
| auditd | Audit Registry and matching SACL, optional Sysmon | Both source policy and actual write matter |

A change to Linux configuration may require an application reload. Registry changes also have no general "apply immediately" guarantee.

### 1.2 The request path from user process to kernel

```mermaid
flowchart TD
    T["regedit, reg.exe, script or application"] --> A["Win32 Registry API / .NET RegistryKey"]
    A --> U["User-mode API and native system call"]
    U --> C["Kernel Configuration Manager"]
    O["Process or thread security token"] --> S["Object access check / key handle"]
    C --> S
    S -->|Granted| M["In-memory key/value state"]
    S -->|Denied| E["Access denied or other error"]
    M --> W["Dirty hive state and lazy write"]
    W --> L["Hive recovery log and backing hive"]
    M --> N["Optional change notification to registered watcher"]
    S --> Q["Audit decision, if policy and SACL match"]
    Q --> V["Security Event Log"]
```

The public Win32 API in the registry function family is the contract software should use. The kernel's Configuration Manager implements the registry namespace and objects; the native API includes operations such as NtOpenKey, NtQueryValueKey and NtSetValueKey. The precise DLL forwarding and internal structures are Windows-version implementation details, not required knowledge for writing a client.

The Object Manager [kernel object naming and handle infrastructure] and security mechanism mediate handles. A key handle is an open reference, not a string path. It can carry a granted access mask. Microsoft documents access checks for particular APIs; some check the requested access on the handle, others check the security descriptor of the key. Do not assume a DACL edit invalidates all already-open handles or that all operations have identical access rules.

### 1.3 Open, read, set, close and result

```mermaid
sequenceDiagram
    participant App as Application
    participant API as Registry API
    participant CM as Configuration Manager
    participant Hive as Hive state
    App->>API: Open key and request read rights
    API->>CM: Resolve identity, path and view
    CM-->>App: Handle or error
    App->>API: Query value by name
    API->>Hive: Retrieve type and bytes
    Hive-->>App: Current data or missing value
    App->>App: Validate, apply or use documented default
    App->>API: Close key handle
```

| API | Purpose |
|---|---|
| RegOpenKeyExW | Open existing key; select desired rights and view |
| RegCreateKeyExW | Open or create; return disposition to distinguish the two |
| RegGetValueW / RegQueryValueExW | Read value, type and length; handle missing, malformed or unexpectedly sized data |
| RegSetValueExW | Set typed data with explicit byte count and encoding |
| RegEnumKeyExW / RegEnumValueW | Enumerate names and metadata; enumeration may race concurrent mutations |
| RegDeleteValueW / RegDeleteKeyExW | Delete value or key with no child keys respectively |
| RegQueryInfoKeyW | Query counts, maximum sizes and key last-write timestamp |
| RegCloseKey | Release opened handle |
| RegNotifyChangeKeyValue | Request notification of specific classes of change |
| RegFlushKey | Force persistence of the hive containing the key; expensive, not ordinary per-write logging |

Use Unicode APIs for new native applications. They return a status rather than rely universally on GetLastError. Common results: 0 (success), 2 (not found), 5 (access denied), 234 (more data; resize and retry). Verify installed help and docs for the particular API. Part 07.01 shows code calling the exact Win32 functions.

### 1.4 Hives, bins, cells and recovery logs

A hive is a logical group with supporting storage. Persisted hives are structured databases. Common hive formats use a base block identifying the file, groups of storage blocks called bins, and variable-size cells for structures such as key nodes, value records, lists, security descriptors and data. The binary names/offsets in a particular Windows implementation are an internal format, not an API contract. Do not edit the backing bytes with a text or hex editor.

```mermaid
flowchart LR
    K["Logical key"] --> KN["Key node and child/value references"]
    KN --> V["Value record: name, type, data reference"]
    KN --> ACL["Security descriptor reference"]
    V --> D["Inline or referenced value bytes"]
    B["Hive base block and bins"] --> KN
    B --> V
    B --> ACL
    B --> D
```

A common disk signature is `regf`; hive bins are associated with `hbin` blocks. A logical registry value need not reside at a fixed physical offset. The registry manages allocated/free space and updates records, so deleted entries or slack may persist in a copy; they do **not** prove a current setting. See [Registry hives](https://learn.microsoft.com/en-us/windows/win32/sysinfo/registry-hives) and [registry files](https://learn.microsoft.com/en-us/windows/win32/sysinfo/registry-files). In [Chapter 21](../../forensics/docs/forensics-complete.md), evidence acquisition is different from application configuration.

Hives may have supporting files such as `.LOG1` and `.LOG2`. They participate in recovery of a consistent on-disk hive. They are not a chronological audit log, not a guaranteed full history, and do not generally establish the operator. Some registry operations support transactional APIs (KTM [Kernel Transaction Manager]); this is different from the hive's own recovery mechanism. Do not design a new application around a multi-key transaction without documented support for the target build; ordinary calls do not make a group of writes atomic.

### 1.5 Visibility, durability and shutdown

```mermaid
stateDiagram-v2
    [*] --> Open
    Open --> Updated: Successful value write
    Updated --> Visible: Other caller reads changed state
    Visible --> Persisted: Lazy flush or supported flush
    Persisted --> Visible: Read current state
    Updated --> [*]: Handle closes
    Persisted --> [*]: Shutdown or unload
```

A successful write makes new data available through the registry API; it does not guarantee a particular instant of disk persistence or that a consumer applied it. RegCloseKey releases a handle; the system can delay actual disk writes. RegFlushKey blocks and can flush more than the one value; never poll by flushing. The application must separately handle its own crash-consistency, acknowledgement and reload contract. A hive marked volatile (e.g., created with REG_OPTION_VOLATILE) is not saved as ordinary persistent state. Closing, user logoff, reboot and snapshot restore are different lifecycle boundaries.

**Check:** A write succeeds and Procmon captures RegSetValue. Does that prove the next boot will use the new configuration? No: persistence, policy, identity and application interpretation are separate.

## 2. Namespace, hives and views

### 2.1 Root names and native paths

Registry names are case-insensitive; distinct spelled values differing only by capitalization are not separate. Keys are separated by backslash, and value names belong to the key; the value is not a child key. Native paths in telemetry often differ from displayed Win32 root aliases.

| Predefined root | Meaning | Native or logical mapping |
|---|---|---|
| HKLM / HKEY_LOCAL_MACHINE | Machine-wide state | \REGISTRY\MACHINE |
| HKU / HKEY_USERS | Profiles currently loaded and system contexts | \REGISTRY\USER |
| HKCU / HKEY_CURRENT_USER | User context of caller, with API/impersonation nuance | Generally `HKU\<user SID>` |
| HKCR / HKEY_CLASSES_ROOT | Merged machine and user classes | HKLM\Software\Classes plus HKCU\Software\Classes |
| HKCC / HKEY_CURRENT_CONFIG | Current hardware profile | HKLM\SYSTEM\CurrentControlSet\Hardware Profiles\Current |
| HKEY_PERFORMANCE_DATA | Dynamic performance data interface | Not a normal persistent configuration hive |

```mermaid
flowchart TD
    N["Native registry namespace"] --> M["MACHINE (HKLM)"]
    N --> U["USER (HKU)"]
    M --> SYS["SYSTEM"]
    M --> SOFT["SOFTWARE"]
    M --> PROT["Protected SAM / SECURITY"]
    U --> SID["Loaded user SID"]
    U --> DEF[".DEFAULT"]
    SID --> CU["HKCU view"]
    SOFT --> MC["Machine Classes"]
    CU --> UC["User Classes"]
    MC --> CR["Merged HKCR"]
    UC --> CR
    SYS --> CC["Current hardware profile (HKCC)"]
```

HKCR is not a reliable source for determining which origin supplied an entry; inspect both contexts without editing. Services impersonating [temporarily acting as] a user should use documented token-aware APIs such as RegOpenCurrentUser and RegOpenUserClassesRoot, with the appropriate profile loaded. Predefined HKCU handles can be cached for a process; they are not a universal way to access any arbitrary user.

### 2.2 File-to-hive mapping and profiles

| Registry branch | Common backing file or origin |
|---|---|
| HKLM\SYSTEM | %SystemRoot%\System32\Config\SYSTEM |
| HKLM\SOFTWARE | %SystemRoot%\System32\Config\SOFTWARE |
| HKLM\SAM and HKLM\SECURITY | SAM and SECURITY hives; protected data, use account/security administration APIs |
| HKU\.DEFAULT | %SystemRoot%\System32\Config\DEFAULT; system/default desktop context, **not** C:\Users\Default |
| `HKU\<SID>` | That user's NTUSER.DAT in their profile |
| `HKU\<SID>_Classes` | Commonly AppData\Local\Microsoft\Windows\UsrClass.dat |
| HKLM\HARDWARE | Volatile hardware data generated during boot; no normal persisted HARDWARE file |
| HKLM\BCD00000000 (where present) | Boot Configuration Data view; administer with supported BCD tools |

Check actual profile and root using read-only commands. Do not open or export protected SAM/SECURITY hives or another user's data.

```powershell
whoami.exe /user
$me = [Security.Principal.WindowsIdentity]::GetCurrent()
$mySid = $me.User.Value
Get-PSDrive -PSProvider Registry
Get-ChildItem -LiteralPath 'Registry::HKEY_USERS' | Select-Object PSChildName
Get-CimInstance Win32_UserProfile -Filter "SID='$mySid'" |
    Select-Object SID, LocalPath, Loaded, Special
$me.Dispose()
```

HKU listing shows loaded hives visible to this identity, not all local accounts. A signed-in user's specific class file can be separate. A service, another logon session or a scheduled task running as a different user can see different HKCU. Do not infer the owner from the displayed folder alone. Profiles can be absent, unloaded or loaded temporarily; check the workload's actual context.

### 2.3 Boot and numbered control sets

```powershell
$selection = Get-ItemProperty -LiteralPath 'HKLM:\SYSTEM\Select'
$selection | Select-Object Current, Default, Failed, LastKnownGood
$active = 'ControlSet{0:D3}' -f [int]$selection.Current
Get-Item -LiteralPath ("HKLM:\SYSTEM\" + $active)
Get-Item -LiteralPath 'HKLM:\SYSTEM\CurrentControlSet'
```

A control set holds system configuration such as services and drivers. CurrentControlSet exposes the currently selected numbered control set in a running OS. Offline SYSTEM analysis must interpret Select\Current and the relevant numbered keys; it cannot assume the live alias exists in a mounted copy. Default, Failed and LastKnownGood fields are boot-selection metadata where present; do not treat LastKnownGood as a universal rollback feature on modern systems. Do not edit these keys to test boot.

See [internals](../../internals/docs/internals-complete.md) for boot and [service configuration](../../services/docs/services-complete.md#33-where-configuration-lives) for the SCM [Service Control Manager] database.

### 2.4 WOW64 redirection, shared keys and historical reflection

On x64, an x86 process usually uses a 32-bit logical view for redirected keys, while an x64 process uses the 64-bit view. A registry view is selected at the API boundary; physical names like Wow6432Node are managed by the system. Do not construct them yourself. Some paths are shared; both views may be the same physical key. Registry reflection applied historically to selected keys on older Windows versions; modern Windows does not mirror all redirected keys.

```mermaid
flowchart TD
    A["x86 process"] --> X["Default 32-bit view"]
    B["x64 process"] --> Y["Default 64-bit view"]
    A -->|Explicit 64-bit selection| Y
    B -->|Explicit 32-bit selection| X
    X --> W["32-bit data for redirected path"]
    Y --> V["64-bit data for redirected path"]
    X --> S["Shared data for shared path"]
    Y --> S
```

```powershell
[pscustomobject]@{
    OS64 = [Environment]::Is64BitOperatingSystem
    Process64 = [Environment]::Is64BitProcess
    PowerShell = $PSVersionTable.PSVersion.ToString()
}
reg.exe query 'HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall' /reg:64
reg.exe query 'HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall' /reg:32
```

These inventory entries are not a complete software list. A key missing in one view may be normal. The main lab uses ordinary HKCU\Software, which is generally shared on Windows 11 x64 outside affected special subkeys. Do not expect different data merely because you added /reg:32. The [explicit view lab](registry-implementation.md#2-explicit-32-bit-and-64-bit-view-experiment) uses a private HKLM\Software subkey in both redirected views. Check [registry keys affected by WOW64](https://learn.microsoft.com/en-us/windows/win32/winprog64/shared-registry-keys) for exact path/OS exceptions.

### 2.5 Virtualization is not WOW64

```mermaid
flowchart LR
    P["Eligible legacy app"] --> R["Attempt registry write"]
    R --> A{"Actual destination writable?"}
    A -->|Yes| G["Ordinary registry data"]
    A -->|Denied and virtualization eligible| V["Per-user VirtualStore"]
    A -->|Denied and not eligible| F["Access denied"]
    V --> C["Eligible caller can read merged virtualized view"]
```

Registry virtualization is a compatibility behavior for certain older, interactive, 32-bit processes, typically without an appropriate requestedExecutionLevel manifest. It can reroute a denied write to specific eligible parts of HKLM\Software into `HKU\<SID>_Classes\VirtualStore\Machine\Software`. It is not the same as WOW64 view selection, UAC elevation or an ordinary ACL grant. Services, 64-bit processes, kernel code and other excluded applications cannot rely on it. Use the supported app configuration path and explicit identity/view; never turn virtualization on to bypass an access failure.

## 3. Keys and typed values

### 3.1 A value is a named, typed payload

| Name | Numeric type | Representation and usual use |
|---|---:|---|
| REG_NONE | 0 | No defined interpretation; arbitrary bytes |
| REG_SZ | 1 | String, commonly UTF-16 in Unicode APIs |
| REG_EXPAND_SZ | 2 | String containing references such as %SystemRoot%; optionally expand at read |
| REG_BINARY | 3 | Raw bytes; schema belongs to writer |
| REG_DWORD | 4 | Four-byte little-endian integer |
| REG_DWORD_BIG_ENDIAN | 5 | Four-byte big-endian integer; uncommon |
| REG_LINK | 6 | Unicode symbolic-link target; special handling, not an ordinary application string |
| REG_MULTI_SZ | 7 | Strings separated by NUL, with terminating empty string |
| REG_RESOURCE_LIST | 8 | Resource list used by low-level system components |
| REG_FULL_RESOURCE_DESCRIPTOR | 9 | System resource descriptor |
| REG_RESOURCE_REQUIREMENTS_LIST | 10 | Hardware resource requirements structure |
| REG_QWORD | 11 | Eight-byte little-endian integer |

REG_DWORD_LITTLE_ENDIAN and REG_QWORD_LITTLE_ENDIAN are alias constants. The API defines storage, not meaning: a DWORD may be flags, a count, timeout or boolean by the application's contract. .NET maps DWORD/QWORD to signed CLR integers; preserve bit patterns if interpreting unsigned. Avoid guessing a format for values owned by another product. See [registry value types](https://learn.microsoft.com/en-us/windows/win32/sysinfo/registry-value-types).

### 3.2 Absent, unnamed, empty and zero

A key may contain an unnamed default value (zero-length name), displayed as (Default) in regedit. It can be unset, present with an empty string, or another supported type. These are distinct. A missing named value may trigger the application's default, a string "0" may not be accepted as a DWORD 0, and an empty list may differ from no list. Do not replace one with another during backup/restore.

Example configuration contract for this book:

| Value | Type | Data | Rule |
|---|---|---|---|
| IntervalSeconds | DWORD | 30 | Integer 1–3600 |
| ReportDirectory | EXPAND_SZ | %LOCALAPPDATA%\HBReports | Expand at actual consumer identity; no directory creation in demo |
| Formats | MULTI_SZ | csv, json | Both must be strings |
| Schema | QWORD | 1 | Format revision |
| Marker | BINARY | 01 02 FE | Synthetic identifier only |
| Label | SZ | Daily report | Display label |
| unnamed | SZ | Handbook example | Reader does not use it as interval |

### 3.3 Raw, expanded and rendered data

The following ordinary console example does not create the path yet; first we need our own lab key in Part 4. When querying an EXPAND_SZ with .NET, specify RegistryValueOptions.DoNotExpandEnvironmentNames to preserve the raw stored string. Expansion uses the consumer environment. Changing an environment variable does not necessarily update the environment block of running processes.

```powershell
# Example for Part 4's private key after creation:
# $k = Get-Item -LiteralPath $lab
# try {
#     $k.GetValueKind('ReportDirectory')
#     $k.GetValue('ReportDirectory',$null,[Microsoft.Win32.RegistryValueOptions]::DoNotExpandEnvironmentNames)
#     $k.GetValue('ReportDirectory')
# } finally { $k.Dispose() }
```

String termination is a concern for native code: RegQueryValueEx may return strings not properly NUL terminated, and consumers must validate length and termination. The more flexible RegGetValue can enforce type restrictions and handle termination. A shell's rendered text is not a byte-for-byte dump.

### 3.4 Last-write timestamp is on the key

Setting a value normally updates the containing key's last-write time. RegQueryInfoKey supplies a FILETIME [UTC time in 100-nanosecond units since 1601], covering key change metadata rather than each value. It cannot identify the name, process or user responsible. Subkey/metadata changes and multiple writes can complicate interpretation. A registry key is not a filesystem directory: Get-Item may not expose a meaningful LastWriteTime property for it. The [native metadata lab](registry-implementation.md#1-read-key-metadata-and-watch-for-changes) reads this timestamp using the appropriate API.

## 4. Terminal with reg.exe

### 4.1 Discover the command and grammar

reg.exe is a native Windows executable, not a PowerShell cmdlet. Its verbs are query, add, delete, copy, save, restore, load, unload, compare, export, import and flags. Help is available for the specific operation. Output is primarily text and exit codes; PowerShell does not normally throw just because a native program exits nonzero. Check $LASTEXITCODE immediately.

```powershell
Get-Command reg.exe | Select-Object Name,Source
reg.exe /?
reg.exe query /?
reg.exe add /?
reg.exe compare /?
reg.exe export /?
reg.exe flags /?
```

Stable common syntax: `reg.exe query <key> /v <value>`. Quote complete paths with spaces. Shell quoting belongs to the calling shell (cmd uses %VAR%, PowerShell $env:VAR); the declared registry type is independent. Never concatenate untrusted user input into a shell expression or use Invoke-Expression.

### 4.2 Create one disposable configuration key

In the original ordinary 64-bit Windows PowerShell console, run this once. The GUID [globally unique identifier] is the unique name; no existing key is authorized for overwrite. Use exact paths, no wildcard mutations. Make sure the identity and view are known. Save the variables.

```powershell
if (-not [Environment]::Is64BitProcess) { throw 'Use 64-bit Windows PowerShell on the x64 lab VM' }
$labId = 'HBRegistry-' + [guid]::NewGuid().ToString('N')
$rel = "Software\$labId"
$lab = "HKCU:\$rel"
$native = "HKCU\$rel"
$ownerSid = [Security.Principal.WindowsIdentity]::GetCurrent().User.Value
if (Test-Path -LiteralPath $lab -ErrorAction Stop) { throw 'Key exists; do not overwrite' }
New-Item -Path $lab -ErrorAction Stop | Out-Null
function Assert-HBRegistryScope {
    if ($labId -notmatch '^HBRegistry-[0-9a-f]{32}$' -or
        $rel -ne "Software\$labId" -or $lab -ne "HKCU:\$rel" -or $native -ne "HKCU\$rel") {
        throw 'Unexpected lab path'
    }
    if ([Security.Principal.WindowsIdentity]::GetCurrent().User.Value -ne $ownerSid) {
        throw 'Run in original account'
    }
    if (-not (Test-Path -LiteralPath $lab -ErrorAction Stop)) { throw 'Lab missing' }
}
Assert-HBRegistryScope
$lab
```

Add a DWORD using native command, then read it by both name and key. Use /f only after checking scope and the intended value does not exist or after capturing its known before-state; without it the tool may prompt. No general force option on unrelated registry data.

```powershell
reg.exe add $native /v IntervalSeconds /t REG_DWORD /d 30
if ($LASTEXITCODE -ne 0) { throw 'reg add failed' }
reg.exe query $native /v IntervalSeconds
if ($LASTEXITCODE -ne 0) { throw 'reg query failed' }
Get-ItemPropertyValue -LiteralPath $lab -Name IntervalSeconds -ErrorAction Stop
```

Expected (illustrative, not live-captured): `IntervalSeconds  REG_DWORD  0x1e` and decimal 30. The hex notation is rendering; type remains DWORD.

### 4.3 Query and filter

| Flag | Meaning |
|---|---|
| /v Name | Exact named value under key |
| /ve | Unnamed value |
| /s | Traverse subkeys; scope tightly |
| /f Text | Search by pattern, not PowerShell regex |
| /k, /d | Limit /f to key names or value data respectively |
| /c, /e | Case-sensitive or exact match for search |
| /t Type | Return type-matching records |
| /se Separator | Separator when searching/displaying multi-string data as documented |
| /z | Include numeric type in verbose output |
| /reg:32, /reg:64 | Explicit view on supported verbs |
| /? | Installed help |

```powershell
Assert-HBRegistryScope
reg.exe query $native
reg.exe query $native /v IntervalSeconds /z
reg.exe query $native /f Interval /s
reg.exe query $native /t REG_DWORD /s
# Text filter works on displayed output; check command status separately.
$lines = reg.exe query $native
$code = $LASTEXITCODE
if ($code -ne 0) { throw "query failed: $code" }
$lines | Select-String -Pattern '\bREG_DWORD\b'
$lines | Select-String -SimpleMatch 'IntervalSeconds'
```

Select-String is the grep-like text tool; use typed properties rather than split on whitespace to extract arbitrary registry data. Search result exit code may reflect absent matches/error, not simply empty output. Avoid recursively dumping broad hives, which may be large and include private data.

### 4.4 Add, change and delete precisely

```powershell
Assert-HBRegistryScope
reg.exe add $native /v Label /t REG_SZ /d 'Daily report'
if ($LASTEXITCODE -ne 0) { throw 'Label creation failed' }
reg.exe add $native /ve /t REG_SZ /d 'Handbook example'
if ($LASTEXITCODE -ne 0) { throw 'Default value creation failed' }
reg.exe add $native /v Marker /t REG_BINARY /d 0102FE
if ($LASTEXITCODE -ne 0) { throw 'Binary creation failed' }
reg.exe add $native /v Formats /t REG_MULTI_SZ /s '|' /d 'csv|json'
if ($LASTEXITCODE -ne 0) { throw 'Multi-string creation failed' }
reg.exe query $native /ve
reg.exe query $native /v Marker
reg.exe query $native /v Formats
```

| Add flag | Use |
|---|---|
| /v or /ve | Named or unnamed value; omit both to create key |
| /t | Registry type; default is string if omitted |
| /d | Data; quote spaces and shell metacharacters, use valid representation for type |
| /s | Custom MULTI_SZ delimiter for add (not recursion as in query) |
| /f | Do not ask before overwriting; require explicit before-state and scope |
| /reg:32 or /reg:64 | Select view when supported |

EXPAND_SZ commands are sensitive to shell expansion. PowerShell single quotes retain literal `%LOCALAPPDATA%`; cmd.exe has different percent-variable expansion rules. We will use .NET/PowerShell typed creation to avoid quoting confusion. REG_QWORD input support can vary with native tool version; the typed API is preferable for exact 64-bit values. Check installed help.

Delete a synthetic value only, not the key.

```powershell
Assert-HBRegistryScope
reg.exe add $native /v Throwaway /t REG_SZ /d 'delete this only'
if ($LASTEXITCODE -ne 0) { throw 'Create failed' }
reg.exe delete $native /v Throwaway /f
if ($LASTEXITCODE -ne 0) { throw 'Delete failed' }
$k = Get-Item -LiteralPath $lab -ErrorAction Stop
try {
    if ($k.GetValueNames() -contains 'Throwaway') { throw 'Still present' }
} finally { $k.Dispose() }
```

reg delete /ve deletes unnamed data; /va deletes all values in a key; omitting value selectors can delete the key and subtree. Treat the last two as dangerous on existing data; do not run them outside narrowly planned recovery of your own disposable tree. /f suppresses confirmation, not permission checks.

### 4.5 Copy and compare without confusing result codes

We will make and compare a separate child-free copy at a sibling name. No overwrite. reg compare codes are special (0 identical, 1 operation failed, 2 differences). Native status should not be treated like a general PowerShell Boolean success.

```powershell
Assert-HBRegistryScope
$copy = "$native-Copy"
$copyPath = "$lab-Copy"
if (Test-Path -LiteralPath $copyPath -ErrorAction Stop) { throw 'Copy already exists' }
reg.exe copy $native $copy /s
if ($LASTEXITCODE -ne 0) { throw 'Copy failed' }
reg.exe compare $native $copy /s /oa
if ($LASTEXITCODE -ne 0) { throw 'Expected matching copy' }
reg.exe add $copy /v IntervalSeconds /t REG_DWORD /d 60 /f
if ($LASTEXITCODE -ne 0) { throw 'Copy change failed' }
reg.exe compare $native $copy /v IntervalSeconds /od
if ($LASTEXITCODE -ne 2) { throw 'Expected a difference' }
```

Flags: copy /s includes child keys; /f permits overwrite; compare /v or /ve checks one value, /s nested keys; /oa all differences/matches, /od differences, /os matches, /on no displayed result. A data comparison is not a security descriptor or last-write comparison. Keep sibling for later cleanup.

### 4.6 Backup verbs and GUI

| Verb | Intended purpose | Risk or limit |
|---|---|---|
| export | Text .reg file for selected branch | Data/configuration merge, not a full ACL/timestamp backup |
| import | Apply .reg file | May create/update/delete according to file; inspect and constrain paths first |
| save | Binary hive file from a key | Requires privileges; file can contain sensitive data |
| restore | Replace values/subkeys under target from hive | Destructive to target; approved recovery only |
| load | Mount saved hive under unused HKLM or HKU mount point | Elevated; do not load production credential hives |
| unload | Unmount explicitly loaded hive | Close handles first; never unload active OS/user hive |
| flags | Inspect or set documented key flags, e.g. virtualization-related flags where supported | Inspect help; don't change flags for normal admin |

For a read-only look at virtualization flags on the disposable key, run `reg.exe flags $native query /reg:64`. If the verb or path is unsupported, note the native result and consult installed help. DONT_VIRTUALIZE, DONT_SILENT_FAIL and RECURSE_FLAG relate to legacy virtualization behavior; setting them is not ordinary configuration administration.

Syntax map (the placeholders are not commands to execute against arbitrary paths):

| Verb | Local syntax | Option notes |
|---|---|---|
| export | `reg export <key> <file.reg> [/y]` | /y overwrites existing file; use new file and explicit view context |
| import | `reg import <file.reg> [/reg:32 or /reg:64]` | Applies reviewed file; no preview/transaction guarantee |
| save | `reg save <key> <file.hiv> [/y]` | /y overwrites backup; use a new filename |
| restore | `reg restore <key> <file.hiv>` | Target already exists, replaces content; no general dry-run |
| load | `reg load <unused-mount-key> <file.hiv>` | Unused HKLM/HKU mount; check actual supporting privileges |
| unload | `reg unload <previous-mount-key>` | Close all handles and confirm exact mount before removal |

Use `reg.exe <verb> /?` for supported version-specific switches. Arch selection options are verb-specific, not universal.

Part 10 tests .reg export/merge in our lab. 07.01 demonstrates binary hive save/load/restore separately. For GUI, open regedit.exe as the intended identity, navigate to exact displayed path, double-click the value to inspect type/data; right-click key for Permissions and choose File → Export Selected branch. Do not elevate simply to browse HKCU as someone else. The UI can use a different process architecture; verify view if results differ.

## 5. PowerShell Registry provider

### 5.1 Key as item, value as property

```mermaid
flowchart TD
    P["PowerShell command"] --> H["Provider resolution"]
    H --> F["FileSystem provider: files and folders"]
    H --> R["Registry provider: keys and values"]
    R --> A["Get-Item / Get-ChildItem: key objects"]
    R --> B["Get-ItemProperty / Get-ItemPropertyValue: value data"]
    R --> C["Get-Acl: key security descriptor"]
    A --> D[".NET RegistryKey methods"]
    B --> O["PowerShell objects, filter and export"]
```

A provider is an adapter that makes a namespace accessible through PowerShell commands. HKCU: and HKLM: are default PSDrives, not disks. Use `Registry::HKEY_USERS\<SID>` for roots without drives. New-PSDrive -PSProvider Registry -Root can create a drive to a known registry root; Remove-PSDrive removes the mapping, not the key. The provider does not support every filesystem operation.

```powershell
Get-PSProvider Registry | Format-List Name,Capabilities,Drives
Get-PSDrive -PSProvider Registry
Get-Help Get-ItemProperty -Full
Get-Help New-ItemProperty -Full
Get-Command -Noun ItemProperty,ItemPropertyValue,Item
```

### 5.2 Lifecycle of keys and properties

| Operation | Key command | Value command |
|---|---|---|
| List | Get-ChildItem | Get-ItemProperty or enumerate value names |
| Read | Get-Item | Get-ItemPropertyValue |
| Test | Test-Path | RegistryKey.GetValueNames membership |
| Create | New-Item -Path | New-ItemProperty -Name -PropertyType -Value |
| Modify | Not normally Set-Item for named data | Set-ItemProperty -Name -Value |
| Copy | Copy-Item | Copy-ItemProperty |
| Move | Move-Item | Move-ItemProperty |
| Rename | Rename-Item | Rename-ItemProperty |
| Clear | Do not assume Clear-Item is safe | Clear-ItemProperty is not deletion |
| Remove | Remove-Item | Remove-ItemProperty |
| Access | Get-Acl and Set-Acl | Rights on containing key, not individual value |

New-Item -Force can overwrite an existing registry key and its values. Avoid it for existence-safe creation. Use -LiteralPath for existing precise paths, -ErrorAction Stop for catchable cmdlet errors, and -WhatIf with supporting cmdlets only (not native reg). Test-Path does not test existence of a value appended to a key path. -Include/-Exclude/-Filter availability varies by provider, and some switches depend on the path being enumerated; filter structured objects with Where-Object instead.

### 5.3 Typed creation, update and query

```powershell
Assert-HBRegistryScope
New-ItemProperty -LiteralPath $lab -Name ReportDirectory -PropertyType ExpandString -Value '%LOCALAPPDATA%\HBReports' -ErrorAction Stop | Out-Null
New-ItemProperty -LiteralPath $lab -Name Schema -PropertyType QWord -Value ([int64]1) -ErrorAction Stop | Out-Null
New-ItemProperty -LiteralPath $lab -Name TempList -PropertyType MultiString -Value @('C:\Temp','C:\Reports') -ErrorAction Stop | Out-Null
Get-ItemProperty -LiteralPath $lab | Format-List *
Get-ItemPropertyValue -LiteralPath $lab -Name IntervalSeconds -ErrorAction Stop
```

Use Registry provider types String, ExpandString, Binary, DWord, MultiString, QWord and Unknown where supported; .NET has None for REG_NONE. Inspect Get-Help for this version. Do not depend on type inference. Use GetValueKind before changing existing typed data.

```powershell
$keyObject = Get-Item -LiteralPath $lab -ErrorAction Stop
try {
    $keyObject.GetValueKind('IntervalSeconds')
    $keyObject.GetValueKind('ReportDirectory')
    $raw = $keyObject.GetValue('ReportDirectory',$null,
        [Microsoft.Win32.RegistryValueOptions]::DoNotExpandEnvironmentNames)
    $expanded = $keyObject.GetValue('ReportDirectory')
    [pscustomobject]@{Raw=$raw;Expanded=$expanded}
} finally { $keyObject.Dispose() }
```

The provider adds PSPath, PSParentPath, PSChildName, PSDrive and PSProvider metadata to result objects. Those are generally not actual Registry values. For a generic reader, enumerate actual value names rather than drop properties named PS*. A real registry value can use one of those names.

### 5.4 Structured filtering, regex and inventory

Create a function for typed inventory of only an exact authorized key; no automatic recursion or broad data export.

```powershell
function Get-HBRegistryValues {
    [CmdletBinding()]
    param([Parameter(Mandatory)][string]$LiteralPath)
    $key = Get-Item -LiteralPath $LiteralPath -ErrorAction Stop
    try {
        foreach ($name in $key.GetValueNames()) {
            $kind = $key.GetValueKind($name)
            $data = $key.GetValue($name,$null,[Microsoft.Win32.RegistryValueOptions]::DoNotExpandEnvironmentNames)
            [pscustomobject]@{
                Key = $key.Name
                Name = $name
                Type = [string]$kind
                Data = $data
            }
        }
    } finally { $key.Dispose() }
}
$values = @(Get-HBRegistryValues -LiteralPath $lab)
$values | Where-Object Type -eq DWord | Select-Object Name,Data
$values | Where-Object Name -match '^(Interval|Report)' | Sort-Object Name
$values | Group-Object Type | Select-Object Name,Count
$values | Where-Object { $_.Name -eq 'Marker' } |
    Select-Object Name,@{n='Hex';e={ [BitConverter]::ToString([byte[]]$_.Data) }}
```

The caret anchors a regex to the start, parentheses group alternatives, pipe means OR. -match is case-insensitive by default, -cmatch is case-sensitive, -like uses wildcards, -eq exact equality. Filter typed objects first; Format-Table/Format-List are final presentation, not serialization. A generic forensic reader must handle unsupported types and concurrent deletion; this lab owns supported values only. Keep values private; never upload broad inventories.

### 5.5 Property copy, rename, remove and verify

```powershell
Assert-HBRegistryScope
Copy-ItemProperty -LiteralPath $lab -Destination $copyPath -Name ReportDirectory -ErrorAction Stop
Rename-ItemProperty -LiteralPath $lab -Name TempList -NewName ScratchList -ErrorAction Stop
Get-HBRegistryValues -LiteralPath $lab | Where-Object Name -eq ScratchList
Remove-ItemProperty -LiteralPath $lab -Name ScratchList -ErrorAction Stop
$names = @(Get-HBRegistryValues -LiteralPath $lab | Select-Object -ExpandProperty Name)
if ('ScratchList' -in $names) { throw 'Rename/delete verification failed' }
```

Practice key-level operations on new, simple children, independent of the main data. All paths must be absent before creation. If the installed provider disallows a move/rename, record the error and revert the disposable VM rather than proceeding to later cleanup with unknown state.

```powershell
Assert-HBRegistryScope
$sourceKey = "$lab\KeyDemo"
$copiedKey = "$lab\KeyDemoCopy"
$renamedKey = "$lab\KeyDemoRenamed"
$movedKey = "$lab\KeyDemoMoved"
foreach ($p in @($sourceKey,$copiedKey,$renamedKey,$movedKey)) {
    if (Test-Path -LiteralPath $p -ErrorAction Stop) { throw 'Unexpected key demo path' }
}
New-Item -Path $sourceKey -ErrorAction Stop | Out-Null
New-ItemProperty -LiteralPath $sourceKey -Name Note -PropertyType String -Value 'practice' -ErrorAction Stop | Out-Null
Copy-Item -LiteralPath $sourceKey -Destination $copiedKey -ErrorAction Stop
Rename-Item -LiteralPath $copiedKey -NewName KeyDemoRenamed -ErrorAction Stop
Move-Item -LiteralPath $renamedKey -Destination $movedKey -ErrorAction Stop
if ((Test-Path -LiteralPath $copiedKey) -or (Test-Path -LiteralPath $renamedKey)) { throw 'Old path still present' }
Get-ChildItem -LiteralPath $lab | Select-Object PSChildName
foreach ($p in @($sourceKey,$movedKey)) {
    $k = Get-Item -LiteralPath $p -ErrorAction Stop
    try {
        if ($k.SubKeyCount -ne 0 -or $k.ValueCount -ne 1 -or
            $k.GetValueKind('Note') -ne 'String' -or $k.GetValue('Note') -ne 'practice') { throw 'Content differs' }
    } finally { $k.Dispose() }
    Remove-Item -LiteralPath $p -ErrorAction Stop
    if (Test-Path -LiteralPath $p -ErrorAction Stop) { throw 'Cleanup failed' }
}
```

Do not assume rename or move is atomic, especially across keys or views, or that key ACL survives a provider copy. They are change operations. Test policy ownership, destination and existence first. Part 6 uses exact child name for key creation/deletion. The advanced guide shows explicit .NET RegistryView instead of relying on host process bitness.

## 6. Identity and access checks

### 6.1 Key DACL, SACL, owner and requested rights

[Chapter 04](../../accounts/docs/accounts-complete.md#6-security-descriptors-acls-and-access-checks) explains owner, primary group, discretionary ACL (allowed/denied access) and system ACL (auditing and other system controls). Registry security descriptors are attached to keys; values do **not** have independent ACLs. File ACLs on %SystemRoot%\System32\Config protect physical storage, not the access check for each registry request.

```mermaid
flowchart LR
    T["Access token, groups, integrity and privileges"] --> C["Requested KEY_* access"]
    K["Key owner and DACL"] --> C
    C --> D{"Access check"}
    D -->|Granted| H["Open handle / permitted operation"]
    D -->|Denied| F["Failure"]
    C --> A["SACL and audit policy"]
    A --> L["Possible audit record"]
```

| Win32 mask | .NET RegistryRights | Operation |
|---|---|---|
| KEY_QUERY_VALUE 0x1 | QueryValues | Read data |
| KEY_SET_VALUE 0x2 | SetValue | Set/delete value |
| KEY_CREATE_SUB_KEY 0x4 | CreateSubKey | Create child keys |
| KEY_ENUMERATE_SUB_KEYS 0x8 | EnumerateSubKeys | List child keys |
| KEY_NOTIFY 0x10 | Notify | Change notification |
| KEY_CREATE_LINK 0x20 | CreateLink | Reserved/special link use |
| DELETE 0x10000 | Delete | Delete key subject to API rules |
| READ_CONTROL 0x20000 | ReadPermissions | Read descriptor except SACL |
| WRITE_DAC 0x40000 | ChangePermissions | Modify DACL |
| WRITE_OWNER 0x80000 | TakeOwnership | Change owner subject to privilege rules |
| ACCESS_SYSTEM_SECURITY 0x01000000 | API-specific | Access SACL with required privilege |
| KEY_READ / KEY_WRITE / KEY_ALL_ACCESS | ReadKey / WriteKey / FullControl | Composite masks |
| KEY_WOW64_64KEY 0x100 / KEY_WOW64_32KEY 0x200 | RegistryView | Select view, not authorization |

Least required rights: request QueryValues for query, SetValue for write. A read-only query should not request FullControl. Inherited rules and explicit deny must be interpreted according to actual ordered ACL, identity memberships, requested rights and privileges; "deny always wins" is too simple. A mandatory integrity label can also restrict access. Never take ownership of protected keys or turn off controls to diagnose a failure.

### 6.2 Inspect actual key security

```powershell
Assert-HBRegistryScope
$acl = Get-Acl -LiteralPath $lab -ErrorAction Stop
$acl | Select-Object Owner,Group,AreAccessRulesProtected,Sddl
$acl.Access | Select-Object IdentityReference,RegistryRights,AccessControlType,
    IsInherited,InheritanceFlags,PropagationFlags
```

ContainerInherit applies to subkeys; propagation flags determine scope. DACL null vs empty differs (null allows broad access, empty allows no ordinary access), so don't construct a descriptor from an empty template. SACL requires separate privilege; ordinary Get-Acl without -Audit does not establish absence of auditing. SDDL [Security Descriptor Definition Language] is a textual representation; do not paste arbitrary strings over production descriptors.

### 6.3 Controlled permission test

Use a new child under your exact lab key. Temporarily deny original test SID SetValue on that child only. Capture and restore exact access section in finally. Fresh handles test actual permission rather than relying on a default provider request.

```powershell
Assert-HBRegistryScope
$aclPath = "$lab\AclLab"
$aclRel = "$rel\AclLab"
if (Test-Path -LiteralPath $aclPath -ErrorAction Stop) { throw 'ACL key exists' }
New-Item -Path $aclPath -ErrorAction Stop | Out-Null
New-ItemProperty -LiteralPath $aclPath -Name Probe -PropertyType DWord -Value 1 -ErrorAction Stop | Out-Null
$section = [Security.AccessControl.AccessControlSections]::Access
$beforeDacl = (Get-Acl -LiteralPath $aclPath -ErrorAction Stop).GetSecurityDescriptorSddlForm($section)
$sid = [Security.Principal.SecurityIdentifier]::new($ownerSid)
$deny = [Security.AccessControl.RegistryAccessRule]::new(
    $sid,[Security.AccessControl.RegistryRights]::SetValue,
    [Security.AccessControl.InheritanceFlags]::None,
    [Security.AccessControl.PropagationFlags]::None,
    [Security.AccessControl.AccessControlType]::Deny)
function Read-HBProbe {
    $h = [Microsoft.Win32.Registry]::CurrentUser.OpenSubKey($aclRel,$false)
    if ($null -eq $h) { throw 'Probe missing' }
    try { [int]$h.GetValue('Probe') } finally { $h.Dispose() }
}
function Write-HBProbe([int]$Data) {
    $base = [Microsoft.Win32.RegistryKey]::OpenBaseKey(
        [Microsoft.Win32.RegistryHive]::CurrentUser,[Microsoft.Win32.RegistryView]::Registry64)
    $h = $null
    try {
        $h = $base.OpenSubKey($aclRel,[Microsoft.Win32.RegistryKeyPermissionCheck]::ReadWriteSubTree,
            [Security.AccessControl.RegistryRights]::SetValue)
        if ($null -eq $h) { throw 'Probe key missing' }
        $h.SetValue('Probe',$Data,[Microsoft.Win32.RegistryValueKind]::DWord)
    } finally {
        if ($null -ne $h) { $h.Dispose() }
        $base.Dispose()
    }
}
Write-HBProbe 2
if ((Read-HBProbe) -ne 2) { throw 'Pre-test write did not succeed' }
try {
    $a = Get-Acl -LiteralPath $aclPath -ErrorAction Stop
    $a.AddAccessRule($deny)
    Set-Acl -LiteralPath $aclPath -AclObject $a -ErrorAction Stop
    $denied = $false
    try { Write-HBProbe 3 }
    catch {
        $e = $_.Exception
        while ($null -ne $e) {
            if ($e -is [UnauthorizedAccessException] -or $e -is [Security.SecurityException]) { $denied = $true; break }
            $e = $e.InnerException
        }
        if (-not $denied) { throw }
    }
    if (-not $denied -or (Read-HBProbe) -ne 2) { throw 'Expected denied write and unchanged value' }
} finally {
    $a = Get-Acl -LiteralPath $aclPath -ErrorAction Stop
    $a.SetSecurityDescriptorSddlForm($beforeDacl,$section)
    Set-Acl -LiteralPath $aclPath -AclObject $a -ErrorAction Stop
}
if ((Get-Acl -LiteralPath $aclPath).GetSecurityDescriptorSddlForm($section) -ne $beforeDacl) {
    throw 'DACL differs; stop and inspect'
}
Write-HBProbe 4
if ((Read-HBProbe) -ne 4) { throw 'Restored write did not work' }
```

Expected: first write succeeds, second write gets permission error, read still succeeds and remains 2, restored write works. An unrelated error is not a negative pass. If restoration fails, use the disposable snapshot instead of taking ownership/resetting ACLs.

```powershell
Assert-HBRegistryScope
$c = Get-Item -LiteralPath $aclPath -ErrorAction Stop
try {
    if ($c.SubKeyCount -ne 0 -or $c.ValueCount -ne 1 -or $c.GetValueNames()[0] -ne 'Probe') {
        throw 'Unexpected ACL lab content'
    }
} finally { $c.Dispose() }
Remove-ItemProperty -LiteralPath $aclPath -Name Probe -ErrorAction Stop
Remove-Item -LiteralPath $aclPath -ErrorAction Stop
if (Test-Path -LiteralPath $aclPath) { throw 'ACL lab still present' }
```

This is not a test of the open-handle lifetime; each operation reopens. It establishes requested access for that fresh handle. Do not generalize every API from this one example.

### 6.4 Identity and backup privileges

A process with SeBackupPrivilege or SeRestorePrivilege may use specific backup/restore APIs in ways different from ordinary access checks. Privileges have assigned and enabled states; administrator membership is not universal permission. SeSecurityPrivilege is required for protected SACL access. Use `whoami /priv` to inspect; do not enable privileges to bypass ordinary administration. The advanced binary hive exercise is limited to our own data as approved administrator.

## 7. Application configuration and changes

### 7.1 Define a contract and build a reader

The application defines the meaning of IntervalSeconds. Simulate a report scheduler without actually creating tasks, writing reports or looping forever. The reader checks type and range; it does not auto-repair invalid data.

```powershell
function Read-HBReportConfig {
    Assert-HBRegistryScope
    $h = Get-Item -LiteralPath $lab -ErrorAction Stop
    try {
        if ($h.GetValueNames() -notcontains 'IntervalSeconds') {
            $interval = 60
            $origin = 'DocumentedDefault'
        } else {
            if ($h.GetValueKind('IntervalSeconds') -ne [Microsoft.Win32.RegistryValueKind]::DWord) {
                throw 'IntervalSeconds must be DWORD'
            }
            $interval = [int]$h.GetValue('IntervalSeconds')
            $origin = 'Registry'
        }
        if ($interval -lt 1 -or $interval -gt 3600) { throw 'Interval out of range' }
        [pscustomobject]@{
            AtUtc = [DateTimeOffset]::UtcNow
            Sid = [Security.Principal.WindowsIdentity]::GetCurrent().User.Value
            View = '64-bit process default'
            IntervalSeconds = $interval
            Source = $origin
        }
    } finally { $h.Dispose() }
}
$first = Read-HBReportConfig
$first
if ($first.IntervalSeconds -ne 30 -or $first.Source -ne 'Registry') { throw 'Unexpected baseline' }
```

### 7.2 Stored value, active copy and reload

```mermaid
sequenceDiagram
    participant Operator
    participant Reg as Registry
    participant App as Application
    App->>Reg: Read configuration at startup
    Reg-->>App: DWORD 30
    App->>App: Cache 30
    Operator->>Reg: Set DWORD 60
    Reg-->>Operator: Write success
    Note over App: Active cached copy still 30
    App->>Reg: Explicit reload
    Reg-->>App: DWORD 60
    App->>App: Validate and apply 60
```

```powershell
Assert-HBRegistryScope
$activeConfig = Read-HBReportConfig
Set-ItemProperty -LiteralPath $lab -Name IntervalSeconds -Value ([int]60) -ErrorAction Stop
$stored = Get-ItemPropertyValue -LiteralPath $lab -Name IntervalSeconds -ErrorAction Stop
[pscustomobject]@{Stored=$stored;Cached=$activeConfig.IntervalSeconds}
if ($stored -ne 60 -or $activeConfig.IntervalSeconds -ne 30) { throw 'Expected cached difference' }
$activeConfig = Read-HBReportConfig
if ($activeConfig.IntervalSeconds -ne 60) { throw 'Reload failed' }
```

No background process is waiting; the variable represents an application's cached copy. A change notification or app-specific reload command could trigger re-read. Some programs read only on start, watch a different key or apply managed policy. No blanket reboot rule. Prefer supported reload and verify live behavior.

### 7.3 Missing and wrong-type negative controls

```powershell
Assert-HBRegistryScope
$h = Get-Item -LiteralPath $lab -ErrorAction Stop
try {
    if ($h.GetValueKind('IntervalSeconds') -ne 'DWord' -or [int]$h.GetValue('IntervalSeconds') -ne 60) {
        throw 'Unexpected baseline'
    }
} finally { $h.Dispose() }
try {
    Remove-ItemProperty -LiteralPath $lab -Name IntervalSeconds -ErrorAction Stop
    $fallback = Read-HBReportConfig
    if ($fallback.Source -ne 'DocumentedDefault' -or $fallback.IntervalSeconds -ne 60) {
        throw 'Missing-value behavior differs'
    }
    New-ItemProperty -LiteralPath $lab -Name IntervalSeconds -PropertyType String -Value '60' -ErrorAction Stop | Out-Null
    $rejected = $false
    try { $null = Read-HBReportConfig }
    catch {
        if ($_.Exception.Message -eq 'IntervalSeconds must be DWORD') { $rejected = $true } else { throw }
    }
    if (-not $rejected) { throw 'Reader accepted incorrect type' }
} finally {
    Assert-HBRegistryScope
    $h = Get-Item -LiteralPath $lab -ErrorAction Stop
    try { $has = $h.GetValueNames() -contains 'IntervalSeconds' } finally { $h.Dispose() }
    if ($has) { Remove-ItemProperty -LiteralPath $lab -Name IntervalSeconds -ErrorAction Stop }
    New-ItemProperty -LiteralPath $lab -Name IntervalSeconds -PropertyType DWord -Value 30 -ErrorAction Stop | Out-Null
}
$restored = Read-HBReportConfig
if ($restored.IntervalSeconds -ne 30 -or $restored.Source -ne 'Registry') { throw 'Restore failed' }
```

Distinguishes missing, wrong type and numeric data, even when display text is identical. Never delete production config for a test.

### 7.4 Link to services and scheduled tasks

The same code run as LocalService or as another task principal may see another profile context. Machine-wide config needs an approved HKLM path with read access for the worker. Use appropriate mechanisms for secret material, not plaintext Registry values. Don't ACL all HKLM\Software to make one app work.

| Boundary | Inspect |
|---|---|
| Saved service registration | sc.exe qc and Get-CimInstance Win32_Service; [service architecture](../../services/docs/services-complete.md#1-service-architecture) |
| Runtime service identity and PID | [Service process mapping](../../services/docs/services-complete.md#42-map-registrations-to-pids-and-examine-runtime-context) |
| Scheduled task definition and principal | [Task Scheduler identity](../../scheduled-tasks/docs/scheduled-tasks-complete.md#5-task-identity-and-security) |
| Effective user and profile | whoami /user inside actual workload; check loaded profiles |
| Configuration values | Identity, exact key, view, kind and raw data |
| Consumer applying data | Application output or behavior after documented reload |

## 8. Auditing and observation

### 8.1 Where registry evidence originates

```mermaid
flowchart LR
    W["Actual registry operation"] --> K["Kernel registry operation and access checks"]
    K --> A{"Audit Registry + matching SACL?"}
    A -->|Yes| S["Security provider record"]
    S --> E["Security EVTX"]
    K --> P["Procmon capture while running"]
    K --> Y["Sysmon registry filter if installed"]
    Y --> O["Sysmon Operational channel"]
    K --> N["Registered change notification"]
    N --> C["Consumer re-reads state"]
```

Registry is not a logging program. Security auditing is policy based; Procmon observes current activity while capture enabled; Sysmon is a separate driver/service with configuration-dependent events; application logs are separate. Hive recovery logs are not any of those. Event Log stores channel records, retained according to channel policy. Forwarding depends on collector/source permissions; see [17 Logging](../../logging/docs/logging.md#614-registry-value-auditing) and [18 Collection](../../collection/docs/collection-complete.md).

| ID/source | Meaning and conditions |
|---|---|
| Security 4656 | Object handle requested; success/failure if configured and relevant SACL |
| Security 4663 | Actual successful object access using rights; not necessarily value changes |
| Security 4657 | Value created, modified or deleted; needs success Registry audit and Set Value auditing (or relevant global SACL) |
| Security 4658 | Handle closed; Handle Manipulation auditing and other conditions |
| Security 4660 | Object deleted; correlate handle ID with other records |
| Security 4670 | Permissions changed where applicable; not SACL-only change |
| Security 4907 | Object SACL changed under Audit Policy Change |
| Security 4719 | System audit policy changed, separate from key SACL |
| Sysmon 12 | Registry key/value create and delete if matching configuration |
| Sysmon 13 | Registry value set; Details availability/type-dependent |
| Sysmon 14 | Registry key/value rename; includes new name |

An access request does not prove a write. Sysmon does not automatically provide complete old/new data for every type. Broad registry auditing can fill Security channel.

### 8.2 Prepare optional scoped auditing

Disposable VM only. Original ordinary console prints identity and path so a separate elevated administrator targets the user's loaded hive rather than the admin's HKCU.

```powershell
Assert-HBRegistryScope
[pscustomobject]@{Sid=$ownerSid;NativeKey="\REGISTRY\USER\$ownerSid\$rel";RegeditKey="HKEY_USERS\$ownerSid\$rel"}
```

In elevated Windows PowerShell record exact before-state for Registry Success/Failure. Verify GUID against installed output. If GPO manages setting or effective state differs, stop.

```powershell
auditpol.exe /list /subcategory:* /v
auditpol.exe /get '/subcategory:{0CCE921E-69AE-11D9-BED3-505054503030}'
if ($LASTEXITCODE -ne 0) { throw 'Unable to record audit baseline' }
wevtutil.exe gl Security
# Only if recorded Success was disabled:
# auditpol.exe /set '/subcategory:{0CCE921E-69AE-11D9-BED3-505054503030}' /success:enable
auditpol.exe /get '/subcategory:{0CCE921E-69AE-11D9-BED3-505054503030}'
```

Do not touch broad Object Access category, other subcategories or clear logs. Regedit elevated → exact `HKEY_USERS\<owner SID>\Software\HBRegistry-GUID` → Permissions → Advanced → Auditing. Record all existing entries. Add one new explicit Success rule for original test identity, **This key only**, advanced permission **Set Value**. If identical rule already exists, stop or use fresh VM (do not remove existing entries). Record added rule. Do not disable inheritance. Audit section can also be inspected by administrator with Get-Acl -Audit if authorized.

### 8.3 Write a known value and read event XML

Original ordinary console verifies baseline and records UTC start/PID. No other process should alter lab data.

```powershell
Assert-HBRegistryScope
if ((Get-ItemPropertyValue -LiteralPath $lab -Name IntervalSeconds) -ne 30) { throw 'Wrong baseline' }
$changeAt = Get-Date
$writerPid = $PID
Set-ItemProperty -LiteralPath $lab -Name IntervalSeconds -Value ([int]45) -ErrorAction Stop
if ((Get-ItemPropertyValue -LiteralPath $lab -Name IntervalSeconds) -ne 45) { throw 'Write failed' }
[pscustomobject]@{Start=$changeAt.ToString('o');PID=$writerPid;Sid=$ownerSid;NativeKey="\REGISTRY\USER\$ownerSid\$rel"}
```

Separate elevated console, enter only exact printed values. Read named XML fields rather than match localized message.

```powershell
$target = Read-Host 'Exact NativeKey printed by lab'
$expectedSid = Read-Host 'Exact Sid printed by lab'
$expectedPid = [int](Read-Host 'Writer PID printed by lab')
$since = [DateTimeOffset]::Parse((Read-Host 'Start timestamp including offset')).LocalDateTime
$expectedPrefix = "\REGISTRY\USER\$expectedSid\Software\"
if ($expectedSid -notmatch '^S-1-[0-9-]+$' -or
    -not $target.StartsWith($expectedPrefix,[StringComparison]::OrdinalIgnoreCase) -or
    $target.Substring($expectedPrefix.Length) -notmatch '^HBRegistry-[0-9a-f]{32}$' -or
    $since -lt (Get-Date).AddMinutes(-15) -or $since -gt (Get-Date)) { throw 'Unexpected lab target/time' }
$hits = @()
try {
    $records = Get-WinEvent -FilterHashtable @{LogName='Security';Id=4657;StartTime=$since} -ErrorAction Stop
    $hits = @(foreach ($record in $records) {
        [xml]$doc = $record.ToXml()
        $d = @{}
        foreach ($node in $doc.Event.EventData.Data) { $d[[string]$node.Name] = [string]$node.'#text' }
        if ($d.ObjectName -eq $target -and $d.ObjectValueName -eq 'IntervalSeconds' -and
            $d.SubjectUserSid -eq $expectedSid) {
            $proc = if ($d.ProcessId -match '^0x') { [Convert]::ToInt64($d.ProcessId.Substring(2),16) }
                    else { [int64]$d.ProcessId }
            if ($proc -eq $expectedPid) {
                [pscustomobject]@{
                    At=$record.TimeCreated; RecordId=$record.RecordId
                    Sid=$d.SubjectUserSid; LogonId=$d.SubjectLogonId
                    Key=$d.ObjectName; Value=$d.ObjectValueName
                    Operation=$d.OperationType; PID=$proc; Process=$d.ProcessName
                    OldType=$d.OldValueType; Old=$d.OldValue
                    NewType=$d.NewValueType; New=$d.NewValue
                }
            }
        }
    })
} catch {
    if ($_.FullyQualifiedErrorId -notlike 'NoMatchingEventsFound*') { throw }
}
$hits | Format-List
```

Expected: 4657 for IntervalSeconds, writer SID/PID, old DWORD 30/new DWORD 45 (actual rendering may be hex or message-resource tokens). Process ID can be reused; time, logon ID, process name and independent process evidence matter. If no matching event, wait briefly and requery with same start. Do not conclude no write when independent read proves change. Check exact SACL, policy, actor, channel and retention. See [4657 schema](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/event-4657).

### 8.4 Restore audit settings and verify

Elevated administrator removes only the added audit rule via regedit Advanced Auditing and compares original entries/inheritance. If you enabled Registry Success from disabled, restore with `auditpol.exe /set '/subcategory:{0CCE921E-69AE-11D9-BED3-505054503030}' /success:disable`. Otherwise leave enabled. Verify /get and record results. Do not overwrite broader audit policy backup. Failure status remains as before. If uncertain, revert snapshot.

Original ordinary console restores 45 → 30. Audit may remain enabled by separate policy/rules, so not a guaranteed no-event control.

```powershell
Assert-HBRegistryScope
if ((Get-ItemPropertyValue -LiteralPath $lab -Name IntervalSeconds) -ne 45) { throw 'Unexpected state before restore' }
Set-ItemProperty -LiteralPath $lab -Name IntervalSeconds -Value ([int]30) -ErrorAction Stop
Read-HBReportConfig
```

### 8.5 Procmon and Sysmon

Use official signed Sysinternals tools; optional, no download required for core lab. In Procmon start capture off, clear only in-memory capture list in your own session (not event logs), add include filter for distinctive lab GUID path and PID, select registry activity, start, make one Read-HBReportConfig query, stop. Review RegOpenKey, RegQueryValue, RegCloseKey, Result, Detail and optional stack. NAME NOT FOUND may simply be reading a missing value to select a default. Filter paths may show HKU/HKCU differently.

If already running approved Sysmon with matching rule, inspect channel Microsoft-Windows-Sysmon/Operational, filter by IDs 12,13,14 and start time, then parsed TargetObject, Image and ProcessGuid (where present). ProcessGuid correlates with event 1. Sysmon 13 may not include all raw data or previous value. Do not replace global Sysmon configuration. See [Sysinternals guided labs](../../tools/docs/sysinternals.md#2-process-explorer-and-process-monitor-guided-labs) and [Sysmon reference](https://learn.microsoft.com/en-us/sysinternals/downloads/sysmon). The advanced watcher is neither Sysmon nor a retained log.

## 9. Windows components and configuration owners

### 9.1 Configuration ownership before editing

```mermaid
flowchart TD
    U["Admin UI / supported cmdlet or policy"] --> O["Owning service or component"]
    O --> R["Registry and other configuration stores"]
    R --> L["Load or refresh effective setting"]
    G["Group Policy / approved management"] --> O
    L --> X["Runtime behavior"]
    O --> E["Component-specific evidence"]
    R --> A["Registry audit if configured"]
```

A stored setting, effective policy and runtime state are not identical. If a Windows role has an API/control panel, use it rather than writing undocumented values. Settings can be validated, normalized, combined with other stores, refreshed or overwritten. Never use TaskCache editing in place of ScheduledTasks APIs or raw LSA/SAM data in place of account APIs. A direct registry change can be unsupported even if it has a visible effect.

### 9.2 Component directory — inspect, not mutate

Unless marked HKCU these are relative to HKLM. Review only authorized narrow settings, not bulk dumps. Values can vary by build/role. Sensitive branches are concepts, not extraction targets.

| Component | Registry inspection area | Supported interface / independent check |
|---|---|---|
| Service and driver | `SYSTEM\CurrentControlSet\Services\<name>` | sc.exe qc/queryex, Get-Service, Get-CimInstance Win32_Service |
| Task Scheduler | SOFTWARE\Microsoft\Windows NT\CurrentVersion\Schedule\TaskCache | Get-ScheduledTask, Export-ScheduledTask, Operational history |
| Startup | SOFTWARE\Microsoft\Windows\CurrentVersion\Run and RunOnce, both scopes | Autoruns, approved installed programs, process creation evidence |
| Desktop shell | SOFTWARE\Microsoft\Windows NT\CurrentVersion\Winlogon | Managed shell/profile and session behavior |
| File association / COM | HKLM/HKCU Software\Classes, HKCR merged view | Supported default-app settings, COM activation, approved inventory |
| LSA/security authority | SYSTEM\CurrentControlSet\Control\Lsa | Security policy, authentication logs; don't read protected secrets |
| Kerberos configuration | SYSTEM\CurrentControlSet\Control\Lsa\Kerberos\Parameters | klist; DC role and authentication logs |
| Windows Firewall | SOFTWARE\Policies\Microsoft\WindowsFirewall | Get-NetFirewallProfile, Get-NetFirewallRule -PolicyStore ActiveStore |
| Defender | SOFTWARE\Policies\Microsoft\Windows Defender | Get-MpPreference/Get-MpComputerStatus, event 5007 |
| Remote Desktop | SYSTEM\CurrentControlSet\Control\Terminal Server | Approved RDP settings, TermService, listener and firewall |
| PowerShell policy | SOFTWARE\Policies\Microsoft\Windows\PowerShell; Microsoft\PowerShellCore | Get-ExecutionPolicy -List; Operational logging channel |
| Logging | SOFTWARE\Microsoft\Windows\CurrentVersion\WINEVT\Channels | wevtutil gl, Get-WinEvent -ListLog |
| UAC | SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System | Token, integrity level and approved security policy |
| Networking | `SYSTEM\CurrentControlSet\Services\Tcpip\Parameters\Interfaces\<GUID>` | Get-NetIPConfiguration, Get-DnsClientServerAddress, DHCP state |
| User proxy | HKCU Software\Microsoft\Windows\CurrentVersion\Internet Settings | Actual app's proxy policy; netsh winhttp show proxy is separate |
| Certificates | SOFTWARE\Microsoft\SystemCertificates (machine and user scopes) | Cert:\LocalMachine and Cert:\CurrentUser or certutil |
| Installed apps | SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall | App inventory; both views; presence is not execution |
| Windows Update | SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate | Installed configured update service and update event logs |
| Debugger/compatibility configuration | SOFTWARE\Microsoft\Windows NT\CurrentVersion\Image File Execution Options | Approved debugging/compatibility software baseline |
| Device inventory | SYSTEM\CurrentControlSet\Enum\USB / USBSTOR | SetupAPI log, device ID, 6416 if audited; not proof of file transfer |
| Network profiles | SOFTWARE\Microsoft\Windows NT\CurrentVersion\NetworkList\Profiles | Get-NetConnectionProfile and NetworkProfile events |

Read one safe concrete comparison:

```powershell
$serviceKey = 'HKLM:\SYSTEM\CurrentControlSet\Services\W32Time'
if (Test-Path -LiteralPath $serviceKey) {
    Get-ItemProperty -LiteralPath $serviceKey | Select-Object ImagePath,Start,Type,ObjectName
    sc.exe qc W32Time
    Get-CimInstance Win32_Service -Filter "Name='W32Time'" |
        Select-Object Name,PathName,StartMode,StartName,State,ProcessId
}
```

ImagePath may include arguments/environment references; Start is a numeric SCM start type, not current state. SCM is the owner, use Chapter 05 for changes. Similarly use Chapter 06 for tasks: inspect registration, principal, action and actual result instead of raw cache.

### 9.3 Policy, preferences and refresh

```mermaid
flowchart LR
    G["Local or domain policy configuration"] --> C["Client policy extension"]
    C --> R["Managed registry-backed settings"]
    C --> P["Preference values"]
    L["Local edit"] --> R
    L --> P
    R --> E["Effective application policy"]
    P --> E
    T["Next policy refresh"] --> C
```

Administrative Templates commonly write policy-backed registry settings via a client extension; Group Policy Preferences apply configured registry items with Create/Update/Replace/Delete semantics. Policies often target Policies branches; location alone is not proof of the controlling GPO. Preference values can remain after scope removal unless configured to remove them. Don't assume the latest local registry edit wins, or unlink a production GPO just to test. Local policy and domain precedence, scope, filters and extension behavior are addressed in [Chapter 10 Group Policy](../../active-directory/docs/group-policy.md) and [advanced GPO](../../active-directory/docs/group-policy-advanced.md).

```powershell
# Read-only: actual user policy scope; computer scope can require elevation.
gpresult.exe /r /scope:user
# gpresult.exe /r /scope:computer
```

For an approved future domain lab, create a dedicated OU and GPO, a unique benign registry preference on a test machine, record its baseline, apply to one target, compare effective policy and 4657 evidence, then remove test item/link and restore only that test value. Review whether the preference leaves data. Never replace a shared key to demonstrate policy. This exercise is deferred until AD; the local chapter is self-contained.

### 9.4 Startup entries and defensive interpretation

Run/RunOnce are mechanisms for launching applications around interactive sign-in. Legitimate software uses them, but an unexpected change can indicate persistence (continued access after sign-in/restart). Machine-level registration doesn't automatically make an interactive application privileged. RunOnce behavior includes exceptions documented by Microsoft; don't infer execution solely from its deletion.

Read-only in intended session; outputs can include sensitive arguments so keep private.

```powershell
reg.exe query 'HKCU\Software\Microsoft\Windows\CurrentVersion\Run'
reg.exe query 'HKCU\Software\Microsoft\Windows\CurrentVersion\RunOnce'
reg.exe query 'HKLM\Software\Microsoft\Windows\CurrentVersion\Run' /reg:64
reg.exe query 'HKLM\Software\Microsoft\Windows\CurrentVersion\Run' /reg:32
```

Missing keys can be normal. Autoruns Logon view helps compare expected publisher, signers and image path; review relevant service/task and COM entries with supported inspection tools. Link exact registry event time and actor to approved software installation and later process events (4688/Sysmon 1) if available. Do not create real startup entries, alter security settings or delete an entry before preserving evidence. [Run and RunOnce documentation](https://learn.microsoft.com/en-us/windows/win32/setupapi/run-and-runonce-registry-keys), [Autoruns](https://learn.microsoft.com/en-us/sysinternals/downloads/autoruns), [Chapter 20 Detections](../../detections/docs/detections-complete.md).

## 10. Backup, migration and rollback

### 10.1 What kind of backup do you actually need?

| Mechanism | Captures | Does not establish |
|---|---|---|
| Typed value snapshot (in memory or structured file) | Exact name, presence, type and data for supported values | Complete hierarchy/security descriptor; disk durability |
| reg export / .reg | Named key/value configuration and types in text form | A full ACL, metadata, recovery log or deletion of added values |
| reg save / .hiv | Binary registry snapshot of selected key/subtree | Full machine backup or application consistency |
| VSS/system state backup | Approved system backup scope including relevant hives | All application recovery unless appropriate writers and procedures |
| VM snapshot | VM state at checkpoint according to hypervisor method | Independent off-host backup or complete evidence chain |

For expected narrow migration, prefer supported product export/import. Backup recovery times and storage ACLs matter. Real hive copies can contain secrets; never copy protected account hives for this exercise. Keep backups outside repo in approved protected storage. Read [Chapter 08 VSS](../../storage/docs/vss-dfsr.md) and [Chapter 22 Recovery](../../recovery/docs/recovery-complete.md) for machine recovery. Do not replace live hive files manually.

### 10.2 .reg file format and safe merge experiment

```reg
Windows Registry Editor Version 5.00

; Illustration only, not an instruction to import this example.
[HKEY_CURRENT_USER\Software\ExamplePlaceholder]
"Label"="Daily report"
"IntervalSeconds"=dword:0000001e
"Marker"=hex:01,02,fe
@="Unnamed value"
```

The header declares a .reg format version. Square-bracket path declares key, @ unnamed, dword hex notation, hex raw bytes. Expand-string, multi-string and QWORD can use type-specific hex encodings such as hex(2), hex(7), hex(b). A .reg can also contain delete directives (minus prefix), multiple keys, continuation lines and Unicode. Never import downloaded or unreviewed files. Export produced by installed reg.exe usually uses Unicode; use explicit compatible encoding. A merge isn't a rollback.

Perform actual export only for our own leaf, in a new unique private user directory. Verify exact path and expected data first.

```powershell
Assert-HBRegistryScope
$backupDir = Join-Path $env:LOCALAPPDATA $labId
if (Test-Path -LiteralPath $backupDir -ErrorAction Stop) { throw 'Backup location exists' }
New-Item -ItemType Directory -Path $backupDir -ErrorAction Stop | Out-Null
$backup = Join-Path $backupDir 'lab.reg'
$h = Get-Item -LiteralPath $lab -ErrorAction Stop
try {
    if ($h.SubKeyCount -ne 0 -or $h.GetValueKind('IntervalSeconds') -ne 'DWord' -or
        [int]$h.GetValue('IntervalSeconds') -ne 30) { throw 'Unexpected source' }
} finally { $h.Dispose() }
reg.exe export $native $backup
if ($LASTEXITCODE -ne 0) { throw 'Export failed' }
$backupHash = (Get-FileHash -LiteralPath $backup -Algorithm SHA256 -ErrorAction Stop).Hash
Get-Content -LiteralPath $backup -Encoding Unicode
```

Review exact generated path, all data and type syntax. Keep original file private. No unrelated keys/deletion directives are authorized. Demonstrate new data survives import, and prior changed value restores.

```powershell
Assert-HBRegistryScope
New-ItemProperty -LiteralPath $lab -Name AddedAfterExport -PropertyType String -Value 'merge-test' -ErrorAction Stop | Out-Null
Set-ItemProperty -LiteralPath $lab -Name IntervalSeconds -Value ([int]99) -ErrorAction Stop
if ((Get-FileHash -LiteralPath $backup -Algorithm SHA256 -ErrorAction Stop).Hash -ne $backupHash) { throw 'Export changed' }
$body = Get-Content -LiteralPath $backup -Encoding Unicode -ErrorAction Stop
$headers = @($body | Where-Object { $_.TrimStart().StartsWith('[') })
if ($headers.Count -ne 1 -or $headers[0] -ne "[HKEY_CURRENT_USER\$rel]" -or
    @($body | Where-Object { $_ -match '^\s*(?:".*"|@)\s*=\s*-' }).Count -ne 0) {
    throw 'Unexpected .reg scope or delete directive'
}
reg.exe import $backup
if ($LASTEXITCODE -ne 0) { throw 'Import failed' }
if ((Get-ItemPropertyValue -LiteralPath $lab -Name IntervalSeconds -ErrorAction Stop) -ne 30 -or
    (Get-ItemPropertyValue -LiteralPath $lab -Name AddedAfterExport -ErrorAction Stop) -ne 'merge-test') {
    throw 'Expected restored value and retained extra value'
}
Remove-ItemProperty -LiteralPath $lab -Name AddedAfterExport -ErrorAction Stop
Read-HBReportConfig
```

The hash guards against alteration of the known generated file; the simple scope checks are **not** a parser/sandbox for untrusted .reg. Never feed an arbitrary file into this example. Expected extra property remained after import, proving a merge. Retain backup until Part 12.

### 10.3 Restore absence, type and raw data in automation

A reliable change plan captures an exact value, not just formatted text. Save presence before fetching value; compare type, arrays and raw expansion. This function handles only the common .NET-supported types, explicitly rejecting others. It restores an exact owned lab value; caller must validate key/identity. Do not use it as general production rollback.

```powershell
function Get-HBValueState([Microsoft.Win32.RegistryKey]$Key,[string]$Name) {
    if ($Key.GetValueNames() -notcontains $Name) {
        return [pscustomobject]@{Name=$Name;Present=$false;Kind=$null;Raw=$null}
    }
    $kind = $Key.GetValueKind($Name)
    if ($kind -notin @('String','ExpandString','DWord','QWord','Binary','MultiString')) {
        throw "Unsupported kind: $kind"
    }
    [pscustomobject]@{
        Name=$Name;Present=$true;Kind=$kind
        Raw=$Key.GetValue($Name,$null,[Microsoft.Win32.RegistryValueOptions]::DoNotExpandEnvironmentNames)
    }
}
Assert-HBRegistryScope
$h = [Microsoft.Win32.Registry]::CurrentUser.OpenSubKey($rel,$true)
if ($null -eq $h) { throw 'Lab key missing' }
try {
    $before = Get-HBValueState $h 'IntervalSeconds'
    if (-not $before.Present -or $before.Kind -ne 'DWord' -or $before.Raw -ne 30) {
        throw 'Unexpected interval baseline'
    }
    $absent = Get-HBValueState $h 'RotationDays'
    if ($absent.Present) { throw 'RotationDays is already present' }
    try {
        $h.SetValue($before.Name,[int]90,[Microsoft.Win32.RegistryValueKind]::DWord)
        $h.SetValue($absent.Name,[int]5,[Microsoft.Win32.RegistryValueKind]::DWord)
        if ($h.GetValue($before.Name) -ne 90 -or $h.GetValue($absent.Name) -ne 5) { throw 'Change failed' }
    } finally {
        $h.SetValue($before.Name,$before.Raw,$before.Kind)
        $h.DeleteValue($absent.Name,$false)
    }
    $after = Get-HBValueState $h $before.Name
    if (-not $after.Present -or $after.Kind -ne $before.Kind -or $after.Raw -ne $before.Raw -or
        (Get-HBValueState $h 'RotationDays').Present) { throw 'Rollback failed' }
} finally { $h.Dispose() }
```

For arrays compare length and each element (byte order, case and ordering), not PowerShell equality of two object arrays. For expandable strings compare raw unexpanded before separately verifying consumer expansion. For existing managed keys, concurrent writers can make baseline stale; obtain ownership/change window and re-read before mutation and restore. Do not write over another operator's changes.

## 11. Administration, troubleshooting and security

### 11.1 Repeatable administration pipeline

```mermaid
flowchart TD
    A["Identify configuration owner and authorized scope"] --> B["Record OS, identity, view, path and type"]
    B --> C["Read baseline and permissions"]
    C --> D{"Already desired state?"}
    D -->|Yes| V["Verify live behavior / no mutation"]
    D -->|No| E["Prepare exact rollback and approved change"]
    E --> F["Use supported interface"]
    F --> G["Read back raw and typed state"]
    G --> H["Verify application behavior and evidence"]
    H --> I{"Expected?"}
    I -->|No| J["Inspect first failed boundary / restore approved baseline"]
    I -->|Yes| K["Record change and owner"]
```

Idempotent [repeating the operation has no additional effect] change avoids writing if current value already right. Example only for the owned lab, not generic registry policy.

```powershell
Assert-HBRegistryScope
$plan = [pscustomobject]@{Name='IntervalSeconds';Type='DWord';Desired=[int]30}
$h = Get-Item -LiteralPath $lab -ErrorAction Stop
try { $state = Get-HBValueState $h $plan.Name } finally { $h.Dispose() }
if (-not $state.Present -or $state.Kind -ne $plan.Type) { throw 'Missing or unexpected type; review first' }
if ($state.Raw -ne $plan.Desired) {
    # This lab requires 30 after explicit rollback; stop rather than silently overwrite drift.
    throw 'Unexpected change; investigate and use authorized rollback'
}
Read-HBReportConfig
```

In an approved deployment, after before-state and rollback plan, use exact typed SetValue, verify state/application, report exceptions and avoid secrets in logs. Configuration comparisons should preserve kind and raw typed data, use ordered arrays, and distinguish absent from inaccessible. Avoid unbounded recursion (Get-ChildItem -Recurse across Windows hives), global writes and broad output collection.

### 11.2 Remote registry versus remote PowerShell

```mermaid
flowchart LR
    A["Authorized admin"] --> B["reg.exe query remote / RegistryKey.OpenRemoteBaseKey"]
    A --> C["Invoke-Command via approved WinRM"]
    B --> R["Remote Registry RPC and target service"]
    C --> W["PowerShell runs on target"]
    R --> S["Target registry, remote identity/view"]
    W --> S
```

Remote Registry service (where used and permitted) is a transport for operations on another host, not the local Configuration Manager. Remote reg.exe supports selected commands and root aliases HKLM and HKU; exports/imports and view switches have verb-specific limits. Check installed help. PowerShell Registry provider is local to that session; remoting runs the provider on target. Remote caller identity, permissions, firewall and service configuration differ from current user mapping. Do not enable Remote Registry or alter firewall simply to browse another system. Later authorized lab examples (commented):

```powershell
# reg.exe query '\\FS01\HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion' /v ProductName
# Invoke-Command -ComputerName FS01 -ScriptBlock {
#     Get-ItemPropertyValue -LiteralPath 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion' -Name ProductName
# }
```

WMI StdRegProv in root\default is another provider; its methods include EnumKey/EnumValues and type-specific Get*/Set* calls, returning codes rather than normal PowerShell provider objects. Its architecture/provider context can affect view. Defer WMI/CIM authentication and transport to [Chapter 14 Remote Management](../../remote-management/docs/remote-management.md). Do not use remote registry as a general substitute for supported product administration.

### 11.3 Find first failed boundary

| Symptom | Check in order |
|---|---|
| Key exists in regedit but not PowerShell | Actual identity and HKCU, path syntax, process architecture, explicit view, access error |
| Native query returns 1 | Missing value/key or query failure; inspect error, don't assume absent |
| Value exists but program says default | Type and raw data, app schema, caller identity, view, read trace |
| Access denied | Requested rights, token, integrity, DACL/inheritance, owner policy; no blanket ACL reset |
| Write succeeded but behavior unchanged | Program caches old values, refresh/service owner, effective policy, actual config source |
| Value reverts | GPO/management refresh or other writer; correlate exact times and actor; don't disable policy |
| No 4657 for known write | Audit policy + SACL, right/actor, Security access and retention, path/time |
| Procmon shows many NAME NOT FOUND | May be normal optional lookups; check actual error path and final behavior |
| Last-write changed | Key metadata only; no value or actor attribution without further evidence |
| Hive fails to load | File type, consistency, privilege, path, unused mount point, handles; use supported recovery |
| Compare says different with same text | Kind, array order, raw ExpandString, unnamed/absent, different view |

Check command error, capture known input and output, then trace one specific operation. Avoid using a reboot as first diagnostic; it destroys some live evidence and may change configuration.

### 11.4 Defensive evidence and limitations

Correlate registry operation, process identity, signers and timestamps, then independent workload evidence. A registered entry in Run, service or COM keys is not evidence that the executable ran. A signed binary can still be invoked unexpectedly. A last-write time cannot identify which value changed, and registry recovery logs cannot replace policy-based auditing. Process Monitor may contain sensitive data; preserve capture in an approved evidence store, not public repo. Prefer reversible containment through authorized incident response. Review [Chapter 20 detections](../../detections/docs/detections-complete.md) and [Chapter 21 forensics](../../forensics/docs/forensics-complete.md).

## 12. Cleanup, validation and next step

### 12.1 Remove exact lab keys, not the Software root

Original ordinary console only. Before cleanup ensure all child/ACL experiments finished, audit optional settings restored, no watcher attached. Verify only known lab names and expected value types; no recursion, don't delete unexpected entries.

```powershell
Assert-HBRegistryScope
if ($copyPath -ne "$lab-Copy") { throw 'Unexpected copy path' }
$expectedNames = @{}
$expectedNames[$lab] = @('IntervalSeconds','Label','','Marker','Formats','ReportDirectory','Schema')
$expectedNames[$copyPath] = @('IntervalSeconds','Label','','Marker','Formats','ReportDirectory')
foreach ($path in @($lab,$copyPath)) {
    $h = Get-Item -LiteralPath $path -ErrorAction Stop
    try {
        $actual = @($h.GetValueNames())
        $expect = @($expectedNames[$path])
        if ($h.SubKeyCount -ne 0 -or $actual.Count -ne $expect.Count -or
            @($actual | Where-Object { $_ -notin $expect }).Count -ne 0) {
            throw "Unexpected contents at $path; do not delete"
        }
    } finally { $h.Dispose() }
}
# The verified keys are leaf keys owned by this lab.
Remove-Item -LiteralPath $copyPath -ErrorAction Stop
Remove-Item -LiteralPath $lab -ErrorAction Stop
if ((Test-Path -LiteralPath $lab) -or (Test-Path -LiteralPath $copyPath)) { throw 'Key still exists' }
```

If intermediate exercise skipped/failed, expected set may differ. Inspect and restore disposable snapshot rather than relax guards or delete an unknown subtree.

### 12.2 Preserve or remove only exact backup

Keep the lab export privately if recording evidence. To remove it, verify exact path, hash and directory contains only this file and no reparse point (redirecting path). No recursive delete. If optional backup experiment skipped, omit this block.

```powershell
if ($backupDir -ne (Join-Path $env:LOCALAPPDATA $labId) -or
    $backup -ne (Join-Path $backupDir 'lab.reg')) { throw 'Unexpected backup path' }
$dir = Get-Item -LiteralPath $backupDir -Force -ErrorAction Stop
$file = Get-Item -LiteralPath $backup -Force -ErrorAction Stop
if (($dir.Attributes -band [IO.FileAttributes]::ReparsePoint) -or
    ($file.Attributes -band [IO.FileAttributes]::ReparsePoint) -or
    @(Get-ChildItem -LiteralPath $backupDir -Force).Count -ne 1 -or
    (Get-FileHash -LiteralPath $backup -Algorithm SHA256 -ErrorAction Stop).Hash -ne $backupHash) {
    throw 'Unexpected backup content'
}
Remove-Item -LiteralPath $backup -ErrorAction Stop
Remove-Item -LiteralPath $backupDir -ErrorAction Stop
```

### 12.3 Acceptance worksheet

| Check | Expected outcome | Actual |
|---|---|---|
| Native and PowerShell read | DWORD 30, same key and identity | Untested |
| Compare copy | code 0 before difference, 2 after | Untested |
| Permission test | Denied SetValue; read and later restored write succeed | Untested |
| App cache experiment | Stored 60, cached 30, reload 60 | Untested |
| Missing and wrong-type | Default distinguished; wrong type rejected | Untested |
| Audit optional | Exact 4657, correct SID/PID and old/new, settings restored | Untested |
| Text export/merge | Restored 30, extra value remains until removed | Untested |
| Typed rollback | Prior kind/value restored, originally absent name absent | Untested |
| Cleanup | Only GUID keys/files removed | Untested |

Record OS/build, PowerShell version, identity, timestamps and actual outcomes in the lab worksheet, not expected results as evidence. The next [07.01 implementation project](registry-implementation.md) uses new independent keys for native metadata and change notification, 32/64 views and binary hive recovery. Then go to [08 Storage](../../storage/docs/storage-complete.md), which explains how disk/filesystem layers hold the physical hive files.

### 12.4 Official references

- [Microsoft Registry overview](https://learn.microsoft.com/en-us/windows/win32/sysinfo/registry), [registry hives](https://learn.microsoft.com/en-us/windows/win32/sysinfo/registry-hives), [registry files](https://learn.microsoft.com/en-us/windows/win32/sysinfo/registry-files).
- [Opening, creating and closing](https://learn.microsoft.com/en-us/windows/win32/sysinfo/opening-creating-and-closing-keys), [RegFlushKey](https://learn.microsoft.com/en-us/windows/win32/api/winreg/nf-winreg-regflushkey), [RegQueryInfoKey](https://learn.microsoft.com/en-us/windows/win32/api/winreg/nf-winreg-regqueryinfokeyw).
- [Value types](https://learn.microsoft.com/en-us/windows/win32/sysinfo/registry-value-types), [Registry key security and access rights](https://learn.microsoft.com/en-us/windows/win32/sysinfo/registry-key-security-and-access-rights), [virtualization](https://learn.microsoft.com/en-us/windows/win32/sysinfo/registry-virtualization).
- [Registry redirector](https://learn.microsoft.com/en-us/windows/win32/winprog64/registry-redirector), [shared and redirected keys](https://learn.microsoft.com/en-us/windows/win32/winprog64/shared-registry-keys), [RegOpenCurrentUser](https://learn.microsoft.com/en-us/windows/win32/api/winreg/nf-winreg-regopencurrentuser).
- [reg commands](https://learn.microsoft.com/en-us/windows-server/administration/windows-commands/reg), [reg query](https://learn.microsoft.com/en-us/windows-server/administration/windows-commands/reg-query), [reg compare](https://learn.microsoft.com/en-us/windows-server/administration/windows-commands/reg-compare), [Registry provider](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.core/about/about_registry_provider).
- [Audit Registry](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/audit-registry), [4657](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/event-4657), [4670](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/event-4670), [4907](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/event-4907), [Process Monitor](https://learn.microsoft.com/en-us/sysinternals/downloads/procmon), [Sysmon](https://learn.microsoft.com/en-us/sysinternals/downloads/sysmon).
