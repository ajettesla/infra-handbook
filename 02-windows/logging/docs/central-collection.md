# Why collect centrally

**Concept** · Beginner · Server 2022 and Windows 11  
[Course home](README.md) · [Lab status](README.md#test-status) · [Glossary](glossary.md)

A local log answers questions about one computer. A central copy lets you compare several computers after a machine disconnects.

## One request, three decisions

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

## Choose one route

| Path | One initial source | Verify first |
|---|---|---|
| Windows Event Forwarding (WEF) | Domain computer forwards events to WEC01. Agent reads ForwardedEvents there | Subscription status, original computer and XML at WEC01 |
| Bindplane | Agent reads the local event channel or dedicated text file input | Applied configuration, read access, selected record, exported body |
| Splunk Universal Forwarder (UF) | One enabled input per intended source | Active input, receiving index, timestamp, complete raw event |

Start with one path per destination to prevent duplicates. A second path with a separate index is useful for comparison. Save the source host, service account, collection start, query version and clock offset. Never send diagnostic data, passwords, tokens, full transcripts or private keys to a general lab index.

A subscription selects events. An agent reads and transports them. A parser extracts fields. A detection checks a condition. Each can succeed while the following stage fails. Collect the same marker at each boundary when testing.

[Windows forwarding](wef.md) · [Bindplane](bindplane.md) · [Splunk](splunk.md) · [Google SecOps](google-secops.md)

## References

[Microsoft Windows Event Forwarding](https://learn.microsoft.com/en-us/windows/security/operating-system-security/device-management/use-windows-event-forwarding-to-assist-in-intrusion-detection)

---

**Next** · [5.2 · Forward Windows events to a collector](wef.md)
