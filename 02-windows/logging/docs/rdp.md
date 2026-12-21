# Remote Desktop and gateway sessions

**How-to** · Advanced · Server 2022 lab  
[Course home](README.md) · [Lab status](README.md#test-status) · [Glossary](glossary.md)

A connection can authenticate before a desktop opens. A disconnect can leave the session alive.

## Prerequisites

Use an approved Remote Desktop server and console access in the lab. Save the TerminalServices channel states. For network authorization use the [NPS procedure](nps.md).

Record the [starting settings](01-log-types.md) before any change. Use only your own isolated lab. Follow the domain policy owner for managed computers.

## Steps

On the receiving machine enable [Logon, Logoff and Special Logon](06-authentication.md) plus **Logon/Logoff → Audit Other Logon/Logoff Events**.  Use only the corresponding local lab commands.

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

## What you should see

Compare the client, session and user. Look for 4779 on disconnect and 4778 on reconnect. Confirm the final sign-out separately.

## If it goes wrong

If 1149 appears alone, check LocalSessionManager and the receiving host’s Security log. Review gateway policy when a gateway is involved.

## Restore and verify

Sign out the temporary session. Return changed channel states and audit flags to their prior settings. Keep Network Level Authentication enabled.

## References

[Session audit events](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/audit-other-logonlogoff-events) · [Session stages](06-authentication.md)

---

**Next** · [6.12 · NPS, RADIUS and VPN accounting](nps.md)
