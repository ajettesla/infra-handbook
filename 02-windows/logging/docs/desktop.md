# Lock, unlock and clock changes

**How-to** · Advanced · Windows 11  
[Course home](README.md) · [Lab status](README.md#test-status) · [Glossary](glossary.md)

A workstation can lock without the user account being locked out. Compare the session and clock on the endpoint.

## Prerequisites

Use CL01 with local console access and a known working sign-in. Inspect only historical clock changes.

Record the [starting settings](01-log-types.md) before any change. Use only your own isolated lab. Follow the domain policy owner for managed computers.

## Steps

On CL01 record `$since = Get-Date`. Under **Computer Configuration → Policies → Windows Settings → Security Settings → Advanced Audit Policy Configuration → Audit Policies → Logon/Logoff → Audit Other Logon/Logoff Events** select Success on the pilot computer. Follow the [backup procedure](01-log-types.md) first. For a standalone test only use the local alternative below. Use the console, verify you can sign in again, lock the workstation normally and unlock once.

```powershell
auditpol.exe /get /subcategory:"Other Logon/Logoff Events"
# Local alternative, only on the unmanaged lab endpoint
auditpol.exe /set /subcategory:"Other Logon/Logoff Events" /success:enable
$since = Get-Date
# Lock and unlock once before continuing
Get-WinEvent -FilterHashtable @{LogName='Security';Id=4800,4801;StartTime=$since} -Oldest |
    Select-Object Id,TimeCreated,RecordId,MachineName,Message
```

Compare account SID and session ID. 4800 is lock, 4801 unlock. These are different from 4779 disconnect and 4778 reconnect and do not imply account lockout 4740. Return any local test flag to its previous state.

**4616** records a system time change independently of Audit Security State Change. Review existing changes with `Get-WinEvent -FilterHashtable @{LogName='Security';Id=4616} -MaxEvents 5`. Compare PreviousTime, NewTime, SubjectUserSid and ProcessName with Windows Time activity. Keep both timestamps. A correction can reorder events or produce apparent negative delivery delay. Compare `w32tm.exe /query /status` and the host clock. Do not change a DC clock to generate a record.

## What you should see

Compare 4800 lock and 4801 unlock with the same session. A clock change has its own 4616. An account lockout uses 4740.

## If it goes wrong

Check Other Logon/Logoff Events and local time. A remote disconnect can produce 4779 instead.

## Restore and verify

Restore the previous trial flags and verify the computer clock still uses its approved source.

## References

- [System time event 4616](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/event-4616)
- [Lock event 4800](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/event-4800)
- [Other Logon and Logoff events](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/audit-other-logonlogoff-events)

---

**Next** · [6.22 · IIS access logs and request tracing](iis.md)
