# What a log records

**Concept** · Beginner · Server 2022 and Windows 11  
[Course home](README.md) · [Lab status](README.md#test-status) · [Glossary](glossary.md)

A log works like a visitor book. One line records one visit. An empty line tells you very little if nobody was at the desk.

In Windows, an **event** [one reported occurrence] might describe a program starting or a sign-in failing. A **record** [the saved details of an event] is what you can read later. People often call the saved record an event too.

## One action can leave several records

A **service** [program that runs in the background] can do work after you close its window. The Print Spooler service manages jobs waiting to print.

| Question | Who could answer it? | What the answer leaves open |
|---|---|---|
| Did the program send my document? | The program on my laptop | The printer may be offline |
| Did the printing service start? | Windows on the machine running that service | It may have started with no jobs waiting |
| Did the job enter the queue [list of waiting jobs]? | The machine managing that queue | A later error could still stop the print |
| Did paper reach the tray? | The device or someone at the printer | The user may still have the wrong document |

These are possible observations. Each component [part of the system] decides what it can report. Windows does not keep a recording of everything you do.

## Read this one record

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

## How an empty search can mislead you

| What happened | What you would see |
|---|---|
| The service already ran all morning | No new start record at 10:15 |
| The job went to a different computer | PC01 may have no record of that job |
| Reporting for this action was off | The action can succeed without a record |
| New entries replaced older ones | Today's log may no longer contain yesterday's entry |
| You searched only for errors | A normal state change may disappear from your results |

**Check yourself.** If another service generates 7036, which number should change within this same System log? The record ID. Keep the machine, channel and time alongside it.

---

**Next** · [1.2 · How Windows writes logs](event-path.md)
