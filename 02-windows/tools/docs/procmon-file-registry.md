# Process Monitor: file, registry, process and network operation tracing

**Chapter 16 · Further study 16.07 — Diagnostic tools**

[Main lesson](system-and-performance.md) · [Course map](../../overview/docs/overview-complete.md#reading-order) · [← Previous](performance-counters.md) · [Next →](socket-packet-tools.md)

> Draft · isolated Windows VM, signed Microsoft Sysinternals Procmon, authorized administrative capture. Keep data local and restricted. Live test pending.

## 1. What Procmon measures

```mermaid
flowchart TD
    P["Application call"] --> U["User-mode APIs"]
    U --> K["Kernel I/O / registry / process operation"]
    K --> R["Operation result and timing"]
    K --> D["Procmon capture components"]
    R --> D
    D --> B["Buffered or backing-file events"]
    B --> F["Display filters / event properties"]
    B --> O["PML native capture / selected CSV"]
```

Procmon uses privileged tracing components to observe operations in real time, including filesystem I/O, Registry operations, process/thread activity and selected network activity. It is not a full packet analyzer, Event Log channel, syscall transcript of everything, or durable audit system. A CreateFile event can open an existing file or directory, not necessarily create it. A file operation can be satisfied by cache; physical disk response is a separate layer. Procmon may show stack information (call chain). Need correct symbols and supported rights; stack frames alone don't prove malicious intent. See [internals](../../internals/docs/internals-complete.md) and [registry](../../registry/docs/registry-complete.md).

| Column | Meaning |
|---|---|
| Sequence / Time of Day | event ordering/time, check display timezone |
| Process Name / PID / TID | executing instance and thread, PID reuse possible |
| Operation | e.g. CreateFile, ReadFile, RegOpenKey, RegQueryValue |
| Path | object observed; may be normalized differently |
| Result | status such as SUCCESS, NAME NOT FOUND, ACCESS DENIED |
| Detail | requested access, disposition, lengths, registry type, etc. |
| Duration | operation elapsed interval; not whole app latency |

NAME NOT FOUND may be ordinary DLL/config search. BUFFER OVERFLOW in API probe can be normal size discovery. ACCESS DENIED may be expected; read desired access, caller identity and security descriptor. Don't interpret every failed operation as incident.

## 2. GUI controls and filtering

Get signed binary via Sysinternals official source. Launch appropriate architecture as authorized administrator. Immediately Ctrl+E stop capture; Ctrl+X clears only Procmon displayed capture. Filter → Filter (Ctrl+L). Select Process ID is exact test PID → Include → Add. Add Path contains unique marker → Include when focusing on that file. Use operation filters to refine. Rules on same attribute can match alternatives; different included attributes combine restrictions, exclusions override; inspect actual displayed behavior and captured count. Avoid broad Exclude rules that hide important evidence. Highlight filter is visual, not removal.

Toolbar category toggles: Registry, File System, Network, Process/Thread, Profiling as supported. Use non-destructive display filtering first. By default filtered-out events can still be captured; Filter → Drop Filtered Events discards excluded data at collection time and cannot recover it. Use only when approved and filter validated; not default for evidence. Capture backing file limits/resources depend on chosen mode; specify short duration and monitor storage. A PML retains richer metadata/stacks, CSV only selected text fields. Save native PML to approved directory, select all events or displayed events deliberately; export separate filtered copy. Never submit raw trace externally.

## 3. Lab: file and registry reads with exact ownership

In console A:
```powershell
$marker = 'HBProcmon-' + [guid]::NewGuid().ToString('N')
$p = Join-Path $env:TEMP ($marker + '.txt')
Write-Host "PID=$PID MARKER=$marker"
```

In Procmon filter exact PID. Resume capture. Quickly perform in A:
```powershell
try {
    Set-Content -LiteralPath $p -Value 'safe marker'
    Get-Content -LiteralPath $p
    Get-Content -LiteralPath ($p+'.missing') -ErrorAction SilentlyContinue
    Get-ItemProperty 'HKCU:\Environment' -ErrorAction SilentlyContinue | Out-Null
} finally {
    Remove-Item -LiteralPath $p -ErrorAction SilentlyContinue
}
```

Stop immediately. First filter Path contains marker, compare successful create/open/read/write versus missing path; exact operation sequence depends on PowerShell implementation and cache. Remove path filter, inspect RegOpenKey/RegQueryValue for same PID, note key names (don't export values). Double-click event Properties → Event, Process, Stack. Identify desired/disposition access; compare user, session/start time and operation result. Tools → Process Tree shows processes from capture, Tools → File Summary/Registry Summary/Process Activity Summary where available aggregate recorded events, not all machine activity. Sort by duration to find potential stall but inspect context.

For access denied exercise choose a purposely restricted harmless file in isolated lab with pre-recorded ACL and test standard user. Use [accounts permissions](../../accounts/docs/accounts-complete.md) rather than modifying arbitrary system paths. Observe exact deny and fix ACL only if authorized.

## 4. Command-line capture

CLI options vary; check procmon64.exe /? and official help. GUI can save a filter configuration (PMC) and reload it; use approved minimal configuration. The following short isolated-VM example requires Procmon not already running and a protected empty output directory. Review EULA interactively first. CLI backing file can collect broad events; avoid real workloads and monitor disk. Do not automatically terminate other user's capture.

```powershell
$tool = 'C:\Tools\Procmon64.exe'
$dir = Join-Path $env:LOCALAPPDATA ('HBProcmonCapture-' + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory $dir | Out-Null
if (Get-Process Procmon,Procmon64,Procmon64a -ErrorAction SilentlyContinue) { throw 'Existing Procmon session; do not stop it' }
# With verified binary, approved isolated capture and accepted EULA:
& $tool -backingfile (Join-Path $dir 'capture.pml') -quiet -minimized
# Reproduce immediately, then stop only the session you started:
# & $tool -terminate -quiet
```

Start/stop manually in GUI if CLI behaves differently. Use -terminate -quiet only after confirming local session is the one you started. No boot logging in ordinary lab: boot logging changes capture lifetime and can collect extensive sensitive data. Keep trace private, check PML hash and actual timings; remove approved lab artifacts after review.

## 5. Compare with auditing

Procmon may show denied open without Security 4663; object audit requires matching subcategory, SACL and actual audited action. Security 4656 records handle request when audited, 4663 access exercised, 4657 registry value modification where configured. Sysmon 11 file create, 12–14 registry operations, 1 process create follow enabled config, not full syscall stream. A Procmon filter is not an audit policy or SIEM filter. Chapter [17 logging](../../logging/docs/logging.md) and [18 Sysmon](../../collection/docs/collection-complete.md) explain generation and forwarding. Capture source, retention, gaps and attribution separately.

References: [Process Monitor](https://learn.microsoft.com/en-us/sysinternals/downloads/procmon) · [Troubleshoot app startup with Procmon](https://learn.microsoft.com/en-us/troubleshoot/windows-client/shell-experience/troubleshoot-apps-start-failure-use-process-monitor).
