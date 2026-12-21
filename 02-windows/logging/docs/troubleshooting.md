# Find the first missing event

**How-to** · Intermediate · Server 2022 and Windows 11  
[Course home](README.md) · [Lab status](README.md#test-status) · [Glossary](glossary.md)

When an alert is missing, start at the source. Check each copy in order and stop at the first difference.

## Prerequisites

Use an approved test identity, an action time, a host, a known result and access to the intended receiver. Record the time zone. Never clear logs to simplify the search.

## Steps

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

## What you should see

| Example | Diagnosis | Test |
|---|---|---|
| 4688 without arguments | The event exists. Argument capture is separate | [Check both conditions](process-creation.md) |
| 4738 exists but no 5136 | Account events and directory attribute rules differ | [Check the writing DC and selected attribute](03-directory-objects.md) |
| 1200 without 1202 | A token can reuse an existing session | [Compare one approved fresh sign-in](05-adfs-auditing.md) |
| 4662 appears on a DC only | The sample filter deliberately excludes broad directory access | [Read the subscription](wef.md) |
| DHCP has leases but the Windows input is empty | Daily lease records are files | [Check the file reader](dhcp.md) |

## If it goes wrong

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

## References

[Microsoft Windows Event Forwarding](https://learn.microsoft.com/en-us/windows/security/operating-system-security/device-management/use-windows-event-forwarding-to-assist-in-intrusion-detection) · [Trace one real record](08-delivery.md)

---

**Next** · [8.3 · Check your work and test yourself](self-test.md)
