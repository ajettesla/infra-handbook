# Read one current local record and write a private XML copy. Does not change logging.
[CmdletBinding(SupportsShouldProcess)]
param(
    [Parameter(Mandatory)][ValidateNotNullOrEmpty()][string]$LogName,
    [Parameter(Mandatory)][ValidateRange(1,9223372036854775807)][long]$RecordId,
    [Parameter(Mandatory)][ValidateRange(0,65535)][int]$EventId,
    [Parameter(Mandatory)][ValidateNotNullOrEmpty()][string]$Provider,
    [Parameter(Mandatory)][string]$OutputDirectory
)
$ErrorActionPreference = 'Stop'
$dir = Get-Item -LiteralPath $OutputDirectory
if (!$dir.PSIsContainer -or $dir.PSProvider.Name -ne 'FileSystem' -or $dir.FullName -like '\\*') {
    throw 'Choose an existing restricted local directory.'
}
$xpath = "*[System[EventRecordID=$RecordId and EventID=$EventId]]"
$record = Get-WinEvent -LogName $LogName -FilterXPath $xpath -MaxEvents 1 -ErrorAction Stop
if ($record.ProviderName -ne $Provider -or $record.RecordId -ne $RecordId -or $record.Id -ne $EventId) {
    throw 'Record identity does not match the requested provider and IDs.'
}
$path = Join-Path $dir.FullName ("event-{0}-{1}-{2}.xml" -f $EventId,$RecordId,([guid]::NewGuid()))
if ($PSCmdlet.ShouldProcess($path,'Write a raw event. Check access and sensitivity first')) {
    $record.ToXml() | Out-File -FilePath $path -Encoding utf8 -NoClobber
    Get-Item -LiteralPath $path
}

