# PowerShell and Windows terminal administration — Complete book

**Chapter 03 — PowerShell**

[← 02 Windows internals](../../internals/docs/internals-complete.md) · [Course map](../../overview/docs/overview-complete.md#reading-order) · [04 Accounts and permissions →](../../accounts/docs/accounts-complete.md)

> **Status:** consolidated writing pass; live Windows validation pending · **Applies to:** Windows PowerShell 5.1 on Windows Server 2022/2025 and Windows 11; separately installed PowerShell 7 and optional tools where marked.

PowerShell is a shell and automation engine. Learn how a typed command becomes an operating-system action, how a result returns to the shell, then how to manage Windows from the terminal as you would a Linux system with Bash. This book combines the beginner exercises, architecture, parameter-level reference and terminal administration in one reading path. The running objective is a reliable Windows report that distinguishes "could not check" from zero.

Start with a disposable Windows 11 or Windows Server member VM, with console access and a standard user for read-only exercises. Elevate only for specific approved labs. Never apply account, disk, service, IP, package or audit changes to production while learning. Some role or remote examples need the applicable lab infrastructure and permissions; skip execution until those prerequisites are in place. Use fresh sample variables/paths per exercise unless the exercise explicitly continues the preceding block. Where a script is mentioned, start from the repository root after reviewing the script.

No static list can contain every cmdlet from every build or optional role: run the local command inventory, inspect the actual parameter set and help, and use the version-specific references. The administrative role chapters provide deeper configuration after the command foundations. The only separate PowerShell lessons are the advanced [DSC](dsc.md), [JEA](jea.md) and [runspaces](runspaces.md) projects.

## Contents

| Part | What you will learn |
|---|---|
| [1 · Terminal, shell, engine and command discovery](#part-1-terminal-shell-engine-and-command-discovery) | Start with a single command at the console, then learn the execution path and how to discover commands instead of memorizing them. |
| [2 · Objects, pipelines and output](#part-2-objects-pipelines-and-output) | Now that the shell can resolve a command, examine the object it emits before filtering, formatting or exporting it. |
| [3 · Variables, types, collections and decisions](#part-3-variables-types-collections-and-decisions) | Build a reliable in-memory result: preserve the distinction between zero, missing values and conversion failures. |
| [4 · Files, providers, data formats, grep and regex](#part-4-files-providers-data-formats-grep-and-regex) | Use the output rules from Part 2 and the types from Part 3 to read files, extract fields and write structured data. Work in the disposable folders in the examples. |
| [5 · Scripts, functions, modules and error handling](#part-5-scripts-functions-modules-and-error-handling) | Turn the preceding experiments into callable units with documented input, output, error and cleanup contracts. |
| [6 · Permissions, ownership, users and groups](#part-6-permissions-ownership-users-and-groups) | Use the same PowerShell operations to understand the identity and permissions required for Windows administration. Chapter 04 later develops the authorization model fully. |
| [7 · Processes, services and background work](#part-7-processes-services-and-background-work) | With identity established, inspect running work, configured services and process lifetimes; distinguish an interactive job from persistent execution. |
| [8 · Disks, partitions, volumes and file systems](#part-8-disks-partitions-volumes-and-file-systems) | Inspect the storage layers before making changes to a separate disposable disk. The detailed storage chapter follows later. |
| [9 · Networking, sockets, IP configuration and capture](#part-9-networking-sockets-ip-configuration-and-capture) | Move from process and service inventory to networking: identify the owner of a socket, interface and route, then observe bounded traffic. |
| [10 · Windows events, text logs and live log following](#part-10-windows-events-text-logs-and-live-log-following) | Use the same object and text pipelines for evidence of actions. Distinguish Event Log channels, ETW and application files; generate and verify a test marker. |
| [11 · Software, package managers and Windows servicing](#part-11-software-package-managers-and-windows-servicing) | Understand the different Windows package systems before choosing how to install software or modules. |
| [12 · Automation, scheduled execution and reliable reports](#part-12-automation-scheduled-execution-and-reliable-reports) | Put the earlier administration operations into a reliable report with a defined identity, schedule and verification contract. |
| [13 · Remote work, jobs and execution boundaries](#part-13-remote-work-jobs-and-execution-boundaries) | Only after local commands and automation are reliable, distinguish a separate process, runspace, remote session and CIM operation. |
| [14 · Trust, logging, testing and debugging](#part-14-trust-logging-testing-and-debugging) | Treat scripts and their execution records as evidence. Validate known and failure cases rather than treating a successful parse as a successful operation. |
| [15 · Command families for Windows roles and diagnostic tools](#part-15-command-families-for-windows-roles-and-diagnostic-tools) | Use this reference index to identify the correct Windows module and owning chapter. The previous parts teach daily commands; the role-specific chapters teach implementation in depth. |
| [16 · Investigation, practical verification and continuation](#part-16-investigation-practical-verification-and-continuation) | Complete the course by checking real evidence at each boundary and investigating incomplete results. Separate static checks from results captured on a live Windows VM. |

[Practice checklist](#practice-checklist) · [Advanced implementation projects](#advanced-implementation-projects) · [References](#references)

---

<a id="part-1-first-command"></a>

## Part 1 · Terminal, shell, engine and command discovery

Start with a single command at the console, then learn the execution path and how to discover commands instead of memorizing them.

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

### 1.3 PowerShell execution architecture: terminal, host, engine and OS

Building on the terminal/shell distinction in the previous section, a PowerShell host implements the host interface (console host, integrated editor, custom host); its process hosts the System.Management.Automation engine. A runspace is an engine execution environment with session state (variables, functions, loaded modules and providers); one process can have multiple runspaces. Runspace pools can execute concurrently; they are not independent processes, so shared objects require synchronization. A pipeline runs commands in a runspace. A remote session has its own server-side runspace and serialized results.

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

#### 1.3.1 Startup and host boundaries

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

#### 1.3.2 From source characters to execution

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

### 1.4 Linux-to-Windows command map

| Linux task | PowerShell | Native Windows / other tool | Further study |
|---|---|---|---|
| pwd, cd, ls, find | Get-Location, Set-Location, Get-ChildItem | cd, dir, tree, where.exe | [Paths](#45-files-directories-and-provider-paths) |
| cat, head, tail, grep, sed, awk | Get-Content, Select-String, Where-Object, ForEach-Object, regex | type, more, find.exe, findstr.exe | [Search](#49-grep-style-search-filtering-and-extraction) |
| cp, mv, rm, mkdir, rmdir | Copy-Item, Move-Item, Remove-Item, New-Item | copy, move, ren, del, md, rd, robocopy.exe | [Files](#45-files-directories-and-provider-paths) |
| chmod, chown, getfacl, setfacl | Get-Acl, Set-Acl | icacls.exe, takeown.exe | [Permissions](#61-permissions-ownership-and-accounts) |
| useradd, passwd, chpasswd, groupadd, usermod, id | New-LocalUser, Set-LocalUser, New-LocalGroup, Add-LocalGroupMember | net user, net localgroup, whoami | [Accounts](#613-local-user-and-group-management) |
| fdisk, parted, lsblk, df, mount | Get-Disk, Get-Partition, Get-Volume, New-Partition, Format-Volume | diskpart.exe, mountvol.exe, fsutil.exe | [Disk administration](#81-disks-partitions-volumes-and-space) |
| ps, top, free, uptime | Get-Process, Get-Counter, Get-CimInstance | tasklist.exe, systeminfo.exe, typeperf.exe | [Processes](#71-processes-services-and-background-work) |
| kill, killall, jobs, nohup | Stop-Process, Start-Process, Start-Job, Wait-Job | taskkill.exe, schtasks.exe | [Background work](#714-background-jobs-versus-services-and-tasks) |
| systemctl, service | Get-Service, Start-Service, Stop-Service, CIM | sc.exe, net start/stop | [Services](#713-service-management-from-the-terminal) |
| ss, netstat, lsof -i | Get-NetTCPConnection, Get-NetUDPEndpoint | netstat.exe | [Sockets](#911-sockets-listeners-and-owning-processes) |
| ip addr, ip link, ip route, arp | Get-NetAdapter, Get-NetIPAddress, Get-NetRoute, Get-NetNeighbor | ipconfig.exe, route.exe, arp.exe, netsh.exe | [Network](#912-interface-address-route-and-dns-inventory) |
| ping, traceroute, dig, nslookup, nc -z | Test-Connection, Test-NetConnection, Resolve-DnsName | ping.exe, tracert.exe, nslookup.exe | [Connectivity](#914-network-connectivity-and-dns) |
| tcpdump | pktmon.exe (invoked by PowerShell) | Pktmon, optional TShark/dumpcap | [Capture](#915-packet-capture-and-packet-analysis) |
| journalctl, tail -f, logger | Get-WinEvent, Get-Content -Wait | wevtutil.exe, eventcreate.exe | [Logs](#101-logs-from-the-terminal) |
| apt-get, dnf, yum, rpm, dpkg | PackageManagement/PowerShellGet for corresponding provider/module | winget.exe, optional choco.exe, msiexec.exe, DISM | [Packages](#111-manage-software-and-powershell-packages) |
| crontab, systemd timers | ScheduledTasks cmdlets | schtasks.exe | [Task Scheduler](../../scheduled-tasks/docs/task-scheduler-reference.md) |
| sysctl, configuration files | Get/Set-ItemProperty, role-specific cmdlets and APIs | reg.exe, netsh.exe, powercfg.exe | [Registry](../../registry/docs/registry-complete.md) |

These are functional comparisons, not claims that the OS implementations are identical. For example Windows uses the NT security descriptor rather than Unix mode bits; a Windows service is registered with the Service Control Manager; EVTX is not the systemd journal database; winget and Chocolatey are not the OS component store.

### 1.5 Know what shell is executing the command

```powershell
$PSVersionTable
$Host.Name
(Get-Process -Id $PID).Path
Get-Location
whoami.exe /user
Get-Command ls,cat,sort,where,sc -All -ErrorAction SilentlyContinue
Get-Command where.exe,sort.exe,sc.exe -CommandType Application
```

Command Prompt's built-in commands are interpreted by cmd.exe. For example `dir` in PowerShell is an alias of Get-ChildItem, while `dir /a /s` is CMD syntax, so it is not portable between the two shells. Use the full PowerShell name, or explicitly call CMD to run an authorized fixed command such as `cmd.exe /d /c ver`. Don't construct CMD command strings from untrusted values. Use full paths/explicit executable names in automated tasks.

| Task | In CMD | In PowerShell |
|---|---|---|
| Current directory | cd | Get-Location |
| Change drive/path | cd /d C:\Lab | Set-Location -LiteralPath C:\Lab |
| List hidden and normal | dir /a | Get-ChildItem -Force |
| Recursive filenames | dir /s /b | Get-ChildItem -File -Recurse |
| View text | type app.txt, more app.txt | Get-Content -LiteralPath app.txt |
| Show environment variable | echo %TEMP% | $env:TEMP |
| Set process variable | set HB_MODE=demo | $env:HB_MODE='demo' |
| Command output to file | >, >> | Set-Content/Out-File or >, >> (encoding differs) |
| Successful native call | inspect %ERRORLEVEL% immediately | $LASTEXITCODE immediately |
| Command search | where.exe powershell.exe | Get-Command powershell.exe -All |
| Find full path | dir /s /b name.txt in chosen folder | Get-ChildItem -Filter name.txt -Recurse |

CMD's `setx` changes a persistent user or machine environment variable for future processes (limits and expansion matter); do not use it as an equivalent to Bash's temporary export. PowerShell environment values are per process and inherited by children. For persistent settings use the supported environment-variable APIs and test a fresh process. Avoid displaying complete environment dumps where credentials might be present.

### 1.6 A safe CMD mini-lab

Run in **cmd.exe**, not PowerShell, in a new disposable folder. The example uses a fixed path, so first check it doesn't exist. If it exists, choose another unused directory. No administrator privileges are needed.

```bat
set "HBLAB=%TEMP%\HBTerminalLab"
if exist "%HBLAB%" echo STOP: choose an unused folder
```

Continue only if the folder is absent:

```bat
md "%HBLAB%"
cd /d "%HBLAB%"
echo INFO starting> app.log
echo ERROR service failed>> app.log
echo INFO done>> app.log
dir /a
type app.log
find /i /n "error" app.log
find /c "INFO" app.log
findstr /i /n /l /c:"service failed" app.log
findstr /v /i /l "ERROR" app.log
copy app.log backup.log
fc app.log backup.log
ren backup.log renamed.log
tree /f
where powershell.exe
```

Expected: one error line, two matching INFO lines, and matching copies. Read the native program status immediately rather than checking after a later echo. `find` returns code 0 if found, 1 if not found, 2 for errors such as missing file or bad switches. `findstr` uses a smaller regex grammar than PowerShell/.NET; `/l` is literal, `/r` regex, `/i` ignore case, `/s` recurse, `/n` line number, `/v` inverse, `/m` file names, `/b` and `/e` match line start/end, `/x` whole line. Use `/c:"phrase"` for a phrase with spaces; `/l` explicitly disables regex. Read [find](https://learn.microsoft.com/windows-server/administration/windows-commands/find) and [findstr](https://learn.microsoft.com/windows-server/administration/windows-commands/findstr). For full regex and group extraction use [regular expressions from first principles](#48-regular-expressions-from-first-principles).

Cleanup only these known files and leave the directory before removing it:

```bat
del app.log renamed.log
cd /d "%TEMP%"
rd "%HBLAB%"
set HBLAB=
```

Do not use `del /s /q` or `rd /s /q` on arbitrary paths. In CMD `for /f` tokenizes text lines using delimiter/tokens options, skipping blank lines by default; the loop variable is `%I` at an interactive prompt, `%%I` in a batch file. It is not a general CSV/XML parser. CMD `&&` and `||` chain success/failure; PowerShell 5.1 needs explicit status handling, PowerShell 7 supports pipeline chain operators.

<a id="13-find-a-command-before-copying-one"></a>

### 1.7 Find a command before copying one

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

<a id="14-read-the-grammar-of-a-command"></a>

### 1.8 Read the grammar of a command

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

The pipeline example illustrates a question to investigate, not a guaranteed binding. Use explicit `Get-Process -Id $PID` when you need that exact behavior. Try finding commands for `Get-Process` and `Get-ChildItem` with [detailed command discovery](#1101-discovery-as-an-inventory-not-a-guess) and [command options](#1111-discovery-help-and-command-metadata).

<a id="15-start-an-engine-not-just-a-terminal"></a>

### 1.9 Start an engine, not just a terminal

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

### 1.10 Commands, discovery and parameters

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

#### 1.10.1 Discovery as an inventory, not a guess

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

Do not modify global aliases just to make a copied script work. If you need a reproducible environment use explicit command names, a reviewed no-profile engine and declared module requirements. The command catalog in [03.02](#111-find-every-command-available-to-your-windows-installation) explains local inventory limits.

#### 1.10.2 Read metadata and parameter sets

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

#### 1.10.3 Parameter binding order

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

#### 1.10.4 Common parameters and splatting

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

#### 1.10.5 Operators, quoting, argument mode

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

#### 1.10.6 Expression versus argument mode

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

Only the fixed synthetic native command is invoked. Native applications receive command-line text/arguments according to platform and application parsing rules. Windows PowerShell's legacy conversion can lose empty or quoted arguments; newer PowerShell versions add native argument-passing modes. `Start-Process -ArgumentList` joins arguments into a command-line string, so it is not a universal solution to arbitrary quoting. For files prefer fixed executable paths, documented parameters and known-safe inputs; don't use untrusted strings as command text. See [native utilities](#112-native-utilities-that-powershell-calls).

### 1.11 Find every command available to your Windows installation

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

#### 1.11.1 Discovery, help and command metadata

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

Inspect syntax if help is absent. Parameter sets and types are available from `(Get-Command Get-ChildItem).ParameterSets`. Versioned web documentation may describe options not in the actual installed version. The [engine binding exercise](#1102-read-metadata-and-parameter-sets) shows how to export metadata for every parameter.

#### 1.11.2 Aliases, history and profiles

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

### 1.12 Native utilities that PowerShell calls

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

#### 1.12.1 Native executable contract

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

[Contents](#contents) · [Continue to Part 2](#part-2-objects-pipelines-and-output)

---

<a id="part-2-objects"></a>

## Part 2 · Objects, pipelines and output

Now that the shell can resolve a command, examine the object it emits before filtering, formatting or exporting it.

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

The last command reports DC01 only in reference (<=) and FS01 only in difference (=>). It does not tell you why the list changed. Study the [parameter-level pipeline guide](#29-object-discovery-and-transformation) before moving from these simple examples to large log collections.

### 2.7 Object pipeline and extended type system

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

#### 2.7.1 How the pipeline schedules command stages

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

#### 2.7.2 Extended Type System and formatting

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

`Add-Member` extends a PowerShell object; it does not update the original system resource. Use `Select-Object` to project and rename properties without pretending to mutate the OS. See the [individual pipeline commands](#29-object-discovery-and-transformation) for detailed options.

### 2.8 Core command families: choose the right operation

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

### 2.9 Object discovery and transformation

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

#### 2.9.1 Get-Member — inspect the returned object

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

#### 2.9.2 Where-Object — evaluate conditions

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

#### 2.9.3 ForEach-Object — operate on every record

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

#### 2.9.4 Sort-Object — order by typed values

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

#### 2.9.5 Select-Object — project properties or choose rows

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

#### 2.9.6 Group-Object — count by meaningful key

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

#### 2.9.7 Measure-Object — calculate a numeric or text summary

```powershell
$known | Measure-Object
$known | Measure-Object -Property Count -Sum -Minimum -Maximum -Average
'hello','world' | Measure-Object -Character -Word -Line
```

Expected 4 rows, Count 4, Sum 18, Min 0, Max 12, Average 4.5 for known values. Measure returns a summary object (Count, Sum, etc.), not every input row. `-Sum`, `-Average`, `-Minimum`, `-Maximum` work for applicable numeric properties; check `-StandardDeviation` / `-AllStats` availability in your installed engine. `-Line`, `-Word`, `-Character` and `-IgnoreWhiteSpace` are text measures. For missing fields decide explicitly whether to exclude, reject or report unavailable.

#### 2.9.8 Compare-Object — difference, not a change history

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

#### 2.9.9 Tee-Object — copy results without interrupting the pipeline

```powershell
$rows | Tee-Object -Variable capturedRows | Group-Object State
$capturedRows.Count
```

Expect 5 captured records and two groups. `-Variable` retains a session variable; `-FilePath` writes a formatted representation to a file, not a durable exact object serialization, and `-Append` applies in relevant file parameter sets. Use Export-Csv/Export-Clixml in a separate verified export when exact report schema matters. Tee can buffer data; avoid unexpectedly retaining very large log streams.

### 2.10 Output and formatting commands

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

The last object is a formatting instruction, not the original service-health record. Never pipe Format-Table into Export-Csv. Choose data shape with Select-Object and display shape with Format-Table. Write-Progress is host-oriented; a task without interactive display still needs structured status/error output. See [stream exercise](#582-separate-data-from-diagnostic-streams).

### 2.11 Filter tables and native command output correctly

```mermaid
flowchart LR
    A["PowerShell cmdlet"] --> B["Typed objects"]
    B --> C["Where filter and Select fields"]
    C --> D["Sort / Group / Measure"]
    D --> E["Format-Table for display"]
    D --> F["CSV / JSON for automation"]
    G["Native executable"] --> H["Text stdout + exit code"]
    H --> I["Select-String or parse documented format"]
    I --> C
```

A common Linux approach is to parse the displayed table using awk. In PowerShell avoid formatting until the final display. Check which data type was returned:

```powershell
$p = Get-Process -Id $PID
$p | Get-Member
$p | Select-Object Id,Name,CPU,WorkingSet64
Get-Process | Where-Object WorkingSet64 -gt 100MB |
    Sort-Object WorkingSet64 -Descending |
    Select-Object -First 5 Id,Name,@{n='MiB';e={[math]::Round($_.WorkingSet64/1MB,1)}}
```

For actual text lines use [Select-String examples](#49-grep-style-search-filtering-and-extraction) and [regex](#48-regular-expressions-from-first-principles). Native `robocopy` has a documented nonzero success-status range; do not handle all native commands with a single generic failure code. Use `robocopy /?`, `/L` for listing-only preview, `/E` to copy subdirectories including empty ones, `/Z` restartable copying, `/R:n` retry count, `/W:n` wait; `/MIR` also deletes destination extras and is not a normal safe copy. Backup data/ACL copying has separate semantics. Read output and verify the destination before deleting a source.

[Contents](#contents) · [Continue to Part 3](#part-3-variables-types-collections-and-decisions)

---

<a id="part-3-decisions"></a>

## Part 3 · Variables, types, collections and decisions

Build a reliable in-memory result: preserve the distinction between zero, missing values and conversion failures.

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

For conditions choose explicit tests. `if ($free)` does not distinguish zero from missing data. Use `if ($null -eq $free)` for missing, then evaluate numeric ranges. Inspect conversion rules and collections in [the language and engine](#35-variables-types-and-collections).

### 3.5 Variables, types and collections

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

#### 3.5.1 Values, references and type conversion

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

#### 3.5.2 Index, range, enumerate and preserve data shape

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

#### 3.5.3 Variable locations and inspection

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

Use `Get-Variable -Name name -Scope Local` to inspect a known variable rather than printing all variables, which may expose secrets. Environment variables are strings and children inherit process state; they are not automatically updated by all registry changes. See the [variable command reference](#37-variables-text-dates-and-numbers) for safe changes in a disposable scope.

### 3.6 Expressions, comparisons and control flow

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

#### 3.6.1 Pattern matching, decision errors and bit flags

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

#### 3.6.2 Control flow and input validation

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

#### 3.6.3 Version-specific syntax

PowerShell 7 supports ternary, null-coalescing and pipeline chain operators. These are language features, not modules you can import into 5.1. Compare the equivalent explicit `if` for portable Windows automation. The following is PowerShell 7 syntax only (not part of the 5.1 parser exercises):

```text
$state = $ready ? 'Ready' : 'NotReady'
$result = $possiblyNull ?? 'Unknown'
Get-Date && Write-Output 'Command succeeded'
```

Use the edition/version contract at the start of a script. Compatibility depends on both language syntax and modules/OS APIs; a 5.1 parser will reject 7-only syntax before a runtime version check can run.

### 3.7 Variables, text, dates and numbers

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

[Contents](#contents) · [Continue to Part 4](#part-4-files-providers-data-formats-grep-and-regex)

---

<a id="part-4-paths-and-files"></a>

## Part 4 · Files, providers, data formats, grep and regex

Use the output rules from Part 2 and the types from Part 3 to read files, extract fields and write structured data. Work in the disposable folders in the examples.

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

`-Force` can include hidden items, but does not bypass OS permissions. Read-only discovery can expose private names; use local output. A provider-qualified path such as `FileSystem::C:\Windows` identifies a store independently of current drive. `Get-ChildItem -Filter` uses the provider's filtering capabilities (where supported); `Where-Object` filters results after they arrive. Recursive enumeration of an entire disk is not a beginner lab. Use the [file/provider command lab](#45-files-directories-and-provider-paths) for safe bounded changes.

### 4.4 Lab: file and object operations without touching existing data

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

### 4.5 Files, directories and provider paths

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

#### 4.5.1 File and directory options lab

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

#### 4.5.2 File content versus item metadata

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

#### 4.5.3 Registry provider: keys versus value properties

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

### 4.6 Data formats, providers and APIs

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

#### 4.6.1 Provider dispatch and CIM are different mechanisms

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

#### 4.6.2 Serialization boundaries and encoding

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

PowerShell 5.1 often writes UTF-16LE via Out-File and UTF-8 with BOM via -Encoding UTF8, whereas 7 generally defaults to UTF-8 without BOM. `Get-Content` defaults differ on BOM-less files; choose encoding explicit to the generating and consuming versions. Binary content must use supported byte APIs rather than reading lines; see `Get-Content -Encoding Byte` in 5.1 and `-AsByteStream` in newer editions. Keep original log bytes for evidence. The detailed [format guide](#47-data-exchange-and-output) covers CSV, JSON, XML, CLIXML, archives and pattern search.

### 4.7 Data exchange and output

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

For actual EVTX, use Event Log APIs and explicit provider/channel/schema; see [Windows records](#part-10-windows-events-text-logs-and-live-log-following) and [logging](../../logging/docs/logging.md).

### 4.8 Regular expressions from first principles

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

#### 4.8.1 Pattern building blocks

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

#### 4.8.2 Read a pattern left to right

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

Shape matching is not complete semantic validation. The timestamp shape accepts 99:99:99; the address shape accepts 999.0.0.1. Validate numeric address octets, dates, record type and length separately. For real Windows Event Logs, prefer named XML fields and Get-WinEvent filters rather than rendering a record and attempting to regex every message. See [Windows event records](#part-10-windows-events-text-logs-and-live-log-following).

#### 4.8.3 Extract fields, verify positives and negatives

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

#### 4.8.4 Boolean tests, capture objects and multiple matches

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

Read the [text search command lab](#49-grep-style-search-filtering-and-extraction) for the differences between filtering matching lines, capturing substrings, counting, recursive file search and processing command output.

Official references: [PowerShell regular expressions](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.core/about/about_regular_expressions?view=powershell-5.1) · [.NET regex language reference](https://learn.microsoft.com/en-us/dotnet/standard/base-types/regular-expression-language-quick-reference) · [Select-String](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.utility/select-string?view=powershell-5.1).

### 4.9 Grep-style search, filtering and extraction

Linux combines text tools like grep, awk, sed, cut, sort and uniq; Windows PowerShell has a text path (Select-String, regex/string methods) and an object path (Where-Object, Select-Object, Group-Object). Use the object path when a command exposes structured properties. For native text or application files use Select-String. The [regex lesson](#48-regular-expressions-from-first-principles) teaches pattern grammar and named captures.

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

#### 4.9.1 Select-String parameter-level exercises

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

Expected: app.log has 2 error lines but 3 code occurrences; service.log has one lower-case error line. Two file groups, three matching lines overall. Add `-CaseSensitive` to the recursive search and only matching uppercase ERROR in app.log remains. No-match is different from a path/access/read failure; use ErrorAction Stop for an operation that must succeed and retain unknown status on exceptions. A grouping of hits omits files with zero matches unless you explicitly retain the input-file list and generate a zero per successfully read file. Count matching lines and occurrences separately. For a long-running text log follow use [the terminal logging workflow](#101-logs-from-the-terminal).

#### 4.9.2 Native output versus PowerShell objects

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

#### 4.9.3 Text pipeline transformations (grep, cut, sort, uniq)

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

[Contents](#contents) · [Continue to Part 5](#part-5-scripts-functions-modules-and-error-handling)

---

<a id="part-5-reusable-commands"></a>

## Part 5 · Scripts, functions, modules and error handling

Turn the preceding experiments into callable units with documented input, output, error and cleanup contracts.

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

Expected one object, numeric 0.25. Try `Get-LabCalculation -Percent 101` separately and verify a binding error occurs before calculation. The [advanced function lesson](#572-advanced-function-contracts) explains alternative parameter sets, mandatory inputs, scope, validation and pipeline callbacks.

### 5.7 Scope, script blocks, functions and modules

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

#### 5.7.1 Scope, closure and module state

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

#### 5.7.2 Advanced function contracts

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

#### 5.7.3 Package a module with a manifest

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

### 5.8 Streams, exceptions, native exit codes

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

#### 5.8.1 Error records, exceptions and control flow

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

#### 5.8.2 Separate data from diagnostic streams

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

### 5.9 Module, script and debugging command families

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

Use [manifest and module lab](#573-package-a-module-with-a-manifest) and [debugging](#1441-debugging-with-a-known-input). Module repositories/versions and PowerShellGet vs PSResourceGet differ by engine. Do not download or install modules arbitrarily on a managed machine. Execution policy settings, App Control, language mode, trust and authorization are distinct; never weaken them to run unverified scripts. See [security](../../security/docs/security-complete.md).

[Contents](#contents) · [Continue to Part 6](#part-6-permissions-ownership-users-and-groups)

---

## Part 6 · Permissions, ownership, users and groups

Use the same PowerShell operations to understand the identity and permissions required for Windows administration. Chapter 04 later develops the authorization model fully.

### 6.1 Permissions, ownership and accounts



#### 6.1.1 Why Windows has no exact chmod 755 equivalent

Unix file mode bits are a compact owner/group/other permission model (with further POSIX ACLs where configured). Windows has a security descriptor: owner SID, primary group SID, DACL (authorization entries), SACL (audit and other system entries). Each access control entry (ACE) grants or denies specified rights to a security identifier. Multiple groups can contribute to a token; inheritance, explicit entries, requested rights, share permissions and privileges all affect the result.

```mermaid
flowchart TD
    U["Account authenticates"] --> T["Token: user SID, group SIDs, privileges"]
    T --> R["Request Read / Write / Execute / Delete etc."]
    R --> A["Object's security descriptor / DACL"]
    A --> G{"Applicable access check"}
    G -->|Allow| O["Handle with granted rights"]
    G -->|Deny| E["Access denied"]
    O --> S["Audit if matching policy and SACL"]
```

Ownership is not the same as full control of file contents. Taking ownership alone does not automatically grant all data access. A previously opened handle normally retains its granted rights even if the ACL later changes. Changing a group membership doesn't rewrite every active token; sign-in or a fresh relevant authentication may be necessary. Read [04 Accounts and permissions](../../accounts/docs/accounts-complete.md) for token/effective access mechanics.

| Operation | Command and options |
|---|---|
| Current identity | whoami.exe /user, /groups, /priv, /all |
| View security descriptor | Get-Acl -LiteralPath path; inspect Owner, Access, Sddl; icacls.exe path |
| Grant explicit access | icacls.exe path /grant SID:rights |
| Replace explicit grant for this SID | /grant:r SID:rights (not a complete reset of every ACE) |
| Remove explicit grants / denies | /remove:g SID or /remove:d SID |
| Deny | /deny SID:rights; can cause broad unexpected denials, avoid routine use |
| Inheritance | /inheritance:e enable; :d disable and copy inherited ACEs; :r disable and remove inherited ACEs (check installed help) |
| Basic access | F full control, M modify, RX read/execute, R read, W write, D delete |
| Propagation flags | (OI) file/object inherit, (CI) container inherit, (IO) inherit-only, (NP) no propagate |
| Ownership | takeown.exe /f exact-file (optional /a for Administrators); icacls.exe /setowner approved-principal |
| Save/restore | icacls /save saves DACLs (not full ownership/SACL/file data); /restore applies DACL backup relative to appropriate parent |
| Programmatic ACL | Get-Acl, FileSystemAccessRule, AddAccessRule/SetAccessRule, Set-Acl -AclObject; inspect actual DACL first |

A numeric SID in icacls needs a leading asterisk (e.g. *S-1-5-32-545 for built-in Users). Resolve the intended principal exactly. A local user and a domain user can have the same display name and different SID. The /t recursive option can affect a whole tree; never run it on C:\ or production shares without change plan, backup and verification.

#### 6.1.2 Lab: inspect, grant, verify and restore on one new file

Use only artificial content, a new GUID directory and an NTFS volume with normal ACL support. This exercise grants **read** of the new synthetic file to the built-in Users group. It does not delegate administrative rights or alter any existing resource. Compare explicit ACEs rather than testing with the already privileged owner.

```powershell
$root = Join-Path $env:TEMP ('HBACL-'+[guid]::NewGuid().ToString('N'))
$null = New-Item -ItemType Directory -Path $root -ErrorAction Stop
$file = Join-Path $root 'example.txt'
$before = $null
try {
    Set-Content -LiteralPath $file -Value 'Artificial lab data only' -ErrorAction Stop
    $before = Get-Acl -LiteralPath $file -ErrorAction Stop
    $before | Select-Object Owner,AreAccessRulesProtected,Sddl
    $before.Access | Select-Object IdentityReference,FileSystemRights,AccessControlType,IsInherited
    icacls.exe $file /grant:r '*S-1-5-32-545:R'
    if ($LASTEXITCODE -ne 0) { throw 'ACL grant failed' }
    $after = Get-Acl -LiteralPath $file -ErrorAction Stop
    $after.Access | Select-Object IdentityReference,FileSystemRights,AccessControlType,IsInherited
    # Restore the captured access descriptor of this newly created file only.
    Set-Acl -LiteralPath $file -AclObject $before -ErrorAction Stop
    (Get-Acl -LiteralPath $file).Access | Select-Object IdentityReference,FileSystemRights,IsInherited
    # Repeat by using an ACL object rather than a native utility.
    $acl = Get-Acl -LiteralPath $file -ErrorAction Stop
    $sid = [System.Security.Principal.SecurityIdentifier]::new('S-1-5-32-545')
    $rule = [System.Security.AccessControl.FileSystemAccessRule]::new(
        $sid,[System.Security.AccessControl.FileSystemRights]::Read,
        [System.Security.AccessControl.AccessControlType]::Allow)
    $acl.AddAccessRule($rule)
    Set-Acl -LiteralPath $file -AclObject $acl -ErrorAction Stop
    Get-Acl -LiteralPath $file | Select-Object Owner,AccessToString
} finally {
    if ($before -and (Test-Path -LiteralPath $file)) {
        Set-Acl -LiteralPath $file -AclObject $before -ErrorAction Stop
    }
    Remove-Item -LiteralPath $root -Recurse -ErrorAction Stop
}
```

Get-Acl returns descriptor data; the rule is modified in memory until Set-Acl applies it. The original descriptor captured here is used as lab restoration, not a full enterprise backup; reading SACL requires appropriate audit privilege. The user who executes this script may already have access through owner/group/inherited rights, so a real effective-access test requires a distinct authorized test identity and accessible parent path. For an owner change, use `takeown.exe /f <exact-file>` or `icacls.exe <exact-file> /setowner <approved-user>` only on a disposable file and only after learning the necessary rights and restoration plan. Do not use /r or /t to take ownership of protected Windows files.

#### 6.1.3 Local user and group management

Windows stores normal local users/groups in the Security Account Manager (SAM). AD domain controllers use directory accounts rather than a normal member-server local user database. Use 64-bit Windows PowerShell on a client/member machine with Microsoft.PowerShell.LocalAccounts installed; not a domain controller. Administrative rights and password policy apply.

| Linux concept | PowerShell command | Native CMD equivalent |
|---|---|---|
| List users | Get-LocalUser | net user |
| List groups | Get-LocalGroup | net localgroup |
| Inspect membership | Get-LocalGroupMember -Group group | net localgroup group |
| Create user | New-LocalUser -Name ... -Password SecureString | net user name * /add |
| Create group | New-LocalGroup -Name ... | net localgroup group /add |
| Add supplementary membership | Add-LocalGroupMember -Group ... -Member ... | net localgroup group MACHINE\user /add |
| Remove membership | Remove-LocalGroupMember | net localgroup group MACHINE\user /delete |
| Disable/enable | Disable-LocalUser / Enable-LocalUser | net user name /active:no or /active:yes |
| Administrator password reset | Set-LocalUser -Name ... -Password SecureString | net user name * |
| Rename | Rename-LocalUser / Rename-LocalGroup | use supported PowerShell cmdlet |
| Delete | Remove-LocalUser / Remove-LocalGroup | net user name /delete; net localgroup group /delete |
| Account policy inspection | effective local/domain policy; net accounts | net accounts (read only) |

The Linux `passwd` self-service password-change operation (old password + new) differs from an administrator reset (`chpasswd` is usually administrative). For a signed-in Windows user's own password, use Ctrl+Alt+Delete → Change a password (in RDP usually Ctrl+Alt+End) and the approved identity system. An administrative reset is not equivalent to verifying the old password; it can affect access to protected data under that identity. Never place passwords directly in command lines, scripts, logs or transcripts. `net user name *` prompts rather than putting the password in a command; use it only for a known authorized identity.

##### 6.1.3.1 Lab: create a disabled local account, group, check SID and cleanup

Elevated shell on an isolated member VM. No Administrators group modification. The account remains disabled throughout; no login test is performed. Each operation targets an object uniquely created for this run.

```powershell
$suffix = [guid]::NewGuid().ToString('N').Substring(0,8)
$userName = 'HBUsr'+$suffix
$groupName = 'HBGrp'+$suffix
if (Get-LocalUser -Name $userName -ErrorAction SilentlyContinue) { throw 'Existing user' }
if (Get-LocalGroup -Name $groupName -ErrorAction SilentlyContinue) { throw 'Existing group' }
$u = $null; $g = $null
try {
    $password = Read-Host 'Enter distinct disposable lab password' -AsSecureString
    $u = New-LocalUser -Name $userName -Password $password -Disabled -Description 'Disposable terminal lab' -ErrorAction Stop
    $g = New-LocalGroup -Name $groupName -Description 'Disposable terminal lab group' -ErrorAction Stop
    Add-LocalGroupMember -SID $g.SID -Member $u -ErrorAction Stop
    Get-LocalUser -SID $u.SID | Select-Object Name,SID,Enabled,PasswordLastSet
    Get-LocalGroupMember -SID $g.SID | Select-Object Name,SID,ObjectClass,PrincipalSource
    # Optional authorized administrative reset for just the disabled lab account.
    $newPassword = Read-Host 'Enter replacement disposable lab password' -AsSecureString
    Set-LocalUser -SID $u.SID -Password $newPassword -ErrorAction Stop
    Get-LocalUser -SID $u.SID | Select-Object Name,Enabled,PasswordLastSet
    Remove-LocalGroupMember -SID $g.SID -Member $u -ErrorAction Stop
    Get-LocalGroupMember -SID $g.SID
} finally {
    if ($u) { Remove-LocalUser -SID $u.SID -ErrorAction Continue }
    if ($g) { Remove-LocalGroup -SID $g.SID -ErrorAction Continue }
    Remove-Variable -Name password,newPassword -ErrorAction SilentlyContinue
}
```

Expect distinct SIDs, disabled user, one membership before removal, updated PasswordLastSet after reset and no group members after removal. Inspect cleanup errors; verify both created names are absent. In CMD on a member, equivalent creation would use an unused name, `net user HBTestUser * /add /active:no`, `net localgroup HBTestGroup /add`, `net localgroup HBTestGroup COMPUTERNAME\HBTestUser /add`; replace COMPUTERNAME with the actual local host and run only the corresponding isolated workflow, **not both examples**. For reset use `net user HBTestUser *`, for cleanup remove the exact membership, delete the created user/group. Never add /domain just to make a failed local command run. See [Chapter 04](../../accounts/docs/accounts-complete.md) and [AD DS](../../active-directory/docs/active-directory-complete.md).

[Contents](#contents) · [Continue to Part 7](#part-7-processes-services-and-background-work)

---

## Part 7 · Processes, services and background work

With identity established, inspect running work, configured services and process lifetimes; distinguish an interactive job from persistent execution.

### 7.1 Processes, services and background work



#### 7.1.1 Inventory processes like ps, top and free

```powershell
Get-Process | Select-Object -First 10 Id,ProcessName,CPU,WorkingSet64,Handles
Get-Process -Id $PID | Select-Object Id,ProcessName,StartTime,TotalProcessorTime,WorkingSet64,PrivateMemorySize64,Threads
Get-CimInstance Win32_Process | Select-Object -First 10 ProcessId,ParentProcessId,Name,CreationDate
tasklist.exe
tasklist.exe /fi 'PID eq 4'
tasklist.exe /svc
Get-CimInstance Win32_OperatingSystem |
    Select-Object LastBootUpTime,TotalVisibleMemorySize,FreePhysicalMemory
```

`Get-Process CPU` is accumulated processor seconds across the lifetime of the process, not current CPU percent. WorkingSet64 is resident memory and PrivateMemorySize64 relates to private commit; shared working sets may be double counted. The thread is the scheduling entity, a Windows process contains threads and handles. For actual top-like sampling:

```powershell
# Three bounded snapshots, using formatted CIM performance counters.
for ($i=1; $i -le 3; $i++) {
    Get-Date
    Get-CimInstance Win32_PerfFormattedData_PerfProc_Process |
        Where-Object { $_.Name -notin @('_Total','Idle') -and $_.IDProcess -ne 0 } |
        Sort-Object PercentProcessorTime -Descending |
        Select-Object -First 8 Name,IDProcess,PercentProcessorTime,
            @{n='WorkingSetMiB';e={[math]::Round($_.WorkingSet/1MB,1)}} |
        Format-Table -AutoSize
    if ($i -lt 3) { Start-Sleep -Seconds 2 }
}
# English counter names; discover via Get-Counter -ListSet on localized hosts.
Get-Counter '\Processor(_Total)\% Processor Time','\Memory\Available MBytes' -SampleInterval 2 -MaxSamples 3
```

Performance counters can be unavailable, localized, or return changing process instances; PercentProcessorTime for a process can exceed 100 across logical processors, not a normalized whole-host fraction. Correlate process names with IDProcess in the same sample. Use `Get-CimInstance Win32_PerfFormattedData_PerfOS_Memory`, `Get-Counter -ListSet Memory`, and `typeperf.exe -q` to discover resource metrics. For higher fidelity, [Chapter 02 Internals](../../internals/docs/internals-complete.md) explains cpu scheduling, memory, handle counts, counters and ETW. Task Manager, Resource Monitor, Process Explorer and PerfMon are optional interfaces for the same questions, not prerequisites for terminal administration.

#### 7.1.2 Process start, termination, parent/child and "zombies"

Linux zombies are exited children whose parent has not collected their exit status via wait. Windows has no directly equivalent Unix process-table zombie state or general waitpid-reaping requirement. When a Windows process exits, its execution ends and many resources are reclaimed. A signaled process object, exit code and some metadata can remain while another process holds an open handle to the object. Outstanding kernel references can retain objects independently of a running process. Do not call a hung process, suspended thread, orphaned child or TIME_WAIT socket a zombie. A child can outlive its parent; parent PID may be stale or reused. Job objects can group processes and define supported lifetime/resource policies. Compare PID plus creation time, not PID alone.

```mermaid
stateDiagram-v2
    [*] --> Running: creation
    Running --> Waiting: thread waits for work
    Waiting --> Running: thread becomes runnable
    Running --> Exited: normal return or termination
    Waiting --> Exited: process termination
    Exited --> ReferencedObject: external handle still open
    Exited --> Reclaimed: no references
    ReferencedObject --> Reclaimed: final reference released
    Reclaimed --> [*]
```

This is a teaching simplification: Windows schedules thread states; not every process has a single Running/Waiting state. Inspect only your own harmless child:

```powershell
$exe = (Get-Command powershell.exe -CommandType Application -ErrorAction Stop).Source
$child = Start-Process -FilePath $exe -ArgumentList '-NoProfile','-NonInteractive','-Command','Start-Sleep -Seconds 5' -PassThru
try {
    Get-CimInstance Win32_Process -Filter "ProcessId=$($child.Id)" |
        Select-Object ProcessId,ParentProcessId,CreationDate,Name
    if (-not $child.WaitForExit(15000)) { throw 'Child did not exit in time' }
    $child.Refresh()
    [pscustomobject]@{Id=$child.Id;HasExited=$child.HasExited;ExitCode=$child.ExitCode}
} finally {
    if (-not $child.HasExited) { Stop-Process -InputObject $child -ErrorAction Stop }
    $child.Dispose()
}
```

The child exits normally and parent can inspect its exit code while the process object is available. WaitForExit bounds the wait, does not terminate. The cleanup terminates only the created process if it is unexpectedly still running. `Get-Process -Id` may fail after exit; never terminate by a historical PID without revalidating identity. See [Microsoft process termination](https://learn.microsoft.com/en-us/windows/win32/procthread/terminating-a-process).

| Operation | PowerShell | Native |
|---|---|---|
| Find PID/name | Get-Process -Id/-Name | tasklist /fi "PID eq N", /fo csv, /v |
| Start executable | Start-Process -FilePath -ArgumentList -WorkingDirectory -PassThru | start (CMD built-in) |
| Wait for exit | Wait-Process -Id/-InputObject -Timeout | wait through owning application or process API |
| Stop exact owned process | Stop-Process -InputObject or -Id with verified creation | taskkill /pid N; /t includes descendants, /f forces termination |
| Service-to-PID association | Get-CimInstance Win32_Service -Filter ... | tasklist /svc, sc.exe queryex |

Use normal application shutdown when available; process termination is not service stop, and can lose data. Do not kill multiple processes by image name merely because they look similar.

#### 7.1.3 Service management from the terminal

Linux systemctl manages service units; Windows Service Control Manager (SCM) controls registered services. Some own a process; others share a host; kernel drivers are a separate service type. A service may be demand-started/triggers; stopped does not inherently mean failed.

```powershell
Get-Service | Group-Object Status
Get-Service | Where-Object Status -eq Running | Select-Object -First 10 Name,DisplayName,Status
Get-Service -Name W32Time | Select-Object Name,Status,StartType
Get-Service -Name W32Time -RequiredServices
Get-CimInstance Win32_Service -Filter "Name='W32Time'" |
    Select-Object Name,State,StartMode,StartName,ProcessId,PathName
sc.exe query W32Time
sc.exe qc W32Time
sc.exe queryex W32Time
sc.exe qfailure W32Time
sc.exe qtriggerinfo W32Time
```

Name is the service's SCM identifier; DisplayName is presentation. PathName is configured executable command line; StartName configured identity, not proof of currently running token. Queryex adds process status including PID. qc queries startup config, qfailure failure actions, qtriggerinfo triggers.

| systemctl action | PowerShell / native |
|---|---|
| status / list-units | Get-Service -Name, Get-CimInstance Win32_Service, sc.exe query/queryex |
| start / stop / restart | Start-Service / Stop-Service / Restart-Service -Name exact-service |
| enable / disable | Set-Service -StartupType Automatic/Disabled (startup semantics differ) |
| show configuration | sc.exe qc, Get-CimInstance Win32_Service, Get-ItemProperty on approved service key |
| show dependencies | Get-Service -RequiredServices/-DependentServices, sc.exe enumdepend |
| show service logs | Get-WinEvent channel/provider/time filters (not one universal -u service selector) |

For read-only inspection use the actual commands above; for configuration and safe rollback use [05 Services](../../services/docs/services-complete.md). Do not stop WinRM, scheduling, Event Log, Defender or network services casually. Restore the exact prior startup configuration and runtime state if changing an approved lab service; do not always set Automatic. `sc.exe` has native syntax including required spaces after options like `start=`; PowerShell `sc` may be an alias for Set-Content. A background program is not a service simply because its window is hidden.

#### 7.1.4 Background jobs versus services and tasks

| Need | Mechanism | Lifetime |
|---|---|---|
| Keep prompt free while working | Start-Job, PS7 Start-ThreadJob | Job tied to engine/session management; not durable service |
| Launch separate executable | Start-Process -PassThru | Child process with independent lifecycle, environment, identity and session limitations |
| Persistent managed application | Installed supported Windows service | SCM supervises lifecycle, identity, dependencies and recovery |
| Repeated/on-boot/noninteractive job | Task Scheduler / schtasks.exe | Configured task with explicit action, principal, trigger, conditions |
| Concurrent read-only workers | Runspaces / ForEach-Object -Parallel (PS7) | In-process execution contexts; bounded concurrency |

```powershell
$j = Start-Job -Name HBBackground -ScriptBlock {
    1..3 | ForEach-Object { [pscustomobject]@{Sample=$_;Utc=[datetime]::UtcNow}; Start-Sleep -Seconds 1 }
}
try {
    if (-not (Wait-Job -Job $j -Timeout 20)) { throw 'Job wait expired' }
    $result = @(Receive-Job -Job $j -ErrorAction Stop)
    if ($j.State -ne 'Completed' -or $result.Count -ne 3) { throw 'Job failed or incomplete output' }
    $result
} finally {
    if ($j.State -notin 'Completed','Failed','Stopped') { Stop-Job -Job $j }
    Remove-Job -Job $j
}
```

`Get-Job` shows jobs in the session; Receive-Job retrieves output; `-Keep` retains already read results, so repeated collection can duplicate rows; Wait-Job -Timeout doesn't stop execution. Do not use Start-Job as nohup or assume it survives terminating the parent shell. For deliberate scheduled background log collection see [06 Task Scheduler](../../scheduled-tasks/docs/task-scheduler-reference.md), [runspaces](runspaces.md) and the following log section. A random executable cannot simply be registered as a functioning Windows service unless it implements the required service control interface or uses an approved wrapper design.

### 7.2 OS, CIM, process and service inventory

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

[Contents](#contents) · [Continue to Part 8](#part-8-disks-partitions-volumes-and-file-systems)

---

## Part 8 · Disks, partitions, volumes and file systems

Inspect the storage layers before making changes to a separate disposable disk. The detailed storage chapter follows later.

### 8.1 Disks, partitions, volumes and space



#### 8.1.1 Read the actual storage topology

Linux `lsblk` shows block devices, `df` filesystem capacity, `du` directory/file capacity, `mount` attaches filesystems. Windows separates disk, partition, volume, filesystem and drive letter/mount path. Disk number and drive letter can change; a missing drive letter does not mean a partition is unused. Before change identify the unique disk ID, serial/size, bus and role.

```powershell
Get-Disk | Select-Object Number,FriendlyName,SerialNumber,UniqueId,Size,PartitionStyle,IsBoot,IsSystem,IsOffline,IsReadOnly
Get-Partition | Select-Object DiskNumber,PartitionNumber,DriveLetter,Offset,Size,Type
Get-Volume | Select-Object DriveLetter,FileSystemLabel,FileSystem,HealthStatus,
    @{n='SizeGiB';e={[math]::Round($_.Size/1GB,2)}},
    @{n='FreeGiB';e={[math]::Round($_.SizeRemaining/1GB,2)}}
Get-PSDrive -PSProvider FileSystem
Get-Partition -DriveLetter C | Get-Disk
mountvol.exe
```

Directory usage requires enumerating authorized files, can miss protected files, junctions, alternate streams and deduplicated/sparse allocations, and may be expensive. Limit it to a known lab folder:

```powershell
Get-ChildItem -LiteralPath $env:TEMP -File -ErrorAction Stop |
    Measure-Object -Property Length -Sum
```

This sums logical lengths of only immediate files, not filesystem allocated bytes. Do not recurse all of C:\ to estimate disk space.

#### 8.1.2 DiskPart command language and PowerShell Storage module

DiskPart is a stateful native interpreter, not a PowerShell cmdlet. Run elevated at console, inspect help and choose the approved lab disk by identity. Inside DiskPart:

```text
diskpart
list disk
list volume
select disk N
detail disk
list partition
exit
```

Replace N with the confirmed **disposable disk** number. Selection changes DiskPart focus but is not formatting. Each subsequent command operates on selected disk, partition or volume. Use `help` or `help <command>` inside the interpreter. DiskPart scripts use `diskpart /s <reviewed-file>` and are especially dangerous if hard-coded disk numbers change; do not run automated disk scripts against unidentified devices.

| DiskPart | PowerShell counterpart | Impact |
|---|---|---|
| list disk, detail disk | Get-Disk | Read inventory |
| list partition | Get-Partition | Read partitions |
| list volume | Get-Volume | Read volumes |
| online disk / offline disk | Set-Disk -IsOffline false/true | Changes availability |
| attributes disk | Get-Disk / Set-Disk -IsReadOnly | Read/change flags |
| convert gpt / mbr | Initialize-Disk -PartitionStyle GPT/MBR for RAW disk | Writes partition metadata; prerequisites differ |
| create partition primary | New-Partition | Allocate partition |
| format fs=ntfs quick | Format-Volume -FileSystem NTFS | Creates filesystem; existing content affected |
| assign letter | Set-Partition -NewDriveLetter / Add-PartitionAccessPath | Assign access path |
| extend / shrink | Resize-Partition, Get-PartitionSupportedSize | Changes size, verify FS and free space |
| remove letter | Remove-PartitionAccessPath | Remove access mapping |
| delete partition / clean / clean all | Remove-Partition / Clear-Disk | Destructive; no routine use |

##### 8.1.2.1 Worked terminal procedure on an additional new empty VHD only

First complete [deployment disk safety](../../basics/docs/windows-deployment.md#71-prepare-gpt-partitions-safely-alternative-to-setup-created-layout) and [storage disposable disk exercise](../../storage/docs/storage-complete.md#21-initialize-and-format-a-data-disk). Attach a dedicated blank virtual disk to a disposable VM, and record its expected unique ID and size. Ensure it is not boot/system, has no partitions and no data; confirm from console. If uncertain, stop. The following script previews choices and shows exact commands only as comments; uncomment approved state changes deliberately after verifying the identity.

```powershell
$id = Read-Host 'UniqueId of newly attached disposable RAW disk'
$disk = @(Get-Disk -UniqueId $id -ErrorAction Stop)
if ($disk.Count -ne 1 -or $disk[0].IsBoot -or $disk[0].IsSystem -or
    $disk[0].PartitionStyle -ne 'RAW' -or $disk[0].IsOffline -or $disk[0].IsReadOnly) {
    throw 'Not a single online writable RAW non-system disk'
}
$disk[0] | Format-List Number,UniqueId,SerialNumber,Size,PartitionStyle,IsBoot,IsSystem
# After separate verification of exact lab identity and empty disk:
# Initialize-Disk -UniqueId $id -PartitionStyle GPT -Confirm -ErrorAction Stop
# $verified = Get-Disk -UniqueId $id -ErrorAction Stop
# $partition = New-Partition -DiskNumber $verified.Number -UseMaximumSize -AssignDriveLetter -ErrorAction Stop
# Format-Volume -Partition $partition -FileSystem NTFS -NewFileSystemLabel HBData -Confirm -ErrorAction Stop
# $partition | Get-Volume
```

Equivalent DiskPart procedure only on a confirmed suitable blank disk, after selection and detail verification: convert gpt if needed/supported for the selected empty disk, create partition primary, format fs=ntfs quick label=HBData, assign, list volume. Do not use clean to make an ambiguous target acceptable. Do not execute both methods. Restore by detaching/discarding only the new VM-owned disk according to the lab plan. These operations are not a reversible "preview". [Chapter 08 Storage](../../storage/docs/storage-complete.md) covers block/volume layers, NTFS, shares and advanced storage.

### 8.2 Storage, SMB and feature state

```powershell
Get-Disk | Select-Object Number,FriendlyName,PartitionStyle,Size,OperationalStatus
Get-Partition | Select-Object DiskNumber,PartitionNumber,DriveLetter,Size
Get-Volume | Select-Object DriveLetter,FileSystem,Size,SizeRemaining,HealthStatus
Get-SmbConnection | Select-Object ServerName,ShareName,Dialect,NumOpens
```

Disk number is not permanently stable identity; match UniqueId and actual topology before any disk modification. A partition is disk address range, volume is logical storage/filesystem. A share has server-side configuration and permissions; a connection reports client-side SMB association. Empty connection result can be normal. See [storage](../../storage/docs/storage-complete.md) for partition/volume operations, shares and ACLs. Read [Chapter 01](../../basics/docs/windows-packaging-servicing.md) for DISM capabilities, packages, servicing and [ServerManager](../../basics/docs/01-server-basics.md) for roles/features before installing or removing anything.

[Contents](#contents) · [Continue to Part 9](#part-9-networking-sockets-ip-configuration-and-capture)

---

## Part 9 · Networking, sockets, IP configuration and capture

Move from process and service inventory to networking: identify the owner of a socket, interface and route, then observe bounded traffic.

### 9.1 Network management from the terminal



#### 9.1.1 Sockets, listeners and owning processes

`ss -tulnp` in Linux answers "what listening sockets and process owners exist?" In Windows use TCP and UDP cmdlets separately. TCP is connection-oriented; a UDP local endpoint does not have a TCP-style Listen/Established/TIME_WAIT state. A TCP LISTEN socket only indicates a local bind/listen; it does not prove useful reachability through firewall, routing and application authorization.

```powershell
netstat.exe -ano
netstat.exe -ano -p tcp
netstat.exe -ano -p udp
Get-NetTCPConnection -State Listen |
    Select-Object LocalAddress,LocalPort,State,OwningProcess
Get-NetTCPConnection -State Established |
    Select-Object LocalAddress,LocalPort,RemoteAddress,RemotePort,State,OwningProcess
Get-NetUDPEndpoint | Select-Object LocalAddress,LocalPort,OwningProcess
Get-NetTCPConnection |
    Group-Object State -NoElement | Sort-Object Count -Descending
Get-NetTCPConnection -State Listen | Where-Object LocalPort -eq 443
```

| netstat option | Meaning |
|---|---|
| -a | All connections and listening ports |
| -n | Numeric addresses/ports (avoid name resolution) |
| -o | Owning PID |
| -b | Attempt associated executable/component information (elevation often required; slower) |
| -p tcp/udp/tcpv6/udpv6 | Protocol filter |
| -r | Routing table |
| -s | Protocol statistics |
| interval | Repeat display periodically; Ctrl+C to stop |

`Get-NetTCPConnection` has filters `-LocalAddress`, `-LocalPort`, `-RemoteAddress`, `-RemotePort`, `-State`, `-OwningProcess`, and supported CIM session options. `Get-NetUDPEndpoint` exposes local address/port and process, not an established connection list. `0.0.0.0` and `::` may represent wildcard binds for the corresponding family; `127.0.0.1` / `::1` loopback only; actual dual-stack behavior depends on socket config. TCP TIME_WAIT is protocol cleanup state, not a zombie process; a row may lack a currently attributable live PID. Connections disappear and PIDs get reused, so keep timestamps and verify fresh process info.

##### 9.1.1.1 Lab: open and close a local-only socket

This loopback-only test uses an ephemeral assigned port, no firewall change, no external network access and no application data. It demonstrates the listener/PID relationship:

```powershell
$listener = [System.Net.Sockets.TcpListener]::new([System.Net.IPAddress]::Loopback,0)
try {
    $listener.Start()
    $port = $listener.LocalEndpoint.Port
    Get-NetTCPConnection -LocalAddress 127.0.0.1 -LocalPort $port -State Listen -OwningProcess $PID |
        Select-Object LocalAddress,LocalPort,State,OwningProcess
    Get-Process -Id $PID | Select-Object Id,ProcessName,StartTime
    # Native text for comparison; exact fields preferable to substring matches.
    netstat.exe -ano | Select-String -SimpleMatch "127.0.0.1:$port "
    Test-NetConnection -ComputerName 127.0.0.1 -Port $port -InformationLevel Detailed
} finally {
    $listener.Stop()
}
Get-NetTCPConnection -LocalPort $port -State Listen -ErrorAction SilentlyContinue
```

Expected: loopback LISTEN row with the PowerShell PID and successful local TCP test while listener runs. After Stop no matching listener from this lab; ephemeral port may later be reused. For a production endpoint first identify socket, owning process creation time, installed service(s) if any, binding, route, firewall and authorized application protocol. For connections of a shared service host, `tasklist /svc` and `Get-CimInstance Win32_Service -Filter "ProcessId=..."` list associated services; they do not by themselves prove which one owns a given socket.

#### 9.1.2 Interface, address, route and DNS inventory

```mermaid
flowchart LR
    A["Adapter / interface index"] --> I["IPv4 / IPv6 address + prefix"]
    I --> R["Routing table and next hop"]
    R --> N["Neighbor cache / gateway resolution"]
    I --> D["DNS client servers and suffixes"]
    D --> C["Resolve destination name"]
    C --> R
    N --> T["TCP / UDP sockets"]
    T --> P["Owning Windows process"]
```

```powershell
Get-NetAdapter | Select-Object Name,InterfaceIndex,Status,MacAddress,LinkSpeed,InterfaceDescription
Get-NetIPConfiguration -Detailed
Get-NetIPInterface -AddressFamily IPv4 |
    Select-Object InterfaceAlias,InterfaceIndex,Dhcp,InterfaceMetric,ConnectionState
Get-NetIPAddress -AddressFamily IPv4 |
    Select-Object InterfaceAlias,InterfaceIndex,IPAddress,PrefixLength,AddressState,PrefixOrigin
Get-NetRoute -AddressFamily IPv4 |
    Select-Object DestinationPrefix,NextHop,InterfaceIndex,RouteMetric,PolicyStore
Get-NetNeighbor -AddressFamily IPv4 | Select-Object InterfaceIndex,IPAddress,LinkLayerAddress,State
Get-DnsClientServerAddress -AddressFamily IPv4
Get-DnsClientCache
ipconfig.exe /all
route.exe print
arp.exe -a
netsh.exe interface ipv4 show config
```

InterfaceIndex connects adapter, IP interface, addresses, route and DNS records while that interface exists. A physical adapter and virtual/tunnel adapters need not all be configured alike. DHCP addresses, link-local/APIPA, static address, route metric and prefix length are independent. Choose the longest applicable prefix and then relevant route/interface metrics as Windows implements selection; inspect chosen path using Test-NetConnection diagnostics. DNS configuration does not create a route. ARP maps IPv4 on-link next hop to link address, IPv6 uses neighbor discovery. Do not clear caches or disable adapters merely because a query fails.

#### 9.1.3 Configure a lab IP interface through PowerShell

Compare Linux `ip addr add` / `ip link set` / `ip route add` with Windows cmdlets:

| Change | Windows command |
|---|---|
| Enable/disable exact adapter | Enable-NetAdapter -Name / Disable-NetAdapter -Name (disconnect risk) |
| Configure DHCP | Set-NetIPInterface -InterfaceIndex N -AddressFamily IPv4 -Dhcp Enabled/Disabled |
| Configure IPv4 | New-NetIPAddress -InterfaceIndex N -IPAddress address -PrefixLength 24 (optional -DefaultGateway) |
| Update/remove exact IP | Set-NetIPAddress / Remove-NetIPAddress with IP and interface selectors |
| Add/remove specific route | New-NetRoute / Remove-NetRoute -DestinationPrefix ... -InterfaceIndex N -NextHop ... |
| DNS server list | Set-DnsClientServerAddress -InterfaceIndex N -ServerAddresses ... |
| Restore automatic DNS | Set-DnsClientServerAddress -InterfaceIndex N -ResetServerAddresses (only if baseline used automatic DNS) |
| Renew/release DHCP | ipconfig.exe /renew /release with adapter selector; disruptive |
| Interface MTU/metric | Set-NetIPInterface -InterfaceIndex N -NlMtuBytes / -InterfaceMetric (where supported) |

**Practice:** Use two newly provisioned VMs on an isolated virtual network, each with a separate lab-only NIC; keep console access and a different management NIC. Use documentation range 192.0.2.0/24 only on isolated segments. Assign peer 192.0.2.20/24 and local 192.0.2.10/24 (with no default gateway for this same-subnet exercise). Do not configure a production NIC, VPN, DHCP-managed server or the only remote management interface. Capture actual baseline before writing.

```powershell
Get-NetAdapter | Select-Object Name,InterfaceIndex,Status,InterfaceDescription
$ifIndex = [int](Read-Host 'Index of separate disposable lab NIC')
Get-NetIPConfiguration -InterfaceIndex $ifIndex -Detailed
Get-NetIPInterface -InterfaceIndex $ifIndex -AddressFamily IPv4
Get-NetIPAddress -InterfaceIndex $ifIndex -AddressFamily IPv4
Get-NetRoute -InterfaceIndex $ifIndex -AddressFamily IPv4
Get-DnsClientServerAddress -InterfaceIndex $ifIndex -AddressFamily IPv4
netsh.exe interface ipv4 show dnsservers
```

Only proceed after verifying the actual adapter and its baseline: a separately provisioned disposable DHCP-enabled NIC with no required static settings, no existing lab address/route, no active management path, and automatic DNS. On that isolated NIC, run these commands (elevated) deliberately, first preview where supported. New-NetIPAddress can disable DHCP automatically on the selected interface.

```powershell
# Controlled lab only; replace no other adapter.
# Set-NetIPInterface -InterfaceIndex $ifIndex -AddressFamily IPv4 -Dhcp Disabled -ErrorAction Stop
# New-NetIPAddress -InterfaceIndex $ifIndex -IPAddress '192.0.2.10' -PrefixLength 24 -ErrorAction Stop
# Get-NetIPConfiguration -InterfaceIndex $ifIndex
# Test-NetConnection -ComputerName '192.0.2.20' -InformationLevel Detailed
# Optional only if a real lab router is at 192.0.2.1 and serves that destination:
# New-NetRoute -InterfaceIndex $ifIndex -DestinationPrefix '198.51.100.0/24' -NextHop '192.0.2.1' -RouteMetric 10
# Optional only if an actual lab DNS server exists at 192.0.2.53:
# Set-DnsClientServerAddress -InterfaceIndex $ifIndex -ServerAddresses '192.0.2.53'
```

Expected same-subnet connected route after address assignment. Confirm address state Preferred (duplicate-address detection can take time), actual source/interface, reachability of authorized peer, and route selection. If the peer blocks ICMP, a TCP application test may still succeed; ICMP failure alone is not proof of no route. Adding another default gateway can break management; this lab intentionally uses no default route. Static DNS overrides DHCP DNS on the chosen interface.

Restore the exact baseline: remove only the route if you created it, remove only the new exact address, restore DHCP and DNS automatic only because these were verified as baseline. Recheck adapter/interface/addresses/routes/DNS and management path afterward.

```powershell
# Only if each matching entry was created by this lab:
# Remove-NetRoute -InterfaceIndex $ifIndex -DestinationPrefix '198.51.100.0/24' -NextHop '192.0.2.1' -Confirm
# Remove-NetIPAddress -InterfaceIndex $ifIndex -IPAddress '192.0.2.10' -Confirm
# Set-NetIPInterface -InterfaceIndex $ifIndex -AddressFamily IPv4 -Dhcp Enabled
# Set-DnsClientServerAddress -InterfaceIndex $ifIndex -ResetServerAddresses
Get-NetIPConfiguration -InterfaceIndex $ifIndex -Detailed
```

To change physical link administration (like ip link set up/down), use Get-NetAdapter and Enable-NetAdapter / Disable-NetAdapter -Name exact-adapter. These operations change the adapter rather than its IP configuration. Do not disable your management NIC; only test on the verified spare lab adapter and restore its previous state. For DHCP lease renewal, use ipconfig.exe /renew with the exact adapter name (only on a DHCP interface). Use `netsh interface ipv4 set address` / `set dnsservers` or `add route` as alternate native workflows, not simultaneous competing changes. The detailed contextual help, parameters and configuration stores are in [Netsh from first principles](../../tools/docs/netsh.md); protocol, DNS/DHCP, routing material in [09 Networking](../../networking/docs/networking.md). Address/route persistence varies by cmdlet/PolicyStore and OS version; verify before/after reboot when persistence is part of the change. Do not use wildcard selectors in write operations.

#### 9.1.4 Network connectivity and DNS

```powershell
Test-Connection -ComputerName localhost -Count 2
Test-NetConnection -ComputerName 127.0.0.1 -Port 135 -InformationLevel Detailed
# Use actual approved lab names/addresses after setup:
# Resolve-DnsName fs01.lab.example -Type A -Server 192.0.2.53
# Resolve-DnsName _ldap._tcp.dc._msdcs.lab.example -Type SRV
# Test-NetConnection -ComputerName fs01.lab.example -Port 445
# tracert.exe -d 192.0.2.20
# pathping.exe -n 192.0.2.20
```

Port 135 is an example of a local connection test, not proof an RPC service is correctly configured or remotely reachable. Test-NetConnection fields include source address, interface alias, remote address/port and TcpTestSucceeded; use boolean property rather than grepping text. Resolve-DnsName returns resource record objects; `-Type` chooses record kind, `-Server` uses specified resolver, and `-DnsOnly` avoids other resolution paths where supported. `nslookup.exe`, tracert and pathping are native utilities with separate timing and diagnostic behavior; routers may rate-limit ICMP. Inspect effective firewall with `Get-NetFirewallProfile` and `Get-NetFirewallRule -PolicyStore ActiveStore`; rule presence alone is not packet-match proof. See [Network diagnostic tools](../../tools/docs/network-diagnostics.md).

#### 9.1.5 Packet capture and packet analysis

Socket inventory answers which endpoints exist now. Packet capture answers which traffic traversed a specific capture point. Windows inbox Packet Monitor, `pktmon.exe`, can observe packets at network stack components, including drops. It is not a live packet-text clone of tcpdump; record ETL, then convert to text or PCAPNG for analysis. For Wireshark command-line capture, optional dumpcap/TShark with approved Npcap is a separate installation. Never capture other people's traffic, credentials or production payload without authorization and approved retention/handling.

```mermaid
flowchart LR
    A["Authorized traffic on selected lab NIC"] --> B["Pktmon filter and capture point"]
    B --> C["Bounded ETL file"]
    C --> D["etl2txt: textual records"]
    C --> E["etl2pcap: PCAPNG"]
    E --> F["Offline Wireshark or TShark analysis"]
    C --> G["Correlate UTC, endpoint and process evidence"]
```

| Pktmon operation | Meaning |
|---|---|
| pktmon status | Check active capture/session state |
| pktmon list | List monitoring components; local older syntax may differ |
| pktmon filter list | List current filters |
| pktmon filter add `<name>` -t TCP -i IP -p port | Narrow matching; both directions; filter conditions within one filter AND, across filters OR |
| pktmon start --capture --comp nics | Capture at NIC components (or specified component IDs) |
| --pkt-size 128 | Limit captured bytes per packet; still sensitive headers/data |
| --file-name / --file-size / --log-mode circular | Set output, maximum MB and circular policy on supported release |
| pktmon counters | Inspect counters/drops |
| pktmon stop | Stop active capture, not just your unrelated job |
| pktmon etl2txt / etl2pcap | Convert ETL to text or PCAPNG |
| pktmon filter remove | Remove filters; inspect help and current filter list first; never delete another operator’s filters |

Run elevated on a disposable isolated VM. First use `pktmon status`, `pktmon filter list`, `pktmon help start`, `pktmon help filter`, `pktmon help etl2pcap`. Confirm no capture and no filters already exist; do not interfere with other sessions. The following uses the documented current syntax, check installed options and actual test peer first. Generate limited traffic to the exact authorized peer running a lab TCP service on 443 (if unavailable, choose a real lab port).

```powershell
$root = Join-Path $env:TEMP ('HBPacket-'+[guid]::NewGuid().ToString('N'))
$null = New-Item -ItemType Directory -Path $root -ErrorAction Stop
$etl = Join-Path $root 'trace.etl'
$pcap = Join-Path $root 'trace.pcapng'
pktmon.exe status
pktmon.exe filter list
# Proceed manually ONLY after confirming idle/no pre-existing filters and peer.
# pktmon.exe filter add HBTerminal -t TCP -i 192.0.2.20 -p 443
# pktmon.exe start --capture --comp nics --pkt-size 128 --file-name $etl --file-size 16 --log-mode circular
# Check $LASTEXITCODE immediately after start. Only if started by you:
# try { Test-NetConnection -ComputerName 192.0.2.20 -Port 443 }
# finally { pktmon.exe stop }
# pktmon.exe etl2pcap $etl -o $pcap
# Get-Item -LiteralPath $pcap
# pktmon.exe filter list
# Only if the list contains ONLY your HBTerminal filter and the capture is stopped:
# pktmon.exe filter remove
# pktmon.exe filter list
```

Inspect converted data locally; version-dependent options may use older names. Size and duration must be bounded; stop in finally only if your start succeeded. A NIC-level capture may not include loopback or traffic on another virtual stack component, and observing at multiple components can duplicate representations. A packet capture alone does not always identify initiating process; correlate timestamps and socket/PID data. If optional Wireshark tools are approved/installed, use `tshark -D` to list interfaces, `tshark -i <verified-interface-id> -f "tcp port 443 and host 192.0.2.20" -a duration:10 -c 100 -w <private-path>` for a bounded lab capture; `tshark -r <approved.pcapng> -Y "tcp.port == 443"` for offline display filtering. Capture filters (BPF) differ from Wireshark display filters and regular expressions. Do not install capture drivers or enable unrestricted capture just for a read-only inventory. See [Pktmon](https://learn.microsoft.com/windows-server/administration/windows-commands/pktmon), [capture options](https://learn.microsoft.com/windows-server/administration/windows-commands/pktmon-start), [filter grammar](https://learn.microsoft.com/windows-server/administration/windows-commands/pktmon-filter-add), [Wireshark TShark manual](https://www.wireshark.org/docs/man-pages/tshark.html) and [Windows network diagnostics](../../tools/docs/network-diagnostics.md).

### 9.2 Network tools: choose the correct object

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

[Contents](#contents) · [Continue to Part 10](#part-10-windows-events-text-logs-and-live-log-following)

---

<a id="part-6-windows-records"></a>

## Part 10 · Windows events, text logs and live log following

Use the same object and text pipelines for evidence of actions. Distinguish Event Log channels, ETW and application files; generate and verify a test marker.

### 10.1 Logs from the terminal



#### 10.1.1 What is the Windows equivalent of journald?

Linux journald stores system journal records, syslog daemons can receive/forward text messages, and applications can write their own log files. Windows has several separate mechanisms:

```mermaid
flowchart TD
    APP["Apps, OS components, services"] --> PROV["Event provider / ETW"]
    PROV --> WL["Windows Event Log service / channel configuration"]
    WL --> EV["EVTX files"]
    EV --> Q["Get-WinEvent / wevtutil / Event Viewer"]
    WL --> WEF["Windows Event Forwarding / WEC"]
    WEF --> C["Collector channel / authorized agent"]
    APP --> TXT["Application-managed text logs"]
    TXT --> TAIL["Get-Content / Select-String / file collector"]
    PROV --> TRACE["ETW real-time or ETL trace"]
    TRACE --> WPA["WPR / WPA / trace consumers"]
```

The Event Log service is not a universal text syslog daemon. Each event has a provider, channel, EventID, RecordId, time and schema; EventID alone does not identify meaning. Applications may generate text logs independently; ETW traces can record diagnostics without persistent EVTX records. The normal default EVTX folder is `%SystemRoot%\System32\winevt\Logs`; configured channel paths may differ. Don't tail binary EVTX with Get-Content, don't edit EVTX files directly. Query Event Log service or authorized offline file using native APIs. [17 Logging](../../logging/docs/logging.md) teaches providers, event generation, SACL/audit policy and channels; [18 Collection](../../collection/docs/collection-complete.md) covers remote delivery and WEF. This section is the terminal workflow, not a second logging book.

#### 10.1.2 Read, filter, export and follow records

| Linux journalctl/log tool task | Windows equivalent |
|---|---|
| journalctl -n 50 | Get-WinEvent -LogName System -MaxEvents 50 |
| journalctl -p warning | Get-WinEvent -FilterHashtable using channel, level arrays and time |
| journalctl --since ... | FilterHashtable StartTime / EndTime |
| journalctl -u unit | Filter specific channel/provider/event data for that service; service name is not universal event provider |
| journalctl -o json | Select properties then ConvertTo-Json; preserve native XML via ToXml |
| journalctl -f | Event Log subscription/bookmark-capable collector or bounded polling; PowerShell prior versions have no Get-WinEvent -Follow |
| tail -f file | Get-Content -LiteralPath file -Tail 10 -Wait (text only) |
| journalctl --disk-usage | Get-WinEvent -ListLog ... channel file/size/max/record count; wevtutil gl |
| journalctl retention settings | Channel size, LogMode/retention, automatic archive and policy; [log lifecycle](../../logging/docs/log-lifecycle.md) |
| logger | eventcreate.exe for supported Application/System test event (administrative requirements; not Security audit event) |
| syslog forwarding | WEF/WEC for Windows events, approved log agent for EVTX/text, separately configured transport |

```powershell
Get-Service -Name EventLog
Get-WinEvent -ListLog System | Select-Object LogName,IsEnabled,LogMode,RecordCount,LogFilePath,MaximumSizeInBytes,FileSize
Get-WinEvent -LogName System -MaxEvents 10 |
    Select-Object TimeCreated,ProviderName,Id,LevelDisplayName,RecordId,Message
Get-WinEvent -FilterHashtable @{LogName='System';StartTime=(Get-Date).AddHours(-2);Level=1,2,3} -MaxEvents 20 |
    Select-Object TimeCreated,ProviderName,Id,RecordId
wevtutil.exe el
wevtutil.exe gl System
wevtutil.exe qe System /c:5 /rd:true /f:text
```

Level 1 critical, 2 error, 3 warning; provider-specific events need schema. The filters use event query APIs and reduce data at source; use Where-Object only for additional property constraints. Read Security logs only with appropriate permission; unavailable/denied is not zero. `Get-WinEvent -FilterHashtable ... -ErrorAction Stop` with no matches may raise NoMatchingEventsFound; distinguish it from denied or corrupt log. `wevtutil epl System <new-approved-file.evtx>` exports records, not automatic ongoing collection; verify path, count and protected retention. `wevtutil sl` changes channel configuration, `cl` clears channel; do not use them for inspection. See [log lifecycle](../../logging/docs/log-lifecycle.md) for retention/archive, event XML and export details.

##### 10.1.2.1 Generate a marker like logger

In an elevated shell on the disposable VM, create an informational event in Application and read it back. Use a unique message so you do not mistake an older record for your test.

```powershell
$marker = 'HBTerminal-' + [guid]::NewGuid().ToString('N')
$since = Get-Date
eventcreate.exe /L APPLICATION /T INFORMATION /ID 100 /D $marker
if ($LASTEXITCODE -ne 0) { throw 'eventcreate failed' }
Get-WinEvent -FilterHashtable @{LogName='Application';Id=100;StartTime=$since} -ErrorAction Stop |
    Where-Object { $_.Message -like "*$marker*" } |
    Select-Object TimeCreated,ProviderName,Id,RecordId,Message
```

The /L option selects Application or System, /T selects the event type, /ID identifies the custom event (1–1000), and /D supplies a message. This event is intentionally synthetic; do not impersonate a security provider. The event remains until normal retention removes it. A local event proves local generation, not remote ingestion. Compare its exact marker and time against the authorized collector if configured. No channel clearing is needed. [eventcreate reference](https://learn.microsoft.com/windows-server/administration/windows-commands/eventcreate).

##### 10.1.2.2 Bounded Event Log follow (teaching only)

Polling creates an overlapping recent time window and de-duplicates by System channel RecordId. This is an example to see new events on console within a finite duration, **not** production guaranteed collection: records can arrive late, rotate, be reset/cleared, or exceed bounds. Durable collectors keep bookmark/checkpoint and delivery state.

```powershell
$seen = [System.Collections.Generic.HashSet[long]]::new()
for ($i=1; $i -le 5; $i++) {
    $since = (Get-Date).AddMinutes(-1)
    try {
        $batch = @(Get-WinEvent -FilterHashtable @{LogName='System';StartTime=$since} -MaxEvents 200 -ErrorAction Stop)
        foreach ($event in ($batch | Sort-Object RecordId)) {
            if ($seen.Add([long]$event.RecordId)) {
                $event | Select-Object TimeCreated,ProviderName,Id,RecordId,Message
            }
        }
    } catch {
        if ($_.FullyQualifiedErrorId -notlike 'NoMatchingEventsFound*') { throw }
    }
    if ($i -lt 5) { Start-Sleep -Seconds 5 }
}
```

No new records during the polling window is possible. Use EventLogWatcher/subscription or a production WEF/agent with tested bookmark persistence, error handling, backpressure and rotation behavior rather than an infinite console polling loop. Do not query every event log without time/channel boundaries.

#### 10.1.3 Background text-log generation and follow

To understand `tail -f` and background processes, make a bounded artificial writer job in a new folder. The script below creates only synthetic app lines in your temp directory. Open another PowerShell terminal to follow the printed path.

```powershell
$root = Join-Path $env:TEMP ('HBLog-'+[guid]::NewGuid().ToString('N'))
$null = New-Item -ItemType Directory -Path $root -ErrorAction Stop
$log = Join-Path $root 'demo.log'
New-Item -ItemType File -Path $log -ErrorAction Stop | Out-Null
$log
$job = Start-Job -Name HBLogWriter -ArgumentList $log -ScriptBlock {
    param([string]$path)
    foreach ($n in 1..12) {
        $state = if ($n % 3 -eq 0) { 'ERROR' } else { 'INFO' }
        Add-Content -LiteralPath $path -Encoding UTF8 -Value "$([datetime]::UtcNow.ToString('o')) level=$state sample=$n" -ErrorAction Stop
        Start-Sleep -Seconds 2
    }
}
Get-Job -Id $job.Id
```

In a second terminal, enter the exact printed private path:

```powershell
$log = Read-Host 'Full path printed by the first terminal'
Get-Content -LiteralPath $log -Tail 5 -Wait -Encoding UTF8 |
    Select-String -Pattern 'level=ERROR'
```

Press Ctrl+C to stop following. Get-Content -Wait can continue waiting after the writer exits; rotating/truncated/replaced files have additional behavior to test. This is text-file following only. Return to the original terminal:

```powershell
try {
    if (-not (Wait-Job -Job $job -Timeout 40)) { throw 'Writer wait timed out' }
    Receive-Job -Job $job -ErrorAction Stop
    if ($job.State -ne 'Completed') { throw "Writer state $($job.State)" }
    $records = @(Get-Content -LiteralPath $log -Encoding UTF8)
    $errors = @($records | Select-String -SimpleMatch 'level=ERROR')
    [pscustomobject]@{Lines=$records.Count;Errors=$errors.Count}
    if ($records.Count -ne 12 -or $errors.Count -ne 4) { throw 'Unexpected synthetic log contents' }
} finally {
    if ($job.State -notin 'Completed','Failed','Stopped') { Stop-Job -Job $job }
    Remove-Job -Job $job
    # Stop the second terminal's follower first, then remove only the lab files.
    Remove-Item -LiteralPath $root -Recurse -ErrorAction Stop
}
```

Expected twelve lines and four error lines. A job is not a reliable persistent log daemon: it is managed by the creating PowerShell session. For recurring Windows Event Log or file collector services, install/configure the approved agent or scheduled task under its actual service identity. Review spool/checkpoint, read access, host and UTC timestamps, incremental reads, rotation, lost-event detection, retries and remote collector destination in [17 Logging](../../logging/docs/logging.md), [18 Collection](../../collection/docs/collection-complete.md) and [06 Scheduling](../../scheduled-tasks/docs/task-scheduler-reference.md). Verify source record exists independently of ingestion. This is the Windows equivalent of investigating whether journald, rsyslog or a file tailer actually recorded and delivered something.

<a id="61-identify-the-local-computer-and-account"></a>

### 10.2 Identify the local computer and account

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

<a id="62-recover-the-same-record-twice"></a>

### 10.3 Recover the same record twice

An **event** is one reported occurrence. A **provider** here means the component that wrote it. An **event ID** identifies a type within that provider. A **record ID** locates one entry in a particular log on one computer.

Read one existing System event. Use its record ID to find it again, even if more events arrive.

```powershell
$first = Get-WinEvent -LogName System -MaxEvents 1 -ErrorAction Stop
$number = $first.RecordId
$again = Get-WinEvent -LogName System -FilterXPath "*[System[EventRecordID=$number]]" -MaxEvents 1 -ErrorAction Stop
$first, $again | Select-Object MachineName, LogName, ProviderName, Id, RecordId, TimeCreated
```

Expect two matching rows. XPath [a way to select named parts of structured text] selects the saved number. The newest record might already have changed. If the second lookup fails, check log retention and whether the record still exists. Never clear a real log for practice.

<a id="63-answer-the-original-question-with-a-bounded-search"></a>

### 10.4 Answer the original question with a bounded search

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

<a id="64-extract-named-fields-from-xml"></a>

### 10.5 Extract named fields from XML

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

<a id="65-compare-a-real-event-on-its-source-machine"></a>

### 10.6 Compare a real event on its source machine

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

[Contents](#contents) · [Continue to Part 11](#part-11-software-package-managers-and-windows-servicing)

---

## Part 11 · Software, package managers and Windows servicing

Understand the different Windows package systems before choosing how to install software or modules.

### 11.1 Manage software and PowerShell packages



#### 11.1.1 Windows packaging is several separate systems

Unix apt or dnf coordinates distribution libraries and applications through a package database. Windows has native MSI/MSIX installers, WinGet catalog manifests, optional Chocolatey packages/scripts, PowerShell modules and providers, Windows capability/feature/component servicing, Windows Update/WSUS and application-managed updaters. They have different ownership and state. Do not assume that uninstalling a PowerShell module removes a Windows application or that WinGet manages the OS component store.

```mermaid
flowchart TD
    A["Install / update requirement"] --> B{"What is being managed?"}
    B -->|Windows application| W["WinGet or approved Chocolatey source"]
    W --> M["Installer / package scripts / MSI or MSIX"]
    B -->|PowerShell module| P["PowerShellGet / PSResourceGet"]
    P --> R["Approved module repository and version"]
    B -->|OS feature or component| D["ServerManager / DISM"]
    B -->|Operating system updates| U["Windows Update / WSUS"]
    M --> V["Verify app version / installer state"]
    R --> V
    D --> V
    U --> V
```

| What you want | Tool |
|---|---|
| Discover/install/update Windows desktop application | winget.exe (supported installation/availability), Chocolatey (third-party approved) |
| Install PowerShell command module | PowerShellGet Install-Module or PSResourceGet Install-PSResource |
| MSI installer | msiexec.exe with approved package, logging, documented properties |
| MSIX/AppX | Appx package cmdlets / deployment mechanism |
| Install Windows Server role | Get-WindowsFeature / Install-WindowsFeature (ServerManager) |
| Optional feature/capability/package | Get-WindowsOptionalFeature, Get-WindowsCapability, Get-WindowsPackage and their matching servicing commands |
| OS updates | Approved Windows Update/WSUS/servicing process |
| Installed package inventory | WinGet list, Chocolatey list (own packages), PackageManagement providers, supported uninstall registry views; scope and completeness differ |

Check installed tools and versions:

```powershell
Get-Command winget.exe,choco.exe,Get-Package,Get-InstalledModule,Get-InstalledPSResource,Get-WindowsFeature -ErrorAction SilentlyContinue |
    Select-Object Name,Source,Version
Get-Module -ListAvailable PowerShellGet,Microsoft.PowerShell.PSResourceGet,PackageManagement |
    Select-Object Name,Version,Path
Get-PackageProvider
```

WinGet is supplied through App Installer on supported systems (including supported Windows Server editions/builds such as Server 2025; do not assume availability on Server 2022/Core). Chocolatey is optional and may require organization licensing/configuration. Do not install an unknown executable or relax execution policy just because a command is absent. Use the official installation instructions, approved distribution process or offline package repository. Verify binary/source/version and package content before running elevated code.

#### 11.1.2 WinGet: search, examine, install, upgrade, remove

| Linux-like operation | WinGet |
|---|---|
| Search catalog | winget search `<query>` / --id `<ID>` --exact |
| Show metadata | winget show --id `<ID>` --exact --source `<source>` |
| List installed | winget list |
| Inspect available updates | winget upgrade (no target, list available upgrades) |
| Install one | winget install --id `<ID>` --exact --source `<source>` |
| Pin exact installer version | --version `<approved-version>` on applicable install/upgrade command |
| Upgrade one | winget upgrade --id `<ID>` --exact |
| Uninstall one | winget uninstall --id `<ID>` --exact |
| Source inventory / refresh | winget source list / winget source update |
| Export / import app list | winget export -o `<file>`, winget import -i `<reviewed-file>` |

```powershell
winget.exe --version
winget.exe source list
winget.exe search --id 7zip.7zip --exact --source winget
winget.exe show --id 7zip.7zip --exact --source winget
winget.exe list --id 7zip.7zip --exact
# Only on approved disposable VM, choose exactly one package manager for the application:
# winget.exe install --id 7zip.7zip --exact --source winget --version <approved-version>
# winget.exe upgrade --id 7zip.7zip --exact --source winget
# winget.exe uninstall --id 7zip.7zip --exact
```

Search/show access configured repository metadata; a source agreement/prompt may appear, do not accept unknown repositories blindly. The ID is an example; verify real package source, current version, publisher, scope, installer type/hash, license and required administrative rights before running. If no version is specified, selection depends on current source metadata. Prefer explicit version and reviewed interactive prompts; silent switches and source/package agreements may trigger automated installation, not an authorization mechanism. Do not run `winget upgrade --all` or import arbitrary manifests on production. WinGet launches underlying installers; a successful command alone does not guarantee application functionality. Check exit code, installed version and functional read. Uninstall only a package uniquely installed for this disposable exercise.

#### 11.1.3 Chocolatey: apt-like third-party package management

Chocolatey uses NuGet-based packages, which may contain executable PowerShell install/uninstall scripts and references to external installers. It is not preinstalled Windows capability management. To install Chocolatey itself, use the [official Chocolatey setup documentation](https://docs.chocolatey.org/en-us/choco/setup/) on a disposable approved machine, download/install through an approved distribution process, inspect the bootstrap script/package source and verify integrity as provided by publisher/organization. Do not pipe an unreviewed web response to Invoke-Expression or switch execution policy to Bypass. On managed hosts use the organization's internal repository and deployment process. Start a new shell to check availability.

For an approved local setup script, examine the file before execution. The path below is an example; obtain the installer and its expected hash through your organization’s approved distribution process.

```powershell
# $setup = 'C:\ApprovedPackages\install-chocolatey.ps1'
# Get-FileHash -LiteralPath $setup -Algorithm SHA256
# Get-AuthenticodeSignature -LiteralPath $setup
# Get-Content -LiteralPath $setup
# Only after verifying integrity, provenance, content and policy:
# & $setup
# Open new shell, then run choco.exe --version
```

A signature status is not a substitute for independently verifying an approved publisher or expected hash.

| Operation | Chocolatey CLI v2 |
|---|---|
| Version / help | choco --version; choco -?; choco `<command>` --help |
| Repositories | choco source list |
| Search approved source | choco search `<id>` --exact --source=`<approved-name>` |
| Package details | choco info `<id>` --source=`<approved-name>` |
| Local package inventory | choco list (v2 defaults to local; older versions use different flags) |
| Outdated packages | choco outdated |
| Install one | choco install `<id>` --version=`<approved-version>` --source=`<approved-name>` |
| Upgrade one | choco upgrade `<id>` (can install if missing; verify before upgrade) |
| Remove one | choco uninstall `<id>` |
| Add approved source | choco source add --name=`<name>` --source=`<reviewed-uri>` (changes client config) |
| Disable/remove source | choco source disable/remove --name=`<exact-approved-name>` |
| Log evidence | Chocolatey log/config path and installer-specific logs; protect sensitive output |

```powershell
choco.exe --version
choco.exe source list
choco.exe search 7zip.install --exact
choco.exe info 7zip.install
choco.exe list --exact 7zip.install
choco.exe outdated
# Optional approved isolated lab, only if WinGet hasn't installed the same app:
# choco.exe install 7zip.install --version=<approved-version> --source=<approved-source>
# choco.exe upgrade 7zip.install --version=<approved-version> --source=<approved-source>
# choco.exe uninstall 7zip.install
```

The chosen package may run installer scripts under administrative rights. Pin package versions, control source and installer hashes, review script content, observe license/network requirements and restore plan. Do not disable checksum verification, add insecure sources, use source URLs with plaintext credentials, or use `--force` to resolve unexamined failures. Use `--yes` only in approved unattended deployment with agreement and change plan. Capture `$LASTEXITCODE` immediately and interpret according to installed Chocolatey version/configuration; package-manager record and underlying app installation can differ. Do not assume uninstalling a package removes underlying application when uninstall support is absent. [Chocolatey command reference](https://docs.chocolatey.org/en-us/choco/commands/).

#### 11.1.4 PowerShell modules and PackageManagement

PowerShell modules install commands into the relevant module paths. `Get-Module` lists loaded modules; `Get-Module -ListAvailable` lists discoverable modules; `Get-InstalledModule` shows PowerShellGet-managed packages. They are not the same inventory. Use PowerShellGet 1.x/2.x or approved newer PSResourceGet (if installed), noting command differences.

```powershell
Get-PSRepository
Get-Module -ListAvailable -Name Pester
Get-InstalledModule -Name Pester -ErrorAction SilentlyContinue
Get-Command Find-Module,Save-Module,Install-Module,Update-Module,Uninstall-Module -Syntax
# Query an approved repository and version only; may require network:
# Find-Module -Name Pester -Repository <approved-repository> -RequiredVersion <approved-version>
# Save-Module -Name Pester -RequiredVersion <approved-version> -Repository <approved-repository> -Path <new-private-review-folder>
# Install-Module -Name Pester -RequiredVersion <approved-version> -Repository <approved-repository> -Scope CurrentUser
# Import-Module -Name Pester -RequiredVersion <approved-version>
# Get-Module Pester | Select-Object Name,Version,Path
# Uninstall-Module -Name Pester -RequiredVersion <approved-version>
```

Read the approved code/scripts before import; module discovery/import can execute initialization. CurrentUser avoids machine-wide path changes but does not bypass policies. Register-PSRepository or Register-PSResourceRepository is a configuration change; don't mark an untrusted feed as trusted to suppress prompts. Offline use Save-Module into a private staging area, verify dependencies and exact version, deploy controlled module directories to the target and verify module path and command metadata. PSResourceGet uses Find-PSResource, Save-PSResource, Install-PSResource, Get-InstalledPSResource, Update-PSResource, Uninstall-PSResource and installed repository commands. Discover version-specific syntax rather than mixing PowerShellGet flags blindly.

```powershell
Get-PackageProvider | Select-Object Name,Version
Get-PackageSource
Get-Command Get-Package,Find-Package,Install-Package,Uninstall-Package -Syntax
Get-Package | Select-Object -First 10 Name,Version,ProviderName
```

PackageManagement brokers provider-specific packages. The supported provider, its package type, source, version and installer behavior determine the operation; not a universal apt replacement. `Get-Package` may not inventory every installed application. Use the provider appropriate to the package, inspect source and policy, use specific package/version selectors, capture provider errors, verify resulting software separately.

#### 11.1.5 Windows servicing from terminal

```powershell
# Server with ServerManager tools:
# Get-WindowsFeature | Where-Object Installed
# Client/server as appropriate, elevated servicing queries:
# Get-WindowsOptionalFeature -Online | Where-Object State -eq Enabled
# Get-WindowsCapability -Online | Where-Object State -eq Installed
# Get-WindowsPackage -Online | Select-Object PackageName,PackageState
Get-HotFix | Sort-Object InstalledOn -Descending | Select-Object -First 10
Get-AppxPackage | Select-Object Name,Version
```

Get-HotFix is not an exhaustive Windows Update inventory, and Get-AppxPackage is user-scoped by default on systems with Appx module. For MSI installs use `msiexec.exe /i <approved.msi> /L*v <private-log>`, with appropriate approved properties; uninstall requires known product/installer reference and restoration plan. Avoid blindly querying `Win32_Product` as it may trigger MSI consistency/repair. For full installation, maintenance, DISM, SFC, MSI, MSIX, servicing and recovery see [01 Windows Packaging and Servicing](../../basics/docs/windows-packaging-servicing.md). These are distinct from application or PowerShell packages.

[Contents](#contents) · [Continue to Part 12](#part-12-automation-scheduled-execution-and-reliable-reports)

---

<a id="part-7-automation"></a>

## Part 12 · Automation, scheduled execution and reliable reports

Put the earlier administration operations into a reliable report with a defined identity, schedule and verification contract.

<a id="71-compare-execution-contexts"></a>

### 12.1 Compare execution contexts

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

<a id="72-run-the-report-outside-your-current-session"></a>

### 12.2 Run the report outside your current session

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

<a id="73-reproduce-a-missing-folder-and-restore-the-lab"></a>

### 12.3 Reproduce a missing folder and restore the lab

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

<a id="74-move-from-an-on-demand-run-to-a-schedule"></a>

### 12.4 Move from an on-demand run to a schedule

A **trigger** makes the job eligible. A **principal** identifies the account. An **action** specifies the executable and its input. Copying a command from your open window omits the surrounding settings.

Complete [one timed run and its cleanup](../../scheduled-tasks/docs/scheduled-tasks-complete.md). Keep the script and output directories separate. Inspect the exact account, full path, arguments, exit code and new rows. A test under a signed-in user leaves one more question for a job that must run after sign-out.

| Requirement | Check before calling it ready |
|---|---|
| Run while signed out | Approved unattended account, batch logon right, password management and applicable policy |
| Use a remote folder | Network identity from the actual sign-in method, full network path, share and file permissions |
| Run every morning | Correct time zone, missed starts, overlap behavior, deadline and fresh data within that run |
| Recover from failure | One bounded retry where repeating the work is safe, visible failure and clear ownership |

`-NonInteractive` prevents prompts. It does not grant an unattended sign-in. Test a real signed-out run separately on a private lab system. Verify the account recorded inside the report before relying on it.

<a id="75-write-the-automation-contract-before-scheduling"></a>

### 12.5 Write the automation contract before scheduling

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

### 12.6 Task Scheduler, events and access

```powershell
Get-ScheduledTask -TaskPath '\' | Select-Object TaskName,TaskPath,State
Get-WinEvent -ListLog System | Select-Object LogName,IsEnabled,RecordCount,LogMode
Get-WinEvent -FilterHashtable @{LogName='System';StartTime=(Get-Date).AddHours(-1)} -MaxEvents 5 |
    Select-Object TimeCreated,ProviderName,Id,RecordId
Get-Acl -LiteralPath $env:TEMP | Select-Object Owner,AccessToString
```

Use the actual task path with one leading/trailing backslash; root task path is a single backslash. `Get-ScheduledTaskInfo -TaskName ... -TaskPath ...` reads runtime state such as LastRunTime and LastTaskResult, not the complete definition. `Export-ScheduledTask` emits XML; register only reviewed XML with approved principal. For precise event query, use FilterHashtable (channel/provider/id/time fields) or FilterXPath; -MaxEvents bounds results, -Oldest changes ordering when appropriate, -Path reads approved EVTX/ETL rather than live channel (ETL may require -Oldest). Use ToXml for field-level interpretation. Log retention and enabled state influence results. Get-Acl reads security descriptor metadata; it does not compute every effective access decision for a user. Read [scheduled task reference](../../scheduled-tasks/docs/task-scheduler-reference.md), [log lifecycle](../../logging/docs/log-lifecycle.md) and [accounts](../../accounts/docs/accounts-complete.md).

### 12.7 Build a repeatable administration pipeline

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

#### 12.7.1 Lab: validate known records and a missing input before automation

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

Expected CL01 known zero, DC01 known 12, FS01 unknown null. Remove a row from the synthetic input and repeat; next add a duplicate CL01 record and repeat. Record exact outcomes. Do not publish report on failed validation unless the contract explicitly permits and identifies partial data. Use [the report lab](#part-12-automation-scheduled-execution-and-reliable-reports) for a separate process, [Chapter 06](../../scheduled-tasks/docs/task-scheduler-reference.md) for the recurring task, and [03.01 DSC](dsc.md) for desired-state automation instead of manually repeating configuration commands.

References: [PowerShell modules](https://learn.microsoft.com/powershell/module/), [Windows Server PowerShell](https://learn.microsoft.com/powershell/windows/get-started), [PowerShell core about topics](https://learn.microsoft.com/powershell/module/microsoft.powershell.core/about/).

Additional references: [Get-Command](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.core/get-command) · [Get-ChildItem](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.management/get-childitem) · [Get-Member](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.utility/get-member) · [Where-Object](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.core/where-object) · [ForEach-Object](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.core/foreach-object) · [Compare-Object](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.utility/compare-object) · [about character encoding](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.core/about/about_character_encoding).

[Contents](#contents) · [Continue to Part 13](#part-13-remote-work-jobs-and-execution-boundaries)

---

<a id="part-8-remote-work"></a>

## Part 13 · Remote work, jobs and execution boundaries

Only after local commands and automation are reliable, distinguish a separate process, runspace, remote session and CIM operation.

<a id="81-decide-where-a-command-runs"></a>

### 13.1 Decide where a command runs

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

<a id="82-bound-a-background-job"></a>

### 13.2 Bound a background job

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

<a id="83-compare-the-management-path"></a>

### 13.3 Compare the management path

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

<a id="84-explain-why-a-third-machine-fails"></a>

### 13.4 Explain why a third machine fails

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

<a id="85-compare-the-execution-boundaries"></a>

### 13.5 Compare the execution boundaries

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

### 13.6 Jobs, runspaces and remote sessions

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

#### 13.6.1 Job and session state lifecycle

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

A local process job should have a different PID from the parent; process separation serializes results. Use explicit arguments and verify returned values; never rely on implicit parent variable visibility. For advanced execution use [03.03 runspaces](runspaces.md). For remote execution compare endpoint name and user identity, validate host, capture errors per target and close only sessions you created. See [Chapter 14](../../remote-management/docs/remote-management.md) for listener, authentication and session configuration.

[Contents](#contents) · [Continue to Part 14](#part-14-trust-logging-testing-and-debugging)

---

<a id="part-9-trust-and-logging"></a>

## Part 14 · Trust, logging, testing and debugging

Treat scripts and their execution records as evidence. Validate known and failure cases rather than treating a successful parse as a successful operation.

<a id="91-review-a-file-before-using-it"></a>

### 14.1 Review a file before using it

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

<a id="92-find-the-right-powershell-log"></a>

### 14.2 Find the right PowerShell log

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

<a id="93-test-the-reader-against-known-answers"></a>

### 14.3 Test the reader against known answers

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

### 14.4 Development workflow, security and debugging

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

#### 14.4.1 Debugging with a known input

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

[Contents](#contents) · [Continue to Part 15](#part-15-command-families-for-windows-roles-and-diagnostic-tools)

---

## Part 15 · Command families for Windows roles and diagnostic tools

Use this reference index to identify the correct Windows module and owning chapter. The previous parts teach daily commands; the role-specific chapters teach implementation in depth.

### 15.1 Windows command families — system and local administration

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

### 15.2 Network and identity command families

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

### 15.3 Directory services, permissions and PKI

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

### 15.4 Other roles, security and automation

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

#### 15.4.1 Local HTTP, automation and role commands

On-premises HTTP clients can query an approved service endpoint. An HTTP request is not guaranteed read-only because a GET endpoint can have side effects in a misdesigned application; obtain endpoint contract first. `Invoke-WebRequest` returns response metadata/content; `Invoke-RestMethod` parses compatible response content into objects. Key options include Uri, Method, Headers, ContentType, Body, TimeoutSec and authentication parameters (edition-specific). Do not disable certificate checks, expose bearer tokens in history or send credentials to an unverified destination.

```powershell
Get-Command Invoke-WebRequest,Invoke-RestMethod -Syntax
Get-Help Invoke-RestMethod -Full
# Approved local lab endpoint only; replace with its real documented URI.
# Invoke-RestMethod -Uri 'https://app.lab.example/health' -Method Get -TimeoutSec 10
```

For IIS, virtualization, failover clustering, print, Defender and recovery, inspect available modules before executing role cmdlets. [Server roles](../../server-roles/docs/roles-operations.md), [IIS](../../server-roles/docs/iis-implementation.md), [Hyper-V](../../server-roles/docs/hyper-v.md), [clustering](../../server-roles/docs/failover-clustering.md), [security](../../security/docs/security-complete.md) and [recovery](../../recovery/docs/recovery-complete.md) own the implementation steps. Avoid making equivalent changes through multiple management surfaces at once. A role cmdlet often calls a service/API and requires its own delegated rights, even within an elevated shell.

### 15.5 Other everyday CLI tools and what to learn next

| Need | Terminal tool/cmdlet | Owning Windows lesson |
|---|---|---|
| Device/driver inventory | pnputil, driverquery, Get-PnpDevice | [02 Drivers and kernel diagnostics](../../internals/docs/kernel-drivers-memory.md) |
| Performance and memory | typeperf, logman, relog, Get-Counter, WPR/WPA | [02 Internals](../../internals/docs/internals-complete.md) |
| Service configuration | sc.exe config, New/Set-Service, failure recovery | [05 Services](../../services/docs/services-complete.md) |
| Task definition/trigger | schtasks.exe, ScheduledTasks module | [06 Task Scheduler](../../scheduled-tasks/docs/task-scheduler-reference.md) |
| Registry | reg.exe query/export/import, Get/Set-ItemProperty | [07 Registry](../../registry/docs/registry-complete.md) |
| File integrity/copy | certutil -hashfile (where supported), Get-FileHash, robocopy, fsutil, chkdsk | [08 Storage](../../storage/docs/storage-complete.md) |
| Shares / network files | net share, Get-SmbShare, Get-SmbConnection | [08 Storage](../../storage/docs/storage-complete.md) |
| DNS & DHCP server | Resolve-DnsName, DnsServer / DhcpServer cmdlets | [09 Networking](../../networking/docs/networking.md) |
| Domain and policy | nltest, dcdiag, repadmin, netdom, gpresult, AD/GPO cmdlets | [10 AD / GPO](../../active-directory/docs/active-directory-complete.md) |
| Tickets / certificates | klist, certutil, certreq, PKI cmdlets | [Authentication](../../authentication/docs/authentication-complete.md) / [AD CS](../../certificates/docs/certificates-complete.md) |
| Remote administration | Test-WSMan, New-PSSession, Invoke-Command, CIM, OpenSSH | [14 Remote management](../../remote-management/docs/remote-management.md) |
| Firewall | Get-NetFirewallRule, New-NetFirewallRule, netsh advfirewall | [09 Networking](../../networking/docs/networking.md) / [19 Security](../../security/docs/security-complete.md) |
| Event and audit | auditpol.exe, wevtutil.exe, Get-WinEvent | [17 Logging](../../logging/docs/logging.md) |
| Defender / App Control | Get-MpComputerStatus, Get-MpPreference, supported policy tools | [19 Security](../../security/docs/security-complete.md) |
| Backup / recovery | wbadmin, vssadmin, reagentc, manage-bde | [22 Recovery](../../recovery/docs/recovery-complete.md) |

Each tool needs its own deeper command grammar, authorization, state impact, options, expected output, evidence and rollback in the linked role chapter. A native utility is almost always callable from PowerShell, so "through PowerShell" does not mean every command must be replaced by a cmdlet. Learn the terminal first, then select each specialized tool for the actual task.

[Contents](#contents) · [Continue to Part 16](#part-16-investigation-practical-verification-and-continuation)

---

<a id="part-10-investigation"></a>

## Part 16 · Investigation, practical verification and continuation

Complete the course by checking real evidence at each boundary and investigating incomplete results. Separate static checks from results captured on a live Windows VM.

<a id="101-check-the-expected-sources-for-each-role"></a>

### 16.1 Check the expected sources for each role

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

<a id="102-locate-the-first-missing-result"></a>

### 16.2 Locate the first missing result

| Symptom or state | Interpretation | Next check |
|---|---|---|
| Observed | At least one matching event exists | Compare the exact test record and collected copy |
| NoEvents | No match within the chosen window | Check time, filter, retention and whether the action occurred |
| Disabled | This destination is disabled | Check the recording policy and owner |
| ChannelMissing or RoleMissing | The expected log or service was unavailable | Confirm machine, installed role and shell |

### 16.3 Language and engine learning checkpoint

Explain the difference between shell host, process and runspace; choose a different command parameter set; predict the type of emitted object; validate a script without running it; handle nonterminating and native failures; distinguish scheduled/remote/user identities; report distinct unknown status and verify a scheduled result. Revisit the [command catalog](#111-find-every-command-available-to-your-windows-installation) to apply the language to each Windows subsystem.

Official references: [PowerShell documentation](https://learn.microsoft.com/powershell/), [about topics](https://learn.microsoft.com/powershell/module/microsoft.powershell.core/about/), [parameter binding](https://learn.microsoft.com/powershell/module/microsoft.powershell.core/about/about_parameter_binding), [PowerShell SDK](https://learn.microsoft.com/powershell/scripting/developer/hosting/windows-powershell-runspace), [differences from Windows PowerShell](https://learn.microsoft.com/powershell/scripting/whats-new/differences-from-windows-powershell).

### 16.4 Terminal administration verification checklist

- Distinguish terminal, shell, command implementation, text stream and object pipeline.
- Demonstrate literal/regex search, negative filter, matching line count, match extraction and sorting/grouping without parsing a formatted table.
- Explain Windows security descriptor/SID versus chmod/chown; create, inspect and remove only disposable local identities and ACL lab data.
- Identify disk, partition, volume, filesystem and access path; never run writes on the boot/system disk.
- Explain process lifetime, CPU time vs sampled percentage, process/PID vs service identity, Windows exited process objects versus Unix zombies, and in-session job vs durable service/task.
- Open a loopback listener, correlate owning PID, close it; read current IP/interface/route/DNS state and practice reversible configuration only on lab NIC.
- Explain packet capture vs sockets vs flow/event logs and the bounded authorized Packet Monitor workflow.
- Read EVTX via Event Log APIs, follow text log, verify job output and preserve distinct missing/unknown states.
- Verify application/installer versus PowerShell module versus OS servicing packages, use exact reviewed version/source and remove only your lab app.
- Record actual Windows build/tools/versions, commands, expected and observed output, permission context, failure modes, rollback and cleanup. Static document/diagram validation is not live lab validation.


Official documentation: [Windows command reference](https://learn.microsoft.com/windows-server/administration/windows-commands/windows-commands) · [LocalAccounts](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.localaccounts/?view=powershell-5.1) · [icacls](https://learn.microsoft.com/windows-server/administration/windows-commands/icacls) · [DiskPart](https://learn.microsoft.com/windows-server/administration/windows-commands/diskpart) · [NetTCPIP](https://learn.microsoft.com/powershell/module/nettcpip/) · [Get-WinEvent](https://learn.microsoft.com/powershell/module/microsoft.powershell.diagnostics/get-winevent) · [WinGet](https://learn.microsoft.com/windows/package-manager/winget/) · [Chocolatey setup](https://docs.chocolatey.org/en-us/choco/setup/) · [PowerShellGet Install-Module](https://learn.microsoft.com/en-us/powershell/module/powershellget/install-module).

[Contents](#contents)

---

## Practice checklist

Use these milestones to check your progress after completing the numbered parts.

- **Choose the shell and find commands:** Compare engine paths and command sources. Identify which PowerShell version runs a command and where it comes from.
- **Keep objects through the pipeline:** Sort actual numbers, not display strings. Inspect object properties and preserve structured data through the pipeline.
- **Build structured results with functions:** Write a function that accepts a hashtable and returns one custom object per entry. Distinguish a missing sample from zero.
- **Work with paths, Registry and certificates:** Use the file system, Registry and certificate store providers through a common interface. Handle literal paths, CSV type conversion and encoding differences.
- **Validate input and package a command:** Write an advanced function that accepts pipeline input, validates parameter values and packages into a module. Document accepted input so future users know whether the command needs elevated access.
- **Handle errors and preview changes:** Use `-ErrorAction Stop` when a missing input makes the remaining operation invalid. Preview changes with `-WhatIf`. Capture native executable exit codes immediately.
- **Inventory local access and resources:** Inventory local accounts, groups, services, scheduled tasks, network configuration and storage on a member VM. Follow a system volume from disk number to partition and file system.
- **Remote work, sessions and the second hop:** Prepare a scoped WinRM endpoint on an authorized domain lab member. Create persistent PowerShell sessions, CIM sessions and background jobs. Understand the second hop problem and avoid wildcard TrustedHosts.
- **Parse Windows events by field name:** Query Security events by field name using a helper script. Compare 4624 logon sessions with 4688 process creation. Inspect 5136 directory changes and AD FS federation events.
- **Schedule a report and detect stale output:** Schedule a daily report using a registered task. Detect stale or incomplete output. Confirm the selected engine, working directory, time zone, profile and maximum run time.
- **Test and protect scripts:** Use Pester 5 and PSScriptAnalyzer to test and protect scripts. Verify named actor and target fields, missing process fields and alternate payloads. Sign reviewed release files with the organization's approved code-signing identity.
- **Report audit readiness on each host:** Run the audit readiness script on each authorized lab host. Interpret the report states and verify each audit source separately. Retain only authorized evidence.

---

## Advanced implementation projects

- [DSC](dsc.md): configuration source, resources, MOF, LCM, drift and modern DSC.
- [JEA](jea.md): role capability, session configuration, run-as identity, endpoint ACLs, negative controls and transcript.
- [Runspaces](runspaces.md): session state, asynchronous invocation, pool lifetime, errors, concurrency and .NET hosting.

Additional Microsoft references: [parsing](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.core/about/about_parsing?view=powershell-5.1) · [parameter binding order](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.core/about/about_parameter_binding) · [advanced parameters](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.core/about/about_functions_advanced_parameters) · [output streams](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.core/about/about_output_streams) · [scope](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.core/about/about_scopes).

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


[← 02 Windows internals](../../internals/docs/internals-complete.md) · [Course map](../../overview/docs/overview-complete.md#reading-order) · [04 Accounts and permissions →](../../accounts/docs/accounts-complete.md)

For native diagnostic tools, background performance counters, resource usage and authorizing deeper traces, see [16 Diagnostic tools](../../16-tools/README.md).
