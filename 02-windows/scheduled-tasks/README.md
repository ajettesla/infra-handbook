# Windows Scheduled Tasks

**Status:** draft · **Applies to:** Windows Server 2022 and Windows 11

## Goal

Understand scheduled task creation, execution, history and cleanup. Compare task registration, actual execution and output files.

## Contents

| Part | Question | Practice |
|---|---|---|
| [1 · Task history](#part-1-task-history) | What does the task history show? | Compare task registration, actual execution and a fresh output file |
| [2 · Execution context](#part-2-execution-context) | Under what identity does the task run? | Compare the saved definition with the output identity and timestamp |
| [3 · Create and run a task](#part-3-create-and-run-a-task) | How do I create a task that runs silently? | Write a task, run it manually, then as a scheduled job |
| [4 · Troubleshoot](#part-4-troubleshoot) | Why is the task not running or producing output? | Diagnose common failures and restore the lab |

## Part 1 Task history

### 1.1 Read the task history

The task history records registration, triggers, runs and actions. Use the Task Scheduler interface or PowerShell to inspect it.

```powershell
# Show all tasks and their last run time
Get-ScheduledTask | Select-Object TaskName, State, LastRunTime, NextRunTime

# Show detailed history for one task
$task = 'Test-Task'
Get-ScheduledTaskInfo -TaskName $task | Select-Object TaskName, LastRunTime, LastTaskResult, ReadyTime, Comments
```

### 1.2 Compare task registration, actual execution and a fresh output file

```powershell
# Register a simple test task
$action = New-ScheduledTaskAction -Execute 'powershell.exe' -Argument '-Command "Write-Output '"'"'Task ran at: $ (Get-Date)"'"'"}'
$trigger = New-ScheduledTaskTrigger -AtStartup
$principal = New-ScheduledTaskPrincipal -UserId "SYSTEM" -LogonType ServiceAccount -RunLevel Highest
Register-ScheduledTask -TaskName 'Test-Task' -Action $action -Trigger $trigger -Principal $principal -Description 'Lab test task'

# Read the history
Get-ScheduledTaskInfo -TaskName 'Test-Task' | Select-Object TaskName, LastRunTime, LastTaskResult

# Find the output file created by the task
Get-ChildItem -Path 'C:\Lab\Reports' -Filter '*.txt' -ErrorAction Stop
```

### 1.3 Restore the lab

```powershell
Unregister-ScheduledTask -TaskName 'Test-Task' -Confirm:$false -ErrorAction Stop
```

## Part 2 Execution context

### 2.1 Compare the saved definition with the output identity and timestamp

```powershell
$task = 'Test-Task'
$definition = Get-ScheduledTask -TaskName $task
$runIdentity = $definition.Principals[0].UserId
$runLevel = $definition.Principals[0].RunLevel

# Check the actual identity that ran the task
$history = Get-ScheduledTaskInfo -TaskName $task
Write-Host "Defined as: $($runIdentity) with $($runLevel) rights"
Write-Host "Last ran at: $($history.LastRunTime)"
Write-Host "Last result: $($history.LastTaskResult)"
```

## Part 3 Create and run a task

### 3.1 Create a task that runs silently

```powershell
$action = New-ScheduledTaskAction -Execute 'powershell.exe' -Argument '-NoProfile -Command "Write-Output (Get-Date) > C:\Lab\Reports\test-output.txt"'
$trigger = New-ScheduledTaskTrigger -Daily -At 09:00
$principal = New-ScheduledTaskPrincipal -UserId "LAB\Priya" -LogonType Password -RunLevel Highest
Register-ScheduledTask -TaskName 'Lab-Report' -Action $action -Trigger $trigger -Principal $principal -Description 'Lab report task'

# Run the task manually first to verify
Start-ScheduledTask -TaskName 'Lab-Report'
Get-Content 'C:\Lab\Reports\test-output.txt' -ErrorAction Stop
```

### 3.2 Run the task and check output

```powershell
# Check if the output file was created
Test-Path -Path 'C:\Lab\Reports\test-output.txt'

# Read the output
Get-Content 'C:\Lab\Reports\test-output.txt'
```

### 3.3 Clean up the lab

```powershell
Unregister-ScheduledTask -TaskName 'Lab-Report' -Confirm:$false -ErrorAction Stop
Remove-Item -Path 'C:\Lab\Reports\test-output.txt' -ErrorAction Stop
```

## Part 4 Troubleshoot

### 4.1 Common failure symptoms

| Symptom | Likely cause | Fix |
|---|---|---|
| Task runs manually only | Missing interactive session or batch right | Check the task principal and trigger conditions. |
| Task does not run | Service not running or disabled | Ensure Task Scheduler service is running. |
| Output file empty | Wrong working directory or path | Verify the task's start in directory and output path. |
| Task runs under wrong account | Principal misconfigured | Re-register the task with the correct principal. |

### 4.2 Restore the lab after a failed change

```powershell
; Unregister any test tasks
Get-ScheduledTask | Where-Object { $_.TaskName -like 'Test*' } | Unregister-ScheduledTask -Confirm:$false -ErrorAction Stop

; Remove test output files
Remove-Item -Path 'C:\Lab\Reports\*' -Recurse -ErrorAction Stop

; Verify clean state
Get-ScheduledTask | Where-Object { $_.TaskName -like 'Test*' } -ErrorAction Stop
```

## Sources and next steps

- [Windows course map](../../overview/docs/01-course-map.md] · [Windows logging book](../../logging/docs/README.md]
