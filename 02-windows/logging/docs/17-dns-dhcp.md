# Trace a DNS lookup and a DHCP lease

Use a lab DNS server, a DHCP server and a console-connected test client on the same isolated network. Both server roles may share a DC, but each service chooses its own output. Verify the roles and scope in [the network lab](../../networking/docs/08-dns-dhcp-and-networking.md). Use a delegated DNS or DHCP administrator for service settings and a local administrator for channel changes. Store [the baseline](01-log-types.md) in `$out` first.

## DNS has four separate views

| Question | Record to inspect | Starting state and cost |
|---|---|---|
| Who changed a zone or record? | DNS server Audit. For AD-integrated zones also inspect [DC 5136](09-directory-scope.md) | Server Audit normally enabled. DC evidence needs its own object rule |
| What did this server receive or return? | DNS server Analytical | Disabled by default. Potentially many records for each lookup |
| Which packets need closer inspection? | DNS debug text file | Disabled by default. Contains names, addresses and possibly full packet data |
| Which application asked? | DNS client Operational, [Sysmon 22](07-more-sources.md) with a matching rule on the requesting host | Separate client settings. Resolver cache and application-specific DNS can change the path |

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

### 1. Record changes

In Event Viewer use **Applications and Services Logs → Microsoft → Windows → DNS-Server → Audit**. Enable if disabled and approved, or run `wevtutil.exe sl $aa /e:true`. Use DNS Manager on DNS01 to create one previously unused TXT record named `audit-probe` containing `lab-only` in a disposable forward zone. Write down the zone and time, verify the value and delete only the new record. Do not reuse an existing name.

```powershell
Get-WinEvent -FilterHashtable @{
    LogName=$aa
    Id=515,516,517,518,519,520
    StartTime=(Get-Date).AddMinutes(-15)
} | Select-Object TimeCreated,Id,MachineName,RecordId,Message
```

Look for 515 (created) and 516 (deleted). Removing a whole record set or node can yield 517 or 518. Dynamic updates use 519/520. Compare name, type, zone, TTL [cache lifetime] and values. A DHCP service can submit an update on a client's behalf. A DC audit of the backing `dnsNode` with an audit rule for `dnsRecord` can add actor information. Replication and routine scavenging [cleanup of stale records] can produce different observations.

### 2. See a query and response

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

### 3. Debug only one client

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

## DHCP has separate lease, service and client records

### 1. Find each source

On DHCP01, record the current directory, size, disk thresholds and state. On both partners in a failover pair repeat this check. Query the client channels on CL01 separately.

```powershell
$oldDhcp = Get-DhcpServerAuditLog
$oldDhcp | Format-List *
$oldDhcp | Export-Clixml "$out\dhcp-before.xml" -NoClobber
Get-DhcpServerInDC
Get-DhcpServerv4Scope
Get-DhcpServerv4Failover
Get-DhcpServerv4DnsSetting
Get-WinEvent -ListLog '*DHCP*' -Force |
    Select-Object LogName,IsEnabled,RecordCount,MaximumSizeInBytes
```

`Get-DhcpServerInDC` lists servers recorded as authorized in AD. Check changes against the approved inventory. For directory-level evidence review the NetServices container under Services in the Configuration partition with a narrowly matched [AD object audit rule](03-directory-objects.md). The inventory alone cannot say when an entry changed.

Use **DHCP Manager → server → IPv4 → Properties → General → Enable DHCP audit logging** and review the audit path under **Advanced**. For the command alternative, first create a dedicated local directory and allow the DHCP service to write and authorized collectors to read. The example budget covers the set of audit files. Keep a separate limit for collected copies.

```powershell
$settings = @{Enable=$true; Path='D:\LabLogs\DHCP'; MaxMBFileSize=100}
Set-DhcpServerAuditLog @settings -WhatIf
# Run only after confirming the folder and service access
Set-DhcpServerAuditLog @settings
Get-DhcpServerAuditLog | Format-List *
```

