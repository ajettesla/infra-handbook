# Implement Windows Event Forwarding: source and collector initiated

**Chapter 18 · Further study 18.03**

[Main book](collection-complete.md) · [← Transport and trust](wef-transport-security.md) · [Next → Query and delivery](wef-subscription-operations.md)

> Live validation pending. Use three disposable, domain-joined machines: DC01, CL01, WEC01 in LAB.EXAMPLE. Console access, approved lab OU and separate restricted evidence directory. Do not use a production collector.

## 1. Build only what is necessary

```mermaid
flowchart TD
    D["DC01: domain, DNS, lab group and GPO"] --> C["CL01$ authorized in group"]
    D --> G["Computer GPO: Subscription Manager URL"]
    G --> C
    C -->|"WinRM / Kerberos 5985"| W["WEC01: WinRM listener + Wecsvc"]
    W --> S["HB-App-Lab subscription: Application provider HB-WEF-Lab ID 901"]
    S --> F["ForwardedEvents"]
    C --> Q["Generate unique 901 + negative 902 marker"]
    Q --> C
```

Roles: DC01 authenticates, CL01 creates records, WEC01 receives. WEC01 should not automatically forward its own ForwardedEvents recursively. Start with one low-volume Application source: audit policy changes not needed. Once proven, use Security 4688 separately.

### Before changes

On each host capture EventLog/WinRM/Wecsvc start mode/state, existing listeners, firewall rules and profile, existing policy and subscriptions, ForwardedEvents config. Use separate lab GPO/group/subscription, no existing names. If another owner's settings are present, stop and use a different lab VM. Save outputs to restricted storage; do not expose SDDL or identities publicly.

```powershell
Get-CimInstance Win32_Service | Where-Object Name -in 'EventLog','WinRM','Wecsvc' |
    Select Name,State,StartMode,StartName
winrm.exe enumerate winrm/config/listener
Get-NetFirewallRule -DisplayGroup 'Windows Remote Management' -ErrorAction Continue |
    Select Name,Enabled,Profile,Direction,Action
# On WEC01 if Wecsvc running:
wecutil.exe es
wevtutil.exe gl ForwardedEvents /f:xml
```

### Collector WEC01

Elevated in disposable VM: run winrm quickconfig (only if missing appropriate approved listener) and wecutil quick-config; inspect prompts and changes. Quickconfig may start service, create listener, enable firewall rules; restrict firewall scope to domain profile and authorized source addresses, using baseline owner. Wecutil qc configures collector service and channel; do not assume it creates every required WinRM setting.

```powershell
# Run only on fresh authorized WEC01 (not a live collector)
winrm.exe quickconfig
if ($LASTEXITCODE -ne 0) { throw 'WinRM setup failed' }
wecutil.exe qc
if ($LASTEXITCODE -ne 0) { throw 'WEC setup failed' }
Get-Service WinRM,Wecsvc,EventLog
winrm.exe enumerate winrm/config/listener
wevtutil.exe gl ForwardedEvents
```

Verify WEC01 name/port from CL01. Log size must cover unread data; size per [18.08](collection-reliability.md), do not blindly shrink a larger log.

### Domain DC01: authorize a specific source

Use AD Users and Computers on lab OU or the ActiveDirectory module. Create new nonprivileged Global Security group HB-WEF-Sources in lab OU and add only CL01 computer (Object Types → Computers). Confirm group SID and member distinguished name. Refresh machine authentication via approved reboot of CL01 if required (do not purge tickets on production). The source user signing in is not the machine membership.

```powershell
# Read-only after creation in ADUC:
$g = Get-ADGroup -Identity 'HB-WEF-Sources'
$g | Select Name,SID,GroupCategory,GroupScope
Get-ADGroupMember $g | Select Name,objectClass,DistinguishedName
```

Group SID goes in subscription allowed source descriptor, not the NTFS ACL. Use exact group and no broad Domain Computers for isolated lab.

## 2. Create source-initiated subscription (GUI or CLI, choose one)

