#requires -Version 5.1
<#
.SYNOPSIS
Read-only task metadata inventory. Does not export arguments or credentials.
.DESCRIPTION
Run on one authorized Windows host. Output is structured objects; redirect to a
protected CSV if approved. LastTaskResult is a status/exit value, not proof.
#>
[CmdletBinding()]
param([string]$TaskPath = '*')
$ErrorActionPreference = 'Stop'
foreach ($task in Get-ScheduledTask -TaskPath $TaskPath) {
    $info = $null
    $status = 'Read'
    try {
        $info = Get-ScheduledTaskInfo -InputObject $task -ErrorAction Stop
    } catch {
        $status = 'Info unavailable'
    }
    [pscustomobject]@{
        Computer = $env:COMPUTERNAME
        CollectedUtc = [DateTime]::UtcNow.ToString('o')
        TaskPath = $task.TaskPath
        TaskName = $task.TaskName
        State = [string]$task.State
        Principal = $task.Principal.UserId
        LogonType = [string]$task.Principal.LogonType
        RunLevel = [string]$task.Principal.RunLevel
        TriggerCount = @($task.Triggers | Where-Object { $_ }).Count
        ActionCount = @($task.Actions | Where-Object { $_ }).Count
        LastRunTime = if ($info) { $info.LastRunTime } else { $null }
        NextRunTime = if ($info) { $info.NextRunTime } else { $null }
        LastTaskResult = if ($info) { $info.LastTaskResult } else { $null }
        ReadStatus = $status
    }
}
