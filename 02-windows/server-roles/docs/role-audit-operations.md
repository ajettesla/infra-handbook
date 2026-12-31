# Server role auditing: from workload activity to local evidence and SIEM

**Chapter 15 · Further study 15.12 — Windows Server roles**

[Main lesson](server-roles-complete.md) · [Course map](../../overview/docs/overview-complete.md#reading-order) · [← Previous](network-load-balancing.md) · [16 Diagnostic tools →](../../tools/docs/system-and-performance.md)

> Draft · Server 2022/2025 · role-owned logs on approved lab machines. Review [audit policy](../../logging/docs/logging.md), [log rotation and retention](../../logging/docs/log-lifecycle.md) and [collection](../../collection/docs/collection-complete.md). Security event access normally requires elevation or delegated rights.

## 1. Different evidence paths

```mermaid
flowchart TD
    R["Client sends request"] --> T["Transport and TLS"]
    T --> A["Role authentication / policy"]
    A --> W["Workload performs action"]
    A --> S["Security audit events if enabled"]
    W --> E["Role provider event channel"]
    W --> F["Text / accounting / application log"]
    T --> N["Firewall, HTTPERR or capture"]
    S --> C["WEF or agent"]
    E --> C
    F --> B["File-tail receiver"]
    C --> P["Collector / parser / SIEM"]
    B --> P
```

The same event ID can have different meanings across providers. Match channel, provider, ID, version, UTC time, computer and event data; an event can occur earlier than the workload result. Text logs (IIS W3C, NPS accounting, CBS) are not automatically collected by Windows Event Forwarding; use a supported file receiver with rotation/checkpoint handling.

## 2. Source map and expected evidence

| Role/action | Source | Example IDs / fields and requirement |
|---|---|---|
| Service installation | System / Service Control Manager | 7045; service name, image path and account |
| Service state/start type | System / Service Control Manager | 7036 state, 7040 start type; not necessarily all transitions on every build |
| Service installation audited | Security | 4697, Security System Extension success |
| New process | Security | 4688, Process Creation success; command line requires separate policy, can contain secrets |
| File/registry modification | Security | 4663 File System, 4657 Registry; matching SACL and audit policy |
| SMB share access | Security | 5140 File Share, 5145 Detailed File Share; share event not proof of every disk read |
| Connection permit/block | Security | 5156/5157 Filtering Platform Connection, can produce very high volume |
| IIS request | W3C logs | date/time, site, URI stem, sc-status/substatus/win32-status, client IP; configure fields |
| IIS before worker / trace | HTTPERR / FREB | HTTP.sys reason and trace rule; FREB may include sensitive headers |
| NPS policy decision | Security | 6272 accepted, 6273 denied, 6274 discarded, 6275 accounting discarded; Network Policy Server audit |
| NPS accounting | configured accounting file/SQL | Acct-Session-Id, start/stop, NAS, identity |
| RRAS VPN | RasClient/Application and installed RemoteAccess channels | 20227 failed client dial where emitted; NPS decision, address and session statistics separately |
| Print queue completed | Microsoft-Windows-PrintService/Operational | 307; document/owner/printer; enable channel before test |
| Print failures | Microsoft-Windows-PrintService/Admin | 372 where emitted, error details |
| WSUS/Windows Update | Microsoft-Windows-WindowsUpdateClient/Operational (client) | 19 success, 20 failure; update title/identifier/result; IIS, SoftwareDistribution.log and CBS separately |
| RDS | TerminalServices-RemoteConnectionManager/Operational, LocalSessionManager/Operational, Security | 1149 auth, 21–25 session lifecycle, 4624 type 10 or 4625 on applicable target |
| Failover Clustering | System / Microsoft-Windows-FailoverClustering and role channels | 1069 resource failed, 1135 node removed, 1205 role failed, 1177 quorum lost; cluster diagnostic logs |
| Hyper-V | installed Hyper-V-VMMS, Worker, Hypervisor/VmSwitch channels | discover versions and actual records, VM ID and worker/host |
| WDS and NLB | installed deployment and NLB providers, System | discover provider-specific boot/host and convergence evidence |

For AD DS, DNS/DHCP, AD CS and AD FS use their dedicated audit lessons; role logs and Security are separate.
```powershell
Get-WinEvent -ListLog '*IIS*','*PrintService*','*Hyper-V*','*FailoverClustering*','*TerminalServices*' -ErrorAction SilentlyContinue |
    Select-Object LogName,IsEnabled,RecordCount,MaximumSizeInBytes,LogMode
Get-WinEvent -ListProvider '*FailoverClustering*' -ErrorAction SilentlyContinue |
    ForEach-Object {$_.Events | Select-Object Id,Version,Description}
```

A provider can write into several channels. Discover event metadata rather than assuming the same ID everywhere. Do not confuse cluster diagnostic tracing with Security auditing.

## 3. Enable exactly the required sources

```powershell
auditpol.exe /list /subcategory:*
auditpol.exe /get /subcategory:"Network Policy Server"
auditpol.exe /get /subcategory:"Process Creation"
auditpol.exe /get /subcategory:"Security System Extension"
# On authorized NPS lab server, save previous effective settings, then:
auditpol.exe /set /subcategory:"Network Policy Server" /success:enable /failure:enable
# On an approved role host needing process evidence:
auditpol.exe /set /subcategory:"Process Creation" /success:enable
```

For domain hosts set through GPO → Computer Configuration → Policies → Windows Settings → Security Settings → Advanced Audit Policy Configuration → Audit Policies. Enable enforcement of advanced subcategories as appropriate (force audit policy subcategory settings to override category settings). Record effective auditpol settings and resultant GPO before lab changes. Group policy can overwrite local settings. Object access additionally needs matching SACL [system access control list] on the target; file auditing is not automatic merely because File System is enabled. Use scoped success/failure settings and monitor EPS/disk before enabling noisy WFP or share-detail auditing. Localized names differ; inspect list or use supported GUIDs. Restore exact previous S/F per subcategory; don't blindly disable all audit policies.

For event channels:
```powershell
$channel = 'Microsoft-Windows-PrintService/Operational'
$previous = (Get-WinEvent -ListLog $channel -ErrorAction Stop).IsEnabled
wevtutil.exe gl $channel
# Approved test only:
wevtutil.exe sl $channel /e:true
# Run lab print; then read newest event.
Get-WinEvent -FilterHashtable @{LogName=$channel;Id=307;StartTime=(Get-Date).AddMinutes(-30)} -MaxEvents 20
# Restore original channel enabled state after collecting evidence:
wevtutil.exe sl $channel "/e:$($previous.ToString().ToLowerInvariant())"
```

This only changes existing tested channel; verify it exists. Set event maximum size and overwrite/archive behavior according to [log lifecycle](../../logging/docs/log-lifecycle.md); do not clear logs. For file logs use each role's rotation settings: IIS W3C site Logging (daily/size or configured schedule), NPS accounting properties and protected retention, WSUS/servicing logs managed by components. Retention means how long records remain; rollover means closing current file and starting a new one. Monitor disk usage, receiver checkpoints, duplicate ingestion and lost records at rotation. Do not manually rename live logs or ingest certificate/private secret backup files.

## 4. Correlate without confusing events with outcomes

```powershell
$start = (Get-Date).AddMinutes(-15)
Get-WinEvent -FilterHashtable @{LogName='Security';Id=6272,6273,4697,4688;StartTime=$start} -MaxEvents 100 |
    Select-Object TimeCreated,MachineName,ProviderName,Id,RecordId
$e = Get-WinEvent -FilterHashtable @{LogName='Security';Id=6273;StartTime=$start} -MaxEvents 1 -ErrorAction SilentlyContinue
if ($e) {
    ([xml]$e.ToXml()).Event.EventData.Data | Select-Object Name,'#text'
}
```

Select the relevant role and exact time before broad queries. A successful NPS decision plus an RDS session or IIS request requires a join by host, account, time and available session identifiers; RADIUS identifier, logon ID, PID and record ID are scoped and can be reused, not globally unique. Retain raw XML in authorized storage; SIEM normalized actor, target, authentication result, application and source peer mappings must be verified against actual source. For IIS use #Fields line and UTC time; for accounting use session and NAS plus identity. Distinguish collector receipt/ingestion time from event generation.

## 5. Run a local read-only snapshot

[Get-ServerRoleSnapshot.ps1](../scripts/Get-ServerRoleSnapshot.ps1) reads local feature, selected service, relevant network listener and bounded event metadata. Run locally under appropriate permissions:
```powershell
.\Get-ServerRoleSnapshot.ps1 -Role NPS -Minutes 30 -MaxRows 30
.\Get-ServerRoleSnapshot.ps1 -Role All -Minutes 15 -MaxRows 50 |
    ConvertTo-Json -Depth 8
```

Success does not prove role health. NoEvents means no matching event returned in the interval; NotPresent means channel absent as reported by the query; QueryFailed means insufficient access or unexpected error; ChannelDisabled means not enabled; PossiblyTruncated means the bounded query exceeded MaxRows. Script intentionally omits raw messages, secret config and command lines. Output still reveals host and topology—protect it. It does not enable audit or send anything to SIEM.

## 6. Missing-event drill

Generate one authorized known marker (e.g. lab print, IIS request, NPS decision). Check local logs first on the actual workload host, then export or query collector, then SIEM raw and parsed event. If text logs exist but WEF has no record, collect text separately. If source missing, check policy, provider, role feature, permissions, log overwrite and actual action. If source present but SIEM missing, check subscription XPath/agent include rules, bookmark/checkpoint, file path rotation, channel rights, queue, transport and receiver health. If parsed event is missing but raw exists, check parser/source type, time window and field mapping. Restore only lab configuration; preserve evidence. Live test pending.

References: [Advanced audit policies](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/advanced-security-audit-policy-settings) · [Get-WinEvent](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.diagnostics/get-winevent) · [WEF](https://learn.microsoft.com/en-us/windows/security/operating-system-security/device-management/use-windows-event-forwarding-to-assist-in-intrusion-detection).
