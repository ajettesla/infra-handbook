# PowerShell from the language to the engine

**Chapter 03 · Further study 03.01 — PowerShell**

[Main lesson](powershell-complete.md) · [Course map](../../overview/docs/overview-complete.md#reading-order) · [Next further study →](command-reference.md)

> Windows PowerShell 5.1 (Windows 11 and Server 2022/2025), PowerShell 7 separately installed where indicated. Draft; live Windows execution pending. The [first-command book](powershell-complete.md) is the practical starting point.

## 1. Architecture: terminal, host, engine, OS

A terminal presents input/output; a PowerShell host implements the host interface (console host, integrated editor, custom host); a process hosts the engine. Windows PowerShell 5.1 uses .NET Framework, PowerShell 7 modern .NET. Both expose the System.Management.Automation engine. A runspace is an engine execution environment with session state (variables, functions, loaded modules and providers); one process can have multiple runspaces. Runspace pools can execute concurrently; they are not independent processes, so shared objects require synchronization. A pipeline runs commands in a runspace. A remote session has its own server-side runspace and serialized results.

**PowerShell execution layers.**

```mermaid
flowchart TD
    U["Windows Terminal, console, VS Code or scheduler"] --> H["powershell.exe or pwsh.exe host"]
    H --> P["Parser: tokens and AST"]
    P --> D["Command discovery and parameter binding"]
    D --> R["Runspace, pipeline and session state"]
    R --> C["Cmdlet, function, script or native program"]
    C --> A["Providers, CIM, COM, OS APIs or remoting"]
    A --> O["Result objects and separate streams"]
    O --> F["Formatting or serialization"]
    F --> Z["Host display or output file"]
```

AST [abstract syntax tree] represents the parsed grammar. Inspect without executing an unknown script. Use signed, reviewed code from approved sources; parser success is syntax validation, not safety or functionality.

```powershell
$PSVersionTable
$Host | Select Name,Version
$PSHOME
[System.Management.Automation.Runspaces.Runspace]::DefaultRunspace.InstanceId
$tokens = $null; $errors = $null
$ast = [System.Management.Automation.Language.Parser]::ParseInput('Get-Service | Select-Object Name', [ref]$tokens, [ref]$errors)
$tokens | Select Kind,Text
$ast.GetType().FullName
$errors
```

Host differences matter: a scheduled task may have no interactive console; a remote session may use restricted language or endpoint commands; the bitness affects registry and modules. $PSVersionTable, $ExecutionContext.SessionState.LanguageMode and Get-ExecutionPolicy -List are read-only checks, not permission to change controls.

## 2. Commands, discovery and parameters

| Command kind | Mechanism | Example |
|---|---|---|
| Cmdlet | .NET command implementation | Get-Process |
| Function / advanced function | Script block; optional cmdlet-style binding | function Get-LabThing { ... } |
| Alias | Another command's name | gci -> Get-ChildItem |
| Script | .ps1 file executed in a scope | & 'C:\Lab\Check.ps1' |
| Application | Native executable, own argument rules and exit status | ipconfig.exe |
| Workflow | Windows PowerShell legacy Windows Workflow, not PowerShell 7 | do not start new automation using it |

Command resolution normally checks alias, function, cmdlet, executable; an explicit path resolves ambiguity. Get-Command NAME -All shows collisions; use ModuleName\CommandName to choose a cmdlet. Use full command names in shared scripts, not aliases. PowerShell doesn't run a current-directory executable by bare name unless found in PATH; use .\file or full path.

```powershell
Get-Command Get-ChildItem -All
Get-Command -Verb Get -Noun '*Service*'
Get-Verb | Sort-Object Verb
Get-Help Get-ChildItem -Full
Get-Help Get-ChildItem -Examples
Get-Command Get-ChildItem -Syntax
(Get-Command Get-ChildItem).ParameterSets | Select Name,IsDefault
(Get-Command Get-ChildItem).Parameters['Path']
```

Parameters can be named, positional, mandatory, optional, switch or common. Parameter sets are alternative valid shapes; don't combine parameters from incompatible sets. Parameter binding maps named and positional arguments first, then pipeline objects by value or property name if permitted, with conversions. Trace-Command -Name ParameterBinding -Expression { Get-Item -LiteralPath $PSHOME } -PSHost demonstrates binding without modifying files. Tab completion, Get-Help about_Parameter_Binding and -Syntax help identify valid sets. -WhatIf exists only where a command implements SupportsShouldProcess; not arbitrary scripts or native executables.

### Operators, quoting, argument mode

'Single quoted' strings are literal (double embedded single quotes). "Double quoted" strings expand variables and subexpressions. Use $($object.Property) where necessary. Here-strings begin with @' or @" at line end and end with '@ or "@ on their own line (PowerShell 5.1). Escape with the backtick sparingly; use splatting for long parameter lists. Command arguments use different parsing rules from expressions. Call operator & executes a command path plus separately supplied arguments; it does not parse a complete command line string. Avoid Invoke-Expression on input.

```powershell
$name = 'Priya'
'Hello $name'
"Hello $name"
"Today: $((Get-Date).ToString('yyyy-MM-dd'))"
$filter = @{ Name='PowerShell' }
Get-Command -Name Get-Item | Select-Object Name,Version
$parameters = @{ LiteralPath=$PSHOME; ErrorAction='Stop' }
Get-Item @parameters
& "$env:SystemRoot\System32\whoami.exe" /user
$LASTEXITCODE
```

Native argument handling differs between versions (PowerShell 7.3+ has $PSNativeCommandArgumentPassing). Avoid round-tripping native commands through concatenated strings. The --% stop-parsing token is Windows-specific and limited; prefer documented arguments. Redirection of native bytes differs by PowerShell version (7.4+ preserves native stdout bytes for supported redirection). Never treat binary data as text.

## 3. Variables, types and collections

PowerShell uses .NET types. Variables are dynamic unless constrained. $null means no value; empty string, zero, $false and missing property are different. Type casting may fail (use TryParse for untrusted input). Use $null -eq $value for comparisons; arrays on the left of -eq return matching elements rather than always a Boolean.

```powershell
[int]$count = 3
[double]$ratio = 1.25
[decimal]$money = 12.50
[datetime]$now = Get-Date
[TimeSpan]$duration = New-TimeSpan -Minutes 5
[bool]$enabled = $true
[guid]$id = [guid]::NewGuid()
$names = @('CL01','DC01','FS01')
$names[0]; $names[-1]; $names.Count
$map = @{ Host='CL01'; Status='Unknown' }
$map['Host']; $map.ContainsKey('Status')
$row = [pscustomobject]@{ Computer='CL01'; Enabled=$true; Count=3 }
$row.GetType().FullName
$row | Get-Member
```

Arrays are fixed-size .NET arrays; += repeatedly copies arrays, so for many items output from a foreach expression or use a generic List. Ordered dictionaries use [ordered]@{}; hashtables are key/value maps. PSCustomObject makes named report fields; select a stable column order. @() collects zero/one/many results consistently; @(...) is not a guarantee of count if nested streams differ. A single object returned by a function may enumerate collection members; unary comma can deliberately return an array as one object. Do not send unbounded logs into memory merely to count.

```powershell
$rows = foreach($n in $names) { [pscustomobject]@{Name=$n;Length=$n.Length} }
$rows | Where-Object Length -gt 3 | Sort-Object Length,Name
$set = [System.Collections.Generic.HashSet[string]]::new()
$null = $set.Add('CL01')
$set.Contains('CL01')
```

## 4. Expressions, comparisons and control flow

| Family | Operators/constructs | Meaning |
|---|---|---|
| Arithmetic | + - * / % | numeric operations or supported type-specific behavior |
| Comparison | -eq -ne -gt -ge -lt -le | case-insensitive strings by default; -ceq case-sensitive |
| Pattern | -like -notlike, -match -notmatch | wildcard vs regex; $Matches for scalar matches |
| Membership | -contains -notcontains -in -notin | returns Boolean |
| Type | -is -isnot -as | test or attempt conversion |
| Logical | -and -or -xor -not | short-circuit and/or; use parentheses |
| Bitwise | -band -bor -bxor -bnot -shl -shr | bit flags |
| String | -join -split -replace -f | output and transformation |
| Range | .. | inclusive integer range |
| Assignment | = += -= *= etc. | update a variable |

```powershell
'DC01' -like 'DC*'
'DC01' -match '^DC\d+$'
'CL01' -in @('CL01','FS01')
'DC01,FS01' -split ','
'{0}:{1}' -f 'FS01',445
if ($count -gt 0) { 'positive' } elseif ($count -eq 0) { 'zero' } else { 'negative' }
switch -Wildcard ('DC01') { 'DC*' {'directory server'} default {'other'} }
foreach ($n in $names) { $n }
for ($i=0; $i -lt 3; $i++) { $i }
$i=0; while($i -lt 3) { $i; $i++ }
$i=0; do { $i++ } until ($i -ge 3)
```

break exits a loop/switch; continue skips to next iteration; return exits a function or script scope (and can emit an object); exit terminates the script/host with code. PowerShell 7 adds ternary ? :, null coalescing ?? and ??= and pipeline chain && / ||; do not use them in 5.1 scripts. Compare about_Operators for your version. Avoid cleverness when simple if/foreach is more readable.

## 5. Object pipeline and extended type system

**Keep objects until the display or serialization boundary.**

```mermaid
flowchart LR
    A["Get-Service objects"] --> B["Where-Object filter"]
    B --> C["Select-Object properties"]
    C --> D["Sort-Object"]
    D --> E["Export-Csv"]
    D --> F["Format-Table"]
    F --> G["Display records, not original objects"]
```

Objects are not formatted tables. A cmdlet can emit objects, and pipeline binding delivers them to the next command. Get-Member reveals properties, methods, adapted members and type names. The Extended Type System provides common access to .NET, CIM and other objects; types may carry extended properties. Default formatting selects views; after Format-Table you no longer have original service objects. Format only at display boundary.

```powershell
$process = Get-Process -Id $PID
$process | Get-Member
$process.PSObject.TypeNames
$process | Select-Object Id,ProcessName,@{n='WorkingSetMiB';e={[math]::Round($_.WorkingSet64/1MB,2)}}
Get-Service | Where-Object Status -eq Running | Group-Object Status
1..3 | ForEach-Object { $_ * 2 } | Measure-Object -Sum
```

foreach (language statement) loops over a collection already acquired; ForEach-Object (cmdlet) accepts pipeline input. Where-Object filters in the shell; prefer a supported provider filter for large sources (Get-WinEvent -FilterHashtable, Get-CimInstance -Filter). Select-Object -First can stop upstream commands; use it for safe bounded reads, not interrupting a state-changing pipeline unintentionally. Compare sorting numeric values before display versus converting numbers to strings.

## 6. Scope, script blocks, functions and modules

Scopes include global, local/current, script and private visibility; child scopes can read parent values but assignment usually creates/changes current scope. Dot-sourcing a trusted script runs in current scope, call operator runs script in its own scope. Modules maintain their own session state. $env: variables belong to process environment; machine/user environment changes are separate, and child processes inherit a copy. Automatic variables include $_ / $PSItem, $PSBoundParameters, $PSScriptRoot, $PSCommandPath, $Error, $?, $LASTEXITCODE and $MyInvocation. Preference variables affect behavior in scope; avoid broad global changes.

```powershell
$outer = 'parent'
& { $outer = 'child'; $outer }
$outer
$block = { param([int]$Number) $Number * 2 }
& $block 5
function Get-LabLength {
    [CmdletBinding()]
    param([Parameter(Mandatory,ValueFromPipeline)][ValidateNotNullOrEmpty()][string]$Name)
    begin { $total = 0 }
    process {
        $total++
        [pscustomobject]@{ Name=$Name; Length=$Name.Length }
    }
    end { Write-Verbose "Processed $total" }
}
'DC01','FS01' | Get-LabLength -Verbose
```

Advanced functions support common parameters, parameter validation, multiple sets, pipeline begin/process/end blocks (clean block added in PowerShell 7.3). Design functions to emit only intended results on success stream; use Verbose for diagnostics, Error for errors. Use [OutputType()] as documentation not enforcement. Use [CmdletBinding(SupportsShouldProcess)] and $PSCmdlet.ShouldProcess() for changes.

```powershell
function Set-LabNote {
    [CmdletBinding(SupportsShouldProcess)]
    param([Parameter(Mandatory)][string]$LiteralPath,[Parameter(Mandatory)][string]$Text)
    if ($PSCmdlet.ShouldProcess($LiteralPath,'Write text')) {
        Set-Content -LiteralPath $LiteralPath -Value $Text -ErrorAction Stop
    }
}
Set-LabNote -LiteralPath (Join-Path $env:TEMP 'HandbookNote.txt') -Text 'example' -WhatIf
```

Preview only. Modules contain .psm1 script modules or binary assemblies and often a .psd1 manifest with version, dependencies, exported members and compatible editions. Package reviewed functions into a module folder, create manifest with New-ModuleManifest, test with Test-ModuleManifest, use Export-ModuleMember to control surface, import explicitly with Import-Module and check version. PSModulePath determines search locations; autoloading discovers installed commands but code should declare dependencies. Do not install untrusted Gallery modules; pin approved versions and verify package source. PowerShell 7 can use compatibility remoting for certain Windows PowerShell-only modules, whose returned objects can be deserialized.

```powershell
Get-Module
Get-Module -ListAvailable | Select Name,Version,Path
$env:PSModulePath -split [IO.Path]::PathSeparator
Get-Command -Module Microsoft.PowerShell.Management
Get-Module -ListAvailable Pester
```

Classes and enums are available in 5.1+; class definitions are parsed before runtime, so module dependencies for classes may need using module. Use custom classes only when methods and invariants are needed; simple records use PSCustomObject.

```powershell
enum ReadState { Known; Unknown }
class LabCheck {
    [string]$Name
    [ReadState]$State
    LabCheck([string]$name) { $this.Name=$name; $this.State=[ReadState]::Unknown }
}
[LabCheck]::new('Channel')
```

## 7. Streams, exceptions, native exit codes

| Stream | Number | Purpose |
|---|---:|---|
| Success | 1 | data |
| Error | 2 | failure records, terminating or nonterminating |
| Warning | 3 | warning |
| Verbose | 4 | optional progress detail |
| Debug | 5 | debugger-oriented detail |
| Information | 6 | informational messages including Write-Host on supported versions |
| Progress | separate | host progress UI, not normal redirectable stream |

Write-Output produces pipeline data; Write-Host is for host display, not report values. Redirection 2> or 2>&1 can write/merge error streams; *> redirects all redirectable streams, not progress; merged results are mixed objects. Out-File formats text; Export-Csv exports object properties; Set-Content writes content. Windows PowerShell 5.1 and PowerShell 7 differ in encoding defaults, especially UTF-8 BOM and Out-File; specify encoding appropriate to consumer.

```powershell
try {
    Get-Item -LiteralPath (Join-Path $env:TEMP ([guid]::NewGuid().ToString())) -ErrorAction Stop
} catch [System.Management.Automation.ItemNotFoundException] {
    Write-Verbose 'Expected missing test file' -Verbose
    [pscustomobject]@{Status='Missing'; Category=$_.CategoryInfo.Category; Message=$_.Exception.Message}
} catch {
    throw
} finally {
    # Release any owned resource in real scripts.
}
& "$env:SystemRoot\System32\whoami.exe"
$nativeCode=$LASTEXITCODE
if ($nativeCode -ne 0) { throw "whoami failed: $nativeCode" }
```

Nonterminating errors normally do not enter catch unless promoted using -ErrorAction Stop; errors may occur per input item. $? is last operation success; $LASTEXITCODE is native executable/script exit code and can remain stale. Capture immediately. Use Set-StrictMode in controlled script scope, explicit validation and appropriate ErrorAction. A report should distinguish unavailable, access denied, not found and truly zero. Never silently swallow unexpected failures. Use explicit exit 0/1 when a script is executed as a separate task process and document exit contract.

## 8. Data formats, providers and APIs

Providers expose stores as drives, not all file systems (FileSystem, Registry, Certificate, Environment, Variable, Alias, Function). Get-PSProvider and Get-PSDrive show what's available. Provider capabilities differ; use Get-ItemProperty for registry values, certificate cmdlets for certificate tasks. LiteralPath avoids wildcard interpretation; use Join-Path rather than concatenation.

```powershell
Get-PSProvider
Get-PSDrive
Get-Item Env:PSModulePath
Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion' |
    Select ProductName,CurrentBuild
$row | ConvertTo-Json -Depth 3
$row | ConvertTo-Csv -NoTypeInformation
[xml]$doc = '<record><name>CL01</name></record>'
$doc.record.name
```

CSV stores text not native object types; ConvertFrom-Csv reads strings. JSON nesting needs appropriate -Depth; XML namespaces affect XPath; CLIXML preserves selected type information (remote objects may be deserialized), not a portable secret vault. SecureString or PSCredential are handling types, not assurance that plaintext is never present. Avoid credentials in files, arguments, script blocks, console history or transcripts. Use approved credential storage and least-privilege delegated identities.

CIM reads management classes, COM automates supported Windows interfaces, .NET static methods call libraries. Windows APIs enforce rights; PowerShell is not a permission bypass. Invoke-RestMethod parses supported responses, Invoke-WebRequest provides response metadata/content; use approved on-premises endpoints, TLS verification, bounded timeouts, appropriate methods and authentication; don't disable cert checking.

## 9. Jobs, runspaces and remote sessions

| Method | Boundary | Result considerations |
|---|---|---|
| Start-Job | separate local process | serialized output; explicit Receive-Job and cleanup |
| Start-ThreadJob | thread/runspace within host; module availability; default PS7 | shared process and live objects; synchronization needed |
| ForEach-Object -Parallel | PS7 runspaces | bounded ThrottleLimit, no ordering guarantee |
| Invoke-Command | remote runspace or local ScriptBlock | serializers, remote identity/endpoint, second hop |
| PSSession | persistent remote runspace | close with Remove-PSSession |
| CIM session | management data/session, not generic script shell | Remove-CimSession |

```powershell
$job = Start-Job -ScriptBlock { Get-Date }
try {
    if (Wait-Job -Job $job -Timeout 15) { Receive-Job -Job $job -ErrorAction Stop }
    else { Stop-Job -Job $job; throw 'Job did not finish in time' }
} finally { Remove-Job -Job $job -Force }
# PS7 only, separately:
# 1..5 | ForEach-Object -Parallel { $_ * 2 } -ThrottleLimit 2
```

A job does not automatically survive host termination. Use Task Scheduler or a managed service for ongoing work. For a remote command, variables are local unless passed via param/ArgumentList or supported $using: scope. Remote machine, account, profile and installed modules may differ. The second hop means the remote session might not have delegated credentials to another resource; prefer approved JEA [Just Enough Administration, constrained endpoint access], service identity or a design with local collection instead of weakening security.

```powershell
# Only with FS01 already configured for authorized remoting:
# $s = New-PSSession -ComputerName fs01.lab.example
# try { Invoke-Command -Session $s -ScriptBlock { hostname; whoami.exe } }
# finally { Remove-PSSession $s }
```

See [remote management](../../remote-management/docs/remote-management.md).

## 10. Development workflow, security and debugging

1. Understand the requirement: read vs change, identities, target scope, dependencies, version, desired state and proof.
2. Use Get-Help, Get-Command, mock/synthetic data and a disposable VM. Start with read-only code.
3. Put parameters at top, validate paths and values, use named parameters, structured output, clear exceptions and exit contract. Use idempotence [repeat without unwanted changes], safe previews and independent verification.
4. Debug with Get-PSCallStack, Set-PSBreakpoint (own test script), Get-PSBreakpoint, Remove-PSBreakpoint; use Write-Debug and Write-Verbose. Avoid exposing secret-bearing variables.
5. Parse script with Parser.ParseFile and use Pester tests (approved module) with success, failure, unavailable and edge cases. PSScriptAnalyzer (optional approved module) flags style and common issues; not a security guarantee.
6. Verify execution policy, language mode, signatures and origin; PowerShell execution policy is not a security boundary. Do not bypass App Control or constrained language. Review [PowerShell logging](../../logging/docs/logging.md) for module, script block, transcription and provider evidence. Transcripts may include credentials, so restrict and retain appropriately.
7. Deploy under the actual low-privilege execution identity via a protected code path; verify log and result, not just exit code. See [Task Scheduler](../../scheduled-tasks/docs/task-scheduler-reference.md).

```powershell
Get-ExecutionPolicy -List
$ExecutionContext.SessionState.LanguageMode
Get-AuthenticodeSignature "$PSHOME\powershell.exe" # PS5.1 example; use pwsh.exe on PS7
Get-Command -Name Set-PSBreakpoint,Get-PSCallStack,Trace-Command
```

## 11. Learning checkpoint

Explain the difference between shell host, process and runspace; choose a different command parameter set; predict the type of emitted object; validate a script without running it; handle nonterminating and native failures; distinguish scheduled/remote/user identities; report distinct unknown status and verify a scheduled result. Continue to the [command catalog](command-reference.md) to apply the language to each Windows subsystem.

Official references: [PowerShell documentation](https://learn.microsoft.com/powershell/), [about topics](https://learn.microsoft.com/powershell/module/microsoft.powershell.core/about/), [parameter binding](https://learn.microsoft.com/powershell/module/microsoft.powershell.core/about/about_parameter_binding), [PowerShell SDK](https://learn.microsoft.com/powershell/scripting/developer/hosting/windows-powershell-runspace), [differences from Windows PowerShell](https://learn.microsoft.com/powershell/scripting/whats-new/differences-from-windows-powershell).

## Advanced implementation books

- [DSC](dsc.md): configuration source, resources, MOF, LCM, drift and modern DSC.
- [JEA](jea.md): role capability, session configuration, run-as identity, endpoint ACLs, negative controls and transcript.
- [Runspaces](runspaces.md): session state, asynchronous invocation, pool lifetime, errors, concurrency and .NET hosting.
