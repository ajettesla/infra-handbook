# How Windows groups events

**Concept** · Beginner · Server 2022 and Windows 11  
[Course home](README.md) · [Lab status](README.md#test-status) · [Glossary](glossary.md)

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

## The five entries under Windows Logs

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

## Level, keywords and audit outcome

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

## Where the files live

`%SystemRoot%` means the Windows installation folder, often `C:\Windows`. A typical location for System is `%SystemRoot%\System32\winevt\Logs\System.evtx`. Administrators can change the path. The channel properties show the actual location.

A folder, a named channel and an exported file are different things. Opening yesterday's saved copy will never show today's new entries.

**Check yourself.** A filter keeps only Error events. Will it find every unsuccessful sign-in? No. Inspect the audit outcome and event type in Security.

**Microsoft reading** · [Channel types](https://learn.microsoft.com/en-us/windows/win32/wes/defining-channels) · [Standard levels](https://learn.microsoft.com/en-us/dotnet/api/system.diagnostics.eventing.reader.standardeventlevel) · [Event fields and flags](https://learn.microsoft.com/en-us/windows/win32/api/evntprov/ns-evntprov-event_descriptor)

---

**Next** · [1.4 · Read the parts of one event](event-fields.md)
