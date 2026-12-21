# Read the parts of one event

**Concept** · Beginner · Server 2022 and Windows 11  
[Course home](README.md) · [Lab status](README.md#test-status) · [Glossary](glossary.md)

The header identifies the record. The data describes the operation. The message is a readable rendering of those fields.

## A short XML example

XML [text organized by named tags] exposes the fields behind the message. This shortened example uses invented values.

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
    <Data Name="TargetUserName">priya</Data>
    <Data Name="TargetLogonId">0x85a</Data>
    <Data Name="LogonType">3</Data>
  </EventData>
</Event>
```

| Question | Evidence | Meaning |
|---|---|---|
| Where and when? | Computer and SystemTime | FS01 at 10:15:02 UTC. The Z marks UTC |
| What happened? | Provider, EventID and Version | This provider's 4624 describes a successful logon. Version 2 identifies the field layout |
| Which copy? | Channel and EventRecordID | Record 812 in this Security log history. A forwarded copy may have another record number |
| Who signed in? | TargetUserName | The target account is priya. The caller can be a service |
| What kind of session? | LogonType and TargetLogonId | Type 3 is a network logon. The local session number is meaningful on this host during this boot |

This record alone cannot prove a particular file was read. A second event must establish the operation. Some providers use UserData or repeat unnamed fields. A parser [program that extracts fields] must support the actual layout.

[Full field reference](20-source-inventory.md) · [Follow a session across records](15-event-xml.md)

## References

[Microsoft 4624 fields](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/event-4624)

---

**Next** · [2.1 · Find your first Windows event](04-event-logs.md)
