# 07.01 — Registry APIs, explicit views and binary hive recovery

[← Main Registry book](registry-complete.md) · [Numbered guide](../../07-registry/README.md) · [08 Storage →](../../storage/docs/storage-complete.md)

> **Status:** advanced implementation project · disposable Windows 11 or Windows Server 2022/2025 x64 VM, Windows PowerShell 5.1 · live Windows validation pending.

The main chapter taught the registry as a configuration database and proved typed reads, changes, read permissions, consumer reload and a text merge. This project goes deeper: use the native API to observe key metadata and notifications, prove both architecture views with actual separate values, and recover a binary snapshot of an isolated key. No production keys, startup mechanisms, credential stores, or domain prerequisites. Each experiment uses a new GUID name. Run sections in order, in the stated console; keep the variables and verify each guard.

| Section | Purpose |
|---|---|
| [1 · Native metadata and notifications](#1-read-key-metadata-and-watch-for-changes) | Win32 signatures, C# interop, last-write FILETIME, event notification positive/negative |
| [2 · Explicit registry views](#2-explicit-32-bit-and-64-bit-view-experiment) | .NET RegistryView; same logical path, different data on x64 |
| [3 · Binary hive lifecycle](#3-binary-hive-backup-mount-and-restore) | save, inspect file header, load, query, unload, restore and exact cleanup |
| [4 · Application implementation patterns](#4-application-implementation-patterns) | API choice, validated snapshots, notification design, concurrency |
| [5 · Verification and references](#5-verification-and-references) | Separate evidence requirements and next chapter |

## 1. Read key metadata and watch for changes

### 1.1 Interface and lifecycle

RegQueryInfoKeyW provides key-level metadata, including last-write time. RegNotifyChangeKeyValue signals that specified kinds of changes occurred. Neither API returns who made the change, nor a complete stream of per-value updates.

```mermaid
sequenceDiagram
    participant Client as Configuration reader
    participant Key as Key handle
    participant E as Waitable event
    participant Writer as Writer
    Client->>Key: Open with KEY_QUERY_VALUE / KEY_NOTIFY
    Client->>Key: Query key FILETIME
    Client->>Key: Register asynchronous notification
    Client->>E: Wait with deadline
    Writer->>Key: Set value
    Key-->>E: Signal
    E-->>Client: Wake
    Client->>Key: Re-arm and re-read validated state
    Client->>Client: Compare and apply approved snapshot
```

Notification filters are REG_NOTIFY_CHANGE_NAME (child key changes), ATTRIBUTES, LAST_SET (value changes), SECURITY. bWatchSubtree selects descendants. A notification is one-shot: re-register for future changes. The signal does not name the changed value or distinguish a write from key deletion/handle closure. Multiple changes can occur before the watcher wakes; do not claim one notification per write. Re-arm before refreshing to reduce the window for lost state changes, and periodically verify state if required. Supported local handles only; RegNotifyChangeKeyValue cannot be used with a remote registry handle and Microsoft documents that it cannot detect changes resulting from RegRestoreKey. A recovery workflow therefore needs explicit reload/verification.

The Windows 8+ REG_NOTIFY_THREAD_AGNOSTIC flag (0x10000000) associates notification lifetime with the key rather than issuing thread. Without it, asynchronous registration may signal when registering thread exits; a transient worker thread makes false-positive interpretation easy. We use a single bounded PowerShell block on modern Windows and the flag.

| Method | Input | Return/output |
|---|---|---|
| RegQueryInfoKeyW | Open key handle and optional pointers | LSTATUS; FILETIME via output pointer |
| RegNotifyChangeKeyValue | Open key with KEY_NOTIFY, subtree flag, filter, event, async flag | LSTATUS; asynchronous event signaled later |
| WaitOne | .NET event object and deadline | True if signaled, false if timeout |
| FileTime conversion | 64-bit timestamp | UTC date/time |
| Dispose | RegistryKey and EventWaitHandle | Releases resources; never use after close |

### 1.2 Prepare independent user key and interop code

Use a **fresh ordinary 64-bit Windows PowerShell console**, independent of main chapter. This C# class is a small wrapper around documented APIs; no unsafe code, no driver or system modifications. Add-Type compiles to assembly in the process, not a service. If application-control policy blocks it, use approved development VM; don't weaken policy.

```powershell
if (-not [Environment]::Is64BitProcess) { throw 'Use x64 Windows PowerShell' }
$watchId = 'HBRegWatch-' + [guid]::NewGuid().ToString('N')
$watchRel = "Software\$watchId"
$watchOther = "$watchRel-Other"
$watchPath = "HKCU:\$watchRel"
$otherPath = "HKCU:\$watchOther"
$watchSid = [Security.Principal.WindowsIdentity]::GetCurrent().User.Value
foreach ($p in @($watchPath,$otherPath)) {
    if (Test-Path -LiteralPath $p -ErrorAction Stop) { throw 'Unexpected existing key' }
    New-Item -Path $p -ErrorAction Stop | Out-Null
    New-ItemProperty -LiteralPath $p -Name Sample -PropertyType DWord -Value 1 -ErrorAction Stop | Out-Null
}
if ('Handbook.RegistryNative' -as [type]) { throw 'Use a fresh console for interop code' }
Add-Type -Language CSharp -ErrorAction Stop -TypeDefinition @'
using System;
using System.ComponentModel;
using System.Runtime.InteropServices;
using Microsoft.Win32.SafeHandles;

namespace Handbook {
    public static class RegistryNative {
        [DllImport("advapi32.dll", EntryPoint="RegQueryInfoKeyW", ExactSpelling=true)]
        private static extern int QueryInfo(
            SafeRegistryHandle key,
            IntPtr keyClass, IntPtr classLength, IntPtr reserved,
            IntPtr subKeys, IntPtr maxSubKeyLength, IntPtr maxClassLength,
            IntPtr values, IntPtr maxValueNameLength, IntPtr maxValueLength,
            IntPtr securityDescriptorLength, out long lastWriteFileTime);

        [DllImport("advapi32.dll", EntryPoint="RegNotifyChangeKeyValue", ExactSpelling=true)]
        private static extern int NotifyChange(
            SafeRegistryHandle key,
            [MarshalAs(UnmanagedType.Bool)] bool watchSubtree,
            uint filter,
            SafeWaitHandle eventHandle,
            [MarshalAs(UnmanagedType.Bool)] bool asynchronous);

        public static DateTime LastWriteUtc(SafeRegistryHandle key) {
            long stamp;
            int code = QueryInfo(key, IntPtr.Zero, IntPtr.Zero, IntPtr.Zero,
                IntPtr.Zero, IntPtr.Zero, IntPtr.Zero,
                IntPtr.Zero, IntPtr.Zero, IntPtr.Zero, IntPtr.Zero, out stamp);
            if (code != 0) throw new Win32Exception(code);
            return DateTime.FromFileTimeUtc(stamp);
        }

        public static void ArmValueChange(SafeRegistryHandle key, SafeWaitHandle signal) {
            const uint LAST_SET = 0x00000004;
            const uint THREAD_AGNOSTIC = 0x10000000;
            int code = NotifyChange(key, false, LAST_SET | THREAD_AGNOSTIC, signal, true);
            if (code != 0) throw new Win32Exception(code);
        }
    }
}
'@
```

Win32 LSTATUS is a signed 32-bit result (0 success); the wrapper throws Win32Exception with returned code, not arbitrary GetLastError. IntPtr.Zero means a documented optional output is not requested. SafeRegistryHandle and SafeWaitHandle keep native resources valid during the call. Out long maps to the eight-byte FILETIME structure on this ABI. Convert to UTC explicitly. Don't confuse these with PowerShell's wall-clock event timestamps.

### 1.3 Negative and positive tests

The watcher is opened with ReadKey (includes QueryValues and Notify), not a write handle. The writer uses separate provider operations in the same shell to control ordering; this tests API behavior, not an independently running service. The event is auto-reset; only one outstanding registration is armed. All waits are bounded. Run this entire block together.

```powershell
if ($watchId -notmatch '^HBRegWatch-[0-9a-f]{32}$' -or
    $watchPath -ne "HKCU:\Software\$watchId" -or $otherPath -ne "$watchPath-Other" -or
    [Security.Principal.WindowsIdentity]::GetCurrent().User.Value -ne $watchSid) { throw 'Unexpected scope' }
$base = [Microsoft.Win32.RegistryKey]::OpenBaseKey(
    [Microsoft.Win32.RegistryHive]::CurrentUser,[Microsoft.Win32.RegistryView]::Registry64)
$reader = $null
$signal = $null
try {
    $reader = $base.OpenSubKey($watchRel,[Microsoft.Win32.RegistryKeyPermissionCheck]::Default,
        [Security.AccessControl.RegistryRights]::ReadKey)
    if ($null -eq $reader -or $reader.GetValueKind('Sample') -ne 'DWord' -or
        $reader.GetValue('Sample') -ne 1) { throw 'Unexpected watched value' }
    $signal = [Threading.EventWaitHandle]::new($false,[Threading.EventResetMode]::AutoReset)
    $before = [Handbook.RegistryNative]::LastWriteUtc($reader.Handle)
    [Handbook.RegistryNative]::ArmValueChange($reader.Handle,$signal.SafeWaitHandle)

    # Negative: same-named value in a separate sibling key must not notify this handle.
    Set-ItemProperty -LiteralPath $otherPath -Name Sample -Value ([int]2) -ErrorAction Stop
    if ($signal.WaitOne(2000)) { throw 'Unexpected signal from unrelated key' }
    if ($reader.GetValue('Sample') -ne 1) { throw 'Watched value changed during negative control' }

    # Positive: actual value change on watched key.
    Start-Sleep -Milliseconds 1100
    Set-ItemProperty -LiteralPath $watchPath -Name Sample -Value ([int]9) -ErrorAction Stop
    if (-not $signal.WaitOne(5000)) { throw 'No signal before deadline' }
    # Re-arm before reading the latest state.
    [Handbook.RegistryNative]::ArmValueChange($reader.Handle,$signal.SafeWaitHandle)
    $after = [Handbook.RegistryNative]::LastWriteUtc($reader.Handle)
    if ($reader.GetValue('Sample') -ne 9 -or $after -le $before) {
        throw 'No expected value/metadata advance; inspect clock and API result'
    }
    [pscustomobject]@{BeforeUtc=$before;AfterUtc=$after;Sample=$reader.GetValue('Sample')}

    # Second change proves re-registration was necessary and is working.
    Set-ItemProperty -LiteralPath $watchPath -Name Sample -Value ([int]10) -ErrorAction Stop
    if (-not $signal.WaitOne(5000) -or $reader.GetValue('Sample') -ne 10) {
        throw 'Second re-armed notification did not match expected state'
    }
} finally {
    if ($null -ne $reader) { $reader.Dispose() }
    if ($null -ne $signal) { $signal.Dispose() }
    $base.Dispose()
}
```

Expected: unrelated change does not signal, first watched change signals and read is 9, last-write time advanced, second re-armed change signals and read is 10. Clock adjustments and multiple writers invalidate interpretation; use isolated VM, not a production monitoring guarantee. Last-write cannot tell which value changed. A production watcher would use an independent cancellation signal, validate current snapshot and reopen after deletion; it must not continuously rearm identical outstanding notifications, poll at full speed or assume a durable sequence log.

### 1.4 Verify and remove only the two new leaves

```powershell
if ($watchId -notmatch '^HBRegWatch-[0-9a-f]{32}$' -or
    $watchPath -ne "HKCU:\Software\$watchId" -or $otherPath -ne "$watchPath-Other" -or
    [Security.Principal.WindowsIdentity]::GetCurrent().User.Value -ne $watchSid) { throw 'Scope differs' }
foreach ($p in @($watchPath,$otherPath)) {
    $k = Get-Item -LiteralPath $p -ErrorAction Stop
    try {
        if ($k.SubKeyCount -ne 0 -or $k.ValueCount -ne 1 -or
            $k.GetValueNames()[0] -ne 'Sample' -or $k.GetValueKind('Sample') -ne 'DWord') {
            throw 'Unexpected contents'
        }
    } finally { $k.Dispose() }
}
foreach ($p in @($watchPath,$otherPath)) {
    Remove-Item -LiteralPath $p -ErrorAction Stop
    if (Test-Path -LiteralPath $p) { throw 'Cleanup failed' }
}
```

## 2. Explicit 32-bit and 64-bit view experiment

### 2.1 Select a redirected key, not a shared key

The main guide contrasted Uninstall inventories but did not make changes. Here, use a **new elevated x64** Windows PowerShell console on an x64 disposable VM. This exact new name under HKLM\Software is expected to be redirected on Windows 11/Server 2022/2025 x64. Avoid Classes and policy paths with shared exceptions. No global permission changes. Do not hardcode Wow6432Node.

```mermaid
flowchart TD
    C["One x64 PowerShell process"] --> A["OpenBaseKey(LocalMachine, Registry32)"]
    C --> B["OpenBaseKey(LocalMachine, Registry64)"]
    A --> X["Same logical Software / GUID path"]
    B --> Y["Same logical Software / GUID path"]
    X --> Q["DWORD 32"]
    Y --> R["DWORD 64"]
```

API OpenBaseKey takes RegistryHive and RegistryView (Default, Registry32, Registry64). Native APIs select KEY_WOW64_32KEY or KEY_WOW64_64KEY in samDesired, not both. Open subkeys through the selected view. Win32 guidance applies equally to operations that recurse or enumerate; avoid mixing explicit and implicit views. On 32-bit OS there is no independent x64 view. ARM64 has additional architecture nuances beyond this x64 lab. Check [affected keys](https://learn.microsoft.com/en-us/windows/win32/winprog64/shared-registry-keys).

### 2.2 Create two typed values in explicit views

```powershell
if (-not [Environment]::Is64BitOperatingSystem -or -not [Environment]::Is64BitProcess) { throw 'x64 required' }
$wi = [Security.Principal.WindowsIdentity]::GetCurrent()
$wp = [Security.Principal.WindowsPrincipal]::new($wi)
if (-not $wp.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) { throw 'Approved elevated console required' }
$viewSid = $wi.User.Value
$wi.Dispose()
$viewId = 'HBRegViews-' + [guid]::NewGuid().ToString('N')
$viewRel = "Software\$viewId"
$viewHive = [Microsoft.Win32.RegistryHive]::LocalMachine
$v32 = [Microsoft.Win32.RegistryView]::Registry32
$v64 = [Microsoft.Win32.RegistryView]::Registry64
function Get-HBExplicitView([Microsoft.Win32.RegistryView]$View) {
    $b = [Microsoft.Win32.RegistryKey]::OpenBaseKey($viewHive,$View)
    $k = $null
    try {
        $k = $b.OpenSubKey($viewRel,$false)
        if ($null -eq $k) { return $null }
        [pscustomobject]@{View=[string]$View;Name=$k.Name;Kind=$k.GetValueKind('Interpretation');Data=$k.GetValue('Interpretation')}
    } finally {
        if ($null -ne $k) { $k.Dispose() }
        $b.Dispose()
    }
}
# Confirm absence in both views before any creation.
foreach ($view in @($v32,$v64)) {
    $b = [Microsoft.Win32.RegistryKey]::OpenBaseKey($viewHive,$view)
    try {
        $existing = $b.OpenSubKey($viewRel,$false)
        if ($null -ne $existing) { $existing.Dispose(); throw 'Existing key' }
    } finally { $b.Dispose() }
}
foreach ($pair in @(@{View=$v32;Value=32},@{View=$v64;Value=64})) {
    $b = [Microsoft.Win32.RegistryKey]::OpenBaseKey($viewHive,$pair.View)
    $k = $null
    try {
        # Recheck exact key before creation, including unexpected view sharing.
        $existing = $b.OpenSubKey($viewRel,$false)
        if ($null -ne $existing) { $existing.Dispose(); throw 'View already contains key; stop' }
        $k = $b.CreateSubKey($viewRel)
        $k.SetValue('Interpretation',[int]$pair.Value,[Microsoft.Win32.RegistryValueKind]::DWord)
    } finally {
        if ($null -ne $k) { $k.Dispose() }
        $b.Dispose()
    }
}
$a = Get-HBExplicitView $v32
$b = Get-HBExplicitView $v64
$a,$b | Format-Table -AutoSize
if ($a.Kind -ne 'DWord' -or $b.Kind -ne 'DWord' -or $a.Data -ne 32 -or $b.Data -ne 64) {
    throw 'Expected two independent values'
}
```

### 2.3 Compare with reg.exe and provider default

```powershell
$np = "HKLM\$viewRel"
reg.exe query $np /v Interpretation /reg:32
if ($LASTEXITCODE -ne 0) { throw '32-bit query failed' }
reg.exe query $np /v Interpretation /reg:64
if ($LASTEXITCODE -ne 0) { throw '64-bit query failed' }
Get-ItemPropertyValue -LiteralPath "HKLM:\$viewRel" -Name Interpretation -ErrorAction Stop
```

Expected /reg:32 displays 0x20 and /reg:64 0x40. 64-bit PowerShell provider should read 64. If you open a separate 32-bit Windows PowerShell host, use read-only exact path (quote the value printed in $np) and check Is64BitProcess; provider default should read 32 on this redirected branch. .NET explicit view selection avoids having to run a separate process. Compare ordinary HKCU\Software shared behavior in main lab; do not assume both views always diverge.

### 2.4 Exact cleanup in both views

```powershell
if ($viewId -notmatch '^HBRegViews-[0-9a-f]{32}$' -or $viewRel -ne "Software\$viewId" -or
    $viewHive -ne [Microsoft.Win32.RegistryHive]::LocalMachine -or
    [Security.Principal.WindowsIdentity]::GetCurrent().User.Value -ne $viewSid) { throw 'Unexpected view scope' }
foreach ($pair in @(@{View=$v32;Value=32},@{View=$v64;Value=64})) {
    $b = [Microsoft.Win32.RegistryKey]::OpenBaseKey($viewHive,$pair.View)
    $k = $null
    try {
        $k = $b.OpenSubKey($viewRel,$false)
        if ($null -eq $k -or $k.SubKeyCount -ne 0 -or $k.ValueCount -ne 1 -or
            $k.GetValueNames()[0] -ne 'Interpretation' -or $k.GetValueKind('Interpretation') -ne 'DWord' -or
            $k.GetValue('Interpretation') -ne $pair.Value) { throw 'Unexpected contents; stop' }
    } finally {
        if ($null -ne $k) { $k.Dispose() }
        $b.Dispose()
    }
}
foreach ($view in @($v32,$v64)) {
    $b = [Microsoft.Win32.RegistryKey]::OpenBaseKey($viewHive,$view)
    try {
        $b.DeleteSubKey($viewRel,$true)
        $check = $b.OpenSubKey($viewRel,$false)
        if ($null -ne $check) { $check.Dispose(); throw 'Key still present' }
    } finally { $b.Dispose() }
}
```

Use DeleteSubKey (not DeleteSubKeyTree), because it must be a leaf. If setup partially fails, do not blindly delete from both views; inspect created scope or revert snapshot.

## 3. Binary hive backup, mount and restore

### 3.1 What each API does

```mermaid
flowchart TD
    K["New disposable source key"] --> S["reg save / RegSaveKey"]
    S --> F["Binary .hiv file in private location"]
    F --> L["reg load into a different unused mount"]
    L --> Q["Query mounted copy / verify"]
    Q --> U["reg unload mount"]
    F --> R["reg restore into original disposable key"]
    R --> V["Verify baseline and missing post-backup value"]
```

RegSaveKey/RegSaveKeyEx produce a file representing a selected subtree. RegLoadKey mounts a hive at specified unused subkey under HKLM/HKU; RegUnLoadKey unloads a previously mounted hive, once handles close. RegRestoreKey restores values/subkeys under the chosen target from saved file. These are privileged operations intended for backup/recovery. Do not assume Save reflects application-level consistency or ACL equivalence across OS and security contexts. Import of .reg text merges data, while binary restore replaces subtree contents. Other APIs include RegLoadAppKey for an application hive accessible through a handle, RegReplaceKey for specialized reboot-based replacement; those are not ordinary administration, and are not used here. No live system hive replacement.

### 3.2 Prepare safe source and file, save binary hive

Same approved elevated x64 console from Section 2 after cleanup. Use a unique HKLM\Software leaf and a separate unused HKLM root mount point. Put backup in unique admin profile directory (verify location access; no use of network/shared folders).

```powershell
$hiveId = 'HBRegHive-' + [guid]::NewGuid().ToString('N')
$hiveSource = "HKLM:\Software\$hiveId"
$hiveNative = "HKLM\Software\$hiveId"
$mountId = "$hiveId-Mount"
$mountPath = "HKLM:\$mountId"
$mountNative = "HKLM\$mountId"
$hiveDir = Join-Path $env:LOCALAPPDATA $hiveId
$hiveFile = Join-Path $hiveDir 'snapshot.hiv'
foreach ($p in @($hiveSource,$mountPath,$hiveDir)) {
    if (Test-Path -LiteralPath $p -ErrorAction Stop) { throw 'Unexpected existing resource' }
}
New-Item -Path $hiveSource -ErrorAction Stop | Out-Null
New-ItemProperty -LiteralPath $hiveSource -Name Number -PropertyType DWord -Value 42 -ErrorAction Stop | Out-Null
New-ItemProperty -LiteralPath $hiveSource -Name Text -PropertyType String -Value 'before' -ErrorAction Stop | Out-Null
New-Item -ItemType Directory -Path $hiveDir -ErrorAction Stop | Out-Null
$hiveOwner = [Security.Principal.WindowsIdentity]::GetCurrent().User.Value
function Assert-HBHiveScope {
    if ($hiveId -notmatch '^HBRegHive-[0-9a-f]{32}$' -or $hiveSource -ne "HKLM:\Software\$hiveId" -or
        $hiveNative -ne "HKLM\Software\$hiveId" -or $mountId -ne "$hiveId-Mount" -or
        $mountPath -ne "HKLM:\$mountId" -or $mountNative -ne "HKLM\$mountId" -or
        $hiveDir -ne (Join-Path $env:LOCALAPPDATA $hiveId) -or $hiveFile -ne (Join-Path $hiveDir 'snapshot.hiv') -or
        [Security.Principal.WindowsIdentity]::GetCurrent().User.Value -ne $hiveOwner) { throw 'Scope differs' }
}
Assert-HBHiveScope
if (Test-Path -LiteralPath $hiveFile -ErrorAction Stop) { throw 'Backup exists' }
reg.exe save $hiveNative $hiveFile
if ($LASTEXITCODE -ne 0) { throw 'Save failed; check approved backup privileges, do not bypass' }
$originalHash = (Get-FileHash -LiteralPath $hiveFile -Algorithm SHA256 -ErrorAction Stop).Hash
$stream = [IO.File]::OpenRead($hiveFile)
try {
    $header = New-Object byte[] 4
    if ($stream.Read($header,0,4) -ne 4) { throw 'Truncated file' }
    $magic = [Text.Encoding]::ASCII.GetString($header)
    [pscustomobject]@{File=$hiveFile;Bytes=$stream.Length;Header=$magic;SHA256=$originalHash}
    if ($magic -ne 'regf') { throw 'Unexpected hive signature' }
} finally { $stream.Dispose() }
```

Expected binary signature regf, not proof all cells or recovery state valid. Only the supported registry loader can establish usability on target version. Inspect file ACL with Get-Acl and verify it is protected. Do not change privileges or access controls globally if save fails. For this lab data are synthetic and not account secrets. Save command requires privileges; use approved administrator and check documented errors. Never run reg save on SAM/SECURITY or sensitive application stores.

### 3.3 Mount a separate working copy, review and unload

Use a verified byte-for-byte copy of the original, because loading/unloading can change the copy or create supporting logs. Keep original unchanged for restore. Use native query to avoid keeping .NET key handles open. Do not use Set-Location into mounted hive and do not leave Registry Editor open there.

```powershell
Assert-HBHiveScope
$workingHive = Join-Path $hiveDir 'mount-copy.hiv'
if ((Test-Path -LiteralPath $workingHive -ErrorAction Stop) -or
    (Test-Path -LiteralPath $mountPath -ErrorAction Stop)) { throw 'Working copy/mount already exists' }
if ((Get-FileHash -LiteralPath $hiveFile -Algorithm SHA256 -ErrorAction Stop).Hash -ne $originalHash) { throw 'Original backup changed' }
Copy-Item -LiteralPath $hiveFile -Destination $workingHive -ErrorAction Stop
if ((Get-FileHash -LiteralPath $workingHive -Algorithm SHA256 -ErrorAction Stop).Hash -ne $originalHash) { throw 'Copy differs' }
$mounted = $false
try {
    reg.exe load $mountNative $workingHive
    if ($LASTEXITCODE -ne 0) { throw 'Mount failed' }
    $mounted = $true
    reg.exe query $mountNative /v Number
    if ($LASTEXITCODE -ne 0) { throw 'Mounted query failed' }
    reg.exe query $mountNative /v Text
    if ($LASTEXITCODE -ne 0) { throw 'Mounted query failed' }
    reg.exe compare $hiveNative $mountNative /s /oa
    if ($LASTEXITCODE -ne 0) { throw 'Mounted copy data differs' }
} finally {
    if ($mounted) {
        reg.exe unload $mountNative
        if ($LASTEXITCODE -ne 0) { throw 'Unload failed; close only lab handles, do not delete mount' }
    }
}
if (Test-Path -LiteralPath $mountPath -ErrorAction Stop) { throw 'Mount still present' }
```

Expected Number DWORD 42 and Text "before"; compare 0. This is a copy mounted into the namespace, not the original source key. Do not leave mounted while copying or deleting files. If unload fails, identify exact open lab handles (e.g. your shell/regedit); do not terminate system processes or force removal. Retain VM snapshot if mount ownership ambiguous. Supporting log files in this working folder are recovery data, not audit evidence.

### 3.4 Restore exact disposable subtree and compare

This is intentionally destructive only to our new known leaf. It must not be used to restore an existing application without approved recovery and backup of its current state. Close any open handles first. Confirm exact baseline and backup hash, then mutate two values to establish a difference and an added value that should disappear.

```powershell
Assert-HBHiveScope
if ((Test-Path -LiteralPath $mountPath) -or
    (Get-FileHash -LiteralPath $hiveFile -Algorithm SHA256 -ErrorAction Stop).Hash -ne $originalHash) { throw 'Unexpected recovery state' }
$k = Get-Item -LiteralPath $hiveSource -ErrorAction Stop
try {
    if ($k.SubKeyCount -ne 0 -or $k.ValueCount -ne 2 -or
        $k.GetValueKind('Number') -ne 'DWord' -or $k.GetValue('Number') -ne 42 -or
        $k.GetValueKind('Text') -ne 'String' -or $k.GetValue('Text') -ne 'before') { throw 'Unexpected source baseline' }
} finally { $k.Dispose() }
Set-ItemProperty -LiteralPath $hiveSource -Name Number -Value ([int]99) -ErrorAction Stop
New-ItemProperty -LiteralPath $hiveSource -Name Extra -PropertyType String -Value 'added' -ErrorAction Stop | Out-Null
# Source is isolated; restore replaces content under this exact key only.
reg.exe restore $hiveNative $hiveFile
if ($LASTEXITCODE -ne 0) { throw 'Restore failed; do not broaden target' }
$k = Get-Item -LiteralPath $hiveSource -ErrorAction Stop
try {
    if ($k.SubKeyCount -ne 0 -or $k.ValueCount -ne 2 -or
        $k.GetValueNames() -contains 'Extra' -or $k.GetValueKind('Number') -ne 'DWord' -or
        $k.GetValue('Number') -ne 42 -or $k.GetValueKind('Text') -ne 'String' -or
        $k.GetValue('Text') -ne 'before') { throw 'Restore did not establish expected state' }
    [pscustomobject]@{Number=$k.GetValue('Number');Text=$k.GetValue('Text');ExtraPresent=$false}
} finally { $k.Dispose() }
```

Compare with main book's text merge: .reg imported the old value but left the extra. Here binary restore should replace subtree contents and remove Extra. This proves checked data recovery only, not identical ACL, timestamps, or system state. Full backup tests must include owner/DACL/SACL, application consistency, dependencies and restoration in an approved recovery environment.

### 3.5 Teardown and preserve evidence

```powershell
Assert-HBHiveScope
if (Test-Path -LiteralPath $mountPath -ErrorAction Stop) { throw 'Unmount verified lab hive first' }
$k = Get-Item -LiteralPath $hiveSource -ErrorAction Stop
try {
    if ($k.SubKeyCount -ne 0 -or $k.ValueCount -ne 2 -or
        $k.GetValueKind('Number') -ne 'DWord' -or $k.GetValue('Number') -ne 42 -or
        $k.GetValueKind('Text') -ne 'String' -or $k.GetValue('Text') -ne 'before') { throw 'Unexpected restored key' }
} finally { $k.Dispose() }
Remove-Item -LiteralPath $hiveSource -ErrorAction Stop
if (Test-Path -LiteralPath $hiveSource -ErrorAction Stop) { throw 'Source still present' }
Get-ChildItem -LiteralPath $hiveDir -Force | Select-Object Name,Length,Attributes
```

Keep backup artifacts privately for evidence or remove via File Explorer after verifying only our snapshot.hiv, mount-copy.hiv and associated recovery files are present and the mount is absent. Do not recursively delete the entire profile directory or unknown files; exact folder name must match the generated GUID. VM revert is the safest fallback if any guard failed. System-level backup, restore and VSS require separate recovery procedure.

## 4. Application implementation patterns

### 4.1 Choose the correct API and caller context

| Interface | Select when | Details |
|---|---|---|
| Win32 RegOpenKeyEx/RegGetValue | Native service/driver-adjacent user-mode program | Request least rights, distinguish return codes, validate type/length |
| .NET RegistryKey | Managed service or PowerShell | Explicit Hive/View, GetValueKind, raw read, close handle |
| PowerShell provider | Admin script | Identity and process view; dynamic property types; error handling |
| reg.exe | Terminal, simple exact query | Inspect native exit code and quote arguments |
| RegNotifyChangeKeyValue | Long-lived local consumer | Coalesced notification, re-arm, re-read, cancel and handle deletion |
| StdRegProv / remote registry | Authorized remote management | Remote identity/architecture, permissions and transport; later Chapter 14 |
| RegSaveKey / RegRestoreKey | Approved backup/recovery | Specific privileges, sensitive artifacts, isolation |

Native string contracts differ: Unicode byte count includes terminating NUL where specified; REG_MULTI_SZ normally has extra terminating NUL; always validate type/size. On changing data size, handle ERROR_MORE_DATA with bounded retry; registry enumeration can change during reads. Avoid parsing human-formatted reg.exe text for application logic. Use documented defaults for missing, not access denial (fail closed for security settings).

### 4.2 Snapshot, revalidate and apply

```mermaid
flowchart TD
    A["Open approved key with least rights"] --> B["Read required typed configuration"]
    B --> C{"Valid schema?"}
    C -->|No| D["Reject / keep documented last-known-good or fail safe"]
    C -->|Yes| E["Compute complete new immutable config snapshot"]
    E --> F["Atomically replace in-process reference"]
    F --> G["Report effective state"]
    N["Registry notification or approved reload"] --> B
    G --> H["Independently verify application behavior"]
```

Atomic [all-or-nothing at a defined boundary] replacement of in-process config is not a guarantee that multiple registry reads formed a consistent atomic snapshot. If writers set several values independently, a reader can observe mixed generations. Coordinate updates (e.g., application-owned lock and version/commit marker with documented writer protocol), validate before applying, re-read if generation changes, and use one value or application store supporting required consistency. Do not assume RegFlushKey is transaction commit, or use KTM registry transactions to replace a documented app lifecycle without checking support.

### 4.3 Monitoring, recovery and attribution are separate

| Question | Best evidence |
|---|---|
| What value is current? | Exact typed query in intended view and identity |
| When did the key change? | RegQueryInfoKey last-write and matching event timestamps; not actor |
| Has anything changed since watcher armed? | Notification and independent read; not count of changes |
| Who wrote which value? | Matching Security 4657 or configured telemetry; process/identity/time correlation |
| Did application use it? | Actual service/task output or behavioral measurement |
| Can it recover after lost settings? | Controlled restore plus application verification; compare security descriptor separately |

No single registry read or event answers all questions.

## 5. Verification and references

### 5.1 Acceptance

| Lab | Expected | Actual |
|---|---|---|
| Metadata and notification | Negative unrelated write, positive watched write, re-arm signal and key time advance | Untested |
| Different logical views | DWORD 32 vs 64 at same relative path, default provider shows 64 | Untested |
| Binary save | Nonempty file, expected header and hash | Untested |
| Mount and compare | Comparison 0, exact unused mount removed | Untested |
| Restore | Number 42/Text before, Extra absent | Untested |
| Cleanup | Own leaves gone, mount absent, artifacts accounted for | Untested |

### 5.2 Microsoft references and next step

- [RegQueryInfoKeyW](https://learn.microsoft.com/en-us/windows/win32/api/winreg/nf-winreg-regqueryinfokeyw), [RegNotifyChangeKeyValue](https://learn.microsoft.com/en-us/windows/win32/api/winreg/nf-winreg-regnotifychangekeyvalue), [registry key access rights](https://learn.microsoft.com/en-us/windows/win32/sysinfo/registry-key-security-and-access-rights).
- [RegistryKey.OpenBaseKey](https://learn.microsoft.com/en-us/dotnet/api/microsoft.win32.registrykey.openbasekey), [RegistryView](https://learn.microsoft.com/en-us/dotnet/api/microsoft.win32.registryview), [Registry redirector](https://learn.microsoft.com/en-us/windows/win32/winprog64/registry-redirector), [alternate view access](https://learn.microsoft.com/en-us/windows/win32/winprog64/accessing-an-alternate-registry-view).
- [Registry files](https://learn.microsoft.com/en-us/windows/win32/sysinfo/registry-files), [reg save](https://learn.microsoft.com/en-us/windows-server/administration/windows-commands/reg-save), [reg load](https://learn.microsoft.com/en-us/windows-server/administration/windows-commands/reg-load), [reg unload](https://learn.microsoft.com/en-us/windows-server/administration/windows-commands/reg-unload), [reg restore](https://learn.microsoft.com/en-us/windows-server/administration/windows-commands/reg-restore).

[Back to Chapter 07](registry-complete.md) · [08 Storage, file systems and SMB](../../storage/docs/storage-complete.md) · [22 Backup and recovery](../../recovery/docs/backup-bare-metal-forest.md)
