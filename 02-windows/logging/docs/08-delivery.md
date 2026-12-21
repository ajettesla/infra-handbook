# Prove delivery from the source to a detection

Start with one question. Did the operator change the description of the **specific disabled test account**? Keep the marker from [the 5136 exercise](03-directory-objects.md). Use its time and value to distinguish your change from other directory writes. For federation choose one [AD FS request](05-adfs-auditing.md) and retain its time, computer and Activity ID. Keep original evidence in a private location. A folder of screenshots cannot establish that all fields survived collection.

## 1. Verify the source independently

| Run on the computer doing the work | Interpret the output |
|---|---|
| `auditpol.exe /list /subcategory:* /v` | Available names and GUIDs [unique identifiers]. Listing a name says nothing about its current state |
| `auditpol.exe /get /category:*` | Computer's current settings. Recheck the exact subcategory after policy refresh |
| `gpresult.exe /scope computer /h "$out\GPOReport.html"` | Applied computer policies, filtering and winning settings. Use a new filename on each run |
| `Get-WinEvent -ListLog * -Force` and `wevtutil.exe el` | Registered channels, including hidden ones with Force. A missing role differs from a disabled channel |
| `Get-WinEvent -ListProvider *` | Installed publishers. On a busy host narrow to `Get-WinEvent -ListProvider '*Security-Auditing*'` and inspect LogLinks and Events |
| `Get-WinEvent -ListLog '*WMI*' -Force` and `Get-WinEvent -ListLog '*NTLM*' -Force` | Exact local names, enabled state, record count and capacity |
| `wevtutil.exe gl Security` then `wevtutil.exe gli Security` | Configuration and access, followed by runtime information. Compare the oldest surviving record with the test time |

On DC01, in the same session as the [baseline](01-log-types.md) and object exercise, use the following. It deliberately requires your unique marker. Confirm the XML contains the expected DN [directory object path] and actor before exporting. Reproduce a new action if the collector started later.

```powershell
if ($marker -notmatch '^LAB-AUDIT-[0-9a-f]{32}$') { throw 'Use the value from the description lab.' }
$q = @{
    LogName='Security'
    ProviderName='Microsoft-Windows-Security-Auditing'
    Id=5136
    StartTime=(Get-Date).AddMinutes(-20)
}
$hit = Get-WinEvent -FilterHashtable $q -ErrorAction Stop |
    Where-Object { $_.ToXml().Contains($marker) } | Select-Object -First 1
if (!$hit) { throw 'No marker here. Verify the writing DC, object rule and time.' }
$hit | Select-Object MachineName,LogName,ProviderName,RecordId,Id,Version,TimeCreated
[xml]$eventXml = $hit.ToXml()
$eventXml.Event.EventData.Data | Select-Object Name,InnerText
$save = @{
    LogName=$hit.LogName
    EventId=$hit.Id
    RecordId=$hit.RecordId
    Provider=$hit.ProviderName
    OutputDirectory=$out
}
& '.\02-windows\logging\scripts\Export-LabEvent.ps1' @save -WhatIf
```

