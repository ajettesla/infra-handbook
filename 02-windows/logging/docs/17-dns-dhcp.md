# DNS changes, queries and debug files

<span id="trace-a-dns-lookup-and-a-dhcp-lease"></span>

**How-to** · Advanced · Server 2022 lab  
[Course home](README.md) · [Lab status](README.md#test-status) · [Glossary](glossary.md)

A zone edit, a DNS question and a packet trace answer different questions. Select just the source needed.

## Prerequisites

Use a lab DNS server and a console-connected test client on the same isolated network. Verify the roles and scope in [the network lab](../../networking/docs/08-dns-dhcp-and-networking.md). Use a delegated DNS or DHCP administrator for service settings and a local administrator for channel changes. Store [the baseline](01-log-types.md) in `$out` first. For a [DHCP lease](dhcp.md) use its own file and channels.

## Steps

### DNS has four separate views

| Question | Record to inspect | Starting state and cost |
|---|---|---|
| Who changed a zone or record? | DNS server Audit. For AD-integrated zones also inspect [DC 5136](09-directory-scope.md) | Server Audit normally enabled. DC evidence needs its own object rule |
| What did this server receive or return? | DNS server Analytical | Disabled by default. Potentially many records for each lookup |
| Which packets need closer inspection? | DNS debug text file | Disabled by default. Contains names, addresses and possibly full packet data |
| Which application asked? | DNS client Operational, [Sysmon 22](sysmon.md) with a matching rule on the requesting host | Separate client settings. Resolver cache and application-specific DNS can change the path |

Run on DNS01. Use the actual log names and paths printed on this build. Display names can differ. A missing server log on CL01 is expected.

```powershell
Get-WindowsFeature DNS,DHCP
Get-WinEvent -ListLog '*DNS*' -Force |
    Select-Object LogName,IsEnabled,LogType,MaximumSizeInBytes,LogFilePath
$aa = 'Microsoft-Windows-DNSServer/Audit'
$an = 'Microsoft-Windows-DNSServer/Analytical'
wevtutil.exe gl $aa
wevtutil.exe gl $an
Get-DnsServerDiagnostics | Export-Clixml "$out\dns-before.xml" -NoClobber
Get-DnsServerZone | Select-Object ZoneName,ZoneType,IsDsIntegrated,IsReverseLookupZone
```

#### 1. Record changes

In Event Viewer use **Applications and Services Logs → Microsoft → Windows → DNS-Server → Audit**. Enable if disabled and approved, or run `wevtutil.exe sl $aa /e:true`. Use DNS Manager on DNS01 to create one previously unused TXT record named `audit-probe` containing `lab-only` in a disposable forward zone. Write down the zone and time, verify the value and delete only the new record. Do not reuse an existing name.

```powershell
Get-WinEvent -FilterHashtable @{
    LogName=$aa
    Id=515,516,517,518,519,520
    StartTime=(Get-Date).AddMinutes(-15)
} | Select-Object TimeCreated,Id,MachineName,RecordId,Message
```

Look for 515 (created) and 516 (deleted). Removing a whole record set or node can yield 517 or 518. Dynamic updates use 519/520. Compare name, type, zone, TTL [cache lifetime] and values. A DHCP service can submit an update on a client's behalf. A DC audit of the backing `dnsNode` with an audit rule for `dnsRecord` can add actor information. Replication and routine scavenging [cleanup of stale records] can produce different observations.

#### 2. See a query and response

In the DNS-Server node select **View → Show Analytic and Debug Logs → Analytical → Properties**. Save existing traces before accepting a prompt about losing data. Choose a small, time-limited lab capture, set a size limit and enable logging. For the command alternative use `wevtutil.exe sl $an /e:true` only on an initially disabled lab channel. Verify with `wevtutil.exe gl $an`. No DNS service restart is required for the channel. On CL01 first check `Get-WinEvent -ListLog '*DNS*' -Force`. If needed enable the installed `Microsoft-Windows-DNS-Client/Operational` channel in Event Viewer. Compare a new request with its response.

```powershell
# On CL01, substitute the test DNS address and existing zone
$dns = '192.0.2.53'
$name = 'audit-probe.lab.example'
Resolve-DnsName -Name $name -Type TXT -DnsOnly -Server $dns
Get-WinEvent -FilterHashtable @{
    LogName='Microsoft-Windows-DNS-Client/Operational'
    StartTime=(Get-Date).AddMinutes(-3)
} -MaxEvents 30 | Select-Object TimeCreated,Id,Message
```

Run while the TXT record exists for a positive answer. For a negative answer query a fresh absent name in the same lab zone. Inspect returned status and question name. A negative DNS response can be a correctly completed exchange. Avoid assuming every absent name yields 258. On clients exposing 3008 inspect its query completion fields. Match with Sysmon 22 by name, host, process and time.

Back on DNS01 stop only the temporary capture you started. If an existing owner manages a trace, obtain their saved copy. Use Event Viewer or read a closed ETL [trace file] oldest first. Keep the provider installed on the reading host for message formatting.

```powershell
# Only when initially disabled and started for this test
wevtutil.exe sl $an /e:false
$trace = (Get-WinEvent -ListLog $an -Force).LogFilePath
$trace = [Environment]::ExpandEnvironmentVariables($trace)
Get-WinEvent -Path $trace -Oldest |
    Where-Object Message -Match 'audit-probe' |
    Select-Object TimeCreated,Id,ProviderName,Message
```

| ID | Interpretation and fields to compare |
|---|---|
| 257, 258, 259 | Successful response, failure, ignored query. Check QNAME, QTYPE, return code, destination and reason. Check the installed provider for inbound query events such as 256 before filtering |
| 260, 261, 262 | Outgoing recursive query [server looks up the answer], incoming response, timeout. Local authoritative answers can skip these |
| 263, 264 | Dynamic update received and response. Compare with Audit 519/520 |
| 265–268 | Incremental zone transfer requests and responses |
| 269–272 | Full zone transfer requests and responses. 270 is an inbound request and 271 an outbound response |
| 273–276 | Notifications and acknowledgements. Compare the peer to the approved secondary servers |

Use existing approved secondary synchronization as a control. Check request **and** response plus transfer result before reporting an unexpected transfer. Preserve the time, addresses and question alongside the transaction ID, which can repeat.

#### 3. Debug only one client

In `dnsmgmt.msc` → server Properties → **Debug Logging**, select incoming and outgoing, queries and responses, UDP and TCP, then filter to the lab client IP. Choose a writable restricted path, rollover [new file after a size limit], a short stop time and a disk limit. The preview below assumes a dedicated server and an existing restricted folder. Check `Get-Help Set-DnsServerDiagnostics -Full` locally before applying a matching configuration. Full packets can include sensitive data.

```powershell
$debugOptions = @{
    EnableLoggingToFile=$true
    FullPackets=$true
    ReceivePackets=$true
    SendPackets=$true
    Queries=$true
    Answers=$true
    TcpPackets=$true
    UdpPackets=$true
    IPFilterList=@('192.0.2.25')
    LogFilePath='D:\LabLogs\DNS\dns.log'
    MaxMBFileSize=32
    EnableLogFileRollover=$true
}
Set-DnsServerDiagnostics @debugOptions -WhatIf
```

After approval, omit `-WhatIf`, repeat one lookup and compare the matching lines. Read `Get-DnsServerDiagnostics` again. Restore the settings you changed from `Import-Clixml "$out\dns-before.xml"` in Properties, including the original filter, file options and capture state. Check disk space after rotation. Do not forward an entire debug capture as routine DNS telemetry [recorded system activity].

## What you should see

A test lookup can appear in the Analytical path. A record change belongs to Audit. Match the name, server, type and test time.

## If it goes wrong

Check resolver caches and the actual server used. A request answered locally may never reach your DNS server. Check whether the trace must be closed first.

## Restore and verify

Restore prior analytical and debug settings, including address filters. Verify resolution still works and the test trace is no longer growing.

## Related lessons

- <span id="dhcp-has-separate-lease-service-and-client-records"></span><span id="1-find-each-source"></span><span id="2-follow-a-lease-through-dns"></span><span id="3-service-health-and-configuration"></span><span id="4-collect-and-restore"></span> [6.18 · DHCP lease and configuration logging](dhcp.md).

## References

- [DNS audit, analytical event table and debug settings](https://learn.microsoft.com/en-us/windows-server/networking/dns/dns-logging-and-diagnostics)
- [Set-DnsServerDiagnostics and packet options](https://learn.microsoft.com/en-us/powershell/module/dnsserver/set-dnsserverdiagnostics)

---

**Next** · [6.18 · DHCP lease and configuration logging](dhcp.md)
