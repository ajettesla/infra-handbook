# Source inventory and field reference

<span id="identify-the-source-before-filtering-an-event-id"></span>

**Reference** · Intermediate · Server 2022 and Windows 11  
[Course home](README.md) · [Lab status](README.md#test-status) · [Glossary](glossary.md)

The [logging table](19-logging-matrix.md) covers settings and the [event XML lab](15-event-xml.md) follows a session. Use this inventory to find the installed channel or file and check a real record's structure. On a Server Core host the same PowerShell queries work without the Event Viewer UI.

## Read the header and payload

The Windows Event Log service stores records for registered providers. A provider manifest [description of event fields, types and message templates] helps a reader decode a particular version. The provider may be missing on an offline analysis workstation even when raw data is intact.

```powershell
Get-Service EventLog
$log = Get-WinEvent -ListLog Security
$log | Format-List LogName,IsEnabled,LogMode,MaximumSizeInBytes,FileSize,RecordCount,LogFilePath,SecurityDescriptor
$pub = Get-WinEvent -ListProvider 'Microsoft-Windows-Security-Auditing'
$pub.Events | Where-Object Id -in 4624,4616,4800,4801 | Select-Object Id,Version,Template
$recent = Get-WinEvent -FilterHashtable @{LogName='Security';Id=4624} -MaxEvents 1 -ErrorAction Stop
[xml]$raw = $recent.ToXml()
$raw.Event.System.OuterXml
$raw.Event.EventData.Data | Select-Object Name,InnerText
```

| XML fields | Check before mapping |
|---|---|
| Provider Name and Guid, EventID and Version | This combination identifies the schema. Preserve the version. A publisher upgrade can add fields |
| Level, Task, Opcode, Keywords | Severity, task family, operation stage and classification flags. Decode audit success/failure where supported. An informational level alone cannot tell the outcome |
| TimeCreated/SystemTime and EventRecordID | Preserve original UTC and the channel-local sequence number. Forwarders can assign different record numbers. A gap in a filtered stream is normal |
| Correlation ActivityID and RelatedActivityID | A request and parent operation where supplied. Absence is allowed. A logon GUID, activity ID and directory operation ID have different scopes |
| Execution ProcessID and ThreadID | Writer context. Compare against fields inside EventData before naming a client, caller or newly created process |
| Channel, Computer, Security/UserID | Original destination and host, plus optional header identity. Read Subject and Target in the payload separately |
| EventData, UserData and RenderingInfo | Named or positional values, provider-specific structured content and display text. Preserve repeated and unnamed fields. A message can be localized or missing |

Inspect the same record in Event Viewer → Details → XML. Open the [source and collector comparison](08-delivery.md) for named 5136 and nested AD FS 1203 examples. If older events are missing, inspect `wevtutil.exe gli Security`, then the oldest readable time with `Get-WinEvent -LogName Security -Oldest -MaxEvents 1`. Check whether the size limit, overwrite policy or collector outage explains the gap. Archive restricted copies with `wevtutil.exe epl` before any maintenance. Never clear a shared log to make a query easier.

### Fields in a successful logon

| Field group | Interpretation |
|---|---|
| Provider, EventID, Version | Together identify the event definition. Parse by name, including older versions. |
| TimeCreated/SystemTime | Source timestamp in UTC. Event Viewer may display local time. Preserve offsets when exporting. |
| Channel, Computer, EventRecordID | Locate a record within one source log history. IDs can repeat on another host or after clearing. Confirm how forwarding rewrites metadata. |
| Execution/ProcessID and ThreadID | Provider-side execution context. It can differ from the payload's caller or new process. |
| Security/UserID | Header security context if supplied. The target person can be in the payload instead. |
| SubjectUserSid, SubjectLogonId | Principal that initiated or reported the logon. A system service is common. |
| TargetUserSid, TargetUserName, TargetDomainName | Identity for the new session. Compare SID even when names look alike. |
| TargetLogonId | Local session key. Pair with machine and boot period. Match 4672 SubjectLogonId or 4634 TargetLogonId when available. |
| LogonType | Session mechanism. Type 3 can represent many network services. |
| AuthenticationPackageName, LmPackageName, LogonProcessName | Authentication package, NTLM detail when present, and trusted logon process. Do not infer NTLM version from key length alone. |
| IpAddress, IpPort, WorkstationName | Origin visible to this component. Local activity, proxies or protocol differences can leave blanks, loopback or a gateway address. |
| LogonGuid, linked logon IDs | Useful when populated. Never join all-zero GUIDs across machines. |
| ElevatedToken, VirtualAccount, ImpersonationLevel | Version-dependent context about the token and whether a service can act for the identity. |

<span id="test-the-omitted-session-events"></span>For hands-on examples use [desktop lock, unlock and clock events](desktop.md) and [one complete session](15-event-xml.md).

## Inventory of installed channel families

Use the following command on each role separately. Replace wildcard patterns with **exact** returned names before configuring an agent. An installed disabled channel, an unavailable role and an access failure require different fixes.

```powershell
$patterns = '*NetworkProfile*','*WLAN-AutoConfig*','*HelloForBusiness*','*User Device Registration*',
    '*AAD*','*Kernel-PnP*','*DriverFrameworks*','*Time-Service*','*Firewall*','*Replication*'
Get-WinEvent -ListLog $patterns -Force -ErrorAction Continue |
    Sort-Object LogName | Select-Object LogName,LogType,IsEnabled,RecordCount,LogFilePath
```

| Activity | Channel family or provider | Independent check |
|---|---|---|
| Profile connection | NetworkProfile/Operational, often 10000/10001 | Compare adapter, connection time and firewall profile |
| Wireless | WLAN-AutoConfig/Operational, often 8001/8002/8003 | Compare selected network and attempt result with NPS where applicable |
| Device and cloud sign-in | User Device Registration/Admin, HelloForBusiness, AAD/Operational | Compare join state, sign-in method, device ID and tenant sign-ins. One host can lack one or more of these channels |
| Device arrival | Kernel-PnP, DriverFrameworks-UserMode and System | Match device instance to SetupAPI and 6416. A device event does not prove file use |
| Clock | Time-Service/Operational and System time provider | Compare current source, last successful sync and 4616 |
| Firewall | Windows Firewall With Advanced Security channel family, Security WFP and text | Compare effective rule, packet decision and profile |
| Domain and SYSVOL | Directory Service, AD DS provider, DFS Replication | Distinguish AD attribute replication from policy file delivery |
| Certificates and federation | CA provider in Application, Security, CAPI2 and CertificateServicesClient. AD FS/Admin, Debug and Security | Compare CA request identity or AD FS Activity ID on the correct server |
| DNS and DHCP | DNS Server, DNS-Server Audit/Analytical, DNS-Client, DHCP Server and Client | Check server vs client, then record settings, ETL or lease text |
| Administration | PowerShell, PowerShellCore, Windows PowerShell, WMI-Activity, WinRM, TaskScheduler, GroupPolicy | Check shell, transport, actual executing host and policy |
| Authentication | NTLM, Kerberos and KDC providers, TerminalServices local session, remote connection and RdpCoreTS, SMBClient and SMBServer | Match destination and authority, share or session ID |
| Endpoint security | Defender, AppLocker, CodeIntegrity, LAPS, BitLocker-API, Sysmon | Confirm product and feature state before filtering numbers |
| Operations | PrintService, BITS-Client, WindowsUpdateClient, RasClient, RemoteAccess, Schannel | Check the role, service logs and product result |
| Forwarding | Eventlog-ForwardingPlugin, EventCollector and ForwardedEvents | Compare source enrollment, collector status, original provider and time |

For a missing **Operational** channel verify the role and configuration. For an existing disabled channel open Properties → Enable logging after recording its original settings. Verify with `wevtutil.exe gl "<installed name>"`. Avoid enabling a wildcard family or leaving hidden traces active.

## Files outside the Security log

| Usual place | Contents and handling |
|---|---|
| `%SystemRoot%\System32\winevt\Logs` | EVTX containers. Use Windows Event Log APIs or a saved EVTX. Actual channel paths can change |
| `%SystemRoot%\System32\dhcp` | Daily server audit text. Check effective path, codes, local dates and weekday reuse |
| `%SystemRoot%\System32\LogFiles\Firewall` | pfirewall.log. Check profile, header fields and enabled directions |
| `%SystemDrive%\inetpub\logs\LogFiles` | IIS W3C per site. Parse the active #Fields line |
| `%SystemRoot%\System32\LogFiles\HTTPERR` | HTTP.sys rejected or failed requests that may never reach IIS |
| `%SystemRoot%\debug\Netlogon.log` and `NetSetup.log` | Temporary Netlogon troubleshooting and domain join operations respectively |
| `%SystemRoot%\System32\dns\dns.log` | Common DNS debug path. Confirm configured location and size before capture |
| `%SystemRoot%\System32\LogFiles` | Common NPS file accounting location. Check format or SQL target |
| `%SystemRoot%\Panther` | Setup and upgrade activity. Check setupact.log and setuperr.log by phase |
| `%SystemRoot%\Logs\CBS` and `%SystemRoot%\Logs\DISM` | Component servicing and Deployment Image Servicing and Management logs. Compare package and operation time |
| `%SystemRoot%\Logs\WindowsUpdate` | ETL trace files. Generate a readable snapshot with Get-WindowsUpdateLog |
| `%ProgramData%\Microsoft\Windows Defender\Support` | Defender diagnostic material. Handle as restricted support data |
| `%SystemRoot%\inf\setupapi.dev.log` | Device driver installation history. Compare the instance identifier with PnP events |

Before forwarding text, record filename, timezone, encoding, new-record boundary and rotation policy. Verify two adjacent records and a rollover. Keep header lines as parsing context, exclude them from counts and treat multiline exceptions as one logical record only when supported by that format.

## Sources and next steps

- [System time event 4616](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/event-4616)
- [Lock event 4800](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/event-4800)
- [Other Logon and Logoff events](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/audit-other-logonlogoff-events)
- [4624 field reference](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/event-4624)
- [Collecting Windows events](https://learn.microsoft.com/en-us/windows/security/operating-system-security/device-management/use-windows-event-forwarding-to-assist-in-intrusion-detection)
- [Audit change event 4907](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/event-4907)
- [Windows course map](../../overview/docs/01-course-map.md) · [Windows logging lab](../../logging/docs/README.md)

---

**Next** · [7.4 · Scripts and sample configurations](scripts.md)
