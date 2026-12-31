# Windows logging from the first record to an investigation

**Chapter 17 — Windows logging and auditing**

[← 16 Diagnostic tools](../../tools/docs/system-and-performance.md) · [Course map](../../overview/docs/overview-complete.md#reading-order) · [18 Log collection →](../../collection/docs/collection-complete.md)

For hands-on command practice, see [Chapter 03 — terminal Event Log and text-log workflows](../../powershell/docs/powershell-complete.md#101-logs-from-the-terminal).

**Further study:** [17.01 Log lifecycle, rotation and automation](log-lifecycle.md) · [17.02 Advanced audit policy reference](audit-policy-reference.md) — every category and subcategory, event mappings, host and conditions. See the course map for prerequisites; complete the main path first if these labs require later chapters.

**Implementation lessons:** [17.03 Architecture](event-log-architecture.md) · [17.04 Native queries](event-query-tools.md) · [17.05 Effective audit policy](audit-policy-implementation.md) · [17.06 Object access](object-access-auditing.md) · [17.07 Event fields and correlation](event-field-correlation.md) · [17.08 All audit subcategory exercises](audit-generation-labs.md) · [17.09 Retention lab](channel-retention-lab.md) · [17.10 Missing-event investigation](logging-investigation.md).

You click **Print**. Nothing comes out. At 10:15 Windows says a printing service started. Did your document print?

A **log** [a history of recorded activity] can answer part of that question. **Logging** means choosing which details to record and keeping them for later.

By the end of this book you can explain what Windows recorded, find the original record and test a missing one. The first two parts need only one Windows computer. They make no changes to its logging settings.

**Windows 11 and Windows Server 2022** · [Read as one Markdown file](https://github.com/ajettesla/infra-handbook/blob/main/02-windows/logging/docs/logging.md) · [Raw text for offline reading](https://raw.githubusercontent.com/ajettesla/infra-handbook/main/02-windows/logging/docs/logging.md)

## Contents

| Part | Question | Result |
|---|---|---|
| [1. Understand](#part-1-understand) | Who records an action? | Explain one record in plain language |
| [2. Read](#part-2-read) | How can I find that exact entry twice? | Match a saved copy to the original |
| [3. Choose](#part-3-choose) | How do I ask Windows to record more? | Test one setting and undo it |
| [4. Protect](#part-4-protect) | How long will a record survive? | Size a log and protect a copy |
| [5. Collect](#part-5-collect) | Where did the copy stop? | Compare the original with a central search result |
| [6. Apply](#part-6-apply) | Which machine and setting matter for each service? | Choose one service and prove one result |
| [7. Look up](#part-7-look-up) | Which setting produces this number? | Find the event, conditions and source |
| [8. Investigate](#part-8-investigate) | What can the records prove together? | Explain a case and identify missing evidence |

**Reading for the first time?** Follow Parts 1–5 in order. In Part 6 each service has its own exercise. Pick a service you run. Parts 7 and 8 help you look up details and test your reasoning.

**Working on a live issue?** Go to [Find a missing event](#find-a-missing-event), [Test status](#test-status) or the [Glossary](#glossary). The examples use made-up names and values unless marked otherwise. Leave real records, passwords and private data out of public notes.

**Quick lookups for returning readers** · [First exercise](#21-find-your-first-windows-event) · [Quick start](#start-here-quick-start) · [Account changes](#62-ad-accounts-computers-and-groups) · [Directory changes](#63-ad-object-changes-and-access) · [Application sign-ins](#66-ad-fs-sign-in-and-token-auditing) · [Settings by number](#72-windows-logging-settings-by-event-id) · [Helper scripts](#74-scripts-and-sample-configurations) · [Self-test](#83-check-your-work-and-test-yourself)

## Start here: Quick start

**Goal:** Turn on the most useful logging first, on three kinds of machines.

| Machine | Turn on first | Why | Starting log size |
|---------|--------------|-----|-------------------|
| PC (workstation) | Logon/Logoff → Audit Logon (Success + Failure) | See who signed in and when | Security: 100 MB, System: 50 MB |
| Member server | Logon/Logoff → Audit Logon (S+F) + Object Access → Audit File System (S+F) | See sign-ins and file access | Security: 200 MB, System: 100 MB |
| Domain controller | Account Management → Audit User Account Management (S+F) + Account Logon → Audit Kerberos Authentication Service (S+F) | See account changes and auth | Security: 500 MB, System: 100 MB |

**Before you start:** Run these as administrator. Check the current log size before shrinking it — `/ms:209715200` would shrink a larger log.

**Steps (same for all three):**

1. **Save current settings first:**

```powershell
auditpol.exe /backup /file:"$HOME\audit-before-$(Get-Date -Format yyyyMMdd-HHmmss).csv"
Get-WinEvent -ListLog Security,System |
    Select-Object LogName,MaximumSizeInBytes,RecordCount,IsEnabled |
    Export-Csv "$HOME\logsize-before-$(Get-Date -Format yyyyMMdd-HHmmss).csv" -NoTypeInformation
```

2. **Check current audit policy:**

```powershell
auditpol.exe /get /category:*
```

3. **Adjust Security log size** (run as administrator — only increase, never shrink):

```powershell
$want = 500MB   # PC: 100MB, member server: 200MB, DC: 500MB
$now = (Get-WinEvent -ListLog Security).MaximumSizeInBytes
if ($now -lt $want) { wevtutil.exe sl Security "/ms:$want" }
```

4. **Enable one audit subcategory** (example: Logon on a member server):

```powershell
auditpol.exe /set /subcategory:"Logon" /success:enable /failure:enable
```

For a domain controller, use Group Policy, but note that a Group Policy refresh can overwrite local settings.

5. **Test it works** — sign in, then check:

```powershell
Get-WinEvent -FilterHashtable @{LogName='Security';Id=4624;StartTime=(Get-Date).AddMinutes(-10)} |
    Select-Object TimeCreated,Id,Message
```

**Proves:** You can see sign-in events after enabling auditing.

**Does not prove:** You have complete coverage. Start small, measure volume, then expand.

**Undo:** Return audit subcategories to their previous values. Return log sizes to their original settings.

---

## Basic Concepts: Read First if You Are New to Windows Logging

**Skip this section if you already know:** what a provider, channel, event ID, and record ID are in Windows. Go straight to [Part 1 Understand](#part-1-understand).

**Read this section if:** you are new to Windows logging. It explains the core terms used throughout the book in one place. Parts 1–8 assume you know these ideas.

### What Windows records

Windows does not record everything you do. Each program, service, or driver decides what it can report. Windows calls each reported occurrence an **event**. The saved details of an event are called a **record**. People often call both an "event."

One action can leave several records on different computers. For example, when you open a file on a file server:

- Your computer may record that you signed in.
- The file server may record that you accessed the file.
- A domain controller may record that your credentials were checked.

### Complete event flow: from action to record

A single action can pass through multiple Windows components before it becomes a record:

**Producer APIs, audit policy and distinct log paths.**

```mermaid
flowchart TD
    A["Application or operating-system component"] --> B["Classic ReportEvent or modern EventWrite / TraceLogging"]
    B --> C["Configured Windows Event Log channel"]
    C --> D["Windows Event Log service and EVTX storage"]
    D --> E["Event Viewer, Get-WinEvent or reader API"]
    D --> F["WEF or authorized agent"]
    A --> G["ETW provider and enabled trace session"]
    G --> H["Live consumer or ETL file"]
    A --> I["Application-managed text, JSON or database log"]
    J["Security-relevant action"] --> K{"Audit conditions met?"}
    K -->|Yes| L["Security event in channel"]
    K -->|No| M["No event from that audit rule"]
    L --> F
    I --> N["Configured file or application collector"]
    F --> O["Receiver and SIEM"]
    N --> O
```

This describes possible paths, not a required sequence. Not every ETW event becomes an EVTX record. Not every application writes to the Windows Event Log service. The Security log is not a generic destination for arbitrary application test events.

### Who reports an event

A **provider** is the component that describes and writes events. For example, Service Control Manager reports when services start or stop. Microsoft-Windows-Security-Auditing reports security decisions such as sign-ins. The provider name appears on every record and tells you which component produced it.

A **provider definition** describes what events a provider *could* report — it proves nothing about which actions actually occurred.

### Where events are stored

A **channel** is a named destination for events. It works like one notebook. Several providers can share one channel. Common channels include:

- **System** — operating system, service, and driver reports
- **Security** — selected security decisions such as sign-ins and account changes
- **Application** — reports from programs
- **Setup** — installation and changes to Windows components
- **Forwarded Events** — selected copies received from other computers

### Event ID vs Record ID

These two numbers are easy to confuse but mean different things:

| Number | What it identifies | Example |
|--------|-------------------|---------|
| Event ID | The **kind** of event from a provider | 4624 means "an account was successfully logged on." The same Event ID can appear thousands of times across different computers and providers. |
| Record ID | **One occurrence** in this log's history | Record 812 in PC01's System log identifies this specific saved entry. Another computer can also have a record numbered 812. |

Always use **provider + event ID + channel** together to identify an event definition. Use **computer + channel + record ID** to find one specific occurrence again.

### What you can prove from one record

A single event record proves that Windows reported something at a specific time. It does not prove:

- What happened before or after the event.
- Who was physically at the keyboard.
- That an attack occurred or did not occur.

Look at multiple records together, across computers when needed, to build a fuller picture.

---

## Part 1.6: Producer-side lab — Create and capture a Windows event

**A generated event does not automatically reach every destination.**

```mermaid
sequenceDiagram
    participant A as Authorized test command
    participant P as Event provider
    participant L as Local Event Log
    participant C as Collector
    A->>P: Create known marker
    P->>L: Emit record into configured channel
    A->>L: Query exact marker locally
    opt Forwarding configured and filter matches
        L->>C: Deliver event through collection path
        A->>C: Verify same marker and source identity
    end
    Note over L,C: Local success alone does not establish delivery
```

**Goal:** Generate a known Windows event on your own computer, read it back, and inspect its XML fields — before enabling any new auditing or changing any settings.

**Machine:** The computer you are studying (lab Windows 11 or Server 2022).

**Turn on:** Nothing new. This uses existing, already-enabled channels.

**Test:** Generate one known Application event using `eventcreate.exe`, then read it back with PowerShell.

**Find:**

```powershell
# Generate a known Application event
$marker = "LAB-EVENT-" + [guid]::NewGuid().ToString("N")
eventcreate /L APPLICATION /T INFORMATION /ID 901 /D "$marker"
if ($LASTEXITCODE -ne 0) { throw "eventcreate failed" }

# Read it back from the local channel
Get-WinEvent -FilterHashtable @{
    LogName = 'Application'
    Id      = 901
    StartTime = (Get-Date).AddMinutes(-5)
} | Where-Object { $_.ToXml().Contains($marker) } |
    Select-Object TimeCreated, ProviderName, Id, RecordId, MachineName, Message
```

**What you should see:** A single record with your marker text, timestamp, the reported ProviderName, Event ID `901`, and a Record ID for that retained Application channel record. Inspect the actual provider; do not assume it is named Application.

**Proves:** Windows recorded an application event, and you can read it back by provider, event ID, and message content.

**Does not prove:** Security audit policy works, all providers are enabled, or forwarding to a collector works.

**Undo:** No audit policy or channel setting was changed; eventcreate may register its source if not already registered. The synthetic record will age out according to the log retention settings. Do not clear the Application log to remove the test record.

---

## Part 1.7: Classic application events

Older applications may register an event source and call `ReportEvent`. The source identifies the program and its message resources [text used to display an event]. Windows still supports reading these records. Their fields may be less descriptive than modern named fields.

### Security audits

An **audit** [a record of a selected action or decision] can show whether Windows accepted a sign-in. An **audit policy** [rules choosing which security results to record] controls many such events.

Windows protects the Security log. The Local Security Authority [Windows component responsible for local security decisions] controls writes to it. It runs in a process [running copy of a program] called `lsass.exe`. Other components can request audits through supported Windows mechanisms. An ordinary application cannot write arbitrary messages into Security like an application log.

The provider name on a sign-in record may be `Microsoft-Windows-Security-Auditing`. The account signing in is a separate field. Neither the provider name nor the logging service identifies that user.

### Detailed tracing

A **trace** [a detailed stream of activity captured for diagnosis] can show work inside an application or driver. Event Tracing for Windows **(ETW)** provides a shared way to collect these reports. Many modern Windows events use ETW too.

| Role in ETW | Job |
|-------------|-----|
| Controller | Starts a capture, selects providers and chooses detail and storage |
| Provider | Reports enabled events when the relevant code runs |
| Session [one running capture] | Holds reports briefly in memory and sends them to a file or live reader |
| Consumer [reader] | Interprets the captured data |

A **buffer** [temporary memory for waiting data] can fill when a reader or disk falls behind. A trace can lose events. Review capture statistics before treating a gap as proof of inactivity.

### Follow the possible paths

A **subscription** selects existing or new matching channel records for delivery. A **SIEM** [central system for searching security data and raising alerts] can receive copies from several paths.

A provider can feed both an event channel and a trace. A service can also keep its own text log. Each arrow represents a possible path. No single Windows switch enables every path.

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

---


### What you can prove from one record

A single event record proves that Windows reported something at a specific time. It does not prove:

- What happened before or after the event.
- Who was physically at the keyboard.
- That an attack occurred or did not occur.

Look at multiple records together, across computers when needed, to build a fuller picture.

---

## Part 1 Understand

[1.1 One record](#11-what-a-log-records) · [1.2 Who writes it](#12-how-windows-writes-logs) · [1.3 Categories](#13-how-windows-groups-events) · [1.4 Fields](#14-read-the-parts-of-one-event)

### 1.1 What a log records

A log works like a visitor book. One line records one visit. An empty line tells you very little if nobody was at the desk.

In Windows, an **event** [one reported occurrence] might describe a program starting or a sign-in failing. A **record** [the saved details of an event] is what you can read later. People often call the saved record an event too.

#### One action can leave several records

A **service** [program that runs in the background] can do work after you close its window. The Print Spooler service manages jobs waiting to print.

| Question | Who could answer it? | What the answer leaves open |
|---|---|---|
| Did the program send my document? | The program on my laptop | The printer may be offline |
| Did the printing service start? | Windows on the machine running that service | It may have started with no jobs waiting |
| Did the job enter the queue [list of waiting jobs]? | The machine managing that queue | A later error could still stop the print |
| Did paper reach the tray? | The device or someone at the printer | The user may still have the wrong document |

These are possible observations. Each component [part of the system] decides what it can report. Windows does not keep a recording of everything you do.

#### Read this one record

Imagine a computer named PC01. This shortened example shows the information a reader might display.

```text
TimeCreated   10:15:02
MachineName   PC01
LogName       System
ProviderName  Service Control Manager
Id            7036
RecordId      812
Message       The Print Spooler service entered the running state.
```

A **provider** [component that reports an event] supplies the details. Here the Service Control Manager tracks the state of services.

A **channel** [named destination for events] works like one notebook. Here Windows put the record in the notebook named **System**. Several providers can share it.

An **event ID** [number for a kind of event from a provider] describes what happened. The same provider can report 7036 again when another service changes state.

A **record ID** [number for one saved entry in this log history] distinguishes this occurrence. Record 812 on another computer may describe something completely different.

**Answer to the opening question.** PC01 reported that the printing service entered the running state. The record has no document name, job number or result from the printer. We still do not know whether the document printed.

#### How an empty search can mislead you

| What happened | What you would see |
|---|---|
| The service already ran all morning | No new start record at 10:15 |
| The job went to a different computer | PC01 may have no record of that job |
| Reporting for this action was off | The action can succeed without a record |
| New entries replaced older ones | Today's log may no longer contain yesterday's entry |
| You searched only for errors | A normal state change may disappear from your results |

**Check yourself.** If another service generates 7036, which number should change within this same System log? The record ID. Keep the machine, channel and time alongside it.

### 1.2 How Windows writes logs

Think of a receipt. Someone reports a sale, a system saves it, and a reader shows it. Each can fail separately.

#### Trace the printing example

1. The Print Spooler enters the running state. That change is the activity.
2. Service Control Manager notices the change. Its code decides whether to report it.
3. The provider supplies an event number and values, including the service name and state.
4. The Windows Event Log service manages the System channel and its stored records. The new entry gets a record number.
5. Event Viewer [the Windows app for reading events] requests the entry. It can display a sentence using those values.

Closing Event Viewer leaves the background service running. Opening the viewer cannot create a missing past event.

#### Who does which job?

| Component | Responsibility | A failure you can recognise |
|---|---|---|
| Application, service or driver [software that connects Windows to a device] | Knows something happened | Might never report that kind of activity |
| Provider | Labels the event and supplies fields [named pieces of information] | May report only certain actions or levels |
| Windows Event Log service, `EventLog` | Manages channels, access, storage, queries and subscriptions [requests for matching events] | A reader may fail to open a log |
| Event Viewer or PowerShell [a command window that can run scripts] | Reads and displays stored records | A filter can hide a record that still exists |
| Collector [computer or program receiving copies] | Receives selected events | A local event may be missing from a central search |

#### The different ways Windows software reports activity

**Modern Windows events.** A provider can publish a **manifest** [description of its events, fields and destinations]. This gives Windows the layout of an event. A **template** [field list and data types] might specify a service name and a state.

A provider definition tells you what *could* be reported. It proves nothing about which actions occurred.

**Classic application events.** Older applications may register an event source and call `ReportEvent`. The source identifies the program and its message resources [text used to display an event]. Windows still supports reading these records. Their fields may be less descriptive than modern named fields.

**Security audits.** An **audit** [a record of a selected action or decision] can show whether Windows accepted a sign-in. An **audit policy** [rules choosing which security results to record] controls many such events.

Windows protects the Security log. The Local Security Authority [Windows component responsible for local security decisions] controls writes to it. It runs in a process [running copy of a program] called `lsass.exe`. Other components can request audits through supported Windows mechanisms. An ordinary application cannot write arbitrary messages into Security like an application log.

The provider name on a sign-in record may be `Microsoft-Windows-Security-Auditing`. The account signing in is a separate field. Neither the provider name nor the logging service identifies that user.

**Detailed tracing.** A **trace** [a detailed stream of activity captured for diagnosis] can show work inside an application or driver. Event Tracing for Windows **(ETW)** provides a shared way to collect these reports. Many modern Windows events use ETW too.

| Role in ETW | Job |
|---|---|
| Controller | Starts a capture, selects providers and chooses detail and storage |
| Provider | Reports enabled events when the relevant code runs |
| Session [one running capture] | Holds reports briefly in memory and sends them to a file or live reader |
| Consumer [reader] | Interprets the captured data |

A **buffer** [temporary memory for waiting data] can fill when a reader or disk falls behind. A trace can lose events. Review capture statistics before treating a gap as proof of inactivity.

#### Follow the possible paths

A **subscription** selects existing or new matching channel records for delivery. A **SIEM** [central system for searching security data and raising alerts] can receive copies from several paths.

A provider can feed both an event channel and a trace. A service can also keep its own text log. Each arrow represents a possible path. No single Windows switch enables every path.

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

| Format | What it holds | Suitable reader |
|---|---|---|
| EVTX [Windows event log file] | Stored channel records or an exported selection | Event Viewer or `Get-WinEvent` |
| ETL [event trace log file] | Data from a trace session | A compatible trace tool. Some files work with `Get-WinEvent -Oldest` |
| Text | Lines defined by the service | A text reader that understands the service's columns |
| XML [text with named tags] | A structured view of one event or a saved copy | Event Viewer Details or an XML reader |

An exported EVTX file stays as it was when saved. A live channel keeps receiving events. File readers designed for plain text cannot interpret binary EVTX data as lines.

**Check yourself.** The local event exists but central search has no copy. Which stage already worked? The provider reported it and Windows stored it. Start with selection, reading and delivery.

**Microsoft reading** · [Windows Event Log](https://learn.microsoft.com/en-us/windows/win32/wes/windows-event-log) · [Provider definitions](https://learn.microsoft.com/en-us/windows/win32/wes/defining-events) · [Writing events](https://learn.microsoft.com/en-us/windows/win32/etw/writing-manifest-based-events) · [Classic event logging](https://learn.microsoft.com/en-us/windows/win32/eventlog/using-event-logging) · [Security log access](https://learn.microsoft.com/en-us/windows/win32/eventlog/event-logging-security) · [ETW roles](https://learn.microsoft.com/en-us/windows/win32/etw/about-event-tracing)

### 1.3 How Windows groups events

A single record can belong to several groups. Think of a letter. The author, mailbox, subject and urgency answer different questions.

| Question | Windows term | Example |
|---|---|---|
| Who reported it? | Provider or source | Service Control Manager |
| Where is it stored? | Log name or channel | System |
| Which kind of event? | Provider and event ID | Service Control Manager 7036 |
| Which occurrence? | Computer, channel and record ID within that history | PC01, System, 812 |
| How serious did the writer consider it? | Level [severity of a reported condition] | Information |
| What area or step was involved? | Task and opcode [operation label] | A task may have start and stop events |
| How did a security decision end? | Audit outcome | Success or failure when applicable |

#### The five entries under Windows Logs

Event Viewer organises named logs into folders. **Windows Logs** groups familiar destinations. **Applications and Services Logs** holds many separate product and Windows component channels.

| Destination | Typical contents | Why it can be quiet |
|---|---|---|
| Application | Reports from programs, such as a crash | The program may use its own channel or file |
| Security | Selected security decisions, such as successful sign-ins | The setting may exclude that action or outcome |
| Setup | Installation and changes to Windows components | No recent setup work |
| System | Operating system, service and driver reports | A service stayed in the same state |
| Forwarded Events | Selected copies received from other computers | A collector needs a working subscription and matching sources |

The names above describe destinations. A channel **type** describes its intended use. These are separate ways of grouping logs.

| Channel type | Intended reader | Typical detail |
|---|---|---|
| Admin | Administrator resolving a problem | A condition that may need action |
| Operational | Person checking how a feature behaved | Routine starts, completions and failures |
| Analytic | Person studying a particular issue | Detailed activity, potentially very busy |
| Debug | Person investigating a component internally | Low-level diagnostic detail |

Admin and Operational channels often retain useful history. Each product chooses its defaults. Analytic and Debug channels are often hidden or disabled. Making them visible does not start recording. Some captures require stopping before reading.

A name such as `Microsoft-Windows-TaskScheduler/Operational` belongs to Task Scheduler [Windows tool for running work at chosen times]. The part after the slash helps distinguish this channel from its neighbours. Use the full installed name in a query.

#### Level, keywords and audit outcome

| Standard level | Common meaning |
|---|---|
| 0 · LogAlways | Special level used without ordinary severity filtering. Other controls still apply |
| 1 · Critical | A serious failure prevents continued operation |
| 2 · Error | An operation failed |
| 3 · Warning | There may be a problem |
| 4 · Information | An activity or state change was reported |
| 5 · Verbose | Extra detail for investigation |

**Keywords** [labels stored as flags] group related events. Windows security records may use keywords such as Audit Success or Audit Failure. The level alone cannot tell you whether Windows accepted a sign-in.

A successful sign-in from an unexpected account may matter more than an unrelated application error. A regular failed sign-in may simply mean a typing mistake. An event's level and an investigator's assessment answer different questions.

#### Where the files live

`%SystemRoot%` means the Windows installation folder, often `C:\Windows`. A typical location for System is `%SystemRoot%\System32\winevt\Logs\System.evtx`. Administrators can change the path. The channel properties show the actual location.

A folder, a named channel and an exported file are different things. Opening yesterday's saved copy will never show today's new entries.

**Check yourself.** A filter keeps only Error events. Will it find every unsuccessful sign-in? No. Inspect the audit outcome and event type in Security.

**Microsoft reading** · [Channel types](https://learn.microsoft.com/en-us/windows/win32/wes/defining-channels) · [Standard levels](https://learn.microsoft.com/en-us/dotnet/api/system.diagnostics.eventing.reader.standardeventlevel) · [Event fields and flags](https://learn.microsoft.com/en-us/windows/win32/api/evntprov/ns-evntprov-event_descriptor)

### 1.4 Read the parts of one event

Here is a second example. A user named Priya connects to a computer named FS01 over a network. Windows accepts the sign-in. A **logon session** [local context Windows creates for an accepted sign-in] now exists on FS01.

The **header** [common information about the record] tells us where and when. The **event data** [details specific to this event type] identifies the account and kind of session. A reader combines values with message text to display a description.

#### A shortened Security record

The following XML uses invented values. Opening and closing tags surround each value. An **attribute** [named detail inside a tag] can carry a value too. For example, `Name` identifies the provider.

```xml
<Event xmlns="http://schemas.microsoft.com/win/2004/08/events/event">
  <System>
    <Provider Name="Microsoft-Windows-Security-Auditing"/>
    <EventID>4624</EventID>
    <Version>2</Version>
    <TimeCreated SystemTime="2026-12-21T10:15:02Z"/>
    <EventRecordID>812</EventRecordID>
    <Channel>Security</Channel>
    <Computer>FS01.lab.example</Computer>
  </System>
  <EventData>
    <Data Name="SubjectUserName">FS01$</Data>
    <Data Name="TargetUserName">priya</Data>
    <Data Name="TargetLogonId">0x85a</Data>
    <Data Name="LogonType">3</Data>
    <Data Name="IpAddress">192.0.2.27</Data>
  </EventData>
</Event>
```

#### Read from the outside in

| Field | Value in this example | What you can say |
|---|---|---|
| Computer and Channel | FS01, Security | The destination computer reported the sign-in |
| Provider and EventID | Microsoft-Windows-Security-Auditing, 4624 | This provider reports a successful logon |
| Version | 2 | Describes this event's field layout. Windows versions can use different layouts |
| TimeCreated | 10:15:02Z | Z indicates UTC [shared time standard]. A viewer can show local time |
| EventRecordID | 812 | One entry in FS01's Security log history. PC01's System record 812 is unrelated |
| SubjectUserName | `FS01$` | In this example a computer account reported the logon. The subject can also be absent |
| TargetUserName | priya | The account receiving the new session |
| LogonType | 3 | Network logon. This alone does not establish a desktop session |
| TargetLogonId | 0x85a | Local session identifier. Match on this computer during the same boot |
| IpAddress | 192.0.2.27 | Reported network address. Some methods leave it blank or show an intermediate machine |

Account names do not uniquely identify people. A **SID** [security identifier for an account or group] can distinguish two accounts with the same name. Where available, record the account domain [administrative group of accounts and machines] and SID too.

#### Fields that may appear in other records

| Field | Meaning | Common mistake |
|---|---|---|
| Execution ProcessID and ThreadID | Numbers identifying the reporting program and one stream of work inside it | Assuming this is the new program described by the event |
| Correlation ActivityID | Identifier shared by related activity when the provider supplies it | Expecting every product to carry it |
| Security UserID in the header | Security context associated with publishing the event, when supplied | Assuming this is the account being changed |
| Task, Opcode and Keywords | Labels supplied by the event definition | Treating a keyword as an event number |
| EventData or UserData | Event-specific fields in one of several layouts | Reading field five without checking provider and version |

Some readers show a warning that the description cannot be found. The viewing machine may lack the provider's message resources. The XML can still contain useful values. Keep both the original record and its readable description when practical.

**What can we prove?** FS01 accepted a network sign-in for Priya's account. No file path or read operation appears here. To prove a read, we need a matching record from the computer storing the file.

**Remember**

- Use provider, event ID and version to understand the record.
- Use computer, channel, time and record ID to find this occurrence again.
- Use the fields describing the actual operation before drawing a conclusion.

**Microsoft reading** · [Common XML fields](https://learn.microsoft.com/en-us/windows/win32/wes/eventschema-systempropertiestype-complextype) · [Rendering events](https://learn.microsoft.com/en-us/windows/win32/wes/rendering-events) · [Event 4624 field guide](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/event-4624)

#### Check your understanding of Part 1

- An event describes one observation.
- The provider reports it. A channel or file keeps it.
- An event number and a record number serve different purposes.

**Question.** Can a service-start message prove that a document printed?

**Answer.** No. Look for evidence about that job and the device.

[Back to contents](#contents)

---

**Next:** You now know what a record means. In Part 2, you will find one on your own computer, compare three views of that same entry, and learn how to save it.

## Part 2 Read

You already know what a record means. Now find one on your own computer. Compare three views of that same entry. Keep the PowerShell window open through sections 2.1–2.3.

| Section | Tool | Result to keep |
|---|---|---|
| [2.1](#21-find-your-first-windows-event) | PowerShell and Event Viewer | One record number and provider |
| [2.2](#22-filter-save-and-reopen-events) | Event Viewer | A saved search and a separate file |
| [2.3](#23-query-events-in-powershell-and-wevtutil) | PowerShell and `wevtutil.exe` | The service state, channel settings and a record from the saved file |

### 2.1 Find your first Windows event

See what your computer already recorded before choosing anything new to log.

#### Understand the command before running it

A **query** [request for matching records] leaves the stored events unchanged. A **filter** [rule for including results] narrows what you see. Here the first filter chooses System. The second finds one specific record by its number.

| PowerShell notation | How to read it |
|---|---|
| `Get-WinEvent` | Ask Windows for event records |
| `-LogName System` | Choose the local System channel |
| `-MaxEvents 1` | Return at most one record. This channel is read newest first by default |
| `-ErrorAction Stop` | Stop on an error so the example cannot silently continue with a bad result |
| `$entry =` | Keep the result under a name for the current PowerShell window |
| `$entry.RecordId` | Read one property [named value] of that result |
| Pipe symbol (&#124;) | Pass the result to the next command |
| `Format-List` | Display selected properties one per line |
| `-FilterXPath` | Match a path through the XML. Here System means the header element within the record |
| `-eq` and `-and` | Compare for equality and require both tests to pass |

**Server Core** is a Windows Server installation without the usual desktop tools. A **shell** is the program interpreting your commands. Start one PowerShell window and keep it open. Variables such as `$entry` disappear when that session closes.

#### Goal

Match one existing System event in PowerShell and Event Viewer without creating new activity or changing auditing.

#### Prerequisites

Use a Windows desktop with permission to read System. Start as an ordinary user. On Server Core use the PowerShell portion. The graphical exercise needs a desktop with authorized access. Use Windows PowerShell (`powershell.exe`) or PowerShell 7 (`pwsh.exe`).

#### Steps

1. Open Windows PowerShell. Keep this window open throughout the exercise.
2. Run this block. It reads the newest available record and saves its number.

```powershell
$entry = Get-WinEvent -LogName System -MaxEvents 1 -ErrorAction Stop
$record = $entry.RecordId
$entry | Format-List MachineName,LogName,ProviderName,Id,RecordId,TimeCreated,Message
```

3. Press Windows+R and run `eventvwr.msc`. Select **Windows Logs → System**.
4. Find the same time, source and ID. Open **Details → XML View**. Compare EventRecordID with `$record`.
5. Run this query in the same PowerShell session. Newer events can arrive while you work.

```powershell
$again = Get-WinEvent -LogName System -FilterXPath "*[System[EventRecordID=$record]]" -MaxEvents 1 -ErrorAction Stop
$again.RecordId -eq $record -and $again.ProviderName -eq $entry.ProviderName -and $again.Id -eq $entry.Id
```

#### What you should see

Here is a sample result. Your machine, provider, number and time will differ.

```text
MachineName  PC01
LogName      System
ProviderName Service Control Manager
Id           7036
RecordId     812
```

The second query should print `True` while the original record is still available. You do not need ID 7036 specifically.

#### Verify

Explain the difference between 7036 and 812. The first identifies a type of event for this provider. The second locates this occurrence in the current System log history.

#### Troubleshooting

| Symptom | Check |
|---|---|
| Access denied | Confirm the local reader permission with the owner. Keep the log permissions unchanged |
| No matching events | Check whether System has records and whether the saved number is still present |
| Different first row | Refresh Event Viewer and look up the saved number, since the newest row can change |
| No local Event Viewer | Use the shell check on Server Core |

#### References

[Microsoft Get-WinEvent](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.diagnostics/get-winevent?view=powershell-7.5) · [Microsoft wevtutil commands](https://learn.microsoft.com/en-us/windows-server/administration/windows-commands/wevtutil)

### 2.2 Filter, save and reopen events

A custom view remembers a search. An export keeps a copy of the records found at a particular time.

#### Goal

Keep a search you can reuse and a separate copy you can verify offline.

#### Prerequisites

Complete [the first event exercise](#21-find-your-first-windows-event) on a Windows desktop. Use a private local folder. A filtered export can still include sensitive fields.

#### Steps

1. In **Event Viewer → Windows Logs → System**, select **Filter Current Log**. Choose the last hour or a period covering your known record. Enter its event ID and select OK.
2. Open one result. Write down Computer, Provider, EventRecordID and TimeCreated from **Details → XML View**. A single ID may appear under several sources.
3. Choose **Save Filter to Custom View** from the Actions pane. Name it `Lab system events`. Alternatively choose **Create Custom View**, select **By log → Windows Logs → System** and repeat the filter. Keep it private where that option is available.
4. Return to the filtered System log and choose **Save Filtered Log File As**. Save a new `System-lab.evtx` in the private folder. If prompted about display information, include the needed language for offline reading on another computer.
5. Choose **Clear Filter** on the live view. This resets your search. Leave **Clear Log** untouched.
6. Choose **Action → Open Saved Log**, open the EVTX file and compare the saved record with your notes.

#### What you should see

The saved view under Custom Views runs its criteria against current records. The EVTX under Saved Logs contains the exported records. An XML file exported from the custom view definition contains a query, not the evidence.

#### Verify

Open the saved record and match the original computer, provider, time and record number. A newly arriving event can change the live view without changing the exported file.

#### Troubleshooting

| Symptom | Fix |
|---|---|
| No rows | Widen the time range. Remove the level filter and check the selected log |
| XML but no readable description | Inspect provider and version. Keep the original EVTX and any exported display resources together |
| File has only a query | Return to the filtered channel and save the filtered log as EVTX |

Remove the lab view from Custom Views when finished. Keep the export under your agreed retention policy [how long a file may be kept].

#### References

[Saving events to a log file](https://learn.microsoft.com/en-us/windows/win32/wes/saving-events-to-a-log-file) · [Microsoft wevtutil commands](https://learn.microsoft.com/en-us/windows-server/administration/windows-commands/wevtutil)

### 2.3 Query events in PowerShell and wevtutil

Look up a channel, choose a time window and read only the records you need.

#### Prerequisites

Use the same local machine and readable System channel as the first exercise. Each query is read-only.

#### Compare two readers

`Get-WinEvent` returns objects [records with named properties]. `wevtutil.exe` is Windows' command-line event utility. Here it displays text or XML. Neither reader requires you to enable a new provider for these queries.

| Command | Question |
|---|---|
| `wevtutil.exe el` | Which channels exist? |
| `wevtutil.exe gl System` | What settings apply to System? |
| `wevtutil.exe gli System` | What is the current state of its log file? |
| `wevtutil.exe qe System /c:1 /rd:true /f:xml` | What does the latest record look like as XML? |

##### Find the component responsible for storage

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

#### Steps

##### List channels and inspect their state

```powershell
Get-WinEvent -ListLog System | Select-Object LogName,IsEnabled,LogMode,RecordCount,MaximumSizeInBytes,LogFilePath
wevtutil.exe el | Select-String 'PowerShell|TaskScheduler'
wevtutil.exe gl System
wevtutil.exe gli System
```

`el` lists channels. `gl` shows settings. `gli` shows current log information. An enabled channel may have no matching records.

##### Compare time, provider and ID

The filter uses a **hashtable** [named filters and their values]. `@{ }` groups them. `StartTime` sets the earliest time to include. `Select-Object` chooses columns to display.

```powershell
$start = (Get-Date).AddHours(-24)
Get-WinEvent -FilterHashtable @{LogName='System';StartTime=$start} -MaxEvents 5 |
    Select-Object TimeCreated,ProviderName,Id,RecordId
wevtutil.exe qe System /rd:true /c:1 /f:xml
```

`qe` reads events. The remaining switches request newest first, one record and XML output. The two calls may observe different newest records if a new event arrives.

##### Inspect one provider

```powershell
$item = Get-WinEvent -LogName System -MaxEvents 1 -ErrorAction Stop
Get-WinEvent -ListProvider $item.ProviderName | Select-Object Name,LogLinks
[xml]$doc = $item.ToXml()
$doc.Event.System.OuterXml
$doc.Event.EventData.Data | Select-Object Name,InnerText
if ($doc.Event.UserData) { $doc.Event.UserData.OuterXml }
```

`[xml]` reads the structured text into a form PowerShell can explore. `ToXml()` returns the stored event as XML. `OuterXml` shows the chosen element and its contents.

An event can have a header without named data. Compare the provider version before interpreting positions.

##### Check an existing saved file

```powershell
$path = Read-Host 'Full path to the private System-lab.evtx file'
Get-WinEvent -Path $path -Oldest -MaxEvents 3 -ErrorAction Stop |
    Select-Object MachineName,TimeCreated,Id,RecordId
```

#### What you should see

A live System query might return `PC01 · System · 7036 · 812` when you include MachineName and LogName. The file query returns up to three rows in ascending time order. The file can contain older activity than the live log.

#### If it goes wrong

| Result | Next check |
|---|---|
| Channel missing | Copy the internal name from `wevtutil.exe el` on the computer with the role installed |
| No events match | Check a wider time range and the oldest event before assuming a logging problem |
| Access denied | Confirm which account ran the query. Do not hide errors with a silent catch |
| Only a message is missing | Check the original machine's provider resources and inspect the raw XML |

[Optional Security example using a 4624](#81-read-xml-and-follow-a-session)

#### References

[Microsoft Get-WinEvent](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.diagnostics/get-winevent?view=powershell-7.5) · [Microsoft wevtutil commands](https://learn.microsoft.com/en-us/windows-server/administration/windows-commands/wevtutil)

#### Check your understanding of Part 2

- A query selects records that already exist.
- A saved view repeats a search. An export keeps a copy.
- Compare the same record even if a newer one arrives.

**Question.** Your newest event changed while you opened Event Viewer. Did the exercise fail?

**Answer.** Find the recorded number in the same log and compare its provider and time.

[Back to contents](#contents)

## Part 3 Choose

You can now read what survived. Next, decide what Windows should record in the future.

Start with one question. Suppose you need to know whether someone ran a program. A process-start record could answer it. If you need the arguments too, that is a second requirement.

Read 3.1 and save settings in 3.2. **Choose either 3.3 or 3.4** according to who manages the computer. The remaining exercises demonstrate different controls. Recheck the original settings after each exercise.

- [3.1 Decide which actions to audit](#31-decide-which-actions-to-audit)
- [3.2 Save settings before a change](#32-save-settings-before-a-change)
- [3.3 Apply one domain audit policy](#33-apply-one-domain-audit-policy)
- [3.4 Preview, apply and undo a local change](#34-preview-apply-and-undo-a-local-change)
- [3.5 File and Registry audit rules](#35-file-and-registry-audit-rules)
- [3.6 Record process creation and arguments](#36-record-process-creation-and-arguments)
- [3.7 PowerShell logging across two shells](#37-powershell-logging-across-two-shells)
- [3.8 Choose a Sysmon test configuration](#38-choose-a-sysmon-test-configuration)
- [3.9 Use an analytic or debug trace briefly](#39-use-an-analytic-or-debug-trace-briefly)

### 3.1 Decide which actions to audit

For the complete category-by-category lookup, including all 60 entries from the supplied `auditpol /list /subcategory:*` inventory and the separate CSV map, see [17.02 Advanced audit policy reference](audit-policy-reference.md).

An audit records a selected action or decision. Windows can accept a request without recording every step.

#### The decisions behind a Security record

Imagine a building with a door lock and a visitor book. A key opens the door. A separate rule tells someone to write down a visit. Windows also separates permission to act from the decision to record that action.

A **process** [running copy of a program] can try to write a file. The **account** [identity under which it runs] has permissions. The result might be allowed or denied.

A **category** groups related actions. A **subcategory** selects a narrower action within it. For example, Object Access contains File System. A setting can select successful actions, failures, both or neither. Each event definition still determines the outcomes that ID supports.

| Decision | Meaning | Example |
|---|---|---|
| Access | Is this account allowed to act? | Permission to write the file |
| Policy | Does Windows audit that class of action and outcome? | File System, Success |
| Object rule | When required, does this specific target match? | Successful writes by this test account on this folder |
| Activity | Did a matching operation occur after the change? | A line was appended |
| Visibility | Can this reader find the saved record? | Read permission on Security and a matching search |

A **DACL** [list of permission entries] helps decide access. A **SACL** [list that can contain audit entries] helps choose which operations to record. Many object audits need both the correct policy and an applicable audit entry. Process creation uses a different rule. It needs no audit entry on the program file.

#### Follow a file write

```mermaid
flowchart TD
    A["Write request"] --> B{"Access allowed?"}
    B -->|Yes| C["Success outcome"]
    B -->|No| D["Failure outcome"]
    C --> E{"Outcome selected by policy?"}
    D --> E
    E -->|No| F["No event from this audit rule"]
    E -->|Yes| G{"Matching object audit rule?"}
    G -->|No| F
    G -->|Yes| H["Relevant Security record"]
```

This example applies to file object auditing. A denied request can produce a failed 4656. An audited right actually used can produce 4663. A failure selection cannot make 4663 represent failed access.

#### Basic and advanced policy

Basic audit settings choose whole categories. Advanced policy can select success and failure for each subcategory.

A **local policy** belongs to one computer. A **domain policy** can control many computers together. The **effective policy** is the choice Windows is using now. A refresh [reapplying managed settings] can replace a local choice.

Basic and advanced audit settings can conflict. The advanced design uses an override [a rule giving detailed settings priority]. An unchecked choice and a setting left unconfigured can produce different results when another policy applies.

#### The account, the computer and the directory

A **directory** stores information about users, groups and computers. A **group** lets several accounts share permissions. **Active Directory Domain Services (AD DS)** is the Windows service providing this directory for a domain.

- A **domain controller (DC)** runs AD DS. A **member** is a computer joined to the domain. A standalone computer can use its own local accounts.
- A directory **object** is one entry, such as a user. An **attribute** is a detail of that entry, such as its description.
- An **OU** [organisational unit] groups directory objects for management. A **GPO** [Group Policy Object] holds settings an administrator can apply to selected computers or users.
- A **credential** [proof offered during sign-in] can be checked on a different machine from the one granting the session.
- **AD FS** [Active Directory Federation Services] can check identity and issue a **token** [proof an application accepts from a trusted issuer]. Each server running it is a **node**.
- The **Registry** is Windows' store of named settings. A key groups values much like a folder groups files.

#### Nine families of advanced security audits

| Category | Question | One example |
|---|---|---|
| Account Logon | Who checked the credentials? | Credential Validation, 4776 |
| Account Management | Did someone change an account or group? | User Account Management, 4720 |
| Detailed Tracking | Which program started? | Process Creation, 4688 |
| DS Access | Did a directory attribute change? | Directory Service Changes, 5136 |
| Logon/Logoff | Which computer accepted or rejected a session? | Logon, 4624 or 4625 |
| Object Access | Which protected resource was used? | File System, 4663 [an audited right was exercised on a file or folder] |
| Policy Change | Did an audit setting change? | Audit Policy Change, 4719 [logged independently of its own switch setting] |
| Privilege Use | Was a special system right exercised? | Sensitive Privilege Use, 4673 where applicable |
| System | Did a security-related system event occur? | Security State Change, 4616 for a time change |

**Global Object Access Auditing** adds computer-wide audit rules for files or Registry keys. These can combine with individual rules. Check both before assuming an object has no coverage.

An **event category** in a viewer can describe a provider's task. The categories above select Windows security auditing. Choosing a task in a search has no effect on future recording.

#### A read-only check on your own machine

Use Windows PowerShell as an authorised administrator. `auditpol.exe` is the command-line tool for Windows audit policy. `/list` shows possible choices. `/get` shows the current settings.

```powershell
auditpol.exe /list /category
auditpol.exe /list /subcategory:* /v
auditpol.exe /get /category:*
```

The list includes a **GUID** [unique identifier] for each subcategory when you request details. Display names depend on the Windows language. An example on an English system might show these rows.

```text
Detailed Tracking
  Process Creation                  Success
Object Access
  File System                       No Auditing
```

In this example Windows can report a new process. A file audit entry alone cannot make the File System subcategory report a write. Do not assume your computer starts with these choices.

#### Match the question to a machine

| Desired evidence | Machine making the decision | Required conditions |
|---|---|---|
| A process starts | Computer running it | Process Creation success. Arguments have a separate switch |
| A specific file changes | File host | File System success and matching audit entries on the object |
| A directory value changes | DC accepting the update | Directory Service Changes success and a matching attribute rule |
| A federation credential check fails | AD FS node handling the request | Service right, Application Generated policy, service event selections and audit detail |
| A scheduled task runs | Computer running the task | Task history channel. Registration has a separate audit event |

Defaults vary with release, role and existing policy. A collector does not enable a missing audit rule. A new policy cannot generate historical records.

#### References

[Microsoft auditpol list](https://learn.microsoft.com/en-us/windows-server/administration/windows-commands/auditpol-list) · [Microsoft auditpol get](https://learn.microsoft.com/en-us/windows-server/administration/windows-commands/auditpol-get) · [4656](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/event-4656) · [4663](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/event-4663)

[Advanced audit policy settings](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/advanced-security-audit-policy-settings)

### 3.2 Save settings before a change

A copy of the starting state tells you precisely what you can restore. Capture it on the machine you plan to change.

#### Choose one exercise

Use a spare Windows machine. Do not run this book as one script. **Elevated** means you started PowerShell using Run as administrator. Read the output after each block.

A **backup** saves settings you might need again. A **rollback** restores only your change. A read-only report can prove the old state even when the report cannot restore it.

| Situation | Where to go after saving the current state |
|---|---|
| One standalone Windows computer | [Local policy exercise](#34-preview-apply-and-undo-a-local-change) |
| Domain test computer managed by a GPO | [Group Policy exercise](#33-apply-one-domain-audit-policy) |
| Read access only | [Read existing records](#23-query-events-in-powershell-and-wevtutil) |
| A server whose owner or policy you cannot identify | Keep the read-only result. Establish who manages it before making changes |

The **repository root** is the top folder of a downloaded copy of [infra-handbook](https://github.com/ajettesla/infra-handbook). The PowerShell examples using `$tools` need its [scripts](https://github.com/ajettesla/infra-handbook/tree/main/02-windows/logging/scripts). You can use the built-in Windows commands without those helpers. Treat script examples as separate choices.

The format **CSV** [table saved as comma-separated text] is used for the policy backup and reports. A **flag** is one on/off choice. Keep the backup file unchanged.

`$out` is your private evidence folder. `$tools` points to the scripts. Define both again when you change machines or start a different PowerShell window. Never reuse a backup from another machine.

> **Privacy before collection.** A process command line [program name and supplied arguments] can include passwords or customer data. Scripts and identity records can expose people and private paths. Use made-up data, limit access and agree on deletion dates. Check your organisation's legal and privacy requirements before expanding collection.

#### Prerequisites

Use a private lab. For the scripts, start at the repository root. Later sections reuse `$tools` and `$out` in this PowerShell session.

#### Steps

##### Capture the starting state

Use elevated Windows PowerShell 5.1 on a dedicated lab machine. The commands below create reports and a private lab folder. They leave policy unchanged. Run the examples from the checkout root in the same session. Save evidence in a private directory restricted to the operator and authorized administrators. Review the access list before putting reports there.

```powershell
$tools = '.\02-windows\logging\scripts'
$out = Join-Path $HOME ("AuditLab-" + $env:COMPUTERNAME + '-' + (Get-Date -Format yyyyMMdd-HHmmss))
New-Item -ItemType Directory -Path $out -ErrorAction Stop | Out-Null
Get-Acl -LiteralPath $out | Format-List Owner,AccessToString
whoami.exe /user
Get-CimInstance Win32_OperatingSystem | Select-Object Caption,Version,BuildNumber
Get-Date -Format o
w32tm.exe /query /status
```

Check the access list before continuing. Stop if unrelated users can read the folder. An analyst with read access alone should use the [query guide](#23-query-events-in-powershell-and-wevtutil).

```powershell
auditpol.exe /backup "/file:$out\before.csv"
if ($LASTEXITCODE -ne 0) { throw 'Audit policy backup failed' }
auditpol.exe /get /category:* /r | Out-File "$out\effective-before.csv" -Encoding utf8
gpresult.exe /scope computer /h "$out\computer.html"
Get-WinEvent -ListLog * -Force -ErrorAction Continue |
    Select-Object LogName,LogType,IsEnabled,RecordCount,LogMode,MaximumSizeInBytes,LogFilePath |
    Export-Csv "$out\channels.csv" -NoTypeInformation -Encoding UTF8
wevtutil.exe gl Security
wevtutil.exe gli Security
```

`gl` shows configuration. `gli` shows log information. An inaccessible log is a permissions issue until checked by an authorized reader. The policy backup excludes service settings, user rights, individual object audit rules and channel settings. Keep those separately in the relevant exercise.

##### Choose the configuration method

- **Managed computer** — [make a limited Group Policy change](#33-apply-one-domain-audit-policy).
- **Unmanaged practice machine** — [preview a local change and restore it](#34-preview-apply-and-undo-a-local-change).
- **Need a source name or trace?** See [channel locations](#13-how-windows-groups-events) and [trace sessions](#39-use-an-analytic-or-debug-trace-briefly).

#### What you should see

`before.csv` is a policy backup. `effective-before.csv` is a readable report. `channels.csv` records channel settings. Check the files before changing policy.

```powershell
Get-ChildItem -LiteralPath $out | Select-Object Name,Length,LastWriteTime
```

#### If it goes wrong

A domain policy report may be unavailable on a workgroup computer. An empty backup or denied channel read must be investigated before relying on that result. Do not use the report as restore input.

#### End the test safely

Restore only what the experiment changed. For a GPO, return the test setting to its prior state or remove just the isolated test link, refresh computer policy and compare effective output again. For local settings, use the saved flags under the same subcategory in Local Security Policy. If only one flag was added, return only that flag to its previous value. Preserve pre-existing successes and failures. Never reset an entire machine's audit policy to correct one flag.

Retain the original evidence. Check the prior size, retention mode, oldest record and free space before changing a channel. A busy DC can overwrite records before collection. Compare a new source record with its [delivered copy](#56-prove-delivery-from-source-to-detection).

#### References

[Microsoft advanced audit policies](https://learn.microsoft.com/en-us/windows-server/identity/ad-ds/plan/security-best-practices/advanced-audit-policy-configuration) · [Audit policy recommendations](https://learn.microsoft.com/en-us/windows-server/identity/ad-ds/plan/security-best-practices/audit-policy-recommendations) · [auditpol get](https://learn.microsoft.com/en-us/windows-server/administration/windows-commands/auditpol-get) · [auditpol set](https://learn.microsoft.com/en-us/windows-server/administration/windows-commands/auditpol-set) · [wevtutil](https://learn.microsoft.com/en-us/windows-server/administration/windows-commands/wevtutil) · [About ETW](https://learn.microsoft.com/en-us/windows/win32/etw/about-event-tracing) · [logman query](https://learn.microsoft.com/en-us/windows-server/administration/windows-commands/logman-query) · [Logging index](#contents)

### 3.3 Apply one domain audit policy

A domain policy sets the same choice on a defined group of computers. Start with one lab computer and one observable result.

#### Prerequisites

Use an account allowed to create, edit and link the test policy. Prepare [the existing settings report](#32-save-settings-before-a-change) and a separate lab computer OU [directory container]. Avoid changing default domain policies.

#### Link a test policy to one computer group

1. Open Group Policy Management (`gpmc.msc`) on the machine used for domain administration.
2. Locate the lab OU containing the test computer account. Check which computers would receive a new policy.
3. Right-click that OU. Choose **Create a GPO in this domain, and Link it here**. Name it `Lab-Process-Audit`.
4. Confirm the link and its security filtering [which computers can apply the policy]. Keep the required read permissions. Stop if any production computer could receive the change.
5. Right-click the new GPO and select **Edit**. Use the computer settings below.

Do this once in a test domain. **Replication** means that domain controllers share changes. It may take time for a computer to see the latest policy.

#### Steps

Keep DCs in their normal OU. Use a separate policy for AD FS servers. Leave the default domain policies unchanged. Save the link, filtering and previous settings for comparison.

1. Open **Computer Configuration → Policies → Windows Settings → Security Settings**.
2. Under **Local Policies → Security Options**, enable **Audit: Force audit policy subcategory settings (Windows Vista or later) to override audit policy category settings** for this advanced-policy design. Resolve any legacy category policies first.
3. Go to **Advanced Audit Policy Configuration → Audit Policies**. For this first test choose **Detailed Tracking → Audit Process Creation**. Select **Configure the following audit events** and Success. Preserve any existing approved coverage.
4. On the target run the checks below. `gpupdate` requests a policy refresh. `gpresult` shows which policies applied. Inspect the applied GPOs and the winning value. If excluded, check filtering, replication, link scope and **Microsoft-Windows-GroupPolicy/Operational** before changing anything locally.

```powershell
gpupdate.exe /target:computer /force
gpresult.exe /scope computer /r
auditpol.exe /get /category:*
auditpol.exe /list /subcategory:* /v
```

##### Test one change

Under **Detailed Tracking → Audit Process Creation** select Success for the pilot. Keep any required failure setting already in place. Record the earlier GPO [Group Policy Object] state and target scope. Refresh after applying the change.

```powershell
gpupdate.exe /target:computer /force
gpresult.exe /scope computer /r
auditpol.exe /get /subcategory:"Process Creation"
```

#### What you should see

The test policy appears in the applied computer policies. The Process Creation row should include Success. Then [start one harmless process](#36-record-process-creation-and-arguments). Check the source before the collector.

#### If it goes wrong

| Symptom | Check |
|---|---|
| Policy absent | Computer OU, link state, security filtering and replication between DCs |
| Policy applied but wrong flag | Another policy won, or a legacy category conflicts. Inspect the computer report and GroupPolicy/Operational |
| No command line | Argument capture is independent of the process audit |

#### Restore and verify

Return the setting to its saved value in the test GPO. If the link was temporary, remove only that link after checking its scope. Refresh again. Compare the effective flags with the original report. Local edits can disappear at the next domain refresh.

#### References

[Advanced audit policy settings](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/advanced-security-audit-policy-settings)

### 3.4 Preview, apply and undo a local change

A local experiment shows which setting produces an event on one computer.

#### Prerequisites

Use an elevated Windows PowerShell session on an unmanaged practice computer. Complete [the backup](#32-save-settings-before-a-change) in this session. Stop if a domain policy controls the setting.

#### Understand the preview

A **marker** [unique harmless text used to find your test] helps distinguish the new run. `cmd.exe` is the Windows command interpreter. `/d` skips its automatic startup commands. `/c` runs one command and exits. `echo` prints your text.

For this helper, `-Plan` prints proposed commands. Running without `-Apply` reads policy. `-WhatIf` previews a proposed change. The later `-Apply` example writes settings. A preview alone cannot produce the promised event.

The local graphical policy editor is available only on supported editions. A managed computer belongs in the domain procedure. A command-line field may still be empty after a successful 4688. The process exercise explains that separate option.

#### Steps

**Local lab alternative.** Use `secpol.msc` → Advanced Audit Policy Configuration → System Audit Policies, or the local `auditpol.exe /set` commands in each section. A managed refresh can overwrite them. Use one owner for each setting. On a non-English installation find the local name or GUID [unique setting identifier] with the list command. The sample helper uses English names and stops if a selected name cannot be read.

##### Preview, apply and check one area

These are alternatives to entering the role's individual local commands. Use the previous `$out` and `$tools` values. The first example works on a member computer. Use a separate preview for a DC or federation node.

```powershell
& "$tools\Set-LabAuditPolicy.ps1" -Area Process -Plan | Format-List Command
& "$tools\Set-LabAuditPolicy.ps1" -Area Process
& "$tools\Set-LabAuditPolicy.ps1" -Area Process -Apply -BackupDirectory $out -WhatIf
```

Only after reviewing the proposed commands on a lab host with locally controlled settings, use the following.

```powershell
& "$tools\Set-LabAuditPolicy.ps1" -Area Process -Apply -BackupDirectory $out
auditpol.exe /get /subcategory:"Process Creation"
$since = Get-Date
cmd.exe /d /c "echo AUDIT-LAB-042"
Get-WinEvent -FilterHashtable @{LogName='Security'; Id=4688; StartTime=$since} |
    Where-Object { $_.ToXml() -match 'cmd\.exe' } |
    Select-Object TimeCreated,MachineName,ProviderName,Id,RecordId
```

Expect a new process record when the policy is active. The marker text requires [separate command-line capture](#36-record-process-creation-and-arguments). `-Plan` only lists commands. `-WhatIf` previews the write. `-Apply` asks for confirmation, backs up policy, enables the selected flags and rereads them. A multi-setting change can stop partway. Compare every row with the backup after any error.

| Area | Where to use it | Separate setup |
|---|---|---|
| DCAccounts, DCTickets | DC | [Account operations](#62-ad-accounts-computers-and-groups) or [new ticket requests](#67-ntlm-kerberos-and-logon-results) |
| DCChanges, DCAccess | DC | [Matching audit entries](#63-ad-object-changes-and-access) |
| Federation | AD FS node | [Service right and farm settings](#66-ad-fs-sign-in-and-token-auditing) |
| Logon, Process, Services, Tasks, Policy | Receiving or executing host | Select only the area needed. Task history and command-line fields have their own settings |
| Files, Registry, Shares, CA | File server, endpoint or certification authority | [Object rules and shares](#615-ntfs-files-and-network-shares), [CA audit filter](#69-ad-cs-issuance-and-template-auditing) |

#### What you should see

The preview prints `auditpol.exe /set /subcategory:"Process Creation" /success:enable`. The next read shows the existing state. Only the confirmed apply step changes it. A subsequent 4688 should identify the new process.

#### If it goes wrong

Confirm installed subcategory names with `auditpol.exe /list /subcategory:* /v`. The helper expects English. If a change stops halfway, compare every affected flag with the original report.

#### Restore and verify

Open `secpol.msc` → Advanced Audit Policy Configuration → System Audit Policies → Detailed Tracking → Audit Process Creation. Restore the saved success and failure selections and the original configured state. For a local command test restore only the flag you added, using the same method. Recheck with `auditpol.exe /get /subcategory:"Process Creation"`. Keep existing monitoring enabled.

A full `auditpol /restore` replaces more than one flag. Avoid using it to undo one small experiment.

#### References

[Advanced audit policy settings](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/advanced-security-audit-policy-settings) · [Policy backup](https://learn.microsoft.com/en-us/windows-server/administration/windows-commands/auditpol-backup) · [Restore scope](https://learn.microsoft.com/en-us/windows-server/administration/windows-commands/auditpol-restore)

### 3.5 File and Registry audit rules

A user can have permission to write a file while Windows records no file-access event. The permission and the audit rule have separate jobs.

#### Prerequisites

Use a spare member server with a disposable file and a separate ordinary test identity.

Record the [starting settings](#32-save-settings-before-a-change) before any change. Use only your own isolated lab. Follow the domain policy owner for managed computers.

#### Steps

A DACL [list of permission rules] decides whether access is allowed. A SACL [list of audit rules] selects the identities, operations and outcomes to record. Changing the auditing page does not grant access. An audit of successful writes will remain quiet during reads or denied writes. Some global object audit settings can add coverage. Check them before concluding there is no rule.

##### Reproducible file exercise on a member

1. Create `C:\LabAudit` with a disposable `note.txt`. Give the test user Modify on this folder only. Enable Object Access → Audit File System → Success and Failure on the file server.
2. In folder Properties → Security → Advanced → Auditing → Add, select that user. Choose Success, This folder, subfolders and files, and advanced rights for Create files/write data and Append data. Check the file actually received the inherited entry. To test denials separately add a Failure entry for a right the test user lacks on a second read-only file.
3. As the ordinary user append a line using `Add-Content -LiteralPath C:\LabAudit\note.txt -Value 'LAB-FILE-042'`. Read it once. Compare the records for the write and the read.
4. As the investigator find Security 4656 [handle requested] and 4663 [an audited right used]. Match object path, subject SID, logon ID, process and handle within the same machine and short time. A denied request can appear in 4656 failure. 4663 is a success event. For deletion, 4660 may need a related handle event to recover the path.
5. Remove just the test audit entry and test folder after preserving results. Avoid a recursive “Everyone, every operation” audit on a busy volume.

##### Compare with a Registry value

The same two decisions apply to a key. Enable the Registry subcategory and add a rule for Set Value on the lab key. Use [the Registry exercise](#614-registry-value-auditing) for a controlled write. For a directory attribute, use [the DC procedure](#63-ad-object-changes-and-access).

| Operation | Required subcategory | Rule on the target | Evidence |
|---|---|---|---|
| Append text | File System | Successful Write Data or Append Data | 4663 with the file and right |
| Update a value | Registry | Successful Set Value | 4657 with key and value name |
| Change a description | Directory Service Changes | Successful Write description | 5136 with the changed attribute |

#### What you should see

A write by the selected account should match. A read alone should not match the write condition. Other auditing may still record a read.

#### If it goes wrong

Inspect the actual identity, selected success or failure, object inheritance and global audit rules. Check the host storing the file.

#### Restore and verify

Keep a private copy of results. Remove only the entry and files created for this lab. Restore the test subcategory and verify any existing audit entries remain.

#### References

- Related lesson: [Users, groups and permissions](../../accounts/docs/accounts-complete.md).
- [System Audit Policy recommendations](https://learn.microsoft.com/en-us/windows-server/identity/ad-ds/plan/security-best-practices/Audit-Policy-Recommendations) · Microsoft
- [5136(S) A directory service object was modified. - Windows 10](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/event-5136) · Microsoft
- [Audit Directory Service Access - Windows 10](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/audit-directory-service-access) · Microsoft
- [Command line process auditing](https://learn.microsoft.com/en-us/windows-server/identity/ad-ds/manage/component-updates/command-line-process-auditing) · Microsoft
- [Audit File System - Windows 10](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/audit-file-system) · Microsoft
- [SystemPropertiesType Complex Type - Win32 apps](https://learn.microsoft.com/en-us/windows/win32/wes/eventschema-systempropertiestype-complextype) · Microsoft

### 3.6 Record process creation and arguments

A process can appear in Security without its arguments. Test these two results separately.

#### Prerequisites

Use a dedicated Windows 11 or Server 2022 lab computer with Security read access.

Record the [starting settings](#32-save-settings-before-a-change) before any change. Use only your own isolated lab. Follow the domain policy owner for managed computers.

#### Steps

##### 1. Choose the computer that runs the process

Under **Advanced Audit Policy Configuration → Audit Policies → Detailed Tracking → Audit Process Creation**, select Success. Use [domain policy](#33-apply-one-domain-audit-policy) or the [standalone procedure](#34-preview-apply-and-undo-a-local-change). Keep the original flags. Process Termination is a separate setting for 4689.

##### 2. Test the event before filtering for arguments

Run this in Windows PowerShell on that machine. The input contains no secrets.

```powershell
auditpol.exe /get /subcategory:"Process Creation"
$start = Get-Date
cmd.exe /d /c "echo LAB-PC-042"
Get-WinEvent -FilterHashtable @{LogName='Security';Id=4688;StartTime=$start} -ErrorAction Stop |
    ForEach-Object {
        [xml]$x = $_.ToXml()
        $fields = @{}
        foreach ($node in $x.Event.EventData.Data) {
            $fields[$node.GetAttribute('Name')] = $node.InnerText
        }
        if ($fields.NewProcessName -like '*\cmd.exe') {
            [pscustomobject]@{
                Time = $_.TimeCreated
                User = $fields.SubjectUserName
                RecordId = $_.RecordId
                Image = $fields.NewProcessName
                ProcessId = $fields.NewProcessId
                ArgumentsPresent = [bool]$fields.CommandLine
                TestText = $fields.CommandLine -like '*LAB-PC-042*'
            }
        }
    }
```

This query treats XML as named fields. `ForEach-Object` visits each matching event. `$_` means the current event. `@{}` starts an empty table. The loop stores the text of each field under its name. The final object displays selected values without printing the entire command line.

A shortened invented result might look like this.

```text
User             : priya
RecordId         : 9138
Image            : C:\Windows\System32\cmd.exe
ProcessId        : 0x1830
ArgumentsPresent : False
TestText         : False
```

The record proves the program started. In this example you cannot identify the exact echo command from the stored arguments.

Compare the process start time, path and user if several shells appear. The visible echo alone cannot prove logging worked.

##### 3. Add the separate field only when needed

> **Command lines can expose passwords**
>
> This control affects other processes on the computer too. Review [privacy and access](#42-protect-evidence-and-investigate-gaps) before enabling it. Use a dedicated machine and harmless arguments.

In the computer policy editor open **Administrative Templates → System → Audit Process Creation → Include command line in process creation events**. Record its earlier state. Enable the setting for the lab only. Refresh the computer policy and repeat step 2 with a new process.

```powershell
gpupdate.exe /target:computer
Get-ItemProperty -LiteralPath 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System\Audit' -Name ProcessCreationIncludeCmdLine_Enabled
```

A value of 1 is supporting evidence. The newly recorded command line is the proof. For optional exit tracking select **Audit Process Termination → Success**. Compare 4689 ProcessId to 4688 NewProcessId on the same machine within that process lifetime.

#### What you should see

| Example | Meaning |
|---|---|
| No row for cmd.exe | Check process creation on this computer and whether your query ran too early |
| 4688, ArgumentsPresent False | Process creation worked. This record lacks arguments |
| 4688, TestText True | The marker survived into the CommandLine field |

#### If it goes wrong

Check the Security reader account, applied policy and time window. An older 4688 cannot gain new fields after a policy change.

#### Restore and verify

Restore the earlier argument setting and process flags using their original owner. Refresh, start a new shell and compare the result. Protect existing records even after the setting is restored.

#### References

[Microsoft process command-line auditing](https://learn.microsoft.com/en-us/windows-server/identity/ad-ds/manage/component-updates/command-line-process-auditing) · [4688](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/event-4688)

### 3.7 PowerShell logging across two shells

Windows PowerShell and PowerShell 7 can write to different channels. Process creation alone cannot show what happened inside the shell.

#### Three different records of a command

A **module** packages PowerShell commands. A **script block** is a unit of PowerShell code. A **transcript** is a text record of a shell session.

| Question | Evidence | What it misses |
|---|---|---|
| Did the shell start? | Security 4688 for the shell process | Commands later typed into that session |
| Which selected module command ran? | Module logging, 4103 where enabled | Other modules outside the selection |
| What code did the engine process? | Script block logging, 4104 | Successful completion of every operation |
| What appeared in the shell? | Transcript text file | A complete account of every background operation |

Do not collect real secrets. Review access to both event channels and transcript folders.

#### Prerequisites

Start on a Windows practice host with Windows PowerShell 5.1. PowerShell 7 is optional. Check [privacy controls](#42-protect-evidence-and-investigate-gaps) first.

[Save the earlier policy and channel state](#32-save-settings-before-a-change). Keep the Windows build, shell version and test time with your observations.

#### Steps

For other execution evidence use [process creation](#36-record-process-creation-and-arguments), [services](#619-service-installation-and-state), [tasks](#620-scheduled-task-changes-and-execution) or [Sysmon](#38-choose-a-sysmon-test-configuration).

##### Configure Windows PowerShell 5.1 by policy

Use **Computer Configuration → Policies → Administrative Templates → Windows Components → Windows PowerShell**. On a single locally managed VM use `gpedit.msc` and the same path without Policies. On a domain host check gpresult before editing anything.

| Policy | Pilot selection | Evidence |
|---|---|---|
| Turn on Module Logging | Enabled → Show → Microsoft.PowerShell.Management and Microsoft.PowerShell.Utility | 4103 pipeline and command details for selected modules |
| Turn on PowerShell Script Block Logging | Enabled | 4104 script text. One script block can span many messages |
| Log script block invocation start / stop events | Option inside Script Block Logging. Temporary only | 4105 start, 4106 stop. Very high volume on automation servers |
| Turn on PowerShell Transcription | Enabled. Specify a restricted output directory and Include invocation headers | Text files containing input and output. Collect separately and restrict readers |

The selected path must already allow intended writers to create transcript files without giving users broad read access to other sessions. Test with the real execution identity, including scheduled tasks. Protect the destination, retention, backup and transit. A missing transcript can be a permissions or path problem independent of 4104.

```powershell
$root = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\PowerShell'
Get-ItemProperty "$root\ModuleLogging" -ErrorAction Continue
Get-ItemProperty "$root\ModuleLogging\ModuleNames" -ErrorAction Continue
Get-ItemProperty "$root\ScriptBlockLogging" -ErrorAction Continue
Get-ItemProperty "$root\Transcription" -ErrorAction Continue
Get-WinEvent -ListLog 'Microsoft-Windows-PowerShell/Operational','PowerShellCore/Operational' -ErrorAction Continue
```

Inspect EnableModuleLogging, selected module strings, EnableScriptBlockLogging, EnableScriptBlockInvocationLogging, EnableTranscripting, OutputDirectory and EnableInvocationHeader. A missing path means that particular policy key is absent. An isolated VM can set the 5.1 script policy directly after backing up the original values. Use one configuration owner.

```powershell
$key = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\PowerShell\ScriptBlockLogging'
if (!(Test-Path $key)) { New-Item -Path $key -Force | Out-Null }
New-ItemProperty -Path $key -Name EnableScriptBlockLogging -PropertyType DWord -Value 1 -Force
wevtutil.exe sl Microsoft-Windows-PowerShell/Operational /e:true
```

##### PowerShell 7 and protection

On a Windows installation of PowerShell 7 use `pwsh.exe` and check `$PSHOME`. Verify the PowerShellCore provider. If missing after a ZIP installation, run the matching installation's `& "$PSHOME\RegisterManifest.ps1"` from elevated **pwsh** where supplied. Use the shipped PowerShell Core policy templates under Administrative Templates → PowerShell Core. The `InstallPSCorePolicyDefinitions.ps1` helper, where shipped, installs templates locally. A domain central store needs its own reviewed template update. Select the equivalent policies or explicitly choose the Windows PowerShell policy fallback when supported. Inspect `HKLM\SOFTWARE\Policies\Microsoft\PowerShellCore`. Validate each executable with a new process.

For sensitive environments evaluate **Windows Components → Event Logging → Enable Protected Event Logging**. Provide the public document-encryption certificate using a supported policy format. Retain its private decryption key only on an authorized analysis system. Pilot decryption with `Unprotect-CmsMessage` there and check whether downstream detection still has the fields it requires. Protected Event Logging applies to participating providers. Separately secure transcripts, 4688 and Sysmon output.

##### Prove one marker for each shell

```powershell
$since = Get-Date
powershell.exe -NoProfile -Command "Write-Output 'LAB-PS51-042'; Get-Process -Id 0"
if (Get-Command pwsh.exe -ErrorAction SilentlyContinue) {
    pwsh.exe -NoProfile -Command "Write-Output 'LAB-PS7-042'; Get-Process -Id 0"
}
foreach ($log in 'Microsoft-Windows-PowerShell/Operational','PowerShellCore/Operational') {
    Get-WinEvent -FilterHashtable @{LogName=$log;Id=4103,4104,4105,4106;StartTime=$since} -ErrorAction Continue |
        Select-Object TimeCreated,ProviderName,Id,RecordId,Message
}
Get-WinEvent -FilterHashtable @{LogName='Security';Id=4688,4689;StartTime=$since} |
    Where-Object { $_.ToXml() -match 'powershell.exe|pwsh.exe' } |
    Select-Object TimeCreated,Id,RecordId,Message
```

Expect the markers in the matching provider's 4104 if script logging is active and unencrypted. Group fragments by original computer, provider and ScriptBlockId, order by MessageNumber and compare MessageTotal. Do not join by the text alone. An occasional automatic warning is insufficient to prove that full logging is enabled. For transcripts check the secured folder and timestamp. Test a new process after every policy change. Compare the original XML with the [collected record](#56-prove-delivery-from-source-to-detection).

#### What you should see

Look for the correct shell marker in 4104 where enabled. Module logging uses 4103. A transcript is a separate text file.

#### If it goes wrong

Check the executable and provider, policy scope and fresh shell start. Inspect the full message sequence if the script spans several events.

#### Restore and verify

Restore only the lab policy and prior channel state. Restore any earlier Registry value or remove only a value introduced for this exercise. Close the test sessions and verify a new shell. Protect transcript files.

#### References

[Windows PowerShell 5.1 logging](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.core/about/about_logging?view=powershell-5.1) · [PowerShell Core policies](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.core/about/about_group_policy_settings) · [Windows logging and protection](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.core/about/about_logging_windows?view=powershell-7.5)

### 3.8 Choose a Sysmon test configuration

**Sysmon** [System Monitor] is a separate monitoring source. Its configuration decides which events it records. A **process GUID** identifies a process across related Sysmon events.

Compare two observations of the same exercise. Security 4688 depends on Windows process auditing. Sysmon 1 depends on a running Sysmon installation and its filters. Seeing one does not guarantee the other.

**DNS** [Domain Name System] resolves names into records such as network addresses. **WMI** [Windows Management Instrumentation] lets programs query and manage Windows. Sysmon can record selected activity involving both.

#### Prerequisites

Use an isolated domain member with permission to manage the service. Start with [signed installation and the small sample](../../collection/docs/collection-complete.md).

Record the [starting settings](#32-save-settings-before-a-change) before any change. Use only your own isolated lab. Follow the domain policy owner for managed computers.

#### Steps

| File | Purpose | First check |
|---|---|---|
| [sysmon-lab.xml](https://github.com/ajettesla/infra-handbook/blob/main/02-windows/collection/config/sysmon-lab.xml) | Small process filter | Start `cmd.exe` and find Sysmon 1 |
| [sysmon-visibility.xml](https://github.com/ajettesla/infra-handbook/blob/main/02-windows/logging/config/sysmon-visibility.xml) | Broader lab coverage | Match a file created under `C:\LabAudit\` and a request for a lab DNS name |

Run `cmd.exe /d /c "echo LAB-SYSMON-042"` once with the small configuration installed. Compare the provider and event time to 4688. The next block changes the active configuration. Only use it after saving a known-good source XML and checking the supported schema. A new XML replaces the previous choice. Do not apply it to a managed installation.

Check the supported schema [configuration format] with `Sysmon64.exe -s`. A supplied XML file replaces the current rules. Review it before using it on a test host.

```powershell
.\Sysmon64.exe -c
.\Sysmon64.exe -c .\02-windows\logging\config\sysmon-visibility.xml
Get-WinEvent -FilterHashtable @{
    LogName='Microsoft-Windows-Sysmon/Operational'
    Id=1,11,12,13,14,16,19,20,21,22
    StartTime=(Get-Date).AddMinutes(-10)
} | Select-Object TimeCreated,Id,RecordId,Message
```

Confirm configuration change 16 where supported. Run the Registry and file lab against C:\LabAudit and HKLM\SOFTWARE\HandbookAudit. Query a lab name with powershell.exe. The sample includes selected shell processes, file creation, Registry, WMI registration and DNS events. It cannot reconstruct historical changes. Restore the previous reviewed file, check service state and repeat an approved control. Watch event volume. Avoid feeding full command or script contents to unrestricted indexes.

#### What you should see

Expect a matching process in Sysmon Operational. Check ProcessGuid and image. Use the [30-event reference](../../collection/docs/collection-complete.md) to identify what the active filter selects.

#### If it goes wrong

Compare installed version, active configuration, exclude rules and channel name. A missing network event is expected if that family is disabled.

#### Restore and verify

Reapply the known-good XML with the supported Sysmon configuration command. Read the active configuration again and repeat the marker. Keep managed protection in place.

#### References

[Sysmon event definitions](https://learn.microsoft.com/en-us/sysinternals/downloads/sysmon)

### 3.9 Use an analytic or debug trace briefly

A trace records detailed operations that routine channels may omit. Limit its duration and who can read it.

#### Prerequisites

Use an approved test host. Choose one issue, a stop time and a private destination. Record the prior channel state.

Record the [starting settings](#32-save-settings-before-a-change) before any change. Use only your own isolated lab. Follow the domain policy owner for managed computers.

#### Steps

##### Trace one component with ETW

ETW [Event Tracing for Windows] lets a provider publish activity to an active trace session. A controller selects the provider, event level, filters and destination. A reader decodes the resulting events using the provider's definitions. An enabled trace can write a short-lived ETL file even when no related event appears in Security.

```powershell
logman.exe query -ets
logman.exe query providers | Select-String 'WMI-Activity|DNS|ADFS'
Get-WinEvent -ListProvider '*WMI-Activity*' | Select-Object Name,LogLinks
Get-WinEvent -ListLog '*WMI-Activity*' -Force | Select-Object LogName,IsEnabled,LogFilePath
```

The first command lists current trace sessions. The second lists matching installed providers. A registered provider is not evidence of a running session. For an end-to-end example use the [WMI Trace exercise](#610-wmi-and-winrm-logging) or the [DNS analytical ETL exercise](#617-dns-changes-queries-and-debug-files). Note the session owner and current state, agree on a time limit, reproduce once and stop only your own capture. Read a closed ETL using `Get-WinEvent -Path $trace -Oldest` with the saved path. Check the time range, any lost-event indicators and resulting size. Empty output can mean missing provider metadata, an over-selective filter or a different machine.

###### A controlled capture

1. In Event Viewer choose **View → Show Analytic and Debug Logs**. Locate the exact installed channel and inspect Properties. Stop if enabling it could discard existing evidence.
2. Follow [WMI Trace](#610-wmi-and-winrm-logging) or [DNS Analytical](#617-dns-changes-queries-and-debug-files) for the specific service. Record start time and reproduce one approved operation.
3. End only your own collection. Some analytic files must close before reading. Compare the event time to the original operation. Record duration and file size.

#### What you should see

A time-bounded file or channel contains records from the chosen provider. A matching Security ID is not required.

#### If it goes wrong

Confirm the provider ran on this machine. Check selection, disk space, lost events and whether the session was active at the time.

#### Restore and verify

Restore the original channel state. Check that your trace ended and ordinary collection still works. Protect the trace like an account report.

#### References

[Microsoft event channels](https://learn.microsoft.com/en-us/windows/win32/wes/defining-channels) · [Microsoft Get-WinEvent](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.diagnostics/get-winevent?view=powershell-7.5)

#### Check your understanding of Part 3

- Match the setting to the machine making the decision.
- Some events require a second rule or a separate field setting.
- A later policy change cannot recreate a missed action.

**Question.** Why can 4688 appear without the command line?

**Answer.** Process creation and argument capture have separate controls. Verify a new process after the change.

[Back to contents](#contents)

## Part 4 Protect

The previous part created records. This part asks whether they will still exist when you need them. Decide how long you must keep them, who may read them and which copy you can trust.

One hour of history might be enough for a demonstration. It may be too short if a computer spends a weekend disconnected.

- [4.1 Size a channel and choose how it fills](#41-size-a-channel-and-choose-how-it-fills)
- [4.2 Protect evidence and investigate gaps](#42-protect-evidence-and-investigate-gaps)
- [4.3 Measure volume, noise and cost](#43-measure-volume-noise-and-cost)

### 4.1 Size a channel and choose how it fills

For the detailed operational workflow, see [log lifecycle: rotation, retention, archive, automation and restore](log-lifecycle.md). It distinguishes EVTX channel policy from text-file rollover and ETL traces, with read-only measurement, verified export scripts and Task Scheduler deployment.

A busy computer can replace the evidence you need before a collector reconnects. Measure how many hours your log can hold.

#### Decide what must survive

**Retention** means how long you can still retrieve a record. **Rotation** means what happens as storage fills. **Archiving** means keeping completed files separately. A fixed file size buys different amounts of time on quiet and busy machines.

| Setting | When the maximum is reached | Operational cost |
|---|---|---|
| Circular | Replace the oldest records first | Older evidence can disappear |
| Retain without automatic backup | Keep old entries and stop accepting new ones when full | Someone must handle capacity before it fills |
| AutoBackup | Save a full log and start another where supported | Archived files require space, access controls and cleanup |

The capacity is measured in bytes. One KiB is 1,024 bytes. One MiB is 1,024 KiB. **EPS** means events per second. A busy minute can be more important than the daily average.

#### Prerequisites

Use a disposable lab computer. Inspect live channels read-only first. Changing size requires authorization and a protected copy of existing records.

#### Steps

##### 1. Read capacity and the surviving window

```powershell
$name = 'Application'
$old = Get-WinEvent -ListLog $name -ErrorAction Stop
$old | Format-List LogName,LogMode,FileSize,MaximumSizeInBytes,RecordCount,IsEnabled
wevtutil.exe gl $name
if ($old.RecordCount -gt 0) {
    Get-WinEvent -LogName $name -Oldest -MaxEvents 1 | Select-Object TimeCreated,RecordId
}
```

Record original maximum bytes, retention, autoBackup and free space. Use a representative period and a busy period. File allocation can stay flat during overwrite. Compare surviving times and record rates as well.

##### 2. Estimate the window

An example workload produces 20 events per second at 1,200 bytes each. This is an estimate before storage overhead.

```powershell
$bytesPerSecond = 20 * 1200
[math]::Round($bytesPerSecond * 86400 / 1e9,4)
[math]::Round(512MB / $bytesPerSecond / 3600,2)
```

The result is 2.0736 decimal GB per day and 6.21 hours in 512 MiB [536,870,912 bytes]. A seven-hour outage exceeds that example. Account for bursts and the time required to catch up.

##### 3. Choose a full-log behavior

Open the channel's **Properties** in Event Viewer. The size field uses KB. The `wevtutil` size switch uses bytes.

| Event Viewer choice | Retention and auto-backup | When full |
|---|---|---|
| Overwrite as needed | false, false | Oldest records are replaced |
| Archive when full | true, true | Windows saves a full log and continues. Monitor archive space |
| Do not overwrite | true, false | New records can be lost until space is available. Review special Security log behavior separately |

Changing modes is optional. For this test leave both choices intact. Use one owner for size, either a managed policy or the local setting.

##### 4. Increase a lab log and verify

On an unmanaged practice host use the same session. This example increases Application to 64 MiB only when smaller. Skip it when policy controls size. Use at least 1 MiB in multiples of 64 KiB.

```powershell
$previous = [long]$old.MaximumSizeInBytes
$target = 64MB
if ($previous -lt $target) {
    wevtutil.exe sl $name "/ms:$target"
    if ($LASTEXITCODE -ne 0) { throw 'Log resize failed' }
}
Get-WinEvent -ListLog $name | Select-Object LogName,MaximumSizeInBytes,LogMode
```

#### What you should see

If increased, the maximum is `67108864` and the mode is unchanged. If already larger, the original maximum remains. This is a practice value. Base real sizes on the measured gap.

#### If it goes wrong

A size that changes back can mean policy is controlling it. Inspect computer policy and the approved channel configuration. If archives grow, check disk space and the approved transfer or deletion process. Never clear a shared log as a test.

#### Restore and verify

Check the current value and [export required records](#42-protect-evidence-and-investigate-gaps) first. A reduction can lose history. Only on this disposable Application log, if you increased it and no other setting changed, return the saved size through Properties. Alternatively use `wevtutil.exe sl $name "/ms:$previous"`. Reread `wevtutil.exe gl $name`. Confirm the original size, mode and a fresh event.

#### References

[Microsoft wevtutil commands](https://learn.microsoft.com/en-us/windows-server/administration/windows-commands/wevtutil) · [Measure collection overhead](../../collection/docs/collection-complete.md#forwarding-reliability-and-parser-checks)

### 4.2 Protect evidence and investigate gaps

An investigation needs readable records, reliable time and evidence that a saved copy has stayed unchanged.

A **hash** [fixed-length value calculated from file contents] helps compare a saved file with another copy. SHA256 is the method used below. The **clock offset** is the difference between the computer clock and a reference time. DHCP [service that lends network addresses] can produce text logs containing client identifiers.

#### Prerequisites

Use authorized Security read access and a restricted directory from [the starting state exercise](#32-save-settings-before-a-change). Use a dedicated test machine. Follow your organization's privacy rules, permitted purpose and retention period.

> **Review sensitive fields before enabling collection**
>
> Command lines, script blocks and transcripts can capture passwords, tokens and personal data. DHCP and web logs can identify users or devices. Limit who can read and export them. Keep original evidence private and share only a redacted copy [sensitive values removed]. Record the deletion date and any legal hold.

#### Steps

1. Review `wevtutil.exe gl Security`. Inspect channelAccess [the channel's access rules]. Check the collector using its intended account. Avoid giving it broad administrative rights.
2. Record host, operator, time window and offset. Compare `Get-Date -Format o` and `w32tm.exe /query /status`. A clock adjustment can create apparent negative delivery delays.
3. Export the last 15 minutes into the private directory. This reads existing records. It never clears them.

```powershell
$export = Join-Path $out ('security-' + (Get-Date -Format yyyyMMdd-HHmmss) + '.evtx')
wevtutil.exe epl Security $export '/q:*[System[TimeCreated[timediff(@SystemTime) <= 900000]]]'
if ($LASTEXITCODE -ne 0) { throw 'Event export failed' }
Get-FileHash -LiteralPath $export -Algorithm SHA256
Get-WinEvent -Path $export -MaxEvents 3 | Select-Object TimeCreated, Id, RecordId
```

##### Verify the private copy

1. Save the SHA256 result [file fingerprint] with the source, query, record range and collection time in a separately protected record. Store a restricted copy away from the source.
2. Calculate `Get-FileHash -LiteralPath $export -Algorithm SHA256` after setting `$export` to the full path of the analysis copy. Compare the complete value. Matching hashes show unchanged bytes since the recorded calculation. They cannot prove the source was complete.

#### What you should see

An EVTX file, a hash and up to three sample records. A quiet window can contain no records. Confirm an expected event and its original computer before relying on the export.

#### If it goes wrong

| Evidence | Check first |
|---|---|
| Security 1102 or System 104 from the log service | Which log was cleared, actor if available, maintenance record and earlier forwarded copy |
| Security 1101 or 1104 | Audit events dropped or Security log full. Inspect capacity and activity at the time |
| Security 4719 | Which audit choices changed and whether the effective policy still matches the approved baseline |
| Security 4616 | Previous and new times, account, process and clock synchronization |
| Hash differs | Preserve both versions. Check exact file, transfer history and original trusted record before analysis |

Inspect historical records only. Do not clear logs or change system time to manufacture these events. A missing event by itself does not prove deliberate interference.

#### Finish

Keep the original read-only for analysts. Apply the agreed access and disposal process to temporary copies. Confirm forwarding still works.

#### References

[Microsoft wevtutil commands](https://learn.microsoft.com/en-us/windows-server/administration/windows-commands/wevtutil) · [Microsoft 1102](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/event-1102) · [Investigation procedure](../../forensics/docs/forensics-complete.md)

### 4.3 Measure volume, noise and cost

A short burst can fill a log even when the daily average looks safe. Measure a quiet window and a busy one.

#### Prerequisites

Use a lab PC with System read access. This exercise changes no recording settings. Avoid a whole-day query on a busy server.

#### Steps

##### 1. Sample a bounded window

```powershell
$finish = Get-Date
$begin = $finish.AddMinutes(-10)
$query = @{LogName='System'; StartTime=$begin; EndTime=$finish}
$rows = @(Get-WinEvent -FilterHashtable $query -MaxEvents 2001 -ErrorAction Stop)
if ($rows.Count -gt 2000) { throw 'Window too busy. Shorten the period and repeat.' }
$rows | Group-Object ProviderName,Id | Sort-Object Count -Descending |
    Select-Object -First 5 Count,Name
$bytes = ($rows | ForEach-Object {
    [Text.Encoding]::UTF8.GetByteCount($_.ToXml())
} | Measure-Object -Sum).Sum
$seconds = ($finish - $begin).TotalSeconds
[pscustomobject]@{
    Records = $rows.Count
    EPS = [math]::Round($rows.Count / $seconds,3)
    SampleXmlBytes = $bytes
    RawGBPerDay = [math]::Round($bytes / $seconds * 86400 / 1e9,4)
}
```

EPS means events per second. The cap prevents an incomplete sample from looking like a full one. If no records match, verify access and choose a known active window. Record the interval, machine role and observed workload alongside each result.

##### 2. Compare scenarios

| Example input | Calculation | Result |
|---|---|---|
| 50 EPS at 1,200 bytes | 50 × 1,200 × 86,400 | 5.184 GB per day before transport overhead |
| One hour disconnected | 50 × 1,200 × 3,600 | 216 MB waiting to send |
| Delivery at 75 EPS while 50 EPS still arrive | 180,000 waiting events ÷ 25 extra EPS | Two hours to catch up |

Bandwidth is actual transmitted bytes × 8 ÷ seconds. XML size, EVTX disk use, network traffic and billed volume can differ. Compare with destination measurements. Use the applicable charged units and contracted rate for a cost estimate.

##### 3. Decide what to keep

For each frequent event list the investigation it supports, required fields and retention period. Preserve rare failures, policy changes and events needed to connect identities. Scope expensive network successes or debug traces to an approved pilot first. Compare a positive test and a near miss before and after a filter change.

#### What you should see

A ranked list of providers and IDs and an estimate for that window. Repeated approved health checks may dominate. A high count alone does not make an event safe to discard.

#### If it goes wrong

A blocked queue can hide load at the receiver. Compare the same time window on the source, agent and destination. Check time zones and duplicate routes before reducing coverage. Keep private samples outside the repository.

#### References

[Collector comparison and loss checks](../../collection/docs/collection-complete.md#forwarding-reliability-and-parser-checks) · [Microsoft Get-WinEvent](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.diagnostics/get-winevent?view=powershell-7.5)

#### Check your understanding of Part 4

- Measure time covered as well as bytes used.
- Plan for a busy period and a collection outage.
- Protect the copy and the value used to verify it.

**Question.** Is a matching file hash enough to prove the source recorded everything?

**Answer.** No. It compares bytes against a trusted earlier value. It cannot recover missing events.

[Back to contents](#contents)

## Part 5 Collect

You have a readable local record and a plan to keep it. Now follow one copy beyond the source.

Choose one route to start. Sections 5.2–5.4 describe alternatives that can also be combined deliberately. Section 5.5 checks a destination. Section 5.6 follows a record across the chosen route.

The smallest useful experiment is a copy of one System record. The later examples use directory and sign-in events to expose missing fields.

- [5.1 Why collect centrally](#51-why-collect-centrally)
- [5.2 Forward Windows events to a collector](#52-forward-windows-events-to-a-collector)
- [5.3 Read events and files with Bindplane](#53-read-events-and-files-with-bindplane)
- [5.4 Configure one Splunk forwarder input](#54-configure-one-splunk-forwarder-input)
- [5.5 Check the Google SecOps parser](#55-check-the-google-secops-parser)
- [5.6 Prove delivery from source to detection](#56-prove-delivery-from-source-to-detection)

### 5.1 Why collect centrally

A local log answers questions about one computer. A central copy lets you compare several computers after a machine disconnects.

#### Learn the parts of a collection route

A **source** is the original computer or file. An **agent** reads data on a machine and sends it. A **receiver** accepts the data. A **parser** converts the raw record into named fields. A **detection rule** checks whether those fields meet a condition.

An **index** is a searchable destination. **Ingestion time** is when a platform accepts data. **Event time** is when the source says the activity occurred. Their difference includes transport, processing and any clock error.

A **client** asks a server for a service. A **ticket** is reusable proof that the client can present to a service. **Kerberos** is a sign-in protocol [set of rules for communication] using tickets. **NTLM** uses a challenge and a response instead. Windows Remote Management **(WinRM)** supports remote management and Windows event forwarding.

A **service account** is the identity a background service uses. An agent can run under a different account from the person testing a query.

#### Choose a control record first

Suppose PC01 already forwards System events. A **control record** is an event you can recognise at both ends. Use a new record covered by the subscription. Some subscriptions collect only future activity.

| Detail | PC01 | WEC01, the collector |
|---|---|---|
| Where you search | System | ForwardedEvents |
| Computer named in the event | PC01 | PC01 when the original source is preserved |
| Provider and event ID | Service Control Manager, 7036 | Same pair |
| Source time | 10:15:02 UTC | Same original time, even if delivery was later |
| Service and state | Print Spooler, running | Compare the same values |

These are example values. Choose your own matching event. A local record number can change in another log. A match on the provider, computer, time and event data is stronger than a match on 7036 alone.

#### One request, three decisions

A client asks for a file. A directory server may issue a ticket. The file server checks access. An investigator needs the time, user, source and result from different machines.

```mermaid
flowchart TD
    A["Source event channel"] --> B{"Collection route"}
    B --> C["Direct agent"]
    B --> D["Windows forwarding"]
    D --> E["Collector channel"]
    E --> F["Collector agent"]
    G["Service text files"] --> H["File input"]
    C --> I["Receiver"]
    F --> I
    H --> I
    I --> J["Parsed fields"]
    J --> K["Detection rule"]
```

The direct agent and forwarding path are alternatives for the same event. A central copy can survive loss of the endpoint only after delivery. Events can still expire locally during a long outage.

#### Choose one route

| Path | One initial source | Verify first |
|---|---|---|
| Windows Event Forwarding (WEF) | Domain computer forwards events to WEC01. Agent reads ForwardedEvents there | Subscription status, original computer and XML at WEC01 |
| Bindplane | Agent reads the local event channel or dedicated text file input | Applied configuration, read access, selected record, exported body |
| Splunk Universal Forwarder (UF) | One enabled input per intended source | Active input, receiving index, timestamp, complete raw event |

Start with one path per destination to prevent duplicates. A second path with a separate index is useful for comparison. Save the source host, service account, collection start, query version and clock offset. Never send diagnostic data, passwords, tokens, full transcripts or private keys to a general lab index.

A subscription selects events. An agent reads and transports them. A parser extracts fields. A detection checks a condition. Each can succeed while the following stage fails. Collect the same marker at each boundary when testing.

[Windows forwarding](#52-forward-windows-events-to-a-collector) · [Bindplane](#53-read-events-and-files-with-bindplane) · [Splunk](#54-configure-one-splunk-forwarder-input) · [Google SecOps](#55-check-the-google-secops-parser)

#### References

[Microsoft Windows Event Forwarding](https://learn.microsoft.com/en-us/windows/security/operating-system-security/device-management/use-windows-event-forwarding-to-assist-in-intrusion-detection)

### 5.2 Forward Windows events to a collector

Windows Event Forwarding (WEF) delivers selected records. Windows Event Collector (WEC) receives them without changing the source audit policy.

#### Prerequisites

Use a trusted lab domain with source permission, WEC01, an authorized subscription administrator and working name resolution. Begin with one intended computer.

Record the [starting settings](#32-save-settings-before-a-change) before any change. Use only your own isolated lab. Follow the domain policy owner for managed computers.

#### Steps

1. Use [the domain setup](../../collection/docs/collection-complete.md) for WinRM, domain trust and limited reader permissions. On WEC01 run `wecutil.exe qc` for initial setup. Create **source computer initiated** subscriptions LabDC and LabADFS in Event Viewer → Subscriptions. Give each only the appropriate computer group and set Forwarded Events as destination.
2. Under Select Events → XML → Edit query manually paste the [DC QueryList](https://github.com/ajettesla/infra-handbook/blob/main/02-windows/logging/config/wef-dc.xml) or [AD FS QueryList](https://github.com/ajettesla/infra-handbook/blob/main/02-windows/logging/config/wef-adfs.xml). These files contain selectors only. The DC list intentionally omits broad 4662 reads. The federation list selects 1200–1207 in Security and critical, error and warning records from AD FS/Admin. Add 1210 explicitly to the Security clause if needed.
3. Set **Computer Configuration → Policies → Administrative Templates → Windows Components → Event Forwarding → Configure target Subscription Manager** on the source computer group. For a trusted Kerberos lab use `Server=http://WEC01.lab.example:5985/wsman/SubscriptionManager/WEC,Refresh=60`. Limit the listener and firewall to intended hosts. Follow the separate certificate and HTTPS configuration for other trust boundaries.
4. On each source check NETWORK SERVICE's effective read access to the selected log, leaving existing rights in place. On a DC consider the domain-wide scope of built-in groups. Use a scoped change authorized for the source, never broad administrative rights. A successful administrative query does not establish agent access.
5. Refresh computer policy, check activation and then repeat the lab change. Inspect forwarding and collector channels discovered below. The refresh interval controls subscription checks. Delivery can take longer.

```powershell
# On a source
gpupdate.exe /target:computer
Get-WinEvent -ListLog '*Forward*' -Force | Select-Object LogName,IsEnabled,RecordCount
$xml = Get-Content '.\02-windows\logging\config\wef-dc.xml' -Raw
Get-WinEvent -FilterXml ([xml]$xml) -MaxEvents 5
# On WEC01
wecutil.exe es
wecutil.exe gs LabDC
wecutil.exe gr LabDC
wecutil.exe gr LabADFS
Get-WinEvent -ListLog '*EventCollector*' -Force
Get-WinEvent -FilterHashtable @{
    LogName='ForwardedEvents'
    Id=5136,1203
    StartTime=(Get-Date).AddMinutes(-20)
} | Select-Object TimeCreated,MachineName,ProviderName,Id,RecordId
```

Run the local filter with the matching role's filename. On the collector compare `.ToXml()` for the same marker and original computer. A local hit outside the subscription is expected to stay local. A source absent from runtime status needs enrollment or transport checks before downstream work.

#### What you should see

The subscription appears in `wecutil.exe es`. Runtime status identifies the expected source. A selected fresh event appears in ForwardedEvents with its original computer.

#### If it goes wrong

Separate enrollment, read permission and event selection. For example, the DC sample deliberately omits 4662. Confirm the event locally before widening a subscription.

#### Restore and verify

Remove only the temporary subscription assignment and lab subscription. Verify the normal source and collector status and remove trial rights through their owner.

#### References

[Microsoft Windows Event Forwarding](https://learn.microsoft.com/en-us/windows/security/operating-system-security/device-management/use-windows-event-forwarding-to-assist-in-intrusion-detection) · [Delivery checks](../../collection/docs/collection-complete.md#forwarding-reliability-and-parser-checks)

### 5.3 Read events and files with Bindplane

A Windows event source and a rotating text file need separate readers. Check both with known data before routing them further.

#### Prerequisites

Use a test collector with an approved destination and permission to read the selected input. Choose a direct or a forwarded channel.

Save the current routing, filters and parser version. Work in a test destination. Keep raw samples and credentials private.

#### Steps

On a Windows agent create **Windows Events** in a lab configuration. The UI can differ by agent and source version. Confirm which version was applied on the host.

1. For a first narrow test use **XML** mode and paste a [matching source QueryList](#52-forward-windows-events-to-a-collector). Alternatively choose **Channels**, select only intended channels and enter exact names under **Custom Channels**. On WEC01 select `ForwardedEvents`. A source Security selector cannot be reused unchanged against ForwardedEvents.
2. Use streaming and **Start At → end** for fresh tests. Keep **Enable File Offset Storage** on. Start At controls a first read. A saved position controls a resumed read. Avoid resetting production offsets. Look for channel-open warnings when **Ignore Channel Errors** is on.
3. Set **Raw Logs** on to preserve the XML body for an XML-compatible destination. If an integration requires a rendered message, compare **Suppress Rendering Info** on and off in an isolated copy. Changing representation can change parsing. Confirm the expected log type and payload requirements at the destination before rolling out.
4. Apply to one agent. Inspect status, source warnings, dropped records, processor filters, route conditions and destination errors. Compare a fresh event before and after the processing steps. An agent heartbeat confirms connectivity only.
5. For DHCP use a **file** source pointed at the actual `DhcpSrvLog-*.log` files. Keep file path and hostname. Verify header, encoding, date, timezone and rotation before selecting a DHCP parser. Use separate sources for IIS W3C and firewall text. Never label arbitrary text as Windows event XML.

##### Verify one event

Record the applied configuration version and the reader account. After activation make a fresh [test change](#63-ad-object-changes-and-access) on the selected DC. Confirm its 5136 locally. Compare provider, original machine, ID, record number where preserved, object and value in the raw destination. Repeat with a permitted DHCP renewal using the file input. Record the file name and header separately.

#### What you should see

The event route preserves the selected XML or rendered record as required by the destination. The DHCP route delivers the matching lease line with its source file and time.

#### If it goes wrong

If a fresh record is missing, check the reader identity, start position, channel path, saved offset and processors. Compare source and exported counts. An agent heartbeat alone cannot prove delivery.

#### Restore and verify

Reapply the prior lab configuration through its owner. Check the version on the agent and a new record on the normal route. Keep saved positions intact.

#### References

- [Windows Events source in Bindplane](https://docs.bindplane.com/integrations/sources/windows-events)
- [Collection quality](../../collection/docs/collection-complete.md#forwarding-reliability-and-parser-checks)

### 5.4 Configure one Splunk forwarder input

Two sample files define Security with different starting states. Assign one owner to avoid unexpected changes when Splunk combines settings.

#### Prerequisites

Use a Universal Forwarder on a lab machine. Arrange index access and a working receiver. Read the merged settings before copying any example.

Save the current routing, filters and parser version. Work in a test destination. Keep raw samples and credentials private.

#### Steps

| Sample | Security | Other inputs | Use |
|---|---|---|---|
| [Logging examples](https://github.com/ajettesla/infra-handbook/blob/main/02-windows/logging/config/inputs.conf) | Disabled | AD FS/Admin and DHCP file disabled | Selectively enable a role on a test computer |
| [Collection exercise](https://github.com/ajettesla/infra-handbook/blob/main/02-windows/collection/config/inputs.conf) | Enabled | Windows PowerShell enabled | Existing two-channel collection lab |

Do not install both Security definitions. Two files in this repository do not imply two active readings. Splunk combines settings according to configuration priority.

Review the [disabled input samples](https://github.com/ajettesla/infra-handbook/blob/main/02-windows/logging/config/inputs.conf). Prepare the receiving index `winlab` and approved forwarding route first. Copy only required sections into a managed lab app under `etc\apps\lab_windows\local\inputs.conf`. Set `disabled = 0` there. The existing [forwarding guide](../../collection/docs/collection-complete.md) already has a Security input. Keep one owner and check its effective settings. Restrict initial collection to a lab host. The sample Security stanza reads the full channel.

```powershell
$uf = "$env:ProgramFiles\SplunkUniversalForwarder\bin\splunk.exe"
& $uf btool inputs list --debug
& $uf list forward-server
```

Use the installed version's controlled configuration reload or restart procedure. Check `splunkd.log`, index routing and `renderXml = true`. Search across sourcetypes first. Use [a directory change](#63-ad-object-changes-and-access). Replace the marker with the exact value printed in your exercise. The regular expressions below only help inspect this XML format when the expected event fields are absent.

```spl
index=winlab earliest=-30m "LAB-AUDIT-0123456789abcdef0123456789abcdef"
| rex field=_raw "<EventID[^>]*>(?<eid>\d+)</EventID>"
| rex field=_raw "<Computer>(?<source_computer>[^<]+)</Computer>"
| eval event_id=coalesce(EventCode,eid)
| where event_id=5136
| table _time _indextime host source sourcetype source_computer event_id _raw
```

Open one raw record. Compare the closing Event tag, named values and record number. A missing tail suggests checking message size limits or line breaking at the parsing component. Check indexed time and event time separately. For DHCP confirm `index=winlab sourcetype="lab:dhcp:ipv4"` shows the known lease record. The example uses a custom sourcetype and supplies no automatic field extractions.

#### What you should see

The effective input identifies its origin file, the intended index and an enabled state. The search should locate the known 5136. Compare the actual raw event with the source.

#### If it goes wrong

`btool` shows combined files on disk. A running service may still need an approved reload. Check read permissions, connection, time range, receiver index and how the raw message was split.

#### Restore and verify

Remove the test input only through the app that owns it. Follow the approved reload procedure. Reread settings and prove an ordinary event still arrives.

#### References

- [Splunk inputs.conf reference](https://help.splunk.com/en/splunk-enterprise/administer/admin-manual/10.0/configuration-file-reference/10.0.11-configuration-file-reference/inputs.conf)
- [Inspect merged settings](https://help.splunk.com/en/splunk-enterprise/administer/troubleshoot/10.4/first-steps/use-btool-to-troubleshoot-configurations)

### 5.5 Check the Google SecOps parser

A received record can still have an empty or misplaced user field. Test the parser before enabling an alert.

#### Prerequisites

Use authorized read access to a Google SecOps lab feed and a private raw sample. For the rule test use an approved test workspace and one existing AD FS failure.

Save the current routing, filters and parser version. Work in a test destination. Keep raw samples and credentials private.

#### Steps

UDM [Unified Data Model] is Google's shared event format. Start from the original event in the ingestion view. Match the actual source, log type, parser version, provider, computer and UTC time. Compare the same event in UDM. `WINEVTLOG` and `WINEVTLOG_XML` have different documentation. Confirm the **installed** parser and version. An XML body alone cannot tell you the right feed type.

| Source evidence | Documented WINEVTLOG behavior to check | Consequence for a rule |
|---|---|---|
| AD FS Auditing 1203 | `metadata.event_type = USER_LOGIN`, `security_result.action = FAIL`. Computer → `target.hostname`. Nested UserId can produce `target.user.userid` plus domain or email. RelyingParty can populate `target.application` | Do not assume a populated client IP or use the federation server as attacker IP. Confirm username format and proxy path |
| Security 5136 | SubjectUserName → `principal.user.userid`, subject SID → `principal.user.windows_sid`. For groups check `GROUP_MODIFICATION` and `target.group.group_display_name`. Other classes can produce `USER_RESOURCE_UPDATE_CONTENT` | A group-only filter misses the description exercise. Check `about.labels` for attribute and operation identifiers. Compare the actual XML parser mapping separately |
| 5136 value | For membership changes check `target.user.user_display_name`. Other values can map to `target.resource.name` | A restored value is another change. Compare operation, target and marker before counting |
| Other event IDs or files | Start with source-specific documentation. Verify `metadata.log_type`, `metadata.product_event_type`, `metadata.event_timestamp` and populated principal, target and outcome fields | Mark unavailable fields explicitly. Raw-only fields need a parser change or another source before writing a rule against them |

Use a time-bounded UDM search. Adjust the log type and confirmed product event code to match the inspected record.

```text
metadata.log_type = "WINEVTLOG"
metadata.product_event_type = "1203"
```

After validating the mapping, test this **single-event lab rule** in a non-alerting test. It counts no attempts and makes no claim of an attack. Use the actual host value and keep the rule out of production paging.

```yaral
rule Lab_ADFS_Credential_Failure {
  meta:
    author = "Infra handbook"
    description = "Validate a mapped credential failure on the lab federation server"
    severity = "LOW"
  events:
    $e.metadata.log_type = "WINEVTLOG"
    $e.metadata.product_event_type = "1203"
    $e.metadata.event_type = "USER_LOGIN"
    $e.security_result.action = "FAIL"
    $e.target.hostname = "ADFS01.lab.example" nocase
  condition:
    $e
}
```

Test against an existing permitted failure, a 1202 success and a 364 service error. Only the first should match. If the raw failure is present but no match occurs, add one field at a time to the search until you find the difference. Verify the host format and whether the user is on the target or principal side. For a repeated-failure detection count distinct requests in a chosen window, compare normal retries and proxy addresses, and add grouping only after confirming the relevant fields. A single 1203 does not establish password spraying.

#### What you should see

Compare the raw 1203 and its mapped failure, time, host and target user. With the documented sample mapping, only the matching 1203 on the selected lab host should satisfy the test rule.

#### If it goes wrong

If an expected field is missing, compare raw event format, log type and parser version. Check case and host naming. Preserve the difference for the parser owner.

#### Restore and verify

End the test without enabling automatic response. Remove temporary test routing if added. Retain a sanitized example, rule version and count.

#### References

- [Google WINEVTLOG field mappings](https://docs.cloud.google.com/chronicle/docs/ingestion/default-parsers/winevtlog) and [WINEVTLOG XML mappings](https://docs.cloud.google.com/chronicle/docs/ingestion/default-parsers/winevtlog-xml)
- [YARA-L practice](../../../08-security/siem/yara-l/docs/02-yara-l.md) · [Back to the contents](#contents)

### 5.6 Prove delivery from source to detection

A successful connection only proves reachability. Match one original record across each component to locate a gap.

#### Prerequisites

Use the test identity, marker and private directory from the linked exercise. Pick one [collection route](#51-why-collect-centrally).

Save the current routing, filters and parser version. Work in a test destination. Keep raw samples and credentials private.

#### Steps

##### Try a read-only comparison first

If the route already collects System, use [the first event](#21-find-your-first-windows-event). Pick a recent record included by the subscription. Record its provider, source computer, source time and ID. Search the destination for those values. Recheck the version and a distinctive field. Do not rely on a collector-local record number. If the route only reads Security, use the AD or AD FS exercise below.

##### Choose the matching route

- [5.1 · Why collect centrally](#51-why-collect-centrally).
- [5.2 · Forward Windows events to a collector](#52-forward-windows-events-to-a-collector).
- [5.3 · Read events and files with Bindplane](#53-read-events-and-files-with-bindplane).
- [5.4 · Configure one Splunk forwarder input](#54-configure-one-splunk-forwarder-input).
- [5.5 · Check the Google SecOps parser](#55-check-the-google-secops-parser).
- [8.2 · Find the first missing event](#82-find-the-first-missing-event).

Start with one question. Did the operator change the description of the **specific disabled test account**? Keep the marker from [the 5136 exercise](#63-ad-object-changes-and-access). Use its time and value to distinguish your change from other directory writes. For federation choose one [AD FS request](#66-ad-fs-sign-in-and-token-auditing) and retain its time, computer and Activity ID. Keep original evidence in a private location. A folder of screenshots cannot establish that all fields survived collection.

##### 1. Verify the source independently

| Run on the computer doing the work | Interpret the output |
|---|---|
| `auditpol.exe /list /subcategory:* /v` | Available names and GUIDs [unique identifiers]. Listing a name says nothing about its current state |
| `auditpol.exe /get /category:*` | Computer's current settings. Recheck the exact subcategory after policy refresh |
| `gpresult.exe /scope computer /h "$out\GPOReport.html"` | Applied computer policies, filtering and winning settings. Use a new filename on each run |
| `Get-WinEvent -ListLog * -Force` and `wevtutil.exe el` | Registered channels, including hidden ones with Force. A missing role differs from a disabled channel |
| `Get-WinEvent -ListProvider *` | Installed publishers. On a busy host narrow to `Get-WinEvent -ListProvider '*Security-Auditing*'` and inspect LogLinks and Events |
| `Get-WinEvent -ListLog '*WMI*' -Force` and `Get-WinEvent -ListLog '*NTLM*' -Force` | Exact local names, enabled state, record count and capacity |
| `wevtutil.exe gl Security` then `wevtutil.exe gli Security` | Configuration and access, followed by runtime information. Compare the oldest surviving record with the test time |

On DC01, in the same session as the [baseline](#32-save-settings-before-a-change) and object exercise, use the following. It deliberately requires your unique marker. Confirm the XML contains the expected DN [directory object path] and actor before exporting. Reproduce a new action if the collector started later.

```powershell
if ($marker -notmatch '^LAB-AUDIT-[0-9a-f]{32}$') { throw 'Use the value from the description lab.' }
$q = @{
    LogName='Security'
    ProviderName='Microsoft-Windows-Security-Auditing'
    Id=5136
    StartTime=(Get-Date).AddMinutes(-20)
}
$hit = Get-WinEvent -FilterHashtable $q -ErrorAction Stop |
    Where-Object { $_.ToXml().Contains($marker) } | Select-Object -First 1
if (!$hit) { throw 'No marker here. Verify the writing DC, object rule and time.' }
$hit | Select-Object MachineName,LogName,ProviderName,RecordId,Id,Version,TimeCreated
[xml]$eventXml = $hit.ToXml()
$eventXml.Event.EventData.Data | Select-Object Name,InnerText
$save = @{
    LogName=$hit.LogName
    EventId=$hit.Id
    RecordId=$hit.RecordId
    Provider=$hit.ProviderName
    OutputDirectory=$out
}
& '.\02-windows\logging\scripts\Export-LabEvent.ps1' @save -WhatIf
```

Remove `-WhatIf` after checking folder access. [Export-LabEvent.ps1](https://github.com/ajettesla/infra-handbook/blob/main/02-windows/logging/scripts/Export-LabEvent.ps1) looks up the record locally by log, record number and ID and checks the provider. For another row in the [event table](#72-windows-logging-settings-by-event-id) select one fresh `$hit` from that host's normal event channel and rerun the assignment to `$save`. Use the exact local record number. It may be different on a collector. After clearing or replacement of a log, numbers can be reused. Check the timestamp and content. A text record needs the original line and its header. A diagnostic trace needs its native reader.

###### Compare two XML shapes

These are **invented teaching excerpts** with selected fields. They are not captures, complete schemas or evidence of a test. Verify spelling, version, named and unnamed fields on the actual host. See [event XML](#81-read-xml-and-follow-a-session) for more examples.

```xml
<Event xmlns="http://schemas.microsoft.com/win/2004/08/events/event">
  <System>
    <Provider Name="Microsoft-Windows-Security-Auditing"/>
    <EventID>5136</EventID><Version>0</Version>
    <TimeCreated SystemTime="2026-01-02T09:15:04.000Z"/>
    <EventRecordID>41001</EventRecordID><Channel>Security</Channel>
    <Computer>DC01.lab.example</Computer>
  </System>
  <EventData>
    <Data Name="SubjectUserName">lab-operator</Data>
    <Data Name="ObjectDN">CN=audit-12345678,OU=Lab,DC=lab,DC=example</Data>
    <Data Name="ObjectClass">user</Data>
    <Data Name="AttributeLDAPDisplayName">description</Data>
    <Data Name="AttributeValue">LAB-AUDIT-0123456789abcdef0123456789abcdef</Data>
    <Data Name="OperationType">%%14674</Data>
  </EventData>
</Event>
```

```xml
<Event xmlns="http://schemas.microsoft.com/win/2004/08/events/event">
  <System>
    <Provider Name="AD FS Auditing"/><EventID>1203</EventID>
    <Channel>Security</Channel><Computer>ADFS01.lab.example</Computer>
  </System>
  <EventData>
    <Data>example context</Data>
    <Data>&lt;AuditBase&gt;&lt;ContextComponents&gt;&lt;Component&gt;&lt;UserId&gt;user@lab.example&lt;/UserId&gt;&lt;/Component&gt;&lt;/ContextComponents&gt;&lt;/AuditBase&gt;</Data>
  </EventData>
</Event>
```

5136 can have a pair of value records with the same operation identifier. Review both changes and the restoration. For 1203 a second unnamed Data field may contain escaped XML [markup stored inside text]. Preserve ordering. Parsing all Data entries into a dictionary by name alone can lose this detail. Verify the actual XML and rendered message on an approved record. Require the correct provider as well as ID. A failed credential check need not involve a failed token issuance.

##### Follow the copy

1. Compare XML on the original host and the selected route. Retain original computer, provider, channel, time, ID and the unique operation marker. A receiver may assign a different record number.
2. Verify the matching raw record on the destination before inspecting named fields. For a 5136 compare actor, object and attribute. For a 1203 check the processing node, request and outcome.
3. Run a narrow test query and a similar action that should not match. Record missing fields, late copies, duplicates and the exact test period.

| Illustrative result | Source | Receiver | Parsed | Rule |
|---|---|---|---|---|
| Description change, matching new value | Yes | Yes | Yes | Match |
| Read of that description alone | No matching change | No matching change | No matching change | No match |
| Raw failure with a missing host field | Yes | Yes | Partial | Check field mapping |

#### What you should see

The raw and parsed values identify the same operation. One update may produce multiple records. Explain how you counted them before accepting a match.

#### If it goes wrong

Use [the missing event decision guide](#82-find-the-first-missing-event). Stop at the earliest gap.

#### Restore and verify

Restore trial inputs and preserve raw data privately. Repeat a fresh normal operation after the restore.

#### References

- [Windows Event Forwarding design and subscriptions](https://learn.microsoft.com/en-us/windows/security/operating-system-security/device-management/use-windows-event-forwarding-to-assist-in-intrusion-detection)
- [Get-WinEvent queries](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.diagnostics/get-winevent)
- [Windows Events source in Bindplane](https://docs.bindplane.com/integrations/sources/windows-events)
- [Splunk inputs.conf reference](https://help.splunk.com/en/splunk-enterprise/administer/admin-manual/10.0/configuration-file-reference/10.0.11-configuration-file-reference/inputs.conf)
- [Google WINEVTLOG field mappings](https://docs.cloud.google.com/chronicle/docs/ingestion/default-parsers/winevtlog) and [WINEVTLOG XML mappings](https://docs.cloud.google.com/chronicle/docs/ingestion/default-parsers/winevtlog-xml)
- [YARA-L practice](../../../08-security/siem/yara-l/docs/02-yara-l.md) · [Back to the contents](#contents)

#### Check your understanding of Part 5

- Check the original before investigating delivery.
- Verify what the service account can read.
- Compare raw fields with searchable fields before trusting an alert.

**Question.** The destination has the original XML but no account name in search. Where is the likely gap?

**Answer.** Compare the parser input and the named account fields with its mapping.

[Back to contents](#contents)

## Part 6 Apply

Each service observes a different decision. Start with one question and choose the matching machine. You can skip services you do not run.

| Lab name | Responsibility | First place to look |
|---|---|---|
| CL01 | Client starting a request | Program and local session |
| DC01 | Domain controller checking an account or updating the directory | Security and Directory Service |
| FS01 | File server deciding access | Security and the file service |
| ADFS01 | Federation server checking a user and issuing a token | Security and AD FS/Admin |
| CA01 | Certificate authority [service that issues digital certificates] | Security and the authority's request history |
| WEC01 | Collector receiving copies | Forwarded Events and subscription status |

These are example names. Several roles can share a machine in a lab. The role making the decision determines where the original evidence belongs.

**Before each service.** Check the installed role, owner, permissions and effective settings. Record UTC start time and a private test label. Use an isolated lab. Perform only the planned change. Compare one matching action with a similar action that should stay quiet. Restore only what you changed.

**When two exercises depend on each other.** For sections 6.2 and 6.3, keep the test account until both exercises finish. The remaining services are independent choices unless their instructions name a required earlier step.

#### Words used in the service index

| Family | Terms |
|---|---|
| Identity | AD means Active Directory. LDAP is a way to query or change directory data. NTDS is the Windows directory service. AD CS is Active Directory Certificate Services |
| Access | WMI supplies management data. WinRM carries management requests. RDP provides a remote desktop. NPS is Network Policy Server. RADIUS carries network authentication requests. A VPN provides a private network connection |
| Files | NTFS is a Windows file system. A share is a folder published to network users. A firewall controls network traffic |
| Network | DNS looks up names and records. DHCP lends network addresses. IIS is Microsoft's web server. W3C here names a web logging format |
| Device protection | Defender checks for threats. AppLocker and App Control govern which code can run. BitLocker protects volumes. LAPS manages local administrator passwords |
| Infrastructure | Hyper-V runs virtual computers. A cluster groups servers. Entra Connect copies selected identities to the cloud. Exchange provides mail. SQL Server manages databases |
| Diagnostics | TLS protects data in transit. A diagnostic trace temporarily records extra detail. A gateway passes requests between networks |

### 6.1 Choose a service and check its channels

The client, the web server and the directory server can each tell a different part of the same story. Start on the machine making the decision.

#### <a id="find-the-matching-guide"></a>Find the matching guide

| Find this service | Main evidence |
|---|---|
| [6.2 · AD accounts, computers and groups](#62-ad-accounts-computers-and-groups) | 4720, 4728, 4732 and 4756 |
| [6.3 · AD object changes and access](#63-ad-object-changes-and-access) | 5136 vs 4662 |
| [6.4 · AD scope and replication](#64-ad-scope-and-replication) | Object scope and replication |
| [6.5 · LDAP and directory diagnostics](#65-ldap-and-directory-diagnostics) | 2889 and 1644 |
| [6.6 · AD FS sign-in and token auditing](#66-ad-fs-sign-in-and-token-auditing) | AD FS Auditing 1200–1207, Admin 364 |
| [6.7 · NTLM, Kerberos and logon results](#67-ntlm-kerberos-and-logon-results) | 4768, 4769, 4776 and destination 4624 |
| [6.8 · Kerberos, Netlogon and TLS traces](#68-kerberos-netlogon-and-tls-traces) | One short diagnostic capture |
| [6.9 · AD CS issuance and template auditing](#69-ad-cs-issuance-and-template-auditing) | CA filter, 4886 and 4887 |
| [6.10 · WMI and WinRM logging](#610-wmi-and-winrm-logging) | WMI Activity and management channel |
| [6.11 · Remote Desktop and gateway sessions](#611-remote-desktop-and-gateway-sessions) | 1149, type 10, reconnect and disconnect |
| [6.12 · NPS, RADIUS and VPN accounting](#612-nps-radius-and-vpn-accounting) | 6272, 6273 and accounting files |
| [6.13 · Firewall decisions and changes](#613-firewall-decisions-and-changes) | 5156, 5157 and profile file |
| [6.14 · Registry value auditing](#614-registry-value-auditing) | Value change 4657 |
| [6.15 · NTFS files and network shares](#615-ntfs-files-and-network-shares) | 4663, 5140 and 5145 |
| [6.16 · Device attachment and removable files](#616-device-attachment-and-removable-files) | 6416 and audited access |
| [6.17 · DNS changes, queries and debug files](#617-dns-changes-queries-and-debug-files) | Zone changes, queries and debug |
| [6.18 · DHCP lease and configuration logging](#618-dhcp-lease-and-configuration-logging) | Lease files, role and client |
| [6.19 · Service installation and state](#619-service-installation-and-state) | 4697 compared with 7045 |
| [6.20 · Scheduled task changes and execution](#620-scheduled-task-changes-and-execution) | 4698–4702 vs history |
| [6.21 · Lock, unlock and clock changes](#621-lock-unlock-and-clock-changes) | 4800, 4801 and 4616 |
| [6.22 · IIS access logs and request tracing](#622-iis-access-logs-and-request-tracing) | W3C request and failed request trace |
| [6.23 · Defender Antivirus activity](#623-defender-antivirus-activity) | Scan state and product events |
| [6.24 · AppLocker and App Control decisions](#624-applocker-and-app-control-decisions) | Audit vs blocked applications |
| [6.25 · BitLocker protection history](#625-bitlocker-protection-history) | Protection and encryption state |
| [6.26 · Windows LAPS backup and read audits](#626-windows-laps-backup-and-read-audits) | Backup vs directory access |
| [6.27 · Print jobs and queues](#627-print-jobs-and-queues) | PrintService 307 |
| [6.28 · Background transfer jobs](#628-background-transfer-jobs) | Transfer history and job ID |
| [6.29 · Windows Update activity](#629-windows-update-activity) | Update results and ETL |
| [6.30 · Hyper-V host and guest events](#630-hyper-v-host-and-guest-events) | VM ID and host activity |
| [6.31 · Cluster membership and health](#631-cluster-membership-and-health) | Membership 1135 |
| [6.32 · Entra Connect Sync operations](#632-entra-connect-sync-operations) | Import through export |
| [6.33 · Exchange Server audit and transport logs](#633-exchange-server-audit-and-transport-logs) | Admin, mailbox and protocol |
| [6.34 · SQL Server audit and diagnostic files](#634-sql-server-audit-and-diagnostic-files) | Audit and Extended Events |
| [6.35 · Windows Error Reporting](#635-windows-error-reporting) | Crash and hang events |
| [6.36 · Application Compatibility](#636-application-compatibility) | Shim and block events |
| [6.37 · Windows Hello for Business](#637-windows-hello-for-business) | PIN and biometric sign-in |
| [6.38 · Windows Time Service](#638-windows-time-service) | Clock sync and time changes |

For an endpoint, see [process creation](#36-record-process-creation-and-arguments), [PowerShell](#37-powershell-logging-across-two-shells) or [Sysmon](#38-choose-a-sysmon-test-configuration). For a delivery problem use [the decision guide](#82-find-the-first-missing-event).

#### Prerequisites

Use one installed role at a time. The example below uses the PrintService channel. Use [the service-specific guide](#find-the-matching-guide) for other controls.

#### Steps

##### Check channel names once per host

Use Windows PowerShell with read access to the relevant logs. Start with a [private output folder and baseline](#32-save-settings-before-a-change). Some names are absent on a clean server. Verify the installed component and its actual internal log name. A disabled channel must be enabled by an authorized administrator. The example below makes no changes.

```powershell
$since = Get-Date
$patterns = '*Defender*','*AppLocker*','*CodeIntegrity*','*BitLocker*','*LAPS*',
    '*PrintService*','*Bits-Client*','*WindowsUpdateClient*','*Hyper-V*','*FailoverClustering*'
Get-WinEvent -ListLog $patterns -Force -ErrorAction Continue |
    Sort-Object LogName | Select-Object LogName,IsEnabled,LogType,RecordCount,MaximumSizeInBytes
```

In Event Viewer → Applications and Services Logs → Microsoft → Windows, open the required installed channel → Properties. Record its enabled state and maximum size. For a disabled **Operational** log use Enable Log or the command below after selecting the actual name. Use the same pattern for each standard channel below. For an active channel, skip the change and use the query after a new action.

```powershell
$name = 'Microsoft-Windows-PrintService/Operational'
$initial = Get-WinEvent -ListLog $name -ErrorAction Stop
wevtutil.exe gl $name
# Optional for a disabled lab channel
if (!$initial.IsEnabled) {
    wevtutil.exe sl $name /e:true
    if ($LASTEXITCODE -ne 0) { throw 'Enable failed' }
}
Get-WinEvent -ListLog $name | Select-Object LogName,IsEnabled,RecordCount
# Perform the chosen action on the matching host before querying
Get-WinEvent -FilterHashtable @{LogName=$name;StartTime=$since} -MaxEvents 20 |
    Select-Object TimeCreated,ProviderName,Id,RecordId,Message
```

New events are required after activation. Channel changes generally apply without restarting the application. After testing, restore only the settings you changed. Keep required operational monitoring active. For a temporary, originally disabled channel, first save the evidence, check there is no other owner and then use `wevtutil.exe sl $name /e:false`.

#### What you should see

The exact channel name and state appear. A new authorized job can produce a record after activation. File-based sources such as IIS access logs need a file input.

#### If it goes wrong

If the channel is missing, verify that the role is installed on this server. If access is denied, check the reader. If enabled but empty, check the required action and [service settings](#72-windows-logging-settings-by-event-id).

#### Restore and verify

Compare the final enabled state to `$initial.IsEnabled`. Restore the original value through channel Properties if this was only a trial. Recheck normal monitoring.

#### References

[Microsoft Get-WinEvent](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.diagnostics/get-winevent?view=powershell-7.5) · [Microsoft wevtutil commands](https://learn.microsoft.com/en-us/windows-server/administration/windows-commands/wevtutil)

### 6.2 AD accounts, computers and groups

A **security group** gives permissions to its members. Group **scope** determines where members can come from and where permissions apply. A global group usually collects accounts from one domain. A domain-local group is used to assign access within its domain. Universal groups can include members from multiple domains in one forest [related domains sharing directory rules]. The **actor** made the change. The **member** was added or removed. The group is the **target**.

Follow a new account and a membership change to the domain controller that accepted the write.

#### Prerequisites

Use DC01.lab.example in the [isolated AD lab](../../active-directory/docs/active-directory-complete.md). A DC [domain controller] validates domain credentials and stores directory data. Changes made through a management console are audited by the DC processing the write. A local group on a workstation is audited by that workstation.

#### Steps

##### Capture the effective settings on DC01

Open elevated Windows PowerShell 5.1. Use an account permitted to read Security. Only a delegated lab operator should make the example directory changes. Confirm that the AD module is installed and the selected DC is writable. Follow [backup](#32-save-settings-before-a-change) and [Group Policy steps](#33-apply-one-domain-audit-policy) before changing policy.

```powershell
Import-Module ActiveDirectory
$dc = 'DC01.lab.example'
Get-ADDomainController -Identity $dc | Select-Object HostName,Site,IsReadOnly
Get-Service NTDS,Kdc,Netlogon
Get-WinEvent -ListLog Security,'Directory Service','DFS Replication' |
    Select-Object LogName,IsEnabled,RecordCount
auditpol.exe /get /category:"Account Management"
auditpol.exe /get /category:"Account Logon"
auditpol.exe /get /category:"DS Access"
auditpol.exe /get /category:"Policy Change"
```

**Security** holds the account management and access records below. **Directory Service** contains directory engine messages such as LDAP diagnostics. **DFS Replication** covers replication of files such as SYSVOL. Enabling one does not activate the others.

##### Select the outcome in the DC computer policy

Under **Advanced Audit Policy Configuration → Audit Policies**, open the category shown. Add the word **Audit** to each subcategory name in the editor. S means Success. F means Failure. A selected outcome only matters for event types that support it. Keep broader approved settings already in force.

| Category → subcategory | Select | Security IDs after the corresponding operation |
|---|---|---|
| Account Management → User Account Management | S + F | 4720 create, 4722 enable, 4725 disable, 4726 delete, 4738 change, 4781 rename |
| Same user setting | S + F | 4723 own password change attempt, 4724 reset attempt, 4740 locked, 4767 unlocked. Check outcome on attempts |
| Account Management → Computer Account Management | S | 4741 create, 4742 change, 4743 delete. A join can reuse a computer object |
| Account Management → Security Group Management | S | Global 4727 create, 4728 add, 4729 remove, 4730 delete, 4737 change |
| Same group setting | S | Domain local 4731 create, 4732 add, 4733 remove, 4734 delete, 4735 change |
| Same group setting | S | Universal 4754 create, 4756 add, 4757 remove, 4758 delete, 4755 change |
| Account Logon → Kerberos Authentication Service | S + F | 4768 initial ticket request, 4771 failed pre-authentication when applicable |
| Account Logon → Kerberos Service Ticket Operations | S + F | 4769 service ticket request, 4770 renewal |
| Account Logon → Credential Validation | S + F | 4776 for applicable NTLM validation |
| DS Access → Directory Service Changes | S | 5136, 5137, 5138, 5139, 5141 with [object rules](#63-ad-object-changes-and-access) |
| DS Access → Directory Service Access | S + F for scoped tests | 4662 with a matching rule for the operation and outcome |
| Policy Change → Authentication Policy Change | S | 4706/4707 trust creation/removal, 4716 trust modification, 4713 Kerberos policy, 4739 domain policy |
| Policy Change → Authorization Policy Change | S | 4704/4705 user right assigned/removed on the affected machine |
| Policy Change → Audit Policy Change | S | Includes changes to auditing. 4719 has special behavior and is logged independently of this switch |

The account and group rows do **not** need a custom object audit rule. For a distribution group inspect Distribution Group Management instead. Logon/Logoff → Account Lockout records attempts against locked accounts. It is a different control from 4740. Do not force lockouts, change production trusts or clear logs to create test data.

###### Local command alternative for a test DC

For the account lab only, use the commands below if no GPO controls these settings. Run individually and check the exit code. The equivalent helper area is `DCAccounts`. Do not run both approaches.

```powershell
auditpol.exe /set /subcategory:"User Account Management" /success:enable /failure:enable
auditpol.exe /set /subcategory:"Computer Account Management" /success:enable
auditpol.exe /set /subcategory:"Security Group Management" /success:enable
auditpol.exe /get /category:"Account Management"
```

For a separate policy monitoring exercise the local alternatives are below. Observe an approved existing change and its event. A 4719 provides the changed subcategory and audit flags. It does not say which GPO should own the setting.

```powershell
auditpol.exe /set /subcategory:"Audit Policy Change" /success:enable
auditpol.exe /set /subcategory:"Authentication Policy Change" /success:enable
auditpol.exe /set /subcategory:"Authorization Policy Change" /success:enable
auditpol.exe /get /category:"Policy Change"
```

For the other rows use [ticket and NTLM commands](#67-ntlm-kerberos-and-logon-results) or [directory change and access commands](#63-ad-object-changes-and-access).

##### Create one disabled user and one unused global group

Stay in the same session. Use only the prepared People and Groups OUs in the lab.example domain. The code checks the target, creates unique names and never sets a password or grants access to any resource. A disabled identity can be a group member. The group must remain unprivileged.

```powershell
$ErrorActionPreference = 'Stop'
if ((Get-ADDomain -Server $dc).DNSRoot -ne 'lab.example' -or
    (Get-ADDomainController -Identity $dc).IsReadOnly) { throw 'Check the lab domain and writable DC.' }
$people = 'OU=People,OU=Lab,DC=lab,DC=example'
$groups = 'OU=Groups,OU=Lab,DC=lab,DC=example'
Get-ADOrganizationalUnit -Identity $people -Server $dc
Get-ADOrganizationalUnit -Identity $groups -Server $dc
$tag = [guid]::NewGuid().ToString('N').Substring(0,8)
$userName = "audit-$tag"
$groupName = "gg-$tag"
$since = Get-Date
$u = New-ADUser -Name $userName -SamAccountName $userName -Enabled $false -Path $people -Server $dc -PassThru
$g = New-ADGroup -Name $groupName -SamAccountName $groupName -GroupScope Global -GroupCategory Security -Path $groups -Server $dc -PassThru
Add-ADGroupMember -Identity $g -Members $u -Server $dc
Get-ADGroupMember -Identity $g -Server $dc | Select-Object Name,SID
Remove-ADGroupMember -Identity $g -Members $u -Server $dc -Confirm
```

Confirm only the displayed disposable member and group. Expect 4720, 4727, 4728 and, after confirmation, 4729. If an operation fails, inspect the exact objects already created before continuing. Preserve `$u` for the [5136 and 4662 test](#63-ad-object-changes-and-access).

##### Match the actor, group and member

Run on DC01. The Windows provider shares Security with other providers. A busy server may also contain unrelated 4728 records. Filter to the test names and member SID [unique Windows security identifier].

```powershell
$filter = @{
    LogName='Security'
    ProviderName='Microsoft-Windows-Security-Auditing'
    StartTime=$since
    Id=4720,4727,4728,4729
}
$events = Get-WinEvent -FilterHashtable $filter -Oldest
foreach ($event in $events) {
    [xml]$xml = $event.ToXml()
    $fields = @{}
    foreach ($item in $xml.Event.EventData.Data) { $fields[$item.GetAttribute('Name')] = $item.InnerText }
    if ($fields.TargetUserName -in @($userName,$groupName) -or $fields.MemberSid -eq $u.SID.Value) {
        [pscustomobject]@{
            Time=$event.TimeCreated
            Id=$event.Id
            Record=$event.RecordId
            Operator=$fields.SubjectUserName
            Target=$fields.TargetUserName
            AddedOrRemovedSid=$fields.MemberSid
        }
    }
}
```

For 4728, Subject identifies the operator, Target the **group**, and MemberSid the **added account**. For 4720 the target is the new user. Compare the output with the actual member query. If no events match, verify where the write was processed and the refreshed effective policy. Replication to a second DC does not guarantee an identical administrator event there.

##### Finish the lab

> **Stop before cleanup if you plan to do section 6.3**
>
> If you plan to test 5136 and 4662, stop before these cleanup commands. Keep this shell open. Complete [the object exercise](#63-ad-object-changes-and-access) and return here afterward.

When finished with the account and any object tests, inspect both objects by their stored GUIDs. Verify that the group is empty and neither object has been reused. Remove only the two objects created by this run. Stop if you have lost their identities. Record the new 4730 and 4726 events. Restore only the settings changed in the [test policy](#32-save-settings-before-a-change).

```powershell
Get-ADUser -Identity $u.ObjectGUID -Server $dc
Get-ADGroup -Identity $g.ObjectGUID -Server $dc
Get-ADGroupMember -Identity $g.ObjectGUID -Server $dc
Remove-ADGroup -Identity $g.ObjectGUID -Server $dc -Confirm
Remove-ADUser -Identity $u.ObjectGUID -Server $dc -Confirm
```

#### What you should see

Expect 4720 for the disabled user, 4727 for the global security group and 4728 for membership. Use the member SID to identify the new account.

#### If it goes wrong

Check the writing DC, group scope and outcome flags. A membership change is distinct from a group creation.

#### Restore and verify

Use the Finish the lab commands above only after any linked object exercise. Recheck the two test names, restore the pilot policy and retain the evidence privately.

#### References

[User accounts](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/audit-user-account-management) · [Security groups](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/audit-security-group-management) · [Computer accounts](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/audit-computer-account-management) · [4719](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/event-4719) · [Logging index](#contents)

### 6.2.1 Investigation: Audit policy change detected

**Scenario:** An alert fires: "Security audit policy was changed on DC01." Investigate who changed it, what changed, and whether the change was authorized.

**Scenario:** An alert fires: "Security audit policy was changed on DC01." Investigate who changed it, what changed, and whether the change was authorized.

**Step 1: Confirm the alert at the source**

On DC01, search Security for 4719 (System audit policy was changed):

```powershell
Get-WinEvent -FilterHashtable @{
    LogName='Security'
    ProviderName='Microsoft-Windows-Security-Auditing'
    Id=4719
    StartTime=(Get-Date).AddHours(-1)
} | Select-Object TimeCreated, MachineName, Id, RecordId, Message | Format-List
```

**Result:** 4719 at 10:15:02 UTC on DC01, subject = lab-admin, changed subcategory = Detailed Tracking, new flags = Success,Failure.

**Step 2: Identify who made the change**

The 4719 event's `SubjectUserName` identifies who made the change. Compare this against your authorized administrators list.

**Step 3: Identify what changed**

4719 records the changed subcategory GUID and the new audit flags. Compare against your approved baseline to determine what changed:

```powershell
Get-WinEvent -FilterHashtable @{
    LogName='Security'
    Id=4719
    StartTime=(Get-Date).AddHours(-1)
} | ForEach-Object {
    $xml = $_.ToXml()
    $xml.Event.EventData | ForEach-Object {
        if ($_.Name -eq 'SubCategory') { $subcat = $_.InnerText }
        if ($_.Name -eq 'NewValue') { $newval = $_.InnerText }
    }
    [pscustomobject]@{ Time = $_.TimeCreated; Subcategory = $subcat; NewValue = $newval }
}
```

**Step 3: Verify authorization**

Check whether the operator (lab-admin) is authorized to change audit policy. Review your change management records for an approved change ticket.

**Step 4: Verify the change took effect**

Run `auditpol.exe /get /category:*` on DC01 and compare against the previous baseline to confirm the change took effect.

**Proves:** Audit policy was changed on DC01, who changed it, and what changed.

**Does not prove:** The change was authorized (requires checking change management records).

**Undo:** Restore the previous audit policy settings from your saved baseline:

```powershell
auditpol.exe /restore /file:"$out\audit-before-*.csv"
```

---

### 6.3 AD object changes and access

Think of a directory object as a row and its attributes as named columns. **5136** describes a change to a selected value. **4662** describes the use of a selected right. A single edit may remove the previous value and add the new one. Compare the object identifier, attribute and operation before counting changes.

A domain controller can report 4720 for account creation without recording later changes to its description.

#### Prerequisites

Complete the [account exercise](#62-ad-accounts-computers-and-groups) through membership verification first. Keep the same PowerShell session with `$u` and defer its cleanup. Directory auditing makes two decisions. The DC's policy selects the event family. The object's **SACL** [system access control list, the audit rules attached to the object] selects whose actions, which rights and which outcomes matter. The DACL [permission rules] controls who can perform the operation. Leave permissions unchanged.

Record the [starting settings](#32-save-settings-before-a-change) before any change. Use only your own isolated lab. Follow the domain policy owner for managed computers.

#### Steps

##### How to choose the right audit

```mermaid
flowchart TD
    A["Update reaches a writable DC"] --> B{"What do you need to prove?"}
    B --> C["A value changed"]
    B --> D["An operation used a right"]
    C --> E["Directory Service Changes"]
    D --> F["Directory Service Access"]
    E --> G["Matching write audit entry"]
    F --> H["Matching right and outcome"]
    G --> I["Security 5136"]
    H --> J["Security 4662"]
```

Both can apply to one operation. A matching audit entry belongs on the object or must apply through inheritance. The policy belongs on the DC. An access rule alone cannot enable either event family.

##### Select the correct operation

| Security ID | Audit subcategory | Entry to check | Expected evidence |
|---|---|---|---|
| 5136 | Directory Service Changes, Success | Write the selected attribute on the existing object | Attribute, object DN [directory path], operation and available values |
| 5137 | Directory Service Changes, Success | Create the selected child class on the **parent** | New object class, name and GUID |
| 5138 | Directory Service Changes, Success | Create the restored class on the **restore destination** | Restored object and location. Requires an actual supported restore |
| 5139 | Directory Service Changes, Success | Create the moved class on the **destination container** | Previous and new names for the moved object |
| 5141 | Directory Service Changes, Success | Delete on the **object being removed** | Deleted object identity |
| 4662 | Directory Service Access, Success and/or Failure | Matching operation, object, actor and outcome | AccessMask, Properties, ObjectType, ObjectName, subject and outcome |

For example, a rule on the source OU alone can miss a move. A denied write cannot produce the same successful attribute change as a completed write. A matching failure audit can produce 4662. The directory schema [definitions of objects and properties] also limits which changes are recorded.

##### 1. Enable the family on the DC

Use the dedicated **DC computer GPO → Advanced Audit Policy Configuration → Audit Policies → DS Access**. Select **Audit Directory Service Changes → Success**. Add **Audit Directory Service Access → Success and Failure** only for a scoped access test. Even a small policy change can activate existing broad audit rules. Measure volume first. Refresh and verify all DCs that may process the write.

The following local alternatives are for a disposable DC without a governing policy. The equivalent helper areas are `DCChanges` and `DCAccess`. Capture [the previous settings](#32-save-settings-before-a-change) first.

```powershell
auditpol.exe /set /subcategory:"Directory Service Changes" /success:enable
auditpol.exe /set /subcategory:"Directory Service Access" /success:enable /failure:enable
auditpol.exe /get /subcategory:"Directory Service Changes"
auditpol.exe /get /subcategory:"Directory Service Access"
```

##### 2. Add one audit entry manually

Use the disabled `$u` from [the account lab](#62-ad-accounts-computers-and-groups) and keep its PowerShell session open. You need permission to manage audit rules, usually including Manage auditing and security log. The account performing the **write** must already have permission to update the test user.

1. Run `whoami.exe /user` in the PowerShell session that will write the description. Record the operator. The disabled user is the **target**.
2. Open `dsa.msc` → **View → Advanced Features**. Right-click the domain → **Change Domain Controller**, select DC01.lab.example and confirm the selected DC.
3. Open **Lab → People → the newly created audit user → Properties → Security → Advanced → Auditing**. Record previous direct and inherited entries. If the tab is missing or fails to load, check Advanced Features, your audit privileges and the selected DC.
4. Choose **Add → Select a principal**. Select the operator from step 1. Set **Type → Success** and **Applies to → This object only**. Clear preselected permissions on this *new auditing entry* and select **Write description** under the property list. Leave other entries alone. If only a broader property set is available, document its extra scope before using it on this single test user.
5. Apply, close and reopen the Auditing tab. Confirm operator, type, property and scope. Do not grant Write access on the Permissions tab. A successful audit entry observes an allowed change.

For 5137 on a later test, add **Create User objects** on the test People OU **before** creating the next disposable user. A rule attached to the existing user cannot retroactively capture its own creation. Avoid broad read auditing on a domain root.

##### 3. Make one traceable change and restore it

Run as the selected operator on DC01. Retain the original description in case the console closes. The script refuses a different domain, enabled account or unexpected target. It restores only its own marker, and stops if another administrator changed the value. The restoration itself can generate more events.

```powershell
$dc = 'DC01.lab.example'
$target = Get-ADUser -Identity $u.ObjectGUID -Server $dc -Properties Description -ErrorAction Stop
if ($target.Enabled -or $target.SamAccountName -notmatch '^audit-[0-9a-f]{8}$' -or
    $target.DistinguishedName -notlike 'CN=*,OU=People,OU=Lab,DC=lab,DC=example') {
    throw 'Use only the disabled account created in the preceding lab.'
}
$old = $target.Description
$marker = 'LAB-AUDIT-' + [guid]::NewGuid().ToString('N')
$editStart = Get-Date
Set-ADUser -Identity $target.ObjectGUID -Server $dc -Description $marker -ErrorAction Stop
try {
    Get-ADUser -Identity $target.ObjectGUID -Server $dc -Properties Description |
        Select-Object DistinguishedName,ObjectGUID,Description
} finally {
    $now = Get-ADUser -Identity $target.ObjectGUID -Server $dc -Properties Description -ErrorAction Stop
    if ($now.Description -ne $marker) { throw 'Concurrent change. Review before restoring.' }
    if ($null -eq $old) { Set-ADUser -Identity $target.ObjectGUID -Server $dc -Clear description }
    else { Set-ADUser -Identity $target.ObjectGUID -Server $dc -Description $old }
}
```

##### 4. Read only the relevant evidence

Use the same DC and session. Look for the marker without printing unrelated attribute values. Preserve original XML in restricted storage where required.

```powershell
$match = Get-WinEvent -FilterHashtable @{
    LogName='Security'
    ProviderName='Microsoft-Windows-Security-Auditing'
    Id=5136
    StartTime=$editStart
} | Where-Object { $_.ToXml().Contains($marker) }
foreach ($record in $match) {
    [xml]$xml = $record.ToXml()
    $data = @{}
    foreach ($node in $xml.Event.EventData.Data) { $data[$node.GetAttribute('Name')] = $node.InnerText }
    [pscustomobject]@{
        Record=$record.RecordId
        Actor=$data.SubjectUserName
        Object=$data.ObjectDN
        Attribute=$data.AttributeLDAPDisplayName
        Operation=$data.OperationType
        Change=$data.OpCorrelationID
        ActorSession=$data.SubjectLogonId
    }
}
```

Expect the test DN and `description`. A replacement may be two records, one removing the old value and another adding the new value. A marker filter excludes a different old value. Inspect the full change using OpCorrelationID, ObjectGUID, attribute, host and time. A subsequent restoration is a separate operation. Do not count every row as a separate administrator edit.

```powershell
Get-WinEvent -FilterHashtable @{LogName='Security'; Id=4662; StartTime=$editStart} |
    Select-Object TimeCreated,MachineName,RecordId,KeywordsDisplayNames,Message
$schema = (Get-ADRootDSE -Server $dc).schemaNamingContext
$attr = Get-ADObject -Server $dc -SearchBase $schema -LDAPFilter '(lDAPDisplayName=description)' -Properties schemaIDGUID
[guid]::new([byte[]]$attr.schemaIDGUID)
```

For 4662 inspect the actor, object and right. `0x10` means Read Property, `0x20` Write Property and `0x100` Control Access. The last needs the actual extended right. Compare the returned schema GUID with the Properties list when it contains an attribute GUID. Some entries identify a class, property set or extended right instead. Look up extended rights in the configuration partition. Match SubjectLogonId to a 4624 on the **same DC** within the relevant session where available. One 4662 alone cannot establish a compromise.

#### What you should see

Here is a shortened illustrative comparison. The example identifiers are invented.

| Field | 5136 change | 4662 operation |
|---|---|---|
| Subject | LAB operator | Same operator on DC01 |
| Object | Test user’s directory path | Verify the directory object identity |
| Evidence | Attribute `description` with the new test string | Access mask `0x20` and a property identifier for a write |
| Useful comparison | Group related values by operation ID | Compare the subject session on this same DC |

An operation audit can exist without a resulting change. Check the outcome and the named right before linking these records.

Look for 5136 on the writing DC with AttributeLDAPDisplayName `description` and the marker value. One replacement can remove an old value and add the new one. For 4662 compare the actual right, actor and object.

#### If it goes wrong

Read the description without writing. A read by itself should not produce a new 5136 change. If 4738 appears without 5136, check the writing DC, effective DS Changes policy and the actual operator's SACL. If 5136 appears without 4662, check DS Access, the selected right and outcome. Also check the local log's oldest record and errors reading Security.

#### Restore and verify

Confirm the description returned to its original value. Remove only the specific lab auditing entry you added. Remove any separate test container entries, restore the lab policy and use the [account cleanup](#finish-the-lab). Keep the original logs.

#### References

[Directory changes](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/audit-directory-service-changes) · [Microsoft object auditing](https://learn.microsoft.com/en-us/defender-for-identity/configure-windows-event-collection) · [4662 rights](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/event-4662) · [5136](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/event-5136) · [5137](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/event-5137) · [5138](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/event-5138) · [5139](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/event-5139) · [5141](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/event-5141) · [Logging index](#contents)

### 6.4 AD scope and replication

**Inheritance** passes selected rules from a container to its children. **Replication** copies directory changes between domain controllers. A copied value on DC02 does not mean DC02 accepted the original write. Record the writing controller first.

An audit rule can cover one attribute, a container or a class of child objects. Choosing the wrong scope hides changes or creates excessive volume.

#### Prerequisites

Start with the [single-object lab](#63-ad-object-changes-and-access). A security group edit can produce a high-level event such as 4728 and, with a separate rule on the member property, a 5136 change. A read of the same group is different. Auditing every read of the domain root can fill Security quickly.

Record the [starting settings](#32-save-settings-before-a-change) before any change. Use only your own isolated lab. Follow the domain policy owner for managed computers.

#### Steps

##### Plan the scope before adding an entry

On a disposable OU use **dsa.msc → View → Advanced Features → OU Properties → Security → Advanced → Auditing → Add**. Select a dedicated operator, Success and **Descendant User objects**. Choose Write description. Check the inherited rule on an ordinary user inside the OU. Compare the same permitted action on a separate disposable user outside its scope. For a failed operation select a separate Failure rule matching a right the test operator already lacks. Check 4662. Never grant that right to make an audit test pass.

**This object only** applies to the selected object. **Descendant objects** apply by inheritance where allowed. Creating children is checked on the parent container. Permissions and auditing are separate tabs. Protected accounts can have different inheritance. Confirm the effective audit entry on the specific target. For advanced objects use an authorized directory console connected to the correct naming context [directory partition]. Inspect these locations first. Practice writes on disposable equivalents only.

| Target | Location and narrowly selected operation | Verify on the writing DC |
|---|---|---|
| Domain root | Domain DN, this object only, change permissions or owner, selected extended rights | 4662, changed rights and subject. Check the specific GUID before judging a control access |
| User | People OU → descendant users, selected write such as description or userAccountControl | 5136 attribute, old/new values when present, 4738 where applicable |
| Computer | Lab computer, write dNSHostName or servicePrincipalName | 5136, 4742, computer identity and service owner |
| Security group | Group object, Write members (member) | 5136 and scope-appropriate add/remove IDs |
| OU | Selected child class create on parent, delete on object, write on chosen descendants | 5137, 5138, 5139 and 5141 use different target rules |
| AdminSDHolder | CN=AdminSDHolder,CN=System in the domain, this object only, change permissions/owner | Inspect protected object permissions separately. Changes can propagate to protected objects |
| Group Policy Object | CN=Policies,CN=System, specific policy GUID, versionNumber and extension attributes. Also audit gPLink on the linked OU | 5136 for directory change, 4663 on selected SYSVOL files, GroupPolicy/Operational on the client |
| KRBTGT | Locate the actual domain account, review reset, identity and security changes | 4724/4738 and scoped attribute events. Never request account secrets or reset it for a test |
| Service accounts | Specific account, servicePrincipalName, msDS-AllowedToDelegateTo, userAccountControl. Inspect msDS-AllowedToActOnBehalfOfOtherIdentity on resource computers | 5136 for selected writes. Compare service owner and approved delegation targets |
| Certificate templates | Configuration → Services → Public Key Services → Certificate Templates, chosen template only | 5136 for attribute changes, 4662 for rights, [CA-side template events](#69-ad-cs-issuance-and-template-auditing) separately |
| Domain Controllers OU | Selected descendant computers, group policy link changes on OU itself | 4742, 5136, actual computer policy on the DC |
| DNS objects | MicrosoftDNS under DomainDnsZones or ForestDnsZones, or legacy System container | dnsRecord writes on selected dnsNode objects. Compare DNS Server Audit and record type |
| Trust | Specific trustedDomain object under CN=System | 4706, 4707, 4716 plus selected attribute writes and actor. Use approved history |
| Schema | Schema naming context, classSchema and attributeSchema creations or changes | 5137/5136 and approved schema extension record. Avoid schema edits for testing |
| AD FS configuration | Domain → Program Data → Microsoft → ADFS, selected object access. Review Microsoft's broader Defender for Identity scope separately | 4662 on DC, scoped 5136 for writes. Correlate with farm evidence |

```powershell
Import-Module ActiveDirectory
$dc = 'DC01.lab.example'
Get-ADRootDSE -Server $dc | Select-Object defaultNamingContext,configurationNamingContext,schemaNamingContext,namingContexts
Get-ADUser -Identity krbtgt -Server $dc -Properties PasswordLastSet |
    Select-Object DistinguishedName,SID,PasswordLastSet
Get-ADReplicationAttributeMetadata -Object $u.DistinguishedName -Server $dc |
    Where-Object AttributeName -eq 'description' |
    Select-Object AttributeName,Version,LastOriginatingChangeTime,LastOriginatingChangeDirectoryServerIdentity
```

The last command uses the still-existing `$u` from the account lab. Metadata can identify the originating DC and version. It does not identify the operator. Use Security there. For a GPO edited through Group Policy Management, compare its AD version and `\\lab.example\SYSVOL\lab.example\Policies\{policy-guid}\GPT.INI`. Limit filesystem auditing to a practice GPO. Verify the winning setting on the receiving computer. A directory edit by itself cannot prove deployment.

##### Less common policies

Use the same computer policy root as [DC accounts](#62-ad-accounts-computers-and-groups). Begin with read-only `auditpol /get`. These are separate local lab alternatives, not a universal baseline.

| Category → audit subcategory | Outcome and Security IDs | Controlled check |
|---|---|---|
| Account Management → Distribution Group Management | S, local 4744–4748, global 4749–4753, universal 4759–4763 | Add/remove a member from an empty lab distribution group, compare 4751/4752 for global |
| Account Management → Other Account Management Events | S, 4782 and 4793 on applicable paths | Review historical events. Ordinary user creation will not exercise these uncommon operations |
| DS Access → Directory Service Replication | S + F, 4932 start and 4933 end | Observe scheduled synchronization between two practice DCs |
| DS Access → Detailed Directory Service Replication | S + F, 4928–4931 partner changes, 4934 attributes, 4935/4936 failure start/end, 4937 lingering object removed | Short diagnostic window only. Compare current replication status and measure volume |
| Privilege Use → Sensitive Privilege Use | S + F, 4673/4674 | Review an approved privileged operation. 4672 alone reports rights assigned at logon |

```powershell
auditpol.exe /set /subcategory:"Distribution Group Management" /success:enable
auditpol.exe /set /subcategory:"Other Account Management Events" /success:enable
auditpol.exe /set /subcategory:"Directory Service Replication" /success:enable /failure:enable
auditpol.exe /set /subcategory:"Detailed Directory Service Replication" /success:enable /failure:enable
auditpol.exe /set /subcategory:"Sensitive Privilege Use" /success:enable /failure:enable
repadmin.exe /showrepl DC01
repadmin.exe /replsummary
Get-WinEvent -FilterHashtable @{LogName='Security';Id=4928,4929,4930,4931,4932,4933,4934,4935,4936,4937;StartTime=(Get-Date).AddMinutes(-10)}
```

On a single DC there may be no partner activity. On two DCs, distinguish directory replication from DFS Replication for SYSVOL. Export the observation, compare rates and return the test settings to their prior values.

#### What you should see

With two partners, compare 4932 and 4933 where selected. Match a directory change to its original writer separately.

#### If it goes wrong

Check the object receiving the rule and whether inheritance is blocked. A single DC has no replication partner.

#### Restore and verify

Review the previous scope. Remove only temporary entries and restore the selected flags. Check that unrelated object rules survived.

#### References

[Directory auditing and inheritance](https://learn.microsoft.com/en-us/defender-for-identity/configure-windows-event-collection) · [Distribution groups](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/audit-distribution-group-management) · [Replication](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/audit-directory-service-replication) · [Detailed replication](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/audit-detailed-directory-service-replication) · [Logging index](#contents)

### 6.5 LDAP and directory diagnostics

An LDAP **bind** establishes how a client identifies itself. A **search** asks for directory entries. A slow search and a weakly protected bind are separate problems. Choose the diagnostic setting for one question at a time.

The Directory Service channel helps identify unsigned connections or expensive searches that routine account audits cannot explain.

#### Prerequisites

Use a writable lab domain controller with a local administrator session. NTDS [the Windows directory service] writes its diagnostics to **Directory Service**. Security policy does not set these levels. NTDS diagnostics are local to each DC. A client can bind on another DC.

Record the [starting settings](#32-save-settings-before-a-change) before any change. Use only your own isolated lab. Follow the domain policy owner for managed computers.

#### Steps

##### Pick one category for one symptom

```powershell
$diag = 'HKLM:\SYSTEM\CurrentControlSet\Services\NTDS\Diagnostics'
$params = 'HKLM:\SYSTEM\CurrentControlSet\Services\NTDS\Parameters'
Get-ItemProperty -LiteralPath $diag | Format-List *
Get-WinEvent -ListLog 'Directory Service' | Select-Object IsEnabled,RecordCount,MaximumSizeInBytes,LogMode
Get-WinEvent -LogName 'Directory Service' -Oldest -MaxEvents 1 | Select-Object TimeCreated
```

DWORD values range from 0 (minimum), 1 (minimal additional detail), 2 (basic), 3 (extensive), 4 (verbose) to 5 (internal detail). Level 0 still permits normal high-priority records. Start with the smallest relevant increase. Record old values and time, check disk and log overwrite risk, then restore. Never set every category to 5.

| Number and category | When to investigate | Compare with |
|---|---|---|
| 1 Knowledge Consistency Checker | DC replication topology or missing links | Sites, schedules and repadmin |
| 2 Security Events | Directory authentication and security behavior | Security events for the same time |
| 5 Replication Events, 19 Inter-site Messaging, 21 Linked-Value Replication | DC synchronization or membership link delay | Originating attribute version and link health |
| 6 Garbage Collection | Cleanup of expired directory objects | Maintenance window and database growth |
| 7 Internal Configuration, 9 Internal Processing | Directory engine or service failures | Service health, CPU and recent change history |
| 8 Directory Access | Unexpected access workload | Client identity and targeted 4662 |
| 10 Performance Counters, 15 Field Engineering | Slow directory searches | Counter trend and event 1644 |
| 13 Name Resolution | Name lookup failures | DNS tests and client site |
| 16 LDAP Interface Events | Client binds and channel protection | 2889 and channel binding events |
| 18 Global Catalog, 20 Group Caching | Forest-wide lookups and cached membership | Site, server role and time |
| 22 DS RPC Client, 23 DS RPC Server | RPC [remote procedure call] errors | Which endpoint initiated the request and network errors |

Other installed values cover Exchange/MAPI interfaces, initialization, service control, backups, setup, schema, transformation, claims and password notifications. Inspect actual names first. Changing these service diagnostics is independent of a Windows Event Log channel's IsEnabled state.

##### Attribute an insecure LDAP bind

On the receiving DC review the existing **Domain controller: LDAP server signing requirements** and **Domain controller: LDAP server channel binding token requirements** under Local Policies → Security Options. Read the following values, including any GPO that sets them. An absent value can mean that version-specific defaults apply. Signing protects message integrity. Channel binding ties supported authentication to the TLS connection. Enabling diagnostics does not change either protection.

```powershell
Get-ItemProperty -Path $params | Select-Object LDAPServerIntegrity,LdapEnforceChannelBinding
$name = '16 LDAP Interface Events'
$prior = Get-ItemPropertyValue -LiteralPath $diag -Name $name -ErrorAction Stop
$prior
$start = Get-Date
try {
    if ($prior -lt 2) { Set-ItemProperty -LiteralPath $diag -Name $name -Value 2 -ErrorAction Stop }
    Get-ItemPropertyValue -LiteralPath $diag -Name $name
    Read-Host 'Observe one approved client operation, then press Enter' | Out-Null
} finally {
    if ($prior -lt 2 -and (Get-ItemPropertyValue $diag -Name $name) -eq 2) {
        Set-ItemProperty -LiteralPath $diag -Name $name -Value $prior
    }
}
Get-WinEvent -FilterHashtable @{
    LogName='Directory Service'; StartTime=$start
    Id=2886,2887,2888,2889,3039,3040,3041,3074,3075
} | Select-Object TimeCreated,Id,RecordId,Message
```

Keep a written copy of the prior value in case the shell closes. Monitor existing applications. An integrated signed or properly protected TLS bind may correctly produce **no 2889**. Do not send test passwords unprotected. For daily records query at least the preceding 25 hours. New diagnostics cannot reconstruct earlier client records.

| ID | Interpretation and extra conditions |
|---|---|
| 2886 | DC reminder about accepting unsigned binds under applicable policy |
| 2887 | Daily summary of permitted insecure binds when applicable |
| 2888 | Daily summary of rejected insecure binds under signing enforcement |
| 2889 | Per-client insecure bind detail with LDAP Interface Events at least 2. Inspect IP, port, attempted identity and bind type |
| 3039 | LDAP over TLS failed channel binding token (CBT) validation under applicable validation policy and diagnostics |
| 3040 | Summary of unprotected LDAPS binds when CBT enforcement is Never and matching activity occurred |
| 3041 | Reminder at startup or periodically when CBT validation is Never |
| 3074 / 3075 | On supported patched DCs, malformed or missing CBT compatibility information. Check level 2, OS updates and policy prerequisites |

Microsoft documents 3039/3074/3075 for When supported or Always, with additional update requirements for 3074/3075. Do not switch enforcement modes merely to generate events. Compare IP and time with DHCP leases, NAT and application service identities. Confirm the application owner, library version, bind method and TLS name validation. Repeat the same operation after the approved client fix.

##### Investigate expensive LDAP searches

A search that visits many entries can return very few results. Check the existing threshold values under **NTDS\Parameters** and Field Engineering under **NTDS\Diagnostics**. Microsoft's example defaults include 30,000 milliseconds for the time threshold, 10,000 for expensive results and 1,000 for inefficient results. Preserve absence as well as values. Start with defaults, observe volume and follow the guidance for the installed build.

```powershell
$thresholds = 'Search Time Threshold (msecs)','Expensive Search Results Threshold','Inefficient Search Results Threshold'
Get-ItemProperty -LiteralPath $params | Select-Object -Property $thresholds
$field = '15 Field Engineering'
$original = Get-ItemPropertyValue -LiteralPath $diag -Name $field -ErrorAction Stop
if ($original -eq 5) { throw 'Already collecting. Coordinate with the current operator.' }
$start = Get-Date
try {
    Set-ItemProperty -LiteralPath $diag -Name $field -Value 5 -ErrorAction Stop
    Read-Host 'Reproduce a known slow request once, then press Enter' | Out-Null
} finally {
    if ((Get-ItemPropertyValue $diag -Name $field) -eq 5) {
        Set-ItemProperty -LiteralPath $diag -Name $field -Value $original
    }
}
Get-WinEvent -FilterHashtable @{LogName='Directory Service';Id=1644;StartTime=$start} |
    Select-Object TimeCreated,MachineName,RecordId,Message
```

For a threshold trial open the exact Parameters key in regedit. Capture the original type, value and absence. Set just **Search Time Threshold (msecs)** as a DWORD, Decimal, to an approved test value such as 5000 for a known six-second request **before** the short capture. No DC reboot is required for that threshold. Restore the original value or remove only the newly created test value immediately afterward. Avoid very low thresholds and deliberately resource-intensive queries. Inspect search base, scope, filter, elapsed time, entries visited and returned, client and available index information. A small, fast lookup should usually be absent.

#### What you should see

Match a relevant 2889 to client, account and binding type when the diagnostic level and activity qualify. A search must meet the chosen thresholds to produce 1644.

#### If it goes wrong

Check the serving DC, exact Registry category and an eligible request. Avoid weakening transport requirements to force a sample.

#### Restore and verify

Restore prior diagnostic levels and thresholds from your notes. Recheck the Registry and Directory Service growth rate. Keep query text restricted.

#### References

[NTDS categories and levels](https://learn.microsoft.com/en-us/troubleshoot/windows-server/active-directory/configure-ad-and-lds-event-logging) · [LDAP signing](https://learn.microsoft.com/en-us/windows-server/identity/ad-ds/ldap-signing) · [Channel binding events](https://learn.microsoft.com/en-us/windows-server/identity/ad-ds/ldap-channel-binding) · [1644 thresholds](https://learn.microsoft.com/en-us/troubleshoot/windows-server/active-directory/event1644reader-analyze-ldap-query-performance) · [Logging index](#contents)

### 6.6 AD FS sign-in and token auditing

A **relying party** is an application that trusts the federation service. **Single sign-on (SSO)** lets a user reuse an existing sign-in. A **farm** is a group of servers sharing service settings. A request can reach any serving node. This matters when a query returns no credential check.

Each request has three separate questions. Were credentials checked? Did the federation server issue a token? Did the application accept it?

| Observation | Evidence to seek | What can still be missing |
|---|---|---|
| User supplies fresh credentials | Security 1202 for success or 1203 for failure | The request may stop before a token can be issued |
| AD FS decides whether to issue a token | Security 1200 for success or 1201 for failure | The application can refuse access afterward |
| User reuses a session | A token decision may exist without a fresh check | Missing 1202 alone does not imply a broken audit |
| A component reports a service problem | AD FS/Admin and any request identifier | An Admin error alone cannot establish a failed password |

**Four independent controls.** The service identity must be allowed to generate audits. The Windows policy must select application audits. The farm must select the outcomes. The audit level must include the details. Check the server that answered the request.

#### Prerequisites

On Windows Server 2022 an AD FS [Active Directory Federation Services] farm can answer sign-ins while an investigator sees no 1203. First identify the node that served the request. An AD FS farm is a group of servers sharing federation settings. The Windows audit policy, running service identity, channel size and forwarding permissions are local to each node.

#### Steps

##### Follow one application request

```mermaid
flowchart TD
    A["Request reaches AD FS"] --> B{"Fresh sign-in needed?"}
    B -->|Yes| C{"Credentials accepted?"}
    C -->|No| D["1203 validation failed"]
    C -->|Yes| E["1202 validation passed"]
    E --> F{"Token issued?"}
    B -->|Session reused| F
    F -->|Yes| G["1200 issued"]
    F -->|No| H["1201 issuance failed"]
    G --> I["Application checks token"]
```

This is a simplified path when auditing is active. One request can produce several records, and some errors occur before these stages. A token does not prove that the application allowed access.

##### Choose the log before changing a setting

| View | Usual state | Useful evidence |
|---|---|---|
| Windows Logs → Security, provider **AD FS Auditing** | Requires the controls below. A default Basic level alone cannot confirm delivery | Credential checks, token issuance and related requests |
| Applications and Services Logs → **AD FS → Admin** | Normally active with the role | Service, trust, certificate and request processing problems such as 364 |
| **AD FS Tracing → Debug** | Normally hidden and disabled | Short, detailed diagnostic traces. Potentially sensitive and expensive |
| Web Application Proxy on the edge server | Role-dependent | Proxy trust, backend connection and external request errors |
| DC Security | Separate [authentication policies](#67-ntlm-kerberos-and-logon-results) | Kerberos or NTLM decisions if that request reached a DC |
| Application audit trail | Controlled by the application | Whether it accepted the token and opened an application session |

Start from a working [test relying party](../../ad-fs/docs/ad-fs-complete.md) [application trusting AD FS]. Metadata retrieval alone is an HTTPS check. Use Windows PowerShell 5.1 as an authorized operator on ADFS01. Save the [initial state](#32-save-settings-before-a-change), including a private `$out` directory. Repeat local checks on every node in scope.

##### 1. Check the identity and the right to generate audits

```powershell
Import-Module ADFS
$before = Get-AdfsProperties
$before | Select-Object HostName,LogLevel,AuditLevel | Export-Clixml -Path "$out\adfs-before.xml" -NoClobber
Get-CimInstance Win32_Service -Filter "Name='adfssrv'" |
    Select-Object Name,State,StartName
Get-AdfsProperties | Format-List HostName,LogLevel,AuditLevel
Get-WinEvent -ListLog '*AD*FS*' -Force | Select-Object LogName,IsEnabled,LogType,RecordCount
Get-WinEvent -ListProvider 'AD FS Auditing' | Select-Object Name,LogLinks
secedit.exe /export /mergedpolicy /cfg "$out\rights.inf" /areas USER_RIGHTS
if ($LASTEXITCODE -ne 0) { throw 'Could not export effective rights' }
Select-String -Path "$out\rights.inf" -Pattern '^SeAuditPrivilege\s*=','^SeServiceLogonRight\s*='
```

Compare StartName with the assigned principal [account or group], including group membership and service identities. The export can contain SIDs. A service SID and a managed service account can have different names. `whoami /priv` in the operator's terminal describes the operator, not the AD FS service.

On the server use `secpol.msc` → **Local Policies → User Rights Assignment → Generate security audits**. For a domain policy use **Computer Configuration → Policies → Windows Settings → Security Settings → Local Policies → User Rights Assignment** in the dedicated AD FS GPO. Check the actual service account has **Generate security audits** (SeAuditPrivilege). Add the required identity there only if missing. Preserve every existing required service and built-in account. A domain policy can replace the whole list. **Log on as a service** and **Manage auditing and security log** are different rights.

Refresh computer policy and export again. A changed user right takes effect in a new service logon. If required, arrange a controlled service restart one node at a time after draining requests. A single-node restart interrupts authentication. Do not restart a farm simply to query a log.

##### 2. Enable the Windows application audit policy on each node

In the AD FS server computer GPO go to **Advanced Audit Policy Configuration → Audit Policies → Object Access → Audit Application Generated**. Configure both Success and Failure, refresh and verify. Use the local set command only on a lab node where Group Policy does not own the setting.

```powershell
auditpol.exe /get /subcategory:"Application Generated"
# Local test alternative only
auditpol.exe /set /subcategory:"Application Generated" /success:enable /failure:enable
auditpol.exe /get /subcategory:"Application Generated"
```

Expect Success and Failure. For the scripted equivalent use `Set-LabAuditPolicy.ps1 -Area Federation` as explained in [policy controls](#34-preview-apply-and-undo-a-local-change). Neither method changes federation properties.

##### 3. Select success and failure in the federation service

Use **AD FS Management → Federation Service → Edit Federation Service Properties → Events**. Capture the previous selections. Select **Success audits** and **Failure audits**. Keep other event choices. Apply and reopen the tab. These correspond to SuccessAudits and FailureAudits in the LogLevel list. Setting a new list without copying existing flags can remove unrelated diagnostic choices.

##### 4. Choose the audit detail for the farm

On a Windows Internal Database (WID) farm use `Get-AdfsSyncProperties` to find the primary computer. Make farm changes there. For SQL-backed farms use the appropriate authorized management node. Allow configuration to reach other nodes. Do not run a farm-setting change independently on every member.

| AuditLevel | Effect | Use |
|---|---|---|
| None | Turns off AD FS audit detail | Investigate an existing None value before relying on these events |
| Basic | Documented 2016-and-later baseline, at most five events for a request | Start here for a small general lab and verify actual records |
| Verbose | All available audit events for a request | Measure capacity. Microsoft Defender for Identity requires this setting on AD FS servers for its relevant events |

###### Manual option

Use with the Events tab above. Capture the original level **before** making changes. Only run the Verbose command for a planned test or an approved ongoing requirement.

```powershell
Set-AdfsProperties -AuditLevel Verbose
Get-AdfsProperties | Format-List HostName,LogLevel,AuditLevel
```

The level controls detail. It does not activate a disabled Windows audit policy or turn on Debug. To configure Basic instead, use `Set-AdfsProperties -AuditLevel Basic` only if this is the intended level on a new test farm.

###### Scripted option for steps 3 and 4

Use this **instead of** the Events tab edits and manual level change. Confirm the earlier rights and Windows policy independently. The [farm helper](https://github.com/ajettesla/infra-handbook/blob/main/02-windows/logging/scripts/Set-LabAdfsAudit.ps1) reads the existing list, keeps current options and adds both audit types via `Set-AdfsProperties -LogLevel`. With no requested level it preserves Verbose and otherwise proposes Basic. It refuses a reduction from Verbose.

```powershell
$tools = '.\02-windows\logging\scripts'
& "$tools\Set-LabAdfsAudit.ps1" -Level Verbose
& "$tools\Set-LabAdfsAudit.ps1" -Level Verbose -Apply -BackupDirectory $out -WhatIf
```

Check the displayed farm and all proposed flags. For an approved isolated farm only, run the next block once. Save the printed JSON backup path. If nothing needs changing there is no write or new backup.

```powershell
& "$tools\Set-LabAdfsAudit.ps1" -Level Verbose -Apply -BackupDirectory $out
Get-AdfsProperties | Format-List HostName,LogLevel,AuditLevel
```

##### 5. Produce a new request and compare the event families

On each possible handling node record `$since = Get-Date` before testing. Use a new browser session on CL01, open the application and complete a permitted sign-in. Record UTC, application, test identity and outcome. A private browser can still use integrated Windows authentication. Reopen the application and compare single sign-on (SSO) with fresh authentication. Where an isolated forms-based test is permitted and safely below lockout limits, one incorrect entry on a disposable user can test the failure path. Otherwise use an existing failure record. Avoid deliberate lockout.

| Security ID | Outcome and stage | What to check |
|---|---|---|
| 1202 / 1203 | Fresh credential validation succeeded / failed | Authentication method, endpoint, user and reason. A cached SSO session can skip this step |
| 1200 / 1201 | Application token issuance succeeded / failed | Relying party, protocol and issuance error. An issued token can still be rejected by the application |
| 1204 / 1205 | Password change request succeeded / failed | Only on an applicable AD FS password change path. A DC reset uses different events |
| 1206 / 1207 | Sign-out request succeeded / failed | Check application and browser session separately |
| 1210 | Applicable extranet lockout activity | Compare the configured mode, location and recorded reason. Check 4740 separately for actual AD account lockout |
| 364 in **Admin** | Error processing a federation request | Read the exception and Activity ID. This can be a protocol, application or trust failure |

```powershell
$events = Get-WinEvent -FilterHashtable @{
    LogName='Security'
    ProviderName='AD FS Auditing'
    Id=1200,1201,1202,1203,1204,1205,1206,1207,1210
    StartTime=$since
} -Oldest
$events | Select-Object TimeCreated,MachineName,ProviderName,Id,RecordId,ActivityId
Get-WinEvent -FilterHashtable @{LogName='AD FS/Admin'; StartTime=$since} -MaxEvents 30 |
    Select-Object TimeCreated,Id,ActivityId,RecordId
& "$tools\Get-IdentityAuditEvidence.ps1" -Role ADFS -Since $since
```

Use the first query to examine all attempts and 1210. The summary helper samples one record per ID for 1200–1207 and Admin 364. If the provider cannot be resolved, query Security by ID and time on that node first, then confirm ProviderName in XML. Preserve the exact name in the [forwarding query](#52-forward-windows-events-to-a-collector).

A success might produce 1202 and then 1200. Reusing SSO might yield 1200 alone. A failed credential check can stop processing before token issuance. Do not require a 1201 alongside each 1203. A 364 alone is insufficient evidence of password guessing. Count distinct requests using reliable activity identifiers and context. Keep a proxy address distinct from an original client address.

##### 6. Diagnose failures beyond Security

**Activity ID.** On an authorized test record use `$events[0].ToXml()` when the result is nonempty. Compare System/Correlation, rendered message and any nested XML. Some builds embed additional data in an unnamed EventData value. Protect personal data. Search the same time window on all nodes using the observed Activity ID, application and request details. A missing ID cannot serve as a shared join key.

**Extranet and certificates.** Event 1210 requires Extranet Smart Lockout in Log-Only or Enforce mode and security auditing on the handling AD FS server. Use an existing event. Review `Get-AdfsAccountActivity -Identity user@lab.example` for an approved lab identity if supported. The sample forwarding file omits 1210. Add it to the Security selector when testing this feature. Read these settings on the federation server. Check a known account's activity using the installed command syntax. Do not change thresholds for a logging test. Compare the externally presented TLS certificate, AD FS signing certificate, partner trust and rollover dates individually.

```powershell
Get-AdfsProperties | Format-List Extranet*,AutoCertificateRollover,Certificate*
Get-Command Get-AdfsAccountActivity -Syntax -ErrorAction SilentlyContinue
Get-AdfsCertificate | Select-Object CertificateType,IsPrimary,
    @{n='Thumbprint';e={$_.Certificate.Thumbprint}},@{n='Expires';e={$_.Certificate.NotAfter}}
Get-AdfsSslCertificate
Get-AdfsRelyingPartyTrust | Select-Object Name,Enabled,Identifier
Get-WinEvent -FilterHashtable @{LogName='AD FS/Admin';StartTime=(Get-Date).AddDays(-1)} |
    Where-Object { $_.Message -match 'certificate|trust|configuration' } |
    Select-Object TimeCreated,Id,RecordId,ActivityId
```

The message filter is an English triage aid. Compare before and after properties, approved changes and native provider messages. Look for expiry, unexpected thumbprints, trust metadata refresh failures and changes to relying party identifiers. A directory rule on **Program Data → Microsoft → ADFS** can audit access to directory objects on a DC. It cannot report every WID or SQL configuration change. See [sensitive directory objects](#64-ad-scope-and-replication).

**Web Application Proxy (WAP).** On the edge host discover the actual channel, then query its recent warnings or errors during one external sign-in. Compare its server name, time and request identifier with AD FS/Admin. Check edge DNS, backend certificate chain, trust and reachability if the farm never saw the request.

```powershell
Get-WinEvent -ListLog '*WebApplicationProxy*' -Force | Select-Object LogName,IsEnabled,RecordCount
Get-WinEvent -FilterHashtable @{
    LogName='Microsoft-Windows-WebApplicationProxy/Admin'
    StartTime=(Get-Date).AddMinutes(-15)
    Level=1,2,3
} | Select-Object TimeCreated,Id,RecordId,ActivityId
```

**Debug tracing.** In Event Viewer choose View → Show Analytic and Debug Logs → AD FS Tracing → Debug. Check its prior state. If disabled, enable it briefly, reproduce one request and stop the new trace before reading or exporting. With the installed name confirmed, a temporary PowerShell alternative is below. Review existing records first because starting certain trace channels resets their data.

```powershell
$name = 'AD FS Tracing/Debug'
$trace = Get-WinEvent -ListLog $name -Force -ErrorAction Stop
if ($trace.IsEnabled) { throw 'An existing trace is active. Coordinate with its owner.' }
wevtutil.exe sl $name /e:true
if ($LASTEXITCODE -ne 0) { throw 'Trace could not start' }
try { Read-Host 'Reproduce one lab request and press Enter' | Out-Null }
finally {
    wevtutil.exe sl $name /e:false
    if ($LASTEXITCODE -ne 0) { Write-Warning 'Verify that the temporary trace stopped.' }
}
Get-WinEvent -LogName $name -Oldest -MaxEvents 20 | Select-Object TimeCreated,Id,ActivityId
```

**WCF and WIF** [Windows Communication Foundation and Windows Identity Foundation] diagnostics are a last resort. Follow Microsoft's linked tracing procedure for the installed version. Back up `%windir%\ADFS\Microsoft.IdentityServer.ServiceHost.exe.config` with its permissions on one drained lab node. In its existing system.diagnostics section inspect the System.ServiceModel and Microsoft.IdentityModel sources and their listeners. After saving the old value, set the affected source’s `switchValue` to `Warning` for an initial warning-level trace. Other supported choices include Critical, Error, Information and Verbose. Keep the existing listeners and the unrelated source unchanged. Avoid message body tracing. Verify the XML, restart the isolated service in a planned window, reproduce once with fictional data and collect the configured trace. Restore the original file and service state, then check service health. Tokens, headers and claims can be exposed. Do not route unrestricted trace text to a routine SIEM feed.

#### What you should see

| Stage | Success | Failure | Interpretation |
|---|---|---|---|
| Fresh credential check | 1202 | 1203 | An existing session can skip the check |
| Token issuance | 1200 | 1201 | Application acceptance is a separate decision |

Use the Security log on the serving node. Keep the Activity ID when supplied.

##### Example to interpret

A permitted lab request shows 1202 at 10:15:01 UTC and 1200 at 10:15:02 UTC on ADFS01. The application then denies access. These are invented times. The two Windows events support credential validation and token issuance. Investigate the application’s authorization decision using its own audit records. Confirm the request identifier before joining records by time.

#### If it goes wrong

If Admin has a 364 but Security is empty, check the service right, Application Generated policy, audit selections and detail level. Inspect the node that served the request. Do not count one request as several failures.

#### Restore and verify

For a manual level-only trial, restore the captured level with `Set-AdfsProperties -AuditLevel $before.AuditLevel` after confirming nobody else changed it. Restore any Events tab changes using its separate before record. For a scripted test review the saved JSON first. Verify farm, original values and that current settings still match RequestedLogLevel and RequestedAuditLevel before applying the prior values. Stop on drift [a change made since the test]. Review per-node policy and user rights separately. Verify with a fresh test after the farm has synchronized.

#### References

[Microsoft AD FS audit setup and WCF tracing](https://learn.microsoft.com/en-us/windows-server/identity/ad-fs/troubleshooting/ad-fs-tshoot-logging) · [Audit event definitions](https://learn.microsoft.com/en-us/windows-server/identity/ad-fs/technical-reference/auditing-enhancements-to-ad-fs-in-windows-server) · [Set-AdfsProperties](https://learn.microsoft.com/en-us/powershell/module/adfs/set-adfsproperties?view=windowsserver2022-ps) · [Farm configuration database](https://learn.microsoft.com/en-us/windows-server/identity/ad-fs/technical-reference/the-role-of-the-ad-fs-configuration-database) · [Extranet Smart Lockout](https://learn.microsoft.com/en-us/windows-server/identity/ad-fs/operations/configure-ad-fs-extranet-smart-lockout-protection) · [Defender for Identity prerequisites](https://learn.microsoft.com/en-us/defender-for-identity/configure-windows-event-collection) · [Logging index](#contents)

### 6.7 NTLM, Kerberos and logon results

**Authentication** checks an identity. **Authorisation** decides which actions that identity is allowed to perform. The **KDC** [Kerberos ticket service on a DC] can issue a ticket before a file server decides whether to accept it. A cached ticket can be used again.

The computer that validates credentials can differ from the destination that accepts a session.

#### Prerequisites

Use CL01 as the client, FS01 as a domain file server and DC01 as a domain controller. A DC can issue tickets without seeing the final network logon. An application can reuse an existing session without a new ticket. Collect both ends before inferring an authentication method.

Record the [starting settings](#32-save-settings-before-a-change) before any change. Use only your own isolated lab. Follow the domain policy owner for managed computers.

#### Steps

##### Kerberos and destination logons

Start with the [computer GPO method](#33-apply-one-domain-audit-policy). On DCs select **Account Logon → Audit Kerberos Authentication Service**, **Audit Kerberos Service Ticket Operations** and **Audit Credential Validation**. Configure Success and Failure. On the server accepting the request enable **Logon/Logoff → Audit Logon** with both outcomes, **Logoff** and **Special Logon** with Success. Include **Account Lockout** with Failure for locked-account attempts. Use these local alternatives only in a locally managed practice environment.

```powershell
# DC
auditpol.exe /set /subcategory:"Kerberos Authentication Service" /success:enable /failure:enable
auditpol.exe /set /subcategory:"Kerberos Service Ticket Operations" /success:enable /failure:enable
auditpol.exe /set /subcategory:"Credential Validation" /success:enable /failure:enable
auditpol.exe /get /category:"Account Logon"
```

```powershell
# Receiving server
auditpol.exe /set /subcategory:"Logon" /success:enable /failure:enable
auditpol.exe /set /subcategory:"Logoff" /success:enable
auditpol.exe /set /subcategory:"Special Logon" /success:enable
auditpol.exe /set /subcategory:"Account Lockout" /failure:enable
auditpol.exe /get /category:"Logon/Logoff"
```

| Computer | Event | What to inspect |
|---|---|---|
| Authenticating DC | 4768 ticket granting ticket (TGT) request | Target user, address, status, pre-authentication and encryption fields |
| DC | 4771 failed Kerberos pre-authentication | Failure code, client IP, type and account. Check time synchronization and stale credentials |
| Issuing DC | 4769 service ticket request, 4770 renewal | Service, requesting user, IP, ticket options, result and encryption type |
| Account authority | 4776 credential validation | Workstation, account and status. Domain accounts normally use a DC, local accounts use the local machine |
| Receiving server | 4624 / 4625 | Logon type, authentication package, IP, workstation, status and substatus |
| Initiating computer | 4648 | A process supplied explicit credentials. Verify the destination outcome independently |
| Session host | 4672, 4647, 4634 | Assigned sensitive privileges, user-initiated sign-out and session termination |
| DC versus destination | 4740 versus 4625 | The account became locked versus an attempt failed. A locked account can produce status 0xC0000234 |

**Correction for 4772 and 4773.** Microsoft documents these as defined but not invoked. Use 4768 and 4769 failure results and the applicable 4771. Do not declare collection broken because 4772/4773 are absent.

Record `$since = Get-Date` on the servers before a new sign-in. On CL01 use an ordinary account already allowed to open the lab share. Check the cache before and after.

```powershell
whoami.exe /user
klist.exe
Get-ChildItem '\\FS01.lab.example\Reports' | Select-Object -First 1
klist.exe
```

```powershell
# Run separately on the relevant DC and receiving server
Get-WinEvent -FilterHashtable @{
    LogName='Security'
    Id=4768,4769,4770,4771,4776,4624,4625,4648,4672
    StartTime=$since
} | Select-Object TimeCreated,MachineName,Id,RecordId,Message
```

Look for a CIFS ticket [ticket for the file service], FS01 network logon type 3 and the actual AuthenticationPackageName. TicketEncryptionType 0x11/0x12 identify AES128/AES256 ticket types, 0x17 identifies RC4. Distinguish the issued ticket from the session key and advertised capabilities. Event fields change with updates. Read by XML name and version. Cross-domain referrals can involve a krbtgt service for another realm and several DCs. Track the account domain, service domain and time. A missing 4769 can mean a cached ticket. Prove NTLM with affirmative evidence before calling it fallback.

##### NTLM monitoring before restrictions

Use **Computer Configuration → Policies → Windows Settings → Security Settings → Local Policies → Security Options**. Configure only the audit choices approved for the lab. Record the prior values first. Never replace an existing deny policy with Audit all to obtain sample traffic.

| GPO target | Network security → Restrict NTLM option | Observation setting and common records |
|---|---|---|
| CL01 sending a request | Outgoing NTLM traffic to remote servers | Audit all. Look for 8001 on the client |
| FS01 receiving one | Audit Incoming NTLM Traffic | Enable auditing for all accounts. Look for 8002 on the server |
| DCs | Audit NTLM authentication in this domain | Enable all. Inspect 8004 and related 8003 domain or server-side audit messages for the particular path |

For a DC monitoring deployment Microsoft documents all three audit options together for 8004. Scope that DC policy to DCs. Check the actual event text and direction before interpreting 8003. On updated Windows 11 24H2 and Server 2025 installations check availability of enhanced 4020/4021 client, 4022/4023 server and 4032/4033 DC events. Their presence depends on build and policy.

```powershell
gpupdate.exe /target:computer /force
gpresult.exe /scope computer /r
$log = 'Microsoft-Windows-NTLM/Operational'
Get-WinEvent -ListLog $log | Select-Object LogName,IsEnabled,RecordCount
# If installed, disabled and approved for the test
wevtutil.exe sl $log /e:true
Get-WinEvent -FilterHashtable @{
    LogName=$log
    Id=8001,8002,8003,8004,4020,4021,4022,4023,4032,4033
    StartTime=(Get-Date).AddHours(-1)
} | Select-Object TimeCreated,MachineName,Id,RecordId,Message
```

Observe an approved existing dependency, then compare a Kerberos-capable share. For NTLM inspect 4624/4625 on FS01 and 4776 on the account authority. 4776 alone lacks a reliable destination and client IP. A proxy or application pool can hide the original client.

**LAN Manager authentication level** governs protocol compatibility. **Minimum session security for NTLM SSP based clients** and the corresponding **servers** policies govern negotiated protections. **Add remote server exceptions** and **Add server exceptions in this domain** affect enforcement. None is a general logging switch. Document the specific dependency, owner, expiry and test result before any exception. Keep existing protection during discovery.

##### LDAP on domain controllers

LDAP [directory lookup and update protocol] binds establish an identity. Directory Service events report different conditions from Security 4662. Use [the NTDS diagnostic lab](#65-ldap-and-directory-diagnostics) for Registry commands, channel binding, event 2889 and expensive queries. For authentication service traces see [Kerberos and Netlogon diagnostics](#68-kerberos-netlogon-and-tls-traces). For service principal name (SPN), delegation, trust and KRBTGT changes see [sensitive object auditing](#64-ad-scope-and-replication).

#### What you should see

A fresh Kerberos exchange may include DC 4768 and 4769 followed by destination 4624. NTLM validation can produce 4776 at the account authority.

#### If it goes wrong

Cached tickets can remove a step. Check the destination authentication package. Do not infer NTLM from a missing Kerberos event.

#### Restore and verify

Return temporary NTLM audit options, channel settings and success or failure flags to their recorded states. Leave existing deny settings intact. Refresh the policy and recheck both ends.

#### References

[Credential Validation](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/audit-credential-validation) · [4772](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/event-4772) · [4773](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/event-4773) · [4769](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/event-4769) · [NTLM group policies](https://learn.microsoft.com/en-us/defender-for-identity/configure-windows-event-collection) · [New NTLM evidence](https://techcommunity.microsoft.com/blog/CoreInfrastructureandSecurityBlog/active-directory-hardening-series---part-8-%E2%80%93-disabling-ntlm/4485782) · [Logging index](#contents)

### 6.8 Kerberos, Netlogon and TLS traces

Netlogon helps domain members communicate with their domain. **Schannel** is the Windows component supporting TLS. A trace describes one part of a connection. Choose a short capture window and an end condition before starting.

Use a short diagnostic capture to separate ticket, policy, secure channel and TLS [encrypted transport] failures.

#### Prerequisites

Use [the regular authentication records](#67-ntlm-kerberos-and-logon-results) first. These settings are for one machine, a known time window and an approved test request. Record whether each Registry value existed, its type and value. An absent value and a stored zero can have different meanings.

Record the [starting settings](#32-save-settings-before-a-change) before any change. Use only your own isolated lab. Follow the domain policy owner for managed computers.

#### Steps

##### Kerberos client and KDC

On the client inspect the installed logs and client parameters. The KDC [Key Distribution Center] runs on the DC. It has its own logging options. Name filters find channels installed on that build. Inspect the full channel name and current state before using `wevtutil.exe sl $name /e:true` for an approved Operational channel.

```powershell
Get-WinEvent -ListLog '*Kerberos*','*KDC*' -Force | Select-Object LogName,LogType,IsEnabled
$client = 'HKLM:\SYSTEM\CurrentControlSet\Control\Lsa\Kerberos\Parameters'
Get-ItemProperty -Path $client | Select-Object LogLevel
klist.exe
Get-WinEvent -FilterHashtable @{LogName='System';StartTime=(Get-Date).AddMinutes(-15)} |
    Where-Object ProviderName -match 'Kerberos|KDC' |
    Select-Object TimeCreated,ProviderName,Id,Message
```

For a brief client diagnostic on an approved VM, set the existing Parameters key's DWORD **LogLevel** to 1, reproduce one ordinary access to the expected service and rerun the System query. For example, `New-ItemProperty -LiteralPath $client -Name LogLevel -PropertyType DWord -Value 1 -Force` requires first recording the original state. The setting is dynamic on supported systems. Restore it promptly. A client can log normal protocol negotiation errors. Check the eventual service result before interpreting one error.

On the DC inspect KdcExtraLogLevel. It is a bitmask [several choices stored as flags in one number]. Microsoft documents 0x1 for unknown service principal auditing including 4769 failures, 0x2 for PKINIT [certificate-based initial sign-in] errors including System 21, 0x4 for additional KDC errors and 0x10 for encryption type and bad option errors. Preserve unrelated bits. This is separate from Kerberos Advanced Audit Policy.

```powershell
$kdc = 'HKLM:\SYSTEM\CurrentControlSet\Services\Kdc'
Get-ItemProperty -LiteralPath $kdc | Select-Object KdcExtraLogLevel
auditpol.exe /get /subcategory:"Kerberos Service Ticket Operations"
```

For a controlled test with an existing DWORD, read `$old = Get-ItemPropertyValue $kdc -Name KdcExtraLogLevel -ErrorAction Stop` and preview `Set-ItemProperty $kdc -Name KdcExtraLogLevel -Value ($old -bor 1) -WhatIf`. Apply without WhatIf only in an approved window. If absent, confirm the documented default on your build before creating any override. Follow the version-specific KDC activation requirements and arrange a maintenance window for any required service or server restart. Restore the original flags after the test. Check DNS, time, SPN ownership and referrals [requests sent to another realm] before assuming password failure.

##### Netlogon troubleshooting

When the DC's 4776 shows a workstation but the actual service path remains unclear, observe Netlogon briefly on the participating server or DC. Record the initial DBFlag and existing log files. Protect logs containing users and internal names.

```powershell
$net = 'HKLM:\SYSTEM\CurrentControlSet\Services\Netlogon\Parameters'
Get-ItemProperty $net | Select-Object DBFlag,MaximumLogFileSize
Get-ChildItem "$env:windir\debug\netlogon*" -ErrorAction SilentlyContinue
nltest.exe /dbflag:0x2080ffff
Get-Content "$env:windir\debug\netlogon.log" -Tail 30
```

Check the timestamp after one known operation. Active systems can rotate into netlogon.bak quickly. On supported modern builds a restart is normally unnecessary. For a previously inactive trace use `nltest.exe /dbflag:0x0` after the capture. If other tracing existed return its actual mask using the same utility. Preserve the original Registry state and check the final file activity. Do not leave verbose diagnostics running.

##### Group Policy and Schannel

For policy failures start with `gpresult.exe /scope computer /r` and **Microsoft-Windows-GroupPolicy/Operational**. Find the policy processing ActivityID. Compare applied and denied GPOs with effective auditpol output. On a private test member requiring deeper tracing, prepare the protected `%windir%\debug\usermode` directory. Under `HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Diagnostics` set DWORD **GPSvcDebugLevel** to hexadecimal 30002, refresh computer policy, collect `gpsvc.log` and restore the old value. Use only for a short reproduction.

Schannel provides Windows TLS services. Check **System → Schannel** for errors first. Under `HKLM\SYSTEM\CurrentControlSet\Control\SecurityProviders\SCHANNEL` the DWORD **EventLogging** combines error (1), warning (2) and informational (4) choices. Value 7 includes all three. This setting requires a reboot to take effect. Plan both change and restoration reboots. Avoid changing TLS versions or cipher settings for logging.

```powershell
Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Control\SecurityProviders\SCHANNEL' | Select-Object EventLogging
Get-WinEvent -FilterHashtable @{LogName='System';ProviderName='Schannel';StartTime=(Get-Date).AddHours(-2)} |
    Select-Object TimeCreated,Id,Message
```

Compare the failed connection time with the certificate chain in [CAPI2](#69-ad-cs-issuance-and-template-auditing). A TLS failure can precede authentication and leave the application with no user event.

#### What you should see

The selected provider or debug file records activity from the test window. Match the service, error and timestamp to the request.

#### If it goes wrong

Check the side reporting the failure, trace level, output location and activation requirement. A successful request may produce no error record.

#### Restore and verify

Verify each touched Registry value against its saved type and data. Restore any temporary debug setting and confirm the service remains healthy.

#### References

[Kerberos client logging](https://learn.microsoft.com/en-us/troubleshoot/windows-server/active-directory/enable-kerberos-event-logging) · [KDC flags](https://learn.microsoft.com/en-us/troubleshoot/windows-server/windows-security/kerberos-protocol-registry-kdc-configuration-keys) · [Netlogon](https://learn.microsoft.com/en-us/troubleshoot/windows-client/windows-security/enable-debug-logging-netlogon-service) · [Group Policy](https://learn.microsoft.com/en-us/troubleshoot/windows-server/group-policy/applying-group-policy-troubleshooting-guidance) · [Schannel](https://learn.microsoft.com/en-us/windows-server/security/tls/tls-registry-settings) · [Logging index](#contents)

### 6.8a OpenSSH server auditing {#69-openssh-server-auditing}

Windows can include the optional OpenSSH server component. OpenSSH is not part of Windows native event logging; it writes its own logs and uses a different event provider than Windows Security events.

**Question:** Did a user sign in via OpenSSH? Did an SSH key authentication succeed or fail?

**Machine:** The Windows server running OpenSSH server.

**Turn on:** OpenSSH server must be installed and the `sshd` service running. Logging is configured in `sshd_config`, not through Windows audit policy.

**Test:** Generate an SSH sign-in attempt (successful and failed) and check the OpenSSH logs.

**Find:**

```powershell
# Check if OpenSSH server is installed
Get-WindowsFeature -Name OpenSSH.Server

# Check OpenSSH service status
Get-Service sshd

# Check sshd_config for logging level
Get-Content "$env:ProgramData\ssh\sshd_config" | Select-String -Pattern '^(#?LogLevel|#?SyslogFacility)'
```

**OpenSSH event channels:**
- **Security channel**: Windows sign-on events (4624/4625) appear in Security when the user authenticates through Windows authentication
- **OpenSSH operational log**: `%ProgramData%\ssh\logs\sshd.log` (when `SyslogFacility AUTH` and `LogLevel VERBOSE` are configured in `sshd_config`)

**Test steps:**

```powershell
# Check if OpenSSH server is installed
Get-WindowsFeature -Name OpenSSH.Server

# Check sshd service status
Get-Service sshd

# Check sshd_config for logging settings
Get-Content "$env:ProgramData\ssh\sshd_config" | Select-String -Pattern '^(#?LogLevel|#?SyslogFacility)'
```

**Expected output:** `LogLevel VERBOSE` and `SyslogFacility AUTH` should be set for detailed logging. If commented out, add them to `sshd_config` and restart `sshd`:

```powershell
# Enable verbose logging in sshd_config (isolated lab only)
$sshdConfig = "$env:ProgramData\ssh\sshd_config"
$content = Get-Content $sshdConfig -Raw
$content = $content -replace '#LogLevel INFO', 'LogLevel VERBOSE'
$content = $content -replace '#SyslogFacility AUTH', 'SyslogFacility AUTH'
$content | Out-File -FilePath $sshdConfig -Encoding utf8
Restart-Service sshd
```

**Proves:** Windows Security event 4624/4625 records the Windows authentication result; OpenSSH logs record the SSH protocol-level authentication attempt.

**Does not prove:** OpenSSH logon events appear in the Windows Security log unless Windows authentication is also used.

**Undo:** Restore the original `sshd_config` and restart `sshd`.

---

### 6.9 AD CS issuance and template auditing

A **certificate** links an identity to a public key. A **template** defines rules for requesting and issuing certificates. A request, a decision by the certificate authority and later use of a certificate are separate actions. The request number connects the first two on that authority.

Separate the request, the certificate authority decision and later use of the certificate.

#### Prerequisites

One certificate request can leave evidence on the requesting computer, the certification authority (CA) and a domain controller. AD CS [Active Directory Certificate Services] uses both a Windows audit policy and its own event filter. A DC records changes to a template in Active Directory. A CA can load that template later.

#### Steps

##### On CA01, record both filters

Open elevated Windows PowerShell under a designated CA administrator in the [certificate lab](../../certificates/docs/certificates-complete.md). Use the [backup procedure](#32-save-settings-before-a-change) first. Record the original filter and edit flags, who can change them, and the active issuing CA.

```powershell
Get-Service CertSvc
auditpol.exe /get /subcategory:"Certification Services"
certutil.exe -getreg CA\AuditFilter
certutil.exe -getreg policy\EditFlags
certutil.exe -catemplates
```

1. **CA computer policy → Advanced Audit Policy Configuration → Audit Policies → Object Access → Audit Certification Services**. Enable Success and Failure. Refresh and verify. Local lab alternative `auditpol.exe /set /subcategory:"Certification Services" /success:enable /failure:enable`.
2. Open `certsrv.msc`. Right-click the issuing CA → Properties → Auditing. Record current choices. Select **Issue and manage certificate requests** for the first test. The table shows additional categories. Keep existing selections.
3. Arrange a controlled Certificate Services restart after filter changes. A restart interrupts enrollment. Verify service health and reread both filters. The selected events normally go to **Windows Logs → Security**, Windows auditing provider.

| CA Auditing category | Bit | Representative Security evidence |
|---|---|---|
| Start and stop the service | 1 | 4880 start, 4881 stop |
| Back up and restore the CA database | 2 | 4876/4877 backup started/completed, 4878/4879 restore started/completed |
| Issue and manage requests | 4 | 4886 received, 4887 issued, 4888 denied, 4889 pending |
| Revoke certificates and publish revocation lists | 8 | 4870 revoked, 4871 publication requested, 4872 published |
| Change CA security settings | 16 | 4882 permissions changed, 4885 filter changed with applicable auditing |
| Store and retrieve archived keys | 32 | 4883 archived key retrieved. Review 4884 separately for a certificate imported into the CA database |
| Change CA configuration | 64 | 4890 manager settings, 4891 configuration entry, 4892 property |

The filter adds selected bit values. For example, 127 selects all seven categories. `certutil.exe -setreg CA\AuditFilter 127` **replaces** the current mask. Use that command only for an approved all-category lab or an explicitly required baseline. The console is safer for adding one category. An outcome such as a denied request can still represent successful processing of the denial. Inspect the actual event, disposition and request ID.

##### Verify one request

Record `$since = Get-Date` on CA01. On the test client open `certlm.msc` → Personal → Certificates → All Tasks → Request New Certificate and enroll only for an approved lab machine template. Confirm the requested subject and purpose. On CA01 check Issued, Pending and Failed Requests for the same request number.

```powershell
Get-WinEvent -FilterHashtable @{
    LogName='Security';StartTime=$since
    Id=4886,4887,4888,4889,4870,4882,4885,4891,4898,4899,4900
} -Oldest | Select-Object TimeCreated,Id,RecordId,Message
```

Expect 4886 and, after successful issuance, 4887. Match CA name plus Request ID. Keep requester, template, serial number, certificate purpose and outcome where present. A pending request can complete well outside the query window. Do not revoke real certificates, run a restore or change CA rights to make an event.

##### Verify two independent template paths

**Directory copy.** On the writing DC enable [Directory Service Changes and Access](#63-ad-object-changes-and-access). In ADSI Edit connect to Configuration → CN=Services → CN=Public Key Services → CN=Certificate Templates → selected disposable template → Properties → Security → Advanced → Auditing. Select the authorized operator, this object only and successful writes to the selected property, for example displayName. Add Change permissions auditing separately for permission reviews. Expect scoped 5136 and access-dependent 4662. Keep enrollment permissions and issuance requirements unchanged.

**CA copy.** On an enterprise CA verify CA event auditing, AuditFilter and the policy module first. Microsoft's template-monitoring procedure uses the following additional flag with the Microsoft policy module. In an isolated CA maintenance window, apply only if missing, then restart once and verify.

```powershell
certutil.exe -getreg policy\EditFlags
certutil.exe -setreg policy\EditFlags +EDITF_AUDITCERTTEMPLATELOAD
if ($LASTEXITCODE -ne 0) { throw 'Policy module update failed' }
Restart-Service -Name CertSvc -ErrorAction Stop
Get-Service CertSvc
certutil.exe -getreg policy\EditFlags
```

4898 indicates a template load. 4899 concerns an updated loaded template and 4900 its changed permissions. A CA may notice these changes on a later enrollment attempt. A directory write alone does not guarantee an immediate CA event. Compare template name, CA, replication, prior load and an approved request. Use an archived example for sensitive permission changes. If the test added the flag, review current flags, remove only that addition with `certutil.exe -setreg policy\EditFlags -EDITF_AUDITCERTTEMPLATELOAD` and arrange the restart with restoration of the old filter.

##### Client-side visibility

```powershell
Get-WinEvent -ListLog '*CertificateServicesClient*','*CAPI2*' -Force |
    Select-Object LogName,IsEnabled,RecordCount
wevtutil.exe sl Microsoft-Windows-CAPI2/Operational /e:true
Get-ChildItem Cert:\LocalMachine\My | Select-Object Subject,Thumbprint,NotAfter,HasPrivateKey
```

On the client check Application for **CertificateServicesClient-AutoEnrollment** and **CertificateServicesClient-CertEnroll**. Where installed, enable the specific enrollment or lifecycle Operational channel through its properties. In the machine GPO under Windows Settings → Security Settings → Public Key Policies inspect Certificate Services Client – Auto-Enrollment. Check template Read, Enroll and Autoenroll rights. After a normal policy refresh, an approved `certutil.exe -pulse` can initiate pending auto-enrollment work. It can affect multiple templates. Use only on a dedicated client. Inspect CAPI2/Operational for chain building and validation during one normal TLS connection. Restore prior tracing state after export.

**Private keys, imports and exports.** Under System → Audit System Integrity and Audit Other System Events check the provider-specific evidence available for the selected key storage provider. Inspect Security 5058 key file operations, 5059 key migration and 5061 cryptographic operations where supported. Verify the operation type, key name, provider, actor, status and process. A public certificate import is different from a private key export. An export of an existing key might never touch the issuing CA. Combine certificate store inventory, application logs, approved process creation and scoped file auditing for the destination. Do not collect secrets or export production keys to test. A hardware or non-exportable key can have its own audit trail.

#### What you should see

Look for request 4886 and its decision, such as issue 4887 or denial 4888. Compare request number and issuing CA together.

#### If it goes wrong

Confirm the Windows audit policy and the CA filter. An AD template edit and a CA loading a template have separate evidence.

#### Restore and verify

Restore the original CA filter and test policy in a controlled window. Verify service health after any required restart. Follow the CA owner’s process for test certificates.

#### References

[CA configuration and permissions](https://learn.microsoft.com/en-us/windows-server/identity/ad-cs/secure-delegate-audit-certification-authority) · [Certification Services event list](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/audit-certification-services) · [Microsoft template monitoring](https://learn.microsoft.com/en-us/previous-versions/windows/it-pro/windows-server-2012-R2-and-2012/dn786432%28v%3Dws.11%29) · [Key migration 5059](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/event-5059) · [Logging index](#contents)

### 6.10 WMI and WinRM logging

A management request has a caller, a transport [way of carrying the request] and a target. A WMI provider supplies the requested data. An error from that provider and a failure to connect to the computer have different causes.

A successful remote connection can still fail when a user asks a management provider for data. Observe the request on both hosts.

#### Prerequisites

Use CL01 and FS01 with a permitted internal management path. For other remote activity use [RDP](#611-remote-desktop-and-gateway-sessions), [NPS](#612-nps-radius-and-vpn-accounting) or [firewall](#613-firewall-decisions-and-changes).

[Save the earlier policy and channel state](#32-save-settings-before-a-change). Keep the Windows build, shell version and test time with your observations.

#### Steps

##### WMI and WinRM

WMI [Windows Management Instrumentation] organizes providers in namespaces [named groups of management objects with their own permissions]. CIM [Common Information Model] cmdlets can use WS-Management through WinRM or a separate DCOM [distributed component communication] path. A WinRM test cannot prove DCOM works. Use the [remote administration guide](../../remote-management/docs/remote-management.md) for service, listener and firewall setup.

On both endpoints inspect the installed channels. Record IsEnabled before any change. Enable only the missing Operational channels on authorized test hosts. Agree on one UTC time window.

```powershell
Get-WinEvent -ListLog '*WMI-Activity*','*WinRM*' -Force |
    Select-Object LogName,LogType,IsEnabled,RecordCount
wevtutil.exe sl Microsoft-Windows-WMI-Activity/Operational /e:true
wevtutil.exe sl Microsoft-Windows-WinRM/Operational /e:true
Get-Service Winmgmt,WinRM
winrm.exe enumerate winrm/config/listener
auditpol.exe /get /category:"Object Access"
```

On FS01 run `wmimgmt.msc` → WMI Control (Local) → Properties → Security → Root → CIMV2 → Security. Record the effective **Enable Account** and **Remote Enable** rights of a dedicated read-only group. Add only necessary rights on the intended namespace and restrict inbound firewall scope to management clients. Execute Methods, Full Write and administrative membership are unnecessary for a simple inventory when the provider permits reads. Keep DCOM activation restrictions, authentication and packet protection in place. Prefer domain Kerberos and approved encrypted management. Avoid wildcard TrustedHosts or blanket firewall exceptions.

For auditing, open **Advanced → Auditing → Add** on that namespace. Choose the actual operator, this namespace only and the required successful or failed access, such as Remote Enable. This is independent of the Permissions tab. Microsoft's namespace procedure also requires object access auditing. For a standalone classic-policy test select Local Policies → Audit Policy → Audit object access. On an advanced-policy host verify the applicable effective object access settings for the build. Do not mix classic and advanced policies. Check the actual Security 4662 object server and type. An AD Directory Service Access 4662 is a separate source. Confirm coverage with a known authorized read and a permitted negative test before relying on the result.

On CL01 test an existing, approved WinRM path using current credentials.

```powershell
$server = 'FS01.lab.example'
Test-WSMan -ComputerName $server
$session = New-CimSession -ComputerName $server -Authentication Kerberos -ErrorAction Stop
try {
    Get-CimInstance -CimSession $session -Namespace root/cimv2 -ClassName Win32_OperatingSystem |
        Select-Object CSName,Caption,Version
} finally { Remove-CimSession $session }
```

On an existing DCOM-enabled path, repeat with `New-CimSession -ComputerName $server -SessionOption (New-CimSessionOption -Protocol Dcom)`. Confirm the selected transport, service and firewall policy before attributing differences to WMI. DCOM normally uses the RPC endpoint mapper and negotiated RPC ports. WinRM commonly uses 5985 or 5986. Scope by approved service and source. Do not open an unrestricted range for this exercise.

| Evidence | Meaning and validation |
|---|---|
| WMI-Activity/Operational 5857, 5858 | Provider start or operation error. Compare Operation, ClientMachine, ClientProcessId and ResultCode. A successful read can be silent |
| 5859–5861 where present | Inspect the build-specific message and any registration details |
| WinRM/Operational | Compare client and server transport or authorization failures. A DCOM call need not appear here |
| Security 4624/4625, 4688 and 5156/5157 | Accepted or rejected logon, relevant process and network outcomes. A provider can serve a read without creating a child process |
| Sysmon 19, 20, 21 | New permanent WMI filter, consumer and binding registration. An existing object may predate monitoring |

For one short trace on the receiving machine, select View → Show Analytic and Debug Logs. Verify that WMI-Activity/Trace is currently disabled and has no evidence to preserve. Use an owner-approved trace only. Repeat the read from CL01 while the prompt waits.

```powershell
$name = 'Microsoft-Windows-WMI-Activity/Trace'
if ((Get-WinEvent -ListLog $name -Force -ErrorAction Stop).IsEnabled) { throw 'Trace already active' }
wevtutil.exe sl $name /e:true
if ($LASTEXITCODE -ne 0) { throw 'Trace could not start' }
try { Read-Host 'Run the single authorized test and press Enter' | Out-Null }
finally { wevtutil.exe sl $name /e:false }
Get-WinEvent -LogName $name -Oldest -MaxEvents 25 | Select-Object TimeCreated,Id,Message
```

Check the trace stopped. For WinRM discover Analytic or Debug by the command above and follow the same short-window procedure on the side reporting an error. Trace files can contain management arguments. Inspect existing subscriptions read-only with `Get-CimInstance -Namespace root/subscription -ClassName __EventFilter` and the analogous __EventConsumer and __FilterToConsumerBinding classes. Compare with the [Sysmon sample](#38-choose-a-sysmon-test-configuration) and approved agent inventory.

#### What you should see

Compare the returned OS name with the target host. A failing operation may produce WMI-Activity 5858. Routine successful queries need not produce it.

#### If it goes wrong

Check WinRM reachability separately from WMI namespace permissions. Match the user, machine and operation. A client process number belongs to its own computer.

#### Restore and verify

Confirm the temporary trace has stopped. Restore channel states and only the added namespace audit entry. Test the approved read again.

#### References

[WMI access auditing](https://learn.microsoft.com/en-us/windows/win32/wmisdk/access-to-wmi-namespaces) · [WMI tracing](https://learn.microsoft.com/en-us/windows/win32/wmisdk/tracing-wmi-activity) · [Remote WMI](https://learn.microsoft.com/en-us/windows/win32/wmisdk/securing-a-remote-wmi-connection)

### 6.11 Remote Desktop and gateway sessions

A remote desktop can remain signed in after a network disconnect. **Reconnect** resumes an existing session. **Logoff** ends it. Separate the gateway, the destination computer and the session identifier.

A connection can authenticate before a desktop opens. A disconnect can leave the session alive.

#### Prerequisites

Use an approved Remote Desktop server and console access in the lab. Save the TerminalServices channel states. For network authorization use the [NPS procedure](#612-nps-radius-and-vpn-accounting).

Record the [starting settings](#32-save-settings-before-a-change) before any change. Use only your own isolated lab. Follow the domain policy owner for managed computers.

#### Steps

On the receiving machine enable [Logon, Logoff and Special Logon](#67-ntlm-kerberos-and-logon-results) plus **Logon/Logoff → Audit Other Logon/Logoff Events**.  Use only the corresponding local lab commands.

```powershell
auditpol.exe /set /subcategory:"Other Logon/Logoff Events" /success:enable /failure:enable
Get-WinEvent -ListLog '*TerminalServices*','*RdpCoreTS*','*RDPClient*' -Force |
    Select-Object LogName,IsEnabled,RecordCount
wevtutil.exe sl Microsoft-Windows-TerminalServices-RemoteConnectionManager/Operational /e:true
wevtutil.exe sl Microsoft-Windows-TerminalServices-LocalSessionManager/Operational /e:true
wevtutil.exe sl Microsoft-Windows-RemoteDesktopServices-RdpCoreTS/Operational /e:true
```

Run `mstsc.exe` from CL01 to the lab server with Network Level Authentication enabled. Note the client address and time. Connect, disconnect, reconnect, then sign out. A private network and an approved group must already be configured.

| Stage | Source and interpretation |
|---|---|
| Client and transport | On CL01 inspect the installed TerminalServices-RDPClient/Operational or ClientActiveXCore provider. On FS01 inspect RdpCoreTS/Operational for transport errors |
| Gateway and network policy | On RD Gateway inspect TerminalServices-Gateway/Operational. Look for the user, requested host and resource authorization. On the NPS server 6272 grants or 6273 denies access |
| Authentication | RemoteConnectionManager 1149 on supported paths and Security 4624 type 10 or 4625. Network Level Authentication can fail before desktop creation |
| Session | LocalSessionManager 21 start, 24 disconnect, 25 reconnect, 23 sign-out where present. Compare Security 4779 disconnect, 4778 reconnect, 4634/4647 logoff |
| Configuration | Audit the fDenyTSConnections value under HKLM\SYSTEM\CurrentControlSet\Control\Terminal Server and UserAuthentication under WinStations\RDP-Tcp using [Registry rules](#614-registry-value-auditing). Review GPO and firewall changes together |

#### What you should see

Compare the client, session and user. Look for 4779 on disconnect and 4778 on reconnect. Confirm the final sign-out separately.

#### If it goes wrong

If 1149 appears alone, check LocalSessionManager and the receiving host’s Security log. Review gateway policy when a gateway is involved.

#### Restore and verify

Sign out the temporary session. Return changed channel states and audit flags to their prior settings. Keep Network Level Authentication enabled.

#### References

[Session audit events](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/audit-other-logonlogoff-events) · [Session stages](#67-ntlm-kerberos-and-logon-results)

### 6.12 NPS, RADIUS and VPN accounting

A network device can pass a request to a RADIUS server. NPS checks a policy and returns a decision. **Accounting** records later session details. A grant alone cannot tell you how long the session lasted.

Network Policy Server (NPS) accepts or rejects access requests. Accounting records track session use separately.

#### Prerequisites

Use the configured NPS server with a known RADIUS client [device asking NPS for an access decision]. Save the current accounting destination and test policy.

Record the [starting settings](#32-save-settings-before-a-change) before any change. Use only your own isolated lab. Follow the domain policy owner for managed computers.

#### Steps

For a gateway or VPN using RADIUS [network access authentication protocol], configure the authorized NPS node separately.

```powershell
auditpol.exe /set /subcategory:"Network Policy Server" /success:enable /failure:enable
auditpol.exe /get /subcategory:"Network Policy Server"
Get-WinEvent -FilterHashtable @{LogName='Security';Id=6272,6273;StartTime=(Get-Date).AddHours(-1)} |
    Select-Object TimeCreated,Id,Message
```

In `nps.msc` → Accounting configure the approved local file or SQL destination separately. Include accounting start and stop and required requests. Record format, rollover and effective directory, commonly under %SystemRoot%\System32\LogFiles. Verify a permitted connection, reason code, client, network policy and session ID. Check VPN client Application/RasClient and server RemoteAccess or RRAS logs for tunnel setup independently. A gateway authorization, a desktop sign-in and an accounting record are different decisions.

#### What you should see

Security 6272 means access was granted and 6273 indicates denial. Compare the policy name, client device and reason code to an accounting entry for that session.

#### If it goes wrong

Check which server evaluated policy and whether a proxy forwarded the request. Then check the configured file or database and the account writing it.

#### Restore and verify

Remove trial accounting options only after preserving results. Restore the chosen audit flags and confirm normal authorized requests still work.

#### References

[NPS evidence](https://learn.microsoft.com/en-us/windows-server/networking/technologies/nps/nps-data-collection)

### 6.13 Firewall decisions and changes

A **profile** selects settings for a network type. A **rule** allows or blocks traffic. The Windows Filtering Platform applies filtering decisions. A changed rule, a blocked connection and a text entry describe different activity.

A firewall file records traffic. Security auditing can also record filtering decisions and changes to rules.

#### Prerequisites

Use a member with a known active profile and console access. Record the profile settings and initial audit flags. Full success logging can be expensive.

Record the [starting settings](#32-save-settings-before-a-change) before any change. Use only your own isolated lab. Follow the domain policy owner for managed computers.

#### Steps

In the active profile in `wf.msc` → Properties → Logging → Customize, set a bounded path writable by the firewall service. Log dropped packets. Enable successful connections only after measuring volume. Windows Filtering Platform Security auditing is independent of pfirewall.log. Use **Object Access → Filtering Platform Connection** and **Filtering Platform Packet Drop**, plus **Policy Change → MPSSVC Rule-Level Policy Change**.

```powershell
Get-NetConnectionProfile
Get-NetFirewallProfile | Select-Object Name,Enabled,LogFileName,LogMaxSizeKilobytes,LogAllowed,LogBlocked
Set-NetFirewallProfile -Profile Domain -LogBlocked True -LogMaxSizeKilobytes 16384 -WhatIf
auditpol.exe /set /subcategory:"Filtering Platform Connection" /success:enable /failure:enable
auditpol.exe /set /subcategory:"Filtering Platform Packet Drop" /failure:enable
auditpol.exe /set /subcategory:"MPSSVC Rule-Level Policy Change" /success:enable
```

Apply the profile command without WhatIf only on the intended Domain profile with an approved size. Verify effective settings. Compare 5156 allowed, 5157 blocked, 5152 packet dropped and 4946/4947/4948 local rule added/modified/deleted. A GPO refresh can use different records. Match application, direction, addresses, ports, protocol and original time. Read the text file's #Fields header before parsing. Stop high-volume trials and return the profile, audit settings and test channel states to their prior values.

#### What you should see

Compare one approved connection with a previous denied attempt. Check direction, profile, addresses, ports, process and decision. A firewall file line and 5156 come from separate settings.

#### If it goes wrong

Check the active profile, file write rights and whether a domain policy controls it. A packet drop and a blocked connection may use different IDs.

#### Restore and verify

Restore only the logging path, size, profile logging choices and temporary audit flags that you changed. Recheck the active profile and normal connectivity.

#### References

[Firewall profile](https://learn.microsoft.com/en-us/powershell/module/netsecurity/set-netfirewallprofile) · [Traffic volume](#43-measure-volume-noise-and-cost)

### 6.14 Registry value auditing

A Registry **key** is a container. A **value** stores named data within it. Decide which value and which writer you want to observe before selecting Set Value on the key.

A Registry value can change silently when the matching object rule is missing. Capture a test write to a disposable key.

#### Prerequisites

Use a dedicated member server. Verify the [host's effective policy](#32-save-settings-before-a-change) and preserve existing audit entries. A permission entry authorizes use. An auditing entry selects activity to record. A selected event can record an attempted use even when the application reports an error later. See [files and shares](#615-ntfs-files-and-network-shares) and [removable storage](#616-device-attachment-and-removable-files) for other object types.

#### Steps

##### Registry values and keys

In **Object Access → Audit Registry**, choose both outcomes on the host that owns the key. The local test alternative follows. Create only a fresh lab key.

```powershell
auditpol.exe /set /subcategory:"Registry" /success:enable /failure:enable
auditpol.exe /get /subcategory:"Registry"
$testKey = 'HKLM:\SOFTWARE\HandbookAudit'
if (Test-Path $testKey) { throw 'Lab key already exists. Preserve it.' }
New-Item -Path $testKey -ErrorAction Stop
whoami.exe /user
```

In 64-bit regedit select **HKEY_LOCAL_MACHINE\SOFTWARE\HandbookAudit → Permissions → Advanced → Auditing → Add**. Select the operator identified above, Success, this key and subkeys, Set Value, Create Subkey and Delete. Add Change permissions and Take ownership only when testing those operations. The service must access the same Registry view. Check the actual resulting audit rule on a child. For a denied-access test choose Failure only for a right an ordinary test user already lacks. Do not give that user more rights.

```powershell
(Get-Acl -LiteralPath $testKey -Audit).Audit | Format-List *
$since = Get-Date
New-ItemProperty -LiteralPath $testKey -Name Marker -PropertyType String -Value 'LAB-ONE'
Set-ItemProperty -LiteralPath $testKey -Name Marker -Value 'LAB-TWO'
New-Item -Path "$testKey\Child" -ErrorAction Stop
Remove-Item -LiteralPath "$testKey\Child" -Confirm
Remove-ItemProperty -LiteralPath $testKey -Name Marker -Confirm
Get-WinEvent -FilterHashtable @{
    LogName='Security';Id=4656,4657,4663,4660,4670;StartTime=$since
} | Where-Object { $_.ToXml() -match 'HandbookAudit' } |
    Select-Object TimeCreated,Id,RecordId,Message
```

Security 4657 records an audited **value** operation. Examine ObjectName, ObjectValueName, OperationType, old/new data and ProcessName. The object path can begin with \REGISTRY\MACHINE. Audit key creation/deletion separately via the parent Create Subkey and child Delete rights. Look for 4656, 4663 and 4660 as applicable. A path filter can miss a 4660 lacking a path. Correlate the same host, subject, process, handle and time. Security 4670 can identify changed permissions. Verify the security descriptor and authorized change record. Sysmon 12 covers key/value creation or deletion, 13 value set, 14 rename, subject to filters.

For a GPO-managed design use **Computer Configuration → Policies → Windows Settings → Security Settings → Registry** in a test policy. Review current permissions, choose only the exact key and check Advanced → Auditing and propagation. Applying Registry security templates can also replace permissions. Verify a spare computer first. For production consider narrowly selected service configuration, remote access, log settings and application startup paths. Avoid recursively auditing HKLM. Remove the test key only after confirming it has no other values or children and save the evidence.

#### What you should see

4657 should identify the operator, value name, path and process for the selected change. An unrelated key should not match the test rule.

#### If it goes wrong

Check the exact key, the 32-bit or 64-bit view, Set Value permission in the audit entry and the operator performing the write.

#### Restore and verify

Remove the specific test entry and only the newly created lab value or key. Restore the Registry subcategory and verify pre-existing settings.

#### References

[Registry 4657](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/event-4657) · [Global audit rules](https://learn.microsoft.com/en-us/windows-server/administration/windows-commands/auditpol-resourcesacl)

### 6.15 NTFS files and network shares

**SMB** is the protocol used for Windows file sharing. Share permissions and NTFS permissions both matter. Passing a share check does not establish that an application read the file contents.

A successful share check can still be followed by denied file access. Measure both on the computer holding the file.

#### Prerequisites

Use a new test directory on FS01 and an approved client. Review [permission and audit entries](#35-file-and-registry-audit-rules). Run local audit commands individually only when needed.

Record the [starting settings](#32-save-settings-before-a-change) before any change. Use only your own isolated lab. Follow the domain policy owner for managed computers.

#### Steps

Select the local subcategories individually as needed. File System is for local access on the file server. File Share and Detailed File Share observe network access at the share. Handle Manipulation can add significant volume.

```powershell
auditpol.exe /set /subcategory:"File System" /success:enable /failure:enable
auditpol.exe /set /subcategory:"Handle Manipulation" /success:enable /failure:enable
auditpol.exe /set /subcategory:"File Share" /success:enable /failure:enable
auditpol.exe /set /subcategory:"Detailed File Share" /success:enable /failure:enable
Get-WinEvent -ListLog '*SMBServer*','*SMBClient*' -Force |
    Select-Object LogName,IsEnabled,RecordCount
```

1. Create a new C:\LabAudit on the disposable file server. Allow the test operator to modify test files only. On Properties → Security → Advanced → Auditing select that operator, Success and this folder, subfolders and files. Choose Read data, Write data, Append data and Delete. Choose Change permissions or Take ownership only for a separate approved test. A read rule can be triggered by ordinary tools and scanners.
2. Verify the file inherited the intended SACL. If testing a Global Object Access Auditing policy, examine **Advanced Audit Policy Configuration → Global Object Access Auditing → File System or Registry**. It adds a machine-wide audit rule to applicable local rules. Review `auditpol.exe /resourceSACL /type:File /view` and `auditpol.exe /resourceSACL /type:Key /view`. Restrict testing to a clean VM with the related subcategory enabled.
3. Read, append and compare hashes [file content fingerprints] in the lab. Record the time of each action. An updated hash shows a content difference. It does not establish the author.

```powershell
$path = 'C:\LabAudit\note.txt'
if (Test-Path $path) { throw 'Choose a fresh test file.' }
$since = Get-Date
New-Item -ItemType File -Path $path -ErrorAction Stop
(Get-Acl -LiteralPath $path -Audit).Audit
Get-Content -LiteralPath $path
Get-FileHash $path -Algorithm SHA256
Add-Content -LiteralPath $path -Value 'LAB-FILE-042'
Get-FileHash $path -Algorithm SHA256
Get-WinEvent -FilterHashtable @{LogName='Security';Id=4656,4658,4660,4663,4670;StartTime=$since} |
    Select-Object TimeCreated,Id,RecordId,Message
```

For the deletion exercise record the path and handle before removing only the disposable note file with confirmation. Compare 4656 request, 4663 exercised right, 4658 handle closure where enabled, 4660 deletion and 4670 permissions. A permission change and ownership change require comparing before and after security descriptors. For continuous integrity monitoring keep an independently protected baseline, schedule an authorized comparison, validate expected updates and alert on unexplained changes. Hashes alone miss permission changes.

On CL01 read an allowed test document via [the lab share](../../storage/docs/storage-complete.md). On FS01 check Security 5140 initial share access per session, 5145 per-object access checks, and NTFS outcomes separately. Share creation, modification and deletion can generate 5142–5144. A successful share check can precede an NTFS denial. Enable the selected installed SMBServer/Security or Operational channel and SMBClient/Connectivity only on the relevant side with `wevtutil.exe sl "Microsoft-Windows-SMBClient/Connectivity" /e:true` or the discovered server name. Confirm the channel was present first.

#### What you should see

Compare 5140 for the share, 5145 for the requested relative path and 4663 for a right actually used on an audited file.

#### If it goes wrong

Check the real file server after referrals, inherited entries, test user, desired right and outcome. A local file read never needs the network share.

#### Restore and verify

Remove the disposable file and temporary audit entries after preserving the comparison. Restore the selected subcategories and inspect the parent folder.

#### References

[4663](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/event-4663) · [5145](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/event-5145) · [Handle auditing](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/audit-handle-manipulation) · [Global audit rules](https://learn.microsoft.com/en-us/windows-server/administration/windows-commands/auditpol-resourcesacl)

### 6.16 Device attachment and removable files

A device can be recognised without any file being opened. **Plug and Play** identifies hardware as it appears. An audit of a later file operation answers a different question.

Connecting a device does not show that anybody copied a file. Compare device recognition with actual file access.

#### Prerequisites

Use an approved device holding only a harmless test file. Keep existing device restrictions in place.

Record the [starting settings](#32-save-settings-before-a-change) before any change. Use only your own isolated lab. Follow the domain policy owner for managed computers.

#### Steps

Under Detailed Tracking select Audit PNP Activity, Success. Under Object Access select Audit Removable Storage for both outcomes. An approved benign device test does not require broad SACL changes across all removable volumes.

```powershell
auditpol.exe /set /subcategory:"Plug and Play Events" /success:enable
auditpol.exe /set /subcategory:"Removable Storage" /success:enable /failure:enable
Get-WinEvent -FilterHashtable @{LogName='Security';Id=6416,4656,4663;StartTime=(Get-Date).AddMinutes(-10)} |
    Select-Object TimeCreated,Id,RecordId,Message
```

Confirm the installed subcategory spelling with `auditpol /list /subcategory:*`. Compare attachment 6416 with a permitted read of a test file on the device. Attachment does not prove a copy. Compare device identifier, mount point, process, access rights and actual file activity. Restrict collection of names and personal data. Restore any temporary policy, channel and test SACL after capturing results.

#### What you should see

Record the device identity from 6416 and match a separate file operation with the operator and path. An attachment alone does not prove transfer.

#### If it goes wrong

Check whether the device was newly recognized, whether file access was allowed and which subcategory names exist on the build.

#### Restore and verify

Safely eject the device and restore the selected flags. Confirm that existing device controls remain active.

#### References

[Advanced audit policy settings](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/advanced-security-audit-policy-settings) · [Microsoft device recognition](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/event-6416)

### 6.17 DNS changes, queries and debug files

A **zone** is a managed part of the name system. An administrator can change a record in a zone. A client can query the record many times without changing it. Those are different logging paths.

A zone edit, a DNS question and a packet trace answer different questions. Select just the source needed.

#### Prerequisites

Use a lab DNS server and a console-connected test client on the same isolated network. Verify the roles and scope in [the network lab](../../networking/docs/networking.md#44-create-a-forward-and-reverse-test-pair). Use a delegated DNS or DHCP administrator for service settings and a local administrator for channel changes. Store [the baseline](#32-save-settings-before-a-change) in `$out` first. For a [DHCP lease](#618-dhcp-lease-and-configuration-logging) use its own file and channels.

#### Steps

##### DNS has four separate views

| Question | Record to inspect | Starting state and cost |
|---|---|---|
| Who changed a zone or record? | DNS server Audit. For AD-integrated zones also inspect [DC 5136](#64-ad-scope-and-replication) | Server Audit normally enabled. DC evidence needs its own object rule |
| What did this server receive or return? | DNS server Analytical | Disabled by default. Potentially many records for each lookup |
| Which packets need closer inspection? | DNS debug text file | Disabled by default. Contains names, addresses and possibly full packet data |
| Which application asked? | DNS client Operational, [Sysmon 22](#38-choose-a-sysmon-test-configuration) with a matching rule on the requesting host | Separate client settings. Resolver cache and application-specific DNS can change the path |

Run on DNS01. Use the actual log names and paths printed on this build. Display names can differ. A missing server log on CL01 is expected.

```powershell
Get-WindowsFeature DNS,DHCP
Get-WinEvent -ListLog '*DNS*' -Force |
    Select-Object LogName,IsEnabled,LogType,MaximumSizeInBytes,LogFilePath
$aa = 'Microsoft-Windows-DNSServer/Audit'
$an = 'Microsoft-Windows-DNSServer/Analytical'
wevtutil.exe gl $aa
wevtutil.exe gl $an
Get-DnsServerDiagnostics | Export-Clixml "$out\dns-before.xml" -NoClobber
Get-DnsServerZone | Select-Object ZoneName,ZoneType,IsDsIntegrated,IsReverseLookupZone
```

###### 1. Record changes

In Event Viewer use **Applications and Services Logs → Microsoft → Windows → DNS-Server → Audit**. Enable if disabled and approved, or run `wevtutil.exe sl $aa /e:true`. Use DNS Manager on DNS01 to create one previously unused TXT record named `audit-probe` containing `lab-only` in a disposable forward zone. Write down the zone and time, verify the value and delete only the new record. Do not reuse an existing name.

```powershell
Get-WinEvent -FilterHashtable @{
    LogName=$aa
    Id=515,516,517,518,519,520
    StartTime=(Get-Date).AddMinutes(-15)
} | Select-Object TimeCreated,Id,MachineName,RecordId,Message
```

Look for 515 (created) and 516 (deleted). Removing a whole record set or node can yield 517 or 518. Dynamic updates use 519/520. Compare name, type, zone, TTL [cache lifetime] and values. A DHCP service can submit an update on a client's behalf. A DC audit of the backing `dnsNode` with an audit rule for `dnsRecord` can add actor information. Replication and routine scavenging [cleanup of stale records] can produce different observations.

###### 2. See a query and response

In the DNS-Server node select **View → Show Analytic and Debug Logs → Analytical → Properties**. Save existing traces before accepting a prompt about losing data. Choose a small, time-limited lab capture, set a size limit and enable logging. For the command alternative use `wevtutil.exe sl $an /e:true` only on an initially disabled lab channel. Verify with `wevtutil.exe gl $an`. No DNS service restart is required for the channel. On CL01 first check `Get-WinEvent -ListLog '*DNS*' -Force`. If needed enable the installed `Microsoft-Windows-DNS-Client/Operational` channel in Event Viewer. Compare a new request with its response.

```powershell
# On CL01, substitute the test DNS address and existing zone
$dns = '192.0.2.53'
$name = 'audit-probe.lab.example'
Resolve-DnsName -Name $name -Type TXT -DnsOnly -Server $dns
Get-WinEvent -FilterHashtable @{
    LogName='Microsoft-Windows-DNS-Client/Operational'
    StartTime=(Get-Date).AddMinutes(-3)
} -MaxEvents 30 | Select-Object TimeCreated,Id,Message
```

Run while the TXT record exists for a positive answer. For a negative answer query a fresh absent name in the same lab zone. Inspect returned status and question name. A negative DNS response can be a correctly completed exchange. Avoid assuming every absent name yields 258. On clients exposing 3008 inspect its query completion fields. Match with Sysmon 22 by name, host, process and time.

Back on DNS01 stop only the temporary capture you started. If an existing owner manages a trace, obtain their saved copy. Use Event Viewer or read a closed ETL [trace file] oldest first. Keep the provider installed on the reading host for message formatting.

```powershell
# Only when initially disabled and started for this test
wevtutil.exe sl $an /e:false
$trace = (Get-WinEvent -ListLog $an -Force).LogFilePath
$trace = [Environment]::ExpandEnvironmentVariables($trace)
Get-WinEvent -Path $trace -Oldest |
    Where-Object Message -Match 'audit-probe' |
    Select-Object TimeCreated,Id,ProviderName,Message
```

| ID | Interpretation and fields to compare |
|---|---|
| 257, 258, 259 | Successful response, failure, ignored query. Check QNAME, QTYPE, return code, destination and reason. Check the installed provider for inbound query events such as 256 before filtering |
| 260, 261, 262 | Outgoing recursive query [server looks up the answer], incoming response, timeout. Local authoritative answers can skip these |
| 263, 264 | Dynamic update received and response. Compare with Audit 519/520 |
| 265–268 | Incremental zone transfer requests and responses |
| 269–272 | Full zone transfer requests and responses. 270 is an inbound request and 271 an outbound response |
| 273–276 | Notifications and acknowledgements. Compare the peer to the approved secondary servers |

Use existing approved secondary synchronization as a control. Check request **and** response plus transfer result before reporting an unexpected transfer. Preserve the time, addresses and question alongside the transaction ID, which can repeat.

###### 3. Debug only one client

In `dnsmgmt.msc` → server Properties → **Debug Logging**, select incoming and outgoing, queries and responses, UDP and TCP, then filter to the lab client IP. Choose a writable restricted path, rollover [new file after a size limit], a short stop time and a disk limit. The preview below assumes a dedicated server and an existing restricted folder. Check `Get-Help Set-DnsServerDiagnostics -Full` locally before applying a matching configuration. Full packets can include sensitive data.

```powershell
$debugOptions = @{
    EnableLoggingToFile=$true
    FullPackets=$true
    ReceivePackets=$true
    SendPackets=$true
    Queries=$true
    Answers=$true
    TcpPackets=$true
    UdpPackets=$true
    IPFilterList=@('192.0.2.25')
    LogFilePath='D:\LabLogs\DNS\dns.log'
    MaxMBFileSize=32
    EnableLogFileRollover=$true
}
Set-DnsServerDiagnostics @debugOptions -WhatIf
```

After approval, omit `-WhatIf`, repeat one lookup and compare the matching lines. Read `Get-DnsServerDiagnostics` again. Restore the settings you changed from `Import-Clixml "$out\dns-before.xml"` in Properties, including the original filter, file options and capture state. Check disk space after rotation. Do not forward an entire debug capture as routine DNS telemetry [recorded system activity].

#### What you should see

A test lookup can appear in the Analytical path. A record change belongs to Audit. Match the name, server, type and test time.

#### If it goes wrong

Check resolver caches and the actual server used. A request answered locally may never reach your DNS server. Check whether the trace must be closed first.

#### Restore and verify

Restore prior analytical and debug settings, including address filters. Verify resolution still works and the test trace is no longer growing.

#### References

- [DNS audit, analytical event table and debug settings](https://learn.microsoft.com/en-us/windows-server/networking/dns/dns-logging-and-diagnostics)
- [Set-DnsServerDiagnostics and packet options](https://learn.microsoft.com/en-us/powershell/module/dnsserver/set-dnsserverdiagnostics)

### 6.18 DHCP lease and configuration logging

A **lease** gives a client an address for a limited time. A **scope** is the pool of addresses and settings for one network. A renewal can extend a lease without changing the address.

A lease tells you which device received an address during an interval. A user sign-in requires separate evidence.

#### Prerequisites

Use a lab DHCP server and a console-connected test client on the same isolated network. Verify the roles and scope in [the network lab](../../networking/docs/networking.md#53-create-the-first-scope-in-a-stopped-state). Use a delegated DNS or DHCP administrator for service settings and a local administrator for channel changes. Store [the baseline](#32-save-settings-before-a-change) in `$out` first. Identify a disposable client with local console access.

#### Steps

###### 1. Find each source

On DHCP01, record the current directory, size, disk thresholds and state. On both partners in a failover pair repeat this check. Query the client channels on CL01 separately.

```powershell
$oldDhcp = Get-DhcpServerAuditLog
$oldDhcp | Format-List *
$oldDhcp | Export-Clixml "$out\dhcp-before.xml" -NoClobber
Get-DhcpServerInDC
Get-DhcpServerv4Scope
Get-DhcpServerv4Failover
Get-DhcpServerv4DnsSetting
Get-WinEvent -ListLog '*DHCP*' -Force |
    Select-Object LogName,IsEnabled,RecordCount,MaximumSizeInBytes
```

`Get-DhcpServerInDC` lists servers recorded as authorized in AD. Check changes against the approved inventory. For directory-level evidence review the NetServices container under Services in the Configuration partition with a narrowly matched [AD object audit rule](#63-ad-object-changes-and-access). The inventory alone cannot say when an entry changed.

Use **DHCP Manager → server → IPv4 → Properties → General → Enable DHCP audit logging** and review the audit path under **Advanced**. For the command alternative, first create a dedicated local directory and allow the DHCP service to write and authorized collectors to read. The example budget covers the set of audit files. Keep a separate limit for collected copies.

```powershell
$settings = @{Enable=$true; Path='D:\LabLogs\DHCP'; MaxMBFileSize=100}
Set-DhcpServerAuditLog @settings -WhatIf
# Run only after confirming the folder and service access
Set-DhcpServerAuditLog @settings
Get-DhcpServerAuditLog | Format-List *
```

Check service prompts and the active file after a new transaction. Schedule any requested DHCP service restart in a maintenance window. Verify the partner is healthy before restarting a server. A new path with no writes may indicate permissions, a pending service refresh or the wrong server. Default IPv4 files are usually under `%SystemRoot%\System32\dhcp\DhcpSrvLog-*.log`. Daily names repeat weekly. Protect and collect them before reuse.

###### 2. Follow a lease through DNS

Use `ipconfig.exe /all` on a local console to find the DHCP-enabled test adapter and selected server. Record the MAC, lease times, hostname and IP. Wait for renewal or run `ipconfig.exe /renew "Ethernet"` for that disposable adapter only. Avoid releasing a remote management address. A renewal can change connectivity. On the server check the scope and newest text.

```powershell
Get-DhcpServerv4Lease -ScopeId 192.0.2.0 |
    Select-Object IPAddress,HostName,ClientId,LeaseExpiryTime,AddressState
$path = [Environment]::ExpandEnvironmentVariables((Get-DhcpServerAuditLog).Path)
$latest = Get-ChildItem -LiteralPath $path -Filter 'DhcpSrvLog-*.log' |
    Sort-Object LastWriteTime -Descending | Select-Object -First 1
Get-Content -LiteralPath $latest.FullName -TotalCount 40
Get-Content -LiteralPath $latest.FullName -Tail 12
```

Use the actual header as the record dictionary. Typical IPv4 **text codes** include 10 new assignment, 11 renewal, 12 release and 30/31/32 DNS update request, failure and success. They are separate from Windows Event IDs. DNS updates depend on scope and client settings. A renewal need not trigger a change. Match the address, client identifier, host and lease interval to the DNS update and to later logons. Store source timezone and server name. One IP can identify different clients at different times.

###### 3. Service health and configuration

In **Applications and Services Logs → Microsoft → Windows** locate DHCP Server Admin and Operational, plus DHCP Client logs on CL01. Use the exact returned internal names, including separators. For a disabled approved operational log, use `wevtutil.exe sl "<returned name>" /e:true` and verify with `gl`. Check the role-specific logs and System for authorization errors, scope changes, database faults or partner state changes.

```powershell
$logs = Get-WinEvent -ListLog '*DHCP*' -Force |
    Where-Object { $_.IsEnabled -and $_.LogName -match '(Admin|Operational)$' }
foreach ($log in $logs) {
    Get-WinEvent -FilterHashtable @{LogName=$log.LogName; StartTime=(Get-Date).AddHours(-2)} -MaxEvents 20 |
        Select-Object MachineName,LogName,Id,TimeCreated,Message
}
```

Check 20252/20253 messages for failover state context where present. Read both partner names, old and new states and time. Confirm with `Get-DhcpServerv4Failover`. Use scheduled transitions or historical evidence. Never take down a partner for a log test. On an unused test scope record the old description, edit that description once, inspect the Operational change and restore it.

###### 4. Collect and restore

Use a [file input](#53-read-events-and-files-with-bindplane) for daily text. Identify headers separately, retain empty columns and use a CSV-aware parser. Verify new lines, file rotation, resumed reads and a reused weekday filename. Use a Windows event input for Admin and Operational. On completion compare the saved values with the active settings, restore only lab changes via DHCP Manager or `Set-DhcpServerAuditLog -Enable $oldDhcp.Enable -Path $oldDhcp.Path -MaxMBFileSize $oldDhcp.MaxMBFileSize` after checking the saved properties. Confirm new writes at the original location and undo temporary client channel changes.

#### What you should see

Compare a lease or renewal row with the client address, client identifier, assigned IP, timestamp and server. Check the file header for field order.

#### If it goes wrong

Inspect both failover partners, the real audit folder and disk thresholds. Verify dates and local time. A client can reuse a valid lease without contacting the server.

#### Restore and verify

Restore the saved audit options and trial file input only. Verify an ordinary renewal without forcing an outage.

#### References

- [DHCP audit log configuration and size](https://learn.microsoft.com/en-us/powershell/module/dhcpserver/set-dhcpserverauditlog)
- [DHCP failover events](https://learn.microsoft.com/en-us/windows-server/networking/technologies/dhcp/dhcp-failover-events)
- [DHCP server events](https://learn.microsoft.com/en-us/windows-server/networking/technologies/dhcp/dhcp-server-events)

### 6.19 Service installation and state

Service installation, a start and a configuration change have different evidence. Use existing history first.

#### Prerequisites

Use an approved lab member. Open [the service identity exercise](../../services/docs/services-complete.md). Record the correct service name. Do not install a service just to produce a record.

Record the [starting settings](#32-save-settings-before-a-change) before any change. Use only your own isolated lab. Follow the domain policy owner for managed computers.

#### Steps

1. Check **Advanced Audit Policy → System → Audit Security System Extension → Success** on the machine hosting the service. The local equivalent is `auditpol.exe /set /subcategory:"Security System Extension" /success:enable`. Apply only on a locally controlled lab member.
2. Compare a recent approved installation or use the existing application deployment schedule. The System channel is separate.
3. Inspect one window on the target.

```powershell
$since = (Get-Date).AddDays(-1)
auditpol.exe /get /subcategory:"Security System Extension"
Get-WinEvent -FilterHashtable @{LogName='System';ProviderName='Service Control Manager';Id=7045,7040,7036;StartTime=$since} -MaxEvents 30 |
    Select-Object TimeCreated,Id,RecordId,Message
Get-WinEvent -FilterHashtable @{LogName='Security';Id=4697;StartTime=$since} -MaxEvents 10 |
    Select-Object TimeCreated,Id,RecordId,Message
```

#### What you should see

Compare 4697 subject with 7045 service name, image and service account. A 7040 describes startup type and a 7036 can describe a state change. The service account alone cannot identify the installer.

#### If it goes wrong

No recent installation can mean no 7045 or 4697. Check the change window, System provider, audit activation time and oldest available record.

#### Restore and verify

Restore only the trial audit choice. No service changes are required. Keep the deployment record and matching times.

#### References

[4697](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/event-4697) · [Test the limits of a 7045 match](../../detections/docs/detections-complete.md)

### 6.19.1 Windows Installer (MSI) auditing

**Question:** Did an application install or uninstall via Windows Installer?

**Machine:** The endpoint where the application was installed or uninstalled.

**Turn on:** No separate audit policy needed — Windows Installer events are written to the Application log by the MsiInstaller provider.

**Test:** Perform a permitted MSI installation or uninstallation on the lab machine.

**Find:**

```powershell
# Search for Windows Installer events in the Application log
Get-WinEvent -FilterHashtable @{
    LogName = 'Application'
    ProviderName = 'MsiInstaller'
} | Select-Object TimeCreated, Id, RecordId, MachineName, Message
```

**Proves:** Windows Installer recorded an installation, modification, or removal of an application.

**Does not prove:** Application behavior after installation, or that the application was launched successfully.

**Undo:** Uninstall the test application using its supported uninstall procedure; preserve logs and check for sensitive content before sharing.

**Reference:** [Windows Installer event logging](https://learn.microsoft.com/en-us/windows/desktop/Msi/event-logging) · [Windows Installer logging policy](https://learn.microsoft.com/en-us/windows/win32/msi/logging)

### 6.20 Scheduled task changes and execution

Registration records a task definition. An action can still fail when the task actually runs.

#### Prerequisites

Use a member with the [scheduled report exercise](../../scheduled-tasks/docs/scheduled-tasks-complete.md) and Task Scheduler access.

Record the [starting settings](#32-save-settings-before-a-change) before any change. Use only your own isolated lab. Follow the domain policy owner for managed computers.

#### Steps

1. For task definition changes select **Object Access → Audit Other Object Access Events**. Use Success and preserve required failures.
2. For runtime history inspect Task Scheduler → Enable All Tasks History and the Operational channel. This affects other tasks on the host too. Record its previous state first.
3. Run these local alternatives individually only on an unmanaged lab host.

```powershell
$name = 'Microsoft-Windows-TaskScheduler/Operational'
wevtutil.exe gl $name
auditpol.exe /get /subcategory:"Other Object Access Events"
$since = Get-Date
# Only for an approved local change
auditpol.exe /set /subcategory:"Other Object Access Events" /success:enable /failure:enable
wevtutil.exe sl $name /e:true
```

4. Register or update the harmless lab report using the linked exercise. Run it once. Compare the task path, instance identifier and output time.

```powershell
Get-WinEvent -FilterHashtable @{LogName='Security';Id=4698,4699,4700,4701,4702;StartTime=$since} |
    Select-Object TimeCreated,Id,RecordId,Message
Get-WinEvent -FilterHashtable @{LogName=$name;Id=100,102,200,201;StartTime=$since} |
    Select-Object TimeCreated,Id,RecordId,Message
```

#### What you should see

4698 means creation, 4699 deletion, 4700 enable, 4701 disable and 4702 update. For a run compare 100 and 102 with 200 and 201 where available. Confirm a fresh output file.

#### If it goes wrong

An existing task can run without a new registration. If the action failed, check principal, working directory, executable path and result code.

#### Restore and verify

Use the task lab cleanup for the specific test task. Restore prior history state and flags. Confirm normal tasks remain scheduled.

#### References

[4698](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/event-4698) · [Task exercise](../../scheduled-tasks/docs/scheduled-tasks-complete.md)

### 6.21 Lock, unlock and clock changes

**Question:** Did someone lock or unlock the workstation, or did the system clock change?

**Machine:** The endpoint where the session exists (CL01 in the lab).

**Turn on:** `Logon/Logoff → Audit Other Logon/Logoff Events` (Success). This covers both 4800 (lock) and 4801 (unlock). Clock changes (4616) are recorded independently — no separate switch needed.

```powershell
auditpol.exe /set /subcategory:"Other Logon/Logoff Events" /success:enable
```

**Test:** Lock the workstation from the console, then unlock it once.

**Find:**

```powershell
$since = Get-Date
# Lock and unlock once, then run:
Get-WinEvent -FilterHashtable @{LogName='Security';Id=4800,4801;StartTime=$since} -Oldest |
    Select-Object TimeCreated,Id,Message
```

| Event | What it proves | What it does NOT prove |
|-------|---------------|------------------------|
| 4800 | Workstation was locked | That the account is locked out |
| 4801 | Workstation was unlocked | Who was physically present |
| 4616 | System clock changed | Who changed it (check SubjectUserSid) |

**Proves:** A lock/unlock action happened on this endpoint at this time. Match by session ID and boot period.

**Does not prove:** An account lockout (4740 is different — that's on the domain controller). A remote disconnect (4779 is different).

**Undo:** Return `Other Logon/Logoff Events` to its previous setting. Do not change a domain controller's clock to create a test record.

**Reference:** [Event 4800](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/event-4800) · [Event 4801](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/event-4801) · [Event 4616](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/event-4616)

#### Prerequisites

Use CL01 with local console access and a known working sign-in. Inspect only historical clock changes.

Record the [starting settings](#32-save-settings-before-a-change) before any change. Use only your own isolated lab. Follow the domain policy owner for managed computers.

#### Steps

1. **Check current setting:**

```powershell
auditpol.exe /get /subcategory:"Other Logon/Logoff Events"
```

2. **Enable (lab only, unmanaged endpoint):**

```powershell
auditpol.exe /set /subcategory:"Other Logon/Logoff Events" /success:enable
```

3. **Lock and unlock once** from the console. Verify you can sign in again.

4. **Read the results:**

```powershell
$since = Get-Date
# Lock and unlock once before continuing
Get-WinEvent -FilterHashtable @{LogName='Security';Id=4800,4801;StartTime=$since} -Oldest |
    Select-Object Id,TimeCreated,RecordId,MachineName,Message
```

5. **Check clock changes separately** (4616 needs no policy change):

```powershell
Get-WinEvent -FilterHashtable @{LogName='Security';Id=4616} -MaxEvents 5 |
    Select-Object TimeCreated,Id,Message
```

Compare PreviousTime, NewTime, SubjectUserSid and ProcessName with Windows Time activity. Keep both timestamps. A correction can reorder events or produce apparent negative delivery delay. Compare `w32tm.exe /query /status` and the host clock.

#### What you should see

4800 = lock, 4801 = unlock, both with the same session ID. A clock change has its own 4616. An account lockout uses 4740 on the domain controller — that is a different event.

#### If it goes wrong

Check `Other Logon/Logoff Events` and local time. A remote disconnect can produce 4779 instead of 4800/4801.

#### Restore and verify

Restore the previous trial flags and verify the computer clock still uses its approved source.

#### References

- [System time event 4616](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/event-4616)
- [Lock event 4800](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/event-4800)
- [Other Logon and Logoff events](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/audit-other-logonlogoff-events)

### 6.22 IIS access logs and request tracing

A **site** handles requests to particular addresses or names. An HTTP status is the response code sent for a web request. A successful response does not by itself prove that a business transaction completed.

A web request can fail without generating a useful Security event. Compare the site access file and a targeted failure trace.

#### Prerequisites

Use WEB01 with a permitted test site, IIS Manager and local web administration rights.

Record the [starting settings](#32-save-settings-before-a-change) before any change. Use only your own isolated lab. Follow the domain policy owner for managed computers.

#### Steps

W3C [a standard web log format] provides one line per logged request. Failed Request Tracing (FREB) records detailed processing stages for requests matching a rule. Both can contain personal information. Use a harmless lab URL with no tokens in its query or headers.

1. On WEB01 inspect `Get-WindowsFeature Web-Http-Logging,Web-Http-Tracing`. If absent, use Server Manager → Web Server (IIS) → Health and Diagnostics → **HTTP Logging** and **Tracing** on the practice server. Honor pending restart notices. With IIS administration rights export or record existing site options.
2. In IIS Manager select the practice site → **Logging** → enable if needed, format **W3C**, **Select Fields**. Include date, time, site, server address, client IP, username when authenticated, method, URI stem, server port, status, substatus, Win32 status, time taken and user agent. Leave sensitive query strings, cookies and authorization headers out. Set daily rollover and protect the directory. Click Apply.
3. If the site is behind a trusted proxy, add a custom W3C request header field for the approved forwarded address only after the proxy team confirms it overwrites incoming values. Preserve the immediate peer as well. A user-supplied header alone cannot identify the client.
4. Under the site Actions pane → **Failed Request Tracing** enable tracing with a private directory and small file count. In **Failed Request Tracing Rules** add the test path, status 404 and the WWW Server provider. Limit the time window. Request an existing page once and a deliberately absent lab URL once. No need to restart the site to test ordinary logging settings.

```powershell
Import-Module WebAdministration
Get-Website | Select-Object Name,Id,State,PhysicalPath
Get-WebConfigurationProperty -PSPath 'MACHINE/WEBROOT/APPHOST' -Filter 'system.applicationHost/sites/site' -Name logFile
Get-ChildItem "$env:SystemDrive\inetpub\logs\LogFiles\W3SVC*\*.log" |
    Sort-Object LastWriteTime -Descending | Select-Object -First 3 FullName,LastWriteTime
```

Follow the actual configured folder and site ID. Read the `#Fields` line before parsing. Compare the 200 and 404 by site, time (W3C typically UTC), URI and client. Allow for buffering. Inspect the corresponding trace XML under the configured FailedReqLogFiles location for the module that set the response. A proxy-generated 404 may never reach IIS. Stream W3C with a file reader. Preserve individual traces as restricted investigation material. Remove the temporary rule and return tracing to its prior state.

#### What you should see

A successful request and a missing test path should produce the corresponding status, site, URI and time when selected. The narrow failure rule should capture only the matching request.

#### If it goes wrong

If a record is absent, check the site ID, log flush delay, selected fields, proxy and real log folder. A reverse proxy may have answered without contacting IIS.

#### Restore and verify

Stop the test failure rule. Restore earlier fields and site logging choices. Confirm normal requests still reach the intended file.

#### References

- [IIS logging](https://learn.microsoft.com/en-us/iis/manage/provisioning-and-managing-iis/configure-logging-in-iis) and [failed request tracing](https://learn.microsoft.com/en-us/troubleshoot/developer/webapps/iis/health-diagnostic-performance/troubleshoot-failed-requests-using-tracing-in-iis-85)

### 6.23 Defender Antivirus activity

**Question:** Did Defender Antivirus scan, detect, or act on a threat?

**Machine:** The endpoint running Defender Antivirus.

**Turn on:** No audit policy needed — `Microsoft-Windows-Windows Defender/Operational` is read-only inspection.

**Test:** Run a permitted quick scan with `Start-MpScan -ScanType QuickScan`. Compare start and end times.

**Find:**

```powershell
Get-MpComputerStatus | Select-Object AMRunningMode,AntivirusEnabled,RealTimeProtectionEnabled,AntivirusSignatureLastUpdated
$channel = 'Microsoft-Windows-Windows Defender/Operational'
Get-WinEvent -ListLog $channel
Get-WinEvent -FilterHashtable @{LogName=$channel;Id=1000,1001,1116,1117,5007;StartTime=(Get-Date).AddDays(-7)} -MaxEvents 30 |
    Select-Object TimeCreated,Id,RecordId,Message
```

| Event | What it proves | What it does NOT prove |
|-------|---------------|------------------------|
| 1000 | Scan started | That threats were found |
| 1001 | Scan completed | That protection is healthy |
| 1116 | A detection occurred | That the threat was removed |
| 1117 | An action was taken | The scan result |
| 5007 | Configuration changed | That the change was malicious |

**Proves:** Defender recorded a scan, detection, action, or configuration change at this time.

**Does not prove:** The system is clean (a healthy machine need not have detections), or that Defender for Endpoint cloud records agree ([separate cloud records](../../collection/docs/collection-complete.md)).

**Undo:** The inspection is read-only. Preserve protection settings. Store only necessary results in a private report.

**Reference:** [Defender Antivirus events](https://learn.microsoft.com/en-us/defender-endpoint/troubleshoot-microsoft-defender-antivirus) · [AppLocker logs](https://learn.microsoft.com/en-us/windows/security/application-security/application-control/app-control-for-business/applocker/using-event-viewer-with-applocker) · [App Control event IDs](https://learn.microsoft.com/en-us/windows/security/application-security/application-control/windows-defender-application-control/operations/event-id-explanations)

#### Prerequisites

Use an endpoint running Microsoft Defender Antivirus. Identify centrally managed settings before inspecting status.

Start with read access. Keep the service settings and any exports private. Only run optional changes in an isolated practice environment.

#### Steps

1. **Inspect Defender status:**

```powershell
Get-MpComputerStatus | Select-Object AMRunningMode,AntivirusEnabled,RealTimeProtectionEnabled,AntivirusSignatureLastUpdated
```

2. **Check the Operational channel exists:**

```powershell
$channel = 'Microsoft-Windows-Windows Defender/Operational'
Get-WinEvent -ListLog $channel
```

3. **Read recent Defender events:**

```powershell
Get-WinEvent -FilterHashtable @{LogName=$channel;Id=1000,1001,1116,1117,5007;StartTime=(Get-Date).AddDays(-7)} -MaxEvents 30 |
    Select-Object TimeCreated,Id,RecordId,Message
```

4. **Compare start and end times** for a scheduled quick scan. A healthy machine need not have threat detections.

#### What you should see

1000 and 1001 can describe scan start and finish. Review 1116 detection, 1117 action and 5007 settings changes independently.

#### If it goes wrong

Check product mode, channel status and the previous scan window. A missing local event is different from a delayed cloud report.

#### Restore and verify

The inspection is read-only. Preserve protection settings. Store only necessary results in a private report.

#### References

- [Defender Antivirus events](https://learn.microsoft.com/en-us/defender-endpoint/troubleshoot-microsoft-defender-antivirus)
- [AppLocker logs](https://learn.microsoft.com/en-us/windows/security/application-security/application-control/app-control-for-business/applocker/using-event-viewer-with-applocker)
- [App Control event IDs](https://learn.microsoft.com/en-us/windows/security/application-security/application-control/windows-defender-application-control/operations/event-id-explanations)

### 6.23.1 Defender Antivirus advanced features

Microsoft Defender Antivirus includes additional protection features beyond basic antivirus scanning:

| Feature | Event ID | What it proves | What it does NOT prove |
|---------|----------|----------------|------------------------|
| AppLocker | 8003 / 8006 | Audit mode: would have blocked | That enforcement actually blocked |
| AppLocker | 8004 / 8007 | Enforcement mode: blocked | Audit mode coverage |
| WDAC | 3076 | Audit mode: would have blocked | That the file was actually blocked |
| WDAC | 3077 | Enforcement mode: blocked | Audit mode coverage |

### 6.24 AppLocker and App Control decisions

**Question:** Did AppLocker or Windows Defender Application Control (WDAC) allow or block a program?

**Machine:** The endpoint running the application-control policy.

**Turn on:** AppLocker in **Audit only** mode, or WDAC in **Audit Mode** (option 3) — confirm the active mode before treating a warning as a blocked program.

**Test:** Compare an allowed binary and a harmless lab file outside the allow list on an isolated machine.

**Find:**

```powershell
Get-Service AppIDSvc,WinDefend -ErrorAction Continue
Get-AppLockerPolicy -Effective -Xml | Out-File "$out\effective-applocker.xml" -NoClobber
Get-CimInstance -Namespace root\Microsoft\Windows\DeviceGuard -ClassName Win32_DeviceGuard |
    Select-Object CodeIntegrityPolicyEnforcementStatus,UsermodeCodeIntegrityPolicyEnforcementStatus
Get-WinEvent -FilterHashtable @{
    LogName='Microsoft-Windows-CodeIntegrity/Operational'
    Id=3076,3077,3089,3099
    StartTime=(Get-Date).AddDays(-1)
} -MaxEvents 30
```

| Tool | Event | What it proves | What it does NOT prove |
|------|-------|---------------|------------------------|
| AppLocker | 8003 / 8006 | Audit mode: would have blocked | That enforcement actually blocked |
| AppLocker | 8004 / 8007 | Enforcement mode: blocked | Audit mode coverage |
| WDAC | 3076 | Audit mode: would have blocked | That the file was actually blocked |
| WDAC | 3077 | Enforcement mode: blocked | Audit mode coverage |

**Proves:** The policy evaluated the file and recorded the decision at this time.

**Does not prove:** A program was blocked just because a rule exists (audit-only mode allows everything), or that multiple policies didn't also apply.

**Undo:** Return the pilot policy through the same management tool. Verify the original enforcement state. Preserve the policy export under restricted access.

**Reference:** [AppLocker logs](https://learn.microsoft.com/en-us/windows/security/application-security/application-control/app-control-for-business/applocker/using-event-viewer-with-applocker) · [App Control event IDs](https://learn.microsoft.com/en-us/windows/security/application-security/application-control/windows-defender-application-control/operations/event-id-explanations)

#### Prerequisites

Use an application-control lab host with existing approved policies. Do not replace production enforcement.

Prepare the private `$out` folder and [save the original settings](#32-save-settings-before-a-change) in the same session. Use an isolated test environment.

#### Steps

1. **Check services and effective policy:**

```powershell
Get-Service AppIDSvc,WinDefend -ErrorAction Continue
Get-AppLockerPolicy -Effective -Xml | Out-File "$out\effective-applocker.xml" -NoClobber
Get-CimInstance -Namespace root\Microsoft\Windows\DeviceGuard -ClassName Win32_DeviceGuard |
    Select-Object CodeIntegrityPolicyEnforcementStatus,UsermodeCodeIntegrityPolicyEnforcementStatus
```

2. **Read Code Integrity events:**

```powershell
Get-WinEvent -FilterHashtable @{
    LogName='Microsoft-Windows-CodeIntegrity/Operational'
    Id=3076,3077,3089,3099
    StartTime=(Get-Date).AddDays(-1)
} -MaxEvents 30
```

3. **Compare an allowed binary and a harmless lab file outside the allow list.** Check AppLocker/EXE and DLL 8003 or MSI and Script 8006 for would-be blocks. 8004/8007 indicate enforced decisions.

4. **Confirm policy application** and any required reboot with the management tool. Keep existing enforcement intact. Avoid changing antivirus protection or enforcing untested rules to manufacture an event.

#### What you should see

For a permitted test, compare the policy, file, user and signing data. Code Integrity 3076 indicates an audit decision and 3077 an enforced block.

#### If it goes wrong

Verify the actual policy version, event family and file type. Confirm whether the host received policy and any required restart occurred.

#### Restore and verify

Return the pilot policy through the same management tool. Verify the original enforcement state. Preserve the policy export under restricted access.

#### References

- [AppLocker logs](https://learn.microsoft.com/en-us/windows/security/application-security/application-control/app-control-for-business/applocker/using-event-viewer-with-applocker)
- [App Control event IDs](https://learn.microsoft.com/en-us/windows/security/application-security/application-control/windows-defender-application-control/operations/event-id-explanations)

### 6.25 BitLocker protection history

**Question:** Is the volume encrypted and actively protected?

**Machine:** The endpoint with BitLocker enabled.

**Turn on:** No audit policy needed. Inspect `Get-BitLockerVolume` and BitLocker-API channels (read-only).

**Test:** Compare an existing maintenance event with the approved maintenance record.

**Find:**

```powershell
Get-BitLockerVolume | Select-Object MountPoint,VolumeStatus,ProtectionStatus,EncryptionPercentage
$logs = Get-WinEvent -ListLog '*BitLocker*' -Force
$logs | Select-Object LogName,IsEnabled,RecordCount
foreach ($log in $logs | Where-Object { $_.IsEnabled -and $_.RecordCount -gt 0 }) {
    Get-WinEvent -LogName $log.LogName -MaxEvents 3 |
        Select-Object TimeCreated,ProviderName,LogName,Id,RecordId
}
```

| Concept | Meaning |
|---------|---------|
| VolumeStatus | Encryption state of the volume |
| ProtectionStatus | Whether safeguards currently protect access |

**Proves:** The volume's encryption and protection state at the time of the check.

**Does not prove:** Who accessed the data, or that recovery keys are safe. Keep recovery keys out of screenshots and exports.

**Undo:** No setting changes required. Retain only minimal state and timestamps. Escalate unexplained protection changes to the device owner.

**Reference:** [BitLocker troubleshooting](https://learn.microsoft.com/en-us/troubleshoot/windows-client/windows-security/bitlocker-issues-troubleshooting) · [Windows LAPS events](https://learn.microsoft.com/en-us/windows-server/identity/laps/laps-management-event-log)

#### Prerequisites

Use an authorized host with BitLocker tools. Keep recovery keys out of screenshots and exports.

Start with read access. Keep the service settings and any exports private. Only run optional changes in an isolated practice environment.

#### Steps

1. **Inspect BitLocker volumes:**

```powershell
Get-BitLockerVolume | Select-Object MountPoint,VolumeStatus,ProtectionStatus,EncryptionPercentage
```

2. **List installed BitLocker channels:**

```powershell
$logs = Get-WinEvent -ListLog '*BitLocker*' -Force
$logs | Select-Object LogName,IsEnabled,RecordCount
```

3. **Read recent events from enabled channels:**

```powershell
foreach ($log in $logs | Where-Object { $_.IsEnabled -and $_.RecordCount -gt 0 }) {
    Get-WinEvent -LogName $log.LogName -MaxEvents 3 |
        Select-Object TimeCreated,ProviderName,LogName,Id,RecordId
}
```

4. **Compare with maintenance records.** Match volume, boot time and message to an authorized maintenance record. Avoid forcing a recovery or suspending protection.

#### What you should see

Record VolumeStatus and ProtectionStatus together. A fully encrypted volume can have protection suspended during maintenance.

#### If it goes wrong

Check the role or feature, current volume, command rights and exact channel on that build. A disk on another VM has its own event history.

#### Restore and verify

No setting changes required. Retain only the minimal state and timestamps. Escalate an unexplained protection change to the device owner.

#### References

- [BitLocker troubleshooting](https://learn.microsoft.com/en-us/troubleshoot/windows-client/windows-security/bitlocker-issues-troubleshooting)
- [Windows LAPS events](https://learn.microsoft.com/en-us/windows-server/identity/laps/laps-management-event-log)

### 6.26 Windows LAPS backup and read audits

**Windows LAPS** manages a local administrator password. A processing cycle, a password update and a later retrieval are different operations. The password itself has no place in the evidence.

A local administrator password backup and a directory read are separate actions. Check both without displaying any password.

#### Prerequisites

Use a supported managed endpoint and a test OU containing only lab machines. For AD use delegated rights and the installed LAPS and ActiveDirectory modules.

Record the [starting settings](#32-save-settings-before-a-change) before any change. Use only your own isolated lab. Follow the domain policy owner for managed computers.

#### Steps

Windows LAPS [Local Administrator Password Solution] manages a local account password. Use an updated Windows build with Windows LAPS installed. Separate successful password **backup** on the endpoint from audited **read access** to AD.

1. On the endpoint check **Computer Configuration → Administrative Templates → System → LAPS → Configure password backup directory** and the actual managed policy. A directory backup requires the correct platform setup and permissions. Avoid changing the destination for testing.
2. Open **Microsoft-Windows-LAPS/Operational**. Run `Invoke-LapsPolicyProcessing` on an approved lab endpoint. Check 10003 processing start, 10004 success or 10005 failure. A successful cycle can leave the password unchanged. On a real update, 10018 reports AD backup and 10029 reports Entra ID backup.
3. For AD only, check [Directory Service Access and object scope](#63-ad-object-changes-and-access) on the DC. Record the previous OU audit entries. Preview the following with delegated directory audit rights. Select only the lab OU and the group whose access is in scope.

```powershell
$ou = 'OU=Workstations,OU=Lab,DC=lab,DC=example'
(Get-Acl -Path "AD:\$ou" -Audit).Audit | Format-List *
Set-LapsADAuditing -Identity $ou -AuditedPrincipals 'LAB\LabLapsReaders' -AuditType Success -WhatIf
```

After review, remove `-WhatIf` once. Confirm the relevant inherited entries on the lab computer object. Review 4662 during an already authorized password retrieval, checking actor, property or control right, scope and object. Avoid storing any secret in transcripts or exporting a password. A directory access check does not prove that a secret was decrypted or used for logon. Remove only lab audit entries after comparison. For cloud retrieval inspect the tenant audit trail separately.

#### What you should see

Distinguish cycle success from a new password backup. A qualifying audited AD read can separately produce 4662.

#### If it goes wrong

Check the selected backup directory and actual computer location. An Entra ID backup does not imply an AD DS read event.

#### Restore and verify

Remove only the audit entry introduced for the lab. Confirm inheritance and original directory policy. Keep credentials and raw sensitive attributes out of the results.

#### References

- [BitLocker troubleshooting](https://learn.microsoft.com/en-us/troubleshoot/windows-client/windows-security/bitlocker-issues-troubleshooting), [Windows LAPS events](https://learn.microsoft.com/en-us/windows-server/identity/laps/laps-management-event-log), [Set-LapsADAuditing](https://learn.microsoft.com/en-us/powershell/module/laps/set-lapsadauditing)

### 6.27 Print jobs and queues

**Question:** Did a print job complete on the server?

**Machine:** The print server that owns the queue (FS01 in the lab).

**Turn on:** `PrintService/Operational` channel on the print server.

**Test:** Send a one-page test document to a permitted queue.

**Find:**

```powershell
$logs = Get-WinEvent -ListLog '*PrintService*' -Force
$logs | Select-Object LogName,IsEnabled,RecordCount
foreach ($log in $logs | Where-Object { $_.IsEnabled -and $_.LogName -like '*/Operational' }) {
    Get-WinEvent -FilterHashtable @{LogName=$log.LogName;StartTime=(Get-Date).AddDays(-1)} -MaxEvents 15 |
        Select-Object TimeCreated,Id,ProviderName,RecordId,Message
}
```

| Event | What it proves | What it does NOT prove |
|-------|---------------|------------------------|
| 307 | Print job completed on the server | That someone collected the paper |
| — | The spooler service is running | That the job reached the printer tray |

**Proves:** Windows recorded a completed print job on this server at this time. Match queue, owner, time and size.

**Does not prove:** Paper reached the tray. A local PDF printer can bypass the server entirely. Treat document names and usernames as sensitive.

**Undo:** Return any temporarily enabled channel to its recorded state. Remove only disposable test output; keep the original job history.

**Reference:** [Printing events](https://learn.microsoft.com/en-us/answers/questions/4249740/how-to-get-print-start-and-end-time) (community example, Microsoft Answers)

---

#### How printing works: the full process flow

When Priya clicks **Print** in Word, here is what happens step by step on her computer and on the print server:

##### 1. Priya clicks Print (client computer)

Priya's application (Word) does not talk directly to the printer. Instead, it calls the Windows **print spooler** service (`spoolsv.exe`) on her computer. The application says: "Here is a document, print it to queue `\\FS01\Reports`."

##### 2. The client spooler creates a print job

The client spooler:
- Assigns a **job number** (unique within that queue)
- Records who submitted it (Priya's account), the document name, and the time
- Renders the document into a printer-ready format (XPS, EMF, or RAW)
- Sends the job over the network to the print server's spooler

##### 3. The server spooler receives the job (FS01)

FS01's print spooler (`spoolsv.exe`) receives the job and does two things:

**a. Saves the job to disk (the spool folder)**
Windows stores print jobs in:
```
%SystemRoot%\System32\spool\PRINTERS\
```
Two files are created per job:
- **`.SPL`** — the actual print data (the rendered document)
- **`.SHD`** — the job header (job number, owner, document name, print settings, priority)

##### 4. Why the queue exists (this is the key part)

A printer is slow. It can only print one page at a time, and it may take minutes to finish a large document. If every print job went straight to the printer:
- Priya's 50-page report would block everyone else
- If the printer is offline, the job would be lost
- Users would have to wait at their desks until printing finishes

**The queue solves this.** It holds jobs on disk until the printer is ready. Multiple jobs can wait in line. The printer pulls them one at a time. This is called **spooling** (Simultaneous Peripheral Operations On-Line).

##### 5. The server spooler sends the job to the printer

When the printer is idle, the server spooler:
- Reads the `.SPL` file from the spool folder
- Sends it to the printer over the network (using the printer's TCP/IP port, usually 9100)
- Watches for the printer's "ready" and "job complete" signals

##### 6. Event 307 is generated

When the server spooler confirms the job finished printing, it writes **Event ID 307** to `PrintService/Operational`. This record includes:
- Job number
- Queue name
- Owner (who submitted it)
- Document size
- Time completed

**But 307 means the server finished sending data — not that paper came out of the tray.** The printer may still be warming up, or the paper may be in the output tray waiting for someone to collect it.

##### 7. Cleanup

After the job prints successfully, the spooler deletes the `.SPL` and `.SHD` files from the spool folder. If printing fails, the files may remain so the job can be reprinted.

---

#### Prerequisites

Use a dedicated test queue. Job titles and usernames can be sensitive.

Record the [starting settings](#32-save-settings-before-a-change) before any change. Use only your own isolated lab. Follow the domain policy owner for managed computers.

#### Steps

1. **Inspect the installed channel first.** If it needs enabling, follow [the channel procedure](#61-choose-a-service-and-check-its-channels). Use your own exact channel name.

2. **Enable PrintService/Operational** on the print server if disabled.

3. **Send a one-page test document** to a permitted queue on the selected print server.

4. **Read the results:**

```powershell
$logs = Get-WinEvent -ListLog '*PrintService*' -Force
$logs | Select-Object LogName,IsEnabled,RecordCount
foreach ($log in $logs | Where-Object { $_.IsEnabled -and $_.LogName -like '*/Operational' }) {
    Get-WinEvent -FilterHashtable @{LogName=$log.LogName;StartTime=(Get-Date).AddDays(-1)} -MaxEvents 15 |
        Select-Object TimeCreated,Id,ProviderName,RecordId,Message
}
```

#### What you should see

Look for a record near the agreed time — event 307 for a completed print job on applicable builds. Match the server, queue, job and submitting user. Review PrintService/Admin for faults.

#### If it goes wrong

Check which server owns the queue and whether printing occurred directly on the client (bypassing the server). Check the spool folder `%SystemRoot%\System32\spool\PRINTERS\` for stuck `.SPL`/`.SHD` files.

#### Restore and verify

Return any temporarily enabled channel to its recorded state. Remove only disposable test output and keep the original job history.

#### References

- [Printing events](https://learn.microsoft.com/en-us/answers/questions/4249740/how-to-get-print-start-and-end-time) (community example, Microsoft Answers)
- [Print spooler](https://learn.microsoft.com/en-us/windows/win32/printdocs/print-spooler)

### 6.28 Background transfer jobs

**BITS** [Background Intelligent Transfer Service] moves data in jobs that may pause and resume. Use the job identifier to distinguish a retry from a new transfer.

Match job ID, owner and state transitions. A queued transfer may not have finished.

#### Prerequisites

Use an approved internal HTTPS file and a private test folder.

Prepare the private `$out` folder and [save the original settings](#32-save-settings-before-a-change) in the same session. Use an isolated test environment.

#### Steps

Inspect the installed channel first. Follow [the channel procedure](#61-choose-a-service-and-check-its-channels) if it needs enabling. Use your own exact channel name.

| Source | Configure and generate | Look for |
|---|---|---|
| BITS [Background Intelligent Transfer Service] | Enable installed Bits-Client/Operational. On a lab client use `Start-BitsTransfer -Source 'https://web01.lab.example/health.txt' -Destination "$out\health.txt" -DisplayName 'HandbookTest'` with an existing trusted internal file | Compare job ID, owner, remote and local names, completion and error messages. `Get-BitsTransfer` shows current jobs for the user. A finished job can disappear. A browser download may use a different service |

```powershell
$logs = Get-WinEvent -ListLog '*Bits-Client*' -Force
$logs | Select-Object LogName,IsEnabled,RecordCount
foreach ($log in $logs | Where-Object { $_.IsEnabled -and $_.LogName -like '*/Operational' }) {
    Get-WinEvent -FilterHashtable @{LogName=$log.LogName;StartTime=(Get-Date).AddDays(-1)} -MaxEvents 15 |
        Select-Object TimeCreated,Id,ProviderName,RecordId,Message
}
```

#### What you should see

Look for a record near the agreed time. Match job ID, owner and state transitions. A queued transfer may not have finished.

#### If it goes wrong

Check network policy, source availability and job owner before assuming a lost event.

#### Restore and verify

Return any temporarily enabled channel to its recorded state. Remove only disposable test output and keep the original job history.

#### References

- [Printing events](https://learn.microsoft.com/en-us/answers/questions/4249740/how-to-get-print-start-and-end-time) (community example, Microsoft Answers), [BITS](https://learn.microsoft.com/en-us/windows/win32/bits/about-bits), [Get-WindowsUpdateLog](https://learn.microsoft.com/en-us/powershell/module/windowsupdate/get-windowsupdatelog)

### 6.29 Windows Update activity

**Question:** Did Windows Update scan, download, or install an update?

**Machine:** The endpoint where updates are managed.

**Turn on:** No policy needed — `WindowsUpdateClient/Operational` and `System` (events 19/20) are typically already enabled.

**Test:** Observe a scheduled scan or update. Compare update identifier, result and time with installed history.

**Find:**

```powershell
$logs = Get-WinEvent -ListLog '*WindowsUpdateClient*' -Force
$logs | Select-Object LogName,IsEnabled,RecordCount
foreach ($log in $logs | Where-Object { $_.IsEnabled -and $_.LogName -like '*/Operational' }) {
    Get-WinEvent -FilterHashtable @{LogName=$log.LogName;StartTime=(Get-Date).AddDays(-1)} -MaxEvents 15 |
        Select-Object TimeCreated,Id,ProviderName,RecordId,Message
}
```

| Concept | Meaning |
|---------|---------|
| Scan | Windows checks for updates (no installation result) |
| Install | Update actually installed (System 19 = success, 20 = failure) |
| Pending restart | Installed but not yet active |

**Proves:** Windows Update activity happened at this time. A scan alone does not prove installation.

**Does not prove:** The update was applied successfully without a restart, or that the update fixed a specific issue.

**Undo:** Return any temporarily enabled channel to its recorded state. Remove only disposable test output; keep the original job history.

**Reference:** [Get-WindowsUpdateLog](https://learn.microsoft.com/en-us/powershell/module/windowsupdate/get-windowsupdatelog)

#### Prerequisites

Use a planned update window and read-only access to the update history.

Use the same session as [the private output folder setup](#32-save-settings-before-a-change) for `$out`. Start with read access. Keep the service settings and any exports private. Only run optional changes in an isolated practice environment.

#### Steps

1. **Inspect installed channels first.** If one needs enabling, follow [the channel procedure](#61-choose-a-service-and-check-its-channels). Use your own exact channel name.

2. **Read WindowsUpdateClient events:**

```powershell
$logs = Get-WinEvent -ListLog '*WindowsUpdateClient*' -Force
$logs | Select-Object LogName,IsEnabled,RecordCount
foreach ($log in $logs | Where-Object { $_.IsEnabled -and $_.LogName -like '*/Operational' }) {
    Get-WinEvent -FilterHashtable @{LogName=$log.LogName;StartTime=(Get-Date).AddDays(-1)} -MaxEvents 15 |
        Select-Object TimeCreated,Id,ProviderName,RecordId,Message
}
```

3. **Convert ETL traces to text** (optional, for deeper inspection):

```powershell
Get-WindowsUpdateLog -LogPath "$out\WindowsUpdate.log"
```

4. **Compare** update title, error code, KB and reboot state against installed history.

#### What you should see

Look for a record near the agreed time. System event 19 commonly means installation success, 20 means failure. A scan alone will not produce an installation result.

#### If it goes wrong

Check update source, maintenance window, pending restart and the service on the affected host.

#### Restore and verify

Return any temporarily enabled channel to its recorded state. Remove only disposable test output and keep the original job history.

#### References

- [Get-WindowsUpdateLog](https://learn.microsoft.com/en-us/powershell/module/windowsupdate/get-windowsupdatelog)

### 6.30 Hyper-V host and guest events

**Question:** Did the Hyper-V host start, stop, or move a virtual machine?

**Machine:** The Hyper-V host (not the guest VM).

**Turn on:** No audit policy needed — inspect VMMS, Worker and virtual switch logs (read-only).

**Test:** Follow an already planned VM start by VM ID, host and time.

**Find:**

```powershell
Get-VM | Select-Object Name,Id,State,ComputerName
$channels = Get-WinEvent -ListLog '*Hyper-V*' -Force
$channels | Select-Object LogName,IsEnabled,RecordCount
foreach ($log in $channels | Where-Object { $_.IsEnabled -and $_.LogName -match 'VMMS|Worker' -and $_.RecordCount -gt 0 }) {
    Get-WinEvent -LogName $log.LogName -MaxEvents 3 |
        Select-Object TimeCreated,LogName,Id,RecordId,Message
}
```

| Log | What it shows |
|-----|--------------|
| VMMS | Virtual Machine Management Service — VM start, stop, move |
| Worker | Worker process — VM execution details |
| Guest System | Inside the VM — separate from host logs |

**Proves:** The host started, stopped or moved a VM at this time. Match by VM ID, host and time.

**Does not prove:** Guest applications are healthy, or who logged into the guest. A guest log alone cannot explain a host move.

**Undo:** Restore any temporarily enabled Operational channel. Keep VM power and placement unchanged for this check.

**Reference:** [Hyper-V troubleshooting](https://learn.microsoft.com/en-us/troubleshoot/windows-server/virtualization/troubleshoot-hyper-v-virtual-machine-performance) · [cluster event 1135](https://learn.microsoft.com/en-us/windows-server/troubleshoot/troubleshooting-cluster-event-id-1135) · [Get-ClusterLog](https://learn.microsoft.com/en-us/powershell/module/failoverclusters/get-clusterlog)

#### Prerequisites

Use an existing Hyper-V host with read access. For clustered guests also inspect [cluster membership](#631-cluster-membership-and-health).

Start with read access. Keep the service settings and any exports private. Only run optional changes in an isolated practice environment.

#### Steps

1. **List VMs and their states:**

```powershell
Get-VM | Select-Object Name,Id,State,ComputerName
```

2. **List Hyper-V channels:**

```powershell
$channels = Get-WinEvent -ListLog '*Hyper-V*' -Force
$channels | Select-Object LogName,IsEnabled,RecordCount
```

3. **Read recent events from enabled VMMS/Worker channels:**

```powershell
foreach ($log in $channels | Where-Object { $_.IsEnabled -and $_.LogName -match 'VMMS|Worker' -and $_.RecordCount -gt 0 }) {
    Get-WinEvent -LogName $log.LogName -MaxEvents 3 |
        Select-Object TimeCreated,LogName,Id,RecordId,Message
}
```

4. **Compare with the guest System log** — host and guest logs are separate.

#### What you should see

Follow an already planned VM start by VM ID, host and time. Compare with the guest System log — they are independent.

#### If it goes wrong

Inspect the actual host at the time, including the previous host after migration. A display name is insufficient across hosts.

#### Restore and verify

Restore any temporary Operational channel. Keep VM power and placement unchanged for this check.

#### References

- [Hyper-V troubleshooting](https://learn.microsoft.com/en-us/troubleshoot/windows-server/virtualization/troubleshoot-hyper-v-virtual-machine-performance)
- [cluster event 1135](https://learn.microsoft.com/en-us/windows-server/troubleshoot/troubleshooting-cluster-event-id-1135)
- [Get-ClusterLog](https://learn.microsoft.com/en-us/powershell/module/failoverclusters/get-clusterlog)

### 6.31 Cluster membership and health

**Question:** Did a cluster node leave membership or did a role fail over?

**Machine:** Each cluster node (check all of them).

**Turn on:** No policy needed — System and FailoverClustering channels are typically already enabled.

**Test:** Follow one already scheduled VM start or move by VM ID, old and new hosts, owner node and time.

**Find:**

```powershell
Get-ClusterNode | Select-Object Name,State
Get-ClusterGroup | Select-Object Name,OwnerNode,State
Get-WinEvent -FilterHashtable @{
    LogName='System'
    ProviderName='Microsoft-Windows-FailoverClustering'
    Id=1135
    StartTime=(Get-Date).AddDays(-7)
}
Get-ClusterLog -TimeSpan 15 -UseLocalTime -Destination $out
```

| Event | What it proves | What it does NOT prove |
|-------|---------------|------------------------|
| 1135 | A node was removed from active membership | Whether it was network loss, service failure, or host interruption |
| Cluster log | Detailed cluster state changes | The full picture without comparing all nodes |

**Proves:** A cluster membership change or role failover happened at this time. Match by node, cluster log and role owner.

**Does not prove:** The root cause (network vs service vs host). A healthy cluster may have no recent 1135 events.

**Undo:** The commands do not move roles. Protect generated files and verify current owners with `Get-ClusterGroup`.

**Reference:** [cluster event 1135](https://learn.microsoft.com/en-us/windows-server/troubleshoot/troubleshooting-cluster-event-id-1135) · [Get-ClusterLog](https://learn.microsoft.com/en-us/powershell/module/failoverclusters/get-clusterlog)

#### Prerequisites

Use an existing Failover Clustering lab with read access and a protected `$out` folder. [Save the original settings](#32-save-settings-before-a-change) first. Use the server's local time offset when reading the cluster log.

Use the same session as [the private output folder setup](#32-save-settings-before-a-change) for `$out`. Start with read access. Keep the service settings and any exports private. Only run optional changes in an isolated practice environment.

#### Steps

1. **Check cluster node states:**

```powershell
Get-ClusterNode | Select-Object Name,State
Get-ClusterGroup | Select-Object Name,OwnerNode,State
```

2. **Check for membership change events (1135):**

```powershell
Get-WinEvent -FilterHashtable @{
    LogName='System'
    ProviderName='Microsoft-Windows-FailoverClustering'
    Id=1135
    StartTime=(Get-Date).AddDays(-7)
}
```

3. **Generate cluster logs for the last 15 minutes:**

```powershell
Get-ClusterLog -TimeSpan 15 -UseLocalTime -Destination $out
```

4. **Compare all nodes.** Check network and storage events. Note local time versus UTC.

#### What you should see

A past System 1135 can indicate a membership loss. Match the event, node, cluster log and role owner at that time.

#### If it goes wrong

Read the other nodes and network history. Do not disconnect a node to force a record.

#### Restore and verify

The commands do not move roles. Protect the generated files and verify the current owners with `Get-ClusterGroup`.

#### References

- [cluster event 1135](https://learn.microsoft.com/en-us/windows-server/troubleshoot/troubleshooting-cluster-event-id-1135)
- [Get-ClusterLog](https://learn.microsoft.com/en-us/powershell/module/failoverclusters/get-clusterlog)

### 6.32 Entra Connect Sync operations

**Question:** Did a directory change reach the cloud through sync?

**Machine:** The active Entra Connect Sync server (not a staging server).

**Turn on:** No audit policy needed — inspect Synchronization Service Manager and Application log (read-only).

**Test:** Follow one scheduled sync cycle from connector through import, synchronization and export.

**Find:**

```powershell
Get-Service ADSync
Get-ADSyncScheduler | Format-List SyncCycleEnabled,StagingModeEnabled,NextSyncCycleStartTimeInUTC
(Get-WinEvent -ListLog Application).ProviderNames |
    Where-Object { $_ -match 'ADSync|Directory Synchronization|Azure AD Connect' }
```

| Stage | What it proves | What it does NOT prove |
|-------|---------------|------------------------|
| Import | Changes read from the directory | That changes reached the cloud |
| Synchronization | Changes processed by the sync engine | That export succeeded |
| Export | Changes sent to the cloud service | That the cloud account was updated |

**Proves:** A sync cycle ran and completed (or failed) at each stage.

**Does not prove:** A completed import means the change reached the cloud. You must verify the export step too.

**Undo:** No sync settings need changing. Protect run history and leave the schedule intact. Avoid forcing full syncs or changing staging mode for a test.

**Reference:** [Connect Sync operations](https://learn.microsoft.com/en-us/entra/identity/hybrid/connect/how-to-connect-sync-service-manager-ui-operations)

#### Prerequisites

Use the active synchronization server. Confirm the environment uses Connect Sync before choosing these tools.

Start with read access. Keep the service settings and any exports private. Only run optional changes in an isolated practice environment.

#### Steps

1. **Check the sync service and scheduler:**

```powershell
Get-Service ADSync
Get-ADSyncScheduler | Format-List SyncCycleEnabled,StagingModeEnabled,NextSyncCycleStartTimeInUTC
```

Confirm the active server and configured interval. A staging server normally skips exports. This lab concerns Entra Connect Sync, not the separate Cloud Sync agent.

2. **Discover Application log providers:**

```powershell
(Get-WinEvent -ListLog Application).ProviderNames |
    Where-Object { $_ -match 'ADSync|Directory Synchronization|Azure AD Connect' }
```

Use the returned names in a provider/time filter. Correlate sync engine failures with the Operations record and separate tenant audit history.

3. **Open Synchronization Service Manager → Operations.** Pick a scheduled run. Record the connector, partition, start and end times, run profile and result.

4. **Follow import → synchronization → export.** Inspect changed counts and open the relevant error list for a known test object. Verify the target independently. A successful import proves only the first stage.

5. **Preserve run evidence** before history cleanup. Investigate stale cycles, repeated export failures or a sudden unexpected change in counts.

#### What you should see

Follow one scheduled cycle from connector and run profile to import, synchronization and export results. Verify the change at the destination.

#### If it goes wrong

Identify staging mode and export errors. Distinguish filtering from failed synchronization and from a separate sign-in failure.

#### Restore and verify

No sync settings need changing. Protect run history and leave the schedule intact.

#### References

- [Connect Sync operations](https://learn.microsoft.com/en-us/entra/identity/hybrid/connect/how-to-connect-sync-service-manager-ui-operations)

### 6.33 Exchange Server audit and transport logs

**Question:** Did an admin change settings, did a mailbox action occur, or did mail flow through a connector?

**Machine:** The Exchange server (on-premises lab).

**Turn on:** Admin audit logging (organization-wide), mailbox auditing (per mailbox), or SMTP protocol logging (per connector) — enable only what you need to test.

**Test:** One approved admin change, one permitted mailbox action, or one test message through a connector.

**Find:**

```powershell
$mb = 'audit-test@lab.example'
$rc = 'EX01\LabReceive'
Get-AdminAuditLogConfig | Format-List AdminAuditLogEnabled,AdminAuditLogCmdlets,AdminAuditLogParameters,AdminAuditLogAgeLimit
Get-Mailbox $mb | Format-List AuditEnabled,AuditOwner,AuditAdmin,AuditDelegate,AuditLogAgeLimit
Get-ReceiveConnector -Identity $rc | Format-List Identity,ProtocolLoggingLevel
Get-TransportService EX01 | Format-List *ProtocolLog*
Get-FrontEndTransportService EX01 | Format-List *ProtocolLog*
```

| Source | What it proves | What it does NOT prove |
|--------|---------------|------------------------|
| Admin audit | An administrator ran a cmdlet | Ordinary Get commands (usually not logged) |
| Mailbox audit | A mailbox action (owner/delegate/admin) | That the user actually read the email |
| SMTP protocol log | Mail crossed this connector | That the recipient processed it |

**Proves:** The specific Exchange action was logged at this time.

**Does not prove:** Mailbox access from a successful SMTP transaction, or that cloud audit searches use the same tools (Microsoft 365 uses different controls).

**Undo:** Restore connector verbosity and any approved lab changes from the saved configuration. Review organization-wide settings with the owner first.

**Reference:** [Exchange mailbox auditing](https://learn.microsoft.com/en-us/exchange/policy-and-compliance/mailbox-audit-logging/enable-or-disable) · [admin auditing](https://learn.microsoft.com/en-us/exchange/policy-and-compliance/admin-audit-logging/admin-audit-logging) · [SMTP protocol logging](https://learn.microsoft.com/en-us/exchange/mail-flow/connectors/configure-protocol-logging)

#### Prerequisites

Use a supported on-premises Exchange lab and an isolated test mailbox. Replace server and connector examples with approved lab identities.

Start with read access. Keep the service settings and any exports private. Only run optional changes in an isolated practice environment.

#### Steps

1. **Use Exchange Management Shell** on a supported on-premises installation with the appropriate management role. Microsoft 365 uses different audit controls. Administrator commands, mailbox actions and SMTP conversations have different stores. Check the installed cmdlets and saved state before applying anything.

2. **Check current audit settings:**

```powershell
$mb = 'audit-test@lab.example'
$rc = 'EX01\LabReceive'
Get-AdminAuditLogConfig | Format-List AdminAuditLogEnabled,AdminAuditLogCmdlets,AdminAuditLogParameters,AdminAuditLogAgeLimit
Get-Mailbox $mb | Format-List AuditEnabled,AuditOwner,AuditAdmin,AuditDelegate,AuditLogAgeLimit
Get-ReceiveConnector -Identity $rc | Format-List Identity,ProtocolLoggingLevel
Get-TransportService EX01 | Format-List *ProtocolLog*
Get-FrontEndTransportService EX01 | Format-List *ProtocolLog*
```

3. **Enable only what you need to test:**

| Source | Setting when approved | Validation |
|--------|----------------------|------------|
| Organization admin audit | `Set-AdminAuditLogConfig -AdminAuditLogEnabled $true` | Search `Search-AdminAuditLog` after an approved change |
| Test mailbox | `Set-Mailbox -Identity $mb -AuditEnabled $true` | Search `Search-MailboxAuditLog` after a permitted action |
| SMTP protocol | `Set-ReceiveConnector -Identity $rc -ProtocolLoggingLevel Verbose` | Send one test message; compare with message tracking |

4. **Check retention and file sizes** per transport service. Use restricted file inputs for protocol logs and the product's audit search/export for mailbox and admin actions.

#### What you should see

For a selected administrative change, compare cmdlet, target and time. For a connector test, compare the SMTP session and connector with the mail-flow record.

#### If it goes wrong

Check role rights, excluded operations, service, transport layer, configured path and retention. Do not assume cloud audit searches use the same tools.

#### Restore and verify

Restore the recorded mailbox audit flag and connector level for the selected trial. Verify normal mail flow. Review organization-wide settings with the owner first.

#### References

- [Exchange mailbox auditing](https://learn.microsoft.com/en-us/exchange/policy-and-compliance/mailbox-audit-logging/enable-or-disable)
- [admin auditing](https://learn.microsoft.com/en-us/exchange/policy-and-compliance/admin-audit-logging/admin-audit-logging)
- [SMTP protocol logging](https://learn.microsoft.com/en-us/exchange/mail-flow/connectors/configure-protocol-logging)

### 6.34 SQL Server audit and diagnostic files

**Question:** Did a database operation occur as expected?

**Machine:** The SQL Server instance (not the client application).

**Turn on:** SQL Server Audit (database-level audit specification) — read-only inspection otherwise.

**Test:** Perform a permitted table read (`SELECT * FROM LabTestTable`) on the lab database — a table audit won't fire for `SELECT 1` since it reads no table.

**Find:**

```powershell
# Use SSMS → Management → Extended Events → Sessions → New Session
# Choose a lab name, add sql_batch_completed, filter on lab database ID
# Use event_file target with small size and rollover count
```

| Tool | What it proves | What it does NOT prove |
|------|---------------|------------------------|
| SQL Server Audit | The database operation was recorded | Query performance (use Extended Events for that) |
| Extended Events (.xel) | Query text and completion | Audit policy coverage |

**Proves:** A database action was audited at this time. Match database, user, operation, UTC time and result.

**Does not prove:** Application behavior outside SQL Server, or that another database was affected (query against another database is the negative control).

**Undo:** End the temporary session and confirm automatic startup remains off. Retain approved audit files securely.

**Reference:** [SQL Server Audit](https://learn.microsoft.com/en-us/sql/relational-databases/security/auditing/sql-server-audit-database-engine) · [Extended Events](https://learn.microsoft.com/en-us/sql/relational-databases/extended-events/quick-start-extended-events-in-sql-server)

#### Prerequisites

Use a test database, management tooling and permission to inspect only the approved audit target.

Start with read access. Keep the service settings and any exports private. Only run optional changes in an isolated practice environment.

#### Steps

1. **Use the SQL Server Audit lab** to create a bounded file target, enable both the audit and database specification, perform a permitted table read and query the resulting audit record. Verify the instance and service account's file access. Files ending in `.sqlaudit` require an audit reader. For a Windows Security target separately verify Application Generated, service rights and the target configuration.

2. **For short performance investigations** use SSMS → Management → Extended Events → Sessions → New Session. Choose a new lab name, leave start at server startup off, add `sql_batch_completed` and filter on the dedicated lab database ID. Add the database name and client application actions. Use a protected `event_file` target with a small size and rollover count. Even a short trace can capture query text.

3. **Start the session, execute `SELECT * FROM LabTestTable`** in a new batch connected to that database and open Watch Live Data or View Target Data. Verify the database, time and completion record. A query against another database is the negative control. Stop and remove only the lab session. A stopped session can leave files. Apply the agreed retention policy. Use an Extended Events reader for `.xel`. Keep the independent security audit enabled.

#### What you should see

Compare the database, user, operation, UTC time and result in the audit file. A completed batch belongs to the separate diagnostic session.

#### If it goes wrong

Check the audit destination, database specification, action group, enabled state and file permissions of the SQL Server service.

#### Restore and verify

End the temporary session and confirm automatic startup remains off. Follow the database exercise cleanup. Retain approved audit files securely.

#### References

- [SQL Server Audit](https://learn.microsoft.com/en-us/sql/relational-databases/security/auditing/sql-server-audit-database-engine)
- [Extended Events](https://learn.microsoft.com/en-us/sql/relational-databases/extended-events/quick-start-extended-events-in-sql-server)

### 6.35 Windows Error Reporting

**Question:** Did an application crash or stop responding?

**Machine:** The endpoint where the application ran.

**Turn on:** No audit policy needed — `Application` log and Windows Error Reporting are read-only inspection.

**Test:** Check for an earlier crash, or reproduce a harmless crash/hang in a lab application.

**Find:**

```powershell
Get-WinEvent -FilterHashtable @{
    LogName='Application'
    ProviderName='Application Error','Application Hang','Windows Error Reporting'
    Id=1000,1001,1002
    StartTime=(Get-Date).AddHours(-1)
} |
    Select-Object TimeCreated,ProviderName,Id,Message
```

| Event | What it proves | What it does NOT prove |
|-------|---------------|------------------------|
| 1000 | Application crashed | The cause of the crash |
| 1001 | Windows Error Reporting record generated | That the report was sent to Microsoft |
| 1002 | Application stopped responding | That the app crashed |

**Proves:** Windows recorded a problem with that application at this time.

**Does not prove:** The cause, or that someone attacked it.

**Undo:** Nothing changed. Keep crash dumps private — they can contain sensitive memory.

**Reference:** [Windows Error Reporting](https://learn.microsoft.com/en-us/windows/win32/wer/windows-error-reporting) · [Event 1000](https://learn.microsoft.com/en-us/windows/win32/wer/event-1000)

#### Prerequisites

Use a lab endpoint with local administrator access. Do not collect crash reports containing personal data or customer content.

#### Steps

1. **Inspect installed WER channels:**

```powershell
Get-WinEvent -ListLog 'Application' -ErrorAction SilentlyContinue |
    Select-Object LogName,IsEnabled,RecordCount
```

2. **Check Application log for crash/hang events:**

```powershell
Get-WinEvent -FilterHashtable @{LogName='Application';Id=1000,1001,1002;StartTime=(Get-Date).AddHours(-1)} |
    Select-Object TimeCreated,ProviderName,Id,Message
```

3. **Check WER metadata** in `%ProgramData%\Microsoft\Windows\WER\` and `%LocalAppData%\CrashDumps\` for report cab files. Do not extract or share crash dumps containing sensitive memory.

#### What you should see

Application Error 1000 records the faulting module, exception code, and offset. WER reports may be queued for Microsoft but are not automatically sent in an isolated lab.

#### If it goes wrong

Check WER service state, consent settings, and whether crash reporting is disabled by Group Policy.

#### Restore and verify

No settings need changing. Keep crash dumps private with a deletion date.

#### References

- [Windows Error Reporting](https://learn.microsoft.com/en-us/windows/win32/wer/windows-error-reporting)
- [Event 1000](https://learn.microsoft.com/en-us/windows/win32/wer/event-1000)

### 6.36 Application Compatibility

**Question:** Did Windows apply a compatibility shim or block an application?

**Machine:** The endpoint where the application ran.

**Turn on:** No audit policy needed — Application Compatibility channels are read-only inspection.

**Test:** Run an application known to have compatibility behavior on a lab machine.

**Find:**

```powershell
Get-WinEvent -FilterHashtable @{
    LogName='Microsoft-Windows-Application-Experience/Operational'
    StartTime=(Get-Date).AddHours(-1)
} -ErrorAction SilentlyContinue |
    Select-Object TimeCreated,Id,Message
```

| Term | Meaning |
|------|---------|
| Shim | A compatibility fix that changes how an application behaves |
| Block | Prevents an application from running |

**Proves:** Windows applied a compatibility shim or block at this time.

**Does not prove:** Malware activity. A compatibility block is a normal Windows behavior.

**Undo:** No settings need changing. Preserve existing compatibility fixes.

**Reference:** [Application Compatibility](https://learn.microsoft.com/en-us/windows/application-management/application-compatibility) · [Application Experience](https://learn.microsoft.com/en-us/windows/win32/wer/app-experience)

#### Prerequisites

Use a lab endpoint with Application Compatibility telemetry enabled. Do not remove production compatibility fixes.

#### Steps

1. **Inspect installed channels:**

```powershell
Get-WinEvent -ListLog 'Microsoft-Windows-Application-Experience/Operational' -ErrorAction SilentlyContinue |
    Select-Object LogName,IsEnabled,RecordCount
```

2. **Run an application known to have compatibility behavior.** Check for AppCompat events in `Applications and Services Logs → Microsoft → Windows → Application-Experience` or `Application-Compatibility`.

3. **Review the Compatibility Administrator database** (`sdbinst.exe`) for installed shims on the lab machine only.

#### What you should see

AppCompat events identify the application, shim applied, and block reason. A compatibility block does not indicate malware.

#### If it goes wrong

Check whether the Application Experience service is running and whether compatibility telemetry is enabled.

#### Restore and verify

No settings need changing. Preserve existing compatibility fixes.

#### References

- [Application Compatibility](https://learn.microsoft.com/en-us/windows/application-management/application-compatibility)
- [Application Experience](https://learn.microsoft.com/en-us/windows/win32/wer/app-experience)

### 6.37 Windows Hello for Business

**Question:** Did a user sign in with Windows Hello (PIN or biometric)?

**Machine:** The endpoint where the sign-in occurred.

**Turn on:** No audit policy needed — HelloForBusiness channel is read-only inspection.

**Test:** Perform a Windows Hello for Business sign-in or PIN setup on the lab machine.

**Find:**

```powershell
Get-WinEvent -FilterHashtable @{
    LogName='Microsoft-Windows-HelloForBusiness/Operational'
    StartTime=(Get-Date).AddHours(-1)
} -ErrorAction SilentlyContinue |
    Select-Object TimeCreated,Id,Message
Get-WinEvent -FilterHashtable @{
    LogName='Security'
    Id=4624
    StartTime=(Get-Date).AddHours(-1)
} -MaxEvents 5 |
    Select-Object TimeCreated,Id,Message
```

| Event | What it proves | What it does NOT prove |
|-------|---------------|------------------------|
| HelloForBusiness | PIN setup, biometric enrollment, or sign-in attempt | That Kerberos was used |
| 4624 | A logon session was created | That Hello was the authentication method |

**Proves:** Windows Hello for Business recorded a sign-in or provisioning event at this time.

**Does not prove:** That a traditional Kerberos TGT was issued (Hello sign-ins may use cloud trust instead).

**Undo:** No settings need changing. Remove only lab test biometric or PIN data.

**Reference:** [Windows Hello for Business](https://learn.microsoft.com/en-us/windows/access-protection/hello-for-business/hello-identity-verification) · [HelloForBusiness event channel](https://learn.microsoft.com/en-us/windows/access-protection/hello-for-business/hello-event-channel)

#### Prerequisites

Use a domain-joined Windows 11 or Server 2022 lab machine with Windows Hello for Business configured. Do not provision real user biometric data.

#### Steps

1. **Inspect installed channels:**

```powershell
Get-WinEvent -ListLog 'Microsoft-Windows-HelloForBusiness/Operational' -ErrorAction SilentlyContinue |
    Select-Object LogName,IsEnabled,RecordCount
```

2. **Perform a Windows Hello for Business sign-in or PIN setup** on the lab machine.

3. **Compare with Security 4624** on the same machine to correlate Hello authentication with logon session creation.

#### What you should see

HelloForBusiness events record PIN setup, biometric enrollment, and sign-in attempts. A successful Hello sign-in may not produce a traditional Kerberos TGT if cloud trust is used.

#### If it goes wrong

Check device registration state, Hello for Business policy, and whether the machine is hybrid-joined.

#### Restore and verify

No settings need changing. Remove only lab test biometric or PIN data.

#### References

- [Windows Hello for Business](https://learn.microsoft.com/en-us/windows/access-protection/hello-for-business/hello-identity-verification)
- [HelloForBusiness event channel](https://learn.microsoft.com/en-us/windows/access-protection/hello-for-business/hello-event-channel)

### 6.38 Windows Time Service

**Question:** Is the computer clock synchronized, or was it manually changed?

**Machine:** The endpoint or domain controller whose time you're checking.

**Turn on:** No audit policy needed — `w32tm` and Security 4616 are read-only inspection.

**Test:** Compare `Get-Date` output with `w32tm /query /status`.

**Find:**

```powershell
w32tm.exe /query /status
w32tm.exe /query /peers
Get-WinEvent -FilterHashtable @{
    LogName='Security'
    Id=4616
    StartTime=(Get-Date).AddHours(-24)
} -MaxEvents 5 |
    Select-Object TimeCreated,Id,Message
```

| Source | What it proves | What it does NOT prove |
|--------|---------------|------------------------|
| w32tm /query /status | Current time source and last sync | That time will stay in sync |
| Security 4616 | System clock was changed (manual or time-service initiated) | Who changed it (check SubjectUserSid) |

**Proves:** The computer's time source, sync status, and any manual clock changes at this time.

**Does not prove:** That Kerberos authentication will work (time skew can still break it if drift exceeds tolerance).

**Undo:** No settings need changing. Do not change a domain controller's clock to generate events.

**Reference:** [Windows Time Service](https://learn.microsoft.com/en-us/windows-server/networking/windows-time-service/windows-time-service-top-level) · [Event 4616](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/event-4616)

#### Prerequisites

Use a domain member or standalone lab machine. Do not change a domain controller's clock to generate events.

#### Steps

1. **Inspect time service channels and status:**

```powershell
Get-WinEvent -ListLog 'System' -ErrorAction SilentlyContinue |
    Select-Object LogName,IsEnabled,RecordCount
w32tm.exe /query /status
w32tm.exe /query /peers
```

2. **Compare `Get-Date` output with `w32tm /query /status`.** Record the last successful sync time and source.

3. **Check Security 4616** for time changes. A time change can reorder events or produce apparent negative delivery delay. Note that 4616 can be generated by manual changes or by the time service itself.

#### What you should see

Time-Service events record sync success/failure, source, and offset. Security 4616 records time changes with previous and new UTC time.

#### If it goes wrong

Check time source, NTP ports (123), and whether the domain hierarchy is providing time. A VM can sync from the host instead of the domain.

#### Restore and verify

No settings need changing. Keep the approved time source.

#### References

- [Windows Time Service](https://learn.microsoft.com/en-us/windows-server/networking/windows-time-service/windows-time-service-top-level)
- [Event 4616](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/event-4616)

#### Check your understanding of Part 6

- Choose the host by the decision it made.
- A service may use a channel, a trace, a separate file or several paths.
- A positive test and a quiet comparison are both useful.

**Question.** Can the application deny a request after AD FS issued a token?

**Answer.** Yes. Check the application's access decision independently.

[Back to contents](#contents)

---

**Next:** You have seen how to set up auditing for individual services. In Part 7, you will look up event IDs and settings to interpret what you find in your own logs.

## Part 7 Look up

Use these tables after choosing the question and machine. A number by itself cannot identify a record across all providers.

| You already know | Use |
|---|---|
| Security or System event number | 7.1 for its meaning and limits |
| Activity you want to see | 7.2 for settings and conditions |
| Source, channel or file | 7.3 for the reader and important fields |
| Script name or check to perform | 7.4 for the command and change boundary |
| Server role | 7.5 for a short list of relevant controls |

**Worked lookup.** A user description changed on DC01. Section 7.1 identifies 5136 as a directory change. Section 7.2 adds the required policy and matching object rule. Section 6.3 shows how to change one test value and restore it. An account change event alone does not prove which attribute changed.

- [7.1 Read 75 Windows Security and System event IDs](#71-read-75-windows-security-and-system-event-ids)
- [7.2 Windows logging settings by event ID](#72-windows-logging-settings-by-event-id)
- [7.3 Source inventory and field reference](#73-source-inventory-and-field-reference)
- [7.4 Scripts and sample configurations](#74-scripts-and-sample-configurations)
- [7.5 Audit settings by role](#75-audit-settings-by-role)

### 7.1 Read 75 Windows Security and System event IDs

Look up the computer, control and evidence before treating a missing ID as a collection problem.

Use **ID + channel + provider + version** together. This list covers 73 IDs to look for when the relevant conditions occur, plus two unused definitions. To find an AD FS request (1200–1207), a certificate request (4886–4889), a DNS record or other sources, use the [full settings table](#72-windows-logging-settings-by-event-id). Sysmon has its own [event numbers](../../collection/docs/collection-complete.md).

#### How to test one row

1. Open the linked setting for the host that made the decision. **DC** means domain controller, **S** success, **F** failure and **SF** both. An account in the local user database is managed on the machine holding it. A domain account change is audited on the DC handling the write. Verify [effective policy](#32-save-settings-before-a-change), then perform one approved action.
2. Check Security under Microsoft-Windows-Security-Auditing unless a different provider is listed. Security 1102 comes from Microsoft-Windows-Eventlog. System 7036, 7040 and 7045 use Service Control Manager. A service state record can be absent on some systems.
3. In an elevated PowerShell window on the correct machine, select one ID and a narrow time range. This example reads an existing logon. Substitute the channel, provider and ID together. A query returning no results can mean no matching activity in that interval. Check access errors separately.

```powershell
$filter = @{
    LogName = 'Security'
    ProviderName = 'Microsoft-Windows-Security-Auditing'
    Id = 4624
    StartTime = (Get-Date).AddMinutes(-30)
}
$evt = Get-WinEvent -FilterHashtable $filter -MaxEvents 1 -ErrorAction Stop
$evt | Format-List MachineName,LogName,ProviderName,Id,Version,RecordId,TimeCreated
[xml]$xml = $evt.ToXml()
$xml.Event.EventData.Data | Select-Object Name,InnerText
if ($xml.Event.UserData) { $xml.Event.UserData.OuterXml }
```

Compare the [XML fields](#81-read-xml-and-follow-a-session) with the user's action. A SID [security identifier] follows an account across name changes. A logon ID only has meaning within a machine and boot period. A GUID [unique identifier] needs the correct context, such as an object, process or related operation. Retain the original time in UTC and a private record of the test. Compare the [collected copy](#56-prove-delivery-from-source-to-detection).

##### Extra controls and exceptions

- **Directory and file evidence** depends on the applicable audit subcategory and a matching SACL [object audit rules]. For 4656, 4660 and 4670 the table gives the file example. Use the [Registry subcategory and Registry rule](#614-registry-value-auditing) for Registry objects. Review inheritance, identity, right and outcome for each rule.
- **4688** needs a separate setting if process arguments are required. **5145** uses Detailed File Share. Network share auditing does not require a per-file SACL. Evidence of local file access follows separate rules.
- **4616** and **4719** have special generation behavior independent of their associated audit switches. **1102** is a log service record. Inspect existing records for these checks. Do not clear logs or change a clock as a test.
- **4772 and 4773** are unused definitions. The DC records failure in the relevant ticket event instead. An enabled audit policy cannot make either unused ID appear.

#### Sign-in, sign-out and local sessions

| ID | Meaning | Computer and setting | Fields and interpretation |
|---|---|---|---|
| 4624 | Logon succeeded | Session host · [Logon (SF)](#67-ntlm-kerberos-and-logon-results) | Compare TargetUserSid, TargetLogonId, LogonType and AuthenticationPackageName on the destination |
| 4625 | Logon failed | Logon target · [Logon (SF)](#67-ntlm-kerberos-and-logon-results) | Read Status and SubStatus with the attempted name, logon type and source. A locked account has an extra policy path |
| 4634 | Session ended | Session host · [Logoff (S)](#67-ntlm-kerberos-and-logon-results) | Join TargetLogonId on the same host and boot. A sudden restart can interrupt the pair |
| 4647 | User requested sign-out | Session host · [Logoff (S)](#67-ntlm-kerberos-and-logon-results) | Find the matching logon and look for the eventual session end. A disconnected session can remain active |
| 4648 | A process supplied explicit credentials | Initiating host · [Logon (SF)](#67-ntlm-kerberos-and-logon-results) | Compare initiating user, account supplied, process and target server. Verify success separately on the destination |
| 4672 | Sensitive privileges assigned at logon | Session host · [Special Logon (S)](#67-ntlm-kerberos-and-logon-results) | Match SubjectLogonId with 4624 and inspect PrivilegeList. Assignment alone does not show use |
| 4778 | Existing session reconnected | RDP host · [Other Logon/Logoff Events (SF)](#611-remote-desktop-and-gateway-sessions) | Compare client address, session name and LogonID with the prior disconnect |
| 4779 | Session disconnected | RDP host · [Other Logon/Logoff Events (SF)](#611-remote-desktop-and-gateway-sessions) | Check the original session on the host. Disconnecting can leave programs running |
| 4800 | Workstation locked | Endpoint · [Other Logon/Logoff Events (S)](#621-lock-unlock-and-clock-changes) | Match the user and session on the endpoint. This says nothing about the account lockout policy |
| 4801 | Workstation unlocked | Endpoint · [Other Logon/Logoff Events (S)](#621-lock-unlock-and-clock-changes) | Compare session and identity with 4800. Check for a remote session switch |

#### User accounts

| ID | Meaning | Computer and setting | Fields and interpretation |
|---|---|---|---|
| 4720 | Account created | DC · [User Account Management (SF)](#62-ad-accounts-computers-and-groups) | Record the creator, TargetSid and initial flags. The new account may be disabled |
| 4722 | Account enabled | DC · [User Account Management (SF)](#62-ad-accounts-computers-and-groups) | Find its earlier disable event and check whether the owner still needs access |
| 4723 | Password change attempted | DC · [User Account Management (SF)](#62-ad-accounts-computers-and-groups) | Check the success or failure keyword and compare caller and target identity |
| 4724 | Password reset attempted | DC · [User Account Management (SF)](#62-ad-accounts-computers-and-groups) | Check the outcome, reset operator, target and help desk approval |
| 4725 | Account disabled | DC · [User Account Management (SF)](#62-ad-accounts-computers-and-groups) | Compare the selected SID and approval. Existing sessions may remain |
| 4726 | Account deleted | DC · [User Account Management (SF)](#62-ad-accounts-computers-and-groups) | Retain the deleted SID for historical joins. A recreated name can have another SID |
| 4738 | Account properties changed | DC · [User Account Management (SF)](#62-ad-accounts-computers-and-groups) | Compare populated fields with 5136 where available. A dash can leave the exact change unresolved |
| 4740 | Account locked out | DC · [User Account Management (SF)](#62-ad-accounts-computers-and-groups) | Check Caller Computer Name if populated, then compare recent 4771, 4776 or 4625 records across DCs |
| 4767 | Account unlocked | DC · [User Account Management (SF)](#62-ad-accounts-computers-and-groups) | Identify the unlocking user and target. Check for recurring failures from saved credentials |
| 4781 | Account renamed | DC · [User Account Management (SF)](#62-ad-accounts-computers-and-groups) | Follow the SID across the old and new names instead of treating them as two users |

#### Security groups and computers

| ID | Meaning | Computer and setting | Fields and interpretation |
|---|---|---|---|
| 4727 | Global security group created | DC · [Security Group Management (S)](#62-ad-accounts-computers-and-groups) | Record the new group SID, domain and operator before following membership |
| 4728 | Member added to global group | DC · [Security Group Management (S)](#62-ad-accounts-computers-and-groups) | MemberSid identifies the addition. TargetSid identifies the group. Compare with 4720 |
| 4729 | Member removed from global group | DC · [Security Group Management (S)](#62-ad-accounts-computers-and-groups) | Match the same group and member SIDs and check whether nested access remains |
| 4732 | Member added to local group | DC or local host · [Security Group Management (S)](#62-ad-accounts-computers-and-groups) | On a DC check domain-local scope. On a member check that machine's local group and its SID |
| 4733 | Member removed from local group | DC or local host · [Security Group Management (S)](#62-ad-accounts-computers-and-groups) | Verify the host, group and removed SID against current membership |
| 4756 | Member added to universal group | DC · [Security Group Management (S)](#62-ad-accounts-computers-and-groups) | Resolve the member across domains and check the effective permissions of the group |
| 4757 | Member removed from universal group | DC · [Security Group Management (S)](#62-ad-accounts-computers-and-groups) | Compare prior membership and allow time for directory copies to update |
| 4741 | Computer account created | DC · [Computer Account Management (S)](#62-ad-accounts-computers-and-groups) | Identify the creator and machine SID. Account creation alone does not prove a successful join |
| 4742 | Computer account changed | DC · [Computer Account Management (S)](#62-ad-accounts-computers-and-groups) | Compare service names and changed attributes. Routine machine password updates can be expected |
| 4743 | Computer account deleted | DC · [Computer Account Management (S)](#62-ad-accounts-computers-and-groups) | Check the retirement ticket and residual DNS and inventory records |

#### Tickets and credential checks

| ID | Meaning | Computer and setting | Fields and interpretation |
|---|---|---|---|
| 4768 | Ticket-granting ticket requested | DC · [Kerberos Authentication Service (SF)](#67-ntlm-kerberos-and-logon-results) | Check result, client address and pre-authentication fields on the DC. Look for 4771 for certain failures |
| 4769 | Service ticket requested | DC · [Kerberos Service Ticket Operations (SF)](#67-ntlm-kerberos-and-logon-results) | Check status, client and requested service. A successful ticket does not prove the server granted access |
| 4770 | Service ticket renewed | DC · [Kerberos Service Ticket Operations (SF)](#67-ntlm-kerberos-and-logon-results) | Compare service, account, ticket lifetime and client. Renewal need not mean a new interactive logon |
| 4771 | Kerberos pre-authentication failed | DC · [Kerberos Authentication Service (SF)](#67-ntlm-kerberos-and-logon-results) | Inspect the failure code, address and account before deciding whether a password was wrong |
| 4772 | Unused initial-ticket failure definition | DC · [Failure alternatives](#67-ntlm-kerberos-and-logon-results) | Windows does not emit this ID. Look at failure results in 4768 and applicable 4771 |
| 4773 | Unused service-ticket failure definition | DC · [Failure alternatives](#67-ntlm-kerberos-and-logon-results) | Windows does not emit this ID. Check failed 4769 records on the issuing DC |
| 4776 | Credential validation attempted | Account authority · [Credential Validation (SF)](#67-ntlm-kerberos-and-logon-results) | Read status and workstation on the account authority. Find the resource server separately |

#### Process, service and scheduled task activity

| ID | Meaning | Computer and setting | Fields and interpretation |
|---|---|---|---|
| 4688 | Process started | Affected host · [Process Creation (S)](#36-record-process-creation-and-arguments) | Check NewProcessId, image, creator, target identity if present and command line if enabled |
| 4689 | Process ended | Affected host · [Process Termination (S)](#36-record-process-creation-and-arguments) | Match ProcessId to NewProcessId on the same host and process lifetime. Check exit status |
| 4697 | Service installed | Service host · [Security System Extension (S)](#619-service-installation-and-state) | Check the subject logon and service account separately. Compare path and name to System 7045 |
| 4698 | Task registered | Affected host · [Other Object Access Events (SF)](#620-scheduled-task-changes-and-execution) | Inspect TaskName and the XML action, trigger and execution account. Registration does not prove execution |
| 4699 | Task removed | Affected host · [Other Object Access Events (SF)](#620-scheduled-task-changes-and-execution) | Retrieve the last known definition and compare the removing user with the owner |
| 4700 | Task enabled | Affected host · [Other Object Access Events (SF)](#620-scheduled-task-changes-and-execution) | Verify schedule, action and next run under the configured account |
| 4701 | Task disabled | Affected host · [Other Object Access Events (SF)](#620-scheduled-task-changes-and-execution) | Check maintenance, the previous successful run and the expected output gap |
| 4702 | Task definition updated | Affected host · [Other Object Access Events (SF)](#620-scheduled-task-changes-and-execution) | Compare the new XML with a trusted earlier copy for changes in program, arguments and user |
| 7036 | Service entered a new state | Service host · System · [Service Control Manager](#619-service-installation-and-state) | Check service name and running or stopped state. Availability depends on build and service |
| 7040 | Service startup type changed | Service host · System · [Service Control Manager](#619-service-installation-and-state) | Read previous and new types. A startup setting can change while current state stays the same |
| 7045 | Service installed | Service host · System · [Service Control Manager](#619-service-installation-and-state) | Compare image, start type and service account. The service account alone does not identify the installer |

#### Directory objects

| ID | Meaning | Computer and setting | Fields and interpretation |
|---|---|---|---|
| 4662 | A directory right was exercised or attempted | DC · [Directory Service Access (SF)](#63-ad-object-changes-and-access) | Check outcome, object, AccessMask and Properties identifiers against the schema. Match the audit rule to the requested right |
| 5136 | An attribute changed | DC · [Directory Service Changes (S)](#63-ad-object-changes-and-access) | Group related value removal and addition by object, attribute and correlation ID when present |
| 5137 | Object created | DC · [Directory Service Changes (S)](#63-ad-object-changes-and-access) | Record class, distinguished name and GUID. Compare the parent container's auditing |
| 5138 | Deleted object restored | DC · [Directory Service Changes (S)](#63-ad-object-changes-and-access) | Compare the original object identity with its restored location and current permissions |
| 5139 | Object moved | DC · [Directory Service Changes (S)](#63-ad-object-changes-and-access) | Follow the same object GUID across the previous and new names. Recheck inherited settings |
| 5141 | Object deleted | DC · [Directory Service Changes (S)](#63-ad-object-changes-and-access) | Record object identity, parent and actor. Check whether the deletion belonged to a larger approved operation |

#### Files, Registry and shares

| ID | Meaning | Computer and setting | Fields and interpretation |
|---|---|---|---|
| 4656 | Handle requested | File host · [File System (SF)](#615-ntfs-files-and-network-shares) | Check requested rights and outcome. Match host, process and handle to later use |
| 4657 | Registry value changed | Affected host · [Registry (SF)](#614-registry-value-auditing) | Compare key, value name, operation, previous and new data. Protect sensitive values |
| 4660 | Object deleted | File host · [File System (SF)](#615-ntfs-files-and-network-shares) | Resolve the name through prior records for the same handle and process while that handle was open |
| 4663 | Audited object access used | File host · [File System (SF)](#615-ntfs-files-and-network-shares) | Inspect ObjectName, ProcessName and actual access mask. Reading does not give the number of bytes sent |
| 4670 | Object permissions changed | File host · [File System (SF)](#615-ntfs-files-and-network-shares) | Compare old and new security descriptors and resolve affected SIDs |
| 5140 | Network share accessed | File host · [File Share (SF)](#615-ntfs-files-and-network-shares) | Compare the session, client and share name. One session can contain many file operations |
| 5142 | Share created | File host · [File Share (SF)](#615-ntfs-files-and-network-shares) | Check the local path, permissions, creator and approval on the file server |
| 5143 | Share modified | File host · [File Share (SF)](#615-ntfs-files-and-network-shares) | Compare share settings and permissions separately from backing file permissions |
| 5144 | Share deleted | File host · [File Share (SF)](#615-ntfs-files-and-network-shares) | Verify the share name and backing path. Data can still exist on disk |
| 5145 | Share access check | File host · [Detailed File Share (SF)](#615-ntfs-files-and-network-shares) | Inspect relative path, requested rights and access reason. File system permissions can still prevent the operation |

#### Audit integrity, rights and trust changes

| ID | Meaning | Computer and setting | Fields and interpretation |
|---|---|---|---|
| 1100 | Security log service stopped | Affected host · [Eventlog provider](#42-protect-evidence-and-investigate-gaps) | Inspect the Eventlog provider and subject in UserData. The Security log service stopped unexpectedly. |
| 1102 | Security log cleared | Affected host · [Eventlog provider](#42-protect-evidence-and-investigate-gaps) | Inspect the Eventlog provider and subject in UserData. Compare the final forwarded and first surviving records |
| 1105 | Event log file corrupted | Affected host · [Eventlog provider](#42-protect-evidence-and-investigate-gaps) | Inspect the Eventlog provider and channel settings. The log file may be corrupted. |
| 1108 | Event log service error | Affected host · [Eventlog provider](#42-protect-evidence-and-investigate-gaps) | Inspect the Eventlog provider and error details. The event log service encountered an error while processing an event. |
| 4616 | System time changed | Affected host · [Independent of setting](#621-lock-unlock-and-clock-changes) | Compare old and new UTC time, process and user with clock service activity |
| 4704 | User right assigned | Affected host · [Authorization Policy Change (S)](#62-ad-accounts-computers-and-groups) | Identify the receiving SID and right. Check the effective policy on the affected machine |
| 4705 | User right removed | Affected host · [Authorization Policy Change (S)](#62-ad-accounts-computers-and-groups) | Compare the affected principal and later service logons with the change record |
| 4706 | Domain trust created | DC · [Authentication Policy Change (S)](#62-ad-accounts-computers-and-groups) | Document partner, direction, type and attributes and verify the intended access path |
| 4707 | Domain trust removed | DC · [Authentication Policy Change (S)](#62-ad-accounts-computers-and-groups) | Confirm the partner, affected applications and change approval with both domain owners |
| 4713 | Kerberos policy changed | DC · [Authentication Policy Change (S)](#62-ad-accounts-computers-and-groups) | Compare ticket policy values and the responsible change on the DC |
| 4716 | Trusted domain details changed | DC · [Authentication Policy Change (S)](#62-ad-accounts-computers-and-groups) | Compare trust attributes, direction and partner with the last approved state |
| 4719 | Audit policy changed | Affected host · [Independent of setting](#62-ad-accounts-computers-and-groups) | Read subcategory GUID and flags. Recheck effective settings independently after policy refresh |
| 4739 | Domain policy changed | DC · [Authentication Policy Change (S)](#62-ad-accounts-computers-and-groups) | Inspect changed domain attributes and correlate the operator with policy administration |
| 4907 | Audit settings were changed | Affected host · [Audit settings by role](#75-audit-settings-by-role) | Inspect changed audit settings and correlate with policy change events |

#### Microsoft references and practical checks

- [Advanced audit policy](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/advanced-security-audit-policy-settings) · [Account changes](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/audit-user-account-management) · [Group changes](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/audit-security-group-management)
- [Security log clearing](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/event-1102) · [Clock changes](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/event-4616) · [Policy changes](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/event-4719)
- [Unused 4772](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/event-4772) · [Unused 4773](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/event-4773) · [Directory changes](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/audit-directory-service-changes) · [Access checks](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/event-5145)
- [Practice with related events](../../detections/docs/detections-complete.md) · [Return to the contents](#contents) · [Windows course map](../../overview/docs/overview-complete.md)

### 7.2 Windows logging settings by event ID

[Interpret individual Security and System IDs](#71-read-75-windows-security-and-system-event-ids) · **[Open the full 25-column CSV](https://github.com/ajettesla/infra-handbook/blob/main/02-windows/logging/config/windows-logging-matrix.csv)** · [Download CSV](https://raw.githubusercontent.com/ajettesla/infra-handbook/main/02-windows/logging/config/windows-logging-matrix.csv) · [Scripts and configurations](#74-scripts-and-sample-configurations)

Search for an event number or the activity, then follow the linked source for the commands, prerequisites [conditions that must be met], test and cleanup. The host column identifies the machine making the decision. **S** means Success, **F** Failure and **SF** both in the audit policy. A setting can cover events with different outcomes. An enabled policy only affects future activity.

| Class | Suggested use |
|---|---|
| Essential | Start with this evidence on applicable roles. Verify capacity and sensitive field handling first |
| Extended | Select for a defined system, investigation need or detection |
| Diagnostic | Enable briefly for one issue, cap disk usage, restore the original settings |

These are lab priorities. Volume is an estimate of relative load for a busy role. The reference scope is Server 2022 and Windows 11, with exceptions noted. The CSV distinguishes a known starting state from a setting that must be measured. Domain policy, product version and prior changes can override a default. Read [effective policy](#32-save-settings-before-a-change) before applying any configuration. Do not execute the CSV as a script.

**4772 and 4773** are defined but not generated. Use [the Kerberos failure paths](#67-ntlm-kerberos-and-logon-results) instead. For lock, unlock and system time see [the source inventory](#73-source-inventory-and-field-reference).

#### Read a row from left to right

1. For **5136**, go to the writing DC, check Directory Service Changes and verify a matching SACL [object audit rules]. Change a disposable user's description. A read alone is the negative test.
2. For **1203**, check the AD FS node's service right and Application Generated policy, then both farm audit selections and level. Verify an actual failed fresh credential check. An existing sign-in session may skip that step.
3. Use the [delivery lab](#56-prove-delivery-from-source-to-detection) for example XML, private capture commands, collection settings, field checks and a sample rule. The CSV gives a capture method for each record format. Some sources have no XML event or universal event ID. File codes, HTTP status and native product records have different meanings.

#### Working with the full sheet

Import the CSV as UTF-8 with the event column treated as text. Filter Host, Tier and Expected volume. A wildcard in the channel column is for discovery. Resolve it to an installed internal name before creating an input. Commands may be inspection commands. Review linked guides before changing policy. A plus sign in a verification cell separates independent checks. The command, service and object settings can all be required.

Bindplane and Splunk columns describe the input for **direct** reads. For forwarded copies select ForwardedEvents on the collector instead. UDM [Unified Data Model] cells identify checks and a few documented mappings. Verify against the chosen feed and actual parsed data. A suggested field, sample or test is not proof of live coverage. Keep raw logs and local test results out of this public sheet.

<!-- windows-settings:start -->

**141 entries** grouped by source. The short view omits the Microsoft-Windows- prefix. Use full names from the CSV or installed host.

#### Log health

| Source and host | Control and extra condition | Channel and records | Class and volume |
|---|---|---|---|
| [Log integrity](#42-protect-evidence-and-investigate-gaps) · Any | Log health. Dropped events, clear or full log | Security · 1101 - Audit events were dropped. \| 1102 - Security log cleared. \| 1104 - Security log full. | Essential · Low |

#### Desktop, devices, network and clock

| Source and host | Control and extra condition | Channel and records | Class and volume |
|---|---|---|---|
| [Desktop lock and unlock](#621-lock-unlock-and-clock-changes) · Client | Audit Other Logon/Logoff Events (S). Interactive desktop. Compare session ID | Security · 4800 - Workstation locked. \| 4801 - Workstation unlocked. | Essential · Low |
| [System time](#621-lock-unlock-and-clock-changes) · Any | Review Audit Security State Change. 4616 recorded independently of subcategory | Security · 4616 - System time changed. Recorded independently of subcategory. | Essential · Low |
| [NetworkProfile](#73-source-inventory-and-field-reference) · Applicable endpoint | Check installed Admin or Operational channel. Resolve local channel name and check feature state | *NetworkProfile* · 10000 \| 10001 | Extended · Medium |
| [WLAN-AutoConfig](#73-source-inventory-and-field-reference) · Applicable endpoint | Check installed Admin or Operational channel. Resolve local channel name and check feature state | *WLAN-AutoConfig* · 8001 - WLAN connected. \| 8002 - WLAN connection failed. \| 8003 - WLAN disconnected. | Extended · Medium |
| [User Device Registration](#73-source-inventory-and-field-reference) · Applicable endpoint | Check installed Admin or Operational channel. Resolve local channel name and check feature state | *User Device Registration* · By \| join \| path | Extended · Medium |
| [HelloForBusiness](#73-source-inventory-and-field-reference) · Applicable endpoint | Check installed Admin or Operational channel. Resolve local channel name and check feature state | *HelloForBusiness* · By \| method | Extended · Medium |
| [AAD](#73-source-inventory-and-field-reference) · Applicable endpoint | Check installed Admin or Operational channel. Resolve local channel name and check feature state | *AAD* · By \| provider | Extended · Medium |
| [Kernel-PnP](#73-source-inventory-and-field-reference) · Applicable endpoint | Check installed Admin or Operational channel. Resolve local channel name and check feature state | *Kernel-PnP* · By \| instance | Extended · Medium |
| [DriverFrameworks-UserMode](#73-source-inventory-and-field-reference) · Applicable endpoint | Check installed Admin or Operational channel. Resolve local channel name and check feature state | *DriverFrameworks-UserMode* · By \| driver | Extended · Medium |
| [Time-Service](#73-source-inventory-and-field-reference) · Applicable endpoint | Check installed Admin or Operational channel. Resolve local channel name and check feature state | *Time-Service* · By \| provider | Extended · Medium |
| [Windows Firewall With Advanced Security](#73-source-inventory-and-field-reference) · Applicable endpoint | Check installed Admin or Operational channel. Resolve local channel name and check feature state | *Windows Firewall With Advanced Security* · By \| provider | Extended · Medium |

#### AD accounts, groups and policy

| Source and host | Control and extra condition | Channel and records | Class and volume |
|---|---|---|---|
| [AD user](#62-ad-accounts-computers-and-groups) · DC | Audit User Account Management (SF). Create, enable, disable, delete, change, rename | Security · 4720 - User account created. \| 4722 - User account enabled. \| 4725 - User account disabled. \| 4726 - User account deleted. \| 4738 - User account properties changed. \| 4781 - User account renamed. Follow SID across old and new names. | Essential · Low |
| [AD password](#62-ad-accounts-computers-and-groups) · DC | Audit User Account Management (SF). Change, reset, lock, unlock. Check outcome | Security · 4723 - Password change attempted. \| 4724 - Password reset attempted. \| 4740 - User account locked out. \| 4767 - User account unlocked. | Essential · Low |
| [AD computer](#62-ad-accounts-computers-and-groups) · DC | Audit Computer Account Management (S). Inspect reuse of existing object | Security · 4741 - Computer account created. \| 4742 - Computer account changed. \| 4743 - Computer account deleted. | Essential · Low |
| [AD global group](#62-ad-accounts-computers-and-groups) · DC | Audit Security Group Management (S). Group SID and member SID | Security · 4727 - Global security group created. \| 4728 - Member added to global group. MemberSid = account added, TargetSid = group. \| 4729 - Member removed from global group. \| 4730 \| 4737 - Security group changed. | Essential · Low |
| [Domain local group](#62-ad-accounts-computers-and-groups) · DC | Audit Security Group Management (S). Workstation local group records on workstation | Security · 4731 \| 4732 - Member added to local/domain local group. \| 4733 - Member removed from local/domain local group. \| 4734 \| 4735 | Essential · Low |
| [Universal group](#62-ad-accounts-computers-and-groups) · DC | Audit Security Group Management (S). Verify scope and affected domain | Security · 4754 - Universal security group created. \| 4755 - Universal security group changed. \| 4756 - Member added to universal group. \| 4757 - Member removed from universal group. \| 4758 | Essential · Low |
| [AD trusts](#62-ad-accounts-computers-and-groups) · DC | Audit Authentication Policy Change (S). Trust and domain policy changes | Security · 4706 \| 4707 \| 4713 \| 4716 \| 4739 - Domain policy changed. | Essential · Low |
| [User rights](#62-ad-accounts-computers-and-groups) · Affected host | Audit Authorization Policy Change (S). Inspect principal and assigned privilege | Security · 4704 \| 4705 | Essential · Low |
| [Audit policy](#62-ad-accounts-computers-and-groups) · Affected host | Audit Audit Policy Change (S). 4719 independent of setting | Security · 4719 - Audit policy changed. Logged independently of its own switch setting. | Essential · Low |

#### AD object access and changes

| Source and host | Control and extra condition | Channel and records | Class and volume |
|---|---|---|---|
| [AD attribute](#63-ad-object-changes-and-access) · DC | Audit Directory Service Changes (S). SACL on exact object and property | Security · 5136 - Directory attribute modified. Group removal/addition by correlation ID. | Essential · Medium |
| [AD lifecycle](#63-ad-object-changes-and-access) · DC | Audit Directory Service Changes (S). Parent and object SACLs depend on operation | Security · 5137 - Directory object created. \| 5138 - Deleted object restored. \| 5139 - Directory object moved. \| 5141 - Directory object deleted. | Extended · Medium |
| [AD rights](#63-ad-object-changes-and-access) · DC | Audit Directory Service Access (SF). SACL selects actor, right and outcome | Security · 4662 - Directory object access (right exercised or attempted). Check AccessMask and Properties. | Extended · High |

#### Directory scope and replication

| Source and host | Control and extra condition | Channel and records | Class and volume |
|---|---|---|---|
| [AD policy object](#64-ad-scope-and-replication) · DC | Audit Directory Service Changes (S). GPO version and gPLink SACL plus file audit | Security · 5136 - Directory attribute modified. Group removal/addition by correlation ID. | Extended · Medium |
| [AD service identity](#64-ad-scope-and-replication) · DC | Audit Directory Service Changes (S). SPN or delegation attribute SACL | Security · 5136 - Directory attribute modified. Group removal/addition by correlation ID. | Essential · Medium |
| [Distribution group](#64-ad-scope-and-replication) · DC | Audit Distribution Group Management (S). Scope selects ID family | Security · 4744–4748 \| 4749–4753 \| 4759–4763 | Extended · Low |
| [Other accounts](#64-ad-scope-and-replication) · DC | Audit Other Account Management Events (S). Special account operations | Security · 4782 \| 4793 | Extended · Low |
| [Replication](#64-ad-scope-and-replication) · DC | Audit Directory Service Replication (SF). Two controllers and replication activity | Security · 4932 \| 4933 | Extended · Medium |
| [Detailed replication](#64-ad-scope-and-replication) · DC | Audit Detailed Directory Service Replication (SF). Short window on selected controller | Security · 4928–4931 \| 4934–4937 | Diagnostic · High |
| [Privilege use](#64-ad-scope-and-replication) · Any | Audit Sensitive Privilege Use (SF). Actual privileged operation required | Security · 4673 \| 4674 | Extended · High |

#### NTDS and LDAP

| Source and host | Control and extra condition | Channel and records | Class and volume |
|---|---|---|---|
| [NTDS](#65-ldap-and-directory-diagnostics) · DC | NTDS diagnostic category. Raise one level for one issue | Directory Service · By \| category | Diagnostic · High |
| [LDAP binds](#65-ldap-and-directory-diagnostics) · DC | 16 LDAP Interface Events = 2. Summary depends on policy. 2889 per client | Directory Service · 2886 \| 2887 \| 2888 \| 2889 | Extended · Medium |
| [LDAP channel binding](#65-ldap-and-directory-diagnostics) · DC | 16 LDAP Interface Events = 2. TLS, CBT policy and update level | Directory Service · 3039 \| 3040 \| 3041 \| 3074 \| 3075 | Extended · Medium |
| [LDAP searches](#65-ldap-and-directory-diagnostics) · DC | 15 Field Engineering = 5. Query thresholds and short window | Directory Service · 1644 | Diagnostic · High |

#### AD FS and Web Application Proxy

| Source and host | Control and extra condition | Channel and records | Class and volume |
|---|---|---|---|
| [AD FS credentials](#66-ad-fs-sign-in-and-token-auditing) · AD FS node | Audit Application Generated (SF). SeAuditPrivilege, both audit flags and audit level | Security · 1202 - AD FS credential validation succeeded. \| 1203 - AD FS credential validation failed. | Essential · Medium |
| [AD FS token](#66-ad-fs-sign-in-and-token-auditing) · AD FS node | Audit Application Generated (SF). Same four controls and token request | Security · 1200 - AD FS token issuance succeeded. \| 1201 - AD FS token issuance failed. | Essential · Medium |
| [AD FS password](#66-ad-fs-sign-in-and-token-auditing) · AD FS node | Audit Application Generated (SF). Same controls and password change endpoint | Security · 1204 - AD FS password change succeeded. \| 1205 - AD FS password change failed. | Extended · Low |
| [AD FS sign-out](#66-ad-fs-sign-in-and-token-auditing) · AD FS node | Audit Application Generated (SF). Same controls and federated sign-out | Security · 1206 - AD FS sign-out succeeded. \| 1207 - AD FS sign-out failed. | Extended · Medium |
| [AD FS lockout](#66-ad-fs-sign-in-and-token-auditing) · AD FS node | Audit Application Generated (SF). Extranet Smart Lockout Log-Only or Enforce and AD FS audits | Security · 1210 - AD FS extranet lockout activity. | Essential · Low |
| [AD FS admin](#66-ad-fs-sign-in-and-token-auditing) · AD FS node | Admin events. Check selected service levels | AD FS/Admin · 364 - AD FS Admin service event. \| and \| service \| events | Essential · Low |
| [AD FS trace](#66-ad-fs-sign-in-and-token-auditing) · AD FS node | Temporary tracing. Short window, protect data | AD FS Tracing/Debug · Activity \| ID | Diagnostic · High |
| [WCF tracing](#66-ad-fs-sign-in-and-token-auditing) · AD FS node | Review service trace settings. Back up service config and plan restart | trace:WCF · Trace \| records | Diagnostic · High |
| [Web Application Proxy](#66-ad-fs-sign-in-and-token-auditing) · WAP | Proxy Admin channel. External path must traverse proxy | *WebApplicationProxy* · By \| provider | Essential · Medium |

#### Kerberos, NTLM and logons

| Source and host | Control and extra condition | Channel and records | Class and volume |
|---|---|---|---|
| [Kerberos initial](#67-ntlm-kerberos-and-logon-results) · DC | Audit Kerberos Authentication Service (SF). No generated 4772. Check status | Security · 4768 - Kerberos TGT requested (initial authentication). Check pre-authentication and result. \| 4771 - Kerberos pre-authentication failed. | Essential · Medium |
| [Service ticket](#67-ntlm-kerberos-and-logon-results) · DC | Audit Kerberos Service Ticket Operations (SF). No generated 4773. Cache may avoid request | Security · 4769 - Kerberos service ticket requested. \| 4770 - Kerberos service ticket renewed. | Essential · High |
| [NTLM validation](#67-ntlm-kerberos-and-logon-results) · Account authority | Audit Credential Validation (SF). Domain account on DC. Local on target | Security · 4776 - NTLM credential validation at account authority. | Essential · Medium |
| [Logon](#67-ntlm-kerberos-and-logon-results) · Target | Audit Logon (SF). 4648 on explicit credential caller | Security · 4624 - Logon succeeded. \| 4625 - Logon failed. \| 4648 - Logon attempted using explicit credentials. \| LogonType: 0=System, 2=Interactive(local console), 3=Network(SMB/IIS/AD FS), 4=Batch(scheduled task), 5=Service(start), 7=Unlock(workstation), 8=NetworkCleartext, 9=NewCredentials(RunAs /netonly), 10=RemoteInteractive(RDP), 11=CachedInteractive, 12=CachedRemoteInteractive, 13=CachedUnlock | Essential · High |
| [Logoff](#67-ntlm-kerberos-and-logon-results) · Target | Audit Logoff (S). Join same host and logon ID | Security · 4634 - Session ended (logoff). Join TargetLogonId with matching 4624 on same host and boot. \| 4647 - User requested sign-off. | Extended · Medium |
| [Special logon](#67-ntlm-kerberos-and-logon-results) · Target | Audit Special Logon (S). Privileges assigned to session | Security · 4672 - Special privileges assigned to new logon. Match SubjectLogonId with 4624. | Essential · Medium |
| [Locked logon](#67-ntlm-kerberos-and-logon-results) · Target | Audit Account Lockout (F). Review locked status and DC 4740 separately | Security · 4625 - Logon failed. Read Status and SubStatus for failure reason. A locked account has an extra policy path. | Essential · Low |
| [NTLM client](#67-ntlm-kerberos-and-logon-results) · Client | Outgoing NTLM traffic to remote servers. Audit all, no deny | NTLM/Operational · 8001 - Outgoing NTLM traffic. \| + \| 4020 - NTLM client enhanced event (newer builds). \| 4021 - NTLM client enhanced event (newer builds). \| on \| supported \| newer \| builds | Extended · Medium |
| [NTLM server](#67-ntlm-kerberos-and-logon-results) · Server | Audit Incoming NTLM Traffic. Enable auditing for all accounts | NTLM/Operational · 8002 - Incoming NTLM traffic. \| + \| 4022 - NTLM server enhanced event (newer builds). \| 4023 - NTLM server enhanced event (newer builds). \| on \| supported \| newer \| builds | Extended · Medium |
| [NTLM domain](#67-ntlm-kerberos-and-logon-results) · DC | Audit NTLM authentication in this domain. Enable all. Inspect actual emitting machine and message | NTLM/Operational · 8003 - NTLM authentication in domain. \| 8004 - NTLM authentication in domain detail. \| + \| 4032 - NTLM domain enhanced event (newer builds). \| 4033 - NTLM domain enhanced event (newer builds). \| on \| supported \| newer \| builds | Extended · Medium |

#### Authentication and policy diagnostics

| Source and host | Control and extra condition | Channel and records | Class and volume |
|---|---|---|---|
| [Kerberos client](#68-kerberos-netlogon-and-tls-traces) · Client | LogLevel. Short trace window | System · Kerberos \| errors | Diagnostic · High |
| [KDC](#68-kerberos-netlogon-and-tls-traces) · DC | KDC diagnostics. Discover KDC logs and current flags | *Kerberos* · Build-specific | Diagnostic · High |
| [Netlogon](#68-kerberos-netlogon-and-tls-traces) · DC or member | Netlogon debug. Record original DBFlag | file:Netlogon.log · Text | Diagnostic · High |
| [Group Policy](#68-kerberos-netlogon-and-tls-traces) · Member | Group Policy processing. Compare winning GPO | GroupPolicy/Operational · Activity \| ID | Essential · Medium |
| [Group Policy debug](#68-kerberos-netlogon-and-tls-traces) · Member | GPSvcDebugLevel. Create restricted diagnostic folder | file:gpsvc.log · Text | Diagnostic · High |
| [Schannel](#68-kerberos-netlogon-and-tls-traces) · TLS endpoint | EventLogging. Choose severity bits | System · Schannel \| provider | Diagnostic · Medium |

#### Certificate services

| Source and host | Control and extra condition | Channel and records | Class and volume |
|---|---|---|---|
| [CA requests](#69-ad-cs-issuance-and-template-auditing) · CA | Audit Certification Services (SF). CA AuditFilter 4 | Security · 4886 - Certificate request received. \| 4887 - Certificate issued. \| 4888 - Certificate request denied. \| 4889 - Certificate request pending. | Essential · Medium |
| [CA revocation](#69-ad-cs-issuance-and-template-auditing) · CA | Audit Certification Services (SF). CA AuditFilter 8 | Security · 4870 - Certificate revoked. \| 4871 - CRL publication requested. \| 4872 - CRL published. | Essential · Low |
| [CA changes](#69-ad-cs-issuance-and-template-auditing) · CA | Audit Certification Services (SF). CA security 16, configuration 64 | Security · 4882 - CA permissions changed. \| 4885 - CA audit filter changed. \| 4890 \| 4891 \| 4892 | Essential · Low |
| [CA lifecycle](#69-ad-cs-issuance-and-template-auditing) · CA | Audit Certification Services (SF). Start/stop 1, backup and restore 2 | Security · 4880 - Certificate Services started. \| 4881 - Certificate Services stopped. \| 4876–4879 | Essential · Low |
| [CA keys](#69-ad-cs-issuance-and-template-auditing) · CA | Audit Certification Services (SF). Archived key 32. Check import separately | Security · 4883 \| 4884 | Essential · Low |
| [CA templates](#69-ad-cs-issuance-and-template-auditing) · CA | Audit Certification Services (SF). Template load, publication and additional CA settings | Security · 4898 - Certificate template loaded. \| 4899 - Certificate template updated. \| 4900 - Certificate template permissions changed. | Extended · Low |
| [Template in AD](#69-ad-cs-issuance-and-template-auditing) · DC | Audit Directory Service Changes (S). Configuration partition template SACL | Security · 5136 - Directory attribute modified. Group removal/addition by correlation ID. | Essential · Low |
| [Certificate validation](#69-ad-cs-issuance-and-template-auditing) · Client | CAPI2 Operational. Client must build a chain | CAPI2/Operational · Chain \| events | Diagnostic · High |
| [Enrollment](#69-ad-cs-issuance-and-template-auditing) · Client | Certificate enrollment channels. Policy and template eligibility | *CertificateServicesClient* · By \| provider | Extended · Medium |
| [Key operations](#69-ad-cs-issuance-and-template-auditing) · Key host | Provider-specific key auditing. Provider and key storage matter | Security · 5058 \| 5059 \| where \| supported | Extended · Medium |

#### Processes, tasks, PowerShell and Sysmon

| Source and host | Control and extra condition | Channel and records | Class and volume |
|---|---|---|---|
| [Process](#36-record-process-creation-and-arguments) · Any | Audit Process Creation (S). Separate command-line policy | Security · 4688 - Process created. CommandLine requires separate policy setting. | Essential · High |
| [Process exit](#36-record-process-creation-and-arguments) · Any | Audit Process Termination (S). Pair with start and time | Security · 4689 - Process exited. Match ProcessId to NewProcessId from 4688. | Extended · High |
| [Service install](#619-service-installation-and-state) · Server | Audit Security System Extension (S). Compare system service event | Security · 4697 - Service installed. | Essential · Low |
| [Service state](#619-service-installation-and-state) · Server | Service Control Manager. Inspect service path and state | System · 7045 - Service installed. System channel. \| 7040 - Service startup type changed. System channel. \| 7036 - Service entered new state (running/stopped). System channel. | Essential · Medium |
| [Task change](#620-scheduled-task-changes-and-execution) · Any | Audit Other Object Access Events (SF). Definition and task path | Security · 4698–4702 | Essential · Low |
| [Task execution](#620-scheduled-task-changes-and-execution) · Any | Task history. Enable history if disabled | TaskScheduler/Operational · 100 - Task started. \| 102 - Task completed. \| 106 - Task registered. \| 200 - Task action started. \| 201 - Task action completed. | Extended · Medium |
| [PS modules](#37-powershell-logging-across-two-shells) · Any | Turn on Module Logging. Choose module names | PowerShell/Operational · 4103 - PowerShell module logging event. | Extended · High |
| [PS script block](#37-powershell-logging-across-two-shells) · Any | Turn on PowerShell Script Block Logging. New shell and multipart reconstruction | PowerShell/Operational · 4104 - PowerShell script block logging event. | Essential · High |
| [PS invocation](#37-powershell-logging-across-two-shells) · Any | Log invocation start and stop. Script Block Logging option | PowerShell/Operational · 4105 - PowerShell script block invocation start. \| 4106 - PowerShell script block invocation stop. | Diagnostic · High |
| [PS transcript](#37-powershell-logging-across-two-shells) · Any | Turn on PowerShell Transcription. Restricted directory and headers | file:Transcripts · Text | Extended · High |
| [PowerShell 7](#37-powershell-logging-across-two-shells) · Any | PowerShell Core policy. Install provider, check separate policy | PowerShellCore/Operational · 4103 - PowerShell module logging event. \| 4104 - PowerShell script block logging event. | Essential · High |
| [Sysmon processes](#38-choose-a-sysmon-test-configuration) · Any | ProcessCreate and FileCreate filters. Compatible installed schema | Sysmon/Operational · Sysmon 1 - Process creation. \| Sysmon 11 - File creation. \| Sysmon 16 - Sysmon configuration change. | Extended · High |
| [Sysmon Registry](#38-choose-a-sysmon-test-configuration) · Any | RegistryEvent rules. Selected Registry paths | Sysmon/Operational · Sysmon 12 - Registry object create/delete. \| Sysmon 13 - Registry value set. \| Sysmon 14 - Registry object renamed. | Extended · Medium |
| [Sysmon WMI](#38-choose-a-sysmon-test-configuration) · Any | WmiEvent rules. Permanent registration, no backfill | Sysmon/Operational · Sysmon 19 - WMI filter created. \| Sysmon 20 - WMI consumer created. \| Sysmon 21 - WMI filter-to-consumer binding. | Extended · Low |
| [Sysmon DNS](#38-choose-a-sysmon-test-configuration) · Any | DnsQuery rule. Name must match filter | Sysmon/Operational · Sysmon 22 - DNS query. | Extended · High |

#### WMI, RDP, network access and firewall

| Source and host | Control and extra condition | Channel and records | Class and volume |
|---|---|---|---|
| [WMI activity](#610-wmi-and-winrm-logging) · Managed host | WMI Activity. Provider activity, errors or registrations | WMI-Activity/Operational · 5857 - WMI provider start. \| 5858 - WMI operation/error. \| 5859–5861 | Extended · Medium |
| [WMI trace](#610-wmi-and-winrm-logging) · Managed host | Short trace. Hidden analytic channel | WMI-Activity/Trace · Trace \| records | Diagnostic · High |
| [WMI namespace](#610-wmi-and-winrm-logging) · Managed host | Object access and namespace auditing. Namespace SACL, verify object server | Security · 4662 - Directory object access (right exercised or attempted). Check AccessMask and Properties. \| where \| supported | Extended · Medium |
| [WinRM](#610-wmi-and-winrm-logging) · Client and server | WS-Management. DCOM uses another path | WinRM/Operational · By \| operation | Extended · Medium |
| [RDP session](#611-remote-desktop-and-gateway-sessions) · RDP host | Audit Other Logon/Logoff Events (SF). Inspect session and client | Security · 4778 - RDP session reconnected. Compare client address and LogonID with prior disconnect. \| 4779 - RDP session disconnected. Programs may keep running after disconnect. | Essential · Low |
| [RDP authentication](#611-remote-desktop-and-gateway-sessions) · RDP host | RemoteConnectionManager. Compare 4624 type 10 and NLA | TerminalServices-RemoteConnectionManager/Operational · 1149 - RDP RemoteConnectionManager authentication event. | Essential · Medium |
| [RDP desktop](#611-remote-desktop-and-gateway-sessions) · RDP host | LocalSessionManager. Session ID and user | TerminalServices-LocalSessionManager/Operational · TerminalServices-LocalSessionManager 21 - Session created. \| TerminalServices-LocalSessionManager 23 - Session signed out. \| TerminalServices-LocalSessionManager 24 - Session disconnected. \| TerminalServices-LocalSessionManager 25 - Session reconnected. | Essential · Medium |
| [RDP transport](#611-remote-desktop-and-gateway-sessions) · RDP host | RdpCoreTS. TCP or UDP path | *RdpCoreTS* · By \| transport | Extended · Medium |
| [RDP client](#611-remote-desktop-and-gateway-sessions) · Client | RDP client activity. ClientActiveXCore where installed | *RDPClient* · By \| provider | Extended · Medium |
| [RD Gateway](#611-remote-desktop-and-gateway-sessions) · Gateway | Gateway Operational. Request crosses gateway | *TerminalServices-Gateway* · By \| policy | Essential · Medium |
| [NPS](#612-nps-radius-and-vpn-accounting) · NPS | Audit Network Policy Server (SF). Policy result and reason | Security · 6272 - NPS RADIUS access granted. \| 6273 - NPS RADIUS access denied. | Essential · Medium |
| [RADIUS accounting](#612-nps-radius-and-vpn-accounting) · NPS | NPS Accounting wizard. Enable request and accounting records | file:NPS accounting · Text \| or \| SQL | Extended · Medium |
| [VPN](#612-nps-radius-and-vpn-accounting) · RRAS and client | Remote access channels. Compare RRAS and NPS decision | *RasClient* · By \| provider | Essential · Medium |
| [Firewall traffic](#613-firewall-decisions-and-changes) · Any | Audit Filtering Platform Connection (SF). Allow and block events can flood Security | Security · 5156 - WFP connection allowed. \| 5157 - WFP connection blocked. | Diagnostic · High |
| [Packet drop](#613-firewall-decisions-and-changes) · Any | Audit Filtering Platform Packet Drop (F). Check direction and protocol | Security · 5152 - WFP packet dropped. | Diagnostic · High |
| [Firewall rules](#613-firewall-decisions-and-changes) · Any | Audit MPSSVC Rule-Level Policy Change (S). Rule source and active profile matter | Security · 4946 - Firewall rule added. \| 4947 - Firewall rule modified. \| 4948 - Firewall rule deleted. | Essential · Low |
| [Firewall file](#613-firewall-decisions-and-changes) · Any | Log dropped or allowed packets. Profile-specific path and service ACL | file:pfirewall.log · Text | Extended · High |

#### Registry, files, shares and devices

| Source and host | Control and extra condition | Channel and records | Class and volume |
|---|---|---|---|
| [Registry](#614-registry-value-auditing) · Any | Audit Registry (SF). Key SACL, Set Value, view and operation | Security · 4657 - Registry value modified. \| 4656 - Handle to object requested. \| 4660 - Object deleted. \| 4670 - Object permissions changed. | Extended · Medium |
| [NTFS files](#615-ntfs-files-and-network-shares) · File host | Audit File System (SF). File or folder SACL and inheritance | Security · 4656 - Handle to object requested. \| 4663 - Audited object access used (file/registry right exercised). \| 4660 - Object deleted. \| 4670 - Object permissions changed. | Extended · Medium |
| [Handles](#615-ntfs-files-and-network-shares) · File host | Audit Handle Manipulation (SF). Object audit and applicable access policy | Security · 4658 - Handle to object closed. \| 4690 - Attempt to duplicate handle to object. | Diagnostic · High |
| [Global objects](#615-ntfs-files-and-network-shares) · Any | Global Object Access Auditing. Global SACL plus File System or Registry policy | Security · 4657 - Registry value modified. \| 4663 - Audited object access used (file/registry right exercised). \| as \| applicable | Extended · High |
| [SMB share](#615-ntfs-files-and-network-shares) · File host | Audit File Share (SF). Network share access or administration | Security · 5140 - Network share accessed (initial share check per session). \| 5142 - Network share created. \| 5143 - Network share modified. \| 5144 - Network share deleted. | Essential · Medium |
| [SMB path](#615-ntfs-files-and-network-shares) · File host | Audit Detailed File Share (SF). Share check, compare NTFS result | Security · 5145 - Network share access check (Detailed File Share). NTFS may still deny after this passes. | Extended · High |
| [SMB service](#615-ntfs-files-and-network-shares) · Client and server | SMB operational and security logs. Match client and server time | *SMB* · By \| provider | Extended · Medium |
| [USB or device](#616-device-attachment-and-removable-files) · Endpoint | Audit Plug and Play Events (S). Recognized device may not be storage | Security · 6416 - PnP device recognized. | Extended · Low |
| [Removable media](#616-device-attachment-and-removable-files) · Endpoint | Audit Removable Storage (SF). Device class must qualify | Security · 4663 - Audited object access used (file/registry right exercised). \| 4656 - Handle to object requested. | Extended · High |

#### DNS and DHCP

| Source and host | Control and extra condition | Channel and records | Class and volume |
|---|---|---|---|
| [DNS zone](#617-dns-changes-queries-and-debug-files) · DNS | DNS Audit. Zone and update type | DNSServer/Audit · 515–520 | Essential · Medium |
| [DNS resolver](#617-dns-changes-queries-and-debug-files) · DNS | DNS Analytical. Short trace, read closed ETL | DNSServer/Analytical · 257–264 | Diagnostic · High |
| [DNS transfers](#617-dns-changes-queries-and-debug-files) · DNS | DNS Analytical. IXFR, AXFR and notifications | DNSServer/Analytical · 265–276 | Diagnostic · High |
| [DNS debug](#617-dns-changes-queries-and-debug-files) · DNS | Packet debug file. IP filter, packet directions, rollover | file:dns.log · Text | Diagnostic · High |
| [DNS client](#617-dns-changes-queries-and-debug-files) · Client | Client Operational. Check cache and chosen resolver | DNS-Client/Operational · 3008 \| where \| present | Extended · High |
| [DHCP leases](#618-dhcp-lease-and-configuration-logging) · DHCP | DHCP audit logging. Text codes, daily rotation | file:DhcpSrvLog-*.log · DHCP text code 10 - New address assignment. \| DHCP text code 11 - Lease renewal. \| DHCP text code 12 - Lease release. \| DHCP text code 30 - DNS update request. \| DHCP text code 31 - DNS update failure. \| DHCP text code 32 - DNS update success. | Essential · Medium |
| [DHCP changes](#618-dhcp-lease-and-configuration-logging) · DHCP | Admin and Operational. Check authorization and scope | *DHCP* · By \| operation | Essential · Low |
| [DHCP failover](#618-dhcp-lease-and-configuration-logging) · Both partners | Failover state. Compare old and new state | *DHCP* · DHCP failover event 20252 - Partner state changed. \| DHCP failover event 20253 - Partner state changed. \| examples | Essential · Low |
| [DHCP client](#618-dhcp-lease-and-configuration-logging) · Client | Client DHCP logs. DHCP-enabled adapter | *DHCP* · By \| provider | Extended · Medium |

#### Other Windows services and applications

| Source and host | Control and extra condition | Channel and records | Class and volume |
|---|---|---|---|
| [IIS](#622-iis-access-logs-and-request-tracing) · Web server | W3C site logging. Select fields and rollover | file:W3SVC · HTTP \| status | Essential · High |
| [IIS trace](#622-iis-access-logs-and-request-tracing) · Web server | Failed Request Tracing. Rule for HTTP 404 | trace:FREB XML · Per \| request | Diagnostic · High |
| [Defender](#623-defender-antivirus-activity) · Endpoint | Antivirus Operational. Verify active product | Windows Defender/Operational · 1000 \| 1001 \| 1116 \| 1117 \| 5007 | Essential · Medium |
| [AppLocker](#624-applocker-and-app-control-decisions) · Endpoint | Audit only by collection. Rule set and Application Identity | *AppLocker* · 8003 - AppLocker would-block (EXE/DLL). \| 8006 - AppLocker would-block (MSI/Script). \| 8004 - AppLocker enforced block (EXE/DLL). \| 8007 - AppLocker enforced block (MSI/Script). | Extended · Medium |
| [App Control](#624-applocker-and-app-control-decisions) · Endpoint | Audit mode policy. Verify active policy ID | CodeIntegrity/Operational · 3076 \| 3077 \| 3089 \| 3099 | Essential · Medium |
| [BitLocker](#625-bitlocker-protection-history) · Endpoint | Management channels. Volume protection status | *BitLocker* · By \| provider | Essential · Low |
| [LAPS backup](#626-windows-laps-backup-and-read-audits) · Endpoint | Windows LAPS policy. Updated build with Windows LAPS | LAPS/Operational · 10003 - LAPS processing start. \| 10004 - LAPS processing success. \| 10005 - LAPS processing failure. \| 10018 - LAPS AD backup. \| 10029 - LAPS Entra ID backup. | Essential · Low |
| [LAPS read](#626-windows-laps-backup-and-read-audits) · DC | Audit Directory Service Access (SF). Set-LapsADAuditing on specific OU | Security · 4662 - Directory object access (right exercised or attempted). Check AccessMask and Properties. | Essential · Low |
| [Printing](#627-print-jobs-and-queues) · Print server | PrintService Operational. Job sent to that server | PrintService/Operational · 307 - Print job completed (PrintService Operational). | Extended · Medium |
| [BITS](#628-background-transfer-jobs) · Client | BITS Client Operational. Check service and job identity | Bits-Client/Operational · Job \| records | Extended · Medium |
| [Windows Update](#629-windows-update-activity) · Any | Update client logs. Compare WindowsUpdateClient/Operational | System · System 19 - Windows Update installation success. \| System 20 - Windows Update installation failure. | Essential · Medium |
| [Hyper-V](#630-hyper-v-host-and-guest-events) · VM host | VMMS and Worker. Host and VM ID | *Hyper-V* · By \| provider | Extended · Medium |
| [Clustering](#631-cluster-membership-and-health) · Cluster node | FailoverClustering. Compare all nodes and cluster logs | System · 1135 - Cluster node removed from active membership. | Essential · Low |
| [Entra Connect](#632-entra-connect-sync-operations) · Sync server | Sync Operations and Application. Active vs staging server | Application · By \| connector | Essential · Medium |
| [Exchange mailbox](#633-exchange-server-audit-and-transport-logs) · Exchange | Mailbox auditing. Mailbox and logon type | app:Mailbox audit · Action | Extended · Medium |
| [Exchange admin](#633-exchange-server-audit-and-transport-logs) · Exchange | Admin audit filters. Organization-level settings | app:Admin audit · Cmdlet | Essential · Low |
| [Exchange SMTP](#633-exchange-server-audit-and-transport-logs) · Exchange | ProtocolLoggingLevel Verbose. Connector and transport role | file:SMTP logs · SMTP \| codes | Diagnostic · High |
| [SQL Server](#634-sql-server-audit-and-diagnostic-files) · SQL instance | SQL Server Audit. Active audit and specification | app:sqlaudit · Action \| ID | Essential · Medium |
| [SQL trace](#634-sql-server-audit-and-diagnostic-files) · SQL instance | Extended Events. Database filter and file cap | trace:xel · sql_batch_completed | Diagnostic · High |

#### Forwarding

| Source and host | Control and extra condition | Channel and records | Class and volume |
|---|---|---|---|
| [Forwarding](#52-forward-windows-events-to-a-collector) · Collector | WEF subscription. Source permission and XML query | ForwardedEvents · Selected \| IDs | Essential · Medium |
| [Forwarding health](#52-forward-windows-events-to-a-collector) · Source and WEC | Forwarding and collector logs. Also check EventCollector channels | *Forward* · Subscription \| status | Essential · Low |

<!-- windows-settings:end -->

### 7.3 Source inventory and field reference

The [logging table](#72-windows-logging-settings-by-event-id) covers settings and the [event XML lab](#81-read-xml-and-follow-a-session) follows a session. Use this inventory to find the installed channel or file and check a real record's structure. On a Server Core host the same PowerShell queries work without the Event Viewer UI.

#### Read the header and payload

The Windows Event Log service stores records for registered providers. A provider manifest [description of event fields, types and message templates] helps a reader decode a particular version. The provider may be missing on an offline analysis workstation even when raw data is intact.

```powershell
Get-Service EventLog
$log = Get-WinEvent -ListLog Security
$log | Format-List LogName,IsEnabled,LogMode,MaximumSizeInBytes,FileSize,RecordCount,LogFilePath,SecurityDescriptor
$pub = Get-WinEvent -ListProvider 'Microsoft-Windows-Security-Auditing'
$pub.Events | Where-Object Id -in 4624,4616,4800,4801 | Select-Object Id,Version,Template
$recent = Get-WinEvent -FilterHashtable @{LogName='Security';Id=4624} -MaxEvents 1 -ErrorAction Stop
[xml]$raw = $recent.ToXml()
$raw.Event.System.OuterXml
$raw.Event.EventData.Data | Select-Object Name,InnerText
```

| XML fields | Check before mapping |
|---|---|
| Provider Name and Guid, EventID and Version | This combination identifies the schema. Preserve the version. A publisher upgrade can add fields |
| Level, Task, Opcode, Keywords | Severity, task family, operation stage and classification flags. Decode audit success/failure where supported. An informational level alone cannot tell the outcome |
| TimeCreated/SystemTime and EventRecordID | Preserve original UTC and the channel-local sequence number. Forwarders can assign different record numbers. A gap in a filtered stream is normal |
| Correlation ActivityID and RelatedActivityID | A request and parent operation where supplied. Absence is allowed. A logon GUID, activity ID and directory operation ID have different scopes |
| Execution ProcessID and ThreadID | Writer context. Compare against fields inside EventData before naming a client, caller or newly created process |
| Channel, Computer, Security/UserID | Original destination and host, plus optional header identity. Read Subject and Target in the payload separately |
| EventData, UserData and RenderingInfo | Named or positional values, provider-specific structured content and display text. Preserve repeated and unnamed fields. A message can be localized or missing |

Inspect the same record in Event Viewer → Details → XML. Open the [source and collector comparison](#56-prove-delivery-from-source-to-detection) for named 5136 and nested AD FS 1203 examples. If older events are missing, inspect `wevtutil.exe gli Security`, then the oldest readable time with `Get-WinEvent -LogName Security -Oldest -MaxEvents 1`. Check whether the size limit, overwrite policy or collector outage explains the gap. Archive restricted copies with `wevtutil.exe epl` before any maintenance. Never clear a shared log to make a query easier.

##### Fields in a successful logon

| Field group | Interpretation |
|---|---|
| Provider, EventID, Version | Together identify the event definition. Parse by name, including older versions. |
| TimeCreated/SystemTime | Source timestamp in UTC. Event Viewer may display local time. Preserve offsets when exporting. |
| Channel, Computer, EventRecordID | Locate a record within one source log history. IDs can repeat on another host or after clearing. Confirm how forwarding rewrites metadata. |
| Execution/ProcessID and ThreadID | Provider-side execution context. It can differ from the payload's caller or new process. |
| Security/UserID | Header security context if supplied. The target person can be in the payload instead. |
| SubjectUserSid, SubjectLogonId | Principal that initiated or reported the logon. A system service is common. |
| TargetUserSid, TargetUserName, TargetDomainName | Identity for the new session. Compare SID even when names look alike. |
| TargetLogonId | Local session key. Pair with machine and boot period. Match 4672 SubjectLogonId or 4634 TargetLogonId when available. |
| LogonType | Session mechanism. Type 3 can represent many network services. |
| AuthenticationPackageName, LmPackageName, LogonProcessName | Authentication package, NTLM detail when present, and trusted logon process. Do not infer NTLM version from key length alone. |
| IpAddress, IpPort, WorkstationName | Origin visible to this component. Local activity, proxies or protocol differences can leave blanks, loopback or a gateway address. |
| LogonGuid, linked logon IDs | Useful when populated. Never join all-zero GUIDs across machines. |
| ElevatedToken, VirtualAccount, ImpersonationLevel | Version-dependent context about the token and whether a service can act for the identity. |

For hands-on examples use [desktop lock, unlock and clock events](#621-lock-unlock-and-clock-changes) and [one complete session](#81-read-xml-and-follow-a-session).

#### Inventory of installed channel families

Use the following command on each role separately. Replace wildcard patterns with **exact** returned names before configuring an agent. An installed disabled channel, an unavailable role and an access failure require different fixes.

```powershell
$patterns = '*NetworkProfile*','*WLAN-AutoConfig*','*HelloForBusiness*','*User Device Registration*',
    '*AAD*','*Kernel-PnP*','*DriverFrameworks*','*Time-Service*','*Firewall*','*Replication*'
Get-WinEvent -ListLog $patterns -Force -ErrorAction Continue |
    Sort-Object LogName | Select-Object LogName,LogType,IsEnabled,RecordCount,LogFilePath
```

| Activity | Channel family or provider | Independent check |
|---|---|---|
| Profile connection | NetworkProfile/Operational, often 10000/10001 | Compare adapter, connection time and firewall profile |
| Wireless | WLAN-AutoConfig/Operational, often 8001/8002/8003 | Compare selected network and attempt result with NPS where applicable |
| Device and cloud sign-in | User Device Registration/Admin, HelloForBusiness, AAD/Operational | Compare join state, sign-in method, device ID and tenant sign-ins. One host can lack one or more of these channels |
| Device arrival | Kernel-PnP, DriverFrameworks-UserMode and System | Match device instance to SetupAPI and 6416. A device event does not prove file use |
| Clock | Time-Service/Operational and System time provider | Compare current source, last successful sync and 4616 |
| Firewall | Windows Firewall With Advanced Security channel family, Security WFP and text | Compare effective rule, packet decision and profile |
| Domain and SYSVOL | Directory Service, AD DS provider, DFS Replication | Distinguish AD attribute replication from policy file delivery |
| Certificates and federation | CA provider in Application, Security, CAPI2 and CertificateServicesClient. AD FS/Admin, Debug and Security | Compare CA request identity or AD FS Activity ID on the correct server |
| DNS and DHCP | DNS Server, DNS-Server Audit/Analytical, DNS-Client, DHCP Server and Client | Check server vs client, then record settings, ETL or lease text |
| Administration | PowerShell, PowerShellCore, Windows PowerShell, WMI-Activity, WinRM, TaskScheduler, GroupPolicy | Check shell, transport, actual executing host and policy |
| Authentication | NTLM, Kerberos and KDC providers, TerminalServices local session, remote connection and RdpCoreTS, SMBClient and SMBServer | Match destination and authority, share or session ID |
| Endpoint security | Defender, AppLocker, CodeIntegrity, LAPS, BitLocker-API, Sysmon | Confirm product and feature state before filtering numbers |
| Operations | PrintService, BITS-Client, WindowsUpdateClient, RasClient, RemoteAccess, Schannel | Check the role, service logs and product result |
| Forwarding | Eventlog-ForwardingPlugin, EventCollector and ForwardedEvents | Compare source enrollment, collector status, original provider and time |

For a missing **Operational** channel verify the role and configuration. For an existing disabled channel open Properties → Enable logging after recording its original settings. Verify with `wevtutil.exe gl "<installed name>"`. Avoid enabling a wildcard family or leaving hidden traces active.

#### Files outside the Security log

| Usual place | Contents and handling |
|---|---|
| `%SystemRoot%\System32\winevt\Logs` | EVTX containers. Use Windows Event Log APIs or a saved EVTX. Actual channel paths can change |
| `%SystemRoot%\System32\dhcp` | Daily server audit text. Check effective path, codes, local dates and weekday reuse |
| `%SystemRoot%\System32\LogFiles\Firewall` | pfirewall.log. Check profile, header fields and enabled directions |
| `%SystemDrive%\inetpub\logs\LogFiles` | IIS W3C per site. Parse the active #Fields line |
| `%SystemRoot%\System32\LogFiles\HTTPERR` | HTTP.sys rejected or failed requests that may never reach IIS |
| `%SystemRoot%\debug\Netlogon.log` and `NetSetup.log` | Temporary Netlogon troubleshooting and domain join operations respectively |
| `%SystemRoot%\System32\dns\dns.log` | Common DNS debug path. Confirm configured location and size before capture |
| `%SystemRoot%\System32\LogFiles` | Common NPS file accounting location. Check format or SQL target |
| `%SystemRoot%\Panther` | Setup and upgrade activity. Check setupact.log and setuperr.log by phase |
| `%SystemRoot%\Logs\CBS` and `%SystemRoot%\Logs\DISM` | Component servicing and Deployment Image Servicing and Management logs. Compare package and operation time |
| `%SystemRoot%\Logs\WindowsUpdate` | ETL trace files. Generate a readable snapshot with Get-WindowsUpdateLog |
| `%ProgramData%\Microsoft\Windows Defender\Support` | Defender diagnostic material. Handle as restricted support data |
| `%SystemRoot%\inf\setupapi.dev.log` | Device driver installation history. Compare the instance identifier with PnP events |

Before forwarding text, record filename, timezone, encoding, new-record boundary and rotation policy. Verify two adjacent records and a rollover. Keep header lines as parsing context, exclude them from counts and treat multiline exceptions as one logical record only when supported by that format.

#### Sources and next steps

- [System time event 4616](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/event-4616)
- [Lock event 4800](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/event-4800)
- [Other Logon and Logoff events](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/audit-other-logonlogoff-events)
- [4624 field reference](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/event-4624)
- [Collecting Windows events](https://learn.microsoft.com/en-us/windows/security/operating-system-security/device-management/use-windows-event-forwarding-to-assist-in-intrusion-detection)
- [Audit change event 4907](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/event-4907)
- [Windows course map](../../overview/docs/overview-complete.md) · [Windows logging book](#contents)

### 7.4 Scripts and sample configurations

Use previews to see intended changes. Use read-only checks to verify real state. Only a confirmed write can enable a policy.

#### Scripts and configuration

| File | Purpose and limits |
|---|---|
| [Set-LabAuditPolicy.ps1](https://github.com/ajettesla/infra-handbook/blob/main/02-windows/logging/scripts/Set-LabAuditPolicy.ps1) | Preview with `-Plan`, read without switches, or explicitly back up and add selected local audit flags with `-Apply`. Never edits Group Policy or object permissions |
| [Set-LabAdfsAudit.ps1](https://github.com/ajettesla/infra-handbook/blob/main/02-windows/logging/scripts/Set-LabAdfsAudit.ps1) | Preview or add AD FS success and failure audit selections and set the audit level for a farm. Service rights and per-node policy remain separate |
| [Get-IdentityAuditEvidence.ps1](https://github.com/ajettesla/infra-handbook/blob/main/02-windows/logging/scripts/Get-IdentityAuditEvidence.ps1) | Read the newest local record per selected ID. Choose DC, ADFS, Logon, LDAP, NTLM or Member. Does not export message bodies |
| [Export-LabEvent.ps1](https://github.com/ajettesla/infra-handbook/blob/main/02-windows/logging/scripts/Export-LabEvent.ps1) | Export a single matching event to a restricted local folder. See the [capture example](#56-prove-delivery-from-source-to-detection) |
| [Get-LogonTimeline.ps1](https://github.com/ajettesla/infra-handbook/blob/main/02-windows/logging/scripts/Get-LogonTimeline.ps1) | Start with one local Security 4624 record number to follow that session |
| [DC query](https://github.com/ajettesla/infra-handbook/blob/main/02-windows/logging/config/wef-dc.xml) and [AD FS query](https://github.com/ajettesla/infra-handbook/blob/main/02-windows/logging/config/wef-adfs.xml) | Separate Windows Event Forwarding filters for different server groups. Neither turns on auditing |

| Additional file | Use |
|---|---|
| [Logging CSV](https://github.com/ajettesla/infra-handbook/blob/main/02-windows/logging/config/windows-logging-matrix.csv) | Filter by machine, intended use, volume, service control and field checks |
| [Sysmon choices](#38-choose-a-sysmon-test-configuration) | Choose either the minimal or broader configuration |
| [Splunk inputs](#54-configure-one-splunk-forwarder-input) | Determine which sample has enabled inputs before using one |
| [Logging example tests](https://github.com/ajettesla/infra-handbook/blob/main/02-windows/logging/scripts/Test-LoggingExamples.ps1) | PowerShell 7 on Linux with simulated accounts and events. This does not inspect a real AD FS server |
| [Table generator](https://github.com/ajettesla/infra-handbook/blob/main/02-windows/logging/scripts/render-logging-table.py) | Regenerate the event table from the CSV with Python |

#### Change boundaries

The audit helper supports `-Plan` to show commands and `-Apply -WhatIf` to preview a write. The AD FS helper uses its default preview without `-Plan`. Follow the [local policy](#34-preview-apply-and-undo-a-local-change) and [federation](#66-ad-fs-sign-in-and-token-auditing) procedures separately. Neither helper creates an object rule or grants a service right.

#### First five minutes

Open **Windows PowerShell as administrator** on the machine under study. Start at the root of your handbook checkout. These commands read state only. You can also run the native commands without the repository.

```powershell
hostname.exe
Get-Date -Format o
Get-WinEvent -ListLog Security | Select-Object LogName,IsEnabled,RecordCount,LogMode,MaximumSizeInBytes
auditpol.exe /list /subcategory:* /v
auditpol.exe /get /category:*
$tools = '.\02-windows\logging\scripts'
& "$tools\Set-LabAuditPolicy.ps1" -Area DCChanges -Plan
& "$tools\Set-LabAuditPolicy.ps1" -Area Federation -Plan
```

The last two commands **print** the proposed actions. They do not check a remote server. On a DC run the first pair below. On an AD FS node use the second pair instead. A member server without either role can start with `-Area Logon` and `-Role Logon`.

```powershell
# DC01
& "$tools\Set-LabAuditPolicy.ps1" -Area DCChanges
& "$tools\Get-IdentityAuditEvidence.ps1" -Role DC -Since (Get-Date).AddMinutes(-15)
```

```powershell
# ADFS01
& "$tools\Set-LabAuditPolicy.ps1" -Area Federation
& "$tools\Get-IdentityAuditEvidence.ps1" -Role ADFS -Since (Get-Date).AddMinutes(-15)
```

`Observed` means a matching record exists in that window. `NoEvents` only means the query found none. Neither proves the current policy is correct. Read [original settings and policy choices](#32-save-settings-before-a-change) before applying changes.

### 7.5 Audit settings by role

Use the role tables to choose only the evidence required for a specific system.

#### Goal

Select a source machine, policy, extra audit requirement and controlled test for each event family.

#### Prerequisites

- Permission to review the relevant policy and read the source channel.
- [Windows lab overview](../../overview/docs/overview-complete.md) and [AD FS and application sign-in](../../ad-fs/docs/ad-fs-complete.md).

#### Steps

Use this chapter at the console. Start with one change, a timestamp and an expected host. The tables specify useful lab selections, **not a recommendation to enable every row everywhere**. S means success, F means failure, S+F means both. An audit success can describe a security operation that succeeded even when an application failed later. The event IDs below are representative. Record what your version actually emits.

##### Test procedure

1. Identify host, role, build, operator, time source and the exact action. Capture a normal control action on an unrelated test object.
2. Save effective policy and channel status. In a managed environment export a GPO report. On standalone systems use local policy. For a channel, record the original enabled flag, size and retention. For a SACL, record the exact object, identity, right and inheritance.
3. Change only one layer. Apply computer policy. Check the effective setting on the target, then generate a **new** test event. Do not weaken a production control to demonstrate a difference.
4. Find the record locally and keep the provider, XML and time. Test one action beyond the intended scope. Measure unrelated event volume. Verify the forwarded copy and normalized fields independently.
5. Restore temporary tracing and the exact experimental changes. Retain approved monitoring controls. Review whether any domain policy now overwrites the local result.

```powershell
$dir=Join-Path $HOME ('LabAudit-' + (Get-Date -Format yyyyMMddHHmmss))
New-Item -ItemType Directory -Path $dir -ErrorAction Stop | Out-Null
auditpol.exe /backup /file:"$dir\policy.csv"
auditpol.exe /get /category:* | Out-File "$dir\effective.txt"
Get-WinEvent -ListLog * -Force -ErrorAction Continue |
    Select-Object LogName, IsEnabled, RecordCount, LogMode, MaximumSizeInBytes |
    Export-Csv "$dir\channels.csv" -NoTypeInformation -Encoding UTF8
$since=Get-Date
```

Use a private directory. Review access errors separately. An audit-policy backup does not capture object SACLs, application settings, channel configuration or GPO source. Do not restore a whole-machine backup over unrelated changes. In the same console after testing run the next query, substituting IDs.

```powershell
$ids=4720, 4728, 4732, 5136
Get-WinEvent -FilterHashtable @{LogName='Security';StartTime=$since;Id=$ids} |
    Select-Object TimeCreated, MachineName, ProviderName, Id, Version, RecordId
```

##### 1 · Account and session audit

Computer Configuration → Policies → Windows Settings → Security Settings → Advanced Audit Policy Configuration → Audit Policies. Entries below omit the leading word Audit. All use Windows Logs → Security unless indicated.

| Machine and subcategory | Outcome | Action and evidence |
|---|---|---|
| Receiving host · Logon/Logoff → Logon | S+F | One successful sign-in and, if permitted, one typo using a disposable account. 4624 or 4625. Compare LogonType, package, source, status and substatus. 4648 indicates an explicit credential attempt. |
| Receiving host · Logoff | S | Sign out. 4647 describes user-initiated logoff, 4634 a terminated session. An abrupt shutdown can leave no pair. |
| Receiving host · Special Logon | S | Compare normal and administrative sign-in. 4672 lists assigned sensitive privileges. Frequent SYSTEM events are normal. |
| Session host · Other Logon/Logoff Events | S+F | Lock and unlock the lab desktop, 4800/4801. Disconnect and reconnect a remote session, 4779/4778. |
| DC or local SAM host · Account Logon → Credential Validation | S+F | 4776 validates credentials. Source workstation and status help. The destination service may be unknown. |
| DC · Kerberos Authentication Service | S+F | Fresh domain authentication, 4768 and pre-authentication failure 4771 when applicable. Note client IP and ticket data. |
| DC · Kerberos Service Ticket Operations | S+F | First access to a new domain service, 4769. Renewal can emit 4770. High volume on busy DCs. |
| Account authority · Account Management → User Account Management | S+F | 4720 create, 4722 enable, 4723 change attempt, 4724 reset attempt, 4725 disable, 4726 delete, 4738 modify, 4740 lockout, 4767 unlock, 4781 rename. Compare operator and target SIDs. |
| DC · Computer Account Management | S+F where supported | Join a member. 4741 for new computer, 4742 for changes, 4743 deletion. Reusing a prestaged computer can produce changes rather than creation. |
| Group authority · Security Group Management | S | Add then remove a disposable member. Global 4728/4729, local or domain local 4732/4733, universal 4756/4757. Inspect MemberSid separately from group SID and actor. |

A local group edit on CL01 belongs to CL01. A group change executed in a management console on CL01 against AD belongs to the writing DC. Distribution groups use their own management subcategory. Review Logon/Logoff → Account Lockout for logon attempts against an already locked account. That setting is separate from the event that originally recorded the lockout.

##### 2 · Directory, policy and identity services

| Host | Setting and additional gate | Test and interpretation |
|---|---|---|
| DC | DS Access → Directory Service Changes, S. Appropriate object and attribute SACL. | Add a description. 5136 modify. 5137 create, 5138 restore, 5139 move, 5141 delete require corresponding scope and rights. For creation/deletion include relevant container auditing. |
| DC | DS Access → Directory Service Access, S+F and explicit access rule | 4662. Inspect ObjectServer, AccessMask, Properties, ObjectType, ObjectName and actor. A control access mask such as 0x100 needs the actual extended right and target context. |
| DC | DS Access → Directory Service Replication or Detailed Directory Service Replication | Study lab replication between two DCs, including 4932/4933 when applicable. Detailed diagnostics can be high-volume. Cross-check Directory Service and repadmin. |
| DC | Policy Change → Authentication Policy Change, S | 4706/4707 trust add/remove, 4713 Kerberos policy, 4716 trust change, 4739 domain policy. Use existing change records or historical samples. Avoid changing trust simply for evidence. |
| Affected machine | Policy Change → Audit Policy Change, S+F | 4719 subcategory changes. Some records, including 4719, have special generation behavior. Check policy GUID and changed flags. |
| Affected machine | Policy Change → Authorization Policy Change, S | 4704 or 4705 for assigned or removed user rights. Compare affected SID with operator. |
| AD FS node | Object Access → Application Generated, S+F. Service rights, event checkboxes and farm audit level. | 1200/1201 application token, 1202/1203 fresh credential check. See [AD FS](../../ad-fs/docs/ad-fs-complete.md). |
| CA | Object Access → Certification Services, S+F and CA Properties → Auditing | 4886 received, 4887 issued, 4888 denied, 4889 pending. 4882 permissions, 4885 audit filter, 4891 configuration. See [AD CS](../../certificates/docs/certificates-complete.md). |
| NPS | Logon/Logoff → Network Policy Server, S+F | 6272 accept, 6273 deny. Capture policy, RADIUS client, user and reason code. Accounting is a separate file or database setting. |

For AD-integrated DNS changes, also inspect DNS Server Audit. For a GPO edit inspect the directory and SYSVOL portions and the affected client's GroupPolicy/Operational channel. A policy edit is not proof a particular computer applied it.

##### 3 · Execution and data access

| Subcategory | Outcome and location | Observation |
|---|---|---|
| Detailed Tracking → Process Creation | S on execution host | 4688. Separately enable command-line capture. Check target versus creator identities and elevated token type. |
| Detailed Tracking → Process Termination | S on execution host | 4689. Join within host and process lifetime. PID reuse can create false pairs. |
| Object Access → Other Object Access Events | S+F on task host | 4698, 4699, 4700, 4701, 4702. Also enable Task Scheduler history for actual runs. |
| System → Security System Extension | S on service host | 4697 service install. Compare System 7045, start type and executable. |
| Object Access → Registry | S+F on endpoint plus SACL | 4657 for successful value change. Audit Set Value. Denials can require other object access records. |
| Object Access → File System | S+F plus object SACL | 4656 request, 4663 audited access, 4660 delete, 4670 permission change when applicable. Capture file path, handle, access mask and process. |
| Object Access → File Share | S+F on file server | 5140 initial share access in a session. 5142, 5143, 5144 for share add, modify, remove. |
| Object Access → Detailed File Share | S+F on file server | 5145 check including RelativeTargetName. Failure pertains to share-level denial. NTFS may still deny after this check passes. |
| Object Access → Removable Storage | S+F on endpoint | Compare access to an approved test drive. File access is separate from device attachment. Review 4663 and failures. |
| Detailed Tracking → PNP Activity | S on endpoint | 6416 external device recognized where supported. A device event cannot prove data transfer. |
| Privilege Use → Sensitive Privilege Use | S+F on selected hosts | 4673/4674. Separate a privilege assigned at logon from a privileged operation attempted. Measure volume. |
| Object Access → Filtering Platform Connection | S+F on test host | 5156 allowed, 5157 blocked. Review application, direction, addresses, protocol and ports. Success can be very noisy. |
| Object Access → Filtering Platform Packet Drop | F on test host | 5152 packet drop. Also review firewall text log and profile. |

The remaining audit families matter when an application needs them. Inspect `auditpol /list /subcategory:*` for the installed set. Distribution and application groups, policy changes to filtering and firewall rules, IPsec negotiation, system integrity, RPC calls, handle manipulation and detailed replication have distinct controls. Global Object Access Auditing can add global file or Registry SACLs. Estimate the effect on every object before using them. A group membership or system integrity event cannot replace a file access event.

##### 4 · Channels and files beyond Security

| Component | Enable or inspect | Controlled test |
|---|---|---|
| PowerShell | [5.1 vs 7 module, script and transcript settings](../../powershell/docs/powershell-complete.md#142-find-the-right-powershell-log) | Record a unique marker. Match 4104 fragments by host, ScriptBlockId and sequence. |
| WMI | [WMI Activity, namespace auditing and Sysmon](../../remote-management/docs/remote-management.md) | Compare a read, a permission denial and registration inventory. Do not expect a full query log in Operational. |
| WinRM | Microsoft-Windows-WinRM/Operational on both ends | Compare Test-WSMan with an actual authorized session. |
| RDP | TerminalServices-RemoteConnectionManager and LocalSessionManager Operational | Separate authentication, session creation, disconnect and reconnect. |
| NTLM | Security Options audit policies plus NTLM/Operational | Check outgoing, incoming and domain audit points in [Authentication](../../authentication/docs/authentication-complete.md). |
| Directory Service | NTDS Diagnostics, 16 LDAP Interface Events, temporary 15 Field Engineering if needed | 2889 for applicable binds and 1644 for qualifying searches. Restore original values. |
| DNS | DNS-Server Audit for changes, Analytical for traffic, optional debug file | Create, query and delete one test record. Estimate query volume. |
| DHCP | Enable audit logging and collect text rotation plus server channels | Match a lease and renewal to a client ID, scope and time. |
| Defender | Windows Defender/Operational | Check status and approved configuration changes, 5007. Review detection 1116 separately from action 1117. |
| App control | AppLocker rule collection Audit only, CodeIntegrity/Operational | Compare would-block and actual block records. |
| IIS | Site → Logging → W3C → Select Fields | Request one known test URL. Compare status, substatus and HTTPERR. |
| Print service | PrintService/Operational → Enable Log on spooler host | A permitted test print can produce 307. Protect document and user names. |
| BITS | Bits-Client/Operational where available | Compare approved background job ID, owner and transfer outcome. |
| Windows Update | WindowsUpdateClient/Operational, Setup, CBS and DISM files | Compare update identifier with installation outcome and restart. |
| Forwarding | Eventlog-ForwardingPlugin/Operational at source, EventCollector/Operational at collector | Compare source marker, subscription runtime and forwarded copy. |

##### 5 · Collection priorities and negative evidence

**Start continuously** with authentication, account and group changes, audit configuration, role health and selected execution records. **Expand by role** with DC changes, certificate issuance, federation, sensitive file objects, named Registry paths and DNS configuration. **Time-limit detailed diagnostics** such as full WMI traces, verbose federation messages or unrestricted connection logging unless measured capacity and retention support them.

Security 1102 identifies a cleared Security log. Use historical samples for analysis. Never clear a log to test a rule. A gap without 1102 could be rotation, a collector restart, server inactivity, a disabled channel, time skew or a query error. At least one expected synthetic marker per approved test interval makes those explanations easier to separate.

#### Verify

Keep one original record, a comparison action, effective settings and any cleanup evidence for each test.

#### Troubleshooting

| Symptom | Likely cause | Fix |
|---|---|---|
| Policy is enabled but log is empty | An extra application filter or SACL is required | Check the rule for that event and generate new activity. |
| Collector reports a gap | Source volume or retention changed | Inspect the oldest local record and collector reading position. |

#### References

- Continue with [Read XML and follow a session](#81-read-xml-and-follow-a-session).
- [Audit Filtering Platform Connection - Windows 10](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/audit-filtering-platform-connection) · Microsoft
- [Audit Network Policy Server - Windows 10](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/audit-network-policy-server) · Microsoft
- [Advanced Audit Policy Configuration settings](https://learn.microsoft.com/en-us/windows-server/identity/ad-ds/plan/security-best-practices/advanced-audit-policy-configuration) · Microsoft
- [4719(S) System audit policy was changed. - Windows 10](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/event-4719) · Microsoft
- [Audit PNP Activity - Windows 10](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/audit-pnp-activity) · Microsoft
- [1102(S) The audit log was cleared. - Windows 10](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/event-1102) · Microsoft
- [4740(S) A user account was locked out. - Windows 10](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/event-4740) · Microsoft
- [4625(F) An account failed to log on. - Windows 10](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/event-4625) · Microsoft
- [Audit Other Object Access Events](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/audit-other-object-access-events) · Microsoft
- [Audit Security Group Management - Windows 10](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/audit-security-group-management) · Microsoft
- [Audit Computer Account Management - Windows 10](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/audit-computer-account-management) · Microsoft
- [Audit Authentication Policy Change - Windows 10](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/audit-authentication-policy-change) · Microsoft
- [Audit Other Logon/Logoff Events - Windows 10](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/audit-other-logonlogoff-events) · Microsoft
- [Audit File Share - Windows 10](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/audit-file-share) · Microsoft
- [Audit Special Logon - Windows 10](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/audit-special-logon) · Microsoft
- [4648(S) A logon was attempted using explicit credentials. - Windows 10](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/event-4648) · Microsoft
- [Monitor the Use of Removable Storage Devices](https://learn.microsoft.com/en-us/previous-versions/windows/it-pro/windows-server-2012-r2-and-2012/jj574128%28v%3Dws.11%29) · Microsoft archive
- [5152(F) The Windows Filtering Platform blocked a packet. - Windows 10](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/event-5152) · Microsoft
- [Advanced security audit policy settings - Windows 10](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/advanced-security-audit-policy-settings) · Microsoft
- [5136(S) A directory service object was modified. - Windows 10](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/event-5136) · Microsoft
- [4662(S, F) An operation was performed on an object.](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/event-4662) · Microsoft
- [Troubleshoot Active Directory Federation Services with events and logging](https://learn.microsoft.com/en-us/windows-server/identity/ad-fs/troubleshooting/ad-fs-tshoot-logging) · Microsoft
- [Secure, Delegate, Audit AD CS Administration - Windows Server](https://learn.microsoft.com/en-us/windows-server/identity/ad-cs/secure-delegate-audit-certification-authority) · Microsoft

#### Check your understanding of Part 7

- Look up the provider together with the event number.
- Check extra settings and the stated host.
- Use the linked exercise to prove your actual coverage.

**Question.** Does a row in the reference prove the event is active?

**Answer.** No. Check effective settings and observe a matching operation.

[Back to contents](#contents)

---

**Next:** You can look up any event ID and find its settings. In Part 8, you will use that knowledge to investigate a real case from start to finish.

## Part 8 Investigate

Return to the sign-in in section 1.4. Can you connect that session to a network share? Start by matching computer, session and time. Separate the request for access from actual use of a file. Then work through a missing event and check your conclusions.

A **false positive** is an alert that matches the rule for a harmless reason. Keep a normal example alongside each result. For more practice see [Windows detection cases](../../detections/docs/detections-complete.md) and [three event sequences](../../detections/docs/detections-complete.md).

- [8.1 Read XML and follow a session](#81-read-xml-and-follow-a-session)
- [8.2 Find the first missing event](#82-find-the-first-missing-event)
- [8.3 Check your work and test yourself](#83-check-your-work-and-test-yourself)
- [Silent source detection: a computer stopped sending logs](#silent-source-detection-a-computer-stopped-sending-logs)
- [Investigation story: a new admin appeared in a security group](#investigation-story-a-new-admin-appeared-in-a-security-group)
- [Detection examples: four common cases](#detection-examples-four-common-cases)

### 8.1 Read XML and follow a session

Rebuild a logon and its later actions. A single local session number can appear on many computers.

> **Files:** [`02-windows/logging/scripts/Get-LogonTimeline.ps1`](https://github.com/ajettesla/infra-handbook/blob/main/02-windows/logging/scripts/Get-LogonTimeline.ps1)

#### Goal

Connect a destination logon with share activity using named fields and a short local timeline.

#### Prerequisites

- A verified 4624 record on the test file server and read access to that Security log.
- [Windows lab overview](../../overview/docs/overview-complete.md) and [Audit settings by role](#75-audit-settings-by-role).

#### Read a real local event

In Event Viewer select Security → Filter Current Log → 4624 → Details → XML View. Alternatively run the following.

```powershell
$one = Get-WinEvent -FilterHashtable @{LogName='Security';Id=4624} -MaxEvents 1
[xml]$xml = $one.ToXml()
$xml.Event.System.OuterXml
$xml.Event.EventData.Data | ForEach-Object {
    [pscustomobject]@{Field=$_.GetAttribute('Name'); Value=$_.InnerText}
}
```

#### Steps

These **invented, shortened** XML examples illustrate field interpretation. They omit version-specific data. They are not captures from your machines or fixtures suitable for parser certification. Keep one genuine raw record from each host before relying on a detection.

##### 1. 4624 on the destination

```xml
<Event xmlns="http://schemas.microsoft.com/win/2004/08/events/event">
  <System>
    <Provider Name="Microsoft-Windows-Security-Auditing"/>
    <EventID>4624</EventID>
    <Version>2</Version>
    <TimeCreated SystemTime="2026-12-01T09:30:11.5200000Z"/>
    <EventRecordID>72001</EventRecordID>
    <Execution ProcessID="724" ThreadID="1512"/>
    <Channel>Security</Channel>
    <Computer>FS01.lab.example</Computer>
  </System>
  <EventData>
    <Data Name="SubjectUserSid">S-1-0-0</Data>
    <Data Name="SubjectLogonId">0x0</Data>
    <Data Name="TargetUserSid">S-1-5-21-111-222-333-1107</Data>
    <Data Name="TargetUserName">priya</Data>
    <Data Name="TargetDomainName">LAB</Data>
    <Data Name="TargetLogonId">0x8a42</Data>
    <Data Name="LogonType">3</Data>
    <Data Name="AuthenticationPackageName">Kerberos</Data>
    <Data Name="IpAddress">10.10.10.101</Data>
    <Data Name="IpPort">53142</Data>
  </EventData>
</Event>
```

FS01 is where this session exists. TargetUserSid is the user of the new logon. The null subject SID does not make the target anonymous. Type 3 tells us a network session was established. It cannot identify SMB alone. The payload explicitly names Kerberos. Port 53142 is the observed source port, not the service port. The header PID belongs to the generating context. A detector that treats it as the remote client's process ID will mix unrelated activity.

The XML timestamp ends in Z for UTC. At UTC+05:30 this example is 15:00:11.520. Do not add the offset again after a SIEM display has already converted the time. The event record number is useful on this host and channel, while another machine can also have a record 72001.

##### 2. Follow the session to a 5145 check

```xml
<EventData>
  <Data Name="SubjectUserSid">S-1-5-21-111-222-333-1107</Data>
  <Data Name="SubjectUserName">priya</Data>
  <Data Name="SubjectLogonId">0x8a42</Data>
  <Data Name="IpAddress">10.10.10.101</Data>
  <Data Name="ShareName">\\*\Reports</Data>
  <Data Name="ShareLocalPath">\??\C:\LabShares\Reports</Data>
  <Data Name="RelativeTargetName">sample.txt</Data>
  <Data Name="AccessMask">0x1</Data>
</EventData>
```

Assume this fragment comes from FS01 Security 5145 moments later. Match 4624 **TargetLogonId** to 5145 **SubjectLogonId** on FS01 during the same boot. The identity moved from target of the logon to actor of the file operation. For a file, 0x1 includes ReadData. For a directory the same numeric bit can mean ListDirectory. Check the object type and outcome. The share check can establish requested access. For use of the corresponding file right look for an audited 4663 on `C:\LabShares\Reports\sample.txt`. No one of these fields proves file contents were copied outside the organization.

##### 3. Follow a directory edit

```xml
<EventData>
  <Data Name="SubjectUserName">laboperator</Data>
  <Data Name="SubjectLogonId">0x4c210</Data>
  <Data Name="ObjectDN">CN=Priya Test,OU=People,OU=Lab,DC=lab,DC=example</Data>
  <Data Name="ObjectGUID">{11111111-1111-4111-8111-111111111111}</Data>
  <Data Name="ObjectClass">user</Data>
  <Data Name="AttributeLDAPDisplayName">description</Data>
  <Data Name="AttributeValue">LAB-DIR-042</Data>
  <Data Name="OpCorrelationID">{22222222-2222-4222-8222-222222222222}</Data>
</EventData>
```

For 5136 on DC01, the operator is laboperator. Priya is the affected directory object. A detection grouping by SubjectUserName answers who made changes. Grouping by ObjectGUID answers which object was changed. Grouping by AttributeValue may combine unrelated objects. Inspect OperationType and find any companion removal before stating the previous value. The DC session identifier has no relationship to Priya's FS01 identifier in the earlier example.

##### 4. Field selection for investigations

| Event | Actor | Affected entity or result | Limit on joining |
|---|---|---|---|
| 4625 | Caller details if supplied | Attempted TargetUserName, status, substatus | A failed attempt does not create a normal successful target logon session. |
| 4688 | Subject and creator process | NewProcessName, NewProcessId, CommandLine | Creator PID can be reused. Consider target subject if credentials changed. |
| 4728 / 4732 | SubjectUserSid | MemberSid added to group TargetSid | TargetUserName may identify the **group**, not the member. |
| 4740 | Subject and caller computer where present | Locked account | A forwarding server can be the caller. |
| 4769 | Requesting user and network client | ServiceName and service SID, ticket status | Different host from FS01. Service ticket time may precede file activity by a long period. |
| 4776 | Source workstation when populated | Account and validation status | No guaranteed destination service or client IP. |
| 4886 / 4887 | Requester and CA processing context | Request ID, template and resulting certificate where available | Namespace request ID by CA. Issuance may be delayed by approvals. |
| AD FS 1203 | Identity and client context in provider payload | Failed fresh validation | Preserve original XML. Proxy and endpoint affect available fields. |

##### 5. Build a short local timeline

Run after a test share access on FS01 as an authorized Security log reader. Use an actual successful 4624 record number in place of 72001. This exercise intentionally uses the live Security channel, not forwarded events.

Run `02-windows/logging/scripts/Get-LogonTimeline.ps1` from the repository root with a verified Security record number. It reads named XML fields, rejects unusable session identifiers and returns objects for further filtering.

```powershell
.\02-windows\logging\scripts\Get-LogonTimeline.ps1 -Record 72001 | Format-Table -AutoSize
```

This deliberately short window excludes later activity. If the result is empty, check the session, audit prerequisites and the interval. Existing sessions may have started before the exercise. Preserve the original event list before expanding the search. A row count is a count of records, not necessarily a count of sessions or files.

##### 6. Review before converting a hunt into a rule

Write down the exact input provider, inclusion conditions, permitted missing fields, correlation key, time bounds, ordering, threshold, duplicate handling, known administrative activity and evidence an analyst needs to close the case. Convert both a matching and nonmatching raw event to your SIEM's normalized form. Verify that a missing field cannot accidentally place unrelated users in the same group. A rule that passes syntax validation still needs a lab action and a comparison case.

#### Verify

Match the 4624 target session to the subject session on a later file check and explain its access mask.

#### Troubleshooting

| Symptom | Likely cause | Fix |
|---|---|---|
| No matching rows | Example record number used | Replace it with a real local Security record number. |
| Events from unrelated hosts match | Only the logon ID was used | Restrict matches by source computer and boot period. |

#### References

- Continue with [Sysmon, forwarding and SIEM](../../collection/docs/collection-complete.md).
- [4624(S) An account was successfully logged on.](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/event-4624) · Microsoft
- [5136(S) A directory service object was modified. - Windows 10](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/event-5136) · Microsoft
- [5145(S, F) A network share object was checked to see whether client can be granted desired access. - Windows 10](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/event-5145) · Microsoft
- [4663(S) An attempt was made to access an object.](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/event-4663) · Microsoft
- [4688(S) A new process has been created. - Windows 10](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/event-4688) · Microsoft
- [Get-WinEvent (Microsoft.PowerShell.Diagnostics) - PowerShell](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.diagnostics/get-winevent) · Microsoft
- [Audit Security Group Management - Windows 10](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/audit-security-group-management) · Microsoft
- [Troubleshoot Active Directory Federation Services with events and logging](https://learn.microsoft.com/en-us/windows-server/identity/ad-fs/troubleshooting/ad-fs-tshoot-logging) · Microsoft
- [4776(S, F) The computer attempted to validate the credentials for an account. - Windows 10](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/event-4776) · Microsoft

### 8.2 Find the first missing event

When an alert is missing, start at the source. Check each copy in order and stop at the first difference.

#### Find a missing event

| I want evidence of | Where to look first | What must be configured | Next exercise |
|---|---|---|---|
| A domain user is created, disabled or locked | Writing domain controller (DC) → Security → 4720, 4725, 4740 | User Account Management, success | [Create a disabled test account](#62-ad-accounts-computers-and-groups) |
| A user joins or leaves a security group | DC → Security → 4728/4729 global, 4732/4733 domain local, 4756/4757 universal | Security Group Management, success | [Test one membership change](#62-ad-accounts-computers-and-groups) |
| An AD attribute changes | Writing DC → Security → 5136 | Directory Service Changes, success **and** a matching audit rule on the object | [Change one description](#63-ad-object-changes-and-access) |
| An account exercises a right on an AD object | DC → Security → 4662 | Directory Service Access **and** an audit rule matching the operation and outcome | [Inspect the right and object](#63-ad-object-changes-and-access) |
| AD FS checks fresh credentials | Federation node → Security → 1202/1203 | Service right, Application Generated, AD FS event selections and audit level | [Enable all four controls](#66-ad-fs-sign-in-and-token-auditing) |
| AD FS issues a token or fails to issue one | Federation node → Security → 1200/1201 | Same controls, then a request reaching token issuance | [Compare with AD FS/Admin](#66-ad-fs-sign-in-and-token-auditing) |
| Kerberos issues a ticket, NTLM validates credentials, a server accepts a logon | DC 4768/4769, account authority 4776, receiving machine 4624/4625 | Different Account Logon and Logon/Logoff policies | [Trace the same request](#67-ntlm-kerberos-and-logon-results) |
| An application uses NTLM or an insecure LDAP bind | DC NTLM/Operational 8004 or Directory Service 2889 | Additional NTLM audit options or temporary LDAP diagnostics | [NTLM](#67-ntlm-kerberos-and-logon-results) and [LDAP](#65-ldap-and-directory-diagnostics) |
| A process runs, a key changes, a script executes or a WMI call fails | Executing host → Security 4688/4657, PowerShell 4104 or WMI Activity 5858 | Each has a separate control. Command-line capture is an extra setting | [Processes](#36-record-process-creation-and-arguments), [PowerShell](#37-powershell-logging-across-two-shells), [Registry](#614-registry-value-auditing), [WMI](#610-wmi-and-winrm-logging) |
| A CA issues a certificate, DNS changes or DHCP leases an address | CA Security 4887, DNS Audit 515 or DHCP audit text | Role-specific settings, filters and file readers | [AD CS](#69-ad-cs-issuance-and-template-auditing), [DNS](#617-dns-changes-queries-and-debug-files) and [DHCP](#618-dhcp-lease-and-configuration-logging) |
| The source has an event but the monitoring system does not | Source → Windows Event Collector → monitoring platform | Channel permissions, subscription query, transport and field mapping | [Validate delivery](#56-prove-delivery-from-source-to-detection) |

#### Prerequisites

Use an approved test identity, an action time, a host, a known result and access to the intended receiver. Record the time zone. Never clear logs to simplify the search.

#### Steps

```mermaid
flowchart TD
    A{"Source record present?"} -->|No| B["Check host, policy and new action"]
    A -->|Yes| C{"Reader sees it?"}
    C -->|No| D["Check permission and filter"]
    C -->|Yes| E{"Raw record arrived?"}
    E -->|No| F["Check route, queue and time"]
    E -->|Yes| G{"Fields survived?"}
    G -->|No| H["Inspect format and parser"]
    G -->|Yes| I["Test rule and exclusions"]
```

1. Confirm the machine that handled the action. The last server you signed in to can be different.
2. Read the source using an authorized local account. Record provider, channel, ID, time, record number and the operation marker.
3. Compare the real reader and route with that result. Check raw data before querying extracted fields.
4. Repeat the same operation once after resolving the first failed check. Include one similar action that should not match.

#### What you should see

| Example | Diagnosis | Test |
|---|---|---|
| 4688 without arguments | The event exists. Argument capture is separate | [Check both conditions](#36-record-process-creation-and-arguments) |
| 4738 exists but no 5136 | Account events and directory attribute rules differ | [Check the writing DC and selected attribute](#63-ad-object-changes-and-access) |
| 1200 without 1202 | A token can reuse an existing session | [Compare one approved fresh sign-in](#66-ad-fs-sign-in-and-token-auditing) |
| 4662 appears on a DC only | The sample filter deliberately excludes broad directory access | [Read the subscription](#52-forward-windows-events-to-a-collector) |
| DHCP has leases but the Windows input is empty | Daily lease records are files | [Check the file reader](#618-dhcp-lease-and-configuration-logging) |

#### If it goes wrong

| Observation | Next check | Proof to keep |
|---|---|---|
| No source record | Correct role and DC or farm node, new operation, success/failure, winning policy after refresh, object scope, service identity and detail level | Effective setting, scope and timestamp |
| Record existed earlier | Oldest record, retention [time kept], log size and records per hour. Check for clear, full or lost events such as 1102, 1104 or 1101 where applicable | Earliest and latest local time. Do not clear logs |
| Administrator sees it, service does not | Read permissions as the authorized service identity, provider installation and channel name | Actual access error or service log |
| Agent reads, receiver has nothing | Filter, route, offset, output failures, TLS trust and time window | Match on each side of the selected filter |
| Receiver has partial data | XML vs rendered text, truncation, nested Data ordering, encoding and multiline handling | Two sanitized field sets for one record |
| Raw is correct, parsed fields absent | Confirm feed type, parser version and support for this provider and ID | Raw-to-UDM comparison and unfilled fields |
| Parsed event exists, no detection | Test one condition at a time, case, missing IP, target vs principal, time range and exclusions | Positive and negative test results for the exact rule version |

Record **observed**, **missing**, **untested** or **not applicable** per stage. Save counts on the source and receiver separately. To estimate daily size, measure a representative hour of raw bytes and count, then repeat at peak time. Allow for indexing overhead, weekends, scheduled changes and interruption of collection. A lab's rate is not a production sizing result.

Restore temporary filters, inputs and destinations through their owner. Keep primary monitoring active. Recheck a fresh control event after cleanup. Store raw evidence privately with a deletion date. Use a redacted copy for a ticket or a public repository.

#### References

[Microsoft Windows Event Forwarding](https://learn.microsoft.com/en-us/windows/security/operating-system-security/device-management/use-windows-event-forwarding-to-assist-in-intrusion-detection) · [Trace one real record](#56-prove-delivery-from-source-to-detection)

### 8.2a End-to-end delivery proof: marker-based evidence table {#83-end-to-end-delivery-proof-marker-based-evidence-table}

When testing a collection route, use a unique marker to trace one event from source to destination:

| Stage | What to check | Expected result | If missing |
|-------|--------------|-----------------|------------|
| Source record generated | `Get-WinEvent -FilterHashtable @{LogName='Security';Id=4624}` | Event exists locally | Check audit policy, SACL, provider |
| Source → Collector | `wecutil.exe gr <subscription>` | Runtime status = Active | Check subscription status, enrollment |
| Receiver has copy | `Get-WinEvent -ListLog ForwardedEvents` | Raw XML matches source | Check transport, filters, retention |
| Parser extracts fields | SIEM search for target fields | Account, IP, time present | Check parser version, mapping |
| Rule fires | Detection rule fires on test marker | Alert created | Check rule logic, time window, exclusions |

**Proves:** The complete pipeline from source event to detection alert works end-to-end.

**Does not prove:** All events are collected, all fields survive, or all detections fire.

---

### 8.3 Check your work and test yourself

Use one permitted action to show what the records prove. A rule that matches everything cannot distinguish a test from normal activity.

#### Prerequisites

Start with your [first System event](#21-find-your-first-windows-event) or a redacted sample. For directory and federation questions you can reason from the examples without a live server.

#### Steps

1. Select an [investigation idea](../../detections/docs/detections-complete.md). Write down the exact operation, expected computer and source conditions.
2. Keep a private copy of the [lab sheet](https://github.com/ajettesla/infra-handbook/blob/main/02-windows/labs/config/windows-lab-results.csv). Give every stage a result of observed, missing, untested or not applicable.
3. Try a matching action and a near miss. Compare timestamps, provider, identity, result and the raw copy. Mark any field you cannot establish.
4. Use the [three offline examples](../../detections/docs/detections-complete.md) to practice matching accounts, hosts and certificate requests.

#### Questions

1. Two machines show the same Security record number. Does it identify one operation?
2. A custom view shows 12 events. Does saving the view preserve those 12 records?
3. A shell ran and Security contains 4688 with an empty command line. Which control should you check?
4. A directory user changed. The DC logged 4738 but no 5136. Which two extra controls matter?
5. AD FS produced 1200 without 1202. What might explain it?
6. Is Sysmon 1 the same as Security 1?
7. A host sends 20 events per second averaging 1,200 bytes. Can 512 MiB cover a seven-hour outage?
8. The original event exists, the receiver has its XML, and a field is missing in the search. Where do you look first?
9. A 7045 follows a remote login on the same computer. Is that person the installer?

#### What you should see

<details>
<summary>Open the answer key after recording your answers</summary>
<ol>
<li>No. Record numbers are local to a particular log history. Compare computer, channel, provider, time and operation.</li>
<li>No. Save the filtered results as EVTX, reopen them and match a known record.</li>
<li>Check the separate command-line setting. Respect privacy restrictions and inspect a fresh process.</li>
<li>Check Directory Service Changes success on the writing DC and the audit rule for the operator and attribute.</li>
<li>The application may have reused a session. Verify node and audit controls before drawing conclusions.</li>
<li>No. Event numbers require a provider and source.</li>
<li>No. The ideal estimate is 6.21 hours before overhead.</li>
<li>Compare raw XML, expected schema and parser version before changing source policy.</li>
<li>Timing alone is insufficient. Check 4697, the subject session and an approved service deployment record.</li>
</ol>
</details>
#### If it goes wrong

Use [the missing event guide](#82-find-the-first-missing-event) for your first unproven stage. Save the actual result and question that remains. End temporary traces and verify the original state before closing the lab.

#### Finish the investigation

Write one sentence describing what the records establish and one describing what remains unknown. Keep raw files private. Continue with the [investigation guide](../../forensics/docs/forensics-complete.md).

#### Check your understanding of Part 8

- Separate what happened from what you inferred.
- Record the first stage where evidence disappears.
- Close the investigation with the next check and any remaining uncertainty.

**Question.** What makes a result repeatable?

**Answer.** Keep the source, settings, action, time range, comparison, result and cleanup check.

[Back to contents](#contents)

## Silent source detection: a computer stopped sending logs

**Question:** Is a computer still sending logs, or has it gone silent?

**Machine:** The collector or central system, compared against each source by name.

**Turn on:** No new policy — compare what each source has vs. what the collector received.

**Test:** For each source computer, check if its most recent event arrived at the collector.

**Find:**

```powershell
# Run on the collector
foreach ($pc in 'DC01.lab.example','FS01.lab.example') {
    $last = Get-WinEvent -LogName ForwardedEvents -FilterXPath "*[System[Computer='$pc']]" -MaxEvents 1 -ErrorAction SilentlyContinue
    [pscustomobject]@{ Computer = $pc; LastSeen = $last.TimeCreated }
}
```

| Result | Meaning |
|--------|---------|
| Recent LastSeen | Computer is still sending logs |
| Old LastSeen | Check this computer — delivery may have stopped |
| Empty / no results | Check this computer — no events forwarded recently |

An old or empty time means "check this computer", not proof that it stopped. It could be network, subscription expiry, agent stopped, clock skew, or the source simply had no events.

**Steps:**

1. **On the collector**, run the per-computer check above for each source.
2. **If a computer is old or empty**, check: subscription runtime status (`wecutil.exe gr <subscription>`), source enrollment, firewall (5985/5986), and whether the source log was cleared or full (1102, 1104).
3. **Repeat** with a fresh test event after fixing the first gap.

---

## Investigation story: a new admin appeared in a security group

**Scenario:** An alert fires: "A new member was added to the Domain Admins group."

**Step 1: Confirm the alert at the source**

On DC01, search Security for 4728 (member added to global group):

```powershell
Get-WinEvent -FilterHashtable @{
    LogName='Security'
    ProviderName='Microsoft-Windows-Security-Auditing'
    Id=4728
    StartTime=(Get-Date).AddHours(-1)
} | Select-Object TimeCreated,MachineName,Id,RecordId,Message
```

Result: 4728 at 10:15:02 UTC, TargetSid = Domain Admins group, MemberSid = S-1-5-21-...-1107 (user "jdoe").

**Step 2: Identify who made the change**

In the 4728 XML, SubjectUserName = "lab-admin", SubjectLogonId = 0x8a42.

**Step 3: Correlate with the admin's logon**

Search for 4624 with matching SubjectLogonId on DC01:

```powershell
$id = '0x8a42'   # SubjectLogonId from your 4728
Get-WinEvent -FilterHashtable @{
    LogName='Security'
    Id=4624
    StartTime=(Get-Date).AddHours(-8)
} | Where-Object {
    ([xml]$_.ToXml()).Event.EventData.Data |
        Where-Object { $_.Name -eq 'TargetLogonId' -and $_.'#text' -eq $id }
} |
    Select-Object TimeCreated,Id,Message
```

Result: 4624 at 10:14:50 UTC, network logon (Type 3) from 10.10.10.90 (CL01).

**Step 4: Check what the new member can do**

Domain Admins has broad rights. Review group membership before and after:

```powershell
Get-ADGroupMember -Identity "Domain Admins" | Select-Object Name,SID
```

**Step 5: Conclusion**

The records prove: jdoe was added to Domain Admins by lab-admin at 10:15:02 UTC on DC01, following a network logon from CL01 at 10:14:50 UTC.

**What remains unknown:** Whether lab-admin acted alone or under instruction, whether jdoe used the new membership, and whether this was an approved change. Check with the group owner and change ticket system.

---

## Detection examples: four common cases

| Detection | Event ID | What to check | What it does NOT prove |
|-----------|----------|---------------|------------------------|
| Password guessing | 4771 (Kerberos pre-auth failed) or 4625 (logon failed) | Multiple failures from same source, different accounts → possible guessing. Single failure → likely typo. | That an attack succeeded. Check 4624 after failures to confirm compromise. |
| New admin group member | 4728 (global group) or 4732 (local group) | MemberSid added to privileged group. Check operator (SubjectUserName) and whether change was approved. | That the new member abused privileges. Review subsequent 4624/4663 events. |
| New service installed | 7045 (System) or 4697 (Security) | Service name, image path, service account. Compare with approved software inventory. | That the service is malicious. Legitimate software installs also produce 7045. |
| Security log cleared | 1102 (Security log cleared) | Subject who cleared, time, and whether forwarding captured earlier records. | That someone is hiding evidence. Could be legitimate maintenance. Check 1101 (events dropped) and 1104 (log full) too. |

**For each detection:** Confirm at the source first. Then check the collector. Then verify the field survived parsing. Then decide if it's a real incident or a false positive.

**Reference:** [Find the first missing event](#82-find-the-first-missing-event) · [Windows detection cases](../../detections/docs/detections-complete.md) · [Event sequences](../../detections/docs/detections-complete.md)

---

**Next:** You have read through all eight parts. The Glossary defines the key terms used throughout this book. Use it to refresh your memory on any term.

## Glossary

Use these terms when reading an event. The examples refer to the same computer unless stated otherwise.

### Records

| Term | Meaning |
|---|---|
| Event | One record of activity, such as a service starting |
| Log | A collection of records kept over time |
| Provider or publisher | Component that describes and writes events, such as Service Control Manager |
| Channel | Named destination such as System. Many providers may share one |
| Event ID and version | The kind of event and the layout of its fields for a given provider |
| Record ID | Number for one occurrence in that log history. Another computer can use the same number |
| XML | Text format with named elements. It preserves fields the display message can hide |
| EVTX | A Windows event log file, either active or exported |
| ETW and ETL | Event Tracing for Windows records selected activity. A trace session can save an ETL data file |
| UTC | Common time standard. Record the local offset when comparing clocks |
| PID | Number assigned to a running process. It can be reused later |

### Identity and policy

| Term | Meaning |
|---|---|
| AD DS and DC | Active Directory Domain Services stores identities. A domain controller runs that service |
| AD FS | Active Directory Federation Services checks identities and issues tokens [proof for a trusting application] |
| AD CS and CA | Active Directory Certificate Services includes a certificate authority that handles certificate requests |
| OU | Organizational unit, a container for directory objects |
| GPO | Group Policy Object, a collection of settings applied to selected computers or users |
| Audit | Record of a selected action or decision. A policy chooses which outcomes Windows reports |
| Category and subcategory | Broad family and narrower control. Detailed Tracking includes Process Creation |
| SID | Security identifier for an account or group. Names can change |
| DACL | Discretionary access control list. Its entries grant or deny access |
| SACL | System access control list. Its audit entries select operations, users and outcomes to report |
| Inheritance | Passing applicable rules from a container to objects inside it |
| Effective policy | Settings actually applied after local and domain rules take effect |
| Marker | Unique, harmless test text used to locate a specific operation |

### Services and tools

| Term | Meaning |
|---|---|
| DNS and DHCP | DNS resolves a name to a record. DHCP lends an address and network settings to a client |
| Kerberos and NTLM | Kerberos uses tickets for service access. NTLM is an older challenge and response method |
| LDAP | Protocol for looking up or changing directory objects |
| WMI and WinRM | WMI exposes management data. WinRM can carry management requests between machines |
| RDP and NPS | RDP provides remote desktops. Network Policy Server evaluates network access requests |
| IIS and SMB | IIS hosts websites. SMB carries file and printer sharing requests |
| Sysmon | An additional Windows monitoring source with independent event numbers and filters |
| TLS | Protocol protecting network traffic while it travels |
| Forwarder | Program that sends a selected copy of data to a receiver |
| Group Policy refresh | Reapplying the policies that currently cover a computer or user |
| Administrative rights | Permission to manage a machine or specific service. Separate rights can govern log access |

### Collection and evidence

| Term | Meaning |
|---|---|
| Retention | How long evidence remains available |
| Rotation | Moving to a new file or reusing old space as a log fills |
| EPS | Number of events per second |
| WEF and WEC | Windows Event Forwarding sends selected records. Windows Event Collector receives them |
| Subscription | Collector configuration selecting machines, events and delivery settings |
| Agent | Program that reads and sends selected local data |
| SIEM | Security information and event management platform for searching records and evaluating detection rules |
| Parser | Software that converts raw text or XML into fields used by a search tool |
| UDM | Unified Data Model, the common field layout used by Google SecOps |
| Hash | File fingerprint used to compare two copies. Its value needs separate protection |
| Negative control | Similar test action expected to produce no match for the chosen condition |
| Rollback | Returning only the settings changed during your test to their prior values |

### References

[Microsoft event channels](https://learn.microsoft.com/en-us/windows/win32/wes/defining-channels)

## Test status

The examples target Windows Server 2022 and Windows 11. The local Windows check reads a System record twice, runs selected Security checks and reopens an exported event. An automated check also parses the PowerShell examples and uses simulated settings. It does not set domain or federation policy.

| Check | What it establishes |
|---|---|
| [Windows test run](https://github.com/ajettesla/infra-handbook/actions/runs/50804501067) | The read-only examples worked on a hosted Windows runner. The date and runner version are recorded in the job log |
| [Current build history](https://github.com/ajettesla/infra-handbook/actions/workflows/docs.yml) | Latest syntax, book, table, script and publishing checks |
| Separate lab validation required | Real domain changes, federation requests, certificate issuance and delivery through installed agents to a live SIEM |

Record the machine, operating system build, time, policy before and after, expected event, actual record and cleanup result. Mark a check as untested if you have no direct evidence.

[Contents](#contents) · [Windows course map](../../overview/docs/overview-complete.md) · [Investigation workbook](../../labs/docs/labs-complete.md)
