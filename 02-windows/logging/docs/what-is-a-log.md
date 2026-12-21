# What a log records

**Concept** · Beginner · Server 2022 and Windows 11  
[Course home](README.md) · [Lab status](README.md#test-status) · [Glossary](glossary.md)

A log is a history of things a computer noticed. One entry in that history is an event.

## A print job goes missing

You select Print at 10:15. No paper comes out. Did the laptop send the job? Did the print server accept it? Did the printer finish it?

Each machine can describe only its part. A laptop can report a connection problem. A server can record a job reaching its queue. Neither observation alone proves paper reached the tray.

## Read an example before opening any tools

This is an invented display of one System record.

```text
TimeCreated   10:15:02
MachineName   PC01
LogName       System
ProviderName  Service Control Manager
Id            7036
RecordId      812
Message       The Print Spooler service entered the running state.
```

The **provider** [component writing the event] observed a service state. The **channel** [named destination] is System. ID 7036 describes the kind of observation. Record 812 identifies this entry within this log history.

A second service could generate another 7036. The next record may have a different number. This example says nothing about a particular print job. Event availability varies by Windows build.

## Three reasons to keep records

| Question | Useful evidence | What remains unknown |
|---|---|---|
| Did a service restart? | Service state and failure history around that time | Which person requested it, if anyone |
| Did Windows accept a sign-in? | A successful logon on the receiving computer | Whether an application granted access |
| Was a file read? | Matching audited access on the file host | Whether data left the network |

An empty search can mean the action never happened. The wrong computer, missing recording settings, an overwritten log or an overly narrow filter can look identical.

## References

[Microsoft event channels](https://learn.microsoft.com/en-us/windows/win32/wes/defining-channels)

---

**Next** · [1.2 · How Windows writes logs](event-path.md)
