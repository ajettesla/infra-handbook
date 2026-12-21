# Windows PowerShell 5.1, English auditpol names. Read-only unless -Apply is used.
[CmdletBinding(SupportsShouldProcess, ConfirmImpact='High')]
param(
    [Parameter(Mandatory)]
    [ValidateSet('DCAccounts','DCTickets','DCChanges','DCAccess','Federation',
        'Logon','Process','Files','Registry','Shares','Tasks','Services','CA','Policy')]
    [string]$Area,
    [switch]$Plan,
    [switch]$Apply,
    [string]$BackupDirectory
)
$ErrorActionPreference = 'Stop'
if ($Plan -and $Apply) { throw 'Use either -Plan or -Apply.' }
$service = $null
$success = @()
$both = @()
switch ($Area) {
    'DCAccounts' {
        $service = 'NTDS'
        $both = @('User Account Management')
        $success = @('Computer Account Management','Security Group Management')
    }
    'DCTickets' {
        $service = 'NTDS'
        $both = @('Credential Validation','Kerberos Authentication Service','Kerberos Service Ticket Operations')
    }
    'DCChanges'  { $service = 'NTDS'; $success = @('Directory Service Changes') }
    'DCAccess'   { $service = 'NTDS'; $both = @('Directory Service Access') }
    'Federation' { $service = 'adfssrv'; $both = @('Application Generated') }
    'Logon'      { $both = @('Logon'); $success = @('Logoff','Special Logon') }
    'Process'    { $success = @('Process Creation') }
    'Files'      { $both = @('File System') }
    'Registry'   { $both = @('Registry') }
    'Shares'     { $both = @('File Share','Detailed File Share') }
    'Tasks'      { $both = @('Other Object Access Events') }
    'Services'   { $success = @('Security System Extension') }
    'CA'         { $service = 'CertSvc'; $both = @('Certification Services') }
    'Policy'     { $success = @('Audit Policy Change','Authentication Policy Change','Authorization Policy Change') }
}
$rows = foreach ($name in ($success + $both)) {
    $flags = @('/success:enable')
    if ($name -in $both) { $flags += '/failure:enable' }
    [pscustomobject]@{
        Area = $Area
        Service = $service
        Subcategory = $name
        Flags = $flags
        Command = 'auditpol.exe /set /subcategory:"{0}" {1}' -f $name, ($flags -join ' ')
    }
}
if ($Plan) { return $rows }
if ($Apply -and !$PSCmdlet.ShouldProcess("$env:COMPUTERNAME ($Area)", 'Back up and enable selected local audit flags')) {
    return
}
if ($service) { Get-Service -Name $service -ErrorAction Stop | Out-Null }
function Invoke-LabAuditPol {
    param([string[]]$Arguments)
    $result = & "$env:SystemRoot\System32\auditpol.exe" @Arguments
    if ($LASTEXITCODE -ne 0) { throw "auditpol failed ($LASTEXITCODE) for $Arguments. Check privileges and localized names." }
    $result
}
# Resolve every local name before changing the first setting.
foreach ($row in $rows) {
    Invoke-LabAuditPol -Arguments @('/get',"/subcategory:$($row.Subcategory)")
}
if (!$Apply) { return }
if (!$BackupDirectory -or !(Test-Path -LiteralPath $BackupDirectory -PathType Container)) {
    throw 'Supply an existing restricted local folder with -BackupDirectory.'
}
$folder = Get-Item -LiteralPath $BackupDirectory
if ($folder.PSProvider.Name -ne 'FileSystem' -or $folder.FullName -like '\\*') {
    throw 'Use a local filesystem directory.'
}
$backup = Join-Path $folder.FullName ("{0}-{1}-{2}.csv" -f $env:COMPUTERNAME,$Area,([guid]::NewGuid()))
Invoke-LabAuditPol -Arguments @('/backup',"/file:$backup")
if (!(Test-Path -LiteralPath $backup -PathType Leaf) -or (Get-Item -LiteralPath $backup).Length -eq 0) {
    throw 'Backup could not be verified. Stopping before policy changes.'
}
Write-Output "Policy backup: $backup"
foreach ($row in $rows) {
    # Do not alter failure auditing for success-only recommendations.
    $paramsForAudit = @('/set',"/subcategory:$($row.Subcategory)") + $row.Flags
    Invoke-LabAuditPol -Arguments $paramsForAudit
    Invoke-LabAuditPol -Arguments @('/get',"/subcategory:$($row.Subcategory)")
}

