[CmdletBinding()]
param([Parameter(Mandatory)][ValidateRange(1, 9223372036854775807)][long]$Record)
$ErrorActionPreference = 'Stop'
$login = Get-WinEvent -LogName Security -FilterXPath "*[System[EventID=4624 and EventRecordID=$record]]" -MaxEvents 1 -ErrorAction Stop
function ConvertFrom-LabEventData {
    param([Parameter(Mandatory)]$Record)
    [xml]$xml = $Record.ToXml()
    $map = @{}
    foreach ($d in $xml.Event.EventData.Data) {
        $map[$d.GetAttribute('Name')] = $d.InnerText
    }
    return $map
}
$session = (ConvertFrom-LabEventData $login).TargetLogonId
if (-not $session -or $session -eq '0x0') { throw 'No useful session identifier' }
$filter = @{
    LogName='Security'
    ProviderName='Microsoft-Windows-Security-Auditing'
    Id=4672, 5140, 5145, 4663, 4634
    StartTime=$login.TimeCreated
    EndTime=$login.TimeCreated.AddMinutes(10)
}
$rows = foreach ($e in (Get-WinEvent -FilterHashtable $filter -Oldest)) {
    $data = ConvertFrom-LabEventData $e
    $key = if ($e.Id -eq 4634) { $data.TargetLogonId } else { $data.SubjectLogonId }
    if ($key -eq $session -and $e.MachineName -eq $login.MachineName) {
        [pscustomobject]@{
            TimeUtc=$e.TimeCreated.ToUniversalTime().ToString('o')
            Id=$e.Id
            Record=$e.RecordId
            Session=$key
            Share=$data.ShareName
            RelativeFile=$data.RelativeTargetName
            LocalObject=$data.ObjectName
            AccessMask=$data.AccessMask
        }
    }
}
$rows
