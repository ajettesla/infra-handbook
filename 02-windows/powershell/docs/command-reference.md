# Windows PowerShell command reference and automation cookbook

**Chapter 03 · Further study 03.02 — PowerShell**

[Main lesson](powershell-complete.md) · [Course map](../../overview/docs/overview-complete.md#reading-order) · [← Previous further study](language-and-engine.md) · [Next further study →](terminal-administration.md)

> Expanded writing pass; live tests pending; Windows PowerShell 5.1 base, Windows Server 2022 and Windows 11. Optional roles, RSAT, editions, module versions and PowerShell 7 affect availability. Read [engine and language](language-and-engine.md) before running unfamiliar commands. For the Linux-to-Windows practical workflow, use [terminal administration](terminal-administration.md) after the [grep and output filtering exercises](#27-grep-style-search-filtering-and-extraction).

## 1. Find every command available to your Windows installation

There is no universal finite PowerShell command list. Windows, RSAT, installed modules, profile functions, aliases, optional roles and PATH determine the actual set. Microsoft's core and role-module references list the authoritative parameter sets. Use the engine itself to generate the catalog, including where a command comes from, rather than memorizing only a list.

```powershell
$PSVersionTable
Get-Module -ListAvailable | Sort-Object Name,Version | Select Name,Version,Path
Get-Command -Name * -All | Group-Object CommandType
Get-Command -Name * -All | Group-Object Source | Sort-Object Count -Descending
Get-Command -Module Microsoft.PowerShell.Management,Microsoft.PowerShell.Utility
Get-Command -Noun '*Event*' -All
Get-Command Get-WinEvent -Syntax
Get-Help Get-WinEvent -Full
Get-Help Get-WinEvent -Examples
Get-Help about_*
```

Use [Get-CommandInventory.ps1](https://github.com/ajettesla/infra-handbook/blob/main/02-windows/powershell/scripts/Get-CommandInventory.ps1) on the installed host to generate catalog rows. This inventories discoverable metadata, not the behavior of external executables. Exact-name discovery or metadata access may load installed modules and run initialization code; use a trusted lab session, never unknown modules in a privileged shell. It does not intentionally invoke listed administrative operations or install modules. Store the results privately because paths can reveal user/system details. Compare catalogs from CL01, DC01, CA01 and ADFS01; note gaps due to feature or edition. The optional IncludeSyntax switch reads declared parameter sets from the command metadata and records SyntaxStatus; native executable syntax is not inferred. Get-Help -Online uses official web help; Update-Help downloads supported help only when approved and online. Module help may be absent locally.

```powershell
$catalog = & .\02-windows\powershell\scripts\Get-CommandInventory.ps1 -IncludeSyntax
$catalog | Group-Object CommandType | Sort-Object Count -Descending
$catalog | Where-Object Name -eq 'Get-WinEvent' | Format-List
# Save only to your approved private folder; do not commit:
$catalog | Export-Csv (Join-Path $env:LOCALAPPDATA 'Handbook-CommandInventory.csv') -NoTypeInformation -Encoding UTF8
```

### 1.1 Discovery, help and command metadata

`Get-Command` answers "what definition can this session invoke?" `Get-Help` answers "what documentation is available for it?" `Get-Member` answers "what properties and methods did the object actually returned have?" These are three different operations, and all three matter.

| Get-Command option | Purpose |
|---|---|
| `-Name` | Exact name or wildcard pattern |
| `-All` | Show definitions that otherwise lose precedence in lookup |
| `-CommandType` | Cmdlet, Function, Filter, Alias, ExternalScript, Application, etc. |
| `-Module` | Filter by module name |
| `-FullyQualifiedModule` | Specify module name/version constraints in module specification |
| `-Verb / -Noun` | Filter command names using verb/noun components |
| `-ParameterName / -ParameterType` | Search available command metadata for input shapes |
| `-Syntax` | Show syntax for discovered definition |
| `-ListImported` | Limit discovery to current session's imported commands |
| `-ArgumentList` | Provide contextual arguments for discovering applicable dynamic parameters |

```powershell
Get-Command -Verb Get -Noun '*Service*' -CommandType Cmdlet
Get-Command -Name Get-ChildItem -All
Get-Command -Name Get-ChildItem -ArgumentList $env:TEMP -Syntax
Get-Command -CommandType Application -Name whoami.exe
Get-Command -Module Microsoft.PowerShell.Utility -ParameterName InputObject
Get-Verb | Select-Object -First 10
```

Exact-name lookup can auto-import an installed module; discovery is not an execution of the discovered command, but module discovery/import may execute module initialization. Do not inventory unknown third-party modules in a privileged shell. Dynamic provider parameters depend on context. Enumerating commands on a constrained endpoint may reveal only allowed commands. The same OS in another architecture or edition can expose different command sets.

| Get-Help mode | Question |
|---|---|
| `Get-Help Get-ChildItem` | Summary and basic syntax |
| `-Detailed` | More parameter information and examples |
| `-Full` | Full available help with metadata/notes |
| `-Examples` | Usage examples (review before running) |
| `-Parameter Filter` | One parameter, including applicable syntax |
| `-Online` | Open matching official web help, if available |
| `Get-Help about_*` | Available conceptual help topics |
| `Update-Help` / `Save-Help` | Download approved help / save for offline transfer, subject to network, module support and authorization |

```powershell
Get-Help Get-ChildItem -Full
Get-Help Get-ChildItem -Parameter LiteralPath
Get-Help Get-ChildItem -Examples
Get-Help about_Parameter_Binding
Get-Help about_Providers
```

Inspect syntax if help is absent. Parameter sets and types are available from `(Get-Command Get-ChildItem).ParameterSets`. Versioned web documentation may describe options not in the actual installed version. The [engine binding exercise](language-and-engine.md#22-read-metadata-and-parameter-sets) shows how to export metadata for every parameter.

### 1.2 Aliases, history and profiles

```powershell
Get-Alias -Name gci,ls,sc -ErrorAction SilentlyContinue |
    Select-Object Name,Definition,Options
Get-Command sc,sc.exe -All | Select-Object Name,CommandType,Source
Get-History -Count 5 | Select-Object Id,ExecutionStatus,StartExecutionTime
& {
    New-Alias -Name hbDate -Value Get-Date -Scope Local
    hbDate
    Get-Alias hbDate
}
Get-Alias hbDate -ErrorAction SilentlyContinue
```

Use fresh shell (ensure hbDate unused). Alias creates a new name for an existing command, not a macro with baked-in arguments. `Set-Alias` creates/redefines alias; `-Scope` controls lifetime, `-Option` can impose alias restrictions. Full names make report scripts understandable. `Get-History -Id N` reads engine command history; `Invoke-History -Id N` reruns the command, including side effects, and `Clear-History` changes session history. Do not rerun or erase investigation history. PSReadLine's persistent history is separate from engine history and can include sensitive commands; inspect configuration only on your lab account and don't export raw history. `-NoProfile` prevents ordinary profile loading but doesn't make a privileged shell safe from all module/import side effects.

## 2. Core commands and operations

These are families of operations, not instructions to execute destructive commands. Get-Help NAME -Full and module-specific docs provide all parameter sets. For mutating commands use the matching role lab, narrow scope, reviewed before-state, -WhatIf when implemented, and verification.

| Family | Commands to learn | Practice |
|---|---|---|
| Command discovery | Get-Command, Get-Help, Get-Verb, Get-Alias, New-Alias, Set-Alias, Get-History, Invoke-History, Clear-History | find command/alias, view history privately; avoid rerunning a command blindly |
| Object inspection | Get-Member, Select-Object, Where-Object, ForEach-Object, Sort-Object, Group-Object, Measure-Object, Compare-Object, Tee-Object | compare small process/service samples |
| Output | Write-Output, Write-Error, Write-Warning, Write-Verbose, Write-Debug, Write-Information, Write-Host, Write-Progress, Out-Default, Out-Host, Out-Null, Out-String, Out-File, Format-Table, Format-List, Format-Wide, Format-Custom | keep data vs formatting separate |
| Variables | Get-Variable, Set-Variable, New-Variable, Clear-Variable, Remove-Variable | use private test variable |
| Text | Select-String, Format-Hex, Get-Content, Set-Content, Add-Content, Clear-Content, ConvertFrom-StringData | inspect copies, not original evidence |
| Date and math | Get-Date, New-TimeSpan, Get-Random, Get-FileHash, [math] static functions | UTC time, SHA256, numeric calculations |
| Files | Get-Item, Get-ChildItem, New-Item, Copy-Item, Move-Item, Rename-Item, Remove-Item, Test-Path, Resolve-Path, Join-Path, Split-Path | use GUID lab folder |
| Location | Get-Location, Set-Location, Push-Location, Pop-Location, Get-PSDrive, New-PSDrive, Remove-PSDrive, Get-PSProvider | compare provider drives |
| Properties | Get-ItemProperty, Get-ItemPropertyValue, New-ItemProperty, Set-ItemProperty, Remove-ItemProperty, Rename-ItemProperty | lab Registry value |
| Data | Import-Csv, Export-Csv, ConvertFrom-Csv, ConvertTo-Csv, ConvertFrom-Json, ConvertTo-Json, Import-Clixml, Export-Clixml, ConvertTo-Html, ConvertTo-Xml, Select-Xml | round trip synthetic data |
| Compression | Compress-Archive, Expand-Archive | copy files to dedicated archive, check limitations |
| Modules | Get-Module, Import-Module, Remove-Module, New-Module, New-ModuleManifest, Test-ModuleManifest, Export-ModuleMember, Get-InstalledModule (PowerShellGet), Find-Module, Install-Module, Update-Module | inspect approved installed versions |
| Scripts | Get-AuthenticodeSignature, Set-AuthenticodeSignature, Get-ExecutionPolicy, Set-ExecutionPolicy, Start-Transcript, Stop-Transcript | observe signing/status; change only approved settings |
| Debug | Get-PSCallStack, Set-PSBreakpoint, Get-PSBreakpoint, Enable-PSBreakpoint, Disable-PSBreakpoint, Remove-PSBreakpoint, Trace-Command | debug own test code |

### Lab: file and object operations without touching existing data

```powershell
$root = Join-Path $env:TEMP ('Handbook-' + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $root -ErrorAction Stop | Out-Null
try {
    $file = Join-Path $root 'input.txt'
    Set-Content -LiteralPath $file -Value @('Status: OK','Status: Unknown') -Encoding UTF8
    Get-Content -LiteralPath $file
    Select-String -LiteralPath $file -Pattern 'Unknown'
    $copy = Join-Path $root 'copy.txt'
    Copy-Item -LiteralPath $file -Destination $copy
    Get-FileHash -LiteralPath $file,$copy
    Get-ChildItem -LiteralPath $root -File | Select Name,Length,LastWriteTimeUtc
    Get-ChildItem -LiteralPath $root -File | Export-Csv (Join-Path $root 'inventory.csv') -NoTypeInformation
    Import-Csv (Join-Path $root 'inventory.csv')
    Remove-Item -LiteralPath $copy -WhatIf
} finally {
    # Newly created, uniquely named private directory only.
    Remove-Item -LiteralPath $root -Recurse -ErrorAction Stop
}
```

### 2.1 Object discovery and transformation

Create one synthetic data set and keep the same session for all examples in sections 2.1–2.3. The records model a service-health report with a missing reading and a real zero. No services are queried or modified.

```powershell
$rows = @(
    [pscustomobject]@{Host='CL01';Service='EventLog';Count=2;State='OK'}
    [pscustomobject]@{Host='DC01';Service='EventLog';Count=12;State='OK'}
    [pscustomobject]@{Host='FS01';Service='Schedule';Count=$null;State='Unknown'}
    [pscustomobject]@{Host='CA01';Service='Schedule';Count=0;State='OK'}
    [pscustomobject]@{Host='CL01';Service='Schedule';Count=4;State='OK'}
)
```

#### Get-Member — inspect the returned object

| Option | Meaning |
|---|---|
| `-InputObject` | Inspect the object itself instead of enumerating pipeline input |
| `-Name` | Select member names/patterns |
| `-MemberType` | Properties, methods, alias/note properties, etc. |
| `-View` | Adapted, Base, Extended, All views |
| `-Static` | Inspect static members of a type rather than instance members |
| `-Force` | Include additional PowerShell/intrinsic details |

```powershell
$rows[0] | Get-Member
$rows | Get-Member -MemberType NoteProperty
Get-Member -InputObject $rows
$rows[0] | Get-Member -Name Count
[datetime] | Get-Member -Static -MemberType Method
$rows[0].PSObject.Properties | Select-Object Name,Value
```

Inspecting `$rows` by pipeline describes record types; -InputObject describes the array object. Get-Member reports types/members, not a data row for every input item. This is how you learn what a cmdlet returned even when its default table hides properties.

#### Where-Object — evaluate conditions

| Parameter/form | Meaning |
|---|---|
| `-FilterScript { ... }` | Arbitrary Boolean expression for each input |
| `-Property State -EQ OK` | Simplified single-property comparison |
| `-GT / -GE / -LT / -LE` | Numeric/typed comparisons |
| `-Like / -Match` | Wildcard/regex matching |
| `-CEQ / -CLike / -CMatch` | Case-sensitive variants where applicable |
| `-In / -Contains` | Membership variants; left/right roles differ |
| `-Not` | Negate property test (where supported syntax) |

```powershell
$known = @($rows | Where-Object State -eq 'OK')
$known.Count
$known | Where-Object { $null -ne $_.Count -and $_.Count -ge 4 }
$rows | Where-Object { $_.Host -like 'CL*' -and $_.Service -eq 'Schedule' }
$rows | Where-Object { $null -eq $_.Count }
```

Expected 4 known, 2 with count at least 4, one CL01 Schedule, one Unknown. A filter passes original objects; it doesn't produce a separate Boolean output per row. For large sources read using supported server/provider filter first, e.g. `Get-WinEvent -FilterHashtable` or `Get-CimInstance -Filter`. Then filter remaining fields locally. Filtering unknown counts by truthiness would discard valid zero.

#### ForEach-Object — operate on every record

| Form | Purpose |
|---|---|
| `-Process { ... }` | Process each arriving item |
| `-Begin { ... } -Process { ... } -End { ... }` | Setup, per-item work, final output |
| `-MemberName Name` | Property or method access on each input |
| `-ArgumentList` | Arguments for member invocation |
| `-Parallel` (PowerShell 7+) | Run independent script blocks concurrently; see runspaces lesson |

```powershell
$rows | ForEach-Object -MemberName Host
$rows | ForEach-Object -Begin { $n=0 } -Process { $n++ } -End { $n }
$known | ForEach-Object {
    [pscustomobject]@{Key="$($_.Host)/$($_.Service)";Count=$_.Count}
}
```

First output includes five hosts (CL01 twice). Second returns 5; last emits four newly shaped objects. `foreach ($r in $rows) {...}` is the language loop and works over a collection expression. `ForEach-Object` is a cmdlet and can run as input arrives. Avoid parallel execution for dependent changes and never assume output order across concurrent workers.

#### Sort-Object — order by typed values

| Parameter | Purpose |
|---|---|
| `-Property` | One or more property names/expressions |
| `-Descending` | Reverse order |
| `-Unique` | Suppress equal sort keys (not a general deduplication identity guarantee) |
| `-CaseSensitive` / `-Culture` | Text comparison behavior |
| `-InputObject` | Explicit input object, not necessarily collection enumeration |
| `-Stable, -Top, -Bottom` | Version-specific options; discover in PowerShell 7 before use |

```powershell
$known | Sort-Object Count -Descending
$known | Sort-Object Host,Service
$known | Sort-Object @{Expression='Count';Descending=$true},Host
'2','10','9' | Sort-Object
2,10,9 | Sort-Object
```

For numeric sort use numeric properties. The first order is 12,4,2,0. String ordering is 10,2,9; numeric 2,9,10. Sort typically needs input materialized; it can consume memory on huge logs. If deterministic ordering matters, add a unique secondary key instead of relying on tie order.

#### Select-Object — project properties or choose rows

| Option | Purpose |
|---|---|
| `-Property` | Pick properties, including calculated columns |
| `-ExcludeProperty` | Exclude properties from a projection |
| `-ExpandProperty` | Emit values of one property (can enumerate collections) |
| `-First / -Last` | Select first/last N input items |
| `-Skip / -Index` | Skip or select zero-based item positions |
| `-Unique` | Suppress duplicates based on selected object/property semantics |
| `-Wait` | Disable early termination optimization for First/Index in supported contexts |

```powershell
$projection = $known | Select-Object Host,Service,Count,
    @{Name='DoubleCount';Expression={$_.Count*2}}
$projection | Get-Member
$projection | Select-Object -First 2
$known | Select-Object -ExpandProperty Host -Unique
$rows | Select-Object -Property * -ExcludeProperty Service
$rows | Select-Object -Index 0,3
```

Selection of properties creates new records; they are not the original live objects. Expansion of Host returns strings. Selecting two rows before sort differs from sorting the whole input and then taking the top two. `-First` can stop upstream commands early; do not use a truncation stage after a pipeline whose state changes must all finish. See [Select-Object docs](https://learn.microsoft.com/powershell/module/microsoft.powershell.utility/select-object).

#### Group-Object — count by meaningful key

| Option | Meaning |
|---|---|
| `-Property` | Group by property or expression (multiple keys possible) |
| `-NoElement` | Avoid retaining members in each group |
| `-AsHashTable` | Return a lookup table rather than GroupInfo rows |
| `-AsString` | Use string keys with hash-table form |
| `-CaseSensitive` | Case-sensitive comparison; support in combinations varies by edition |

```powershell
$rows | Group-Object Host | Select-Object Name,Count
$rows | Group-Object Service,State -NoElement
$groups = $rows | Group-Object Host -AsHashTable -AsString
$groups['CL01'] | Select-Object Host,Service,Count
```

CL01 has two input records; each other host has one. Group Count counts rows, not the sum of the Count property. The group members are available in Group unless -NoElement was used. For multi-key groups preserve original key fields for reliable reporting instead of parsing a concatenated display name.

#### Measure-Object — calculate a numeric or text summary

```powershell
$known | Measure-Object
$known | Measure-Object -Property Count -Sum -Minimum -Maximum -Average
'hello','world' | Measure-Object -Character -Word -Line
```

Expected 4 rows, Count 4, Sum 18, Min 0, Max 12, Average 4.5 for known values. Measure returns a summary object (Count, Sum, etc.), not every input row. `-Sum`, `-Average`, `-Minimum`, `-Maximum` work for applicable numeric properties; check `-StandardDeviation` / `-AllStats` availability in your installed engine. `-Line`, `-Word`, `-Character` and `-IgnoreWhiteSpace` are text measures. For missing fields decide explicitly whether to exclude, reject or report unavailable.

#### Compare-Object — difference, not a change history

```powershell
$before = @('EventLog','Schedule','W32Time')
$after = @('EventLog','Schedule','BITS')
Compare-Object -ReferenceObject $before -DifferenceObject $after
Compare-Object -ReferenceObject $before -DifferenceObject $after -IncludeEqual
```

| Parameter/indicator | Meaning |
|---|---|
| ReferenceObject / DifferenceObject | Baseline collection versus comparison collection |
| Property | Compare given fields instead of object representations |
| IncludeEqual | Include matching items (==) |
| ExcludeDifferent | Omit differences, pair with IncludeEqual in 5.1 |
| PassThru | Return input type with SideIndicator property where possible |
| SyncWindow | Limit synchronization search; smaller window can affect result |
| <= / => | Present on reference / difference side |

For machine inventory compare a stable identity key plus relevant fields, not just object display or ordering. A changed name might appear as one removal and one addition. A missing input can produce an error or misleading empty comparison. Verify data completeness first; no difference only proves equivalence under the chosen comparison.

#### Tee-Object — copy results without interrupting the pipeline

```powershell
$rows | Tee-Object -Variable capturedRows | Group-Object State
$capturedRows.Count
```

Expect 5 captured records and two groups. `-Variable` retains a session variable; `-FilePath` writes a formatted representation to a file, not a durable exact object serialization, and `-Append` applies in relevant file parameter sets. Use Export-Csv/Export-Clixml in a separate verified export when exact report schema matters. Tee can buffer data; avoid unexpectedly retaining very large log streams.

### 2.2 Output and formatting commands

```mermaid
flowchart LR
    O["Original data objects"] --> P["Select-Object projection"]
    P --> C["Export-Csv / ConvertTo-Json"]
    O --> F["Format-Table / Format-List"]
    F --> H["Out-Host / Out-String / Out-File"]
    O --> D["Separate diagnostic messages"]
```

| Cmdlet | Principal options / role |
|---|---|
| Write-Output | `-InputObject`, `-NoEnumerate`; success data, not necessarily terminal text |
| Write-Error | `-Message` or `-ErrorRecord`, `-Category`, `-ErrorId`, `-TargetObject`; error stream |
| Write-Warning | Message to warning stream |
| Write-Verbose | Diagnostic message selected with `-Verbose` or preference |
| Write-Debug | Debug stream, selected through debug handling |
| Write-Information | `-MessageData`, `-Tags`; information stream |
| Write-Host | Host-facing message, information stream in 5.1+; not success data |
| Write-Progress | `-Activity`, `-Status`, `-PercentComplete`, `-Id`, `-Completed` |
| Out-Null | Discard received success output |
| Out-String | `-Stream` for separate text lines vs one combined string; `-Width` |
| Out-File | `-FilePath/-LiteralPath`, `-Encoding`, `-Append`, `-NoClobber`, `-Width`; formatted text |
| Format-Table | `-Property`, `-AutoSize`, `-Wrap`, `-GroupBy` |
| Format-List | `-Property *` for many displayed details; `-GroupBy` |
| Format-Wide | `-Property`, `-Column`, one property per item in columns |
| Format-Custom | Custom formatting view/depth |
| Out-Default / Out-Host | Default display routing / direct host display |

```powershell
$rows | Format-Table Host,Service,Count,State -AutoSize
$rows[0] | Format-List *
$rows | Format-Wide -Property Host -Column 3
$text = $rows | Format-Table Host,State | Out-String -Width 120
$text.GetType().Name
$formatted = @($rows | Format-Table Host,Count)
$formatted[0].GetType().FullName
```

The last object is a formatting instruction, not the original service-health record. Never pipe Format-Table into Export-Csv. Choose data shape with Select-Object and display shape with Format-Table. Write-Progress is host-oriented; a task without interactive display still needs structured status/error output. See [stream exercise](language-and-engine.md#72-separate-data-from-diagnostic-streams).

### 2.3 Variables, text, dates and numbers

| Command | Main options and meaning |
|---|---|
| Get-Variable | `-Name`, `-Scope`, `-ValueOnly`; inspect variable metadata/value |
| New-Variable | `-Name`, `-Value`, `-Scope`, `-Option`; create |
| Set-Variable | `-Name`, `-Value`, `-Scope`; assign |
| Clear-Variable | `-Name`, `-Scope`; retain name but clear value |
| Remove-Variable | `-Name`, `-Scope`; remove binding |
| Get-Date | `-Date`, components, `-Format`, `-UFormat`; formatted forms return text |
| New-TimeSpan | `-Start/-End` or `-Days/-Hours/-Minutes/-Seconds` |
| Get-Random | `-Minimum/-Maximum`, `-Count`, `-InputObject`; simulation, not secret generation |
| Get-FileHash | `-LiteralPath/-Path` or `-InputStream`, `-Algorithm` (SHA256 default) |
| Select-String | `-Pattern`, `-SimpleMatch`, `-CaseSensitive`, `-NotMatch`, `-AllMatches`, `-Context`, `-LiteralPath` |
| ConvertFrom-StringData | Parse simple key=value text; escape rules apply |
| Format-Hex | Inspect bytes (options vary with version); not a text decoder |

```powershell
& {
    New-Variable -Name hbCount -Value 5 -Scope Local
    Get-Variable hbCount -ValueOnly
    Set-Variable -Name hbCount -Value 7 -Scope Local
    Clear-Variable -Name hbCount -Scope Local
    $null -eq (Get-Variable hbCount -ValueOnly)
    Remove-Variable -Name hbCount -Scope Local
}
$now = Get-Date
$now.ToUniversalTime().ToString('o')
New-TimeSpan -Start $now -End $now.AddMinutes(5)
Get-Random -Minimum 0 -Maximum 10
'User=CL01','Log=System','User=FS01' | Select-String -Pattern '^User=(?<host>.+)$'
'User=CL01','Log=System' | Select-String -SimpleMatch 'Log='
@'
Host=CL01
State=OK
'@ | ConvertFrom-StringData
```

Clear-Variable leaves a variable with null; Remove-Variable removes the binding (another outer scope could still have a variable of that name). Get-Random maximum for integer ranges is exclusive; do not use it to generate credentials. Select-String returns MatchInfo objects with line, filename and Match collection when applicable; use .Matches and .Groups after a confirmed regex match. For case-sensitive text or literal metacharacters choose explicit flags. Use datetime/DateTimeOffset calculations rather than sorting locale-dependent date strings. `Get-Date -Format` returns string, while `Get-Date` returns DateTime.

### 2.4 Files, directories and provider paths

Windows PowerShell exposes filesystem, registry, certificate, environment, variable, alias and function stores under providers. Get-PSDrive shows available drives; a temporary PSDrive is scoped to PowerShell unless configured persistently (e.g. mapped drive with -Persist under the appropriate Windows conditions). A drive created by a user is not guaranteed to exist in another scheduled/task or service session. Use canonical UNC paths for network access after authorizing the actual identity.

| Command | Key options | Behavior |
|---|---|---|
| Get-PSProvider | `-PSProvider` | Provider capabilities |
| Get-PSDrive | `-Name`, `-PSProvider`, `-Scope` | Drives in current session |
| New-PSDrive | `-Name`, `-PSProvider`, `-Root`, `-Scope`, `-Persist` | Add drive mapping; persistence differs |
| Remove-PSDrive | `-Name`, `-Scope` | Remove specified mapping |
| Get-Location | `-PSProvider`, `-PSDrive` | Current provider location |
| Set-Location | `-LiteralPath/-Path`, `-PassThru` | Change PowerShell location |
| Push-Location / Pop-Location | `-StackName`, path / PassThru where supported | Save/restore location |
| Join-Path | `-Path`, `-ChildPath`, `-Resolve` | Build provider paths |
| Split-Path | `-Parent`, `-Leaf`, `-Qualifier`, `-NoQualifier`; `-Extension` on newer engines | Isolate path components |
| Resolve-Path | `-LiteralPath/-Path` | Resolve existing provider path |
| Test-Path | `-LiteralPath/-Path`, `-PathType Leaf/Container`, `-IsValid` | Test existence/type or syntactic validity separately |
| Get-Item | `-LiteralPath/-Path`, `-Force` | Item itself, not its contents |
| Get-ChildItem | `-LiteralPath/-Path`, `-Filter`, `-Include/-Exclude`, `-Recurse`, `-Depth`, `-Force`, filesystem `-File/-Directory` | Enumerate children |
| New-Item | `-Path`, `-Name`, `-ItemType`, `-Value`, `-Force` | Create provider-specific item |
| Copy-Item | `-LiteralPath/-Path`, `-Destination`, `-Recurse`, `-Container`, `-Force` | Copy; inspect overwrite behavior |
| Move-Item | `-LiteralPath/-Path`, `-Destination`, `-Force` | Relocate, may cross provider limitations |
| Rename-Item | `-LiteralPath/-Path`, `-NewName` | Rename without moving to another folder |
| Remove-Item | `-LiteralPath/-Path`, `-Recurse`, `-Force`, `-WhatIf` | Delete; not guaranteed recycle-bin recovery |

`Get-ChildItem` is not just Windows's version of ls: object properties depend on provider. Scope recursion to a new lab directory. Use -LiteralPath when names are user-supplied, especially names including square brackets; wildcard interpretation can target more than intended. `-Filter` is provider-level where supported; `-Include/-Exclude` have path/wildcard/recursive context requirements and behavior differs across versions. Use actual test data before applying conditions to production. Force does not bypass ACLs or override all locks. Copy and Move are not a backup strategy and may not preserve every ACL, stream, owner or timestamp across environments.

#### File and directory options lab

```powershell
$root = Join-Path $env:TEMP ('HBFiles-'+[guid]::NewGuid().ToString('N'))
$null = New-Item -ItemType Directory -Path $root -ErrorAction Stop
try {
    $sub = Join-Path $root 'Logs'
    $null = New-Item -ItemType Directory -Path $sub -ErrorAction Stop
    $file = Join-Path $sub 'report[1].txt'
    Set-Content -LiteralPath $file -Value @('first','second','third') -Encoding UTF8 -ErrorAction Stop
    Get-Item -LiteralPath $file | Select-Object Name,Length,FullName,LastWriteTimeUtc
    Get-ChildItem -LiteralPath $root -Directory
    Get-ChildItem -LiteralPath $root -Recurse -Depth 1 -File -Filter '*.txt'
    Resolve-Path -LiteralPath $file
    [IO.Path]::GetFileName($file) # Literal filesystem path; Split-Path -Leaf uses -Path in 5.1
    Test-Path -LiteralPath $file -PathType Leaf
    Test-Path -LiteralPath $sub -PathType Container
    $copy = Join-Path $root 'copy.txt'
    Copy-Item -LiteralPath $file -Destination $copy -ErrorAction Stop
    Get-FileHash -LiteralPath $file,$copy -Algorithm SHA256
    Rename-Item -LiteralPath $copy -NewName 'renamed.txt' -ErrorAction Stop
    $renamed = Join-Path $root 'renamed.txt'
    Move-Item -LiteralPath $renamed -Destination (Join-Path $sub 'moved.txt') -ErrorAction Stop
    Remove-Item -LiteralPath (Join-Path $sub 'moved.txt') -WhatIf
    Test-Path -LiteralPath (Join-Path $sub 'moved.txt')
} finally {
    Remove-Item -LiteralPath $root -Recurse -ErrorAction Stop
}
```

Expected one text file initially, same hashes for copy, moved file remains after WhatIf preview; after cleanup, root is absent. Preview does not prove actual permissions or on-disk success. Reparse points, network resources, locked files, permissions and paths are different failure causes; avoid unbounded recursion and careless removal. See [storage](../../storage/docs/storage-complete.md) and [registry](../../registry/docs/registry-complete.md).

#### File content versus item metadata

| Command | Main options |
|---|---|
| Get-Content | `-LiteralPath/-Path`, `-TotalCount`, `-Tail`, `-ReadCount`, `-Raw`, `-Encoding`, `-Wait` |
| Set-Content | `-Value`, `-Encoding`, `-NoNewline`; replace content |
| Add-Content | `-Value`, `-Encoding`, `-NoNewline`; append content |
| Clear-Content | Empty content without deleting item |
| Get-ItemProperty | `-Name`, `-LiteralPath`; provider item properties |
| Get-ItemPropertyValue | Return selected property value |
| New-ItemProperty | `-Name`, `-Value`, `-PropertyType` (registry) |
| Set/Remove/Rename-ItemProperty | Change, delete or rename existing provider property, where supported |

```powershell
$root = Join-Path $env:TEMP ('HBContent-'+[guid]::NewGuid().ToString('N'))
$null = New-Item -ItemType Directory -Path $root -ErrorAction Stop
try {
    $p = Join-Path $root 'demo.txt'
    Set-Content -LiteralPath $p -Value @('line1','line2') -Encoding UTF8
    Add-Content -LiteralPath $p -Value 'line3' -Encoding UTF8
    Get-Content -LiteralPath $p -TotalCount 1
    Get-Content -LiteralPath $p -Tail 2
    (Get-Content -LiteralPath $p -Raw).GetType().Name
    Get-Content -LiteralPath $p -ReadCount 2 | ForEach-Object { $_.Count }
    Select-String -LiteralPath $p -Pattern '^line[23]$'
    Get-FileHash -LiteralPath $p
    Format-Hex -Path $p | Select-Object -First 2
    Clear-Content -LiteralPath $p
    (Get-Item -LiteralPath $p).Length
} finally {
    Remove-Item -LiteralPath $root -Recurse -ErrorAction Stop
}
```

`-Raw` returns one string; default Get-Content streams lines, not byte objects. `-ReadCount` groups content into batches; `-Wait` follows a file and is not bounded unless cancelled. Do not use `Get-Content -Wait` as an EVTX parser. `Set-Content` overwrites and Add-Content appends; Clear-Content empties file contents while leaving the item. Encoding is important for logs; use the encoding expected by the consumer. The same commands can behave differently for other providers.

#### Registry provider: keys versus value properties

Use a unique temporary HKCU key under the signed-in lab user only, never a startup/security-policy key. No elevated privileges needed.

```powershell
$key = 'HKCU:\Software\HB-'+[guid]::NewGuid().ToString('N')
if (Test-Path -LiteralPath $key) { throw 'Unexpected existing key' }
$null = New-Item -Path $key -ErrorAction Stop
try {
    New-ItemProperty -LiteralPath $key -Name Sample -Value 7 -PropertyType DWord -ErrorAction Stop
    Get-Item -LiteralPath $key
    Get-ItemProperty -LiteralPath $key -Name Sample
    Get-ItemPropertyValue -LiteralPath $key -Name Sample
    Set-ItemProperty -LiteralPath $key -Name Sample -Value 8 -ErrorAction Stop
    Get-ItemPropertyValue -LiteralPath $key -Name Sample
    Rename-ItemProperty -LiteralPath $key -Name Sample -NewName SampleRenamed -ErrorAction Stop
    Remove-ItemProperty -LiteralPath $key -Name SampleRenamed -ErrorAction Stop
    (Get-Item -LiteralPath $key).Property
} finally {
    Remove-Item -LiteralPath $key -ErrorAction Stop
}
```

The registry key is the item and Sample is a value. DWord is a registry data type; type, bitness/view and key ACL affect behavior. Enumerating keys is not enumerating every value. Read [Chapter 07 Registry](../../registry/docs/registry-complete.md) for hive storage and event evidence. Environment provider `Env:` and certificate provider `Cert:` have different semantics; do not remove real certificate/private-key items or alter machine environment in this exercise.

### 2.5 Data exchange and output

| Command family | Principal options | Boundary |
|---|---|---|
| Export-Csv / Import-Csv | `-LiteralPath`, `-Delimiter`, `-UseCulture`, `-Encoding`, export `-NoTypeInformation/-NoClobber/-Append`, import `-Header` | Flat data; imported field strings |
| ConvertTo-Csv / ConvertFrom-Csv | `-Delimiter`, `-NoTypeInformation`, `-Header` | CSV strings in pipeline, no file required |
| ConvertTo-Json | `-Depth`, `-Compress`; newer edition options vary | JSON data types, nesting and serialization limits |
| ConvertFrom-Json | Parse JSON text; `-AsHashtable` and `-Depth` on applicable newer engines | Deserialized data shape, not arbitrary original object |
| Export-Clixml / Import-Clixml | `-LiteralPath`, `-Depth` on export, `-Encoding` | PowerShell serialization with type metadata for supported types |
| ConvertTo-Xml / Select-Xml | `-Depth`, `-As`; XPath and namespace map for selection | XML node structure |
| ConvertTo-Html | `-Property`, `-Title`, `-Fragment`, `-PreContent/-PostContent` | HTML presentation; not a database |
| Compress-Archive / Expand-Archive | `-Path/-LiteralPath`, `-DestinationPath`, `-Update/-Force` where applicable | ZIP archive; inspect file/hidden item limits, not system-state backup |

```powershell
$root = Join-Path $env:TEMP ('HBData-'+[guid]::NewGuid().ToString('N'))
$null = New-Item -ItemType Directory -Path $root -ErrorAction Stop
try {
    $data = @(
        [pscustomobject]@{Host='CL01';Count=7;Available=$true}
        [pscustomobject]@{Host='FS01';Count=$null;Available=$false}
    )
    $csvPath = Join-Path $root 'report.csv'
    $data | Export-Csv -LiteralPath $csvPath -Encoding UTF8 -NoTypeInformation -NoClobber
    $csv = @(Import-Csv -LiteralPath $csvPath -Encoding UTF8)
    $csv[0].Count.GetType().Name
    $csv[1].Count
    $jsonPath = Join-Path $root 'report.json'
    ConvertTo-Json -InputObject $data -Depth 5 | Set-Content -LiteralPath $jsonPath -Encoding UTF8
    $json = Get-Content -LiteralPath $jsonPath -Raw -Encoding UTF8 | ConvertFrom-Json
    if (@($json).Count -ne 2) { throw "Unexpected JSON row count" }
    $json[0].Available.GetType().Name
    $json[1].Count -eq $null
    $xmlPath = Join-Path $root 'report.clixml'
    $data | Export-Clixml -LiteralPath $xmlPath
    $objects = @(Import-Clixml -LiteralPath $xmlPath)
    $objects[0] | Get-Member
    $data | ConvertTo-Html -Property Host,Count,Available -Title 'Lab health'
    $archive = Join-Path $root 'sample.zip'
    Compress-Archive -LiteralPath $csvPath -DestinationPath $archive
    $outDir = Join-Path $root 'unpacked'
    Expand-Archive -LiteralPath $archive -DestinationPath $outDir
    Get-FileHash -LiteralPath $csvPath,(Join-Path $outDir 'report.csv')
} finally {
    Remove-Item -LiteralPath $root -Recurse -ErrorAction Stop
}
```

Expect CSV Count string, JSON Available Boolean, missing JSON value null; compare archive round-trip file hashes. CSV cannot distinguish all null/empty/type states without an explicit schema. JSON array enumeration behavior differs across versions; assign the top-level result and verify its shape and record count. For downstream analytics keep UTC timestamps, numeric values, status fields, schema version and missing-state semantics. CLIXML is not a portable credential vault; avoid exporting secrets. An archive may omit hidden files or metadata; verify actual entries and data. Only unpack approved archives into a new dedicated directory; reject unexpected paths or oversized contents.

XML event records often have a default namespace. Use exact fields rather than positional string splitting:

```powershell
[xml]$doc = '<lab xmlns="urn:handbook"><record><name>CL01</name><count>7</count></record></lab>'
Select-Xml -Xml $doc -XPath '/h:lab/h:record/h:name' -Namespace @{h='urn:handbook'} |
    ForEach-Object { $_.Node.InnerText }
```

For actual EVTX, use Event Log APIs and explicit provider/channel/schema; see [Windows records](powershell-complete.md#part-6-windows-records) and [logging](../../logging/docs/logging.md).

### 2.6 Module, script and debugging command families

| Command | Principal options / interpretation |
|---|---|
| Get-Module | `-ListAvailable`, `-Name`, `-FullyQualifiedName`, `-All` |
| Import-Module | `-Name`, `-RequiredVersion`, `-MinimumVersion`, `-Prefix`, `-Function`, `-PassThru`; import runs module initialization |
| Remove-Module | `-Name` or `-ModuleInfo`; unload from session, not delete files |
| New-Module | `-Name`, `-ScriptBlock`; dynamic in-memory module |
| New-ModuleManifest | `-Path`, `-RootModule`, `-ModuleVersion`, `-RequiredModules`, exports |
| Test-ModuleManifest | `-Path`; validates manifest metadata and dependencies |
| Export-ModuleMember | `-Function`, `-Cmdlet`, `-Alias`, `-Variable`; script module exports |
| Find/Install/Update/Get-InstalledModule | PowerShellGet commands, repository/version/scope/credential dependent; module installation is a code-trust change |
| Get-ExecutionPolicy | `-List`, `-Scope`; read configured policy |
| Get-AuthenticodeSignature | `-FilePath/-LiteralPath`; signature result, not proof of safe operation |
| Set-AuthenticodeSignature | Signs reviewed file with approved signing certificate and key; not a generic validation |
| Start-Transcript / Stop-Transcript | Capture host interaction to protected path; can reveal secrets |
| Set-PSBreakpoint | `-Script` with `-Line` or `-Command` or `-Variable`; use in own interactive script only |
| Get/Enable/Disable/Remove-PSBreakpoint | Inspect/manage exact breakpoint objects |
| Get-PSCallStack | Active call frames during debugging |
| Trace-Command | `-Name`, `-Expression`, `-PSHost`; trace selected engine internals |

```powershell
Get-Module | Select-Object Name,Version,Path
Get-Module -ListAvailable -Name Microsoft.PowerShell.Management |
    Select-Object Name,Version,Path
Get-ExecutionPolicy -List
$ExecutionContext.SessionState.LanguageMode
Trace-Command -Name ParameterBinding -Expression {
    Get-Item -LiteralPath $PSHOME
} -PSHost
```

Use [manifest and module lab](language-and-engine.md#63-package-a-module-with-a-manifest) and [debugging](language-and-engine.md#101-debugging-with-a-known-input). Module repositories/versions and PowerShellGet vs PSResourceGet differ by engine. Do not download or install modules arbitrarily on a managed machine. Execution policy settings, App Control, language mode, trust and authorization are distinct; never weaken them to run unverified scripts. See [security](../../security/docs/security-complete.md).

### 2.7 Grep-style search, filtering and extraction

Linux combines text tools like grep, awk, sed, cut, sort and uniq; Windows PowerShell has a text path (Select-String, regex/string methods) and an object path (Where-Object, Select-Object, Group-Object). Use the object path when a command exposes structured properties. For native text or application files use Select-String. The [regex lesson](language-and-engine.md#44-regular-expressions-from-first-principles) teaches pattern grammar and named captures.

| Linux example | Windows PowerShell equivalent or approach |
|---|---|
| `grep 'ERROR' app.log` | `Select-String -Path .\app.log -SimpleMatch 'ERROR'` |
| `grep -i 'error'` | Default case-insensitive matching; use -CaseSensitive for exact case |
| `grep -v` | `Select-String -NotMatch` |
| `grep -n` | MatchInfo.LineNumber |
| `grep -l` | `Select-String -List`, then select Path |
| `grep -c` | Count matching lines per input file, e.g. group by Path; distinguish no matches from unreadable file |
| `grep -o` | `Select-String -AllMatches` then enumerate Matches.Value |
| `grep -A/-B/-C` | `Select-String -Context before,after` |
| `grep -E` | `Select-String -Pattern '<.NET regex>'`; grammar differs |
| `grep -r` | `Get-ChildItem -File -Recurse -Filter '*.log'` piped to Select-String |
| `head / tail` | `Get-Content -TotalCount 10 / -Tail 10` |
| `tail -f` | `Get-Content -Tail 10 -Wait` on a text file; Ctrl+C to stop |
| `cut / awk` | `-split`, `Select-Object`, `ForEach-Object` and named regex captures |
| `sed s/.../.../g` | `-replace` in memory; explicitly write a separate output if authorized |
| `sort / uniq -c` | `Sort-Object` and `Group-Object -NoElement` |
| `wc -l` | `Get-Content` piped to `Measure-Object` (line records), or count with Measure-Object -Line for strings |
| `find /path -name '*.log'` | `Get-ChildItem -LiteralPath ... -Recurse -File -Filter '*.log'` |
| `which / type` | `Get-Command -All`, `where.exe` for native executable paths |

Aliases such as `ls`, `cat`, `sort` and `where` in Windows PowerShell resolve to PowerShell commands, not GNU implementations. Check with `Get-Command -All` and use the full name in shared scripts. Native Windows `find.exe` is a text search command, not the Linux filename search utility.

#### Select-String parameter-level exercises

| Option | Meaning / caveat |
|---|---|
| `-LiteralPath` / `-Path` | Exact file path versus wildcard path; choose exact paths for user inputs |
| `-Pattern <String[]>` | One or more patterns; regex by default |
| `-SimpleMatch` | Treat each pattern as literal text; don't expect regex captures |
| `-CaseSensitive` | Match case exactly |
| `-NotMatch` | Return lines not matching patterns |
| `-AllMatches` | Collect all regex matches per matching line, not additional MatchInfo per match |
| `-List` | First matching line per file |
| `-Quiet` | Return Boolean indicating match, not MatchInfo records |
| `-Context 2,1` | Include two preceding and one following line in Context |
| `-Encoding` | Select appropriate input encoding, exact names differ across PowerShell releases |
| `-InputObject` | Search explicitly passed input; pipe individual strings when wanting per-line results |

Use a new private lab directory. This sample writes only synthetic text and cleans up only that directory.

```powershell
$root = Join-Path $env:TEMP ('HBSearch-'+[guid]::NewGuid().ToString('N'))
$null = New-Item -ItemType Directory -Path $root -ErrorAction Stop
try {
    $fileA = Join-Path $root 'app.log'
    $fileB = Join-Path $root 'service.log'
    Set-Content -LiteralPath $fileA -Encoding UTF8 -Value @(
        'INFO app started',
        'ERROR code=1053 user=priya',
        'WARN retry',
        'ERROR code=500 code=503 user=mina',
        'INFO stopped'
    ) -ErrorAction Stop
    Set-Content -LiteralPath $fileB -Encoding UTF8 -Value @('INFO healthy','error code=42') -ErrorAction Stop
    # Literal grep, line number, context, inverse.
    Select-String -LiteralPath $fileA -SimpleMatch 'ERROR'
    Select-String -LiteralPath $fileA -SimpleMatch 'ERROR' -Context 1,1
    Select-String -LiteralPath $fileA -SimpleMatch 'ERROR' -NotMatch
    # Read exact MatchInfo fields instead of parsing formatted console text.
    $matchesByLine = @(Select-String -LiteralPath $fileA -Pattern 'code=(?<code>[0-9]+)' -AllMatches)
    $matchesByLine | Select-Object Path,LineNumber,Line
    $matchesByLine | ForEach-Object {
        $line = $_
        foreach ($m in $line.Matches) {
            [pscustomobject]@{
                File=$line.Filename; Line=$line.LineNumber
                Code=[int]$m.Groups['code'].Value
            }
        }
    }
    # Recursive file search; FileInfo pipeline inputs are read as files by Select-String.
    $hits = @(Get-ChildItem -LiteralPath $root -File -Recurse -Filter '*.log' |
        Select-String -Pattern '\bERROR\b' -ErrorAction Stop)
    $hits | Group-Object Path -NoElement | Select-Object Name,Count
    $hits | Select-Object Path,LineNumber,Line
    $found = Select-String -LiteralPath $fileA -SimpleMatch 'code=1053' -Quiet
    if (-not $found -or $matchesByLine.Count -ne 2 -or
        @($matchesByLine | ForEach-Object { $_.Matches }).Count -ne 3 -or
        $hits.Count -ne 3) { throw 'Unexpected search result' }
    # Head / tail of a text file.
    Get-Content -LiteralPath $fileA -TotalCount 2
    Get-Content -LiteralPath $fileA -Tail 2
} finally {
    Remove-Item -LiteralPath $root -Recurse -ErrorAction Stop
}
```

Expected: app.log has 2 error lines but 3 code occurrences; service.log has one lower-case error line. Two file groups, three matching lines overall. Add `-CaseSensitive` to the recursive search and only matching uppercase ERROR in app.log remains. No-match is different from a path/access/read failure; use ErrorAction Stop for an operation that must succeed and retain unknown status on exceptions. A grouping of hits omits files with zero matches unless you explicitly retain the input-file list and generate a zero per successfully read file. Count matching lines and occurrences separately. For a long-running text log follow use [the terminal logging workflow](terminal-administration.md#7-logs-from-the-terminal).

#### Native output versus PowerShell objects

```powershell
# Native rows are strings; use text search and inspect the original line.
$native = @(& "$env:SystemRoot\System32\netstat.exe" -ano)
$code = $LASTEXITCODE
if ($code -ne 0) { throw "netstat failed: $code" }
$native | Select-String -SimpleMatch 'LISTENING'
# Structured socket objects are better for exact endpoint and PID filters:
Get-NetTCPConnection -State Listen | Where-Object LocalPort -eq 443 |
    Select-Object LocalAddress,LocalPort,State,OwningProcess
```

Native text may be localized. A string match for 443 can match 1443 or a PID; use actual LocalPort with structured objects to avoid partial matches. When only text is available, choose documented output (CSV/XML if supported), parse with an explicit schema, verify expected rows and report parse failures. Run `tasklist.exe /fo csv /nh` only when using an explicit known column schema; prefer Get-Process or CIM. Avoid parsing aligned human-readable columns.

#### Text pipeline transformations (grep, cut, sort, uniq)

```powershell
$lines = @('host=CL01 status=OK','host=FS01 status=FAIL',
    'host=CL01 status=FAIL','host=FS01 status=FAIL')
$failHosts = $lines | Where-Object { $_ -match '\bstatus=FAIL\z' } | ForEach-Object {
    if ($_ -match '\Ahost=(?<host>[A-Z0-9]+) ') { $Matches['host'] }
}
$failHosts | Sort-Object
$failHosts | Group-Object -NoElement | Sort-Object Count -Descending |
    Select-Object Name,Count
$lines | ForEach-Object { ($_ -split '\s+')[0] -replace '\Ahost=','' }
```

Expected: CL01 one failure, FS01 two failures. Keep native records as text only as long as required. Parse fields into objects before aggregating; don't convert numeric counters to strings before sorting. In security analysis, preserve raw events, report unknown input and distinguish literal indicators from regular expression detection logic.

## 3. Windows command families — system and local administration

| Subsystem/module | Read and discover | Configure under the role lab |
|---|---|---|
| OS and hardware / CimCmdlets | Get-CimClass, Get-CimInstance, Get-CimSession, Get-ComputerInfo, Get-HotFix | Invoke-CimMethod, New-CimSession, Remove-CimSession |
| Process / Management | Get-Process, Wait-Process, Get-ComputerInfo | Start-Process, Stop-Process (exact owned process only), Debug-Process (authorized) |
| Services / Management | Get-Service, Get-CimInstance Win32_Service | New-Service, Set-Service, Start-Service, Stop-Service, Restart-Service, Suspend-Service, Resume-Service, Remove-Service (PS6+) |
| Counters / Diagnostics | Get-Counter, Import-Counter | Export-Counter, logman.exe (PerfMon collection) |
| LocalAccounts | Get-LocalUser, Get-LocalGroup, Get-LocalGroupMember | New-LocalUser, Set-LocalUser, Enable-LocalUser, Disable-LocalUser, Rename-LocalUser, Remove-LocalUser, New-LocalGroup, Add-LocalGroupMember, Remove-LocalGroupMember |
| Security / Management, Security | Get-Acl, Get-AuthenticodeSignature, Get-Credential | Set-Acl, Set-AuthenticodeSignature; obtain credentials only by approved process |
| Eventing / Diagnostics | Get-WinEvent, Get-EventLog (classic only, PS5.1) | New-EventLog, Write-EventLog (classic PS5.1 only), Limit-EventLog (classic); wevtutil for modern channels |
| Task Scheduler / ScheduledTasks | Get-ScheduledTask, Get-ScheduledTaskInfo, Export-ScheduledTask | New-ScheduledTaskAction/Trigger/Principal/SettingsSet, New-ScheduledTask, Register-ScheduledTask, Set-ScheduledTask, Start/Stop/Enable/Disable/Unregister-ScheduledTask |
| Storage | Get-Disk, Get-Partition, Get-Volume, Get-PhysicalDisk, Get-StoragePool, Get-VirtualDisk, Get-StorageJob | Initialize-Disk, New-Partition, Format-Volume, Resize-Partition, Set-Partition, Repair-Volume, New-StoragePool/New-VirtualDisk (disposable disk only) |
| SMB / SmbShare | Get-SmbShare, Get-SmbShareAccess, Get-SmbConnection, Get-SmbSession, Get-SmbOpenFile, Get-SmbServerConfiguration | New-SmbShare, Grant/Revoke-SmbShareAccess, Set-SmbShare, Remove-SmbShare, Set-SmbServerConfiguration |
| ServerManager | Get-WindowsFeature | Install-WindowsFeature, Uninstall-WindowsFeature |
| DISM | Get-WindowsOptionalFeature -Online, Get-WindowsCapability -Online, Get-WindowsPackage -Online | Enable/Disable-WindowsOptionalFeature, Add/Remove-WindowsCapability, Repair-WindowsImage (approved maintenance) |
| Windows updates | Get-HotFix, Get-WindowsPackage, Windows Update settings/WSUS | supported update policy and tooling; Get-HotFix is not complete update history |

```powershell
Get-ComputerInfo -Property WindowsProductName,OsBuildNumber
Get-CimInstance Win32_OperatingSystem | Select Caption,LastBootUpTime
Get-Process -Id $PID | Select Id,ProcessName,Handles,WorkingSet64
Get-Service | Where-Object Status -eq Running | Select -First 10 Name,DisplayName
Get-WinEvent -ListLog System | Select LogName,RecordCount,LogMode,MaximumSizeInBytes
Get-ScheduledTask | Group-Object State
Get-Volume | Select DriveLetter,FileSystem,HealthStatus,SizeRemaining
Get-Acl -LiteralPath $env:TEMP | Select Owner,AccessToString
```

Links: [tools](../../tools/docs/system-and-performance.md), [accounts](../../accounts/docs/accounts-complete.md), [services](../../services/docs/services-complete.md), [storage](../../storage/docs/storage-complete.md), [registry](../../registry/docs/registry-complete.md), [scheduled tasks](../../scheduled-tasks/docs/task-scheduler-reference.md).

### 3.1 OS, CIM, process and service inventory

| Command | Principal options or fields |
|---|---|
| Get-ComputerInfo | `-Property` to limit output, e.g. WindowsProductName, OsBuildNumber |
| Get-CimClass | `-ClassName`, `-Namespace`, `-CimSession`; schema/properties/methods |
| Get-CimInstance | `-ClassName` / `-Query`, `-Namespace`, `-Filter`, `-Property`, `-CimSession` |
| Get-Process | `-Name/-Id` or `-InputObject`; `-Module/-FileVersionInfo` alternative output; `-IncludeUserName` may require elevation |
| Start-Process | `-FilePath`, `-ArgumentList`, `-WorkingDirectory`, `-PassThru`, `-Wait` |
| Wait-Process | `-Id/-Name/-InputObject` and `-Timeout`; waiting does not terminate |
| Stop-Process | `-Id/-Name/-InputObject`, `-WhatIf/-Confirm` where applicable; destructive |
| Get-Service | `-Name/-DisplayName`, `-DependentServices/-RequiredServices`, `-Include/-Exclude` |
| Set-Service | `-Name/-InputObject`, `-StartupType`, `-Status` etc. (edition-specific); configure exact authorized service |
| Start/Stop/Restart-Service | `-Name` or `-InputObject`, `-PassThru` where supported; effects on dependencies vary |

```powershell
Get-ComputerInfo -Property WindowsProductName,OsBuildNumber
Get-CimClass -ClassName Win32_Service | Select-Object CimClassName,CimClassMethods
Get-CimInstance -ClassName Win32_Service -Filter "Name='W32Time'" |
    Select-Object Name,State,StartMode,StartName,ProcessId
Get-Process -Id $PID | Select-Object Id,StartTime,Path,WorkingSet64,CPU
Get-Service -Name W32Time
Get-Service -Name W32Time -RequiredServices
Get-Service -Name W32Time -DependentServices
```

Read-only. The SCM service configuration, runtime process and CIM instance are not identical. StartName describes configured account, PID may be zero when stopped; status may change during query. Do not "fix" a stopped demand-start service or restart production workloads. Read [internals](../../internals/docs/internals-complete.md), [services](../../services/docs/services-complete.md), [WMI/CIM](../../remote-management/docs/remote-management.md) and [accounts](../../accounts/docs/accounts-complete.md) before using mutating commands. Those role chapters own service identity, privileges, dependencies, recovery and rollback.

### 3.2 Task Scheduler, events and access

```powershell
Get-ScheduledTask -TaskPath '\' | Select-Object TaskName,TaskPath,State
Get-WinEvent -ListLog System | Select-Object LogName,IsEnabled,RecordCount,LogMode
Get-WinEvent -FilterHashtable @{LogName='System';StartTime=(Get-Date).AddHours(-1)} -MaxEvents 5 |
    Select-Object TimeCreated,ProviderName,Id,RecordId
Get-Acl -LiteralPath $env:TEMP | Select-Object Owner,AccessToString
```

Use the actual task path with one leading/trailing backslash; root task path is a single backslash. `Get-ScheduledTaskInfo -TaskName ... -TaskPath ...` reads runtime state such as LastRunTime and LastTaskResult, not the complete definition. `Export-ScheduledTask` emits XML; register only reviewed XML with approved principal. For precise event query, use FilterHashtable (channel/provider/id/time fields) or FilterXPath; -MaxEvents bounds results, -Oldest changes ordering when appropriate, -Path reads approved EVTX/ETL rather than live channel (ETL may require -Oldest). Use ToXml for field-level interpretation. Log retention and enabled state influence results. Get-Acl reads security descriptor metadata; it does not compute every effective access decision for a user. Read [scheduled task reference](../../scheduled-tasks/docs/task-scheduler-reference.md), [log lifecycle](../../logging/docs/log-lifecycle.md) and [accounts](../../accounts/docs/accounts-complete.md).

### 3.3 Storage, SMB and feature state

```powershell
Get-Disk | Select-Object Number,FriendlyName,PartitionStyle,Size,OperationalStatus
Get-Partition | Select-Object DiskNumber,PartitionNumber,DriveLetter,Size
Get-Volume | Select-Object DriveLetter,FileSystem,Size,SizeRemaining,HealthStatus
Get-SmbConnection | Select-Object ServerName,ShareName,Dialect,NumOpens
```

Disk number is not permanently stable identity; match UniqueId and actual topology before any disk modification. A partition is disk address range, volume is logical storage/filesystem. A share has server-side configuration and permissions; a connection reports client-side SMB association. Empty connection result can be normal. See [storage](../../storage/docs/storage-complete.md) for partition/volume operations, shares and ACLs. Read [Chapter 01](../../basics/docs/windows-packaging-servicing.md) for DISM capabilities, packages, servicing and [ServerManager](../../basics/docs/01-server-basics.md) for roles/features before installing or removing anything.

## 4. Network and identity command families

| Module / role | Observe | Configure only in authorized lab |
|---|---|---|
| NetTCPIP | Get-NetIPConfiguration, Get-NetIPAddress, Get-NetIPInterface, Get-NetRoute, Get-NetNeighbor, Get-NetTCPConnection, Get-NetUDPEndpoint, Test-NetConnection | New/Set/Remove-NetIPAddress, New/Set/Remove-NetRoute, Set-NetIPInterface |
| NetAdapter | Get-NetAdapter, Get-NetAdapterStatistics, Get-NetAdapterAdvancedProperty | Enable/Disable/Restart-NetAdapter, Set-NetAdapterAdvancedProperty |
| DnsClient | Resolve-DnsName, Get-DnsClient, Get-DnsClientServerAddress, Get-DnsClientCache | Set-DnsClient, Set-DnsClientServerAddress, Clear-DnsClientCache, Register-DnsClient |
| DnsServer | Get-DnsServerZone, Get-DnsServerResourceRecord, Get-DnsServerForwarder, Get-DnsServerDiagnostics | Add-DnsServerPrimaryZone, Add-DnsServerResourceRecordA, Set-DnsServerResourceRecord, Remove-DnsServerResourceRecord |
| DhcpServer | Get-DhcpServerv4Scope, Get-DhcpServerv4Lease, Get-DhcpServerv4OptionValue, Get-DhcpServerAuditLog | Add-DhcpServerv4Scope, Set-DhcpServerv4OptionValue, Add-DhcpServerv4Reservation, Backup-DhcpServer, Add-DhcpServerInDC |
| NetSecurity | Get-NetFirewallProfile, Get-NetFirewallRule, Get-NetFirewallPortFilter, Get-NetFirewallAddressFilter, Get-NetIPsecRule | New/Set/Enable/Disable/Remove-NetFirewallRule, Set-NetFirewallProfile |
| ActiveDirectory | Get-ADDomain, Get-ADForest, Get-ADDomainController, Get-ADUser, Get-ADComputer, Get-ADGroup, Get-ADGroupMember, Get-ADObject, Search-ADAccount, Get-ADReplicationPartnerMetadata | New/Set/Enable/Disable/Remove-ADUser, New-ADGroup, Add/Remove-ADGroupMember, New-ADOrganizationalUnit, Move-ADObject, Set-ADAccountPassword, Unlock-ADAccount |
| GroupPolicy | Get-GPO, Get-GPOReport, Get-GPInheritance, Get-GPPermission, Get-GPResultantSetOfPolicy | New-GPO, New-GPLink, Set-GPLink, Set-GPRegistryValue, Backup-GPO, Restore-GPO, Invoke-GPUpdate |
| ADDSDeployment | Test-ADDSForestInstallation, Test-ADDSDomainControllerInstallation | Install-ADDSForest, Install-ADDSDomainController, Uninstall-ADDSDomainController |
| PKI/ADCSAdministration | Get-ChildItem Cert:\LocalMachine\My, Get-CATemplate, Get-CACrlDistributionPoint | Get-Certificate (enrollment), Import-Certificate, Export-Certificate, approved private-key operations, role cmdlets |
| ADFS | Get-AdfsProperties, Get-AdfsRelyingPartyTrust, Get-AdfsCertificate, Get-AdfsEndpoint, Get-AdfsGlobalAuthenticationPolicy | Install-AdfsFarm, Add-AdfsRelyingPartyTrust, Set-AdfsRelyingPartyTrust, Set-AdfsProperties |
| Remoting | Test-WSMan, Get-PSSession, Get-PSSessionConfiguration, Get-CimSession | New/Enter/Exit/Remove-PSSession, Invoke-Command, Connect/Disconnect-PSSession, New-CimSession, Register-PSSessionConfiguration (approved) |

```powershell
Get-NetIPConfiguration
Get-NetTCPConnection -State Listen | Select LocalAddress,LocalPort,OwningProcess
Resolve-DnsName fs01.lab.example  # lab after DNS setup
Test-NetConnection fs01.lab.example -Port 445
Get-NetFirewallRule -PolicyStore ActiveStore | Group-Object Enabled
# Only on AD management host:
# Get-ADUser priya -Properties Department,Enabled,PasswordLastSet
# Get-ADDomainController -Filter *
# Get-GPO -All | Select DisplayName,Id,GpoStatus
```

Learn the right account and server before running cmdlets: a DC, CA, AD FS node, DHCP server and local CL01 have different authorities. See [networking](../../networking/docs/networking.md), [AD DS](../../active-directory/docs/active-directory-complete.md), [authentication](../../authentication/docs/authentication-complete.md), [AD CS](../../certificates/docs/certificates-complete.md), [AD FS](../../ad-fs/docs/ad-fs-complete.md). Native tools klist, nltest, repadmin, dcdiag, setspn, certutil and wevtutil are executable commands, not PowerShell cmdlets; check exit and parse carefully.

### 4.1 Network tools: choose the correct object

```powershell
Get-NetAdapter | Select-Object Name,InterfaceIndex,Status,LinkSpeed
Get-NetIPConfiguration
Get-NetIPAddress -AddressFamily IPv4 | Select-Object InterfaceIndex,IPAddress,PrefixLength
Get-NetRoute -AddressFamily IPv4 | Select-Object DestinationPrefix,NextHop,InterfaceIndex,RouteMetric
Get-NetTCPConnection -State Listen | Select-Object LocalAddress,LocalPort,OwningProcess
Get-NetUDPEndpoint | Select-Object LocalAddress,LocalPort,OwningProcess
Get-DnsClientServerAddress -AddressFamily IPv4
```

| Option or field | Question |
|---|---|
| `-InterfaceIndex` / `-InterfaceAlias` | Which interface, when applicable to cmdlet? |
| `-AddressFamily IPv4/IPv6` | Which address family? |
| `DestinationPrefix`, `NextHop`, `RouteMetric` | Candidate route attributes; interface metric also matters |
| `-State Listen/Established` | TCP state, not a UDP connection state |
| `-LocalPort` / `-RemotePort` / `-OwningProcess` | Filter TCP endpoints by connection attributes |
| `Test-NetConnection -ComputerName ... -Port ...` | Test specific TCP destination with diagnostic properties |
| `Resolve-DnsName -Name ... -Type A/AAAA/SRV` | DNS query/control type; `-Server` chooses a resolver where appropriate |

Correlate interface index with adapter/address/route, then connection local/remote endpoint with PID and process lifetime. Port in Listen state doesn't prove network reachability, firewall allowance or successful application authentication. Get-NetTCPConnection is not packet capture, Get-NetFirewallRule ActiveStore is an effective policy view not proof of a packet match, and a DNS answer may come from cache. For reading, verifying and changing network configuration, see [Chapter 09 Networking](../../networking/docs/networking.md), [netsh](../../tools/docs/netsh.md) and [network diagnostics](../../tools/docs/network-diagnostics.md). Do not change routes, interface or firewall rules while using them for your only management connection.

### 4.2 Directory services, permissions and PKI

Role-dependent modules are not guaranteed on a client. Use Get-Module -ListAvailable ActiveDirectory,GroupPolicy,ADFS,DnsServer,DhcpServer to check prerequisites, then consult actual parameter sets. On an approved lab AD management station only, examples (not local SAM commands):

```powershell
# Get-ADDomain
# Get-ADUser -Identity priya -Properties Enabled,LastLogonDate
# Get-ADUser -Filter "Enabled -eq 'True'" -SearchBase 'OU=Lab,DC=lab,DC=example' -ResultSetSize 20
# Get-ADGroupMember -Identity GG_LabUsers
# Get-GPInheritance -Target 'OU=Lab,DC=lab,DC=example'
# Get-AdfsRelyingPartyTrust | Select-Object Name,Identifier,Enabled
```

AD cmdlets use identity, server, search base, filter or LDAP filter and requested properties; read filter syntax rather than treating WQL, LDAP and PowerShell expressions as interchangeable. Group membership results are directory relationships, not proof of a currently issued access token. ADFS relying-party trust and a certificate store are separate configurations. See [AD DS and GPO](../../active-directory/docs/active-directory-complete.md), [authentication](../../authentication/docs/authentication-complete.md), [AD CS](../../certificates/docs/certificates-complete.md) and [AD FS](../../ad-fs/docs/ad-fs-complete.md). Learn their action cmdlets, event providers and rollback in those chapters after configuring the authorized lab.

## 5. Other roles, security and automation

| Area | Inspect | Change in separate approved lab |
|---|---|---|
| IIS WebAdministration | Get-Website, Get-WebAppPoolState, Get-WebBinding, Get-WebConfigurationProperty | New-Website, New-WebAppPool, New-WebBinding, Set-WebConfigurationProperty, Start/Stop-WebAppPool |
| Hyper-V | Get-VM, Get-VMHost, Get-VMSwitch, Get-VMNetworkAdapter, Get-VHD, Get-VMSnapshot | New-VM, New-VMSwitch, Set-VM, Start/Stop-VM, Checkpoint-VM, Remove-VMSnapshot |
| FailoverClusters | Get-Cluster, Get-ClusterNode, Get-ClusterGroup, Get-ClusterResource, Get-ClusterQuorum | Test-Cluster (some tests disruptive), New-Cluster, Move-ClusterGroup, Set-ClusterQuorum (approved) |
| PrintManagement | Get-Printer, Get-PrinterPort, Get-PrinterDriver, Get-PrintJob | Add-Printer, Add-PrinterPort, Set-Printer, Remove-Printer |
| Defender | Get-MpComputerStatus, Get-MpPreference, Get-MpThreatDetection | Start-MpScan, Update-MpSignature (approved); never weaken controls to troubleshoot |
| BitLocker | Get-BitLockerVolume | Enable-BitLocker, Resume-BitLocker, Add-BitLockerKeyProtector (key custody/change plan required) |
| Backup | Get-WBPolicy, Get-WBBackupSet, Get-WBJob (role installed) | Start-WBBackup, role-supported recovery operations |
| Jobs | Get-Job, Receive-Job, Wait-Job | Start-Job, Stop-Job, Remove-Job |
| Web client | Invoke-WebRequest, Invoke-RestMethod | HTTP method with approved on-premises API and explicit authorization |
| Package management | Get-Package, Get-PackageProvider, Get-InstalledModule | Install-Package, Install-Module, Uninstall-Module only from approved sources |
| Configuration as code | Get-DscConfiguration, Get-DscLocalConfigurationManager (Windows PowerShell DSC if present) | supported DSC configuration deployment after design and test |

Desired State Configuration (DSC) has version-specific engines and resources: Windows PowerShell 5.1 LCM/MOF mechanisms differ from newer DSC versions. Do not mix syntax; check local modules and supported docs before designing. JEA is endpoint delegation, not an all-purpose unrestricted admin shell. For scheduled automation use [Task Scheduler](../../scheduled-tasks/docs/task-scheduler-reference.md), for roles see [role operations](../../server-roles/docs/roles-operations.md).

### 5.1 Local HTTP, automation and role commands

On-premises HTTP clients can query an approved service endpoint. An HTTP request is not guaranteed read-only because a GET endpoint can have side effects in a misdesigned application; obtain endpoint contract first. `Invoke-WebRequest` returns response metadata/content; `Invoke-RestMethod` parses compatible response content into objects. Key options include Uri, Method, Headers, ContentType, Body, TimeoutSec and authentication parameters (edition-specific). Do not disable certificate checks, expose bearer tokens in history or send credentials to an unverified destination.

```powershell
Get-Command Invoke-WebRequest,Invoke-RestMethod -Syntax
Get-Help Invoke-RestMethod -Full
# Approved local lab endpoint only; replace with its real documented URI.
# Invoke-RestMethod -Uri 'https://app.lab.example/health' -Method Get -TimeoutSec 10
```

For IIS, virtualization, failover clustering, print, Defender and recovery, inspect available modules before executing role cmdlets. [Server roles](../../server-roles/docs/roles-operations.md), [IIS](../../server-roles/docs/iis-implementation.md), [Hyper-V](../../server-roles/docs/hyper-v.md), [clustering](../../server-roles/docs/failover-clustering.md), [security](../../security/docs/security-complete.md) and [recovery](../../recovery/docs/recovery-complete.md) own the implementation steps. Avoid making equivalent changes through multiple management surfaces at once. A role cmdlet often calls a service/API and requires its own delegated rights, even within an elevated shell.

## 6. Native utilities that PowerShell calls

Start with the detailed [netsh network shell lesson](../../tools/docs/netsh.md), which demonstrates native command grammar, configuration, exit codes and the structured PowerShell equivalents. Other native utilities are queued in the [depth review](../../overview/docs/windows-depth-review.md).

| Task | Executable | PowerShell equivalent or complement |
|---|---|---|
| Identity / policy | whoami, gpresult, auditpol, secedit | Get-Acl, Get-GPOReport, Get-ADUser |
| Connectivity | ping, tracert, pathping, ipconfig, route, arp, netstat, nslookup, netsh | Test-NetConnection, Get-NetRoute, Resolve-DnsName |
| System / processes | systeminfo, tasklist, driverquery, msinfo32, perfmon, resmon | Get-ComputerInfo, Get-Process, Get-Counter |
| Filesystem | icacls, fsutil, robocopy, diskpart, chkdsk | Get-Acl, Storage, Copy-Item |
| Event logs | wevtutil, eventcreate, wecutil | Get-WinEvent, event provider APIs |
| Services / tasks | sc.exe, schtasks.exe | Get-Service, ScheduledTasks |
| Directory / certificates | nltest, dcdiag, repadmin, netdom, setspn, certutil, certreq, klist | AD/PKI cmdlets |
| Repair / updates | dism, sfc, wbadmin, manage-bde | DISM module, backup, BitLocker |

Use exe suffix where aliases collide (sc is Set-Content in Windows PowerShell). robocopy uses 0–7 for successful/no-failure conditions and 8+ for failures, unlike simple zero-only rules; interpret documented status. Diskpart, chkdsk repair, netdom reset, certutil configuration, wevtutil clear and sfc repair are not harmless inspection commands. See official [Windows command reference](https://learn.microsoft.com/windows-server/administration/windows-commands/windows-commands).

### 6.1 Native executable contract

```powershell
$path = (Get-Command whoami.exe -CommandType Application -ErrorAction Stop).Source
$text = & $path /user
$code = $LASTEXITCODE
[pscustomobject]@{ExitCode=$code;LineCount=@($text).Count}
```

The returned output is typically strings, unlike a cmdlet returning rich .NET records. Capture exit status before another native command. Standard error and PowerShell error stream handling differ by edition. If the utility has CSV or XML output, use documented format and parse it with correct culture/schema; never split fixed-width English output as a universal Windows contract. Avoid feeding untrusted text to commands that evaluate code; choose fixed command paths and parameters.

```powershell
& "$env:SystemRoot\System32\cmd.exe" /d /c 'exit 7'
$code = $LASTEXITCODE
if ($code -eq 7) { 'Known synthetic code' }
```

This does not imply exit 7 always means success. Robocopy uses documented bit flags, while other tools return other conventions. Windows built-in tools such as `sc.exe`, `schtasks.exe` and `netsh.exe` have their own command grammar; teach their options and state effects in the related numbered lesson, not as interchangeable aliases. [02 Internals](../../internals/docs/internals-complete.md), [05 Services](../../services/docs/services-complete.md), [06 Tasks](../../scheduled-tasks/docs/task-scheduler-reference.md) and [16 Tools](../../tools/docs/system-and-performance.md).

## 7. Build a repeatable administration pipeline

**Read, decide, act and verify.**

```mermaid
flowchart TD
    A["Discover command and installed version"] --> B["Inventory target state"]
    B --> C{"Change needed and approved?"}
    C -->|No| D["Report current state"]
    C -->|Yes| E["Validate target and preconditions"]
    E --> F["Execute bounded change"]
    F --> G{"Independent verification passes?"}
    G -->|Yes| H["Record result"]
    G -->|No| I["Capture error and use approved rollback"]
```

Read → validate → select exact target → preview/remediate only approved drift → verify actual state and evidence → log result → return status. Start with small data, request least privilege, preserve old state, design repeated executions to be safe.

```powershell
$services = 'EventLog','Schedule','W32Time'
$report = foreach ($name in $services) {
    try {
        $svc = Get-Service -Name $name -ErrorAction Stop
        [pscustomobject]@{Computer=$env:COMPUTERNAME;Utc=[datetime]::UtcNow.ToString('o');Name=$name;State=[string]$svc.Status;ReadStatus='OK'}
    } catch {
        [pscustomobject]@{Computer=$env:COMPUTERNAME;Utc=[datetime]::UtcNow.ToString('o');Name=$name;State=$null;ReadStatus='Unavailable'}
    }
}
$report | Format-Table
```

Read-only. A stopped service may be expected; do not automatically restart based on this report. Use explicit desired state per approved role, validate service conditions and dependencies, schedule separately and alert on stale output. Test with known running, valid stopped and nonexistent names. Use [log lifecycle](../../logging/docs/log-lifecycle.md) for a complete capacity/archive workflow.

### Lab: validate known records and a missing input before automation

Use three synthetic host rows instead of contacting a server. Define the expected identities separately; missing target and unavailable result are not the same condition. Reject duplicates. Convert only valid integers. This provides the downstream schema contract used by a scheduler or log collector.

```powershell
$expected = @('CL01','DC01','FS01')
$inputData = @(
    [pscustomobject]@{Host='CL01';Count='0'}
    [pscustomobject]@{Host='DC01';Count='12'}
    [pscustomobject]@{Host='FS01';Count='Unavailable'}
)
$report = foreach ($hostName in $expected) {
    $match = @($inputData | Where-Object Host -eq $hostName)
    if ($match.Count -ne 1) {
        [pscustomobject]@{Host=$hostName;Count=$null;Status='MissingOrDuplicate'}
        continue
    }
    $parsed = 0
    if ([int]::TryParse($match[0].Count,[ref]$parsed) -and $parsed -ge 0) {
        [pscustomobject]@{Host=$hostName;Count=$parsed;Status='Known'}
    } else {
        [pscustomobject]@{Host=$hostName;Count=$null;Status='Unknown'}
    }
}
$report | Format-Table
if ($report.Count -ne $expected.Count -or
    $report[0].Count -ne 0 -or $null -ne $report[2].Count) {
    throw 'Unexpected report'
}
```

Expected CL01 known zero, DC01 known 12, FS01 unknown null. Remove a row from the synthetic input and repeat; next add a duplicate CL01 record and repeat. Record exact outcomes. Do not publish report on failed validation unless the contract explicitly permits and identifies partial data. Use [the main report lab](powershell-complete.md#part-7-automation) for a separate process, [Chapter 06](../../scheduled-tasks/docs/task-scheduler-reference.md) for the recurring task, and [03.03 DSC](dsc.md) for desired-state automation instead of manually repeating configuration commands.

References: [PowerShell modules](https://learn.microsoft.com/powershell/module/), [Windows Server PowerShell](https://learn.microsoft.com/powershell/windows/get-started), [PowerShell core about topics](https://learn.microsoft.com/powershell/module/microsoft.powershell.core/about/).

Additional references: [Get-Command](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.core/get-command) · [Get-ChildItem](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.management/get-childitem) · [Get-Member](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.utility/get-member) · [Where-Object](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.core/where-object) · [ForEach-Object](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.core/foreach-object) · [Compare-Object](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.utility/compare-object) · [about character encoding](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.core/about/about_character_encoding).
