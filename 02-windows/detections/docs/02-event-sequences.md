# Test the joins before writing a multi-event alert

An event sequence is useful only when the identifiers describe the same action. This lab separates a matching sequence from proof of intent. All three examples use invented records. They run without domain access or tenant credentials.

```bash
python 02-windows/detections/scripts/check-sequences.py
```

The [offline exercise](https://github.com/ajettesla/infra-handbook/blob/main/02-windows/detections/scripts/check-sequences.py) runs 43 checks including positive examples, missing stages, wrong identifiers, out-of-order timestamps and a ten-minute boundary. It accepts one already selected candidate chain at a time. It does not search arbitrary streams. Use the repository root with Python 3.10 or later.

## 1. New account, privileged membership and logon

| Step | Source and required fields | Check |
|---|---|---|
| 4720 | Writing DC, TargetSid | Preserve SubjectUserSid separately as the creator |
| 4728 | DC, MemberSid equals created TargetSid. TargetSid identifies the group | Compare group SID to a controlled list. For different group scopes use 4732/4756 |
| 4624 | Destination, TargetUserSid equals member, retain TargetLogonId | Check host, boot period, session type and success |
| 4672 | Same destination, SubjectUserSid and SubjectLogonId | Indicates assigned privileges. Confirm which privileges matter |
| 4688 | Same host and relevant session, creator or applicable target context | Inspect event version and process identity. A child can run under a different identity |

The test uses a fictitious group named `pilot-group`. Do not put a real test user into an administrative group. The [disabled user exercise](../../logging/docs/00-index.md#62-ad-accounts-computers-and-groups) exercises provisioning and membership only. Its lack of a later logon is expected. In a production design allow authenticated event ordering, account for clock uncertainty and require a populated session on the same destination. Compare approval, owner and first observed session before escalating.

## 2. Remote administration

Begin with a type 3 logon and 5140 on the destination. Require the same user SID, host and logon ID. Inspect share and client address. Compare a System 7045 service registration with the installed image and Sysmon 1. Join Sysmon 3 by **ProcessGuid and host**. Check quoting, environment expansion, file identity and service wrapper when matching an image.

Expected offline outcome is **review only**. A 7045 record lacks a dependable link to this particular incoming session. An unrelated installer can run concurrently. Look for Security 4697 with an applicable subject logon, source-side management history, service path and signed deployment record. Sysmon 3 is not enabled by the minimal shell sample. A missing network stage says nothing until coverage is verified.

## 3. Certificate change to later authentication

Compare 5136 on the exact template with its publication and load history. Resolve template DN, OID [object identifier] or internal name to one versioned inventory. Join 4886 and 4887 by issuing CA and request number. The same number can occur on two CAs. Use the CA database to supply the issued serial and actual subject when the event lacks them.

For 4768 confirm successful certificate-based authentication and populated certificate fields. Compare issuer and normalized serial or the same certificate fingerprint. Account for enrollment on behalf of another user. The fixture's `owner` is an already resolved identity. A matching template name and a nearby timestamp do not prove that the change enabled that sign-in. Review [issuance and strong mapping](../../certificates/docs/13-issuance-and-mapping.md).

## Move one signal between languages

Use one **successful addition to a global security group** as the first stage. These are candidate queries for specific schemas. They deliberately omit a real privileged group list. Confirm provider, 4728, group SID, member SID, actor, host and time in a real record. Check the field name and casing in the installed parser first. One matching addition and one 4729 removal make a safe positive and negative test.

### Splunk SPL

```spl
index=winlab earliest=-30m EventCode=4728
| where isnotnull(TargetSid) AND isnotnull(MemberSid)
| table _time Computer SubjectUserSid TargetSid MemberSid
```

This requires named field extraction. If renderXml preserves only raw values, first compare [the raw event](../../logging/docs/00-index.md#56-prove-delivery-from-source-to-detection). Add a managed lookup keyed by the group SID before treating it as a privileged change.

### Microsoft Sentinel KQL

```kusto
SecurityEvent
| where TimeGenerated >= ago(30m) and EventID == 4728
| where isnotempty(MemberSid) and isnotempty(TargetSid)
| project TimeGenerated, Computer, SubjectUserSid, TargetSid, MemberSid
```

SecurityEvent and Defender DeviceEvents have different schemas. Check whether the connector uses WindowsEvent with EventData fields instead.

### CrowdStrike LogScale CQL

```text
EventID=4728
| TargetSid=* MemberSid=*
| groupBy([Computer, TargetSid, MemberSid, SubjectUserSid], function=count())
```

This assumes the input parser extracted these names. Inspect the original events before grouping. A group count alone no longer carries the original sequence.

### Google SecOps YARA-L 2.0

```yaral
rule Lab_Windows_Global_Group_Addition {
  meta:
    author = "Infra handbook"
    description = "Identify the 4728 stage for a lab field check"
    severity = "LOW"
  events:
    $e.metadata.log_type = "WINEVTLOG"
    $e.metadata.product_event_type = "4728"
  condition:
    $e
}
```

Use Test Rule over a bounded lab time. Inspect the mapped group, member and actor separately before adding variables. The rule above tests only the ID and log type. A full chain may require staged searches, reference lists or a query engine that supports the required joins. Never collapse unrelated machine-local logon numbers into one global key.

### Sigma

```yaml
title: Lab global security group member added
status: test
description: Observe one addition before applying the managed group SID list.
logsource:
  product: windows
  service: security
detection:
  selection:
    EventID: 4728
  condition: selection
falsepositives:
  - Approved membership administration
level: low
```

Translate for the destination backend and verify provider and field mappings after conversion. A Sigma selection describes a portable filter. The backend determines execution and correlation support.

### Elastic EQL and ES|QL

For Elastic Common Schema with raw Windows fields use the following starting searches. Confirm event.code is a string and host.name refers to the source.

```text
any where event.code == "4728" and winlog.channel == "Security"
```

```text
FROM logs-*
| WHERE event.code == "4728" AND winlog.channel == "Security"
| KEEP @timestamp, host.name, winlog.event_data.TargetSid, winlog.event_data.MemberSid
| SORT @timestamp ASC
```

## Acceptance record

For each query save engine and schema version, exact inputs, observed count, negative control, missing keys, duplicate behavior and action. Compare the **same** source record in each backend. Keep the exercise in test mode until it can distinguish a group member from the group itself. The Python test validates the join design only. It cannot compile platform rules or prove tenant coverage.

## Sources and next steps

- [Google SecOps YARA-L examples](https://docs.cloud.google.com/chronicle/docs/yara-l/yara-l-2-0-examples)
- [LogScale query syntax](https://library.humio.com/data-analysis/syntax.html)
- [Sigma rule structure](https://sigmahq.io/docs/basics/rules.html)
- [Elastic EQL syntax](https://www.elastic.co/docs/reference/query-languages/eql/eql-syntax)
- [Microsoft SecurityEvent columns](https://learn.microsoft.com/en-us/azure/azure-monitor/reference/queries/securityevent)
- [4768 certificate information](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/event-4768)
- [Windows course map](../../overview/docs/01-course-map.md) · [Windows logging book](../../logging/docs/00-index.md)