Remove `-WhatIf` after checking folder access. [Export-LabEvent.ps1](https://github.com/ajettesla/infra-handbook/blob/main/02-windows/logging/scripts/Export-LabEvent.ps1) looks up the record locally by log, record number and ID and checks the provider. For another row in the [event table](19-logging-matrix.md) select one fresh `$hit` from that host's normal event channel and rerun the assignment to `$save`. Use the exact local record number. It may be different on a collector. After clearing or replacement of a log, numbers can be reused. Check the timestamp and content. A text record needs the original line and its header. A diagnostic trace needs its native reader.

### Compare two XML shapes

These are **invented teaching excerpts** with selected fields. They are not captures, complete schemas or evidence of a test. Verify spelling, version, named and unnamed fields on the actual host. See [event XML](15-event-xml.md) for more examples.

```xml
<Event xmlns="http://schemas.microsoft.com/win/2004/08/events/event">
  <System>
    <Provider Name="Microsoft-Windows-Security-Auditing"/>
    <EventID>5136</EventID><Version>0</Version>
    <TimeCreated SystemTime="2026-01-02T09:15:04.000Z"/>
    <EventRecordID>41001</EventRecordID><Channel>Security</Channel>
    <Computer>DC01.lab.example</Computer>
  </System>
  <EventData>
    <Data Name="SubjectUserName">lab-operator</Data>
    <Data Name="ObjectDN">CN=audit-12345678,OU=Lab,DC=lab,DC=example</Data>
    <Data Name="ObjectClass">user</Data>
    <Data Name="AttributeLDAPDisplayName">description</Data>
    <Data Name="AttributeValue">LAB-AUDIT-0123456789abcdef0123456789abcdef</Data>
    <Data Name="OperationType">%%14674</Data>
  </EventData>
</Event>
```

```xml
<Event xmlns="http://schemas.microsoft.com/win/2004/08/events/event">
  <System>
    <Provider Name="AD FS Auditing"/><EventID>1203</EventID>
    <Channel>Security</Channel><Computer>ADFS01.lab.example</Computer>
  </System>
  <EventData>
    <Data>example context</Data>
    <Data>&lt;AuditBase&gt;&lt;ContextComponents&gt;&lt;Component&gt;&lt;UserId&gt;user@lab.example&lt;/UserId&gt;&lt;/Component&gt;&lt;/ContextComponents&gt;&lt;/AuditBase&gt;</Data>
  </EventData>
</Event>
```

5136 can have a pair of value records with the same operation identifier. Review both changes and the restoration. For 1203 a second unnamed Data field may contain escaped XML [markup stored inside text]. Preserve ordering. Parsing all Data entries into a dictionary by name alone can lose this detail. Verify the actual XML and rendered message on an approved record. Require the correct provider as well as ID. A failed credential check need not involve a failed token issuance.

## 2. Choose a collection path

| Path | One initial source | Verify first |
|---|---|---|
| Windows Event Forwarding (WEF) | Domain computer forwards events to WEC01. Agent reads ForwardedEvents there | Subscription status, original computer and XML at WEC01 |
| Bindplane | Agent reads the local event channel or dedicated text file input | Applied configuration, read access, selected record, exported body |
| Splunk Universal Forwarder (UF) | One enabled input per intended source | Active input, receiving index, timestamp, complete raw event |

Start with one path per destination to prevent duplicates. A second path with a separate index is useful for comparison. Save the source host, service account, collection start, query version and clock offset. Never send diagnostic data, passwords, tokens, full transcripts or private keys to a general lab index.

### WEF and collector status

1. Use [the domain setup](../../collection/docs/16-sysmon-and-forwarding.md) for WinRM, domain trust and limited reader permissions. On WEC01 run `wecutil.exe qc` for initial setup. Create **source computer initiated** subscriptions LabDC and LabADFS in Event Viewer → Subscriptions. Give each only the appropriate computer group and set Forwarded Events as destination.
2. Under Select Events → XML → Edit query manually paste the [DC QueryList](https://github.com/ajettesla/infra-handbook/blob/main/02-windows/logging/config/wef-dc.xml) or [AD FS QueryList](https://github.com/ajettesla/infra-handbook/blob/main/02-windows/logging/config/wef-adfs.xml). These files contain selectors only. The DC list intentionally omits broad 4662 reads. The federation list selects 1200–1207 in Security and critical, error and warning records from AD FS/Admin. Add 1210 explicitly to the Security clause if needed.
3. Set **Computer Configuration → Policies → Administrative Templates → Windows Components → Event Forwarding → Configure target Subscription Manager** on the source computer group. For a trusted Kerberos lab use `Server=http://WEC01.lab.example:5985/wsman/SubscriptionManager/WEC,Refresh=60`. Limit the listener and firewall to intended hosts. Follow the separate certificate and HTTPS configuration for other trust boundaries.
4. On each source check NETWORK SERVICE's effective read access to the selected log, leaving existing rights in place. On a DC consider the domain-wide scope of built-in groups. Use a scoped change authorized for the source, never broad administrative rights. A successful administrative query does not establish agent access.
5. Refresh computer policy, check activation and then repeat the lab change. Inspect forwarding and collector channels discovered below. The refresh interval controls subscription checks. Delivery can take longer.

```powershell
# On a source
gpupdate.exe /target:computer
Get-WinEvent -ListLog '*Forward*' -Force | Select-Object LogName,IsEnabled,RecordCount
$xml = Get-Content '.\02-windows\logging\config\wef-dc.xml' -Raw
Get-WinEvent -FilterXml ([xml]$xml) -MaxEvents 5
# On WEC01
wecutil.exe es
wecutil.exe gs LabDC
wecutil.exe gr LabDC
wecutil.exe gr LabADFS
Get-WinEvent -ListLog '*EventCollector*' -Force
Get-WinEvent -FilterHashtable @{
    LogName='ForwardedEvents'
    Id=5136,1203
    StartTime=(Get-Date).AddMinutes(-20)
} | Select-Object TimeCreated,MachineName,ProviderName,Id,RecordId
```

Run the local filter with the matching role's filename. On the collector compare `.ToXml()` for the same marker and original computer. A local hit outside the subscription is expected to stay local. A source absent from runtime status needs enrollment or transport checks before downstream work.

### Bindplane

On a Windows agent create **Windows Events** in a lab configuration. The UI can differ by agent and source version. Confirm which version was applied on the host.

1. For a first narrow test use **XML** mode and paste the matching QueryList above. Alternatively choose **Channels**, select only intended channels and enter exact names under **Custom Channels**. On WEC01 select `ForwardedEvents`. A source Security selector cannot be reused unchanged against ForwardedEvents.
2. Use streaming and **Start At → end** for fresh tests. Keep **Enable File Offset Storage** on. Start At controls a first read. A saved position controls a resumed read. Avoid resetting production offsets. Look for channel-open warnings when **Ignore Channel Errors** is on.
3. Set **Raw Logs** on to preserve the XML body for an XML-compatible destination. If an integration requires a rendered message, compare **Suppress Rendering Info** on and off in an isolated copy. Changing representation can change parsing. Confirm the expected log type and payload requirements at the destination before rolling out.
4. Apply to one agent. Inspect status, source warnings, dropped records, processor filters, route conditions and destination errors. Compare a fresh event before and after the processing steps. An agent heartbeat confirms connectivity only.
5. For DHCP use a **file** source pointed at the actual `DhcpSrvLog-*.log` files. Keep file path and hostname. Verify header, encoding, date, timezone and rotation before selecting a DHCP parser. Use separate sources for IIS W3C and firewall text. Never label arbitrary text as Windows event XML.

### Splunk UF

Review the [disabled input samples](https://github.com/ajettesla/infra-handbook/blob/main/02-windows/logging/config/inputs.conf). Prepare the receiving index `winlab` and approved forwarding route first. Copy only required sections into a managed lab app under `etc\apps\lab_windows\local\inputs.conf`. Set `disabled = 0` there. The existing [forwarding guide](../../collection/docs/16-sysmon-and-forwarding.md) already has a Security input. Keep one owner and check its effective settings. Restrict initial collection to a lab host. The sample Security stanza reads the full channel.

```powershell
$uf = "$env:ProgramFiles\SplunkUniversalForwarder\bin\splunk.exe"
& $uf btool inputs list --debug
& $uf list forward-server
```

Use the installed version's controlled configuration reload or restart procedure. Check `splunkd.log`, index routing and `renderXml = true`. Search across sourcetypes first. Replace the marker with the exact value printed in your exercise. The regular expressions below only help inspect this XML format when the expected event fields are absent.

```spl
index=winlab earliest=-30m "LAB-AUDIT-0123456789abcdef0123456789abcdef"
| rex field=_raw "<EventID[^>]*>(?<eid>\d+)</EventID>"
| rex field=_raw "<Computer>(?<source_computer>[^<]+)</Computer>"
| eval event_id=coalesce(EventCode,eid)
| where event_id=5136
| table _time _indextime host source sourcetype source_computer event_id _raw
```

Open one raw record. Compare the closing Event tag, named values and record number. A missing tail suggests checking message size limits or line breaking at the parsing component. Check indexed time and event time separately. For DHCP confirm `index=winlab sourcetype="lab:dhcp:ipv4"` shows the known lease record. The example uses a custom sourcetype and supplies no automatic field extractions.

## 3. Check Google SecOps before writing a rule

UDM [Unified Data Model] is Google's shared event format. Start from the original event in the ingestion view. Match the actual source, log type, parser version, provider, computer and UTC time. Compare the same event in UDM. `WINEVTLOG` and `WINEVTLOG_XML` have different documentation. Confirm the **installed** parser and version. An XML body alone cannot tell you the right feed type.

| Source evidence | Documented WINEVTLOG behavior to check | Consequence for a rule |
|---|---|---|
| AD FS Auditing 1203 | `metadata.event_type = USER_LOGIN`, `security_result.action = FAIL`. Computer → `target.hostname`. Nested UserId can produce `target.user.userid` plus domain or email. RelyingParty can populate `target.application` | Do not assume a populated client IP or use the federation server as attacker IP. Confirm username format and proxy path |
| Security 5136 | SubjectUserName → `principal.user.userid`, subject SID → `principal.user.windows_sid`. For groups check `GROUP_MODIFICATION` and `target.group.group_display_name`. Other classes can produce `USER_RESOURCE_UPDATE_CONTENT` | A group-only filter misses the description exercise. Check `about.labels` for attribute and operation identifiers. Compare the actual XML parser mapping separately |
| 5136 value | For membership changes check `target.user.user_display_name`. Other values can map to `target.resource.name` | A restored value is another change. Compare operation, target and marker before counting |
| Other event IDs or files | Start with source-specific documentation. Verify `metadata.log_type`, `metadata.product_event_type`, `metadata.event_timestamp` and populated principal, target and outcome fields | Mark unavailable fields explicitly. Raw-only fields need a parser change or another source before writing a rule against them |

Use a time-bounded UDM search. Adjust the log type and confirmed product event code to match the inspected record.

```text
metadata.log_type = "WINEVTLOG"
metadata.product_event_type = "1203"
```

After validating the mapping, test this **single-event lab rule** in a non-alerting test. It counts no attempts and makes no claim of an attack. Use the actual host value and keep the rule out of production paging.

```yaral
rule Lab_ADFS_Credential_Failure {
  meta:
    author = "Infra handbook"
    description = "Validate a mapped credential failure on the lab federation server"
    severity = "LOW"
  events:
    $e.metadata.log_type = "WINEVTLOG"
    $e.metadata.product_event_type = "1203"
    $e.metadata.event_type = "USER_LOGIN"
    $e.security_result.action = "FAIL"
    $e.target.hostname = "ADFS01.lab.example" nocase
  condition:
    $e
}
```

Test against an existing permitted failure, a 1202 success and a 364 service error. Only the first should match. If the raw failure is present but no match occurs, add one field at a time to the search until you find the difference. Verify the host format and whether the user is on the target or principal side. For a repeated-failure detection count distinct requests in a chosen window, compare normal retries and proxy addresses, and add grouping only after confirming the relevant fields. A single 1203 does not establish password spraying.

## 4. Find the first missing copy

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

- [Windows Event Forwarding design and subscriptions](https://learn.microsoft.com/en-us/windows/security/operating-system-security/device-management/use-windows-event-forwarding-to-assist-in-intrusion-detection)
- [Get-WinEvent queries](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.diagnostics/get-winevent)
- [Windows Events source in Bindplane](https://docs.bindplane.com/integrations/sources/windows-events)
- [Splunk inputs.conf reference](https://help.splunk.com/en/splunk-enterprise/administer/admin-manual/10.0/configuration-file-reference/10.0.11-configuration-file-reference/inputs.conf)
- [Google WINEVTLOG field mappings](https://docs.cloud.google.com/chronicle/docs/ingestion/default-parsers/winevtlog) and [WINEVTLOG XML mappings](https://docs.cloud.google.com/chronicle/docs/ingestion/default-parsers/winevtlog-xml)
- [YARA-L practice](../../../08-security/siem/yara-l/docs/02-yara-l.md) · [Back to the logging lab](README.md)

