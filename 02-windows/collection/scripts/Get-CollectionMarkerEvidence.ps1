# Read-only local, bounded metadata for synthetic HB-WEF-Lab eventcreate events.
[CmdletBinding()]
param(
    [Parameter(Mandatory)][ValidatePattern('^[a-fA-F0-9]{32}$')][string]$RunId,
    [ValidateSet('Application','ForwardedEvents')][string]$LogName='Application',
    [ValidateRange(1,1440)][int]$Minutes=30,
    [ValidateRange(1,1000)][int]$MaxCandidates=200
)
$ErrorActionPreference='Stop'
$run=$RunId.ToLowerInvariant()
$now=Get-Date
$result=[ordered]@{
    QueryComputer=$env:COMPUTERNAME; QueryChannel=$LogName; RunId=$run
    QueryUTC=$now.ToUniversalTime(); Minutes=$Minutes; MaxCandidates=$MaxCandidates
    Status='Unknown'; ErrorId=$null; CandidateCount=0; Matches=@()
}
try {
    # Provider and ID predicate at source, not local publisher metadata lookup.
    $lookback=[long]$Minutes*60000
    $xpath="*[System[Provider[@Name='HB-WEF-Lab'] and (EventID=901 or EventID=902) and TimeCreated[timediff(@SystemTime) <= $lookback and timediff(@SystemTime) >= 0]]]"
    $candidates=@(Get-WinEvent -LogName $LogName -FilterXPath $xpath -MaxEvents ($MaxCandidates+1) -ErrorAction Stop)
    $result.CandidateCount=$candidates.Count
    $result.Status=if ($candidates.Count -gt $MaxCandidates) {'Truncated'} else {'OK'}
    $pattern='(?i)\bHB-WEF-'+[regex]::Escape($run)+'-(positive|negative|before|during|after)\b'
    $result.Matches=@(
        foreach ($event in ($candidates | Select-Object -First $MaxCandidates)) {
            # Parse exact event header. Search only synthetic marker in raw XML;
            # no message or other payload is returned.
            $raw=$event.ToXml()
            $markers=@([regex]::Matches($raw,$pattern) | ForEach-Object {$_.Value.ToLowerInvariant()} | Sort-Object -Unique)
            if (-not $markers.Count) {continue}
            [xml]$xml=$raw
            foreach ($marker in $markers) {
                [pscustomobject]@{
                    Marker=$marker; OriginalComputer=[string]$xml.Event.System.Computer
                    XmlChannel=[string]$xml.Event.System.Channel; Provider=$event.ProviderName
                    EventId=$event.Id; Version=$event.Version
                    XmlRecordId=[string]$xml.Event.System.EventRecordID
                    ReaderRecordId=$event.RecordId; EventUTC=$event.TimeCreated.ToUniversalTime()
                }
            }
        }
    )
    if ($result.Status -eq 'OK' -and -not $result.Matches.Count) {$result.Status='NoMarker'}
} catch {
    if ($_.FullyQualifiedErrorId -like 'NoMatchingEventsFound,*') {
        $result.Status='NoCandidates'
    } else {
        $result.Status='QueryFailed'
        $result.ErrorId=$_.FullyQualifiedErrorId
    }
}
$result['Counts']=@($result.Matches | Group-Object Marker | ForEach-Object {
    [pscustomobject]@{Marker=$_.Name;Count=$_.Count}
})
[pscustomobject]$result
