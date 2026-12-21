# Kerberos, Netlogon and TLS traces

<span id="kerberos-netlogon-group-policy-and-tls-diagnostics"></span>

**How-to** · Advanced · Server 2022 lab  
[Course home](README.md) · [Lab status](README.md#test-status) · [Glossary](glossary.md)

Use a short diagnostic capture to separate ticket, policy, secure channel and TLS [encrypted transport] failures.

## Prerequisites

Use [the regular authentication records](06-authentication.md) first. These settings are for one machine, a known time window and an approved test request. Record whether each Registry value existed, its type and value. An absent value and a stored zero can have different meanings.

Record the [starting settings](01-log-types.md) before any change. Use only your own isolated lab. Follow the domain policy owner for managed computers.

## Steps

### Kerberos client and KDC

On the client inspect the installed logs and client parameters. The KDC [Key Distribution Center] runs on the DC. It has its own logging options. Name filters find channels installed on that build. Inspect the full channel name and current state before using `wevtutil.exe sl $name /e:true` for an approved Operational channel.

```powershell
Get-WinEvent -ListLog '*Kerberos*','*KDC*' -Force | Select-Object LogName,LogType,IsEnabled
$client = 'HKLM:\SYSTEM\CurrentControlSet\Control\Lsa\Kerberos\Parameters'
Get-ItemProperty -Path $client | Select-Object LogLevel
klist.exe
Get-WinEvent -FilterHashtable @{LogName='System';StartTime=(Get-Date).AddMinutes(-15)} |
    Where-Object ProviderName -match 'Kerberos|KDC' |
    Select-Object TimeCreated,ProviderName,Id,Message
```

For a brief client diagnostic on an approved VM, set the existing Parameters key's DWORD **LogLevel** to 1, reproduce one ordinary access to the expected service and rerun the System query. For example, `New-ItemProperty -LiteralPath $client -Name LogLevel -PropertyType DWord -Value 1 -Force` requires first recording the original state. The setting is dynamic on supported systems. Restore it promptly. A client can log normal protocol negotiation errors. Check the eventual service result before interpreting one error.

On the DC inspect KdcExtraLogLevel. It is a bitmask [several choices stored as flags in one number]. Microsoft documents 0x1 for unknown service principal auditing including 4769 failures, 0x2 for PKINIT [certificate-based initial sign-in] errors including System 21, 0x4 for additional KDC errors and 0x10 for encryption type and bad option errors. Preserve unrelated bits. This is separate from Kerberos Advanced Audit Policy.

```powershell
$kdc = 'HKLM:\SYSTEM\CurrentControlSet\Services\Kdc'
Get-ItemProperty -LiteralPath $kdc | Select-Object KdcExtraLogLevel
auditpol.exe /get /subcategory:"Kerberos Service Ticket Operations"
```

For a controlled test with an existing DWORD, read `$old = Get-ItemPropertyValue $kdc -Name KdcExtraLogLevel -ErrorAction Stop` and preview `Set-ItemProperty $kdc -Name KdcExtraLogLevel -Value ($old -bor 1) -WhatIf`. Apply without WhatIf only in an approved window. If absent, confirm the documented default on your build before creating any override. Follow the version-specific KDC activation requirements and arrange a maintenance window for any required service or server restart. Restore the original flags after the test. Check DNS, time, SPN ownership and referrals [requests sent to another realm] before assuming password failure.

### Netlogon troubleshooting

When the DC's 4776 shows a workstation but the actual service path remains unclear, observe Netlogon briefly on the participating server or DC. Record the initial DBFlag and existing log files. Protect logs containing users and internal names.

```powershell
$net = 'HKLM:\SYSTEM\CurrentControlSet\Services\Netlogon\Parameters'
Get-ItemProperty $net | Select-Object DBFlag,MaximumLogFileSize
Get-ChildItem "$env:windir\debug\netlogon*" -ErrorAction SilentlyContinue
nltest.exe /dbflag:0x2080ffff
Get-Content "$env:windir\debug\netlogon.log" -Tail 30
```

Check the timestamp after one known operation. Active systems can rotate into netlogon.bak quickly. On supported modern builds a restart is normally unnecessary. For a previously inactive trace use `nltest.exe /dbflag:0x0` after the capture. If other tracing existed return its actual mask using the same utility. Preserve the original Registry state and check the final file activity. Do not leave verbose diagnostics running.

### Group Policy and Schannel

For policy failures start with `gpresult.exe /scope computer /r` and **Microsoft-Windows-GroupPolicy/Operational**. Find the policy processing ActivityID. Compare applied and denied GPOs with effective auditpol output. On a private test member requiring deeper tracing, prepare the protected `%windir%\debug\usermode` directory. Under `HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Diagnostics` set DWORD **GPSvcDebugLevel** to hexadecimal 30002, refresh computer policy, collect `gpsvc.log` and restore the old value. Use only for a short reproduction.

Schannel provides Windows TLS services. Check **System → Schannel** for errors first. Under `HKLM\SYSTEM\CurrentControlSet\Control\SecurityProviders\SCHANNEL` the DWORD **EventLogging** combines error (1), warning (2) and informational (4) choices. Value 7 includes all three. This setting requires a reboot to take effect. Plan both change and restoration reboots. Avoid changing TLS versions or cipher settings for logging.

```powershell
Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Control\SecurityProviders\SCHANNEL' | Select-Object EventLogging
Get-WinEvent -FilterHashtable @{LogName='System';ProviderName='Schannel';StartTime=(Get-Date).AddHours(-2)} |
    Select-Object TimeCreated,Id,Message
```

Compare the failed connection time with the certificate chain in [CAPI2](12-certificates.md). A TLS failure can precede authentication and leave the application with no user event.

## What you should see

The selected provider or debug file records activity from the test window. Match the service, error and timestamp to the request.

## If it goes wrong

Check the side reporting the failure, trace level, output location and activation requirement. A successful request may produce no error record.

## Restore and verify

Verify each touched Registry value against its saved type and data. Restore any temporary debug setting and confirm the service remains healthy.

## References



[Kerberos client logging](https://learn.microsoft.com/en-us/troubleshoot/windows-server/active-directory/enable-kerberos-event-logging) · [KDC flags](https://learn.microsoft.com/en-us/troubleshoot/windows-server/windows-security/kerberos-protocol-registry-kdc-configuration-keys) · [Netlogon](https://learn.microsoft.com/en-us/troubleshoot/windows-client/windows-security/enable-debug-logging-netlogon-service) · [Group Policy](https://learn.microsoft.com/en-us/troubleshoot/windows-server/group-policy/applying-group-policy-troubleshooting-guidance) · [Schannel](https://learn.microsoft.com/en-us/windows-server/security/tls/tls-registry-settings) · [Logging index](README.md)

---

**Next** · [6.9 · AD CS issuance and template auditing](12-certificates.md)
