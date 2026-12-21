# Prove delivery from source to detection

<span id="prove-delivery-from-the-source-to-a-detection"></span>

**How-to** · Advanced · Windows sources and one receiver  
[Course home](README.md) · [Lab status](README.md#test-status) · [Glossary](glossary.md)

A successful connection only proves reachability. Match one original record across each component to locate a gap.

## Prerequisites

Use the test identity, marker and private directory from the linked exercise. Pick one [collection route](central-collection.md).

Save the current routing, filters and parser version. Work in a test destination. Keep raw samples and credentials private.

## Steps

### Try a read-only comparison first

If the route already collects System, use [the first event](04-event-logs.md). Pick a recent record included by the subscription. Record its provider, source computer, source time and ID. Search the destination for those values. Recheck the version and a distinctive field. Do not rely on a collector-local record number. If the route only reads Security, use the AD or AD FS exercise below.

### Choose the matching route

- <span id="2-choose-a-collection-path"></span> [5.1 · Why collect centrally](central-collection.md).
- <span id="wef-and-collector-status"></span> [5.2 · Forward Windows events to a collector](wef.md).
- <span id="bindplane"></span> [5.3 · Read events and files with Bindplane](bindplane.md).
- <span id="splunk-uf"></span> [5.4 · Configure one Splunk forwarder input](splunk.md).
- <span id="3-check-google-secops-before-writing-a-rule"></span> [5.5 · Check the Google SecOps parser](google-secops.md).
- <span id="4-find-the-first-missing-copy"></span> [8.2 · Find the first missing event](troubleshooting.md).

Start with one question. Did the operator change the description of the **specific disabled test account**? Keep the marker from [the 5136 exercise](03-directory-objects.md). Use its time and value to distinguish your change from other directory writes. For federation choose one [AD FS request](05-adfs-auditing.md) and retain its time, computer and Activity ID. Keep original evidence in a private location. A folder of screenshots cannot establish that all fields survived collection.

### 1. Verify the source independently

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

#### Compare two XML shapes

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

### Follow the copy

1. Compare XML on the original host and the selected route. Retain original computer, provider, channel, time, ID and the unique operation marker. A receiver may assign a different record number.
2. Verify the matching raw record on the destination before inspecting named fields. For a 5136 compare actor, object and attribute. For a 1203 check the processing node, request and outcome.
3. Run a narrow test query and a similar action that should not match. Record missing fields, late copies, duplicates and the exact test period.

| Illustrative result | Source | Receiver | Parsed | Rule |
|---|---|---|---|---|
| Description change, matching new value | Yes | Yes | Yes | Match |
| Read of that description alone | No matching change | No matching change | No matching change | No match |
| Raw failure with a missing host field | Yes | Yes | Partial | Check field mapping |

## What you should see

The raw and parsed values identify the same operation. One update may produce multiple records. Explain how you counted them before accepting a match.

## If it goes wrong

Use [the missing event decision guide](troubleshooting.md). Stop at the earliest gap.

## Restore and verify

Restore trial inputs and preserve raw data privately. Repeat a fresh normal operation after the restore.

## References

- [Windows Event Forwarding design and subscriptions](https://learn.microsoft.com/en-us/windows/security/operating-system-security/device-management/use-windows-event-forwarding-to-assist-in-intrusion-detection)
- [Get-WinEvent queries](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.diagnostics/get-winevent)
- [Windows Events source in Bindplane](https://docs.bindplane.com/integrations/sources/windows-events)
- [Splunk inputs.conf reference](https://help.splunk.com/en/splunk-enterprise/administer/admin-manual/10.0/configuration-file-reference/10.0.11-configuration-file-reference/inputs.conf)
- [Google WINEVTLOG field mappings](https://docs.cloud.google.com/chronicle/docs/ingestion/default-parsers/winevtlog) and [WINEVTLOG XML mappings](https://docs.cloud.google.com/chronicle/docs/ingestion/default-parsers/winevtlog-xml)
- [YARA-L practice](../../../08-security/siem/yara-l/docs/02-yara-l.md) · [Back to the logging lab](README.md)

---

**Next** · [6.1 · Choose a service and check its channels](18-server-sources.md)
