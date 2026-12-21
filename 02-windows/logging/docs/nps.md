# NPS, RADIUS and VPN accounting

**How-to** · Advanced · Server 2022 lab  
[Course home](README.md) · [Lab status](README.md#test-status) · [Glossary](glossary.md)

Network Policy Server (NPS) accepts or rejects access requests. Accounting records track session use separately.

## Prerequisites

Use the configured NPS server with a known RADIUS client [device asking NPS for an access decision]. Save the current accounting destination and test policy.

Record the [starting settings](01-log-types.md) before any change. Use only your own isolated lab. Follow the domain policy owner for managed computers.

## Steps

For a gateway or VPN using RADIUS [network access authentication protocol], configure the authorized NPS node separately.

```powershell
auditpol.exe /set /subcategory:"Network Policy Server" /success:enable /failure:enable
auditpol.exe /get /subcategory:"Network Policy Server"
Get-WinEvent -FilterHashtable @{LogName='Security';Id=6272,6273;StartTime=(Get-Date).AddHours(-1)} |
    Select-Object TimeCreated,Id,Message
```

In `nps.msc` → Accounting configure the approved local file or SQL destination separately. Include accounting start and stop and required requests. Record format, rollover and effective directory, commonly under %SystemRoot%\System32\LogFiles. Verify a permitted connection, reason code, client, network policy and session ID. Check VPN client Application/RasClient and server RemoteAccess or RRAS logs for tunnel setup independently. A gateway authorization, a desktop sign-in and an accounting record are different decisions.

## What you should see

Security 6272 means access was granted and 6273 indicates denial. Compare the policy name, client device and reason code to an accounting entry for that session.

## If it goes wrong

Check which server evaluated policy and whether a proxy forwarded the request. Then check the configured file or database and the account writing it.

## Restore and verify

Remove trial accounting options only after preserving results. Restore the chosen audit flags and confirm normal authorized requests still work.

## References

[NPS evidence](https://learn.microsoft.com/en-us/windows-server/networking/technologies/nps/nps-data-collection)

---

**Next** · [6.13 · Firewall decisions and changes](firewall.md)
