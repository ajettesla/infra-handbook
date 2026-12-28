# PowerShell from First Command to Reliable Windows Report

**Chapter 03 — PowerShell**

[← 02 Windows internals](../../internals/docs/internals-complete.md) · [Course map](../../overview/docs/overview-complete.md#reading-order) · [04 Accounts and permissions →](../../accounts/docs/accounts-complete.md)

**Further study:** [Language and engine architecture](language-and-engine.md) · [Command reference and automation](command-reference.md) · [Terminal administration for Linux users](terminal-administration.md) · [Desired State Configuration (DSC)](dsc.md) · [Just Enough Administration (JEA)](jea.md) · [Runspaces and concurrency](runspaces.md). See the course map for prerequisites; complete the main path first if these labs require later chapters.

> **Status:** expanded writing pass; live Windows validation pending · **Applies to:** Windows Server 2022 and Windows 11

**PowerShell** is a way to give the computer instructions. You can type one command, inspect the answer and save several instructions in a **script** [a text file of commands]. This book builds a report that can say "I couldn't check" without turning that answer into zero.

Start with one Windows 11 or Windows Server 2022 computer. Use a normal account. The first parts need no administrator access, extra software or server role. Some later examples use a downloaded copy of this handbook. Part 8 needs another machine. Server roles in Part 10 are optional.

## Full PowerShell learning path

- This book: beginner-to-report exercises. Continue in the [numbered reading guide](../../03-powershell/README.md).
- [Language, engine and architecture](language-and-engine.md): parsing, runtime, pipeline, type system, scope, functions, modules, errors, parallelism, security and script development.
- [Command reference and Windows automation cookbook](command-reference.md): inventory locally discoverable commands, learn the principal command options and use task-oriented examples.
- [03.02.1 Terminal administration](terminal-administration.md): learn routine Windows CLI operations, including Linux equivalents for permissions, processes, services, storage, network configuration, packet capture, log following and packages, before using specialized tools.
- [03.03 DSC](dsc.md), [03.04 JEA](jea.md), [03.05 runspaces](runspaces.md): separate implementation projects after the relevant account, service and remoting prerequisites.
- [Task Scheduler](../../scheduled-tasks/docs/task-scheduler-reference.md) and [log lifecycle](../../logging/docs/log-lifecycle.md): reliable recurring operations.

No static list can contain every cmdlet from every Windows build, optional role and third-party module. The command inventory exercise produces the actual complete locally discoverable catalog with module and syntax; do not install unrelated modules simply to match a list. Windows PowerShell 5.1 is the base lab engine; version-specific PowerShell 7 features are clearly marked.

## Contents

| Part | Question | Practice |
|---|---|---|
| [1 · First command](#part-1-first-command) | Who reads what I type? | Find the program and ask for help |
| [2 · Objects](#part-2-objects) | What comes back from a command? | Filter and sort without losing numbers |
| [3 · Decisions](#part-3-decisions) | Can the script distinguish zero from unknown? | Build a small report in memory |
| [4 · Paths and files](#part-4-paths-and-files) | What survives a trip through a file? | Compare CSV and JSON, inspect Windows settings |
| [5 · Reusable commands](#part-5-reusable-commands) | How do I handle bad inputs and failed reads? | Write a function, test it and load a module |
| [6 · Windows records](#part-6-windows-records) | Which computer recorded the action? | Read a local event, then extract named fields |
| [7 · Automation](#part-7-automation) | Will this work without my open window? | Run a separate process and validate its output |
| [8 · Remote work](#part-8-remote-work) | Where does the command run? | Compare a remote shell, background job and management query |
| [9 · Trust and logging](#part-9-trust-and-logging) | Which commands ran and who can inspect them? | Test code and compare recording settings |
| [10 · Investigation](#part-10-investigation) | Why is evidence missing? | Solve the opening case and check three server roles |

**First reading.** Work through each part in order. Use one window within each exercise. Paste only the command block. A block marked as output shows what to look for. Its sample values can differ from yours.

**Already operating a system?** Jump to [a failed read](#52-return-one-row-even-when-a-read-fails), [execution context](#71-compare-execution-contexts), [PowerShell events](#92-find-the-right-powershell-log) or [a symptom](#102-locate-the-first-missing-result). Use the administration guides linked there for live changes.

---

## Part 1 · First command

### 1.1 Ask one question

Open Start, search for **Windows PowerShell**, and open it normally. On Server Core, enter `powershell.exe -NoProfile` at a command prompt. Wait for the prompt [a line showing the window is ready].

```powershell
Get-Date
```

Expect your computer's current date and time. Press the up arrow and Enter to run the command again. Did the seconds move? If your display hides seconds, try this version.

```powershell
Get-Date -Format 'HH:mm:ss'
```

Example output

```text
09:03:41
```

`Get-Date` is a **cmdlet** [a PowerShell command]. The verb describes the action. The noun names its subject. `-Format` is a **parameter** [named input]. The quoted value chooses a 24-hour clock. The command reads the clock. It makes no change.

If you see "not recognized," check which program received the instruction.

### 1.2 Identify the shell

A **terminal** provides a window. A **shell** reads commands in that window. An **engine** runs the language. Two tabs in Windows Terminal can use different engines.

| Program | What it runs | How to recognize it |
|---|---|---|
| `cmd.exe` | Command Prompt and batch files | `echo %COMPUTERNAME%` expands the machine name |
| `powershell.exe` | Windows PowerShell 5.1 on the lab systems | Edition usually says `Desktop` |
| `pwsh.exe` | Separately installed PowerShell 7 | Edition says `Core` |

```powershell
$PSVersionTable.PSVersion
$PSVersionTable.PSEdition
$PSHOME
$Host.Name
[Environment]::Is64BitProcess
$env:COMPUTERNAME
```

The dollar sign begins a **variable** [a name that holds a value]. PowerShell supplies these values. A dot selects one detail. `$PSHOME` identifies the installation folder. The bracketed check asks whether the current process is 64-bit. Use a 64-bit window for Windows administration.

Windows PowerShell 5.1 uses .NET Framework. PowerShell 7 uses modern .NET [software that supplies types and functions]. They can coexist with different startup files, modules and logs. Try `pwsh.exe -NoProfile` only if installed. Use `exit` to return from that nested shell.

### 1.3 Find a command before copying one

A **module** [package of related commands] can be installed without being loaded in the current window. An **alias** is another name for a command. A **profile** is a startup script that may create shortcuts or functions.

```powershell
Get-Command -Name Get-Date -All
Get-Command -Verb Get -Noun '*Event*'
Get-Help Get-Date -Examples
Get-Help Get-Date -Parameter Format
Get-Module
Get-Module -ListAvailable -Name Microsoft.PowerShell.Management
$PROFILE
$env:PSModulePath -split ';'
```

Compare **CommandType** and **Source**. `-All` reveals competing definitions. The asterisk matches any sequence of characters. `-split` separates the Windows module search path into folders. `$PROFILE` can point to a file that does not yet exist.

If local help is incomplete, consult the matching version on Microsoft Learn. If a server command is missing, check the installed management tools and supported engine. Compare a normal window with `powershell.exe -NoProfile` before editing a profile.

[Engine differences](https://learn.microsoft.com/en-us/powershell/scripting/whats-new/differences-from-windows-powershell) · [How names resolve](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.core/about/about_command_precedence?view=powershell-5.1)

### 1.4 Read the grammar of a command

A command name is not the whole instruction. The engine finds its definition, determines the valid parameter set, checks the arguments, converts types if required, and invokes the command. A parameter set is one allowed combination; not every combination of switches is legal.

```powershell
Get-Command Get-Process -Syntax
Get-Help Get-Process -Full
Get-Help Get-Process -Parameter Id
Get-Help Get-Process -Examples
Get-Process -Id $PID
Get-Process -Name powershell -ErrorAction SilentlyContinue
```

The last name is appropriate to Windows PowerShell; PowerShell 7 uses pwsh. Use the PID example to identify your own shell. A command can have positional parameters, but in shared scripts prefer explicit names. In syntax help square brackets usually mean optional elements, uppercase type names tell you the expected type, and [] after a type means an array. A switch such as `-NoProfile` is usually true when present, false when omitted. `-Switch:$false` passes a false value to switches that accept it; a native utility has its own rules.

| Input form | Example | Meaning |
|---|---|---|
| Named | `Get-Process -Id $PID` | Bind the value to Id |
| Positional | `Get-Process powershell` | Bind by position when allowed |
| Array value | `Get-Service -Name EventLog,W32Time` | Multiple names in one parameter |
| Common parameter | `Get-Item -LiteralPath $PSHOME -ErrorAction Stop` | How this advanced command responds to errors |
| Splatting | `Get-Item @options` | Pass previously constructed hashtable of named parameters |
| Pipeline | `$PID \| Get-Process` | Only valid when the applicable command accepts that input; inspect help before assuming |

The pipeline example illustrates a question to investigate, not a guaranteed binding. Use explicit `Get-Process -Id $PID` when you need that exact behavior. Try finding commands for `Get-Process` and `Get-ChildItem` with [detailed command discovery](language-and-engine.md#21-discovery-as-an-inventory-not-a-guess) and [command options](command-reference.md#11-discovery-help-and-command-metadata).

### 1.5 Start an engine, not just a terminal

```mermaid
flowchart TD
    T["Terminal / management UI / Task Scheduler"] --> P["PowerShell executable and process"]
    P --> R["Runspace with session state"]
    R --> A["Parse input into command and arguments"]
    A --> B["Discover command and bind inputs"]
    B --> C["Invoke code, provider, API or executable"]
    C --> O["Return success objects and other streams"]
    O --> V["Host formats objects for display"]
```

`powershell.exe -NoProfile` opens a Windows PowerShell engine without ordinary profile scripts. `-NonInteractive` disallows interactive prompts; `-File` runs a reviewed .ps1 file with arguments; `-Command` accepts command text and is subject to the caller's quoting rules. Use `-File` for saved automation with full paths, not concatenated command text. `-NoExit` keeps the engine open after startup commands and is not suitable for a task intended to terminate. `-Version` is not a general way to install or choose any desired release; use the correct installed executable. Read `powershell.exe -?` and `pwsh -?` separately. Do not add execution-policy bypass switches to make unreviewed code work.

```powershell
Get-Command powershell.exe -CommandType Application
Get-Command pwsh.exe -CommandType Application -ErrorAction SilentlyContinue
Get-Command Get-ChildItem -All | Select-Object Name,CommandType,Source
(Get-Process -Id $PID).Path
```

A terminal tab can change the shell process without changing the OS. A shell process and a Windows service are distinct; use [Chapter 02](../../internals/docs/internals-complete.md) to understand the OS underneath this execution flow. If the examples fail because commands were altered by a profile, compare a fresh no-profile shell before changing anything.

---

## Part 2 · Objects

**An object pipeline is not a text pipe.**

```mermaid
flowchart LR
    A["Get-Process"] --> B["Process objects"]
    B --> C["Filter by property"]
    C --> D["Sort and select properties"]
    D --> E["CSV or JSON"]
    D --> F["Format for terminal display"]
```

### 2.1 Keep the original answer

The formatted clock looked like text. The first `Get-Date` returned a **date object** [a value with named details and operations]. A **property** is one detail. A **method** is an operation the value supports.

```powershell
$when = Get-Date
$when.Year
$when.AddDays(1)
$when.GetType().Name
(Get-Date -Format 'HH:mm:ss').GetType().Name
```

Expect a year, tomorrow's date, `DateTime` and `String`. A string is text. `AddDays` returns another date and leaves `$when` unchanged. Keep the original date for calculations. Choose a display format at the end.

The **pipeline** [the `\|` symbol between commands] passes results to the next command. Ask what properties a date carries.

```powershell
$when | Get-Member -MemberType Property
$when | Select-Object Year, Month, Day
```

Look for `Year` in the first list and one row with three columns in the second. The screen shows only a selection of what a command returned.

### 2.2 Read, filter, sort and select

A **process** is a running copy of a program. The following example takes one reading of process names, numbers and memory use. A process can end while you work.

```powershell
$sample = @(Get-Process | Select-Object ProcessName, Id, WorkingSet64)
$sample.Count
$sample[0] | Get-Member
$largest = @($sample |
    Where-Object { $_.WorkingSet64 -gt 0 } |
    Sort-Object WorkingSet64 -Descending |
    Select-Object -First 5 ProcessName, Id, WorkingSet64)
$largest
```

| Expression | Meaning |
|---|---|
| `@(...)` | Keep a list even if the command returns one or zero rows |
| `[0]` | Read the first item. Counting positions begins at zero |
| `$_` | The item currently being tested |
| `-gt 0` | Greater than zero |
| `WorkingSet64` | Bytes in physical memory attributed to this process, including shared pages |
| `-Descending` | Put larger numbers first |

Expect at most five rows. Compare two neighboring memory values. Shared pages can count toward several processes. Adding the column can overstate the machine's physical memory.

### 2.3 Calculate a column and keep it numeric

A mebibyte (MiB) contains 1,048,576 bytes. PowerShell's `1MB` means this quantity. The calculated column below divides by that number and rounds to one decimal place.

```powershell
$display = $largest | Select-Object ProcessName, Id,
    @{Name='MiB'; Expression={ [math]::Round($_.WorkingSet64 / 1MB, 1) }}
$display | Format-Table -AutoSize
$sample | Group-Object ProcessName | Sort-Object Count -Descending |
    Select-Object -First 3 Count, Name
```

Several copies of a program can share a name and have different IDs. `Group-Object` counts those copies in the original reading. `Format-Table` produces instructions for display. Keep `$display` for the file export. Exporting formatting instructions loses the intended columns.

### 2.4 Predict a sorting mistake

```powershell
'2','10','9' | Sort-Object
2,10,9 | Sort-Object
```

Expect `10, 2, 9` as text and `2, 9, 10` as numbers. A text column imported from a file can silently put the wrong computer at the top of a report.

[Objects](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.core/about/about_objects?view=powershell-5.1) · [Pipelines](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.core/about/about_pipelines?view=powershell-5.1)

### 2.5 Track a record at every step

Build a predictable data set rather than depending on whatever processes happen to be running:

```powershell
$inputRows = @(
    [pscustomobject]@{Host='CL01'; Count=4; Status='OK'}
    [pscustomobject]@{Host='DC01'; Count=12; Status='OK'}
    [pscustomobject]@{Host='FS01'; Count=$null; Status='Unknown'}
    [pscustomobject]@{Host='CA01'; Count=0; Status='OK'}
)
$known = @($inputRows | Where-Object { $_.Status -eq 'OK' })
$ordered = @($known | Sort-Object Count -Descending)
$selected = @($ordered | Select-Object -First 2 Host,Count)
$inputRows.Count; $known.Count; $ordered.Count; $selected.Count
$selected
$known | Measure-Object -Property Count -Sum -Average -Minimum -Maximum
```

Expected counts: 4, 3, 3, 2. Selected hosts: DC01 then CL01. For known rows, sum 16 and average 16/3. CA01 is a valid zero, FS01 is unknown. Do not turn FS01 into a zero just to compute a number. Explain which source a measure came from and why the denominator is three.

```mermaid
flowchart LR
    A["4 input records"] --> B["Where-Object: 3 known"]
    B --> C["Sort-Object: 3 ordered"]
    C --> D["Select-Object: 2 records"]
    B --> E["Measure-Object: 3 known values"]
    A --> F["Preserve original 4, including Unknown"]
```

### 2.6 The basic ways to work with objects

| Command | Expected transformation |
|---|---|
| Get-Member | Describe object members, not a list of every value |
| Where-Object | Keep input items matching a condition |
| ForEach-Object | Run an operation per input item; output may have different shape/count |
| Sort-Object | Order items by properties or expressions |
| Select-Object | Project selected properties or select part of the input |
| Group-Object | Group items by a key and count members |
| Measure-Object | Compute a summary from input or properties |
| Compare-Object | Compare two sets of input values or chosen properties |
| Tee-Object | Retain a copy in a variable or file and pass data onward |

For an individual command, ask: What type enters it? Which parameters accept pipeline input? Does it stream results or need the whole input? What type comes out? What happens for zero, one and many inputs?

```powershell
$known | Get-Member
$known | ForEach-Object { $_.Host.ToLowerInvariant() }
$known | Group-Object Status
$known | Tee-Object -Variable savedRows | Select-Object Host
$savedRows | Select-Object Host,Count
Compare-Object -ReferenceObject @('CL01','DC01') -DifferenceObject @('CL01','FS01')
```

The last command reports DC01 only in reference (<=) and FS01 only in difference (=>). It does not tell you why the list changed. Study the [parameter-level pipeline guide](command-reference.md#21-object-discovery-and-transformation) before moving from these simple examples to large log collections.

---

## Part 3 · Decisions

### 3.1 Keep a list and look up a value

Mina wants to report free disk space. She knows how much space remains on two drives. The third reading failed.

```powershell
$computer = 'CL01'
'Report for $computer'
"Report for $computer"
$names = @('Data','Logs','Archive')
$free = @{Data=9; Logs=10; Archive=$null}
$names[1]
$free['Logs']
$free.ContainsKey('Archive')
$free.ContainsKey('Other')
```

Single quotes keep the literal text. Double quotes expand the variable into `CL01`. An **array** [ordered list] gives `Logs` at position 1. A **hashtable** [values looked up by name] returns 10 for Logs. `$null` represents a missing value. Archive exists with no reading. Other has no key. The last two results are `True` and `False`.

### 3.2 Turn three readings into a report

A **function** [named set of instructions] lets you repeat the same decision. Each input after `param` has a type. `[int]` asks for a whole number. `foreach` runs once per item. `[pscustomobject]` gives each output row named properties.

```powershell
function Measure-LabSpace {
    param([hashtable]$Free, [int]$Limit = 10)
    foreach ($name in @($Free.Keys | Sort-Object)) {
        $value = $Free[$name]
        if ($null -eq $value) { $state = 'Unknown' }
        elseif ($value -lt $Limit) { $state = 'Low' }
        else { $state = 'OK' }
        [pscustomobject]@{Volume=$name; FreeGiB=$value; State=$state}
    }
}
$data = @(Measure-LabSpace -Free @{Data=9; Logs=10; Archive=$null})
$data
```

Expected output in gibibytes (GiB) [units of 1,024 MiB]

```text
Volume  FreeGiB State
------  ------- -----
Archive         Unknown
Data    9       Low
Logs    10      OK
```

The first comparison handles missing data before any calculation. `-eq` means equal. `-lt` means strictly less than. A reading of exactly 10 reaches the final branch.

```mermaid
flowchart TD
    A["Read free space"] --> B{"Reading available?"}
    B -->|No| C["Unknown"]
    B -->|Yes| D{"Below 10 GiB?"}
    D -->|Yes| E["Low"]
    D -->|No| F["OK"]
```

### 3.3 Test both sides of the decision

Keep the function from 3.2 in the same window. Predict the four answers before running.

```powershell
$trial = @(Measure-LabSpace -Free @{A=0; B=10; C=11; D=$null})
$trial.State -join ','
if (($trial.State -join ',') -ne 'Low,OK,OK,Unknown') {
    throw 'Space classification changed'
}
```

`-join` combines the states in order. `-ne` means unequal. `throw` stops the current operation with an error. Expect one line and no error. Change the supplied limit to 11 by adding `-Limit 11` to the call. The state for B should become Low.

A function normally has its own **scope** [area where a variable is defined]. Its local `$state` does not become a caller setting. Every uncaptured success result can become part of the output. Extra progress text would add a row. Use `Write-Verbose` for optional details.

[Quoting](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.core/about/about_quoting_rules?view=powershell-5.1) · [Arrays](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.core/about/about_arrays?view=powershell-5.1) · [Hashtables](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.core/about/about_hash_tables?view=powershell-5.1) · [Functions](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.core/about/about_functions?view=powershell-5.1)

### 3.4 Understand conversions, comparison and Boolean decisions

```powershell
[bool]$null
[bool]0
[bool]'false'
'10' + '2'
[int]'10' + 2
@('DC01','FS01') -eq 'FS01'
'FS01' -in @('DC01','FS01')
$parsed = 0
[int]::TryParse('123',[ref]$parsed)
$parsed
[int]::TryParse('Unknown',[ref]$parsed)
```

Expected: false, false, true, text 102, integer 12, matching string FS01, true, true, 123, false. Nonempty text is truthy even if it says "false". Array comparisons can return matching members rather than a Boolean. `-contains` and `-in` produce Boolean membership results. `TryParse` allows a failed conversion to remain a known failure; do not use its output as a valid reading when it returns false.

For conditions choose explicit tests. `if ($free)` does not distinguish zero from missing data. Use `if ($null -eq $free)` for missing, then evaluate numeric ranges. Inspect conversion rules and collections in [the language and engine](language-and-engine.md#3-variables-types-and-collections).

---

## Part 4 · Paths and files

### 4.1 Find the store behind a path

A **provider** [adapter that presents information as paths] lets familiar commands work with files, settings and certificates. Each store has its own rules. The Registry keeps Windows settings. A certificate records a public identity and information used to check it.

```powershell
Get-Location
Get-PSDrive | Select-Object Name, Provider
Get-ItemProperty -LiteralPath 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion' |
    Select-Object ProductName, CurrentBuild
Get-ChildItem -LiteralPath Cert:\CurrentUser\My | Select-Object NotAfter, HasPrivateKey
```

`HKLM:` reads machine settings. `Cert:\CurrentUser\My` lists personal certificates. An empty personal store is possible. A private key indicator alone cannot establish that the service account can use the key.

`.\` refers to the current folder. `..\` goes up one folder. `$PSScriptRoot` gives the containing folder inside a saved script. Use `Join-Path` to build a path. Use `-LiteralPath` if the name includes square brackets that otherwise match a pattern.

### 4.2 Export, read back and clean up

CSV [a text table with comma-separated fields] works for flat reports. JSON [text that can contain lists and named values] can keep related details together. Check the types after reading either format.

The example below writes one new file in your temporary folder. `try` holds the work. `finally` runs the cleanup when control leaves that block. `-ErrorAction Stop` stops on a failed file operation.

```powershell
$file = Join-Path $env:TEMP ('counts-[{0}].csv' -f [guid]::NewGuid())
$made = $false
try {
    $one = [pscustomobject]@{Machine='CL01'; Errors=12}
    $one | Export-Csv -LiteralPath $file -NoTypeInformation -Encoding UTF8 -NoClobber -ErrorAction Stop
    $made = $true
    $back = Import-Csv -LiteralPath $file -Encoding UTF8 -ErrorAction Stop
    $back.Errors.GetType().Name
    [int]$back.Errors + 1
    $nested = [pscustomobject]@{Report=$one; Tags=@('lab','morning')}
    $json = $nested | ConvertTo-Json -Depth 4
    ($json | ConvertFrom-Json).Report.Errors
} finally {
    if ($made) { Remove-Item -LiteralPath $file -ErrorAction Stop }
}
Test-Path -LiteralPath $file
```

Expected results

```text
String
13
12
False
```

The new file has a random identifier. `-NoClobber` protects an existing file. `[int]` converts the text before addition. Verify that a field exists and has a value before converting it. An empty field can otherwise become zero.

`-Depth` controls how many levels JSON keeps. Always read a nested field back. UTF-8 [a way to store characters as bytes] differs slightly across engines. With `-Encoding UTF8`, Windows PowerShell 5.1 adds a leading byte marker. PowerShell 7 normally omits it. Try a name containing an accented character in the consuming program.

[Providers](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.core/about/about_providers) · [Text encoding](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.core/about/about_character_encoding) · [CSV import](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.utility/import-csv) · [JSON conversion](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.utility/convertto-json)

### 4.3 Explore providers without confusing keys, values and files

Windows PowerShell's FileSystem provider exposes directories/files. Registry provider exposes keys as items and values as item properties. Certificate provider exposes certificate stores. Environment provider exposes this process's environment variables. Not every provider implements every item command.

```powershell
Get-PSProvider | Select-Object Name,Capabilities,Drives
Get-PSDrive | Select-Object Name,Provider,Root
Get-Item -LiteralPath $env:TEMP
Get-ChildItem -LiteralPath $env:TEMP -Force | Select-Object -First 5 Name,Mode,Length
Get-ItemProperty -LiteralPath 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion' -Name CurrentBuild
Get-Item Env:COMPUTERNAME
```

`-Force` can include hidden items, but does not bypass OS permissions. Read-only discovery can expose private names; use local output. A provider-qualified path such as `FileSystem::C:\Windows` identifies a store independently of current drive. `Get-ChildItem -Filter` uses the provider's filtering capabilities (where supported); `Where-Object` filters results after they arrive. Recursive enumeration of an entire disk is not a beginner lab. Use the [file/provider command lab](command-reference.md#24-files-directories-and-provider-paths) for safe bounded changes.

---

## Part 5 · Reusable commands

The [practice module](https://github.com/ajettesla/infra-handbook/blob/main/02-windows/powershell/scripts/LabTools.psm1) contains the same three functions as sections 3.2, 5.2 and 5.4. Use it to compare your own work. The examples below work without downloading the module.

### 5.1 Decide which failures should stop the work

A **log** is a history of recorded activity. A **channel** is a named destination such as System or Application. Mina needs a separate answer for each. PowerShell can report an error and still continue. That is useful when one missing channel should leave the others readable.

| Situation | Response | What the caller receives |
|---|---|---|
| One reading fails in a batch | Catch the error for that item and continue | A failure row and the remaining results |
| A required output cannot be saved | Stop the operation and report failure | An error for the caller or a failing process exit code |
| A command needs restricted access | Record the denied operation and account | Unknown value with an explanation |
| A valid search returns no matches | Keep the time window, filter and scope | No matches for that specific question |

A **terminating error** stops the current operation. `catch` handles such an error from `try`. Some cmdlets normally continue after errors. Add `-ErrorAction Stop` to the exact call that must succeed. Inside `catch`, `$_` describes the error.

### 5.2 Return one row even when a read fails

In a fresh local PowerShell window run the full block. It reads channel details without changing settings. A **parameter check** rejects an empty name before work begins. `process` runs for each name delivered through the pipeline.

```powershell
function Get-LabChannel {
    <#
    .SYNOPSIS
    Read one channel and retain failed reads as explicit rows.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory, ValueFromPipeline)]
        [ValidateNotNullOrEmpty()]
        [string]$Name
    )
    process {
        try {
            if ($Name -match '[*?\[\]]') { throw 'Supply one exact channel name' }
            $channel = Get-WinEvent -ListLog $Name -ErrorAction Stop
            [pscustomobject]@{
                Channel=$Name
                State=if ($channel.IsEnabled) { 'Enabled' } else { 'Disabled' }
                Records=$channel.RecordCount
                Problem=$null
            }
        } catch {
            [pscustomobject]@{
                Channel=$Name
                State='Unreadable'
                Records=$null
                Problem=$_.FullyQualifiedErrorId
            }
        }
    }
}
$rows = @('System','Application','Lab-Does-Not-Exist' | Get-LabChannel)
$rows | Format-Table Channel, State, Records, Problem -AutoSize
Get-Help Get-LabChannel
```

Illustrative result, shortened

```text
Channel             State       Records Problem
-------             -----       ------- -------
System              Enabled        3812
Application         Enabled         290
Lab-Does-Not-Exist  Unreadable          NoMatchingLogsFound,...
```

`-match` checks a text pattern. Here the function refuses names containing wildcard characters. Each successful call reads one named log. `Records` measures records still in that log. It says nothing about how many were errors or whether any were delivered elsewhere.

Run the following in the same window. Expect three results with one deliberately failed lookup. If another channel is unreadable, inspect its error and current account.

```powershell
if ($rows.Count -ne 3) { throw 'An input disappeared or produced extra rows' }
if ($rows[2].State -ne 'Unreadable' -or $null -ne $rows[2].Records) {
    throw 'Missing channel was mistaken for a valid measurement'
}
$rows | Group-Object State | Select-Object Name, Count
```

In an advanced function, `begin` runs once before input, `process` handles individual items, and `end` runs after input finishes normally. Use `[ValidateSet('System','Application')]` in place of `[ValidateNotNullOrEmpty()]` if only those names are allowed. The deliberate third test would then fail at input validation. That differs from an operating system lookup error.

### 5.3 Package the function without changing the machine

1. Create an empty private practice folder. Save just the function from 5.2, including its closing brace, in `LabTools.psm1`. A `.psm1` file is a script module.
2. Add `Export-ModuleMember -Function Get-LabChannel` at the end. This defines the public command.
3. Open a clean window in that folder. Use a reviewed local file permitted by your script policy.

```powershell
$moduleFile = (Resolve-Path -LiteralPath .\LabTools.psm1 -ErrorAction Stop).Path
$module = Import-Module -Name $moduleFile -PassThru -ErrorAction Stop
try {
    Get-Command Get-LabChannel | Select-Object Name, Source
    'System','Application' | Get-LabChannel
} finally {
    Remove-Module -ModuleInfo $module
}
```

Expect `LabTools` as the source and two results. Removing a module unloads it from the current session. The file remains on disk. Delete only your trial file when done. For distribution, a module manifest [a `.psd1` file describing the package] can declare versions, exports and required modules.

### 5.4 Preview a change and check that nothing happened

`-WhatIf` asks a command to describe its intended change. The function has to check before **every** operation that changes state.

```powershell
function New-LabFolder {
    [CmdletBinding(SupportsShouldProcess)]
    param([Parameter(Mandatory)][string]$Path)
    if (Test-Path -LiteralPath $Path) { throw 'Choose an unused path' }
    if ($PSCmdlet.ShouldProcess($Path,'Create directory')) {
        New-Item -ItemType Directory -Path $Path -ErrorAction Stop
    }
}
$target = Join-Path $env:TEMP ([guid]::NewGuid().ToString())
New-LabFolder -Path $target -WhatIf
Test-Path -LiteralPath $target
```

Expect a preview followed by `False`. No cleanup is needed. A preview cannot prove write access, free space or the behavior of an external installer.

### 5.5 Separate PowerShell errors from process exit codes

A **native program** [a separate executable] uses its own success rules. Run this harmless example with default error handling.

```powershell
cmd.exe /d /c 'exit 7'
$resultCode = $LASTEXITCODE
$resultCode
```

Expect 7. Only the child Command Prompt exits. Save the code immediately because another external command can replace it. Check the specific tool's manual. Some file copy tools use several codes for acceptable outcomes.

Keep success objects separate from errors, warnings, detailed progress and debugging information. Merging all streams [different kinds of output] into one file can corrupt a table.

[Parameter validation](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.core/about/about_functions_advanced_parameters) · [Error handling](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.core/about/about_try_catch_finally) · [Preview changes](https://learn.microsoft.com/en-us/powershell/scripting/learn/deep-dives/everything-about-shouldprocess) · [Output streams](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.core/about/about_output_streams) · [Module manifests](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.core/about/about_module_manifests)

### 5.6 Make callable units predictable

A regular function can accidentally emit extra success output because every unassigned expression can enter the success stream. `return` writes its operand and exits that scope; it does not hide earlier outputs. In a report function suppress intermediate output with `$null = ...` or `[void](...)` when appropriate; use `Write-Verbose` for diagnostic messages.

```powershell
function Get-LabCalculation {
    [CmdletBinding()]
    param([Parameter(Mandatory)][ValidateRange(0,100)][int]$Percent)
    Write-Verbose 'Computing synthetic result'
    [pscustomobject]@{Input=$Percent; Fraction=$Percent / 100.0}
}
$value = Get-LabCalculation -Percent 25 -Verbose
$value.GetType().FullName
$value.Fraction
Get-Command Get-LabCalculation -Syntax
```

Expected one object, numeric 0.25. Try `Get-LabCalculation -Percent 101` separately and verify a binding error occurs before calculation. The [advanced function lesson](language-and-engine.md#62-advanced-function-contracts) explains alternative parameter sets, mandatory inputs, scope, validation and pipeline callbacks.

---

## Part 6 · Windows records

### 6.1 Identify the local computer and account

Use a 64-bit session on a member computer. A **member** is joined to a domain [a centrally managed group of computers] without running its directory service. This local exercise also works on a standalone computer. A **security identifier** (SID) is Windows' numeric name for a user or group. Local group names can be translated. The built-in Administrators group keeps the SID below.

```powershell
whoami.exe /user
Get-LocalUser | Select-Object Name, Enabled, LastLogon
$admins = Get-LocalGroup -SID 'S-1-5-32-544'
Get-LocalGroupMember -Group $admins | Select-Object Name, ObjectClass, PrincipalSource
Get-Acl -LiteralPath $env:TEMP | Select-Object Owner, AccessToString
```

Compare your current identity with the listed members. A group can contain another group. Direct membership alone does not describe every active permission. A domain controller [server holding the domain directory] has a different account model. Use the [directory exercise](../../active-directory/docs/active-directory-complete.md) there.

CIM [Common Information Model] describes managed objects such as operating systems and services. Windows Management Instrumentation (WMI) supplies Windows management information. A **class** describes what properties exist. An **instance** is an actual item.

```powershell
Get-CimClass -Namespace root/cimv2 -ClassName Win32_OperatingSystem
Get-CimInstance -Query 'SELECT Caption,Version FROM Win32_OperatingSystem'
$services = @(Get-CimInstance Win32_Service |
    Select-Object Name, StartMode, State, StartName)
$services | Where-Object { $_.StartMode -eq 'Auto' -and $_.State -ne 'Running' }
Get-ScheduledTask | Group-Object State
Get-NetIPConfiguration
```

An automatic service can stop after it finishes its work. Check [startup triggers and the actual result](../../services/docs/services-complete.md) before calling it broken. Unavailable commands can indicate missing management tools. An access error never means the machine has zero accounts.

For disk inventory, inspect [Get-StorageInventory.ps1](https://github.com/ajettesla/infra-handbook/blob/main/02-windows/storage/scripts/Get-StorageInventory.ps1) and follow [the storage exercise](../../storage/docs/storage-complete.md). Match a volume to its partition and disk. Some partitions have no drive letter.

### 6.2 Recover the same record twice

An **event** is one reported occurrence. A **provider** here means the component that wrote it. An **event ID** identifies a type within that provider. A **record ID** locates one entry in a particular log on one computer.

Read one existing System event. Use its record ID to find it again, even if more events arrive.

```powershell
$first = Get-WinEvent -LogName System -MaxEvents 1 -ErrorAction Stop
$number = $first.RecordId
$again = Get-WinEvent -LogName System -FilterXPath "*[System[EventRecordID=$number]]" -MaxEvents 1 -ErrorAction Stop
$first, $again | Select-Object MachineName, LogName, ProviderName, Id, RecordId, TimeCreated
```

Expect two matching rows. XPath [a way to select named parts of structured text] selects the saved number. The newest record might already have changed. If the second lookup fails, check log retention and whether the record still exists. Never clear a real log for practice.

### 6.3 Answer the original question with a bounded search

An enabled log can have thousands of records and no recent errors. Count records at level 2 [Error] in the **Application** log for the last hour. Capture both ends of the time window once.

```powershell
$to = Get-Date
$query = @{LogName='Application'; Level=2; StartTime=$to.AddHours(-1); EndTime=$to}
try {
    $status = Get-WinEvent -ListLog $query.LogName -ErrorAction Stop
    if (!$status.IsEnabled) { throw 'Channel disabled' }
    $count = (Get-WinEvent -FilterHashtable $query -ErrorAction Stop | Measure-Object).Count
    [pscustomobject]@{State='Observed'; Errors=$count; Problem=$null}
} catch {
    if ($_.FullyQualifiedErrorId -match '^NoMatchingEventsFound') {
        [pscustomobject]@{State='NoMatches'; Errors=0; Problem=$null}
    } else {
        [pscustomobject]@{State='Unknown'; Errors=$null; Problem=$_.FullyQualifiedErrorId}
    }
}
```

Expect one result. Rerun with the invented channel `Lab-Does-Not-Exist`. The last branch should give Unknown and a blank count. Restore `Application` afterward. A valid zero means no matching **retained** records for that log, level and window. It cannot prove continuous coverage. A disabled channel and missing historical data need separate checks.

### 6.4 Extract named fields from XML

XML [structured text with named elements] lets you select fields independently of the display language. A sign-in can have two different names. The **subject** is the account requesting the operation. The **target** is the account receiving the session.

Start at the top of the downloaded handbook. Review [ConvertFrom-AuditXml.ps1](https://github.com/ajettesla/infra-handbook/blob/main/02-windows/powershell/scripts/ConvertFrom-AuditXml.ps1). A dot followed by a space loads that file's function into the current window. Only do this with trusted code.

```powershell
. .\02-windows\powershell\scripts\ConvertFrom-AuditXml.ps1
[xml]$sampleEvent = @'
<Event>
  <System>
    <Provider Name="Practice"/><EventID>4624</EventID><Version>2</Version>
    <TimeCreated SystemTime="2026-01-02T09:00:00Z"/><Computer>CL01</Computer>
  </System>
  <EventData>
    <Data Name="TargetUserName">Mina</Data>
    <Data Name="SubjectUserName">ServiceA</Data>
    <Data Name="TargetLogonId">0x77</Data>
  </EventData>
</Event>
'@
$sampleRow = ConvertFrom-AuditXml -Document $sampleEvent
$sampleRow | Select-Object Actor, Target, Session, NewProcess
```

Expected result from this invented record

```text
Actor    Target Session NewProcess
-----    ------ ------- ----------
ServiceA Mina   0x77
```

Move the target element below the subject and run the block again. Names still match. No process field exists. The function leaves it blank. Some providers use `UserData` or unnamed values. The helper signals alternative data but cannot interpret every provider. Preserve original records privately.

### 6.5 Compare a real event on its source machine

Use an approved Security log reader on a lab computer. Keep the function from 6.4. Pick one provider and event number at a time. A combined sample may hide a rare event behind frequent ones.

```powershell
$filter = @{
    LogName='Security'
    ProviderName='Microsoft-Windows-Security-Auditing'
    Id=4624
    StartTime=(Get-Date).AddHours(-1)
}
$events = @(Get-WinEvent -FilterHashtable $filter -MaxEvents 25 -ErrorAction Stop)
$parsed = $events | ForEach-Object { ConvertFrom-AuditXml -Document ([xml]$_.ToXml()) }
$parsed | Select-Object -First 5 TimeUtc, HostName, Provider, Id, Version, Actor, Target, Session
```

This is a sample of up to 25 recent matches. An empty search may raise the no-match error handled in 6.3. Never assume a total from a limited sample.

| Question | Which details to compare | Where to continue |
|---|---|---|
| Which session started a program? | 4624 target logon ID and 4688 subject logon ID on the same host and boot. Check alternative process identities | [Session walkthrough](../../logging/docs/logging.md#81-read-xml-and-follow-a-session) |
| Which directory property changed? | 5136 object, attribute and corresponding added or deleted values on the recording controller | [Directory audit rules](../../logging/docs/logging.md#63-ad-object-changes-and-access) |
| Did an application sign-in reach token issuance? | Active Directory Federation Services (AD FS) events 1200–1203 on the serving node. Inspect the actual provider and activity ID | [Federation checks](../../logging/docs/logging.md#66-ad-fs-sign-in-and-token-auditing) |

[Windows management queries](https://learn.microsoft.com/en-us/powershell/module/cimcmdlets/get-ciminstance) · [Get-WinEvent](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.diagnostics/get-winevent)

---

## Part 7 · Automation

### 7.1 Compare execution contexts

An **execution context** is the account, program, starting directory and other settings available during one run. A report can work at your desk and fail at night. Compare these facts before changing permissions.

```powershell
[pscustomobject]@{
    Computer = $env:COMPUTERNAME
    Account = [Security.Principal.WindowsIdentity]::GetCurrent().Name
    Engine = (Get-Process -Id $PID).Path
    Version = $PSVersionTable.PSVersion.ToString()
    Location = (Get-Location).Path
    ProcessFolder = [Environment]::CurrentDirectory
    Language = $ExecutionContext.SessionState.LanguageMode
}
```

The PowerShell location and the process working directory can differ. The account and version should match your plan. Keep paths and identities private.

| Run method | What supplies the settings? | First comparison |
|---|---|---|
| Interactive shell | Signed-in user, startup scripts and current directory | Repeat with `-NoProfile` and full paths |
| Scheduled task | Saved account, trigger, program, arguments, starting folder and conditions | Compare the saved definition with the output identity and timestamp |
| Windows service | Service manager and product configuration | Compare the service identity with the actual process and destination rights |
| Remote command | Remote session account and permitted commands | Return the remote computer name before reading its files |

An existing script may use `cmd.exe` or Windows Script Host. `cscript.exe` uses console output. `wscript.exe` can display windows. Availability of older language engines depends on installed features. Inventory existing jobs before retiring one. PowerShell logs alone cannot account for those other programs.

### 7.2 Run the report outside your current session

The [ChannelHealth script](https://github.com/ajettesla/infra-handbook/blob/main/02-windows/powershell/scripts/ChannelHealth.ps1) summarizes System and Application. It reads both logs, writes a new CSV, reads the table back and exits. It answers a narrower question than Part 6.3. It checks the channels themselves. It does not count recent errors.

Run from the handbook root as a normal user. Inspect the script first. The call operator `&` runs the executable named by a variable. A separate process keeps the script's `exit` from closing your window.

```powershell
$writer = (Resolve-Path .\02-windows\powershell\scripts\ChannelHealth.ps1 -ErrorAction Stop).Path
$testReport = (Resolve-Path .\02-windows\scheduled-tasks\scripts\Test-ChannelReport.ps1 -ErrorAction Stop).Path
$engine = "$env:SystemRoot\System32\WindowsPowerShell\v1.0\powershell.exe"
$folder = Join-Path $env:TEMP ([guid]::NewGuid().ToString())
$null = New-Item -ItemType Directory -Path $folder -ErrorAction Stop
$runAs = [Security.Principal.WindowsIdentity]::GetCurrent().Name
$start = [DateTimeOffset]::UtcNow
& $engine -NoProfile -NonInteractive -File $writer -OutputDirectory $folder
$exitCode = $LASTEXITCODE
$finish = [DateTimeOffset]::UtcNow
if ($exitCode -ne 0) { throw "Writer exited with $exitCode" }
$reports = @(Get-ChildItem -LiteralPath $folder -File -Filter '*.csv')
if ($reports.Count -ne 1) { throw 'Expected one file in this new directory' }
& $testReport -LiteralPath $reports[0].FullName -Since $start -Until $finish -ExpectedIdentity $runAs
```

Expect `Result = Matched` and `ChannelCount = 2`. The [file checker](https://github.com/ajettesla/infra-handbook/blob/main/02-windows/scheduled-tasks/scripts/Test-ChannelReport.ps1) checks each row against the same computer, account and timestamp. Two copies of System would fail. A file from yesterday would also fail.

### 7.3 Reproduce a missing folder and restore the lab

Keep the same session. The following destination does not exist. The script should refuse to claim success.

```powershell
$missing = Join-Path $folder 'does-not-exist'
& $engine -NoProfile -NonInteractive -File $writer -OutputDirectory $missing
$failureCode = $LASTEXITCODE
$failureCode
@(Get-ChildItem -LiteralPath $folder -Filter '*.csv' -File).Count
```

Expect an error, exit code 1 and one file left from the **earlier** successful run. This is how a script that simply picks the newest file can give a false result.

After checking the exact folder, remove the original test file and the now-empty directory. If any extra files appeared, investigate them before cleanup.

```powershell
Remove-Item -LiteralPath $reports[0].FullName -ErrorAction Stop
[IO.Directory]::Delete($folder,$false)
Test-Path -LiteralPath $folder
```

Expect `False`. If the writer failed before creating a report, inspect `$folder` first. An empty practice folder needs only the directory deletion step.

### 7.4 Move from an on-demand run to a schedule

A **trigger** makes the job eligible. A **principal** identifies the account. An **action** specifies the executable and its input. Copying a command from your open window omits the surrounding settings.

Complete [one timed run and its cleanup](../../scheduled-tasks/docs/scheduled-tasks-complete.md). Keep the script and output directories separate. Inspect the exact account, full path, arguments, exit code and new rows. A test under a signed-in user leaves one more question for a job that must run after sign-out.

| Requirement | Check before calling it ready |
|---|---|
| Run while signed out | Approved unattended account, batch logon right, password management and applicable policy |
| Use a remote folder | Network identity from the actual sign-in method, full network path, share and file permissions |
| Run every morning | Correct time zone, missed starts, overlap behavior, deadline and fresh data within that run |
| Recover from failure | One bounded retry where repeating the work is safe, visible failure and clear ownership |

`-NonInteractive` prevents prompts. It does not grant an unattended sign-in. Test a real signed-out run separately on a private lab system. Verify the account recorded inside the report before relying on it.

### 7.5 Write the automation contract before scheduling

For a recurring SIEM ingestion-health check, define the contract instead of assuming a successful exit means every source is healthy. Inputs: approved host list, read-only query, time window, output directory and unique run identifier. Per-host data: host, UTC timestamp, account/source, result, count or unknown, error category. Script-wide failure: cannot write/verify report, invalid configuration or missing required results. The scheduler sees a process exit code; the collector or caller must also validate the timestamp, row coverage and content.

```mermaid
flowchart TD
    A["Scheduler starts engine and script"] --> B["Validate input and output directory"]
    B --> C["Read each target with bounded time"]
    C --> D["Emit known or unknown result per target"]
    D --> E["Write unique report and read back"]
    E --> F{"Coverage, schema and freshness valid?"}
    F -->|Yes| G["Return documented success or partial status"]
    F -->|No| H["Report failure, return nonzero"]
    G --> I["Collector verifies freshness independently"]
    H --> I
```

An explicit partial-result status is a design decision: for a health-monitoring report it can be useful to successfully produce a report with some Unknown rows, while a change deployment may need to fail on any unavailable host. Document the choice. Do not overwrite the last good report with empty data or retry a non-repeatable operation automatically. For a full scheduled task definition, triggers, principals, return codes and history, see [Chapter 06](../../scheduled-tasks/docs/task-scheduler-reference.md). For routing the results into logging, see [Chapter 17](../../logging/docs/logging.md) and [Chapter 18](../../collection/docs/collection-complete.md).

---

## Part 8 · Remote work

### 8.1 Decide where a command runs

A **session** holds state between commands. Windows Remote Management (WinRM) can accept requests for a remote PowerShell session. An **endpoint** [configured place where the remote command runs] controls who connects and which commands are allowed.

Use the [remote management lab](../../remote-management/docs/remote-management.md) first. Use an approved member server with working domain name resolution, time and remote access. Kerberos [the domain's ticket-based sign-in method] lets this exercise use your current domain identity. Run the following from the client.

```powershell
$node = Read-Host 'Enter the approved full server name'
Test-WSMan -ComputerName $node -ErrorAction Stop
$session = New-PSSession -ComputerName $node -Authentication Kerberos -ErrorAction Stop
try {
    Invoke-Command -Session $session -ScriptBlock {
        param($label)
        [pscustomobject]@{
            Label=$label
            Computer=$env:COMPUTERNAME
            User=(whoami.exe)
            Shell=$PSVersionTable.PSVersion.ToString()
        }
    } -ArgumentList 'First check'
} finally {
    Remove-PSSession -Session $session
}
```

Expect the **server's** computer name. `Test-WSMan` checks the management response. The second check establishes access to the chosen endpoint. The braces contain a **script block** [commands passed together for execution]. `-ArgumentList` supplies a local value to its parameter.

For an interactive session use `Enter-PSSession` and finish with `Exit-PSSession`. Many returned objects are serialized [turned into data for transport]. Inspect their values locally. Methods that require a live remote object belong inside the remote command.

### 8.2 Bound a background job

A **job** runs work while your console remains available. Here `Wait-Job` waits up to 30 seconds. Expiry of that wait can leave the work running.

```powershell
$job = Invoke-Command -ComputerName $node -Authentication Kerberos -AsJob -ScriptBlock {
    Get-Service -Name W32Time -ErrorAction Stop | Select-Object Name, Status
}
try {
    $done = Wait-Job -Job $job -Timeout 30
    if (!$done) { throw 'Remote query did not finish within 30 seconds' }
    Receive-Job -Job $job -ErrorAction Stop
    if ($job.State -ne 'Completed') { throw "Job state $($job.State)" }
} finally {
    if ($job.State -notin 'Completed','Failed','Stopped') { Stop-Job -Job $job }
    Remove-Job -Job $job
}
```

Expect one service result from the intended host. `Receive-Job` retrieves output. A completed job still requires a content check. For multiple computers, set a suitable `-ThrottleLimit` and compare the returned computer list with the approved input list.

### 8.3 Compare the management path

A CIM session can read managed properties without keeping a general PowerShell command window open. Use the same approved computer name.

```powershell
$cim = New-CimSession -ComputerName $node -ErrorAction Stop
try {
    Get-CimInstance -CimSession $cim -ClassName Win32_OperatingSystem -ErrorAction Stop |
        Select-Object PSComputerName, Caption, LastBootUpTime
} finally {
    Remove-CimSession -CimSession $cim
}
```

Compare the operating system and startup time with the intended host. A query can fail because of permissions on the namespace [group of management classes] even after a successful shell command.

| Path | Separate check |
|---|---|
| PowerShell through WinRM | Listener, authentication method and named endpoint rights |
| Windows management query | Transport, namespace access, provider and requested operation |
| PowerShell 7 through SSH [secure remote shell] | Approved host key, configured PowerShell subsystem, allowed account and `New-PSSession -HostName` support |
| Remote Registry or file share | Separate service, remote access policy and object permissions |
| Remote Desktop or assisted support | Interactive sign-in rights or user consent for the specific support tool |

### 8.4 Explain why a third machine fails

```mermaid
sequenceDiagram
    participant C as Client
    participant S as Server
    participant F as File server
    C->>S: Run an approved report
    S-->>C: Return local results
    S->>F: Request a network file
    F-->>S: Check the caller and access
    alt Server cannot present an allowed identity
        S-->>C: Report the failed file operation
    else Access succeeds
        S-->>C: Return the file result
    end
```

The **second hop** is the connection from the first server to another resource. The original identity may be unavailable there. First prove that the command works on the server itself. Then identify the account the file server actually received.

Where possible, return the report to the authorized caller. Let that caller save it to the approved destination. Avoid wildcard trust settings, passwords in scripts or broad delegation [permission to act for another identity].

[Sessions](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.core/about/about_pssessions) · [Remote jobs](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.core/about/about_remote_jobs) · [Remote output](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.core/about/about_remote_output) · [Second hop](https://learn.microsoft.com/en-us/powershell/scripting/learn/remoting/ps-remoting-second-hop)

### 8.5 Compare the execution boundaries

```mermaid
flowchart LR
    A["Local client PowerShell"] --> B["Local pipeline"]
    A --> C["Start-Job: child process"]
    A --> D["WinRM / PowerShell Remoting"]
    A --> E["CIM session"]
    D --> F["Remote endpoint and runspace"]
    E --> G["Remote CIM provider"]
    C --> S["Serialized results"]
    F --> S
    G --> H["Management instance data"]
```

Local Windows PowerShell may communicate with a Windows service or driver through APIs even though the calling script stays local. Remoting moves execution to a remote endpoint and serializes results. CIM uses management classes and providers rather than treating the remote host as an unrestricted scripted shell. A process job starts a separate local host; a runspace or thread job stays within a process. See [the runspace project](runspaces.md), [remote management](../../remote-management/docs/remote-management.md) and [JEA](jea.md) for restricted endpoints. If remote results are missing, identify which layer failed rather than opening firewall ports at random.

---

## Part 9 · Trust and logging

### 9.1 Review a file before using it

Use the handbook root. These commands inspect local settings and file information.

```powershell
$dir = '.\02-windows\powershell\scripts'
Get-ExecutionPolicy -List
$ExecutionContext.SessionState.LanguageMode
Get-AuthenticodeSignature "$dir\ChannelHealth.ps1" | Select-Object Status, StatusMessage
Get-Module -ListAvailable Pester, PSScriptAnalyzer | Select-Object Name, Version, Path
```

**Execution policy** helps manage when PowerShell loads scripts. It cannot replace access control or code review. An unsigned example may need approval. Verify the signer and contents before running any file. Follow organizational policy if a script is blocked.

**Language mode** controls which language features are available. Application control can restrict scripts to `ConstrainedLanguage`. The Antimalware Scan Interface (AMSI) lets participating programs submit content for inspection. Just Enough Administration (JEA) lets a remote endpoint offer a limited list of commands. Test one permitted query and a harmless query outside the granted set.

### 9.2 Find the right PowerShell log

| Question | Windows evidence | Limit |
|---|---|---|
| Was a shell launched? | Security 4688 when process creation auditing applies | Later input may be absent |
| Did the classic engine change state? | Windows PowerShell 400 and 403, plus 600 for provider activity where emitted | Applies to the classic log |
| What selected module activity was recorded? | 4103 when module logging applies | Check the selected module names |
| What script text was processed? | 4104 when script block logging applies | A branch may never have run |
| What did the console display? | Transcript [text copy of a session] if enabled | Coverage depends on the host and output path |

In the shell you are investigating, select its event destination.

```powershell
$channel = if ($PSVersionTable.PSEdition -eq 'Desktop') {
    'Microsoft-Windows-PowerShell/Operational'
} else {
    'PowerShellCore/Operational'
}
Get-WinEvent -ListLog $channel -ErrorAction Stop | Select-Object LogName, IsEnabled, RecordCount
```

An enabled destination can still lack records about your script. For an authorized local test follow [the full settings, backup and restoration procedure](../../logging/docs/logging.md#37-powershell-logging-across-two-shells). For Windows PowerShell 5.1 choose **Computer Configuration → Administrative Templates → Windows Components → Windows PowerShell** in local policy. Enable script block logging and select `Microsoft.PowerShell.Management` under module logging. Use the corresponding PowerShell Core policies for 7 and verify the provider is registered.

Start a fresh shell after applying the trial. Paste these lines separately. Keep the lookup separate from the line containing the marker.

```powershell
$since = Get-Date
Get-Service -Name EventLog
Write-Output 'BOOK-PS-MARK-708'
```

Run the channel selection block again in this new window. Then read the matching time window. Build the search term from two pieces so this search does not contain the full marker in its source.

```powershell
$needle = 'BOOK-PS-' + 'MARK-708'
$filter = @{LogName=$channel; Id=4103,4104; StartTime=$since}
$recent = @(Get-WinEvent -FilterHashtable $filter -ErrorAction Stop)
$recent | Where-Object Id -eq 4103 | Select-Object TimeCreated, Id, RecordId
$recent | Where-Object { $_.Id -eq 4104 -and $_.ToXml().Contains($needle) } |
    Select-Object TimeCreated, Id, RecordId, MachineName
```

Open the matching records locally. Inspect the module name and command for 4103. For a long 4104 block group by computer and `ScriptBlockId`. Order by `MessageNumber` and compare the count with `MessageTotal`. Missing pieces make a reconstruction incomplete.

> **Privacy.** Script text, arguments and transcripts can contain private information. Use invented markers. Limit readers, storage time and forwarding. Never paste full production records into a public report.

Return each policy and channel to its earlier setting. Test with a fresh process. Restoring policy leaves already written records in place.

### 9.3 Test the reader against known answers

Pester [a PowerShell test framework] checks behavior. PSScriptAnalyzer checks code for common mistakes. Use your approved modules. If unavailable, use the manual field check in 6.4. Run the following only with Pester 5 and the analyzer installed.

```powershell
$dir = '.\02-windows\powershell\scripts'
Import-Module Pester -MinimumVersion 5.0 -ErrorAction Stop
Invoke-ScriptAnalyzer -Path $dir -Recurse
$result = Invoke-Pester -Path "$dir\AuditXml.Tests.ps1" -PassThru
if ($result.Result -ne 'Passed' -or $result.PassedCount -lt 2) {
    throw 'Check the XML tests and test discovery'
}
```

The sample tests check separate actor and target names, missing fields and alternative event layouts. These checks use invented records. They cannot prove a domain controller generated a specific event. Review analyzer findings separately from test failures.

[Security features](https://learn.microsoft.com/en-us/powershell/scripting/security/security-features) · [Execution policies](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.core/about/about_execution_policies) · [5.1 logging](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.core/about/about_logging?view=powershell-5.1) · [7 logging](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.core/about/about_logging_windows) · [Pester](https://pester.dev/docs/quick-start) · [PSScriptAnalyzer](https://learn.microsoft.com/en-us/powershell/utility-modules/psscriptanalyzer/overview)

---

## Part 10 · Investigation

### 10.1 Check the expected sources for each role

Run the reviewed [readiness script](https://github.com/ajettesla/infra-handbook/blob/main/02-windows/powershell/scripts/Get-AuditReadiness.ps1) on the actual source computer. Start at the handbook root. This script collects availability and recent event details without exporting messages.

```powershell
$scriptPath = '.\02-windows\powershell\scripts\Get-AuditReadiness.ps1'
$report = @(& $scriptPath -Role Member -Hours 24)
$report | Format-Table Check, State, EventId, LatestUtc, Detail -AutoSize
$report | Group-Object State | Select-Object Count, Name
```

Expect six checks for a member. They cover System, sign-ins, process creation, Task Scheduler and two PowerShell engines. A clean installation can lack the optional PowerShell 7 channel.

| Role argument on the matching computer | Additional checks | Follow-up |
|---|---|---|
| `-Role Member` | None | Check the actual permitted operation |
| `-Role DC` on a directory controller | Security 5136 and directory service presence | Verify the chosen object has the required audit entry |
| `-Role ADFS` on a federation node | AD FS/Admin and Security 1200–1203 with the federation service | Match one sign-in to the node that handled it |

All roles include the six base checks. A single recent 1200 cannot establish coverage for 1201, 1202 and 1203. Inspect each required outcome separately. Compare with [audit settings by role](../../logging/docs/logging.md#75-audit-settings-by-role).

### 10.2 Locate the first missing result

| Symptom or state | Interpretation | Next check |
|---|---|---|
| Observed | At least one matching event exists | Compare the exact test record and collected copy |
| NoEvents | No match within the chosen window | Check time, filter, retention and whether the action occurred |
| Disabled | This destination is disabled | Check the recording policy and owner |
| ChannelMissing or RoleMissing | The expected log or service was unavailable | Confirm machine, installed role and shell |

---

## PowerShell Course Reference

This section combines lesson-based material from the PowerShell course, covering lessons 01 through 12.

### Lesson 01: Choose the shell and find commands

Compare engine paths and command sources. Identify which PowerShell version runs a command and where it comes from.

### Lesson 02: Keep objects through the pipeline

Sort actual numbers, not display strings. Inspect object properties and preserve structured data through the pipeline.

### Lesson 03: Build structured results with functions

Write a function that accepts a hashtable and returns one custom object per entry. Distinguish a missing sample from zero.

### Lesson 04: Work with paths, Registry and certificates

Use the file system, Registry and certificate store providers through a common interface. Handle literal paths, CSV type conversion and encoding differences.

### Lesson 05: Validate input and package a command

Write an advanced function that accepts pipeline input, validates parameter values and packages into a module. Document accepted input so future users know whether the command needs elevated access.

### Lesson 06: Handle errors and preview changes

Use `-ErrorAction Stop` when a missing input makes the remaining operation invalid. Preview changes with `-WhatIf`. Capture native executable exit codes immediately.

### Lesson 07: Inventory local access and resources

Inventory local accounts, groups, services, scheduled tasks, network configuration and storage on a member VM. Follow a system volume from disk number to partition and file system.

### Lesson 08: Remote work, sessions and the second hop

Prepare a scoped WinRM endpoint on an authorized domain lab member. Create persistent PowerShell sessions, CIM sessions and background jobs. Understand the second hop problem and avoid wildcard TrustedHosts.

### Lesson 09: Parse Windows events by field name

Query Security events by field name using a helper script. Compare 4624 logon sessions with 4688 process creation. Inspect 5136 directory changes and AD FS federation events.

### Lesson 10: Schedule a report and detect stale output

Schedule a daily report using a registered task. Detect stale or incomplete output. Confirm the selected engine, working directory, time zone, profile and maximum run time.

### Lesson 11: Test and protect scripts

Use Pester 5 and PSScriptAnalyzer to test and protect scripts. Verify named actor and target fields, missing process fields and alternate payloads. Sign reviewed release files with the organization's approved code-signing identity.

### Lesson 12: Report audit readiness on each host

Run the audit readiness script on each authorized lab host. Interpret the report states and verify each audit source separately. Retain only authorized evidence.

---

## References

- [About Pipelines](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.core/about/about_pipelines) · Microsoft
- [About Calculated Properties](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.core/about/about_calculated_properties) · Microsoft
- [About Functions](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.core/about/about_functions) · Microsoft
- [About Common Parameters](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.core/about/about_commonparameters) · Microsoft
- [About Providers](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.core/about/about_providers) · Microsoft
- [About wildcard characters](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.core/about/about_wildcard_characters) · Microsoft
- [Parameter validation](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.core/about/about_functions_advanced_parameters) · Microsoft
- [About Comment-Based Help](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.core/about/about_comment_based_help) · Microsoft
- [About ShouldProcess](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.core/about/about_shouldprocess) · Microsoft
- [About Try Catch Finally](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.core/about/about_try_catch_finally) · Microsoft
- [About Automatic Variables](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.core/about/about_automatic_variables) · Microsoft
- [About Execution Order](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.core/about/about_command_execution_order) · Microsoft
- [PowerShell Security Features](https://learn.microsoft.com/en-us/powershell/scripting/security/security-features) · Microsoft
- [Scripting Guidance](https://learn.microsoft.com/en-us/powershell/scripting/dev-cross-plat/scripting-guidance) · Microsoft
- [Pester](https://github.com/pester/Pester) · Pester
- [PSScriptAnalyzer](https://github.com/PowerShell/PSScriptAnalyzer) · PSScriptAnalyzer
- [Windows course map](../../overview/docs/overview-complete.md) · [Windows logging book](../../logging/docs/logging.md]

---

*This chapter consolidates PowerShell fundamentals, objects, decisions, paths and files, reusable commands, Windows records, automation, remote work, trust and logging, and investigation into one complete guide for PowerShell administrators and investigators.*