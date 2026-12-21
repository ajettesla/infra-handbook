# WMI and WinRM logging

<span id="wmi-winrm-rdp-gateway-and-firewall-evidence"></span>

**How-to** · Advanced · Server 2022 lab  
[Course home](README.md) · [Lab status](README.md#test-status) · [Glossary](glossary.md)

A successful remote connection can still fail when a user asks a management provider for data. Observe the request on both hosts.

## Prerequisites

Use CL01 and FS01 with a permitted internal management path. For other remote activity use [RDP](rdp.md), [NPS](nps.md) or [firewall](firewall.md).

[Save the earlier policy and channel state](01-log-types.md). Keep the Windows build, shell version and test time with your observations.

## Steps

### WMI and WinRM

WMI [Windows Management Instrumentation] organizes providers in namespaces [named groups of management objects with their own permissions]. CIM [Common Information Model] cmdlets can use WS-Management through WinRM or a separate DCOM [distributed component communication] path. A WinRM test cannot prove DCOM works. Use the [remote administration guide](../../remote-management/docs/11-remote-management.md) for service, listener and firewall setup.

On both endpoints inspect the installed channels. Record IsEnabled before any change. Enable only the missing Operational channels on authorized test hosts. Agree on one UTC time window.

```powershell
Get-WinEvent -ListLog '*WMI-Activity*','*WinRM*' -Force |
    Select-Object LogName,LogType,IsEnabled,RecordCount
wevtutil.exe sl Microsoft-Windows-WMI-Activity/Operational /e:true
wevtutil.exe sl Microsoft-Windows-WinRM/Operational /e:true
Get-Service Winmgmt,WinRM
winrm.exe enumerate winrm/config/listener
auditpol.exe /get /category:"Object Access"
```

On FS01 run `wmimgmt.msc` → WMI Control (Local) → Properties → Security → Root → CIMV2 → Security. Record the effective **Enable Account** and **Remote Enable** rights of a dedicated read-only group. Add only necessary rights on the intended namespace and restrict inbound firewall scope to management clients. Execute Methods, Full Write and administrative membership are unnecessary for a simple inventory when the provider permits reads. Keep DCOM activation restrictions, authentication and packet protection in place. Prefer domain Kerberos and approved encrypted management. Avoid wildcard TrustedHosts or blanket firewall exceptions.

For auditing, open **Advanced → Auditing → Add** on that namespace. Choose the actual operator, this namespace only and the required successful or failed access, such as Remote Enable. This is independent of the Permissions tab. Microsoft's namespace procedure also requires object access auditing. For a standalone classic-policy test select Local Policies → Audit Policy → Audit object access. On an advanced-policy host verify the applicable effective object access settings for the build. Do not mix classic and advanced policies. Check the actual Security 4662 object server and type. An AD Directory Service Access 4662 is a separate source. Confirm coverage with a known authorized read and a permitted negative test before relying on the result.

On CL01 test an existing, approved WinRM path using current credentials.

```powershell
$server = 'FS01.lab.example'
Test-WSMan -ComputerName $server
$session = New-CimSession -ComputerName $server -Authentication Kerberos -ErrorAction Stop
try {
    Get-CimInstance -CimSession $session -Namespace root/cimv2 -ClassName Win32_OperatingSystem |
        Select-Object CSName,Caption,Version
} finally { Remove-CimSession $session }
```

On an existing DCOM-enabled path, repeat with `New-CimSession -ComputerName $server -SessionOption (New-CimSessionOption -Protocol Dcom)`. Confirm the selected transport, service and firewall policy before attributing differences to WMI. DCOM normally uses the RPC endpoint mapper and negotiated RPC ports. WinRM commonly uses 5985 or 5986. Scope by approved service and source. Do not open an unrestricted range for this exercise.

| Evidence | Meaning and validation |
|---|---|
| WMI-Activity/Operational 5857, 5858 | Provider start or operation error. Compare Operation, ClientMachine, ClientProcessId and ResultCode. A successful read can be silent |
| 5859–5861 where present | Inspect the build-specific message and any registration details |
| WinRM/Operational | Compare client and server transport or authorization failures. A DCOM call need not appear here |
| Security 4624/4625, 4688 and 5156/5157 | Accepted or rejected logon, relevant process and network outcomes. A provider can serve a read without creating a child process |
| Sysmon 19, 20, 21 | New permanent WMI filter, consumer and binding registration. An existing object may predate monitoring |

For one short trace on the receiving machine, select View → Show Analytic and Debug Logs. Verify that WMI-Activity/Trace is currently disabled and has no evidence to preserve. Use an owner-approved trace only. Repeat the read from CL01 while the prompt waits.

```powershell
$name = 'Microsoft-Windows-WMI-Activity/Trace'
if ((Get-WinEvent -ListLog $name -Force -ErrorAction Stop).IsEnabled) { throw 'Trace already active' }
wevtutil.exe sl $name /e:true
if ($LASTEXITCODE -ne 0) { throw 'Trace could not start' }
try { Read-Host 'Run the single authorized test and press Enter' | Out-Null }
finally { wevtutil.exe sl $name /e:false }
Get-WinEvent -LogName $name -Oldest -MaxEvents 25 | Select-Object TimeCreated,Id,Message
```

Check the trace stopped. For WinRM discover Analytic or Debug by the command above and follow the same short-window procedure on the side reporting an error. Trace files can contain management arguments. Inspect existing subscriptions read-only with `Get-CimInstance -Namespace root/subscription -ClassName __EventFilter` and the analogous __EventConsumer and __FilterToConsumerBinding classes. Compare with the [Sysmon sample](sysmon.md) and approved agent inventory.

## What you should see

Compare the returned OS name with the target host. A failing operation may produce WMI-Activity 5858. Routine successful queries need not produce it.

## If it goes wrong

Check WinRM reachability separately from WMI namespace permissions. Match the user, machine and operation. A client process number belongs to its own computer.

## Restore and verify

Confirm the temporary trace has stopped. Restore channel states and only the added namespace audit entry. Test the approved read again.

## Related lessons

- <span id="remote-desktop-and-network-policy-server"></span> [6.11 · Remote Desktop and gateway sessions](rdp.md) · [6.12 · NPS, RADIUS and VPN accounting](nps.md).
- <span id="firewall-changes-and-traffic"></span> [6.13 · Firewall decisions and changes](firewall.md).

## References

[WMI access auditing](https://learn.microsoft.com/en-us/windows/win32/wmisdk/access-to-wmi-namespaces) · [WMI tracing](https://learn.microsoft.com/en-us/windows/win32/wmisdk/tracing-wmi-activity) · [Remote WMI](https://learn.microsoft.com/en-us/windows/win32/wmisdk/securing-a-remote-wmi-connection)

---

**Next** · [6.11 · Remote Desktop and gateway sessions](rdp.md)
