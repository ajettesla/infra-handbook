# Event Viewer, wevtutil, Get-WinEvent, XPath and event reader APIs

**Chapter 17 · Further study 17.04 — Windows logging and auditing**

[Main book](logging.md) · [Course map](../../overview/docs/overview-complete.md#reading-order) · [← Previous](event-log-architecture.md) · [Next →](audit-policy-implementation.md)

> Windows 11 / Server 2022/2025 · read-only by default. Windows PowerShell 5.1 or supported PowerShell 7 on Windows; some query features differ. Live tests pending.

## 1. Query the source, not rendered text

```mermaid
flowchart LR
    U["Event Viewer / wevtutil / Get-WinEvent"] --> A["Windows Event Log query API"]
    A --> F["Channel / saved EVTX"]
    A --> Q["Server-side provider, ID, time, XPath filter"]
    Q --> R["Matching record objects"]
    R --> X["Raw XML with typed/named fields"]
    R --> M["Rendered message via publisher resources"]
    R --> P["PowerShell post-filter, select, export"]
```

Filtering at source avoids loading entire Security log; select exact provider/channel/time/ID, then parse small result set. Message is localized and can be unavailable. XML EventData and UserData differ by provider, and field order varies by version. Prefer named fields. Get-EventLog is older Windows PowerShell classic API only; use Get-WinEvent for modern channels, EVTX and XPath. Provider metadata enumerates possible definitions, not observed events.

## 2. Event Viewer from GUI to XML

Run eventvwr.msc → Windows Logs → System → Filter Current Log: choose time range, levels, providers, IDs, keywords and selected user/computer where appropriate. Level Error isn't equivalent to Audit Failure. Details → XML shows common header and provider-specific data. Custom Views → Create Custom View → By log or source → XML → Edit query manually; save name, export custom view XML. Saved view is a query, not a frozen record export. Right-click relevant matched view/log → Save Filtered Log File As or Save All Events As; choose private file and optional locale resources. Open Saved Log to compare; doesn't restore active channel. Remote Event Viewer requires approved remote Event Log RPC permissions/firewall; not WinRM/WEF.

## 3. wevtutil command family

```powershell
wevtutil.exe /?
wevtutil.exe el
wevtutil.exe ep
wevtutil.exe gl System /f:xml
wevtutil.exe gli System
wevtutil.exe gp Microsoft-Windows-Security-Auditing /ge:true /gm:true
wevtutil.exe qe System /c:5 /rd:true /f:xml
```

| Subcommand | Purpose / important switches |
|---|---|
| el / ep | enumerate logs / publishers |
| gl LOG | config, /f:xml or text |
| gli LOG | runtime log info; /lf:true for file |
| gp PROVIDER | metadata; /ge:true definitions; /gm:true messages |
| qe PATH | query; /q:XPath, /c:max rows, /rd:true newest-first, /f:xml or text, /lf:true saved file, /sq:true structured query file |
| epl LOG FILE | export snapshot; /q selects, /ow:false prevents overwrite, /lf:true source path where supported |
| al FILE | archive exported log and message resources |
| sl LOG | config, /e enabled, /ms bytes, /rt retain, /ab autobackup, /ca access, /lfn path; approved config only |
| im / um | install/uninstall own provider manifest |
| cl LOG | destructive clear; not for debugging, don't use in practice |

/r remote host with appropriate rights for supported commands, not collector setup; no plaintext passwords in args. Check local wevtutil verb /?; native success is $LASTEXITCODE -eq 0, no output can still be successful. For multiple XML records use /e:root to enclose XML when supported; avoid blindly casting concatenated fragments as one document. /bm and /sbm for bookmark input/output on supported query syntax; bookmark is progress only, not guarantee of durable processing.

## 4. Get-WinEvent parameters

```powershell
Get-Help Get-WinEvent -Full
Get-WinEvent -ListLog '*TaskScheduler*' | Select LogName,IsEnabled,RecordCount
Get-WinEvent -ListProvider '*TaskScheduler*' | Select Name,Id,LogLinks
Get-WinEvent -FilterHashtable @{
    LogName='Security'
    ProviderName='Microsoft-Windows-Security-Auditing'
    Id=4624,4625
    StartTime=(Get-Date).AddMinutes(-15)
} -MaxEvents 50 | Select TimeCreated,ProviderName,Id,RecordId,MachineName
```

| Parameter | Usage |
|---|---|
| -LogName / -ProviderName | local source selector |
| -ListLog / -ListProvider | config/metadata objects |
| -FilterHashtable | source filter by LogName, ProviderName, Path, Id, Level, Keywords, UserID, Data, StartTime, EndTime; named EventData keys supported in PowerShell 6+ |
| -FilterXPath | subset XPath on selected log/path |
| -FilterXml | structured QueryList for multiple channels and Select/Suppress |
| -Path | saved EVTX/EVT/ETL (ETL/EVT may require -Oldest, metadata may be missing) |
| -MaxEvents | bound output, not proof of complete coverage |
| -Oldest | chronological read; required for certain analytic/debug/ETL sources |
| -ComputerName / -Credential | remote event log read over supported Event Log RPC; not PowerShell remoting |
| -Force | include analytic/debug when listing wildcard logs; not enable them |

For Windows PowerShell 5.1 use XPath/XML for named-field filtering instead of dynamic hashtable keys. Hashtable with Id array means any listed ID; distinct keys AND. Level=2 means Error, not Security audit failure. Handle NoMatchingEventsFound separately from access/query failures.

## 5. XPath basics

XPath [query language for selecting XML nodes] in Windows Event Log is a restricted subset, not arbitrary full XPath or regex. System is XML header even in Security log. Use exact node/attribute names, AND/OR parentheses, time tests and equality; named EventData selects by attribute. For complex joins/regex use PowerShell after narrow source query. Never build raw XPath from untrusted input.

```powershell
$q = "*[System[Provider[@Name='Microsoft-Windows-Security-Auditing'] and EventID=4625 and TimeCreated[timediff(@SystemTime) <= 600000]]]"
Get-WinEvent -LogName Security -FilterXPath $q -MaxEvents 30
wevtutil.exe qe Security "/q:$q" /rd:true /c:30 /f:xml
$q2 = "*[System[EventID=4624] and EventData[Data[@Name='LogonType']='3']]"
Get-WinEvent -LogName Security -FilterXPath $q2 -MaxEvents 20
```

timediff uses milliseconds relative to query clock; future-dated records may meet upper-bound-only filter, so investigate clocks and use explicit StartTime/EndTime when needed. For audit keywords use band(Keywords, mask) where supported; known StandardEventKeywords AuditSuccess/AuditFailure, distinguish level. Use actual numeric values and test on build. XPath relational operators in structured XML must escape < as &lt; and & as &amp;.

```xml
<QueryList>
  <Query Id="0" Path="Security">
    <Select Path="Security">*[System[Provider[@Name='Microsoft-Windows-Security-Auditing'] and (EventID=4720 or EventID=4722 or EventID=4738) and TimeCreated[timediff(@SystemTime) &lt;= 900000]]]</Select>
    <Suppress Path="Security">*[System[EventID=4738] and EventData[Data[@Name='TargetUserName']='HBExampleExcluded']]</Suppress>
  </Query>
  <Query Id="1" Path="System">
    <Select Path="System">*[System[Provider[@Name='Service Control Manager'] and (EventID=7040 or EventID=7045) and TimeCreated[timediff(@SystemTime) &lt;= 900000]]]</Select>
  </Query>
</QueryList>
```

Save as private query.xml (exclusion illustrative only; avoid suppressing account changes in evidence). Run Get-WinEvent -FilterXml ([xml](Get-Content -LiteralPath .\query.xml -Raw)) -MaxEvents 50. Select and Suppress operate per matching channel; compare unfiltered results. Query order across channels is not causal sequence. Use explicit record stamps. WEF uses related query syntax but transport is separate.

## 6. Parse XML reliably and preserve original

```powershell
$event = Get-WinEvent -FilterHashtable @{LogName='Security';Id=4624} -MaxEvents 1 -ErrorAction Stop
[xml]$doc = $event.ToXml()
$ns = New-Object System.Xml.XmlNamespaceManager($doc.NameTable)
$ns.AddNamespace('e','http://schemas.microsoft.com/win/2004/08/events/event')
$doc.SelectNodes('/e:Event/e:EventData/e:Data',$ns) | ForEach-Object {
    [pscustomobject]@{Name=$_.GetAttribute('Name');Value=$_.InnerText}
}
```

Namespace-aware XPath in normal XML parser is not identical to Event Log filter subset. Named fields may be blank, duplicated, missing, or contain "-" and hex strings. Don't use array position across versions. UserData may be nested with another namespace; inspect actual XML, not EventData loop only. Preserve raw event and version; named parsing is derived. Raw Message can contain secrets. [17.07 field correlation](event-field-correlation.md) covers actor/target. [17.10 diagnostics](logging-investigation.md) gives bounded script.

## 7. Native API query versus subscription

EvtQuery returns result set; EvtNext iterates, EvtRender returns XML/selected values; EvtFormatMessage uses provider metadata. EvtClose releases handles. EvtSubscribe push callback or pull signal receives matching Admin/Operational channel records; modes current/future, future-only or resume after bookmark. EvtCreateBookmark, EvtUpdateBookmark, EvtRender(bookmark) allow persisting position, EvtSeek for query navigation. A safe reader stores checkpoint **after** durable delivery, handles unavailable/stale bookmark and source rollover visibly, retries with deduplication. .NET EventLogQuery/EventLogReader and EventLogWatcher wrap native APIs. Never treat bookmark as exactly-once receipt; reader can crash between write and update, or data can be overwritten before retry. [18 collection](../../collection/docs/collection-complete.md) extends subscriptions and agents.

References: [wevtutil](https://learn.microsoft.com/en-us/windows-server/administration/windows-commands/wevtutil) · [Get-WinEvent](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.diagnostics/get-winevent) · [Consuming events](https://learn.microsoft.com/en-us/windows/win32/wes/consuming-events) · [Subscribing](https://learn.microsoft.com/en-us/windows/win32/wes/subscribing-to-events) · [Native functions](https://learn.microsoft.com/en-us/windows/win32/wes/windows-event-log-functions).
