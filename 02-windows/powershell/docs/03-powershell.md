# PowerShell and automation

Continue with the [thirteen PowerShell labs](00-index.md).

> **Status:** draft · **Last tested:** pending Windows lab · **Applies to:** Windows Server 2022 and Windows 11
>
> **Files:** [`02-windows/powershell/scripts/ChannelHealth.ps1`](https://github.com/ajettesla/infra-handbook/blob/main/02-windows/powershell/scripts/ChannelHealth.ps1)

## Goal

Work with PowerShell objects, read named XML fields and produce a daily channel report.

## Prerequisites

- 64-bit Windows PowerShell 5.1 and a test folder with restricted write access.
- [Windows lab overview](../../overview/docs/00-index.md) and [Boot and performance](../../internals/docs/02-boot-and-performance.md).

## Steps

Start as an ordinary user. Use a separate elevated session for Security, service configuration and task registration. On a member machine the first report only reads System events. The examples use Windows PowerShell syntax supported on Server 2022. Check availability before adapting them to another host.

### 1. The engine, the host and the command

Terminal provides a window. A shell interprets input. `cmd.exe` handles batch files, `powershell.exe` is Windows PowerShell 5.1 and `pwsh.exe` launches PowerShell 7 if separately installed. The engines use different .NET runtimes and separate profiles, module search paths and logging channels. Installing 7 leaves 5.1 available. Some Windows management modules require 5.1 or a compatibility session. A returned object from such a session may have properties but no live methods.

```powershell
$PSVersionTable
[Environment]::Is64BitProcess
$PROFILE
$env:PSModulePath -split ';'
Get-Command -Name Get-Service -All
Get-Command -Noun '*Event*'
Get-Help Get-WinEvent -Examples
Get-Module -ListAvailable | Sort-Object Name | Select-Object Name, Version, Path
```

Use `Get-Command` to check the source before trusting a name. Aliases and functions can hide another command. Use module-qualified names such as `Microsoft.PowerShell.Management\Get-Service` in ambiguous cases. Help files may be incomplete offline. `Get-Command Get-WinEvent -Syntax` shows valid parameter combinations without downloading help. Square brackets in help usually indicate an optional element. Separate syntax lines describe different sets of compatible arguments.

### 2. Work with objects

A pipeline passes objects, each with named properties and sometimes callable methods. The next command can accept a whole object or a matching property if its parameters allow that. Text from a native executable is usually a stream of strings. Sorting text containing “100” and “20” can produce a different order from sorting integers.

```powershell
$services = @(Get-Service)
$services[0] | Get-Member
$services.Count
$services | Group-Object Status | Select-Object Name, Count
$services | Where-Object { $_.Status -eq 'Running' } |
    Sort-Object DisplayName | Select-Object -First 8 Name, DisplayName, Status

Get-Process | Sort-Object WorkingSet64 -Descending |
    Select-Object -First 5 Name, Id,
        @{Name='WorkingMiB';Expression={[math]::Round($_.WorkingSet64 / 1048576, 1)}}
```

`@(...)` forces an array even with zero or one result. Indexes begin at zero. `$_` is the current pipeline item inside the script block. The hash table `@{...}` pairs keys with values. In the last command it defines a calculated column. `1MB` in PowerShell equals 1,048,576 bytes. Put `Format-Table` at the display end. Sending formatted output to CSV exports formatting instructions instead of the original properties.

```powershell
$name = 'System'
'Literal $name'
"Expanded $name on $env:COMPUTERNAME"
$ids = 41, 1074, 6008
$channels = @('System','Application')
foreach ($channel in $channels) {
    $log = Get-WinEvent -ListLog $channel
    if ($log.IsEnabled -and $log.RecordCount -gt 0) {
        [pscustomobject]@{Channel=$channel; Records=$log.RecordCount}
    }
}
```

Use `-eq` for equality, `-like` for wildcards, `-match` for regular expressions, `-in` for membership, `-and` for both and `-or` for either. Normal string comparisons ignore case. `-ceq` compares case. Use `$null -eq $value` to avoid array comparison surprises. `if ($value)` also treats zero and an empty string as false. For logs that can erase a meaningful status code.

### 3. Paths, providers and data files

PowerShell providers expose data stores as drives. `C:` belongs to the file system. `HKLM:` and `HKCU:` are Registry views. `Cert:` holds certificates. `Env:` exposes variables of this process. A path under `HKCU:` or `$HOME` can point somewhere different in a scheduled task.

```powershell
Get-PSDrive
$folder = Join-Path $HOME 'WinLabReports'
New-Item -ItemType Directory -Path $folder -Force | Out-Null
$file = Join-Path $folder 'services.csv'
Get-CimInstance Win32_Service |
    Select-Object Name, StartMode, State, StartName |
    Export-Csv -LiteralPath $file -NoTypeInformation -Encoding UTF8
$rows = Import-Csv -LiteralPath $file
$rows | Where-Object { $_.StartMode -eq 'Auto' -and $_.State -ne 'Running' }
$rows | Select-Object -First 2 | ConvertTo-Json -Depth 4
```

Use `-LiteralPath` for paths containing brackets. CSV preserves flat fields as text. Use `[int]` or `[datetime]` when importing values for calculations. JSON handles nested records but requires adequate depth. Windows PowerShell and 7 have different encoding defaults. Verify accented names and non-English paths after export. An automatic service may legitimately stop when idle. Check its trigger and System events.

### 4. Errors, scope and controlled changes

A command can write a nonterminating error and continue. `-ErrorAction Stop` makes it catchable. Native programs usually require checking `$LASTEXITCODE` immediately. For example `robocopy` uses some nonzero success codes. Read the program's own exit-code table.

```powershell
function Get-LabChannel {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string[]]$Name
    )
    foreach ($item in $Name) {
        try {
            $c = Get-WinEvent -ListLog $item -ErrorAction Stop
            [pscustomobject]@{
                Channel = $item
                Enabled = $c.IsEnabled
                Records = $c.RecordCount
                Error   = $null
            }
        } catch {
            [pscustomobject]@{
                Channel = $item
                Enabled = $null
                Records = $null
                Error   = $_.Exception.Message
            }
        }
    }
}
Get-LabChannel -Name 'System','Application','Lab-Does-Not-Exist'
```

The last result must carry an error. A monitoring script that reports zero for an unreadable log makes collection failure look like inactivity. Variables created inside a function normally belong to that function. Commands that produce output contribute to its return stream unless captured. Use `Write-Verbose` for progress and objects for results.

```powershell
function New-LabReportDirectory {
    [CmdletBinding(SupportsShouldProcess)]
    param([Parameter(Mandatory)][string]$Path)
    if (Test-Path -LiteralPath $Path -PathType Container) { return }
    if ($PSCmdlet.ShouldProcess($Path,'Create report directory')) {
        New-Item -ItemType Directory -Path $Path -ErrorAction Stop
    }
}
New-LabReportDirectory -Path (Join-Path $HOME 'PracticeReports') -WhatIf
```

`-WhatIf` previews changes only when a command honors it. Repeatable automation checks the existing state, changes only what differs and verifies the result. `Set-StrictMode -Version Latest` in a script can catch missing variables, but test it with optional XML fields. Review downloaded code, signatures (`Get-AuthenticodeSignature`) and source. Execution policy controls how scripts load. It is not a complete security boundary. Inspect `Get-ExecutionPolicy -List` and follow the organization's signing policy.

### 5. Retrieve structured security events

Enable 4624 collection using [destination logon auditing](../../logging/docs/README.md#67-ntlm-kerberos-and-logon-results). In an elevated session on the **destination**, select a short interval after a successful test logon. This technique uses XML field names so a new field inserted in a later event version does not shift every result.

```powershell
$filter = @{
    LogName='Security'
    ProviderName='Microsoft-Windows-Security-Auditing'
    Id=4624
    StartTime=(Get-Date).AddHours(-2)
}
$events = Get-WinEvent -FilterHashtable $filter -MaxEvents 25 -ErrorAction Stop
foreach ($event in $events) {
    [xml]$doc = $event.ToXml()
    $data = @{}
    foreach ($field in $doc.Event.EventData.Data) {
        $data[$field.GetAttribute('Name')] = $field.InnerText
    }
    [pscustomobject]@{
        Utc=$event.TimeCreated.ToUniversalTime().ToString('o')
        HostName=$event.MachineName
        Record=$event.RecordId
        Version=$event.Version
        Account=$data.TargetUserName
        Domain=$data.TargetDomainName
        Session=$data.TargetLogonId
        LogonType=$data.LogonType
        Package=$data.AuthenticationPackageName
        Ip=$data.IpAddress
    }
}
```

A “no matching events” error requires a different response from “access denied”. Examine one `$events[0].ToXml()` before adapting this to a new provider. Some use `UserData` with nested XML. Repeated names would overwrite earlier values in this simple hash table. Keep raw events. Use `Get-WinEvent -Path 'C:\Evidence\sample.evtx' -MaxEvents 5` for an exported file.

### 6. Write a scheduled report

On FS01 create `C:\LabScripts` writable only by trusted administrators and SYSTEM. Give the ordinary task identity read and execute rights. Create a separate `C:\LabReports` and allow that identity to create reports. Verify both folders in Properties → Security → Advanced, including inherited write permissions. Save the report script as `C:\LabScripts\ChannelHealth.ps1`.

Copy `02-windows/powershell/scripts/ChannelHealth.ps1` into the script directory. It checks the System and Application channels, writes a timestamped CSV and verifies both rows before returning an exit code.

Run the script in a child process so `exit` returns to your current prompt.

```powershell
$engine = "$env:SystemRoot\System32\WindowsPowerShell\v1.0\powershell.exe"
& $engine -NoProfile -NonInteractive -File C:\LabScripts\ChannelHealth.ps1
$LASTEXITCODE
Get-ChildItem C:\LabReports | Sort-Object LastWriteTime -Descending |
    Select-Object -First 2
```

The call operator `&` launches an executable whose path is held in a variable. A successful run creates a two-row report. Test a missing output directory to verify exit 1. Follow the [scheduler exercise](../../scheduled-tasks/docs/01-task-history.md) for the separate one-time trial. Restrict access to error logs, define a retention period and ensure a task cannot edit the script it runs.

### 7. Remote work and logging

```powershell
# After domain remoting has been configured on FS01
$s = New-PSSession -ComputerName 'FS01.lab.example' -Authentication Kerberos
try {
    Invoke-Command -Session $s -ScriptBlock {
        [pscustomobject]@{Computer=$env:COMPUTERNAME; User=(whoami.exe)}
        Get-Service -Name EventLog
    }
} finally {
    Remove-PSSession -Session $s
}
```

An interactive session uses `Enter-PSSession`. `Invoke-Command` can run a script block on several machines. A persistent session retains state between commands. Use `param(...)` with `-ArgumentList` to pass values deliberately. Returned remote objects are often serialized [converted to data for transport]. An outbound connection from FS01 to a third machine may lack delegated credentials. See [Remote management](../../remote-management/docs/11-remote-management.md).

In Group Policy → Computer Configuration → Administrative Templates → Windows Components → Windows PowerShell, configure **Turn on PowerShell Script Block Logging** and **Turn on Module Logging**. Select a module such as `Microsoft.PowerShell.Management` in the module name list. Apply policy and open a new 5.1 process. Run `Get-Service -Name EventLog` and `Write-Output 'LAB-PS-042'`. Examine 4103 module details and 4104 script text in `Microsoft-Windows-PowerShell/Operational`. A large block can span several records. Reassemble by host, ScriptBlockId and MessageNumber, then compare MessageTotal. Script text alone does not prove each branch ran.

For PowerShell 7 verify `PowerShellCore/Operational`, the registered provider and the matching PowerShell Core templates or configuration for that installation. Test `pwsh.exe` separately. Invocation start and stop logging adds volume. Transcription writes a text record of console activity to a configured directory. It differs from structured events. Never use a shared folder where users can read or alter other people's transcripts. Script text, arguments and output can contain secrets. Use protected storage, narrow access and retention, and evaluate Protected Event Logging with a tested decryption process.

## Verify

Compare two CSV rows and the exit code, then test an invalid output path under the same identity.

## Troubleshooting

| Symptom | Likely cause | Fix |
|---|---|---|
| CSV contains formatting data | Formatting occurred before export | Pipe the original objects into Export-Csv. |
| 4104 appears in another channel | Different PowerShell engine | Identify the executable and check its own policy and log. |

## References

- Continue with [First Windows event](../../logging/docs/README.md#21-find-your-first-windows-event) and [audit policy](../../logging/docs/README.md#31-decide-which-actions-to-audit).
- [about_Pipelines - PowerShell](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.core/about/about_pipelines?view=powershell-7.4) · Microsoft
- [Differences between Windows PowerShell 5.1 and PowerShell 7.x - PowerShell](https://learn.microsoft.com/en-us/powershell/scripting/whats-new/differences-from-windows-powershell?view=powershell-7.4) · Microsoft
- [about_Logging_Windows - PowerShell](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.core/about/about_logging_windows) · Microsoft
- [Get-WinEvent (Microsoft.PowerShell.Diagnostics) - PowerShell](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.diagnostics/get-winevent) · Microsoft
- [Register-ScheduledTask (ScheduledTasks)](https://learn.microsoft.com/en-us/powershell/module/scheduledtasks/register-scheduledtask?view=windowsserver2025-ps) · Microsoft
- [about_Remote_Troubleshooting - PowerShell](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.core/about/about_remote_troubleshooting) · Microsoft
- [about_Execution_Policies - PowerShell](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.core/about/about_execution_policies?view=powershell-7) · Microsoft
- [about_Logging - PowerShell](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.core/about/about_logging?view=powershell-5.1) · Microsoft
- [about_CommonParameters - PowerShell](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.core/about/about_commonparameters?view=powershell-7) · Microsoft
- [Command line process auditing](https://learn.microsoft.com/en-us/windows-server/identity/ad-ds/manage/component-updates/command-line-process-auditing) · Microsoft
