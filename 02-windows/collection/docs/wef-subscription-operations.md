# WEC subscription internals: selectors, delivery, bookmarks and wecutil

**Chapter 18 · Further study 18.04**

[Main book](collection-complete.md) · [← WEF setup](wef-subscriptions.md) · [Next → Sysmon](sysmon-implementation.md)

> Read [17.04 XPath](../../logging/docs/event-query-tools.md); use only dedicated lab subscription. Live validation pending.

## 1. Subscription configuration versus runtime

```mermaid
flowchart LR
    G["GPO: where to discover"] --> M["Subscription manager"]
    S["Allowed source ACL / certificate subjects"] --> M
    M --> Q["QueryList + enabled / delivery / format"]
    Q --> E["Source reader and retained events"]
    E --> D["WS-Man batch / heartbeat"]
    D --> L["Destination channel + collector runtime"]
    D --> B["Subscription progress (bookmark)"]
```

A subscription ID names a policy on WEC. QueryList describes source records, not destination log. AllowedSourceDomainComputers authorizes sending (not reading source channel). Source list/runtime changes as machines enroll. ReadExistingEvents controls initial reading behavior; it is not a rewind command for an active bookmark. A heartbeat is communication without necessarily any matching records. A channel selector changes coverage; preserve change history as evidence.

| Command | Purpose |
|---|---|
| wecutil qc | Initialize WEC on approved collector |
| wecutil es | Enumerate subscription names |
| wecutil gs NAME /f:xml | Current configured values/export |
| wecutil gr NAME | Runtime for enrolled sources; status/error, timestamp |
| wecutil gr NAME CL01.lab.example | Scope runtime to source |
| wecutil cs FILE | Create from full Subscription XML, not QueryList alone |
| wecutil ss NAME /e:false | Disable named subscription |
| wecutil ss NAME /q:QUERY | Replace selection, reviewed lab only |
| wecutil ss /c:FILE | Update using full subscription XML; compare owner/current first |
| wecutil rs NAME CL01.lab.example | Retry specific failed source after fixing cause |
| wecutil ds NAME | Delete named subscription, destroys subscription state; never troubleshooting first step |

Check local wecutil /? and command-specific help; every mutation requires explicit lab ownership. Save exact XML before change (contains topology/identities); use UTF-8 XML via PowerShell rather than output redirection that may encode differently. Verify exit code and parse exported XML.

```powershell
$sub = 'HB-App-Lab'
$s = @(wecutil.exe gs $sub /f:xml)
if ($LASTEXITCODE -ne 0) { throw 'Get subscription failed' }
[xml]$cfg = $s -join [Environment]::NewLine
$cfg.Subscription | Select SubscriptionId,SubscriptionType,Enabled,ConfigurationMode,ContentFormat,LogFile,ReadExistingEvents
wecutil.exe gr $sub
```

## 2. Select events at source

Example multi-channel query, with no broad wildcard: DC Security logons/changes plus source System service installs and Sysmon process creation where installed. In practice split subscriptions by host role if channel isn't present or security permissions differ. Avoid deployment of Sysmon query to hosts where it isn't installed. Test XML with Get-WinEvent on each intended source (admin check not same as actual service identity). Never filter via displayed localized message alone.

```xml
<QueryList>
  <Query Id="0" Path="Security">
    <Select Path="Security">*[System[Provider[@Name='Microsoft-Windows-Security-Auditing'] and (EventID=4624 or EventID=4625 or EventID=4720)]]</Select>
  </Query>
  <Query Id="1" Path="System">
    <Select Path="System">*[System[Provider[@Name='Service Control Manager'] and EventID=7045]]</Select>
  </Query>
  <Query Id="2" Path="Microsoft-Windows-Sysmon/Operational">
    <Select Path="Microsoft-Windows-Sysmon/Operational">*[System[Provider[@Name='Microsoft-Windows-Sysmon'] and EventID=1]]</Select>
  </Query>
</QueryList>
```

Select adds matching events; Suppress removes matches in the corresponding query/channel. Use exact field names/version where filtering EventData. Example target a network logon (4624 LogonType 3); not a general production policy:

```powershell
$xpath = "*[System[Provider[@Name='Microsoft-Windows-Security-Auditing'] and EventID=4624] and EventData[Data[@Name='LogonType']='3']]"
Get-WinEvent -LogName Security -FilterXPath $xpath -MaxEvents 20
```