**GUI:** On WEC01 Event Viewer → Subscriptions → Create Subscription. Name HB-App-Lab, destination Forwarded Events, Source computer initiated → Select Computer Groups; add only HB-WEF-Sources and remove default broader groups if present. Select Events → XML → Edit query manually → paste [wef-application-query.xml](../config/wef-application-query.xml). Advanced: Minimize Latency, HTTP in trusted domain, Rendered Text, do not read existing events. Save. Check wecutil gs and confirm allowed group SID and query before source enrolls.

**CLI alternative:** Keep [wef-source-lab.template.xml](../config/wef-source-lab.template.xml) as a non-runnable template. Set exact group SID from DC01, not a copied generic SID or default. Run from repo collection directory on WEC01; require the subscription name not already present, output a unique file. No literal secrets in XML.

```powershell
$groupSid = Read-Host 'Enter verified HB-WEF-Sources group SID'
if ($groupSid -notmatch '^S-1-5-21-\d+-\d+-\d+-\d+$') { throw 'Invalid domain group SID' }
if (($groupSid.Split('-')[-1] -as [int]) -lt 1000) { throw 'Use an actual custom lab group' }
$resolved = ([Security.Principal.SecurityIdentifier]$groupSid).Translate([Security.Principal.NTAccount])
if ($resolved.Value -notlike '*\HB-WEF-Sources') { throw 'Wrong group' }
$subs = @(wecutil.exe es)
if ($LASTEXITCODE -ne 0 -or $subs -contains 'HB-App-Lab') { throw 'Check existing subscriptions' }
$xml = Get-Content -LiteralPath .\config\wef-source-lab.template.xml -Raw
$xml = $xml.Replace('REPLACE_WITH_LAB_GROUP_SID',$groupSid)
[xml]$validated = $xml
$out = Join-Path $env:TEMP ('HB-WEF-'+[guid]::NewGuid().ToString('N')+'.xml')
$xml | Set-Content -LiteralPath $out -Encoding UTF8
wecutil.exe cs $out
if ($LASTEXITCODE -ne 0) { throw 'Create failed; inspect configuration' }
wecutil.exe gs HB-App-Lab /f:xml
```

ReadExistingEvents false means start with newly available matching events, not import entire history. Do not generate marker until active.

## 3. Source enrollment using Group Policy

On DC01 GPMC create GPO HB-WEF-Enrollment linked only to lab computer OU. Computer Configuration → Policies → Administrative Templates → Windows Components → Event Forwarding → Configure target Subscription Manager → Enabled → Show → add:

```text
Server=http://WEC01.lab.example:5985/wsman/SubscriptionManager/WEC,Refresh=60
```

Refresh seconds is configuration discovery, not event latency. Set WinRM service startup appropriate to lab by computer policy or on isolated CL01 after recording original; source-initiated WEF does not require opening inbound WinRM on every endpoint simply for enrollment. For the initial Application query ensure Network Service can read the channel. For Security use approved Event Log Readers membership where required, and preserve existing group members. Do not replace the Event Log Readers group with only one account. On localized Windows use built-in SID S-1-5-32-573 to find the local group; Network Service SID S-1-5-20. Inspect before changing.

```powershell
# CL01 (elevated)
gpupdate.exe /target:computer
gpresult.exe /scope computer /r
Get-ItemProperty -LiteralPath 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\EventLog\EventForwarding\SubscriptionManager' -ErrorAction Continue
Get-Service WinRM,EventLog
Get-LocalGroup -SID 'S-1-5-32-573' | Get-LocalGroupMember
wevtutil.exe gl Application
Get-WinEvent -LogName 'Microsoft-Windows-Eventlog-ForwardingPlugin/Operational' -MaxEvents 20 |
    Select TimeCreated,Id,LevelDisplayName,Message
```

If WinRM disabled, use scoped policy or authorized change on CL01; acknowledge that this changes service availability. Check policy ownership and ACL before modifying. A GPO setting in GPMC is not proof of applied GPO. On source check plugin events (104 successfully contacted manager; 100 subscription created on documented flows; inspect actual provider/message). On WEC01:

```powershell
wecutil.exe es
wecutil.exe gs HB-App-Lab
wecutil.exe gr HB-App-Lab
```

Wait for actual activation before creating test records. A runtime status of Active is not proof the selected event exists.

## 4. Prove positive and negative

On fresh CL01 check source HB-WEF-Lab not already registered to a different application. eventcreate may register it in Application; keep synthetic records/source until disposable VM teardown. Use exact commands in elevated lab shell:

