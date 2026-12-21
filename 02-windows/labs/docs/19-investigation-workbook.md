# Investigation workbook

[Investigation guide](../../forensics/docs/01-evidence.md) · [Sequence tests](../../detections/docs/02-event-sequences.md)

> **Status:** draft · **Last tested:** pending Windows lab · **Applies to:** Windows Server 2022 and Windows 11

## Goal

Test a complete workflow from an authorized action to its local event, collected copy and detection.

## Prerequisites

- Use the earlier chapters to prepare the machines required by each selected exercise.
- [Windows lab overview](../../overview/docs/00-index.md) and [Additional server roles and cloud identity](../../server-roles/docs/18-server-roles.md).

## Steps

These are repeatable lab plans, not recorded experimental results. Work through one row at a time. Do not mark an exercise passed until the evidence supports it. If a component is unavailable, record that as an untested dependency.

### 1. Keep a lab notebook

Copy this block into a new Markdown note for each experiment.

```text
Test ID and UTC start/end
OS edition, revision and role on each machine
Operator SID, test user SID, computer name and source IP
Expected decision and machine making it
Original policy, channel state and additional audit entry
Single configuration change and effective verification
Positive action and comparison action
Original event channel, provider, ID, version, record number
Important raw XML fields and missing fields
Collector, route, destination and timestamps
Rule result, competing explanation and follow-up evidence
Cleanup, restored settings and remaining items
```

Use unique marker values without real passwords or customer identifiers. Retain sensitive raw evidence separately with access controls.

### 2. Exercise sequence

| Exercise | Action | Evidence needed before proceeding |
|---|---|---|
| A · Inventory | Compare one local and one elevated shell on CL01. | Same or different SID, integrity and privileges explained. |
| B · Boot | Save work and restart the guest. | Boot time, startup service, last clean restart requester if recorded. |
| C · Storage | Extend only a new lab volume. | Before/after disk, partition and file sizes. Hash unchanged. |
| D · Process | Enable 4688 then separately command-line inclusion. | Show a process record and demonstrate field presence. Respect existing policy. |
| E · Registry | Change SampleLevel with a targeted audit entry. | Security 4657 with path, account, old and new values. |
| F · Automation | Run ChannelHealth manually then via Task Scheduler. | 4698 if configured, task instance completion and fresh CSV with intended identity. |
| G · Network | Obtain a lease and resolve a DC locator record. | DHCP server address, lease interval, DNS server and SRV target. |
| H · AD | Create a test user, groups and membership. | Actor and member SIDs, scope, writing DC and effective user token. |
| I · Directory auditing | Change the test user's description once. | 5136 attribute, previous and new values when available, one logical change counted. |
| J · Share | Read, then try writing a new file as the read group. | Separate authentication, share check and any file check. |
| K · Management | Query CIM from approved and unauthorized users. | Client, transport, namespace and actual result. Record absent events honestly. |
| L · Federation and PKI | Issue a test certificate, then sign into a configured relying application. | Distinct CA request ID, AD FS activity and application session. No invented link between unrelated certificates. |
| M · Collection | Deliver five individually marked commands. | Count per marker at source, collector and each SIEM. |
| N · Recovery | Restore a known file to an alternate folder. | Hash, ACL, normal-user access and measured recovery duration. |

### 3. Worked case 1 · Priya can read but cannot save

Assume FS01's share DACL grants Read while its NTFS DACL grants Modify through an additional group. Priya successfully reads a report and then tries to save a new file. Her editor reports Access denied.

1. Confirm `whoami /all` on CL01 in the actual user session. Compare `Get-SmbConnection`. The server may be using credentials established earlier.
2. Resolve the exact file server name and inspect `klist`. A cached CIFS ticket can explain no fresh 4769. Look for a 4624 type 3 at the beginning of the server session, not necessarily at the instant of the save.
3. On FS01 inspect `Get-SmbShareAccess Reports`. Read allows the first operation. Creation requires additional rights. A failed 5145 with the relative path and requested access can indicate the share denied a new operation before NTFS saw it.
4. Compare the NTFS Effective Access and the file SACL. No denied file system record is required for a request stopped at the share. Conversely, a share check can succeed while NTFS blocks the create. A 4656 failure under matching auditing can help there.
5. Decide whether the observed denial is intended. For the read-only exercise, it is. Changing permissions to “fix” this would break the requirement. If a writer role is approved, grant a separate group the required rights at both layers and test it independently.

### 4. Worked case 2 · ADFS 1203 is missing

Start with an actual failed credential check. A failed application authorization after a valid login is a separate case. Identify the farm node handling the request and confirm the time window against the proxy and RP. Check AD FS/Admin and Security separately. Verify Generate security audits, Application Generated failure auditing, the Federation Service failure checkbox and the audit level. Confirm a policy refresh preserved the settings.