Never insert untrusted values directly into XPath. Do not apply short lookback time filters to continuous subscriptions without calculating outage tolerance; old events excluded after a lag can be unrecoverable. Filters before transport reduce bandwidth but lose excluded evidence; keep selection versioned, review detections and exclusions, use positive/negative tests and source/local comparison.

## 3. Delivery choices and timing

Microsoft documents these built-in modes; confirm actual current configuration using gs. Custom /dmi max batch items, /dmlt max latency in milliseconds, /hi heartbeat milliseconds. These are targets, not guarantees.

| Mode | Documented delivery | Typical trade-off |
|---|---|---|
| Normal | Pull, batch of five, timeout 15 minutes | General telemetry with delayed small batches |
| MinLatency | Push, timeout 30 seconds | Earlier delivery, more transactions |
| MinBandwidth | Push, timeout and heartbeat six hours | Low connection frequency, larger backlog |
| Custom | Configured delivery, batch/latency/heartbeat | Match role latency, CPU, memory, recovery |

Refresh at source (seconds) means how often subscription configuration is checked, not batch time. Heartbeat affects stale source detection. Batching changes latency independently of receiver indexing. Push vs pull delivery label does not replace source- vs collector-initiated enrollment. Multiple subscriptions increase connections, resource use and risk of overlapping selections. Group by role and required latency, measure memory and backlog, avoid one subscription per ID.

```powershell
# ONLY exact newly-created HB-App-Lab after saving previous config:
# wecutil.exe ss HB-App-Lab /cm:Custom
# wecutil.exe ss HB-App-Lab /dm:Push /dmi:5 /dmlt:30000 /hi:120000
# wecutil.exe gs HB-App-Lab /f:xml
```

The full sample [18.03 XML](../config/wef-source-lab.template.xml) declares these settings coherently. For rollback restore original XML via authorized configuration owner, not generic defaults; confirm subscription state, credentials (not necessarily exported), and runtime. If recreating a subscription, progress may be reset.

## 4. Event format and destination

RenderedText includes rendering metadata/messages where available and tends to increase size. Events format reduces rendering reliance but consumer needs matching provider metadata to display familiar descriptions. XML payload and typed fields may be present even if display fails. WEC destination is commonly ForwardedEvents; approved custom channels require supported channel configuration and permissions. Collector's EVTX is not identical to original source file. Preserve original Computer/provider/channel/version/time plus source record identifier **where actually preserved**, and separately collector ID and receipt time. Do not replace Computer with collector hostname.

Bookmarks are internal subscription progress, not a file-offset or destination ACK. Deleting/recreating subscription, changing scope, reinstall/reset, rollover or unavailable source can produce replay or loss. WEC writes into a finite channel; SIEM reader must keep up separately. Do not delete a subscription to repair a missing marker before checking whether retention has already expired.

## 5. Troubleshoot per source, not per service

```powershell
wecutil.exe gr HB-App-Lab
Get-WinEvent -ListLog '*EventCollector*','*ForwardingPlugin*' -Force -ErrorAction Continue |
    Select LogName,IsEnabled,RecordCount
# On source:
Get-WinEvent -LogName 'Microsoft-Windows-Eventlog-ForwardingPlugin/Operational' -MaxEvents 30 |
    Select TimeCreated,Id,LevelDisplayName,Message
# On collector:
Get-WinEvent -ListLog ForwardedEvents |
    Select LogName,LogMode,MaximumSizeInBytes,OldestRecordNumber,RecordCount
```

| Runtime symptom | Check first |
|---|---|
| No registered machine | Source policy target, refresh, DNS, authentication and allowed group |
| Subscription active, no records | Source query, provider, channel ACL, ReadExistingEvents, delivery latency |
| Inactive / error | Last error, last heartbeat, local WinRM/forwarding logs; fix cause before retry |
| Source works, collector cannot render | Format, provider metadata, XML |
| WEC healthy, SIEM stale | ForwardedEvents reader identity/filter/bookmark and next transport |
| Duplicate source event | Overlapping subscriptions, direct plus WEF route, replay; compare original record context |

To end test, verify exact subscription ID and ownership then use wecutil ss HB-App-Lab /e:false, and wecutil ds HB-App-Lab only when finished; retain evidence. Never clear shared channel. Next: [Sysmon](sysmon-implementation.md).

References: [wecutil syntax](https://learn.microsoft.com/en-us/windows/win32/wec/wecutil) · [WEF performance settings](https://learn.microsoft.com/en-us/troubleshoot/windows-server/admin-development/configure-eventlog-forwarding-performance) · [Event query schema](https://learn.microsoft.com/en-us/windows/win32/wes/queryschema-schema).
