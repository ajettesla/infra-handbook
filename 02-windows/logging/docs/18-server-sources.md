# Choose a service and check its channels

<span id="service-and-application-logging-by-role"></span>

**How-to** · Intermediate · Server 2022 and Windows 11  
[Course home](README.md) · [Lab status](README.md#test-status) · [Glossary](glossary.md)

The client, the web server and the directory server can each tell a different part of the same story. Start on the machine making the decision.

## Find the matching guide

| Find this service | Main evidence |
|---|---|
| [6.2 · AD accounts, computers and groups](02-domain-controller.md) | 4720, 4728, 4732 and 4756 |
| [6.3 · AD object changes and access](03-directory-objects.md) | 5136 vs 4662 |
| [6.4 · AD scope and replication](09-directory-scope.md) | Object scope and replication |
| [6.5 · LDAP and directory diagnostics](10-ntds-ldap.md) | 2889 and 1644 |
| [6.6 · AD FS sign-in and token auditing](05-adfs-auditing.md) | AD FS Auditing 1200–1207, Admin 364 |
| [6.7 · NTLM, Kerberos and logon results](06-authentication.md) | 4768, 4769, 4776 and destination 4624 |
| [6.8 · Kerberos, Netlogon and TLS traces](11-auth-traces.md) | One short diagnostic capture |
| [6.9 · AD CS issuance and template auditing](12-certificates.md) | CA filter, 4886 and 4887 |
| [6.10 · WMI and WinRM logging](13-remote-access.md) | WMI Activity and management channel |
| [6.11 · Remote Desktop and gateway sessions](rdp.md) | 1149, type 10, reconnect and disconnect |
| [6.12 · NPS, RADIUS and VPN accounting](nps.md) | 6272, 6273 and accounting files |
| [6.13 · Firewall decisions and changes](firewall.md) | 5156, 5157 and profile file |
| [6.14 · Registry value auditing](16-registry-files.md) | Value change 4657 |
| [6.15 · NTFS files and network shares](files-shares.md) | 4663, 5140 and 5145 |
| [6.16 · Device attachment and removable files](removable.md) | 6416 and audited access |
| [6.17 · DNS changes, queries and debug files](17-dns-dhcp.md) | Zone changes, queries and debug |
| [6.18 · DHCP lease and configuration logging](dhcp.md) | Lease files, role and client |
| [6.19 · Service installation and state](services.md) | 4697 compared with 7045 |
| [6.20 · Scheduled task changes and execution](tasks.md) | 4698–4702 vs history |
| [6.21 · Lock, unlock and clock changes](desktop.md) | 4800, 4801 and 4616 |
| <span id="iis-web-access-and-failed-request-tracing"></span> [6.22 · IIS access logs and request tracing](iis.md) | W3C request and failed request trace |
| <span id="defender-applocker-and-app-control-for-business"></span> [6.23 · Defender Antivirus activity](defender.md) | Scan state and product events |
| [6.24 · AppLocker and App Control decisions](app-control.md) | Audit vs blocked applications |
| <span id="bitlocker-and-windows-laps"></span> [6.25 · BitLocker protection history](bitlocker.md) | Protection and encryption state |
| [6.26 · Windows LAPS backup and read audits](laps.md) | Backup vs directory access |
| <span id="print-downloads-and-updates"></span> [6.27 · Print jobs and queues](print.md) | PrintService 307 |
| [6.28 · Background transfer jobs](bits.md) | Transfer history and job ID |
| [6.29 · Windows Update activity](updates.md) | Update results and ETL |
| <span id="virtualization-and-high-availability"></span> [6.30 · Hyper-V host and guest events](hyper-v.md) | VM ID and host activity |
| [6.31 · Cluster membership and health](clustering.md) | Membership 1135 |
| <span id="entra-connect-sync"></span> [6.32 · Entra Connect Sync operations](entra-connect.md) | Import through export |
| <span id="exchange-server-on-premises"></span> [6.33 · Exchange Server audit and transport logs](exchange.md) | Admin, mailbox and protocol |
| <span id="sql-server"></span> [6.34 · SQL Server audit and diagnostic files](sql-server.md) | Audit and Extended Events |

For an endpoint, see [process creation](process-creation.md), [PowerShell](07-more-sources.md) or [Sysmon](sysmon.md). For a delivery problem use [the decision guide](troubleshooting.md).

## Prerequisites

Use one installed role at a time. The example below uses the PrintService channel. Use [the service-specific guide](#find-the-matching-guide) for other controls.

## Steps

### Check channel names once per host

Use Windows PowerShell with read access to the relevant logs. Start with a [private output folder and baseline](01-log-types.md). Some names are absent on a clean server. Verify the installed component and its actual internal log name. A disabled channel must be enabled by an authorized administrator. The example below makes no changes.

```powershell
$since = Get-Date
$patterns = '*Defender*','*AppLocker*','*CodeIntegrity*','*BitLocker*','*LAPS*',
    '*PrintService*','*Bits-Client*','*WindowsUpdateClient*','*Hyper-V*','*FailoverClustering*'
Get-WinEvent -ListLog $patterns -Force -ErrorAction Continue |
    Sort-Object LogName | Select-Object LogName,IsEnabled,LogType,RecordCount,MaximumSizeInBytes
```

In Event Viewer → Applications and Services Logs → Microsoft → Windows, open the required installed channel → Properties. Record its enabled state and maximum size. For a disabled **Operational** log use Enable Log or the command below after selecting the actual name. Use the same pattern for each standard channel below. For an active channel, skip the change and use the query after a new action.

```powershell
$name = 'Microsoft-Windows-PrintService/Operational'
$initial = Get-WinEvent -ListLog $name -ErrorAction Stop
wevtutil.exe gl $name
# Optional for a disabled lab channel
if (!$initial.IsEnabled) {
    wevtutil.exe sl $name /e:true
    if ($LASTEXITCODE -ne 0) { throw 'Enable failed' }
}
Get-WinEvent -ListLog $name | Select-Object LogName,IsEnabled,RecordCount
# Perform the chosen action on the matching host before querying
Get-WinEvent -FilterHashtable @{LogName=$name;StartTime=$since} -MaxEvents 20 |
    Select-Object TimeCreated,ProviderName,Id,RecordId,Message
```

New events are required after activation. Channel changes generally apply without restarting the application. After testing, restore only the settings you changed. Keep required operational monitoring active. For a temporary, originally disabled channel, first save the evidence, check there is no other owner and then use `wevtutil.exe sl $name /e:false`.

## What you should see

The exact channel name and state appear. A new authorized job can produce a record after activation. File-based sources such as IIS access logs need a file input.

## If it goes wrong

If the channel is missing, verify that the role is installed on this server. If access is denied, check the reader. If enabled but empty, check the required action and [service settings](19-logging-matrix.md).

## Restore and verify

Compare the final enabled state to `$initial.IsEnabled`. Restore the original value through channel Properties if this was only a trial. Recheck normal monitoring.

<span id="references-by-product"></span>

## References

[Microsoft Get-WinEvent](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.diagnostics/get-winevent?view=powershell-7.5) · [Microsoft wevtutil commands](https://learn.microsoft.com/en-us/windows-server/administration/windows-commands/wevtutil)

---

**Next** · [6.2 · AD accounts, computers and groups](02-domain-controller.md)
