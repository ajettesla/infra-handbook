# Query events in PowerShell and wevtutil

**How-to** · Beginner · Server 2022 and Windows 11  
[Course home](README.md) · [Lab status](README.md#test-status) · [Glossary](glossary.md)

Look up a channel, choose a time window and read only the records you need.

## Prerequisites

Use the same local machine and readable System channel as the first exercise. Each query is read-only.

## Compare two readers

`Get-WinEvent` returns objects [records with named properties]. `wevtutil.exe` is Windows' command-line event utility. Here it displays text or XML. Neither reader requires you to enable a new provider for these queries.

| Command | Question |
|---|---|
| `wevtutil.exe el` | Which channels exist? |
| `wevtutil.exe gl System` | What settings apply to System? |
| `wevtutil.exe gli System` | What is the current state of its log file? |
| `wevtutil.exe qe System /c:1 /rd:true /f:xml` | What does the latest record look like as XML? |

### Find the component responsible for storage

Run these read-only commands locally. The first checks the Windows service. The next two inspect the destination and one record.

```powershell
Get-Service -Name EventLog | Select-Object Name, DisplayName, Status
Get-WinEvent -ListLog System | Format-List LogName, IsEnabled, LogType, LogMode, LogFilePath
Get-WinEvent -LogName System -MaxEvents 1 |
    Format-List ProviderName, Id, RecordId, TimeCreated
```

Example output, shortened to show the three layers.

```text
Name       DisplayName        Status
EventLog   Windows Event Log  Running

LogName     : System
IsEnabled   : True
LogFilePath : %SystemRoot%\System32\Winevt\Logs\System.evtx

ProviderName : Service Control Manager
Id           : 7036
RecordId     : 812
```

`Running` tells you the service is active. `True` describes one channel. Only the third result identifies a saved event. A working service cannot guarantee every provider wrote something. Keep the service running throughout these exercises.

A **log mode** decides how Windows handles a full log. The **record count** is how many entries remain now. A missing count can mean the information was unavailable. Avoid interpreting a blank as zero.

## Steps

### List channels and inspect their state

```powershell
Get-WinEvent -ListLog System | Select-Object LogName,IsEnabled,LogMode,RecordCount,MaximumSizeInBytes,LogFilePath
wevtutil.exe el | Select-String 'PowerShell|TaskScheduler'
wevtutil.exe gl System
wevtutil.exe gli System
```

`el` lists channels. `gl` shows settings. `gli` shows current log information. An enabled channel may have no matching records.

### Compare time, provider and ID

```powershell
$start = (Get-Date).AddHours(-24)
Get-WinEvent -FilterHashtable @{LogName='System';StartTime=$start} -MaxEvents 5 |
    Select-Object TimeCreated,ProviderName,Id,RecordId
wevtutil.exe qe System /rd:true /c:1 /f:xml
```

`qe` reads events. The remaining switches request newest first, one record and XML output. The two calls may observe different newest records if a new event arrives.

### Inspect one provider

```powershell
$item = Get-WinEvent -LogName System -MaxEvents 1 -ErrorAction Stop
Get-WinEvent -ListProvider $item.ProviderName | Select-Object Name,LogLinks
[xml]$doc = $item.ToXml()
$doc.Event.System.OuterXml
$doc.Event.EventData.Data | Select-Object Name,InnerText
if ($doc.Event.UserData) { $doc.Event.UserData.OuterXml }
```

An event can have a header without named data. Compare the provider version before interpreting positions.

### Check an existing saved file

```powershell
$path = Read-Host 'Full path to the private System-lab.evtx file'
Get-WinEvent -Path $path -Oldest -MaxEvents 3 -ErrorAction Stop |
    Select-Object MachineName,TimeCreated,Id,RecordId
```

## What you should see

A live System query might return `PC01 · System · 7036 · 812` when you include MachineName and LogName. The file query returns up to three rows in ascending time order. The file can contain older activity than the live log.

## If it goes wrong

| Result | Next check |
|---|---|
| Channel missing | Copy the internal name from `wevtutil.exe el` on the computer with the role installed |
| No events match | Check a wider time range and the oldest event before assuming a logging problem |
| Access denied | Confirm which account ran the query. Do not hide errors with a silent catch |
| Only a message is missing | Check the original machine's provider resources and inspect the raw XML |

[Optional Security example using a 4624](15-event-xml.md)

## References

[Microsoft Get-WinEvent](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.diagnostics/get-winevent?view=powershell-7.5) · [Microsoft wevtutil commands](https://learn.microsoft.com/en-us/windows-server/administration/windows-commands/wevtutil)

---

**Next** · [3.1 · Decide which actions to audit](audit-basics.md)
