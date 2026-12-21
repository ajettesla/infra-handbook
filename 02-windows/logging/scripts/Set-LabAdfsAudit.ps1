# Changes AD FS farm properties only. Review node policy and service rights separately.
[CmdletBinding(SupportsShouldProcess, ConfirmImpact='High')]
param(
    [ValidateSet('Basic','Verbose')][string]$Level,
    [switch]$Apply,
    [string]$BackupDirectory
)
$ErrorActionPreference = 'Stop'
Get-Service adfssrv -ErrorAction Stop | Out-Null
Get-Command -Name @('Get-AdfsProperties','Set-AdfsProperties') -ErrorAction Stop | Out-Null
$p = Get-AdfsProperties
$before = @($p.LogLevel | ForEach-Object { "$_" -split ',' } |
    ForEach-Object { $_.Trim() } | Where-Object { $_ })
$known = @('Errors','Warnings','Information','Verbose','SuccessAudits','FailureAudits','None')
if (!$before.Count -or @($before | Where-Object { $_ -notin $known }).Count -or
    ($before.Count -gt 1 -and 'None' -in $before)) {
    throw 'Unexpected LogLevel. Review the Events tab manually.'
}
$oldLevel = [string]$p.AuditLevel
if ($oldLevel -notin @('None','Basic','Verbose')) { throw 'Unsupported AuditLevel.' }
if (!$Level) {
    $Level = if ($oldLevel -eq 'Verbose') { 'Verbose' } else { 'Basic' }
}
if ($oldLevel -eq 'Verbose' -and $Level -eq 'Basic') {
    throw 'An existing Verbose policy will not be reduced.'
}
$wanted = @($before | Where-Object { $_ -ne 'None' })
foreach ($flag in 'SuccessAudits','FailureAudits') {
    if ($flag -notin $wanted) { $wanted += $flag }
}
$plan = [pscustomobject]@{
    Farm = [string]$p.HostName
    Node = $env:COMPUTERNAME
    PriorAuditLevel = $oldLevel
    PriorLogLevel = $before
    RequestedAuditLevel = $Level
    RequestedLogLevel = $wanted
}
$plan
if (!$Apply) { return }
if (!$plan.Farm) { throw 'Cannot identify the farm.' }
if (($oldLevel -eq $Level) -and !(Compare-Object $before $wanted)) { return }
if (!$PSCmdlet.ShouldProcess($plan.Farm, "Save current values and enable AD FS audits ($Level) for the farm")) { return }
if (!$BackupDirectory -or !(Test-Path -LiteralPath $BackupDirectory -PathType Container)) {
    throw 'Supply a restricted local folder with -BackupDirectory.'
}
$folder = Get-Item -LiteralPath $BackupDirectory
if ($folder.PSProvider.Name -ne 'FileSystem' -or $folder.FullName -like '\\*') { throw 'Use a local filesystem directory.' }
$path = Join-Path $folder.FullName ("adfs-{0}.json" -f ([guid]::NewGuid()))
$plan | ConvertTo-Json | Out-File -LiteralPath $path -Encoding utf8 -NoClobber
$copy = Get-Content -Raw -LiteralPath $path | ConvertFrom-Json
if ($copy.Farm -ne $plan.Farm -or $copy.PriorAuditLevel -ne $oldLevel -or
    (Compare-Object $before @($copy.PriorLogLevel))) { throw 'Review the saved state before making changes.' }
Write-Output "Farm settings backup: $path"
Set-AdfsProperties -AuditLevel $Level -LogLevel $wanted -ErrorAction Stop
$after = Get-AdfsProperties
$after | Select-Object -Property @('HostName','AuditLevel','LogLevel')
$actual = @($after.LogLevel | ForEach-Object { "$_" -split ',' } | ForEach-Object { $_.Trim() })
if ([string]$after.AuditLevel -ne $Level -or (Compare-Object $wanted $actual)) {
    throw 'Unexpected farm settings. Review the saved state and the writable configuration node.'
}

