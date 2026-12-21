# Read the parts of one event

**Concept** · Beginner · Server 2022 and Windows 11  
[Course home](README.md) · [Lab status](README.md#test-status) · [Glossary](glossary.md)

Here is a second example. A user named Priya connects to a computer named FS01 over a network. Windows accepts the sign-in. A **logon session** [local context Windows creates for an accepted sign-in] now exists on FS01.

The **header** [common information about the record] tells us where and when. The **event data** [details specific to this event type] identifies the account and kind of session. A reader combines values with message text to display a description.

## A shortened Security record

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

## Read from the outside in

| Field | Value in this example | What you can say |
|---|---|---|
| Computer and Channel | FS01, Security | The destination computer reported the sign-in |
| Provider and EventID | Microsoft-Windows-Security-Auditing, 4624 | This provider reports a successful logon |
| Version | 2 | Describes this event's field layout. Windows versions can use different layouts |
| TimeCreated | 10:15:02Z | Z indicates UTC [shared time standard]. A viewer can show local time |
| EventRecordID | 812 | One entry in FS01's Security log history. PC01's System record 812 is unrelated |
| SubjectUserName | FS01`$` | In this example a computer account reported the logon. The subject can also be absent |
| TargetUserName | priya | The account receiving the new session |
| LogonType | 3 | Network logon. This alone does not establish a desktop session |
| TargetLogonId | 0x85a | Local session identifier. Match on this computer during the same boot |
| IpAddress | 192.0.2.27 | Reported network address. Some methods leave it blank or show an intermediate machine |

Account names do not uniquely identify people. A **SID** [security identifier for an account or group] can distinguish two accounts with the same name. Where available, record the account domain [administrative group of accounts and machines] and SID too.

## Fields that may appear in other records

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

---

**Next** · [2.1 · Find your first Windows event](04-event-logs.md)