Check service prompts and the active file after a new transaction. Schedule any requested DHCP service restart in a maintenance window. Verify the partner is healthy before restarting a server. A new path with no writes may indicate permissions, a pending service refresh or the wrong server. Default IPv4 files are usually under `%SystemRoot%\System32\dhcp\DhcpSrvLog-*.log`. Daily names repeat weekly. Protect and collect them before reuse.

### 2. Follow a lease through DNS

Use `ipconfig.exe /all` on a local console to find the DHCP-enabled test adapter and selected server. Record the MAC, lease times, hostname and IP. Wait for renewal or run `ipconfig.exe /renew "Ethernet"` for that disposable adapter only. Avoid releasing a remote management address. A renewal can change connectivity. On the server check the scope and newest text.

```powershell
Get-DhcpServerv4Lease -ScopeId 192.0.2.0 |
    Select-Object IPAddress,HostName,ClientId,LeaseExpiryTime,AddressState
$path = [Environment]::ExpandEnvironmentVariables((Get-DhcpServerAuditLog).Path)
$latest = Get-ChildItem -LiteralPath $path -Filter 'DhcpSrvLog-*.log' |
    Sort-Object LastWriteTime -Descending | Select-Object -First 1
Get-Content -LiteralPath $latest.FullName -TotalCount 40
Get-Content -LiteralPath $latest.FullName -Tail 12
```

Use the actual header as the record dictionary. Typical IPv4 **text codes** include 10 new assignment, 11 renewal, 12 release and 30/31/32 DNS update request, failure and success. They are separate from Windows Event IDs. DNS updates depend on scope and client settings. A renewal need not trigger a change. Match the address, client identifier, host and lease interval to the DNS update and to later logons. Store source timezone and server name. One IP can identify different clients at different times.

### 3. Service health and configuration

In **Applications and Services Logs → Microsoft → Windows** locate DHCP Server Admin and Operational, plus DHCP Client logs on CL01. Use the exact returned internal names, including separators. For a disabled approved operational log, use `wevtutil.exe sl "<returned name>" /e:true` and verify with `gl`. Check the role-specific logs and System for authorization errors, scope changes, database faults or partner state changes.

```powershell
$logs = Get-WinEvent -ListLog '*DHCP*' -Force |
    Where-Object { $_.IsEnabled -and $_.LogName -match '(Admin|Operational)$' }
foreach ($log in $logs) {
    Get-WinEvent -FilterHashtable @{LogName=$log.LogName; StartTime=(Get-Date).AddHours(-2)} -MaxEvents 20 |
        Select-Object MachineName,LogName,Id,TimeCreated,Message
}
```

Check 20252/20253 messages for failover state context where present. Read both partner names, old and new states and time. Confirm with `Get-DhcpServerv4Failover`. Use scheduled transitions or historical evidence. Never take down a partner for a log test. On an unused test scope record the old description, edit that description once, inspect the Operational change and restore it.

### 4. Collect and restore

Use a [file input](08-delivery.md) for daily text. Identify headers separately, retain empty columns and use a CSV-aware parser. Verify new lines, file rotation, resumed reads and a reused weekday filename. Use a Windows event input for Admin and Operational. On completion compare the saved values with the active settings, restore only lab changes via DHCP Manager or `Set-DhcpServerAuditLog -Enable $oldDhcp.Enable -Path $oldDhcp.Path -MaxMBFileSize $oldDhcp.MaxMBFileSize` after checking the saved properties. Confirm new writes at the original location and undo temporary client channel changes.

## References

- [DNS audit, analytical event table and debug settings](https://learn.microsoft.com/en-us/windows-server/networking/dns/dns-logging-and-diagnostics)
- [Set-DnsServerDiagnostics and packet options](https://learn.microsoft.com/en-us/powershell/module/dnsserver/set-dnsserverdiagnostics)
- [DHCP audit log configuration and size](https://learn.microsoft.com/en-us/powershell/module/dhcpserver/set-dhcpserverauditlog)
- [DHCP failover events](https://learn.microsoft.com/en-us/windows-server/networking/technologies/dhcp/dhcp-failover-events)
- [DHCP server events](https://learn.microsoft.com/en-us/windows-server/networking/technologies/dhcp/dhcp-server-events)

