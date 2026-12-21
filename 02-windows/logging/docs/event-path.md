# How Windows writes logs

**Concept** · Beginner · Server 2022 and Windows 11  
[Course home](README.md) · [Lab status](README.md#test-status) · [Glossary](glossary.md)

Think of a receipt. Someone reports a sale, a system saves it, and a reader shows it. Each can fail separately.

## Trace the printing example

1. The Print Spooler enters the running state. That change is the activity.
2. Service Control Manager notices the change. Its code decides whether to report it.
3. The provider supplies an event number and values, including the service name and state.
4. The Windows Event Log service manages the System channel and its stored records. The new entry gets a record number.
5. Event Viewer [the Windows app for reading events] requests the entry. It can display a sentence using those values.

Closing Event Viewer leaves the background service running. Opening the viewer cannot create a missing past event.

## Who does which job?

| Component | Responsibility | A failure you can recognise |
|---|---|---|
| Application, service or driver [software that connects Windows to a device] | Knows something happened | Might never report that kind of activity |
| Provider | Labels the event and supplies fields [named pieces of information] | May report only certain actions or levels |
| Windows Event Log service, `EventLog` | Manages channels, access, storage, queries and subscriptions [requests for matching events] | A reader may fail to open a log |
| Event Viewer or PowerShell [a command window that can run scripts] | Reads and displays stored records | A filter can hide a record that still exists |
| Collector [computer or program receiving copies] | Receives selected events | A local event may be missing from a central search |

## The different ways Windows software reports activity

**Modern Windows events.** A provider can publish a **manifest** [description of its events, fields and destinations]. This gives Windows the layout of an event. A **template** [field list and data types] might specify a service name and a state.

A program can register its provider with `EventRegister` and report an event with `EventWrite`. These are programming functions. You do not run them in Event Viewer. A provider definition tells you what *could* be reported. It proves nothing about which actions occurred.

**Classic application events.** Older applications may register an event source and call `ReportEvent`. The source identifies the program and its message resources [text used to display an event]. Windows still supports reading these records. Their fields may be less descriptive than modern named fields.

**Security audits.** An **audit** [a record of a selected action or decision] can show whether Windows accepted a sign-in. An **audit policy** [rules choosing which security results to record] controls many such events.

Windows protects the Security log. The Local Security Authority [Windows component responsible for local security decisions] controls writes to it. Its process is `lsass.exe`. Other components can request audits through supported Windows mechanisms. An ordinary application cannot write arbitrary messages into Security like an application log.

The provider name on a sign-in record may be `Microsoft-Windows-Security-Auditing`. The account signing in is a separate field. Neither the provider name nor the logging service identifies that user.

**Detailed tracing.** A **trace** [a detailed stream of activity captured for diagnosis] can show work inside an application or driver. Event Tracing for Windows **(ETW)** provides a shared way to collect these reports. Many modern Windows events use ETW too.

| Role in ETW | Job |
|---|---|
| Controller | Starts a capture, selects providers and chooses detail and storage |
| Provider | Reports enabled events when the relevant code runs |
| Session [one running capture] | Holds reports briefly in memory and sends them to a file or live reader |
| Consumer [reader] | Interprets the captured data |

A **buffer** [temporary memory for waiting data] can fill when a reader or disk falls behind. A trace can lose events. Review capture statistics before treating a gap as proof of inactivity.

**Service-owned files.** A web server may write a line for each request to a text file. Its own settings choose the path, fields and file lifetime. Enabling the Application log alone will not collect those lines.

## Follow the possible paths

A **subscription** selects existing or new matching channel records for delivery. A **SIEM** [central system for searching security data and raising alerts] can receive copies from several paths.

```mermaid
flowchart TD
    A["An action occurs"] --> B["Provider reports fields"]
    A --> C["Service writes text"]
    B --> D["Event Log channel"]
    B --> E["ETW trace session"]
    D --> F["Stored records in an EVTX file"]
    D --> G["Subscription or local reader"]
    E --> H["Live reader or ETL file"]
    C --> I["Text file reader"]
    G --> J["Collector"]
    I --> J
    J --> K["SIEM search"]
```

A provider can feed both an event channel and a trace. A service can also keep its own text log. Each arrow represents a possible path. No single Windows switch enables every path.

| Format | What it holds | Suitable reader |
|---|---|---|
| EVTX [Windows event log file] | Stored channel records or an exported selection | Event Viewer or `Get-WinEvent` |
| ETL [event trace log file] | Data from a trace session | A compatible trace tool. Some files work with `Get-WinEvent -Oldest` |
| Text | Lines defined by the service | A text reader that understands the service's columns |
| XML [text with named tags] | A structured view of one event or a saved copy | Event Viewer Details or an XML reader |

An exported EVTX file stays as it was when saved. A live channel keeps receiving events. File readers designed for plain text cannot interpret binary EVTX data as lines.

**Check yourself.** The local event exists but central search has no copy. Which stage already worked? The provider reported it and Windows stored it. Start with selection, reading and delivery.

**Microsoft reading** · [Windows Event Log](https://learn.microsoft.com/en-us/windows/win32/wes/windows-event-log) · [Provider definitions](https://learn.microsoft.com/en-us/windows/win32/wes/defining-events) · [Writing events](https://learn.microsoft.com/en-us/windows/win32/etw/writing-manifest-based-events) · [Classic event logging](https://learn.microsoft.com/en-us/windows/win32/eventlog/using-event-logging) · [Security log access](https://learn.microsoft.com/en-us/windows/win32/eventlog/event-logging-security) · [ETW roles](https://learn.microsoft.com/en-us/windows/win32/etw/about-event-tracing)

---

**Next** · [1.3 · Channels and file locations](channels.md)
