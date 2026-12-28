# PowerShell from the language to the engine

**Chapter 03 · Further study 03.01 — PowerShell**

[Main lesson](powershell-complete.md) · [Course map](../../overview/docs/overview-complete.md#reading-order) · [Next further study →](command-reference.md)

> Windows PowerShell 5.1 (Windows 11 and Server 2022/2025), PowerShell 7 separately installed where indicated. Expanded writing pass; live Windows execution pending. The [first-command book](powershell-complete.md) is the practical starting point.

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

### 1.1 Startup and host boundaries

The executable is one implementation of a host. Windows Terminal is not a PowerShell engine. The console host/engine exposes host APIs for prompts, progress and formatted output; a custom .NET host can choose a different presentation. `$Host.Name` describes the host implementation, not the OS. Startup establishes a process environment and an initial runspace, loads applicable profiles, and later discovers modules. A new process starts with inherited environment and its own session state. Separate runspaces share process resources but not ordinary variables.

| Layer | Inspect | Why it matters |
|---|---|---|
| OS process | `Get-Process -Id $PID` | Token, bitness, handles and process lifetime |
| Engine | `$PSVersionTable` | Language syntax and module compatibility |
| Installation | `$PSHOME` | Engine files, not user's personal scripts |
| Host | `$Host.Name` | Interactive prompt/progress support |
| Runspace | `[runspace]::DefaultRunspace.InstanceId` | Execution environment, not OS PID |
| Session state | `Get-Variable`, `Get-Module`, `Get-PSDrive` | Commands, variables, providers and current location |

```powershell
[pscustomobject]@{
    PID=$PID
    Image=(Get-Process -Id $PID).Path
    Edition=$PSVersionTable.PSEdition
    Engine=$PSVersionTable.PSVersion.ToString()
    Host=$Host.Name
    ShellPath=$PSHOME
    Runspace=[runspace]::DefaultRunspace.InstanceId
    Is64Bit=[Environment]::Is64BitProcess
}
$PROFILE | Select-Object AllUsersAllHosts,AllUsersCurrentHost,CurrentUserAllHosts,CurrentUserCurrentHost
```

Those four profile paths are typically loaded in that order when supported. A profile may not exist. Windows PowerShell and PowerShell 7 have different profile and module directories, and a host such as ISE or VS Code may use another current-host profile. Do not write to shared profiles for an experiment; compare `-NoProfile` against a normal shell. Check permissions on scripts and module directories because modifying code later run by a privileged identity is a trust boundary.

### 1.2 From source characters to execution

The parser creates tokens [recognized language elements] and an AST [structured representation of the source]. The engine selects evaluation and command-argument contexts, resolves names at runtime and binds operands. The AST does not contain the final return value of a command; it is not proof that a provider, module or remote target exists.

```mermaid
flowchart TD
    S["Source line or .ps1"] --> T["Lex into tokens"]
    T --> A["Parse AST and identify errors"]
    A --> Q{"Syntax valid?"}
    Q -->|No| E["Parse error, no ordinary execution"]
    Q -->|Yes| R["Evaluate expressions / discover commands"]
    R --> B["Bind parameters and validate"]
    B --> X["Pipeline invocation"]
    X --> O["Objects / streams / errors"]
```

```powershell
$source = 'Get-Process -Id $PID | Select-Object Id,Name'
$tokens = $null
$errors = $null
$ast = [System.Management.Automation.Language.Parser]::ParseInput(
    $source,[ref]$tokens,[ref]$errors)
$tokens | Select-Object Kind,Text
$ast.FindAll({param($node) $node -is [System.Management.Automation.Language.CommandAst]},$true) |
    ForEach-Object { $_.GetCommandName() }
$errors | Select-Object Message,Extent
```

Expected two command names, but no process list was retrieved: the input was parsed, not invoked. For dynamic invocation, a command name can be computed at runtime and `GetCommandName()` may return null. Avoid treating AST scans as an executable allowlist or malware verdict. Configuration keywords and module/class declarations can need resource/type discovery to parse correctly; parse approved source in the proper engine.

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

### 2.1 Discovery as an inventory, not a guess

A visible command can be installed but not loaded, loaded but shadowed by another name, or available only in another edition/endpoint. Run discovery from the exact account, edition and session where automation runs. A module-qualified name pins the source module name, not the installation path or version by itself.

| Category | Discovery | Important distinction |
|---|---|---|
| Exact name | `Get-Command Get-Service -All` | Shows shadowed commands when discoverable |
| Wildcard name | `Get-Command '*Service*'` | Matches names; not full documentation search |
| Approved verbs | `Get-Verb` | Naming convention rather than authorization |
| Command type | `Get-Command -CommandType Cmdlet,Function` | Separate .NET implementation from script |
| Module | `Get-Command -Module Microsoft.PowerShell.Management` | Commands associated with module |
| Name pattern | `Get-Command -Verb Get -Noun '*Event*'` | Cmdlet/function naming components |
| Native executable | `Get-Command ipconfig.exe -CommandType Application` | Actual executable path |
| Loaded modules | `Get-Module` | Already imported in this session |
| Available modules | `Get-Module -ListAvailable` | Installed/discoverable metadata |

PowerShell alias names such as `ls` and `sc` on Windows PowerShell may resolve to cmdlets rather than the expected Linux or Windows native program. Test with `Get-Alias`. Exact paths, explicit extension and module qualification reduce ambiguity.

```powershell
Get-Alias -Name ls,sc -ErrorAction SilentlyContinue | Select-Object Name,Definition
Get-Command sc,sc.exe -All | Select-Object Name,CommandType,Source
Get-Command -Name Microsoft.PowerShell.Management\Get-ChildItem
Get-Module -ListAvailable -Name Microsoft.PowerShell.Management |
    Select-Object Name,Version,Path
```

Do not modify global aliases just to make a copied script work. If you need a reproducible environment use explicit command names, a reviewed no-profile engine and declared module requirements. The command catalog in [03.02](command-reference.md#1-find-every-command-available-to-your-windows-installation) explains local inventory limits.

### 2.2 Read metadata and parameter sets

PowerShell commands expose much of their grammar as metadata. Help text can be stale or missing; metadata describes the actual loaded command. Dynamic provider parameters may only appear with a suitable context, such as a filesystem path. A command can have multiple valid sets, each with mandatory and optional parameters.

```powershell
$command = Get-Command Get-ChildItem
foreach ($set in $command.ParameterSets) {
    foreach ($p in $set.Parameters) {
        [pscustomobject]@{
            Set=$set.Name
            IsDefault=$set.IsDefault
            Parameter=$p.Name
            Type=$p.ParameterType.FullName
            Mandatory=$p.IsMandatory
            Position=$p.Position
            FromPipeline=$p.ValueFromPipeline
            ByPropertyName=$p.ValueFromPipelineByPropertyName
        }
    }
}
Get-Help Get-ChildItem -Parameter LiteralPath
Get-Help Get-ChildItem -Parameter Filter
Get-Command Get-ChildItem -Syntax
```

Position may have a sentinel value for named-only parameters. Array types can accept more than one value. Parameter aliases, validation attributes and help add constraints. `-Path` interprets wildcard syntax; `-LiteralPath` does not. They are alternative ways to identify the target and should not be combined simply because both appear in help.

### 2.3 Parameter binding order

```mermaid
flowchart TD
    A["Command + argument list"] --> B["Bind named arguments"]
    B --> C["Bind remaining positional arguments"]
    C --> D["Resolve valid parameter set"]
    D --> E{"Pipeline input?"}
    E -->|Yes| F["Bind by value, exact type"]
    F --> G["Then by property name, exact type"]
    G --> H["Then by value with conversion"]
    H --> I["Then by property name with conversion"]
    I --> J["Validate / invoke"]
    E -->|No| J
    J --> O["Output or binding/operational error"]
```

This is a simplified teaching order; parameter-set elimination and validation happen during binding, and each input can choose a compatible set. Binding by value uses the object itself. Binding by property name uses a matching property/parameter alias and converts when allowed. The engine attempts no-conversion binding before conversion as shown. Do not assume every parameter can accept pipeline input.

```powershell
function Get-LabBinding {
    [CmdletBinding(DefaultParameterSetName='ByName')]
    param(
        [Parameter(Mandatory,Position=0,ParameterSetName='ByName',
                   ValueFromPipelineByPropertyName)]
        [ValidateNotNullOrEmpty()][string]$Name,
        [Parameter(Mandatory,ParameterSetName='ById',ValueFromPipeline)]
        [int]$Id
    )
    process {
        [pscustomobject]@{
            Set=$PSCmdlet.ParameterSetName
            Name=$Name
            Id=if ($PSCmdlet.ParameterSetName -eq 'ById') { $Id } else { $null }
        }
    }
}
Get-LabBinding -Name CL01
Get-LabBinding FS01
1,2 | Get-LabBinding
[pscustomobject]@{Name='DC01'} | Get-LabBinding
Get-Command Get-LabBinding -Syntax
Trace-Command -Name ParameterBinding -Expression { Get-LabBinding -Name CL01 } -PSHost
```

Expected named and positional calls use ByName, integer inputs select ById, and the named object selects ByName. Supplying `-Name CL01 -Id 1` together produces a parameter-set error before the function body. Trace-Command may display internals including argument values, so use only synthetic data. An error before the function runs is not a permission or provider failure.

### 2.4 Common parameters and splatting

```powershell
$opts = @{
    LiteralPath = $PSHOME
    ErrorAction = 'Stop'
}
Get-Item @opts
Get-Item @opts -Verbose
Get-Help about_CommonParameters
```

| Common parameter | What it controls |
|---|---|
| Verbose, Debug | Detailed optional streams; actual messages depend on command |
| ErrorAction / ErrorVariable | Error behavior and capture of error records |
| WarningAction / WarningVariable | Warning handling and capture |
| InformationAction / InformationVariable | Information stream |
| OutVariable / OutBuffer | Retain emitted data / buffering behavior |
| PipelineVariable | Reference current pipeline object for later command, where applicable |
| WhatIf / Confirm | Only supported when operation implements ShouldProcess |

Ordinary functions without CmdletBinding/advanced parameter attributes and native executables do not automatically implement these controls. A hashtable splat uses named arguments; an array splat supplies positional arguments. Do not splat unvalidated arbitrary user keys into a privileged command. Limit accepted settings explicitly.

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

### 2.5 Expression versus argument mode

A string token following a command name usually belongs to argument mode. In an expression context, operators calculate values. Parentheses around an expression force evaluation before passing the value. A script block is code represented as an object, not a string that needs to be evaluated by Invoke-Expression.

```powershell
Write-Output 2+3
Write-Output (2+3)
$name = 'CL01'
$row = [pscustomobject]@{Name=$name;Count=2}
"Name: $($row.Name)"
'Name: $($row.Name)'
$literal = @'
This is literal text: $name
'@
$expanded = @"
This is expanded text: $name
"@
$literal
$expanded
```

Expected first output text 2+3, second numeric 5. Single quotes suppress expansion; here-string closing marks must start on their own line. Backtick escapes can be used inside expandable strings (for example backtick-n produces newline); a stray trailing space after a continuation backtick can break parsing. Prefer natural continuation after an open bracket, comma or pipeline operator, or use splatting.

```powershell
$exe = "$env:SystemRoot\System32\cmd.exe"
& $exe /d /c 'exit 7'
$code = $LASTEXITCODE
$code
```

Only the fixed synthetic native command is invoked. Native applications receive command-line text/arguments according to platform and application parsing rules. Windows PowerShell's legacy conversion can lose empty or quoted arguments; newer PowerShell versions add native argument-passing modes. `Start-Process -ArgumentList` joins arguments into a command-line string, so it is not a universal solution to arbitrary quoting. For files prefer fixed executable paths, documented parameters and known-safe inputs; don't use untrusted strings as command text. See [native utilities](command-reference.md#6-native-utilities-that-powershell-calls).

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

Arrays are fixed-size .NET arrays; += repeatedly copies arrays, so for many items output from a foreach expression or use a generic List. Ordered dictionaries use [ordered]@{}; hashtables are key/value maps. PSCustomObject makes named report fields; select a stable column order. @() collects zero/one/many results consistently; @(...) is not a guarantee of count if nested streams differ. A collection returned by a function may enumerate its members; unary comma can deliberately return an array as one object. Do not send unbounded logs into memory merely to count.

```powershell
$rows = foreach($n in $names) { [pscustomobject]@{Name=$n;Length=$n.Length} }
$rows | Where-Object Length -gt 3 | Sort-Object Length,Name
$set = [System.Collections.Generic.HashSet[string]]::new()
$null = $set.Add('CL01')
$set.Contains('CL01')
```

### 3.1 Values, references and type conversion

A variable is a named reference to a value. Assigning one variable to another does not necessarily clone a mutable object; both can reference the same collection. .NET value types have value semantics when copied, while arrays, hashtables and many other objects are reference types. PowerShell's dynamic variables may later hold a different type; an explicit type constraint converts future assignments where possible.

```powershell
$a = @{State='OK'}
$b = $a
$b.State = 'Unknown'
$a.State
[int]$number = 42
$number = '12'
$number.GetType().FullName
$number
[bool]'False'
```

Expected Unknown (shared reference), System.Int32, 12, and true (nonempty string). Do not apply `[bool]` to a CSV text column expecting "False" to become false. Parse and validate explicitly, for example `[bool]::TryParse` with an output reference. `[int]$null` can become zero, which is dangerous for missing measurements.

| Type | Suitable use |
|---|---|
| string | Paths, names, identifiers, log text |
| int / long | Counts with defined range |
| double / decimal | Floating calculations / decimal precision where appropriate |
| datetime / datetimeoffset | Timestamps; preserve offset or UTC at interchange |
| timespan | Durations, not absolute timestamp |
| bool | True/false after explicit validation |
| guid | Structured identifier |
| array | Ordered fixed-size collection, zero-based indexes |
| hashtable | Key lookup, not guaranteed insertion order |
| ordered dictionary | Stable insertion order |
| PSCustomObject | Named properties for records/reporting |

```powershell
$raw = '12'
$integer = 0
if ([int]::TryParse($raw,[ref]$integer)) { $integer + 1 }
else { 'Unknown' }
$values = [System.Collections.Generic.List[int]]::new()
$values.Add(4)
$values.Add(9)
$values.Count
$values[0]
$row = [pscustomobject][ordered]@{Host='CL01';Count=4;State='OK'}
$row.PSObject.Properties | Select-Object Name,Value
```

An ordered dictionary can be converted to a PSCustomObject with stable property order. Distinguish `List[T]` (resizable with methods), array (fixed length), map (lookup) and set (unique members). Avoid repeated `+=` on large arrays: it constructs replacements. A case-insensitive PowerShell hashtable and a generic dictionary with a specific comparer can behave differently for key casing. A generic List's Add returns void; some other collection methods return a value that can unintentionally enter a pipeline.

### 3.2 Index, range, enumerate and preserve data shape

```powershell
$names = @('CL01','DC01','FS01')
$names[0]
$names[-1]
$names[0..1]
$only = @($names | Where-Object { $_ -eq 'DC01' })
$none = @($names | Where-Object { $_ -eq 'OTHER' })
$only.Count; $none.Count
function Get-LabArray { ,@(1,2,3) }
$oneArray = @(Get-LabArray)
$oneArray.Count
$oneArray[0].Count
```

Expected counts 1, 0, 1, 3. PowerShell enumerates common collections on success output; the unary comma emits the array as one item. This distinction is crucial if the caller expects one array object versus three pipeline records. `@()` around a pipeline captures output even when zero/one records occur. `$null` and an empty array are not interchangeable.

### 3.3 Variable locations and inspection

| Form | Scope/storage |
|---|---|
| `$name` | Current scope lookup |
| `$script:name` | Nearest script scope |
| `$global:name` | Global scope in this runspace |
| `$env:Name` | Process environment variable |
| `$using:Name` | Capture caller value when supported by remote/parallel execution |
| `$PSItem` / `$_` | Current pipeline object in context |
| `$args` | Unbound arguments in typical script/function context |
| `$PSBoundParameters` | Parameters explicitly bound, including pipeline-bound entries when applicable |

Use `Get-Variable -Name name -Scope Local` to inspect a known variable rather than printing all variables, which may expose secrets. Environment variables are strings and children inherit process state; they are not automatically updated by all registry changes. See the [variable command reference](command-reference.md#23-variables-text-dates-and-numbers) for safe changes in a disposable scope.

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

### 4.1 Pattern matching, decision errors and bit flags

```powershell
'CL01' -like 'CL*'
'CL01' -match '^CL(?<Number>\d{2})$'
$Matches['Number']
'cl01' -ceq 'CL01'
@('CL01','DC01') -eq 'DC01'
@('CL01','DC01') -contains 'DC01'
'foo.bar' -replace '\.','-'
[uint32]$mask = 5
($mask -band 1) -ne 0
($mask -band 2) -ne 0
```

Wildcard syntax has its own rules; regex is different. `$Matches` is updated by a successful scalar regex match; failed matches can leave previous contents, so only read it after verifying that the current match succeeded. Comparison operators can return filtered collections when the left operand is an array. Regex inputs with unbounded complexity can be expensive; for literal strings use exact comparisons or `[regex]::Escape` as appropriate. Bitwise operations test or combine flags: mask 5 (binary 0101) includes bit 1 but not bit 2. Use documented flag values for actual access masks instead of guessing.

### 4.2 Control flow and input validation

```powershell
$rows = @(
    [pscustomobject]@{Host='CL01';Count=0;Status='OK'}
    [pscustomobject]@{Host='FS01';Count=$null;Status='Unknown'}
    [pscustomobject]@{Host='DC01';Count=12;Status='OK'}
)
foreach ($item in $rows) {
    if ($null -eq $item.Count) {
        Write-Warning "$($item.Host): unavailable"
        continue
    }
    switch ($item.Count) {
        0 { "$($item.Host): no matches"; break }
        default { "$($item.Host): $($item.Count) matches" }
    }
}
for ($i=0; $i -lt 3; $i++) { $i }
$i=0
while ($i -lt 3) { $i; $i++ }
```

`break` leaves the nearest relevant loop or switch; inside a nested switch it does not automatically exit the surrounding foreach. Labels can make an intended outer exit explicit. `continue` skips to the next iteration. `return` returns from the current function/script (earlier success output remains). `exit` terminates script execution with optional code and can close an interactive host if used there. `do...while`/`do...until` execute the body at least once. Keep polling loops bounded with deadline, interval and visible failure.

### 4.3 Version-specific syntax

PowerShell 7 supports ternary, null-coalescing and pipeline chain operators. These are language features, not modules you can import into 5.1. Compare the equivalent explicit `if` for portable Windows automation. The following is PowerShell 7 syntax only (not part of the 5.1 parser exercises):

```text
$state = $ready ? 'Ready' : 'NotReady'
$result = $possiblyNull ?? 'Unknown'
Get-Date && Write-Output 'Command succeeded'
```

Use the edition/version contract at the start of a script. Compatibility depends on both language syntax and modules/OS APIs; a 5.1 parser will reject 7-only syntax before a runtime version check can run.

### 4.4 Regular expressions from first principles

A **regular expression** (regex) describes the text shape to find, validate or extract. A wildcard is a much simpler name pattern; what the asterisk means is different between the two languages. A literal search needs no pattern language.

| Need | Choose | Example |
|---|---|---|
| Exact value | `-eq` / `-ceq` | `$name -eq 'FS01'` |
| Filename-style wildcard | `-like` / `-clike` | `$name -like 'FS*'` |
| Substring treated literally | `Select-String -SimpleMatch` or string method | `$line.Contains('error[1]')` |
| Text pattern | `-match` / `-cmatch`, Select-String | `$name -match '^FS[0-9]{2}$'` |
| Modify matching text | `-replace` / `-creplace` | `$line -replace '\s+',' '` |
| Split at a pattern | `-split` | `$line -split '\s+'` |

PowerShell comparison operators and Select-String use case-insensitive regex matching by default; `-cmatch`, `-creplace`, `-csplit` and `Select-String -CaseSensitive` select case-sensitive behavior. .NET's raw Regex class uses case-sensitive matching by default unless options or inline flags change that. Windows `findstr.exe /r` implements a smaller regex language; a pattern from .NET regex cannot always be pasted into it. Regex grammars also differ across GNU grep BRE/ERE/PCRE and the SIEM's engine.

#### Pattern building blocks

| Construct | Meaning | Example |
|---|---|---|
| `.` (dot) | Any character except newline by default | `a.c` matches abc |
| `\.` | Literal dot | `file\.log` |
| `[abc]` / `[a-z]` | One member of a character set or range | `[A-Z][0-9]` |
| `[^abc]` | One character outside the listed set | `[^,]+` |
| `\d` / `\D` | Digit / non-digit; .NET includes Unicode digits by default | `[0-9]+` for strictly ASCII digits |
| `\s` / `\S` | Whitespace / non-whitespace | `\s+` |
| `\w` / `\W` | Word / non-word character; .NET Unicode-aware | `\w+` |
| `\b` | Word boundary (outside a character class) | `\bERROR\b` |
| `^` / `$` | Start / end-of-input or line under multiline options | `^Host=` |
| `\A` / `\z` | Absolute beginning / absolute end of string | `\A[0-9]+\z` |
| `?` | Previous atom zero or one time | `colou?r` |
| `*` | Previous atom zero or more times | `a*` |
| `+` | Previous atom one or more times | `[0-9]+` |
| `{2}` / `{2,4}` / `{2,}` | Exact, bounded or minimum repetitions | `[0-9]{4}` |
| `(abc)` / `(?:abc)` | Capturing / non-capturing group | `(ERROR)` |
| `(?<name>...)` | Named capture [part saved under a name] | `(?<host>[A-Z]+[0-9]+)` |
| `a\|b` | Alternation [match either branch] (write ordinary pipe inside regex) | `(?:INFO\|WARN\|ERROR)` |
| `+?` / `*?` | Lazy quantifier: try the shortest acceptable match | `".*?"` |
| `(?=...)` / `(?!...)` | Positive / negative lookahead, without consuming input | `[0-9]+(?=ms\b)` |
| `(?<=...)` / `(?<!...)` | Positive / negative lookbehind, within supported .NET syntax | `(?<=src=)[^ ]+` |
| `\k<name>` | Match the contents already captured under that name | `(?<key>\w+)=\k<key>` |
| `(?i)` / `(?m)` / `(?s)` | Ignore case / line anchors / dot includes newline | `(?m)^ERROR` |

Use literal single-quoted PowerShell strings for patterns unless deliberate variable interpolation is needed. The backslash belongs to regex escaping, not normal PowerShell string escaping. To search a literal user-supplied phrase as part of a regex, use `[regex]::Escape($phrase)`, not string concatenation of an untrusted pattern.

```powershell
'FS01' -like 'FS*'
'FS01' -match '\AFS[0-9]{2}\z'
'FS123' -match '\AFS[0-9]{2}\z'
'WARN' -cmatch 'warn'
'ERROR[1]' -match [regex]::Escape('ERROR[1]')
'host=FS01    status=OK' -replace '\s+',' '
'host=FS01 status=OK' -split '\s+'
'host=FS01' -replace '^host=(.+)$','machine=$1'
```

Expected: True, True, False, False, True, normalized whitespace, two tokens, and machine=FS01. The literal replacement `'$1'` uses regex replacement capture syntax; double quotes would let PowerShell expand its variable first. Do not use regex replacement to alter primary evidence files. Transform a copy or output a derived record.

#### Read a pattern left to right

Synthetic event: `2026-12-28T10:15:00Z level=ERROR user=priya src=192.0.2.10 status=FAIL`.

```text
\A(?<time>[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}Z) level=(?<level>INFO|WARN|ERROR) user=(?<user>[A-Za-z0-9_.-]+) src=(?<ip>(?:[0-9]{1,3}\.){3}[0-9]{1,3}) status=(?<status>SUCCESS|FAIL)\z
```

1. Absolute beginning, a named timestamp field (shape only), then a literal space.
2. Literal level=, followed by one of three allowed values.
3. Literal user=, then one or more allowed username characters.
4. Literal src=, then an IPv4-shaped value: three groups of digits plus dot, followed by final digits. The inner group is non-capturing; the outer named group stores the address.
5. Literal status= and an allowed status. The absolute end anchor rejects trailing unexpected data.

```mermaid
flowchart LR
    A["Input event line"] --> B{"Pattern and anchors match?"}
    B -->|No| R["Unparsed record with original line"]
    B -->|Yes| C["Named captures time, level, user, ip, status"]
    C --> V{"Field validation succeeds?"}
    V -->|No| X["Invalid value record"]
    V -->|Yes| O["Typed output object"]
    O --> F["Where-Object / Group-Object / Export-Csv"]
```

Shape matching is not complete semantic validation. The timestamp shape accepts 99:99:99; the address shape accepts 999.0.0.1. Validate numeric address octets, dates, record type and length separately. For real Windows Event Logs, prefer named XML fields and Get-WinEvent filters rather than rendering a record and attempting to regex every message. See [Windows event records](powershell-complete.md#part-6-windows-records).

#### Extract fields, verify positives and negatives

```powershell
$lines = @(
    '2026-12-28T10:15:00Z level=ERROR user=priya src=192.0.2.10 status=FAIL'
    '2026-12-28T10:15:10Z level=INFO user=priya src=192.0.2.10 status=SUCCESS'
    '2026-12-28T10:16:00Z level=WARN user=mina src=999.0.2.10 status=FAIL'
    'unrecognized record'
)
$pattern = '\A(?<time>[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}Z) level=(?<level>INFO|WARN|ERROR) user=(?<user>[A-Za-z0-9_.-]+) src=(?<ip>(?:[0-9]{1,3}\.){3}[0-9]{1,3}) status=(?<status>SUCCESS|FAIL)\z'
# Use a finite timeout and reject oversized synthetic input.
$rx = [regex]::new($pattern,[System.Text.RegularExpressions.RegexOptions]::CultureInvariant,
    [TimeSpan]::FromMilliseconds(250))
$output = foreach ($line in $lines) {
    $result = 'Parsed'
    $time = $null
    $ip = $null
    $user = $null
    $level = $null
    $status = $null
    if ($line.Length -gt 4096) {
        $result = 'TooLong'
    } else {
        try {
            $m = $rx.Match($line)
            if (-not $m.Success) { $result = 'Unparsed' }
            else {
                $ip = $m.Groups['ip'].Value
                $time = [datetimeoffset]::ParseExact($m.Groups['time'].Value,
                    "yyyy-MM-dd'T'HH:mm:ss'Z'",[cultureinfo]::InvariantCulture,
                    [Globalization.DateTimeStyles]::AssumeUniversal)
                $user = $m.Groups['user'].Value
                $level = $m.Groups['level'].Value
                $status = $m.Groups['status'].Value
                if (@($ip.Split('.') | Where-Object { [int]$_ -gt 255 }).Count -gt 0) {
                    $result = 'InvalidIP'
                }
            }
        } catch [System.Text.RegularExpressions.RegexMatchTimeoutException] {
            $result = 'RegexTimeout'
        } catch [System.FormatException] {
            $result = 'InvalidDate'
        }
    }
    [pscustomobject]@{
        Result=$result; Time=$time; Level=$level; User=$user
        SourceIP=$ip; Status=$status; Raw=$line
    }
}
$output | Select-Object Result,Time,User,SourceIP,Status
$parsed = @($output | Where-Object Result -eq 'Parsed')
$parsed | Where-Object Status -eq 'FAIL' | Group-Object SourceIP
if ($output.Count -ne 4 -or $parsed.Count -ne 2 -or
    @($output | Where-Object Result -eq 'InvalidIP').Count -ne 1 -or
    @($output | Where-Object Result -eq 'Unparsed').Count -ne 1) {
    throw 'Unexpected parser result'
}
```

Expected: two parsed records, one invalid IPv4-shaped record, one unrecognized record; one valid failed event from the test documentation IP 192.0.2.10. Raw evidence remains attached to every output row. Keep actual sensitive log data in authorized storage; this sample is artificial. For external inputs, define limits, permitted schema, date/time culture, numeric ranges, and how to report unknown or timed-out records.

#### Boolean tests, capture objects and multiple matches

```powershell
$line = 'src=192.0.2.10 dst=198.51.100.20'
if ($line -match 'src=(?<address>[0-9.]+)') {
    $Matches['address']
}
# Array comparisons select matching elements, not one capture for each element.
@('one=1','two=2','other') -match '[0-9]+'
# Return Match objects for every occurrence; capture groups are per match.
$rx = [regex]::new('(?<field>src|dst)=(?<address>[0-9.]+)',
    [System.Text.RegularExpressions.RegexOptions]::None,[TimeSpan]::FromMilliseconds(250))
$rx.Matches($line) | ForEach-Object {
    [pscustomobject]@{
        Field=$_.Groups['field'].Value
        Address=$_.Groups['address'].Value
        Index=$_.Index
        Length=$_.Length
    }
}
```

A successful scalar `-match` updates the automatic `$Matches` hashtable; a failed match can leave an older capture. Never read it after an unconfirmed match. `Regex.Match` / `Regex.Matches` keeps each result separate and supports explicit timeouts. In `Select-String -AllMatches`, each MatchInfo still represents a matching line, with a collection of matches inside. If a pattern is not finding something, first inspect raw text/encoding, identify whitespace and casing, test literal search, then gradually add anchors, character classes and groups. Test a positive example, negative example, boundary case, missing optional field and malformed value. Avoid unbounded nested repetition and matching large untrusted strings with unchecked patterns.

Read the [text search command lab](command-reference.md#27-grep-style-search-filtering-and-extraction) for the differences between filtering matching lines, capturing substrings, counting, recursive file search and processing command output.

Official references: [PowerShell regular expressions](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.core/about/about_regular_expressions?view=powershell-5.1) · [.NET regex language reference](https://learn.microsoft.com/en-us/dotnet/standard/base-types/regular-expression-language-quick-reference) · [Select-String](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.utility/select-string?view=powershell-5.1).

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

### 5.1 How the pipeline schedules command stages

When a pipeline begins, advanced commands initialize once through begin; process is invoked for each received object; end completes the normal input sequence. Some commands can emit results immediately, others buffer inputs to sort/group/aggregate. The engine does not guarantee that every stage operates on all input before the next stage starts.

```mermaid
sequenceDiagram
    participant P as Producer
    participant F as Filter process
    participant C as Consumer process
    P->>F: Object 1
    F->>C: Match 1
    P->>F: Object 2
    F-->>F: Drop nonmatch
    P->>F: Object 3
    F->>C: Match 3
    P-->>F: Producer ends
    F-->>C: Filter ends
    C->>C: Finalize summary
```

```powershell
function Get-LabStage {
    [CmdletBinding()]
    param([Parameter(ValueFromPipeline,Mandatory)][int]$Value)
    begin { Write-Verbose 'begin'; $n=0 }
    process { $n++; $Value * 2; Write-Verbose "processed $n" }
    end { Write-Verbose "end: $n" }
}
$result = 1..3 | Get-LabStage -Verbose
$result
```

Expected 2,4,6, with verbose messages separate. Sending a single array as one object differs from streaming three integers. To pass a collection as one command input, use explicit parameter binding when appropriate. `ForEach-Object` processes pipeline objects; `foreach` receives a collection expression and loops as language syntax. Buffering operations can consume large memory; filter early in the provider where available. `Select-Object -First` may stop upstream work early: `-Wait` can prevent that optimization in supported versions. It is not a safe pattern to append to a command performing required changes.

### 5.2 Extended Type System and formatting

PowerShell wraps values in PSObject to expose base objects, adapted properties and extended members. Type names influence formatting and conversion; a property displayed in the console may be calculated or selected from a formatting view. Do not parse default table output when properties are available.

```powershell
$p = Get-Process -Id $PID
$p.PSObject.BaseObject.GetType().FullName
$p.PSObject.TypeNames
$p | Get-Member -View All
$p.PSObject.Properties | Select-Object -First 10 Name,MemberType
$projected = $p | Select-Object Id,Name
$projected.PSObject.TypeNames
```

The projected record usually has Selected.* type names and a subset of properties rather than a live Process object. A remote serialized object can have Deserialized.* names, with properties but missing original methods. Formatting commands produce formatting instruction objects; `Out-String` produces displayed text. Format for people only at the final presentation boundary; serialize before formatting.

```powershell
$row = [pscustomobject]@{Name='CL01';Count=7}
$row | Add-Member -NotePropertyName Status -NotePropertyValue 'OK'
$row | Get-Member
$row | ConvertTo-Json
$row | Format-Table
```

`Add-Member` extends a PowerShell object; it does not update the original system resource. Use `Select-Object` to project and rename properties without pretending to mutate the OS. See the [individual pipeline commands](command-reference.md#21-object-discovery-and-transformation) for detailed options.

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

### 6.1 Scope, closure and module state

```mermaid
flowchart TD
    G["Global state in one runspace"] --> S["Script scope"]
    S --> F["Function child scope"]
    F --> N["Nested script block scope"]
    G -.-> M["Module session state"]
    G -.-> E["Process environment, distinct storage"]
```

In a normal call, unqualified reads search outward; assigning an unqualified variable typically creates/updates a local variable rather than modifying its parent's binding. Mutable objects may still be shared. Dot sourcing executes a script in the current scope, including its definitions and side effects; call operator invokes in child scope. Modules maintain separate session state, can expose a limited public surface and can still have import-time side effects.

```powershell
$labScope = 'parent'
& { $labScope = 'child'; $labScope }
$labScope
& { $copy = @{Count=1}; & { $copy.Count=2 }; $copy.Count }
$factor = 3
$multiply = {param($x) $x * $factor}.GetNewClosure()
$factor = 10
& $multiply 2
```

Expected child, parent, 2, then 6: the closure captures its local variables in a dynamic module. A captured mutable object may still be shared by reference; a closure is not a security boundary. Avoid broad global assignment and accidental dot sourcing of unknown code.

### 6.2 Advanced function contracts

Bind input explicitly, define alternative modes, validate at the outer edge, and return one structured result per operation. Parameter attributes constrain syntax before the command body. OutputType documents intent but doesn't enforce it. The following function uses synthetic data, not actual Windows service configuration.

```powershell
function Get-LabRecord {
    <#
    .SYNOPSIS
    Return a synthetic lab row.
    .EXAMPLE
    Get-LabRecord -Name CL01
    #>
    [CmdletBinding(DefaultParameterSetName='ByName')]
    [OutputType([pscustomobject])]
    param(
        [Parameter(Mandatory,Position=0,ParameterSetName='ByName',
                   ValueFromPipelineByPropertyName)]
        [ValidateNotNullOrEmpty()][string]$Name,
        [Parameter(Mandatory,ParameterSetName='ByIndex')]
        [ValidateRange(0,100)][int]$Index,
        [ValidateSet('OK','Unknown')][string]$State='OK'
    )
    begin { $seen=0 }
    process {
        $seen++
        $label = if ($PSCmdlet.ParameterSetName -eq 'ByIndex') { "Lab-$Index" } else { $Name }
        [pscustomobject]@{Name=$label;State=$State}
    }
    end { Write-Verbose "Processed $seen rows" }
}
Get-LabRecord -Name CL01 -Verbose
Get-LabRecord -Index 2 -State Unknown
[pscustomobject]@{Name='FS01'} | Get-LabRecord
Get-Help Get-LabRecord -Full
```

| Attribute or method | Meaning |
|---|---|
| CmdletBinding | Enables advanced behavior and common parameters |
| Parameter(Mandatory) | Requires a value in that parameter set |
| Position | Enables positional binding |
| ValueFromPipeline / ByPropertyName | Accepts compatible pipeline records |
| ValidateSet, ValidateRange | Restrict alternatives or numerical range |
| ValidatePattern | Enforce text pattern, not authorization |
| ValidateScript | Custom validation; runs code during binding; keep pure/bounded |
| AllowNull, AllowEmptyString, AllowEmptyCollection | Opt into otherwise disallowed inputs where applicable |
| SupportsShouldProcess | Enables preview/confirmation API; function must actually call it |
| PSBoundParameters | Bound argument dictionary, not necessarily all default values |

Use `Get-LabRecord -Index 101` as a separate negative test; expected validation error. If state changes are required, validate one exact target, capture original state, call ShouldProcess for changes and independently verify afterward. Do not implement `-WhatIf` as just printing a message and then making the change anyway.

### 6.3 Package a module with a manifest

The module structure separates exported and internal functions. A manifest identifies the entry module, version, required modules and public exports. PowerShell module search can locate a name in several directories; check source and version before importing, especially in scheduled/elevated processes.

```powershell
$root = Join-Path $env:TEMP ('HBModule-'+[guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $root -ErrorAction Stop | Out-Null
$moduleFolder = Join-Path $root 'HBLab'
$null = New-Item -ItemType Directory -Path $moduleFolder -ErrorAction Stop
$script = Join-Path $moduleFolder 'HBLab.psm1'
$manifest = Join-Path $moduleFolder 'HBLab.psd1'
$mod = $null
try {
    @'
function Get-HBLabResult {
    [CmdletBinding()]
    param([ValidateNotNullOrEmpty()][string]$Name='CL01')
    [pscustomobject]@{Name=$Name;State='Synthetic'}
}
Export-ModuleMember -Function Get-HBLabResult
'@ | Set-Content -LiteralPath $script -Encoding UTF8 -ErrorAction Stop
    New-ModuleManifest -Path $manifest -RootModule 'HBLab.psm1' -ModuleVersion '1.0.0' `
        -FunctionsToExport 'Get-HBLabResult' -CmdletsToExport @() -AliasesToExport @() -VariablesToExport @()
    Test-ModuleManifest -Path $manifest | Select-Object Name,Version,RootModule
    $mod = Import-Module -Name $manifest -PassThru -ErrorAction Stop
    Get-Command Get-HBLabResult | Select-Object Name,Source,Version
    HBLab\Get-HBLabResult -Name FS01
} finally {
    if ($mod) { Remove-Module -ModuleInfo $mod }
    # Only the newly created GUID practice directory.
    Remove-Item -LiteralPath $root -Recurse -ErrorAction Stop
}
```

Run in a fresh shell without a module named HBLab; verify first with `Get-Module`. The manifest restricts exports and Test-ModuleManifest verifies metadata and required components; it is not an audit of module code. Default PowerShell module paths differ by edition and scope. Installing to CurrentUser or AllUsers, autoloading, `RequiredVersion` versus `MinimumVersion` or a fully qualified module specification are separate decisions. Removing a module generally affects the session, not disk files, and binary assemblies need not unload. Pin and verify the approved version and code path in automation; do not alter machine module paths in this lab.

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

### 7.1 Error records, exceptions and control flow

```mermaid
flowchart TD
    C["Cmdlet or script operation"] --> R{"Failure?"}
    R -->|No| S["Success object"]
    R -->|Nonterminating| N["Error stream, command may continue"]
    N --> A{"ErrorAction Stop?"}
    A -->|No| Q["Caller must inspect error/row"]
    A -->|Yes| T["Terminating error"]
    R -->|Terminating| T
    T --> H["Matching catch or propagation"]
    H --> F["finally releases owned resources"]
```

An ErrorRecord contains Exception, CategoryInfo, FullyQualifiedErrorId, TargetObject, InvocationInfo and possibly ErrorDetails and ScriptStackTrace. Error text can be localized and may disclose private paths; retain structured indicators and sanitize outward-facing reports. Distinguish a parameter-binding error, a resource access failure, a no-matches result and command termination.

```powershell
$missing = Join-Path $env:TEMP ('HBMissing-'+[guid]::NewGuid())
try {
    Get-Item -LiteralPath $missing -ErrorAction Stop
} catch {
    [pscustomobject]@{
        Type=$_.Exception.GetType().FullName
        Category=$_.CategoryInfo.Category
        Id=$_.FullyQualifiedErrorId
        Result='Unknown'
    }
} finally {
    Write-Verbose 'No resource created' -Verbose
}
```

`throw` creates or rethrows a terminating error; bare throw in catch rethrows the caught failure. `Write-Error` normally writes a nonterminating record (advanced functions may use PSCmdlet.WriteError or ThrowTerminatingError). `-ErrorAction SilentlyContinue` suppresses display, not necessarily failure tracking; `Ignore` differs in error history. Use `-ErrorVariable` to capture errors for a specific supported command, not just `$Error[0]` (which may be old). `$?` is an immediate success indicator, not a report contract; behavior in subexpressions differs by PowerShell version. Native nonzero codes traditionally are not automatically caught by try/catch; newer PowerShell has optional native error preference behavior. Preserve native code immediately and apply that utility's documented rules.

```powershell
& "$env:SystemRoot\System32\cmd.exe" /d /c 'exit 7'
$code = $LASTEXITCODE
if ($code -ne 0) { [pscustomobject]@{NativeCode=$code;State='SyntheticFailure'} }
```

For a real task process script, choose explicit exit codes, e.g. 0 validated report, 1 invalid input/output, 2 partially unavailable if required by contract. Exit within a module function is inappropriate because it can terminate callers. `return` a structured result instead.

### 7.2 Separate data from diagnostic streams

```powershell
function Get-LabStream {
    [CmdletBinding()]
    param()
    Write-Verbose 'read started'
    Write-Warning 'synthetic warning'
    Write-Information 'synthetic note'
    [pscustomobject]@{Name='CL01';Count=2}
}
$rows = @(Get-LabStream -Verbose -InformationAction Continue)
$rows.Count
$merged = @(Get-LabStream -Verbose -InformationAction Continue 3>&1 4>&1 6>&1)
$merged | ForEach-Object { $_.GetType().FullName }
```

First collection has one result even though other streams display messages. The second has mixed records because streams were merged. Do not export merged text as a structured report. `2>&1` merges errors into success; `*>` redirects redirectable streams to a file, not normal progress. Do not use `Write-Host` to output data a downstream command must consume; use success output for data and explicit diagnostics for other messages. When writing to a file, choose encoding and output command based on contract.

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

### 8.1 Provider dispatch and CIM are different mechanisms

A provider presents a hierarchical or named store through PowerShell's item commands. A cmdlet like Get-ChildItem invokes provider methods for the selected path. CIM cmdlets work through class and instance schemas, typically WMI providers on Windows, with properties and methods. They need not correspond to a PowerShell drive.

```mermaid
flowchart LR
    A["PowerShell command"] --> B["Item cmdlet"]
    B --> P["Provider dispatch via drive/path"]
    P --> S["Filesystem / Registry / certificate"]
    A --> C["Get-CimInstance / Invoke-CimMethod"]
    C --> M["CIM operation / management provider"]
    M --> W["Windows managed resource"]
    A --> D["Win32/.NET/COM API"]
    D --> X["OS/service boundary"]
```

```powershell
Get-PSProvider | Select-Object Name,Capabilities
Get-CimClass -ClassName Win32_OperatingSystem |
    Select-Object CimClassName,CimClassProperties
$os = Get-CimInstance -ClassName Win32_OperatingSystem
$os | Select-Object Caption,Version,LastBootUpTime
Get-CimInstance -ClassName Win32_Service -Filter "Name = 'W32Time'" |
    Select-Object Name,State,StartMode,ProcessId
```

CIM class is a schema; instance represents a managed resource; method can read or change state according to its documented semantics and authorization. `-Filter` is a provider-side WQL predicate, not PowerShell's `Where-Object`. A CIM method may return a method-specific status (such as ReturnValue), separate from PowerShell exceptions; do not assume a method returned successfully simply because the call produced an object. Read [remote management](../../remote-management/docs/remote-management.md) for namespaces, transport, WS-Man, DCOM and WQL.

### 8.2 Serialization boundaries and encoding

```powershell
$nested = [pscustomobject]@{Host='CL01';State=$null;Stats=[pscustomobject]@{Count=7;OK=$true}}
$json = $nested | ConvertTo-Json -Depth 5
$restored = $json | ConvertFrom-Json
$restored.Stats.Count.GetType().Name
$restored.Stats.OK.GetType().Name
$csv = $nested | Select-Object Host,State,@{n='Count';e={$_.Stats.Count}} |
    ConvertTo-Csv -NoTypeInformation
$back = $csv | ConvertFrom-Csv
$back.Count.GetType().Name
```

In CSV the count is text. JSON numbers and Booleans reconstruct JSON-compatible types; don't assume the exact original .NET type across versions. A property named Count can collide with collection Count. Inspect `$back.PSObject.Properties` and ensure single row. CLIXML preserves selected types and richer object metadata but does not turn arbitrary objects into live original resources. Secret handling with SecureString/PSCredential is a separate design; never export credentials to shared files or embed them in logs.

PowerShell 5.1 often writes UTF-16LE via Out-File and UTF-8 with BOM via -Encoding UTF8, whereas 7 generally defaults to UTF-8 without BOM. `Get-Content` defaults differ on BOM-less files; choose encoding explicit to the generating and consuming versions. Binary content must use supported byte APIs rather than reading lines; see `Get-Content -Encoding Byte` in 5.1 and `-AsByteStream` in newer editions. Keep original log bytes for evidence. The detailed [format guide](command-reference.md#25-data-exchange-and-output) covers CSV, JSON, XML, CLIXML, archives and pattern search.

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

### 9.1 Job and session state lifecycle

```mermaid
stateDiagram-v2
    [*] --> NotStarted
    NotStarted --> Running
    Running --> Completed: normal completion
    Running --> Failed: terminating failure
    Running --> Stopped: cancellation
    Completed --> Removed: retrieve and remove
    Failed --> Removed: capture errors and remove
    Stopped --> Removed: cleanup
    Removed --> [*]
```

Simplified subset of job states; remote jobs can also be disconnected/blocked. `Wait-Job -Timeout` bounds the wait, not execution; timeout doesn't stop the job. `Receive-Job` drains available results unless `-Keep`; repeated -Keep can duplicate rows when collected twice. `Remove-Job` forgets job history, not necessarily an already written file. Use one Job object you created rather than all system jobs.

```powershell
$j = Start-Job -ScriptBlock { param($n) [pscustomobject]@{PID=$PID;Result=$n*2} } -ArgumentList 7
try {
    if (-not (Wait-Job -Job $j -Timeout 20)) { throw 'Job wait expired' }
    $r = @(Receive-Job -Job $j -ErrorAction Stop)
    if ($j.State -ne 'Completed' -or $r.Count -ne 1 -or $r[0].Result -ne 14) {
        throw 'Unexpected result or job failure'
    }
    $r
} finally {
    if ($j.State -notin 'Completed','Failed','Stopped') { Stop-Job -Job $j }
    Remove-Job -Job $j
}
```

A local process job should have a different PID from the parent; process separation serializes results. Use explicit arguments and verify returned values; never rely on implicit parent variable visibility. For advanced execution use [03.05 runspaces](runspaces.md). For remote execution compare endpoint name and user identity, validate host, capture errors per target and close only sessions you created. See [Chapter 14](../../remote-management/docs/remote-management.md) for listener, authentication and session configuration.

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

### 10.1 Debugging with a known input

Choose one ordinary script block and demonstrate a wrong result before modifying it. Breakpoints can stop a script in an interactive host; do not set unattended breakpoints in scheduled workloads. Inspect only safe variables. Trace-Command with ParameterBinding helps distinguish an argument error from a provider error. Parser.ParseFile and unit tests supplement manual investigation.

```powershell
$sample = @([pscustomobject]@{Host='CL01';Count='10'},[pscustomobject]@{Host='FS01';Count='2'})
$sample | Sort-Object Count
$sample | Sort-Object @{Expression={[int]$_.Count}}
```

Expected text ordering differs from numeric ordering. Fix schema at the ingestion boundary; if untrusted, use TryParse and retain a distinct invalid state. When reading existing scripts, inspect command source, parameters, expected side effects, approved path, signature/hash and actual user. A signature establishes specific integrity/publisher information, not safety. Do not run unsigned external code, disable execution policy or protected language restrictions to troubleshoot.

| Development tool | Question |
|---|---|
| Parser.ParseInput / ParseFile | Is the syntax accepted by the specified parser? |
| Get-Command / Get-Help | Which actual definition/parameters are available? |
| Trace-Command | How did discovery or binding occur for a synthetic case? |
| Get-PSCallStack | Which script/function frames are active? |
| Set/Get/Remove-PSBreakpoint | Stop at a known location in approved interactive code |
| Pester (approved installed module) | Do known input/output expectations and negative cases pass? |
| PSScriptAnalyzer (optional) | Which style and static analysis rules flag the reviewed code? |

Use [Test-PowerShellBook.ps1](https://github.com/ajettesla/infra-handbook/blob/main/02-windows/powershell/scripts/Test-PowerShellBook.ps1) on a suitable lab Windows host for the book's own parsing/function checks (DSC parsing is opt-in with -IncludeDsc on the matching 5.1 lab), [AuditXml.Tests.ps1](https://github.com/ajettesla/infra-handbook/blob/main/02-windows/powershell/scripts/AuditXml.Tests.ps1) for synthetic XML fixtures and [the command inventory](https://github.com/ajettesla/infra-handbook/blob/main/02-windows/powershell/scripts/Get-CommandInventory.ps1) for local metadata. These tests are not Windows role end-to-end acceptance tests. Record the engine, module versions, exact tested input and actual output; a passing parser cannot prove correct runtime behavior.

## 11. Learning checkpoint

Explain the difference between shell host, process and runspace; choose a different command parameter set; predict the type of emitted object; validate a script without running it; handle nonterminating and native failures; distinguish scheduled/remote/user identities; report distinct unknown status and verify a scheduled result. Continue to the [command catalog](command-reference.md) to apply the language to each Windows subsystem.

Official references: [PowerShell documentation](https://learn.microsoft.com/powershell/), [about topics](https://learn.microsoft.com/powershell/module/microsoft.powershell.core/about/), [parameter binding](https://learn.microsoft.com/powershell/module/microsoft.powershell.core/about/about_parameter_binding), [PowerShell SDK](https://learn.microsoft.com/powershell/scripting/developer/hosting/windows-powershell-runspace), [differences from Windows PowerShell](https://learn.microsoft.com/powershell/scripting/whats-new/differences-from-windows-powershell).

## Advanced implementation books

- [DSC](dsc.md): configuration source, resources, MOF, LCM, drift and modern DSC.
- [JEA](jea.md): role capability, session configuration, run-as identity, endpoint ACLs, negative controls and transcript.
- [Runspaces](runspaces.md): session state, asynchronous invocation, pool lifetime, errors, concurrency and .NET hosting.

Additional Microsoft references: [parsing](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.core/about/about_parsing?view=powershell-5.1) · [parameter binding order](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.core/about/about_parameter_binding) · [advanced parameters](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.core/about/about_functions_advanced_parameters) · [output streams](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.core/about/about_output_streams) · [scope](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.core/about/about_scopes).
