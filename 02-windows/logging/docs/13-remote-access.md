# WMI, WinRM, RDP, gateway and firewall evidence

An operator on CL01 asks FS01 for the operating system caption. Separate the network connection, authentication, namespace authorization, provider execution and returned result. Then follow a distinct Remote Desktop session. Use only an approved internal lab management path. These steps do not require public management ports.

## WMI and WinRM

WMI [Windows Management Instrumentation] organizes providers in namespaces. CIM [Common Information Model] cmdlets can use WS-Management through WinRM or a separate DCOM [distributed component communication] path. A WinRM test cannot prove DCOM works. Use the [remote administration guide](../../remote-management/docs/11-remote-management.md) for service, listener and firewall setup.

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

Check the trace stopped. For WinRM discover Analytic or Debug by the command above and follow the same short-window procedure on the side reporting an error. Trace files can contain management arguments. Inspect existing subscriptions read-only with `Get-CimInstance -Namespace root/subscription -ClassName __EventFilter` and the analogous __EventConsumer and __FilterToConsumerBinding classes. Compare with the [Sysmon sample](07-more-sources.md) and approved agent inventory.

## Remote Desktop and Network Policy Server

On the receiving machine enable [Logon, Logoff and Special Logon](06-authentication.md) plus **Logon/Logoff → Audit Other Logon/Logoff Events**. On an NPS [Network Policy Server] host select **Audit Network Policy Server** with both outcomes. Use only the corresponding local lab commands.

```powershell
auditpol.exe /set /subcategory:"Other Logon/Logoff Events" /success:enable /failure:enable
Get-WinEvent -ListLog '*TerminalServices*','*RdpCoreTS*','*RDPClient*' -Force |
    Select-Object LogName,IsEnabled,RecordCount
wevtutil.exe sl Microsoft-Windows-TerminalServices-RemoteConnectionManager/Operational /e:true
wevtutil.exe sl Microsoft-Windows-TerminalServices-LocalSessionManager/Operational /e:true
wevtutil.exe sl Microsoft-Windows-RemoteDesktopServices-RdpCoreTS/Operational /e:true
```

Run `mstsc.exe` from CL01 to the lab server with Network Level Authentication enabled. Note the client address and time. Connect, disconnect, reconnect, then sign out. A private network and an approved group must already be configured.

| Stage | Source and interpretation |
|---|---|
| Client and transport | On CL01 inspect the installed TerminalServices-RDPClient/Operational or ClientActiveXCore provider. On FS01 inspect RdpCoreTS/Operational for transport errors |
| Gateway and network policy | On RD Gateway inspect TerminalServices-Gateway/Operational. Look for the user, requested host and resource authorization. On the NPS server 6272 grants or 6273 denies access |
| Authentication | RemoteConnectionManager 1149 on supported paths and Security 4624 type 10 or 4625. Network Level Authentication can fail before desktop creation |
| Session | LocalSessionManager 21 start, 24 disconnect, 25 reconnect, 23 sign-out where present. Compare Security 4779 disconnect, 4778 reconnect, 4634/4647 logoff |
| Configuration | Audit the fDenyTSConnections value under HKLM\SYSTEM\CurrentControlSet\Control\Terminal Server and UserAuthentication under WinStations\RDP-Tcp using [Registry rules](16-registry-files.md). Review GPO and firewall changes together |

For a gateway or VPN using RADIUS [network access authentication protocol], configure the authorized NPS node separately.

```powershell
auditpol.exe /set /subcategory:"Network Policy Server" /success:enable /failure:enable
auditpol.exe /get /subcategory:"Network Policy Server"
Get-WinEvent -FilterHashtable @{LogName='Security';Id=6272,6273;StartTime=(Get-Date).AddHours(-1)} |
    Select-Object TimeCreated,Id,Message
```

In `nps.msc` → Accounting configure the approved local file or SQL destination separately. Include accounting start and stop and required requests. Record format, rollover and effective directory, commonly under %SystemRoot%\System32\LogFiles. Verify a permitted connection, reason code, client, network policy and session ID. Check VPN client Application/RasClient and server RemoteAccess or RRAS logs for tunnel setup independently. A gateway authorization, a desktop sign-in and an accounting record are different decisions.

## Firewall changes and traffic

In the active profile in `wf.msc` → Properties → Logging → Customize, set a bounded path writable by the firewall service. Log dropped packets. Enable successful connections only after measuring volume. Windows Filtering Platform Security auditing is independent of pfirewall.log. Use **Object Access → Filtering Platform Connection** and **Filtering Platform Packet Drop**, plus **Policy Change → MPSSVC Rule-Level Policy Change**.

```powershell
Get-NetConnectionProfile
Get-NetFirewallProfile | Select-Object Name,Enabled,LogFileName,LogMaxSizeKilobytes,LogAllowed,LogBlocked
Set-NetFirewallProfile -Profile Domain -LogBlocked True -LogMaxSizeKilobytes 16384 -WhatIf
auditpol.exe /set /subcategory:"Filtering Platform Connection" /success:enable /failure:enable
auditpol.exe /set /subcategory:"Filtering Platform Packet Drop" /failure:enable
auditpol.exe /set /subcategory:"MPSSVC Rule-Level Policy Change" /success:enable
```

Apply the profile command without WhatIf only on the intended Domain profile with an approved size. Verify effective settings. Compare 5156 allowed, 5157 blocked, 5152 packet dropped and 4946/4947/4948 local rule added/modified/deleted. A GPO refresh can use different records. Match application, direction, addresses, ports, protocol and original time. Read the text file's #Fields header before parsing. Stop high-volume trials and return the profile, audit settings and test channel states to their prior values.

## References

[WMI access auditing](https://learn.microsoft.com/en-us/windows/win32/wmisdk/access-to-wmi-namespaces) · [WMI tracing](https://learn.microsoft.com/en-us/windows/win32/wmisdk/tracing-wmi-activity) · [Remote WMI](https://learn.microsoft.com/en-us/windows/win32/wmisdk/securing-a-remote-wmi-connection) · [NPS evidence](https://learn.microsoft.com/en-us/windows-server/networking/technologies/nps/nps-data-collection) · [Firewall profile](https://learn.microsoft.com/en-us/powershell/module/netsecurity/set-netfirewallprofile) · [Session audit events](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/audit-other-logonlogoff-events) · [Logging index](README.md)

