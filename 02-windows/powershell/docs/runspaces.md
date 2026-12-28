# PowerShell runspaces, concurrency, jobs and application hosting

**Chapter 03 · Further study 03.03 — PowerShell**

[Main lesson](powershell-complete.md) · [Course map](../../overview/docs/overview-complete.md#reading-order) · [← Previous further study](jea.md)

**Implementation project** · Windows PowerShell 5.1 or PowerShell 7 (marked alternatives) · no privileged operations · expanded writing pass · live test pending

Read [language and engine](powershell-complete.md#13-powershell-execution-architecture-terminal-host-engine-and-os). This project explains what a PowerShell command runs inside and how to process multiple independent work items without launching a full PowerShell process for every item.

## 1. The execution model

**A pool reuses session-state containers within one process.**

```mermaid
flowchart TD
    H["PowerShell host process"] --> P["Runspace pool, max four"]
    Q["Independent input work items"] --> B["PowerShell pipeline invocation"]
    B --> P
    P --> R1["Runspace 1, session state"]
    P --> R2["Runspace 2, session state"]
    P --> R3["Runspace 3, session state"]
    P --> R4["Runspace 4, session state"]
    R1 --> O["Object and error results"]
    R2 --> O
    R3 --> O
    R4 --> O
    O --> A["Parent collects and verifies"]
```

A process is an OS resource container; thread is schedulable execution; runspace is a PowerShell execution environment. A runspace is not automatically a separate process, security boundary, remote session or guaranteed independent CPU core. A pipeline uses one session state to execute commands. Objects in a local pipeline are live .NET objects; process-based jobs/remoting serialize most objects, which may lose methods. Runspaces in one process can share mutable reference objects; an unsynchronized List or dictionary can corrupt results if written concurrently.

| Mechanism | Isolation and overhead | Suitable work |
|---|---|---|
| Sequential foreach | Current session | Small tasks, ordered effects |
| Start-Job | Usually separate PowerShell process, serialized output | Independent longer local work |
| Invoke-Command -AsJob | Remote endpoints, serialized output | Managed remote operations |
| Start-ThreadJob (available module/edition) | Threads in same process | Low overhead independent tasks |
| ForEach-Object -Parallel (PS 7+) | Runspace-based parallel pipeline | bounded per-item tasks |
| RunspacePool API | Explicit lifecycle and concurrency | reusable tool/host and advanced control |

Jobs do not automatically persist across shell shutdown. A scheduled task or service is a separate durable mechanism. Concurrency helps when workload and resource limits allow; it is not always faster for small tasks.

### 1.1 Job, thread and runspace tradeoffs

Each thread is scheduled by Windows, each runspace holds its own PowerShell session state, and a PowerShell invocation is a pipeline linked to one runspace or pool. Concurrent work might wait on I/O; CPU-bound work competes for logical processors. Increasing throttle can create disk, network, memory or target-service pressure without improving throughput.

| Option | State boundary | Data transfer | When to choose |
|---|---|---|---|
| Sequential pipeline/foreach | Current session | Live objects | Ordered or small work |
| Process job | Separate process | Serialized results | Stronger failure isolation and independent local work |
| Thread job | Same process, runspace | Live references | Independent work with explicit synchronization |
| PSSession | Remote or other configured engine | Serialized objects | Persistent remote administration |
| ForEach-Object -Parallel | PowerShell 7 runspaces | Local object/reference semantics | Small bounded independent per-item work |
| RunspacePool | Same process, multiple reusable runspaces | Explicit API and streams | Application hosting or advanced reusable queue |

A runspace doesn't automatically inherit variables, imported modules or working directory as ordinary session state. Pass required values as arguments. A worker must not depend on shared mutable data unless a documented synchronization design protects it. Parallel operations that modify the same file, service, account or registry item can race, even if each command succeeds individually. For security, use OS identity/process boundaries and restricted endpoints; runspace separation is not isolation against untrusted code.

### 1.2 Inspect API objects

```powershell
[runspacefactory].FullName
[powershell].FullName
[System.Management.Automation.Runspaces.InitialSessionState].FullName
[runspace]::DefaultRunspace.InstanceId
Get-Command Start-Job,Receive-Job,Wait-Job,Remove-Job -Syntax
```

The System.Management.Automation assembly implements these command-hosting APIs. A .NET process references a version compatible with its target framework. An existing engine provides the types in its own runtime. Windows PowerShell 5.1 and PowerShell 7 have different assemblies; do not load both sets into the same arbitrary host to solve compatibility.

## 2. First runspace: show session state isolation

```powershell
$outer = 'outer scope'
$rs = [runspacefactory]::CreateRunspace()
$ps = [powershell]::Create()
try {
    $rs.Open()
    $ps.Runspace = $rs
    [void]$ps.AddScript({
        $inner = 'runspace scope'
        [pscustomobject]@{
            PID = $PID
            Version = $PSVersionTable.PSVersion.ToString()
            HasOuter = [bool](Get-Variable outer -ErrorAction SilentlyContinue)
            Value = $inner
        }
    }.ToString())
    $ps.Invoke()
    $ps.Streams.Error
} finally {
    $ps.Dispose()
    $rs.Dispose()
}
```

The PID should equal the parent process, while variables defined in the parent's PowerShell session don't automatically exist in new runspace. InitialSessionState defines commands, language mode, variables and modules at creation. Runspace state is not a security sandbox for hostile code.

### 2.1 Construct a pipeline without parsing input text

PowerShell.Create creates an invocation object; AddCommand adds a command in sequence, AddParameter binds a named value, AddArgument supplies positional arguments. AddScript accepts script source, so use only trusted constant script. Pipeline APIs avoid constructing command strings from paths or user values. They do not bypass authorization.

```powershell
$rs = [runspacefactory]::CreateRunspace()
$ps = [powershell]::Create()
try {
    $rs.Open()
    $ps.Runspace = $rs
    [void]$ps.AddCommand('Get-Date')
    [void]$ps.AddCommand('Select-Object').AddParameter('Property',@('Year','Month','Day'))
    $results = $ps.Invoke()
    $results | Select-Object Year,Month,Day
    $ps.InvocationStateInfo.State
    $ps.HadErrors
    $ps.Streams.Error | Select-Object FullyQualifiedErrorId,CategoryInfo
} finally {
    $ps.Dispose()
    $rs.Dispose()
}
```

The return is a collection of PSObjects. Inspect invocation state, HadErrors and error stream: successful completion can contain nonterminating errors. AddCommand is a pipeline builder; repeated AddCommand links stages. AddStatement can separate statements where supported rather than pipe objects. To invoke again, create a new PowerShell object or clear previous commands/streams and correctly manage lifetime. Never reuse one busy invocation object for concurrent calls.

## 3. Bounded reusable pool: read-only file hashing

**Async invocation and cleanup lifecycle.**

```mermaid
stateDiagram-v2
    [*] --> Created
    Created --> Queued: BeginInvoke
    Queued --> Running: available runspace
    Running --> Completed: normal return
    Running --> Failed: invocation error
    Running --> Stopped: cancellation requested
    Completed --> Collected: EndInvoke
    Failed --> Collected: capture error
    Collected --> Disposed
    Stopped --> Disposed
    Disposed --> [*]
```

Create a dedicated directory and eight harmless files (works without admin):

```powershell
$dir = Join-Path ([IO.Path]::GetTempPath()) ("HandbookPool-" + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $dir | Out-Null
1..8 | ForEach-Object {
    Set-Content -LiteralPath (Join-Path $dir "sample-$_.txt") -Value "handbook $_"
}
$files = @(Get-ChildItem -LiteralPath $dir -File)
```

Save the following as Run-LabHash.ps1 or execute in the same shell after defining files. It limits simultaneously executing work to four runspaces in one pool and bounds wait per item. For very large input, queue small batches rather than starting millions of PowerShell objects.

```powershell
$pool = [runspacefactory]::CreateRunspacePool(1,4)
$work = New-Object 'System.Collections.Generic.List[object]'
$results = New-Object 'System.Collections.Generic.List[object]'
$worker = {
    param([string]$Path)
    try {
        $h = Get-FileHash -LiteralPath $Path -Algorithm SHA256 -ErrorAction Stop
        [pscustomobject]@{ Path=$Path; Hash=$h.Hash; Success=$true; Error=$null }
    } catch {
        [pscustomobject]@{ Path=$Path; Hash=$null; Success=$false; Error=$_.Exception.Message }
    }
}
try {
    $pool.Open()
    foreach ($file in $files) {
        $ps = [powershell]::Create()
        try {
            $ps.RunspacePool = $pool
            [void]$ps.AddScript($worker.ToString()).AddArgument($file.FullName)
            $async = $ps.BeginInvoke()
            $work.Add([pscustomobject]@{ PS=$ps; Async=$async; Path=$file.FullName })
        } catch {
            $ps.Dispose()
            throw
        }
    }
    foreach ($item in $work) {
        try {
            if (-not $item.Async.AsyncWaitHandle.WaitOne(30000)) {
                $item.PS.Stop()
                $results.Add([pscustomobject]@{ Path=$item.Path; Hash=$null; Success=$false; Error='Timed out' })
                continue
            }
            foreach ($value in $item.PS.EndInvoke($item.Async)) { $results.Add($value) }
            foreach ($err in $item.PS.Streams.Error) {
                $results.Add([pscustomobject]@{ Path=$item.Path; Hash=$null; Success=$false; Error=$err.ToString() })
            }
        } catch {
            $results.Add([pscustomobject]@{ Path=$item.Path; Hash=$null; Success=$false; Error=$_.Exception.Message })
        }
    }
} finally {
    foreach ($item in $work) {
        try {
            if (-not $item.Async.IsCompleted) { $item.PS.Stop() }
        } finally { $item.PS.Dispose() }
    }
    $pool.Dispose()
}
$results | Sort-Object Path | Format-Table Path,Hash,Success,Error
```

BeginInvoke returns asynchronous handle; EndInvoke collects results once, may throw if invocation fails, and only should be used for that handle. Stop requests cancellation; it is not a guaranteed hard timeout of unmanaged code. A 30 second wait per item is not a global deadline. Use separate process isolation for work requiring a reliably killable boundary. Dispose all pipelines and pool even on error. Use fixed worker code and AddArgument rather than interpolating paths into scripts. Never store sensitive arguments in diagnostic dumps. The pool reuses workers; initialize modules inside worker or construct an appropriate InitialSessionState, and avoid assuming worker state resets between items.

### 3.1 Understand the asynchronous API lifecycle

| API | Lifecycle role |
|---|---|
| RunspaceFactory.CreateRunspacePool(min,max) | Define pool size before opening |
| pool.Open() | Initialize reusable execution environments |
| PowerShell.Create() | One invocation for one work item |
| RunspacePool property | Attach invocation to the pool |
| AddCommand/AddParameter or fixed AddScript/AddArgument | Construct trusted pipeline |
| BeginInvoke() | Queue/start asynchronous execution |
| AsyncWaitHandle.WaitOne(timeout) | Wait for completion signal, not forced cancellation |
| EndInvoke(asyncResult) | Collect output for that invocation with its matching handle |
| Streams.Error/Warning/Verbose/... | Inspect separate records |
| Stop() / Dispose() | Request cancellation and release owned resources |

Pool width bounds simultaneously executing work, not the number of queued invocation objects. The lab creates eight invocation objects and a pool of at most four. For very large lists, use bounded batches or a producer/consumer queue with backpressure; opening one million PowerShell objects defeats the limit. A time-out on the caller's wait does not guarantee a hung native call stops. `Stop()` may itself wait; use process-level isolation with reviewed termination policy for stronger deadlines. Keep result/error identity per work item.

```mermaid
sequenceDiagram
    participant P as Parent
    participant Q as Pool queue
    participant R as Runspace worker
    participant O as Results
    P->>Q: BeginInvoke + item arguments
    Q->>R: Available worker
    R->>R: Execute trusted pipeline
    R-->>O: Success and error records
    O-->>P: Completion handle signaled
    P->>O: EndInvoke and inspect streams
    P->>P: Verify one result per input, then dispose
```

If using PSDataCollection for streamed asynchronous input, completing input is required for invocation to finish; choose appropriate BeginInvoke overload, mark input complete, and synchronize event callbacks. Output ordering of separate invocations is not guaranteed. A worker can emit additional records unexpectedly; normalize the result at the parent boundary. The test below verifies paths as well as hashes; identical file contents are not a sufficient identity.

### Verify results independently

```powershell
$serial = $files | ForEach-Object {
    Get-FileHash -LiteralPath $_.FullName -Algorithm SHA256
}
$results | Where-Object { -not $_.Success }
Compare-Object -ReferenceObject @($serial.Hash | Sort-Object) -DifferenceObject @($results.Hash | Sort-Object)
```

Expected no errors and no differences. For a failure test, add a nonexistent path as one work item and verify one failure object while others succeed; do not delete real data. In production also validate one result per input and compare keyed by full path, not hash multiset. Results may arrive out of order. Avoid concurrent appends to one output CSV; collect and write once on parent thread.

### 3.2 Validate one result per path, not just hash counts

```powershell
$seen = @($results | Group-Object Path | Where-Object Count -ne 1)
if ($seen.Count -or $results.Count -ne $files.Count) {
    throw 'Duplicate or missing result rows'
}
foreach ($file in $files) {
    $match = @($results | Where-Object Path -eq $file.FullName)
    if ($match.Count -ne 1 -or -not $match[0].Success) {
        throw "Unverified path $($file.Name)"
    }
    $expectedHash = (Get-FileHash -LiteralPath $file.FullName -Algorithm SHA256).Hash
    if ($expectedHash -ne $match[0].Hash) { throw "Hash mismatch $($file.Name)" }
}
'One matching successful result per file'
```

The worker result contains path/hash/status/error. Use this keyed validation for the all-success run. For a deliberate missing-path case, preserve the expected input list, assert exactly one matching failure row and no lost unrelated successes. Do not hash or disclose confidential input files. Read-only file hash calculation can still fail due to ACLs, locks or file changes during computation; compare a stable workload.

## 4. PowerShell 7 short parallel form

Run this section in pwsh 7+, not Windows PowerShell 5.1:

```powershell
$files | ForEach-Object -Parallel {
    try {
        Get-FileHash -LiteralPath $_.FullName -Algorithm SHA256 -ErrorAction Stop
    } catch {
        Write-Error $_
    }
} -ThrottleLimit 4
```

Using: scope passes variables from caller to parallel block; shared references need thread-safe design. ThrottleLimit bounds active work, not total input queue memory. -AsJob returns a job for later Receive-Job; -TimeoutSeconds behavior and parameter compatibility depend on version. Verify Get-Help ForEach-Object -Full. Compare Measure-Command across sequential/parallel for representative data, storage and CPU. Do not benchmark production by saturating disks. For process jobs:

```powershell
$j = Start-Job -ScriptBlock { Get-Date; Get-Process -Id $PID }
try {
    Wait-Job $j -Timeout 30 | Out-Null
    Receive-Job $j -Keep
    $j.ChildJobs | Select State,JobStateInfo
} finally {
    if ($j.State -eq 'Running') { Stop-Job $j }
    Remove-Job $j
}
```

Use job state and error records; completed is not proof every command succeeded. Native exit codes ($LASTEXITCODE) and PowerShell terminating/nonterminating errors differ; worker should explicitly report exit code for native programs.

### 4.1 Compare process and thread job parameters

| Job command | Principal options |
|---|---|
| Start-Job | `-ScriptBlock`, `-ArgumentList`, `-InitializationScript`, `-Name`, `-FilePath` (alternative modes) |
| Start-ThreadJob (if installed) | `-ScriptBlock`, `-ArgumentList`, `-ThrottleLimit`; same process |
| Wait-Job | `-Job` / `-Id`, `-Timeout`, `-Any`, `-Force` where appropriate |
| Get-Job | `-Name`, `-Id`, `-State`; inspect only intended jobs |
| Receive-Job | `-Job`, `-Keep`, `-Wait`, `-AutoRemoveJob` in compatible set |
| Stop-Job | Stop chosen job, cancellation not a guarantee of immediate I/O termination |
| Remove-Job | Remove chosen job from current job repository |
| ForEach-Object -Parallel | PS7: `-ThrottleLimit`, `-TimeoutSeconds`, `-AsJob` depending on parameter set, `-UseNewRunspace` in newer versions |

```powershell
$j = Start-Job -Name HBProcessJob -ScriptBlock {
    [pscustomobject]@{PID=$PID;Time=(Get-Date)}
}
try {
    if (-not (Wait-Job -Job $j -Timeout 20)) { throw 'Job wait expired' }
    $value = @(Receive-Job -Job $j -ErrorAction Stop)
    if ($j.State -ne 'Completed' -or $value.Count -ne 1) { throw 'Job failed' }
    [pscustomobject]@{ParentPID=$PID;WorkerPID=$value[0].PID;Type=$value[0].PSObject.TypeNames[0]}
} finally {
    if ($j.State -notin 'Completed','Failed','Stopped') { Stop-Job -Job $j }
    Remove-Job -Job $j
}
```

A process job's PID differs from parent; thread jobs (when installed) can have same PID. PowerShell 7 reuses runspaces by default for parallel pipelines in newer releases; local shared reference data captured through `$using:` can be mutated, so prefer immutable per-item input and return independent keyed rows. Do not use shared arrays via += or concurrent Export-Csv -Append. Compare parallel and serial performance only after validating the same results.

## 5. Hosting and advanced design

A .NET host references the compatible System.Management.Automation assembly / PowerShell SDK version. Create InitialSessionState appropriate to app, add explicit approved commands, open runspace or pool, construct pipelines with AddCommand and AddParameter, optionally stream via PSDataCollection and event handlers. Avoid evaluating untrusted text with AddScript. Use separate OS identities and process-level isolation where security boundaries are needed. Never load arbitrary user modules into a privileged host.

Useful types: RunspaceFactory, Runspace, RunspacePool, PowerShell, PSObject, PSDataCollection, ErrorRecord, InvocationStateInfo. APIs expose progress, warning, verbose, information, debug, error and success streams; host may choose what to display and log. When asynchronously consuming PSDataCollection, synchronize event handling and do not assume event order equals job completion. UI host must marshal updates to its UI thread; don't update controls inside background worker directly.

Production checklist: deterministic input, bounded concurrency and queue, timeout/cancellation policy, retry idempotent operations only, separate per-item results, structured error capture, no shared writable state unless thread-safe, credential/authorization boundaries, telemetry, independent correctness tests, disposal on exceptions. For remote administration use fan-out with appropriate PSSessions and server throttles; never launch massive unbounded changes.

### 5.1 Measure throughput and validate queue behavior

Use eight benign files from this lab, not an entire production share. Measure sequential and pooled elapsed wall time, CPU, process private bytes/handles and completed work item count. For small hashes startup/setup overhead can dominate. Vary maximum workers 1, 2 and 4 in separate runs, keeping the same file inputs and verification. Record version, storage type and whether files were already cached. Do not infer faster throughput solely from elapsed time when failed tasks were dropped.

```powershell
$serialTime = Measure-Command {
    $serialCheck = @($files | ForEach-Object { Get-FileHash -LiteralPath $_.FullName -Algorithm SHA256 })
}
[pscustomobject]@{
    Items=$serialCheck.Count
    Seconds=$serialTime.TotalSeconds
    PID=$PID
    PrivateBytes=(Get-Process -Id $PID).PrivateMemorySize64
}
```

Measure-Command executes its script block; it is not a dry run. For pooled elapsed time surround the actual pool lifecycle with a Stopwatch and include whether creation/cleanup is part of the measurement. Avoid saturating disk/storage, fan-out targets or remote hosts. For scheduling outside a CLI lifetime, use [Chapter 06](../../scheduled-tasks/docs/task-scheduler-reference.md); for constrained remote administration use [JEA](jea.md). For memory and thread diagnostics, see [Chapter 02 internals](../../internals/docs/internals-complete.md).

### 5.2 Embedding the engine in an application

The hosting process creates InitialSessionState, configures known modules/commands, opens a runspace/pool, creates a PowerShell pipeline, binds parameters, invokes and collects PSObjects plus all diagnostic streams. For a UI, callbacks from background work must marshal data to the UI thread. For a service, use a deliberately scoped OS identity and ensure cancellation/disposal on shutdown. Avoid running third-party script bodies in a privileged in-process host. If command input comes from a network request, use a fixed operation/parameter schema and enforce resource authorization at the OS/service boundary. InitialSessionState limits available definitions; it is not a substitute for an OS sandbox.

## 6. Troubleshooting and cleanup

| Symptom | Inspect |
|---|---|
| Variable missing | New runspace session state; explicit args |
| Module missing | Edition, PSModulePath, initial state and module version |
| Hang | Async invocation state, wait deadline, worker I/O |
| Corrupt output | Shared mutable object/writes, grouping by input |
| High memory/handles | Queue length, disposed pipelines and pool |
| Faster serial | Work size vs overhead, I/O/CPU contention |

Clean up only directory created by this lab after saving evidence: Get-ChildItem -LiteralPath $dir then Remove-Item -LiteralPath $dir -Recurse -Confirm (check $dir contains expected unique temp name; never use an empty variable). Verify all jobs removed.

**Acceptance:** runspace PID compared; isolated variables; pool returns eight verified hashes; deliberate failure reported; PS7 comparison where available. Live tests pending.

References: [CreateRunspacePool API](https://learn.microsoft.com/en-us/dotnet/api/system.management.automation.runspaces.runspacefactory.createrunspacepool) · [PowerShell SDK](https://learn.microsoft.com/en-us/powershell/scripting/developer/hosting/windows-powershell-host-quickstart) · [ForEach-Object](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.core/foreach-object).
