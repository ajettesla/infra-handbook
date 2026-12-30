# 14.08 — Remote management audit policy, logs, correlation and troubleshooting

[14.07 Delegated automation](delegated-automation.md) · [Chapter guide](../../14-remote-management/README.md) · [15 Server roles →](../../server-roles/docs/server-roles-complete.md)

**Prerequisites:** read this before running request labs in 14.01–14.07. Use two authorized test computers, installed roles, isolated domain and approved event collection. Live validation pending. Read [17 audit policy catalogue](../../logging/docs/audit-policy-reference.md) and [log lifecycle](../../logging/docs/log-lifecycle.md) for generic auditing, retention and routing.

## 1. A remote operation creates different records at each hop

```mermaid
flowchart LR
    C["CL01 client process and network"] --> N["Firewall / transport"]
    N --> F["FS01 authenticator and logon session"]
    F --> P["WMI provider, WinRM endpoint, RDP or sshd"]
    P --> R["Resource operation"]
    C --> CL["Client process, DNS and client protocol logs"]
    N --> NW["WFP and firewall evidence"]
    F --> SE["Security 4624/4625 and authority evidence"]
    P --> PL["Protocol-specific Operational channel"]
    R --> RL["Process, PowerShell, service, file and app records"]
    CL --> S["WEF / agent collector"]
    NW --> S
    SE --> S
    PL --> S
    RL --> S
    S --> Q["Parser and normalized SIEM records"]
```

A firewall allow does not authenticate. A successful logon does not specify every subsequent action, and shell success is not proof of a particular resource change. A WMI read may execute inside an existing provider host, without a new child process. A service started by an authorized manager can run under its configured service account, not the requesting operator. Distinguish Security Subject from Target fields.

## 2. Exact audit-policy categories for common evidence

Inspect effective subcategories on each producing host. Enable only required categories, by scoped advanced audit GPO; do not mix with classic policy. Capture prior flags, channel state and retention first. Auditpol subcategory names are localized; list and use actual name or GUID. See [17 audit policy](../../logging/docs/audit-policy-reference.md).

| Category / subcategory | Event ID(s) | S/F and meaning |
|---|---|---|
| Logon/Logoff / Logon | 4624 | S accepted logon, e.g. type 3 network or 10 remote interactive |
| Logon/Logoff / Logon | 4625 | F failed logon, status/substatus |
| Logon/Logoff / Logon | 4648 | S explicit credentials attempted; not proof of successful remote login |
| Logon/Logoff / Logoff | 4634, 4647 | S session ended / user initiated logoff |
| Logon/Logoff / Special Logon | 4672 | S special privileges assigned to new logon |
| Logon/Logoff / Other Logon/Logoff Events | 4778, 4779 | S session reconnected / disconnected |
| Logon/Logoff / Other Logon/Logoff Events | 4825 | F Remote Desktop access denied on applicable path |
| Account Logon / Credential Validation | 4776 | S/F NTLM validation on authority |
| Account Logon / Kerberos Authentication Service | 4768, 4771 | Applicable ticket request and preauth failure at DC |
| Account Logon / Kerberos Service Ticket Operations | 4769, 4770 | Applicable service ticket and renewal at DC |
| Detailed Tracking / Process Creation | 4688 | S new process, command line separate policy |
| Detailed Tracking / Process Termination | 4689 | S process exited |
| Object Access / File Share | 5140 | S/F share accessed (verify actual outcome) |
| Object Access / Detailed File Share | 5145 | S/F share object access check, source/share/relative target |
| Object Access / File System | 4663 | S object access when audit SACL matches |
| Object Access / Registry | 4657 | S registry value modification when SACL matches |
| Object Access / Filtering Platform Connection | 5156, 5157 | S permit connection, F block connection |
| Object Access / Filtering Platform Packet Drop | 5152 | F packet blocked |
| Policy Change / MPSSVC Rule-Level Policy Change | 4946–4948 | S firewall rule added, modified, deleted |
| System / Security System Extension | 4697 | S service installation (Security); System/SCM 7045 separate |
| Policy Change / Audit Policy Change | 4719 | Audit policy changed |

