# Task Scheduler from a saved definition to a verified report

At 09:05 Mina finds a report in the shared folder. Task Scheduler shows a successful run. The report contains yesterday's figures. Where did today's work stop?

A **scheduled task** [instructions Windows saves for running a program] separates the time of a request from the work itself. This lab follows one local report from its definition to the two rows it must produce.

| Part | Question | Result |
|---|---|---|
| [1 · Read](#part-1-read-a-task) | What has Windows agreed to run? | Identify the account, schedule and action |
| [2 · Prepare](#part-2-prepare-the-report) | Can the intended user run the script? | Make a known good file and reject a stale one |
| [3 · Record](#part-3-choose-what-to-record) | Where will the evidence appear? | Check history and optional Security auditing |
| [4 · Schedule](#part-4-register-and-run) | Did the task run by itself? | Compare the saved definition with a timed run |
| [5 · Investigate](#part-5-verify-one-run) | Does this file belong to this run? | Compare the clock, account, source records and contents |
| [6 · Restore](#part-6-troubleshoot-and-restore) | How do I repeat or undo the exercise? | Verify a repair and leave the machine as found |

Use an isolated Windows 11 or Server 2022 member computer. Open 64-bit Windows PowerShell 5.1. Keep the same ordinary lab user and window through Parts 2, 4 and 5. Use a separate administrator window for Part 3. If your policy forbids registration, complete the file checks and use an approved existing task for inspection only.

## Part 1 Read a task

### 1.1 Separate the definition from each run

Open `taskschd.msc` on a desktop. Pick a task you may inspect under **Task Scheduler Library**. Leave its settings unchanged.

| Tab | Meaning | Possible surprise |
|---|---|---|
| General | Principal [identity used for the work] and rights | The author who saved the task may be another person |
| Triggers | Events that make the task eligible | A time can pass while the computer sleeps |
| Actions | Program, arguments and starting folder | A relative path can point to a different folder |
| Conditions | Requirements such as power, network or idle time | Battery power may prevent a start |
| Settings | Missed starts, time limit, retry and overlap rules | A previous run can prevent another instance [one execution] |
| History | Recorded activity, when enabled | A previously disabled history has no earlier entries to recover |

A daily trigger follows a schedule. A boot trigger follows system startup. A logon trigger follows a user sign-in. An event trigger uses a log query. Test an event query against a saved record first. Avoid any condition that the task's own output can repeatedly trigger.

```mermaid
flowchart TD
    A["Time or event"] --> B{"Eligible now?"}
    B -->|No| C["Check conditions and missed starts"]
    B -->|Yes| D{"Account and action available?"}
    D -->|No| E["Check sign-in and paths"]
    D -->|Yes| F["Program runs"]
    F --> G{"Exit code successful?"}
    G -->|No| H["Read program error"]
    G -->|Yes| I{"Fresh and complete result?"}
    I -->|No| J["Check destination and content"]
    I -->|Yes| K["Compare run history"]
```

### 1.2 Pick the identity first

Start with **Run only when user is logged on**. This uses an existing interactive session [the user's signed-in desktop]. The exercise will fail if you sign out before the trigger.

An unattended job needs a supported sign-in method. A password-backed task can fail after a password change. Service for User (S4U) stores no password and cannot access network resources or encrypted files. For a domain workload, check whether a managed service account fits the program. Confirm **Log on as a batch job** and any deny policy when using batch sign-in.

Use full paths, including for network shares. A drive mapped in your desktop session may be absent in another session. Keep passwords out of arguments and exported task definitions.

[Microsoft Task Scheduler](https://learn.microsoft.com/en-us/windows/win32/taskschd/task-scheduler-start-page) · [Account logon types](https://learn.microsoft.com/en-us/windows/win32/taskschd/taskschedulerschema-logontype-simpletype) · [Overlap settings](https://learn.microsoft.com/en-us/windows/win32/taskschd/tasksettings-multipleinstances)

## Part 2 Prepare the report

### 2.1 Keep code and results separate

Download the handbook and open its top folder. Review the two scripts before use. Follow your organization's script policy.

- [ChannelHealth.ps1](https://github.com/ajettesla/infra-handbook/blob/main/02-windows/powershell/scripts/ChannelHealth.ps1) reads the **System** and **Application** logs. It writes one CSV [table stored as text] per run. It never exports message text.
- [Test-ChannelReport.ps1](https://github.com/ajettesla/infra-handbook/blob/main/02-windows/scheduled-tasks/scripts/Test-ChannelReport.ps1) reads one file. It checks the recorded time, expected account and computer, row names, basic values and filename.

On this private lab, the task runs under the same ordinary user who owns the files. Keep **Run with highest privileges** off. For a shared deployment, use a protected code directory such as `C:\LabScripts`. Only trusted maintainers should write there. Give the task account read and execute rights. Grant the required output rights separately on a private folder such as `C:\LabReports`. Review inherited rights on both.

In the ordinary window, create a unique output directory. The script stays in its original location. Keep the handbook in a local folder with no other writers.

```powershell
$scriptPath = (Resolve-Path -LiteralPath '.\02-windows\powershell\scripts\ChannelHealth.ps1' -ErrorAction Stop).Path
$checker = (Resolve-Path -LiteralPath '.\02-windows\scheduled-tasks\scripts\Test-ChannelReport.ps1' -ErrorAction Stop).Path
$engine = "$env:SystemRoot\System32\WindowsPowerShell\v1.0\powershell.exe"
$identity = [Security.Principal.WindowsIdentity]::GetCurrent().Name
$tag = [guid]::NewGuid().ToString('N')
$taskName = "LabChannelHealth-$tag"
$outDir = Join-Path $env:LOCALAPPDATA $taskName
$null = New-Item -ItemType Directory -Path $outDir -ErrorAction Stop
$taskName
$outDir
$identity
```

Write down the exact name and directory privately for cleanup. A different name on each attempt protects existing tasks.

### 2.2 Prove the script works on its own

Run the program in a separate PowerShell process. The report script exits with a numeric result. Save that number before running any other program.

```powershell
$begin = [DateTimeOffset]::UtcNow
& $engine -NoProfile -NonInteractive -File $scriptPath -OutputDirectory $outDir
$code = $LASTEXITCODE
$end = [DateTimeOffset]::UtcNow
if ($code -ne 0) { throw "Standalone script failed with exit $code" }
$first = @(Get-ChildItem -LiteralPath $outDir -File -Filter '*.csv')
if ($first.Count -ne 1) { throw 'Expected a single standalone report' }
& $checker -LiteralPath $first[0].FullName -Since $begin -Until $end -ExpectedIdentity $identity
Import-Csv -LiteralPath $first[0].FullName | Select-Object Computer, Identity, Channel, Enabled, Count
```

Illustrative output from the last command

```text
Computer Identity  Channel     Enabled Count
-------- --------  -------     ------- -----
CL01     LAB\Mina  System      True    831
CL01     LAB\Mina  Application True    312
```

Expect `Matched` and two distinct channels. Counts change. An enabled channel can be empty. UTC [a shared time standard] avoids confusion across local time zones. The filename and both rows use the same start time.

Try a deliberate mismatch without changing the clock. Check the same file against tomorrow's time window.

```powershell
& $checker -LiteralPath $first[0].FullName -Since $end.AddDays(1) -Until $end.AddDays(2) -ExpectedIdentity $identity
```

Expect the error `Report timestamp outside the requested run`. Continue only after the original check passes and this one fails. The valid file is now the old report that the scheduled run must replace with a new result.

## Part 3 Choose what to record

### 3.1 Inspect existing recording settings

In the administrator window, before registration, inspect two independent sources.

```powershell
$history = 'Microsoft-Windows-TaskScheduler/Operational'
$historyBefore = (Get-WinEvent -ListLog $history -ErrorAction Stop).IsEnabled
$historyBefore
auditpol.exe /get /subcategory:"Other Object Access Events"
$from = Get-Date
```

Record the history setting and both audit flags. On a localized system find the matching name with `auditpol.exe /list /subcategory:*`. Preserve this window for Part 6.

| Source | When to use it | What must be active before the test |
|---|---|---|
| TaskScheduler/Operational | Follow registration and individual action runs | Enable All Tasks History or enable this channel |
| Windows Security | Attribute changes to a user or service | Advanced Audit Policy → Object Access → Audit Other Object Access Events → Success |
| Report directory | Check the actual output | Program has permission to create files and read the result |

### 3.2 Enable missing evidence only in a local trial

History affects every task on this computer. Task definitions can include sensitive arguments. Keep logs private. On managed computers request the change from the [policy owner](../../logging/docs/README.md#33-apply-one-domain-audit-policy).

On a private, locally managed lab, run only the lines needed for missing settings. Record what you changed.

```powershell
if (!$historyBefore) { wevtutil.exe sl $history /e:true }
Get-WinEvent -ListLog $history | Select-Object LogName, IsEnabled
# Only if success was previously off and the local trial is authorized
auditpol.exe /set /subcategory:"Other Object Access Events" /success:enable
auditpol.exe /get /subcategory:"Other Object Access Events"
```

Expect `IsEnabled=True` and success auditing. Leave failure auditing as found. Older activity cannot be reconstructed by enabling a log later.

[Audit Other Object Access Events](https://learn.microsoft.com/en-us/previous-versions/windows/it-pro/windows-10/security/threat-protection/auditing/audit-other-object-access-events) · [Windows log controls](https://learn.microsoft.com/en-us/windows-server/administration/windows-commands/wevtutil)

## Part 4 Register and run

### 4.1 Prepare one timed request

Return to the ordinary window. Keep the machine awake and plugged in. Review these values before registering. Choose a quiet time when the current user will stay signed in.

```powershell
$arguments = '-NoProfile -NonInteractive -File "{0}" -OutputDirectory "{1}"' -f $scriptPath,$outDir
$action = New-ScheduledTaskAction -Execute $engine -Argument $arguments -WorkingDirectory (Split-Path $scriptPath)
$principal = New-ScheduledTaskPrincipal -UserId $identity -LogonType Interactive -RunLevel Limited
$settings = New-ScheduledTaskSettingsSet -MultipleInstances IgnoreNew -ExecutionTimeLimit (New-TimeSpan -Minutes 5)
$action | Select-Object Execute, Arguments, WorkingDirectory
```

`-NoProfile` skips user startup scripts. `-NonInteractive` prevents the program from waiting for answers. `IgnoreNew` skips a new request while an earlier instance runs. The time limit bounds one attempt.

For the graphical equivalent, use **Create Task**. Map the executable, argument string and working directory to **Program/script**, **Add arguments** and **Start in**. A repeating report could use **Daily at 09:00**. Decide whether to catch up a missed start, retry failures or skip overlapping runs. Use only the one-time registration below for this exercise.

### 4.2 Save and check the definition

```powershell
$registeredAt = [DateTimeOffset]::UtcNow
$due = (Get-Date).AddMinutes(3)
$trigger = New-ScheduledTaskTrigger -Once -At $due
$definition = @{
    TaskName = $taskName
    TaskPath = '\'
    Action = $action
    Principal = $principal
    Trigger = $trigger
    Settings = $settings
}
$created = Register-ScheduledTask @definition -ErrorAction Stop
$task = Get-ScheduledTask -TaskPath '\' -TaskName $taskName -ErrorAction Stop
$task | Get-ScheduledTaskInfo | Select-Object LastRunTime, NextRunTime, LastTaskResult
[xml]$saved = Export-ScheduledTask -TaskPath '\' -TaskName $taskName
$saved.Task.Principals.Principal | Select-Object UserId, LogonType, RunLevel
$saved.Task.Triggers.ChildNodes | Select-Object LocalName, StartBoundary, Enabled
$saved.Task.Actions.Exec | Select-Object Command, Arguments, WorkingDirectory
```

Expect the next local start about three minutes ahead. XML [text with named elements] reveals what was saved. Compare the full path, quotes and account. Windows may store the account as a numeric security identifier. Check `whoami.exe /user` for comparison.

If registration fails, stop. Do not replace a task, switch to SYSTEM or raise the run level. Keep the error. Clean up the trial files and restore any settings.

Wait for the chosen time **without clicking Run**. A manual launch would answer a different question.

[Task principal](https://learn.microsoft.com/en-us/powershell/module/scheduledtasks/new-scheduledtaskprincipal) · [Action](https://learn.microsoft.com/en-us/powershell/module/scheduledtasks/new-scheduledtaskaction) · [Trigger](https://learn.microsoft.com/en-us/powershell/module/scheduledtasks/new-scheduledtasktrigger) · [Registration](https://learn.microsoft.com/en-us/powershell/module/scheduledtasks/register-scheduledtask)

## Part 5 Verify one run

### 5.1 Match the output to the time window

After the due time, run this check in the ordinary window. If the task still shows Running, wait for completion and check again. Do not start another instance.

```powershell
$task = Get-ScheduledTask -TaskPath '\' -TaskName $taskName -ErrorAction Stop
$info = Get-ScheduledTaskInfo -InputObject $task
$info | Select-Object LastRunTime, LastTaskResult, NumberOfMissedRuns
if ($task.State -in 'Running','Queued' -or $info.LastRunTime -lt $due.AddSeconds(-1)) {
    throw 'No completed run for this trigger yet'
}
if ($info.LastTaskResult -ne 0) { throw "Check result $($info.LastTaskResult) before accepting output" }
$new = @(Get-ChildItem -LiteralPath $outDir -File -Filter '*.csv' |
    Where-Object { $_.FullName -ne $first[0].FullName })
if ($new.Count -ne 1) { throw 'Expected exactly one additional file' }
$window = ([DateTimeOffset]$info.LastRunTime).AddSeconds(-1)
& $checker -LiteralPath $new[0].FullName -Since $window -Until ([DateTimeOffset]::UtcNow) -ExpectedIdentity $identity
```

The one-second margin accounts for time displayed in whole seconds. This exercise assumes one scheduled run, a stable clock and no other writers. If two new reports appear, inspect both. Picking the newest can hide an unexpected retry.

A result of zero means this action reported success. The checker adds evidence about the file. Neither proves which trigger fired. A copied or edited CSV is also possible. Compare the history next.

### 5.2 Read the exact task path in the logs

Copy only the task name printed in Part 2 into the administrator window when prompted. Keep the initial `$from` and `$history` values. The root task path starts with one backslash.

```powershell
$fullName = '\' + (Read-Host 'Paste the LabChannelHealth name without a leading slash')
function Find-LabTaskEvent {
    param([hashtable]$Filter)
    try {
        $records = Get-WinEvent -FilterHashtable $Filter -ErrorAction Stop
    } catch {
        if ($_.FullyQualifiedErrorId -match '^NoMatchingEventsFound') { return }
        throw
    }
    foreach ($record in $records) {
        [xml]$doc = $record.ToXml()
        $fields = @{}
        foreach ($node in $doc.SelectNodes("//*[local-name()='EventData']/*[local-name()='Data']")) {
            $fields[$node.GetAttribute('Name')] = $node.InnerText
        }
        if ($fields['TaskName'] -ne $fullName) { continue }
        $instance = $fields['TaskInstanceId']
        if (!$instance) { $instance = $fields['InstanceId'] }
        [pscustomobject]@{
            Time = $record.TimeCreated
            Log = $record.LogName
            Event = $record.Id
            Record = $record.RecordId
            Instance = $instance
            Result = $fields['ResultCode']
        }
    }
}
Find-LabTaskEvent @{LogName=$history; StartTime=$from} | Sort-Object Time
Find-LabTaskEvent @{LogName='Security'; Id=4698,4699,4700,4701,4702; StartTime=$from} | Sort-Object Time
```

Use a short window on the lab host. The query compares named XML fields to avoid searching translated message text. If the local provider uses another layout, inspect **Details → XML** and compare its actual fields.

| Stage | Possible record | What to compare |
|---|---|---|
| Task saved | Security 4698 and Operational 106 | Subject who registered it, task path, saved action and principal |
| Definition changed | Security 4702 | Updated XML, account, action and trigger |
| Enabled or disabled | Security 4700 or 4701 | Direction of the change and subject |
| Task started | Operational 100 | Path, run identity and instance identifier |
| Program began and finished | Operational 200 and 201 | Same instance, action and result code where present |
| Task finished | Operational 102 | Same instance and completion time |
| Registration removed | Security 4699 | Deleting subject and exact path |

Use the trigger message and time to distinguish a timed request from a manual one. Record numbers identify entries within a log. They do not connect two logs. Some entries have no instance field. Keep them separate when the link is uncertain.

[Microsoft creation event 4698](https://learn.microsoft.com/en-us/previous-versions/windows/it-pro/windows-10/security/threat-protection/auditing/event-4698) · [Definition and execution evidence](../../logging/docs/README.md#620-scheduled-task-changes-and-execution)

### 5.3 Compare with a manual launch

After verifying the timed run, save the existing filenames and last start. In the ordinary window run `Start-ScheduledTask -TaskPath '\' -TaskName $taskName` once. The command requests a start and can return before completion.

Wait for a new last start and a completed state. Verify a third file against the new start time using the checker. For this comparison, exclude **both** earlier files. Rerun the two Part 5.2 queries. Expect a new run identifier where available. Starting an existing task requires no new 4698.

To practise change tracking, use only this disposable task. In its **Triggers** tab, move the time to tomorrow, apply and check 4702. Restore the original trigger, then disable and enable once. Check 4701 and 4700. Delete the task in Part 6 before leaving the lab.

## Part 6 Troubleshoot and restore

### 6.1 Find the first missing result

| Symptom | Check first | Next action |
|---|---|---|
| Task saved, no start | Trigger, enabled state, local time and signed-in user | Inspect battery, idle and sleep conditions |
| Manual run works, automatic run missing | Trigger history and missed runs | Compare the scheduled time and overlap rule |
| Action never opens | Absolute path, quotes, directory and account rights | Run the same action with the same account |
| Action starts, no report | Output folder, write rights and exit code | Reproduce outside the scheduler with the same arguments |
| Two rows, checker rejects file | Exact channel names, identity, computer and UTC stamp | Check duplicate channels or mixed runs |
| History exists, Security is empty | Active audit policy at registration time | Compare a later approved definition change |
| File exists, no matching run | Standalone report or old output | Compare the embedded time and previous list of files |

For a safe failure test, run the standalone script with `-OutputDirectory` pointing to an unused, nonexistent subfolder. Expect exit code 1 and no new report. Keep the real output folder unchanged.

### 6.2 Remove only this registration

In the ordinary shell confirm that the saved action points to your unique lab directory. Skip this step if registration failed.

```powershell
$owned = Get-ScheduledTask -TaskPath '\' -TaskName $taskName -ErrorAction Stop
if ($owned.State -in 'Running','Queued') { throw 'Wait for the active run' }
if ($taskName -ne "LabChannelHealth-$tag" -or $owned.Actions.Count -ne 1 -or
    $owned.Actions[0].Execute -ne $engine -or $owned.Actions[0].Arguments -ne $arguments) {
    throw 'Definition changed. Review the task before removal'
}
Unregister-ScheduledTask -TaskPath '\' -TaskName $taskName -Confirm
Get-ScheduledTask -TaskPath '\' | Where-Object TaskName -eq $taskName
Get-ChildItem -LiteralPath $outDir -Force
```

Confirm only the expected name. The follow-up lookup should return no task. In the administrator window, repeat the Security query and check for 4699. Retain required evidence privately. Remove only the CSV files created here and the empty directory. Leave unrelated files alone.

### 6.3 Restore logging and check your diagnosis

If you enabled success auditing solely for this lab, run `auditpol.exe /set /subcategory:"Other Object Access Events" /success:disable`. If history was initially off and you enabled it, run `wevtutil.exe sl $history /e:false`. Repeat the starting checks. Do not clear either log.

**What did Mina miss?** A successful status and an existing file can describe different runs. Compare the scheduled window, run identifier, file timestamp, account, machine and both expected rows before accepting today's result.

**What if the report is correct but 4698 is absent today?** The definition may have been saved earlier. Search for today’s execution separately.

**Test scope.** The [Windows example test](https://github.com/ajettesla/infra-handbook/blob/main/02-windows/scheduled-tasks/scripts/Test-ReportExamples.ps1) runs the local report, checks a valid file and eight invalid samples, and prepares a task in memory. Registration, timed execution, audit policy changes and cleanup require a separate interactive lab.

[Microsoft troubleshooting](https://learn.microsoft.com/en-us/troubleshoot/windows-server/system-management-components/troubleshoot-scheduled-tasks-not-running) · [Task information](https://learn.microsoft.com/en-us/powershell/module/scheduledtasks/get-scheduledtaskinfo) · [Task removal](https://learn.microsoft.com/en-us/powershell/module/scheduledtasks/unregister-scheduledtask) · [Windows course map](../../overview/docs/01-course-map.md)