```powershell
$run = [guid]::NewGuid().ToString('N')
$start = Get-Date
$yes = 'HB-WEF-'+$run+'-positive'
$no  = 'HB-WEF-'+$run+'-negative'
eventcreate.exe /L APPLICATION /SO HB-WEF-Lab /T INFORMATION /ID 901 /D $yes
if ($LASTEXITCODE -ne 0) { throw 'Marker creation failed' }
eventcreate.exe /L APPLICATION /SO HB-WEF-Lab /T INFORMATION /ID 902 /D $no
if ($LASTEXITCODE -ne 0) { throw 'Control creation failed' }
Get-WinEvent -FilterHashtable @{
    LogName='Application';ProviderName='HB-WEF-Lab';Id=901,902;StartTime=$start
} | Where-Object { $_.ToXml().Contains($run) } |
    Select MachineName,LogName,RecordId,Id,TimeCreated,ProviderName
$run
```

On WEC01 after configured delivery window and runtime healthy, use same run value:

```powershell
$run = Read-Host 'Run ID from CL01'
if ($run -notmatch '^[a-fA-F0-9]{32}$') { throw 'Invalid marker' }
Get-WinEvent -FilterHashtable @{
    LogName='ForwardedEvents';ProviderName='HB-WEF-Lab';Id=901,902
    StartTime=(Get-Date).AddMinutes(-15)
} -MaxEvents 200 | Where-Object { $_.ToXml().Contains($run) } |
    Select MachineName,LogName,ProviderName,Id,RecordId,TimeCreated,Message
```

Expected source two records; collector positive 901 only, because exact selector excludes 902. Confirm actual Computer XML, original event time, provider, channel and marker. Absence of 902 in a bounded/time-limited query alone is not proof a broader subscription does not collect it; verify scope and other subscriptions, narrow query or use 18.09. Do not assume collector RecordId equals original. If no marker, inspect source policy, provider, time and delivery before changing filters. Use [17.10](../../logging/docs/logging-investigation.md).

## 5. Collector-initiated alternative

```mermaid
sequenceDiagram
    participant W as WEC01
    participant S as CL01 WinRM
    participant E as CL01 Event Log
    W->>S: Authenticate collector to named source
    S->>E: Authorized event subscription/read
    E-->>S: Selected event records
    S-->>W: WS-Man delivery
```

On isolated CL01 ensure approved WinRM listener and restricted inbound firewall from WEC01. Authorize collector machine account LAB\WEC01$ (when Default/Machine Account) in source's Event Log Readers group where required and verify channel ACL. Do not use a domain admin account. Event Viewer on WEC01 → Subscriptions → create unique HB-App-Pull → Collector initiated → Select Computers → CL01.lab.example → Test. Choose machine account (or approved delegated account via supported credential UI, not command line). Select same Application query. Choose delivery settings, ensure source attached, verify gr. Disable the source-initiated test first (preserve config) so both do not duplicate the marker. No SubscriptionManager GPO needed for collector-initiated. If authorized source denied, examine the actual identity and source ACL/WinRM.

## 6. Cleanup and extension

- Export original configs (gs /f:xml), record evidence; disable or delete only subscription you created after explicit verification. Example commands in 18.04.
- Unlink/remove only lab GPO and source group after confirming not used elsewhere; refresh lab CL01 and inspect applied policy. Revert only membership you added, not all members. Restore prior authorized service/firewall/listener state only if no other change owner; easier revert disposable snapshots. Do not clear ForwardedEvents or Application.
- Move to [Security 4688 query](../config/wef-process.xml) as separate reviewed subscription with source Security permissions, Process Creation and optional command-line auditing per [17.05](../../logging/docs/audit-policy-implementation.md). Only after source and collector records confirmed, attach an agent on WEC01.

References: [Source-initiated steps and XML](https://learn.microsoft.com/en-us/windows/win32/wec/setting-up-a-source-initiated-subscription) · [Collector-initiated](https://learn.microsoft.com/en-us/windows/win32/wec/creating-an-event-collector-subscription) · [wecutil](https://learn.microsoft.com/en-us/windows-server/administration/windows-commands/wecutil).