Many further IDs exist; this table maps remote-management-relevant examples, not exhaustive subcategory event lists. Some IDs (e.g. 4719) have special audit-generation behavior; consult Chapter 17. WFP successes and Detailed File Share can be very high volume. Do not turn on everything merely for a test.

```powershell
auditpol.exe /list /subcategory:* /v
auditpol.exe /get /subcategory:"Logon"
auditpol.exe /get /subcategory:"Other Logon/Logoff Events"
auditpol.exe /get /subcategory:"Process Creation"
auditpol.exe /get /subcategory:"File Share"
auditpol.exe /get /subcategory:"Detailed File Share"
auditpol.exe /get /subcategory:"Filtering Platform Connection"
gpresult /scope computer /r
```

On unmanaged disposable FS01 only after recording exact prior success/failure flags:

```powershell
auditpol.exe /set /subcategory:"Logon" /success:enable /failure:enable
auditpol.exe /set /subcategory:"Logoff" /success:enable
auditpol.exe /set /subcategory:"Other Logon/Logoff Events" /success:enable /failure:enable
auditpol.exe /set /subcategory:"Process Creation" /success:enable
auditpol.exe /get /subcategory:"Logon"
auditpol.exe /get /subcategory:"Other Logon/Logoff Events"
auditpol.exe /get /subcategory:"Process Creation"
```

Enable File Share/Detailed File Share if SMB exercise and approved. Enable Filtering Platform Connection success/failure or Packet Drop failure only for bounded agreed tests. If this is managed, set equivalent in Advanced Audit Policy Configuration under Computer Configuration → Windows Settings → Security Settings → Advanced Audit Policy Configuration, not competing local auditpol commands. Restore exact values after lab if authorized; preserve required production policies. Review separate policy to include command line in process creation events; secrets may be included.

## 3. Channel map by protocol

| Channel/provider (discover actual build) | ID(s) / purpose |
|---|---|
| Microsoft-Windows-WMI-Activity/Operational | 5857 provider start, 5858 operation error; 5859–5861 scenario-specific subscription operations |
| Microsoft-Windows-WinRM/Operational | WS-Man connection, operation/shell and failure diagnostics (IDs vary with operation/build) |
| Microsoft-Windows-PowerShell/Operational | 4103 module/pipeline logging, 4104 script block when configured, possible 4105/4106 invocation logging |
| PowerShellCore/Operational | PowerShell 7 provider/channel, 4104 script block when enabled; verify installed provider and IDs |
| Microsoft-Windows-TerminalServices-RemoteConnectionManager/Operational | 1149 authentication stage on supported path |
| Microsoft-Windows-TerminalServices-LocalSessionManager/Operational | 21 session logon, 22 shell-start notification, 23 logoff, 24 disconnect, 25 reconnect |
| Microsoft-Windows-RemoteDesktopServices-RdpCoreTS/Operational | Transport diagnostics |
| TerminalServices-Gateway/Operational | Gateway policy and connection evidence, actual gateway only |
| OpenSSH/Operational and installed OpenSSH channels | Server auth/session diagnostics; provider/message/build-dependent |
| Microsoft-Windows-SMBServer / SMBClient channels | Negotiation, connectivity and security diagnostics; discover exact installed channels |
| System / DistributedCOM | 10036–10038 relevant hardened activation auth failures on applicable host/build |
| System / Service Control Manager | 7036 state transition where generated, 7040 startup change, 7045 installed service |
| Microsoft-Windows-Sysmon/Operational | 1 process, 3 network if enabled, 17/18 named pipe, 19/20/21 WMI subscription registration |

