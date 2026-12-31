# Application crashes, hangs and WinDbg: ProcDump, WER and dump analysis

**Chapter 16 · Further study 16.12 — Diagnostic tools**

[Main lesson](system-and-performance.md) · [Course map](../../overview/docs/overview-complete.md#reading-order) · [← Previous](system-device-diagnostics.md) · [Next →](diagnostic-operations.md)

> Draft · disposable VM; explicit approval to collect dumps of only the benign test process. No credential/security process dumps, no kernel crash induction, no upload to external services. Live test pending.

## 1. What is a dump?

```mermaid
flowchart LR
    A["Exception, hang or manual trigger"] --> C["WER / ProcDump / approved debugger"]
    C --> D["Dump file: context and selected memory"]
    D --> S["WinDbg + matching symbols"]
    S --> T["Threads, modules, exception, stack"]
    T --> V["Hypothesis tested against event and workload"]
    A --> L["Application/System events where applicable"]
```

A crash is unhandled exception/termination (or kernel bug check). A hang is lack of progress, not necessarily high CPU. A dump is a snapshot of process or kernel state at capture point, not full execution history. Minidump contains selected metadata/memory; full process dump includes much more mapped memory, can contain passwords, keys, PII and data. Minidumps can also contain secrets. Kernel small/kernel/automatic/complete memory dumps have different scopes and pagefile/disk requirements. See [internals](../../internals/docs/kernel-drivers-memory.md) for kernel crash model. Do not collect sensitive process dumps; use restricted artifacts and least scope.

| Tool | What it does |
|---|---|
| Task Manager Details → Create dump file (if available) | manual process snapshot, scope may be large |
| ProcDump | manual or trigger-based process dumps |
| WER LocalDumps | configured per-app crash dumps when eligible |
| WinDbg | offline dump/debugging and extension analysis |
| WPR/WPA | timing history; different from dump snapshot |
| Application / System logs | error/termination and context, no full memory |

## 2. ProcDump options and bounded lab

Obtain signed Microsoft Sysinternals ProcDump matching architecture. Read procdump.exe -? (installed version). -mm mini dump, -ma full process dump (do not use for this lab), -n count, -s consecutive seconds/interval according to trigger, -c CPU threshold, -m commit threshold, -h hung window, -e unhandled exception (first-chance if configured), -w waits for launch. Avoid broad process-name matching, persistent monitoring or debugger installation (-i) without authorization. CPU threshold behavior may depend on core normalization and version; read help. Triggers collect sensitive state and can disrupt performance.

Use a clean lab shell A (no credentials/data/other workload), write PID, rest 30 seconds:
```powershell
$PID
Start-Sleep -Seconds 30
```

In authorized console B verify actual PID/start and path; substitute exact PID from A. Use approved local restricted output directory:
```powershell
$targetPid = 1234 # Replace with exact lab shell PID, not a system process.
Get-Process -Id $targetPid | Select Id,ProcessName,StartTime,Path
$dir = Join-Path $env:LOCALAPPDATA ('HBDump-'+[guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory $dir | Out-Null
# Continue only after verifying lab identity and approval.
procdump.exe -mm $targetPid (Join-Path $dir 'lab-mini.dmp')
Get-ChildItem -LiteralPath $dir -Filter '*.dmp' | Select Name,Length,LastWriteTime
```

Even mini capture pauses or burdens process briefly. For diagnostic practice use manual trigger instead of forcing a crash. Optionally inspect -n 2 -s 5 for two spaced snapshots of *same owned disposable process*; stop only your capture. No use on LSASS, browser with real sessions, password managers, AV/EDR or other sensitive processes. No dump contents extraction for credentials. Keep file private; close lab shell normally.

## 3. Windows Error Reporting (WER)

WER records eligible crash reports and can be configured for per-application local dumps. Registry location HKLM\SOFTWARE\Microsoft\Windows\Windows Error Reporting\LocalDumps\<executable>.exe. DumpFolder REG_EXPAND_SZ, DumpCount REG_DWORD limits count, DumpType REG_DWORD 0 custom, 1 mini, 2 full. WER LocalDumps can work independently of ordinary WER reporting; unsupported custom crash reporters or service account directory permissions affect behavior. Never set global full dump collection for all processes. Check existing per-app config and ACL; do not enable in diagnostic snapshot. For a specifically approved test application, document existing key/values, create protected folder writable by that app identity, set per-app mini dump/count via Registry Editor or authorized registry automation, test only naturally occurring lab crash, revert exactly recorded settings. Don't overwrite a shared configuration. See [Registry](../../registry/docs/registry-complete.md).

```powershell
Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows\Windows Error Reporting\LocalDumps' -ErrorAction SilentlyContinue |
    Select DumpFolder,DumpCount,DumpType
Get-WinEvent -FilterHashtable @{LogName='Application';Id=1000,1001,1002;StartTime=(Get-Date).AddDays(-1)} -MaxEvents 30 |
    Select TimeCreated,ProviderName,Id,RecordId,Message
```

1000 crash can include faulting application/module, exception code, offset; 1001 report bucket, 1002 hang where emitted. Exact provider and fields, not ID alone. Faulting module may be victim rather than root cause. Kernel dumps usually %SystemRoot%\MEMORY.DMP or Minidump directory per system settings; Kernel-Power 41 is unclean shutdown symptom. No kernel crash lab here.

## 4. WinDbg offline analysis

Install approved WinDbg or Debugging Tools for Windows with correct architecture/permissions. Open local lab dump (File → Open dump file / Ctrl+D). Symbols map machine addresses to named functions/types; require matching binary/PDB, not just OS release. Use authorized symbol cache/path, not unapproved external downloads. For controlled Microsoft-symbol network where permitted .symfix points to Microsoft symbol server; otherwise set approved local path with .sympath. .reload reloads symbols. No live attach required.

```text
.sympath
.reload
vertarget
lm
~
~* kb
!analyze -v
```

| Command | Purpose |
|---|---|
| vertarget | dump target OS/context |
| lm / lmvm module | loaded modules, specific image details |
| ~ / ~* kb | list/select all user-mode thread stacks |
| k, kb, kp | current stack with differing details |
| .ecxr | switch to recorded exception context in applicable crash dump |
| !analyze -v | verbose analysis of exception/bugcheck when present |
| !analyze -hang | hang analysis where supported |
| .bugcheck | kernel bug check parameters (kernel dump) |
| !thread / !process | kernel extensions when appropriate data available |

The manual sleep dump does not contain a crash; !analyze may report no exception or limited data. Observe wait stack and module list, not invented exception. Missing symbols or optimized code limits stack detail. Not every extension works for every dump type; don't attempt arbitrary memory reads or secret extraction. Correlate multiple approved samples, app error logs and source code/version. A stack is one moment; WPR can reveal preceding wait history. Preserve artifact hash and restricted access, delete only lab dump per policy after verification.

References: [ProcDump](https://learn.microsoft.com/en-us/sysinternals/downloads/procdump) · [WER LocalDumps](https://learn.microsoft.com/en-us/windows/win32/wer/collecting-user-mode-dumps) · [WinDbg !analyze](https://learn.microsoft.com/en-us/windows-hardware/drivers/debuggercmds/-analyze) · [kernel dump analysis](https://learn.microsoft.com/en-us/windows-hardware/drivers/debugger/analyzing-a-kernel-mode-dump-file-with-windbg).