If the raw Security record exists, export a single XML sample. Find the same computer, event time and provider in the receiver. A source XPath limited to Microsoft-Windows-Security-Auditing can exclude AD FS audit records in the same Security channel. Check whether the parser populated person and source IP fields before grouping. If a trusted proxy is the observed source, avoid a rule that treats the proxy as one person or device.

### 5. Worked case 3 · Write detection acceptance criteria

For a proposed rule that counts at least ten failed validations for the same account and source in ten minutes, use **synthetic rows** to check grouping without repeated sign-in failures. These are test expectations rather than recommended universal thresholds.

| Input within one evaluation interval | Expected interpretation |
|---|---|
| Nine distinct 1203 requests for Priya from 192.0.2.10 | Below the stated threshold |
| Ten distinct matching requests | One qualifying group if the fields are trusted |
| Nine requests plus a second copy of the ninth | Should remain nine after source duplicate handling |
| Ten names with one failure each from a single source | Different pattern. Review a separate many-user rule. |
| Ten failures with blank source | Data quality case. Do not group unknown sources into one artificial address. |
| Ten failures from one proxy for unrelated clients | Validate forwarded origin before attributing the cluster |
| Ten events spanning more than ten minutes with no qualifying ten-minute interval | Should not qualify under a rolling ten-minute design |

Decide whether the engine uses fixed or overlapping intervals. Test boundary times explicitly. Record how a retry, duplicated delivery, same name in a second domain and clock skew affect grouping. A legitimate password change can produce repeated failures from a stale job. Compare user agent, endpoint, caller, successful follow-up, service owner and previous behavior. Map only verified fields to YARA-L or SPL.

### 6. Worked case 4 · One DC edit, two records

A prior description “Support” becomes “Support East”. Two 5136 records may describe a value removed and a value added. Inspect the same DC, target ObjectGUID, attribute, actor and operation correlation value. Retain both rows as evidence. Report one logical modification if the identifiers support that interpretation. When correlation values are absent, mark time-based grouping as an inference [a conclusion drawn from incomplete evidence]. A second edit inside the same second could otherwise be merged incorrectly.

### 7. Worked case 5 · Collection delay with an outlier

A source says 10:00:00.800 UTC. Google ingestion says 10:00:02.100 UTC. The measured delay is 1.300 seconds. A Splunk index time stored as 10:00:00 would yield −0.800 seconds using the fractional source time. This is compatible with second precision. A delay of minus two hours needs an entirely different investigation. Compare raw timestamp, parser time zone, NTP, historical imports and the host clock. Preserve negative values in a separate quality report.

For each host, route and channel report count, minimum, median, p95 [the delay at or below which about 95 percent of observations fall] and maximum. Include the sample window. If a collector loses the slowest records, the surviving p95 can improve while reliability worsens. Reconcile expected marker counts before drawing a performance conclusion.

### 8. Completion standard

Keep one positive sample, one control case and one failure explanation for every deployed detection. A missing field is a finding. Distinguish “absent on the source”, “received but unparsed”, “parsed differently”, “visible in search but outside rule conditions” and “detected but not turned into a case”. Store configuration proof alongside the expected event. The same event ID on a different provider or host can mean a different decision.

## Verify

Keep a positive result, a comparison case and an explanation for missing fields. Document any untested dependency.

## Troubleshooting

| Symptom | Likely cause | Fix |
|---|---|---|
| A count exceeds the number of actions | Duplicates or paired changes | Compare source records and operation identifiers before grouping. |
| A delay is negative | Clock offset or timestamp precision | Compare UTC values, fractional seconds and source time synchronization. |

## References

- Continue with [Windows overview](../../overview/docs/00-index.md).
- [4624(S) An account was successfully logged on. - Windows 10](https://learn.microsoft.com/en-us/previous-versions/windows/it-pro/windows-10/security/threat-protection/auditing/event-4624) · Microsoft archive
- [4769(S, F) A Kerberos service ticket was requested. - Windows 10](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/event-4769) · Microsoft
- [5136(S) A directory service object was modified. - Windows 10](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/event-5136) · Microsoft
- [5145(S, F) A network share object was checked to see whether client can be granted desired access. - Windows 10](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/event-5145) · Microsoft
- [Troubleshoot Active Directory Federation Services with events and logging](https://learn.microsoft.com/en-us/windows-server/identity/ad-fs/troubleshooting/ad-fs-tshoot-logging) · Microsoft
- [Collect Microsoft Windows Event logs | Google Security Operations | Google Cloud Documentation](https://docs.cloud.google.com/chronicle/docs/ingestion/default-parsers/winevtlog) · docs.cloud.google.com