IDs must be paired with provider and channel. WinRM-specific IDs are not a universal transcript of every remote command; inspect installed provider event manifest and raw XML for actually generated events. For example 91 can indicate shell creation on applicable versions, but do not require that for a CIM query. OpenSSH numeric IDs likewise should not be interpreted using another version's catalogue.

```powershell
Get-WinEvent -ListLog '*WinRM*','*WMI-Activity*','*TerminalServices*','*RdpCoreTS*','*OpenSSH*','*PowerShell*','*SMB*' -Force |
    Select-Object LogName,LogType,IsEnabled,RecordCount,MaximumSizeInBytes,LogMode
Get-WinEvent -ListProvider '*WinRM*' | Select-Object Name,LogLinks
(Get-WinEvent -ListProvider 'Microsoft-Windows-WinRM').Events |
    Select-Object -First 50 Id,Version,Description
```

The .Events list describes installed definitions, not records already generated. Channel settings, provider configuration and invocation of operation are separate. Enable a disabled applicable Operational channel only with approval; example FS01:

```powershell
$name = 'Microsoft-Windows-WinRM/Operational'
$prior = Get-WinEvent -ListLog $name -ErrorAction Stop
$prior | Select-Object LogName,IsEnabled,LogMode,MaximumSizeInBytes,RecordCount
# If previously disabled and approved:
wevtutil.exe sl $name /e:true
if ($LASTEXITCODE -ne 0) { throw 'Enable failed' }
```

Repeat for specific channels only after inventory; syntax uses exact channel path. Do not clear logs. See Chapter 17 for retention modes and sizing. To undo return only the exact changed state, not blanket disable channels.

For script block/module logging use the appropriate version-specific GPO and approved module list (Windows PowerShell "Turn on PowerShell Script Block Logging" and "Turn on Module Logging" under Administrative Templates → Windows Components → Windows PowerShell; PS7 uses its own policy/config). Command-line auditing and PowerShell transcription are separate. Transcripts can include sensitive input/output; protected storage and access required. Do not collect secrets or bypass security logging.

## 4. WMI namespace auditing and diagnostic traces

WMI uses namespace ACL and audit SACL; operational event logs do not capture every query. Microsoft documents classical Audit Object Access plus WMI namespace audit entry. In an advanced-policy-managed environment keep advanced policy authoritative, verify actual effective object-access audit coverage on installed OS rather than claim one undocumented subcategory guarantees it.

On authorized FS01 test host only: wmimgmt.msc → WMI Control Properties → Security → Root/CIMV2 → Security → Advanced → Auditing. Add a scoped entry for exact lab operator and relevant access such as Remote Enable, not all users/all namespaces. On a standalone classic-policy lab use classic Audit object access settings; otherwise follow effective advanced object access policy and validate. Query Security 4662 where ObjectServer is WMI and relevant fields agree. Directory Service Access 4662 is distinct. Namespace auditing observes authorization, not all provider internals.

```powershell
$start = (Get-Date).AddMinutes(-20)
Get-WinEvent -FilterHashtable @{LogName='Security';Id=4662;StartTime=$start} -MaxEvents 40 |
    ForEach-Object {
        [xml]$x = $_.ToXml()
        $field = $x.Event.EventData.Data | Where-Object Name -eq 'ObjectServer'
        if ($field.'#text' -eq 'WMI') { $_ | Select-Object Id,TimeCreated,RecordId,MachineName }
    }
```

