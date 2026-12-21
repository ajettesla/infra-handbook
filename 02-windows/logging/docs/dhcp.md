# DHCP lease and configuration logging

**How-to** · Advanced · Server 2022 lab  
[Course home](README.md) · [Lab status](README.md#test-status) · [Glossary](glossary.md)

A lease tells you which device received an address during an interval. A user sign-in requires separate evidence.

## Prerequisites

Use a lab DHCP server and a console-connected test client on the same isolated network. Verify the roles and scope in [the network lab](../../networking/docs/08-dns-dhcp-and-networking.md). Use a delegated DNS or DHCP administrator for service settings and a local administrator for channel changes. Store [the baseline](01-log-types.md) in `$out` first. Identify a disposable client with local console access.

## Steps

#### 1. Find each source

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

#### 2. Follow a lease through DNS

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

#### 3. Service health and configuration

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

#### 4. Collect and restore

Use a [file input](bindplane.md) for daily text. Identify headers separately, retain empty columns and use a CSV-aware parser. Verify new lines, file rotation, resumed reads and a reused weekday filename. Use a Windows event input for Admin and Operational. On completion compare the saved values with the active settings, restore only lab changes via DHCP Manager or `Set-DhcpServerAuditLog -Enable $oldDhcp.Enable -Path $oldDhcp.Path -MaxMBFileSize $oldDhcp.MaxMBFileSize` after checking the saved properties. Confirm new writes at the original location and undo temporary client channel changes.

## What you should see

Compare a lease or renewal row with the client address, client identifier, assigned IP, timestamp and server. Check the file header for field order.

## If it goes wrong

Inspect both failover partners, the real audit folder and disk thresholds. Verify dates and local time. A client can reuse a valid lease without contacting the server.

## Restore and verify

Restore the saved audit options and trial file input only. Verify an ordinary renewal without forcing an outage.

## References

- [DHCP audit log configuration and size](https://learn.microsoft.com/en-us/powershell/module/dhcpserver/set-dhcpserverauditlog)
- [DHCP failover events](https://learn.microsoft.com/en-us/windows-server/networking/technologies/dhcp/dhcp-failover-events)
- [DHCP server events](https://learn.microsoft.com/en-us/windows-server/networking/technologies/dhcp/dhcp-server-events)

---

**Next** · [6.19 · Service installation and state](services.md)
