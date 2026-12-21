# CI only. Fake cmdlets simulate a farm, event records and channel failures on Linux.
# This test cannot run against a Windows service.
if ($PSVersionTable.PSEdition -ne 'Core' -or !$IsLinux) { throw 'Use PowerShell 7 on Linux.' }
$ErrorActionPreference = 'Stop'
$policy = Join-Path $PSScriptRoot 'Set-LabAuditPolicy.ps1'
$farmTool = Join-Path $PSScriptRoot 'Set-LabAdfsAudit.ps1'
$evidence = Join-Path $PSScriptRoot 'Get-IdentityAuditEvidence.ps1'
foreach ($area in 'DCAccounts','DCTickets','DCChanges','DCAccess','Federation','Logon','Process','Files','Registry','Shares','Tasks','Services','CA','Policy') {
    $rows = @(& $policy -Area $area -Plan)
    if (!$rows.Count -or ($rows.Command -match 'disable')) { throw "Unsafe or empty plan for $area" }
    & $policy -Area $area -Apply -WhatIf
}
if ((& $policy -Area DCChanges -Plan).Command -ne 'auditpol.exe /set /subcategory:"Directory Service Changes" /success:enable') {
    throw 'Unexpected directory command'
}
if ((& $policy -Area Federation -Plan).Command -ne 'auditpol.exe /set /subcategory:"Application Generated" /success:enable /failure:enable') {
    throw 'Unexpected AD FS command'
}
Write-Output 'PASS policy previews and WhatIf for 14 areas'

function Get-Service { param($Name); if ($Name -ne 'adfssrv') { throw 'Unexpected service' } }
$stateForTest = [pscustomobject]@{HostName='fs.lab.example'; AuditLevel='None'; LogLevel='Errors, Warnings'; Writes=0}
function Get-AdfsProperties { $stateForTest }
function Set-AdfsProperties {
    param([string]$AuditLevel,[string[]]$LogLevel)
    $stateForTest.AuditLevel = $AuditLevel
    $stateForTest.LogLevel = $LogLevel
    $stateForTest.Writes++
}
$dir = New-Item -ItemType Directory -Path (Join-Path ([IO.Path]::GetTempPath()) ([guid]::NewGuid().ToString()))
try {
    $plan = & $farmTool
    & $farmTool -Apply -WhatIf | Out-Null
    if ($stateForTest.Writes -ne 0 -or $plan.RequestedAuditLevel -ne 'Basic') { throw 'Unsafe preview' }
    & $farmTool -Apply -BackupDirectory $dir.FullName -Confirm:$false | Out-Null
    $saved = Get-Content -LiteralPath (Get-ChildItem $dir.FullName -Filter '*.json').FullName -Raw | ConvertFrom-Json
    if ($saved.PriorAuditLevel -ne 'None' -or ($saved.PriorLogLevel -join ',') -ne 'Errors,Warnings') { throw 'Wrong backup' }
    if (($stateForTest.LogLevel -join ',') -ne 'Errors,Warnings,SuccessAudits,FailureAudits') { throw 'Lost an existing option' }
    & $farmTool -Apply -BackupDirectory $dir.FullName -Confirm:$false | Out-Null
    if ($stateForTest.Writes -ne 1) { throw 'Extra write on repeat run' }
    $stateForTest.AuditLevel = 'Verbose'
    if ((& $farmTool).RequestedAuditLevel -ne 'Verbose') { throw 'Verbose was reduced' }
    Write-Output 'PASS simulated farm preview, backup, additive flags and repeat run'
} finally {
    Remove-Item -LiteralPath $dir.FullName -Recurse -Force
}

function Get-WinEvent {
    param($ListLog,$FilterHashtable,$MaxEvents)
    if ($ListLog) {
        if ($ListLog -eq 'Directory Service') { throw [UnauthorizedAccessException]::new('test denied') }
        return [pscustomobject]@{IsEnabled=($ListLog -ne 'AD FS/Admin')}
    }
    if ($FilterHashtable.Id -eq 1200 -and $FilterHashtable.ProviderName -eq 'AD FS Auditing' -and
        $FilterHashtable.LogName -eq 'Security' -and $MaxEvents -eq 1 -and $FilterHashtable.StartTime) {
        return [pscustomobject]@{ProviderName='AD FS Auditing';TimeCreated=(Get-Date);RecordId=7;ActivityId=$null}
    }
}
$checks = @(& $evidence -Role ADFS)
if ($checks.Count -ne 9 -or $checks[0].RecordId -ne 7 -or $checks[1].State -ne 'NoEvents' -or
    $checks[-1].State -ne 'Disabled') { throw 'Unexpected AD FS evidence state' }
if ((& $evidence -Role LDAP)[0].State -ne 'AccessDenied') { throw 'Denied read looked empty' }
foreach ($name in 'dc','adfs') {
    [xml]$query = Get-Content (Join-Path $PSScriptRoot "../config/wef-$name.xml") -Raw
    $rows = @(& $evidence -Role $name)
    $expected = @(foreach ($row in $rows) {
        # Broad directory reads are intentionally omitted from the example subscription.
        if ($row.Channel -eq 'Security' -and $row.Id -ne 4662) { [int]$row.Id }
    })
    $selected = @(foreach ($node in $query.SelectNodes('/QueryList/Query/Select[@Path="Security"]')) {
        foreach ($match in [regex]::Matches($node.InnerText, 'EventID=(\d+)')) {
            [int]$match.Groups[1].Value
        }
    })
    $want = ($expected | Sort-Object) -join ','
    $found = ($selected | Sort-Object) -join ','
    if (!$want -or $want -ne $found) {
        throw "Review $name forwarding. Expected [$want], selected [$found]"
    }
    Write-Output "PASS $name Security selectors [$found]"
}
Write-Output 'PASS simulated evidence states and both Security query ID lists'