Absence can mean not enabled, SACL mismatch, provider/build behavior or bounded query window/cap. Verify actual source event. For WMI-Activity/Trace or WinRM analytic traces follow [logging 6.10](../../logging/docs/logging.md#610-wmi-and-winrm-logging) short controlled procedure, preserving existing trace. High volume and sensitive arguments, never leave trace enabled unnoticed.

## 5. Query and join evidence safely

```powershell
$start = (Get-Date).AddMinutes(-20)
Get-WinEvent -FilterHashtable @{LogName='Security';Id=4624,4625,4778,4779,4825;StartTime=$start} -MaxEvents 100 |
    Select-Object TimeCreated,Id,MachineName,RecordId,ProviderName
Get-WinEvent -FilterHashtable @{LogName='Microsoft-Windows-WinRM/Operational';StartTime=$start} -MaxEvents 40 |
    Select-Object TimeCreated,Id,RecordId,ActivityId,ProviderName
```

For authorized inspection of one specific event, parse XML and select only needed fields; field names vary by version/provider.

```powershell
# Replace record ID with selected event from the previous query
$recordId = Read-Host 'Security EventRecordID'
if ($recordId -notmatch '^\d+$') { throw 'Numeric record ID required' }
$event = Get-WinEvent -LogName Security -FilterXPath "*[System[EventRecordID=$recordId]]" -MaxEvents 1 -ErrorAction Stop
[xml]$xml = $event.ToXml()
$xml.Event.EventData.Data | Select-Object Name
$fields = 'TargetUserName','TargetDomainName','LogonType','TargetLogonId','IpAddress','AuthenticationPackageName'
$xml.Event.EventData.Data | Where-Object { $_.Name -in $fields } |
    ForEach-Object { [pscustomobject]@{Field=$_.Name;Value=$_.'#text'} }
```

User names and IPs still confidential; sanitize evidence before sharing. For WMI match ClientMachine and ClientProcessId with actual PID lifetime on indicated client; for Security correlate TargetLogonId/SubjectLogonId only on same computer and applicable boot/session scope. A PID is reused. Sysmon ProcessGuid useful when available; convert decimal vs hex only when fields refer to same identifier. Terminal Services Session ID is not Security Logon ID. ActivityID may be missing or distinct between provider stages; use verified fields, don't invent joins.

## 6. Test matrix: generation before collection

| Lab action | Source evidence to check | Caveat |
|---|---|---|
| Allowed WinRM/CIM read | Target provider/WinRM, Security and returned result | No new process or WMI error required |
| Same approved DCOM read | WMI and applicable RPC/SMB evidence | No WinRM event expected just for DCOM |
| Allowed PSSession | WinRM and PowerShell, Security type 3 where applicable, process/action | Event 4624 not a command transcript |
| Named JEA wrapper | Endpoint and transcript + role result + caller/effective identity | Run-as and caller are different |
| Authorized RDP sign-in | RCM, LSM, Security type 10, actual desktop | 1149 alone not desktop |
| Disconnect/reconnect/logout | 24/25/23, 4779/4778/4634/4647 where generated | Disconnected desktop may still run |
| Allowed OpenSSH key login | SSH auth/session record, Security/actual shell | Numeric IDs, logon type vary |
| Rejected identity or resource | Actual step's error/denial | Not every failure generates 4625 |
| Named pipe/SMB share access | 5140/5145 and applicable Sysmon | Share access not proof named action |
| WFP allowed/blocked test | 5156/5157/5152 under appropriate flags and firewall log | Text log is separately configured |

Do each one in a designated time window, record UTC start/end, client, target, expected role, actual result. Do not use repeated bad passwords or approach lockout. Use valid identity lacking a lab permission for a deterministic denial test. Keep console access and restore lab access settings.

## 7. Firewall logs, rotation and SIEM

Firewall text log in %SystemRoot%\System32\LogFiles\Firewall\pfirewall.log by default (effective path per profile) is distinct from Security WFP events. See [logging 6.13](../../logging/docs/logging.md#613-firewall-decisions-and-changes).

```powershell
Get-NetFirewallProfile |
    Select-Object Name,LogFileName,LogMaxSizeKilobytes,LogAllowed,LogBlocked
Get-WinEvent -ListLog Security |
    Select-Object IsEnabled,LogMode,MaximumSizeInBytes,RecordCount
wevtutil.exe gl Microsoft-Windows-WinRM/Operational
```

In wf.msc Properties per profile → Logging → Customize choose approved path, max size and dropped packets, optional temporary successful connections. Confirm service can write, actual file updates, rotation/overwrite and collector follows file changes. Event Log channel modes/retention and text log rotation are not identical; [17 lifecycle](../../logging/docs/log-lifecycle.md) explains size, archive and forwarding. File-based OpenSSH logging under ProgramData also needs version-specific retention and agent tracking. Never delete active security evidence to make room.

Collect per-source actual event log through WEF or a supported agent per [18 collection](../../collection/docs/collection-complete.md). Preserve original host, channel, provider, ID/version, time, record ID, activity, identities and role-specific fields. In Google SecOps/Splunk verify parser mapping against raw XML before writing a rule. Do not assume product event ID alone distinguishes provider. Prove source record → collector → remote arrival → normalized fields → detection. Track ingestion timestamp separately from UTC source time and lost/late events. Filter high-volume WFP 5156 according to approved need, not silently drop unknown sources.

## 8. Defensive investigation and missing evidence

| Suspicious pattern | Primary evidence and validation |
|---|---|
| Unexpected remote management from non-management source | Actual connection/logon + source inventory + permitted path, not type 3 alone |
| Remote service or task changes | Service/task events plus initiating logon/process and authorized change window |
| Permanent WMI subscription | Sysmon 19/20/21 and read-only registration inventory; compare baseline and independent consumer action |
| Unexpected PowerShell remote execution | WinRM/PSSession, appropriate script block and process evidence; legitimate automation common |
| RDP persistence through disconnected sessions | Session state and actual process activity; do not assume malicious |
| Unauthorized SSH public key or config change | Protected file audit, ACL/baseline, actual SSH auth record |
| Remote access broadened | Registry 4657 where SACL, firewall change, GPO, endpoint ACL and approved change |
| High RPC/SMB traffic | Destination process/pipe/share and operation/time; distinguish backup/admin tools |

These are investigation leads, not automatic compromise conclusions. Avoid offensive credential forwarding or creating unwanted persistence in the lab. Compare source and target logs; identify first missing boundary:

```mermaid
flowchart TD
    A{"Did approved request reach actual target?"} -->|No| B["DNS, route, listener, firewall"]
    A -->|Yes| C{"Authentication completed?"}
    C -->|No| D["Identity, time, certificate, auth method"]
    C -->|Yes| E{"Resource operation authorized?"}
    E -->|No| F["Namespace, endpoint, share, user rights"]
    E -->|Yes| G{"Expected source event exists?"}
    G -->|No| H["Correct policy/channel/SACL and semantics"]
    G -->|Yes| I{"Collector has original record?"}
    I -->|No| J["Agent access, subscription, bookmark and pipeline"]
    I -->|Yes| K["Parser mapping, time range and detection"]
```

Use [local read-only health snapshot](../scripts/Get-RemoteManagementSnapshot.ps1) for metadata and bounded headers, not proof of all actions. Restore exact temporary audit flags and channel/trace settings when authorized. Retain records as policy requires.

## References

- [Advanced audit policy](https://learn.microsoft.com/en-us/windows-server/identity/ad-ds/plan/security-best-practices/advanced-audit-policy-configuration)
- [WMI auditing](https://learn.microsoft.com/en-us/windows/win32/wmisdk/access-to-wmi-namespaces)
- [PowerShell Windows logging](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.core/about/about_logging_windows)
- [Other logon/logoff events](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/audit-other-logonlogoff-events)
- [WFP connection audit](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/audit-filtering-platform-connection)
- [OpenSSH verbose logging](https://learn.microsoft.com/en-us/troubleshoot/windows-server/system-management-components/enable-openssh-verbose-logging)
- [Sysmon](https://learn.microsoft.com/en-us/sysinternals/downloads/sysmon)

[15 Windows Server roles →](../../server-roles/docs/server-roles-complete.md)
