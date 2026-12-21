# How Windows writes logs

**Concept** · Beginner · Server 2022 and Windows 11  
[Course home](README.md) · [Lab status](README.md#test-status) · [Glossary](glossary.md)

A working application can leave several kinds of evidence. Each needs a reader suited to its format.

## Follow one request

```mermaid
flowchart TD
    A["Application or system activity"] --> B["Provider"]
    A --> C["Service text log"]
    B --> D{"Selected destination"}
    D --> E["Event Log channel"]
    D --> F["Trace session"]
    E --> G["Event records on disk"]
    E --> H["Event subscription"]
    F --> I["ETL or live trace"]
    C --> J["File reader"]
    H --> K["Collector"]
    J --> K
    K --> L["Search and alerting"]
```

The branches can operate together. The diagram shows possible paths. A web request can produce an access log line and an application error. A provider may also feed a short trace during troubleshooting.

## Three formats

| Format | Where it comes from | Reader | Common mistake |
|---|---|---|---|
| EVTX | Windows Event Log stores channel records or exports selected records | Event Viewer or Get-WinEvent | Treating an exported copy as a live view |
| ETL | A trace session selects detailed provider activity | A compatible trace reader, sometimes Get-WinEvent with Oldest | Assuming every trace appears in Security |
| Text | A service writes records in its own file format | A file reader configured for that format | Pointing a Windows event subscription at a DHCP file |

An enabled channel can stay empty. A provider may need a policy, a matching object rule and a new operation. A collector can only forward events available to it.

## A request crosses several machines

When a user on CL01 opens a share on FS01, the client can record a program starting. DC01 may issue a ticket. FS01 decides whether the file can be read. Searching only DC01 can miss that decision.

## References

[Microsoft event channels](https://learn.microsoft.com/en-us/windows/win32/wes/defining-channels) · [Microsoft wevtutil commands](https://learn.microsoft.com/en-us/windows-server/administration/windows-commands/wevtutil)

---

**Next** · [1.3 · Channels and file locations](channels.md)
