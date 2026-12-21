# NTLM, Kerberos and logon results

<span id="trace-kerberos-ntlm-and-ldap-on-the-right-machine"></span>

**How-to** · Advanced · Server 2022 lab  
[Course home](README.md) · [Lab status](README.md#test-status) · [Glossary](glossary.md)

The computer that validates credentials can differ from the destination that accepts a session.

## Prerequisites

Use CL01 as the client, FS01 as a domain file server and DC01 as a domain controller. A DC can issue tickets without seeing the final network logon. An application can reuse an existing session without a new ticket. Collect both ends before inferring an authentication method.

Record the [starting settings](01-log-types.md) before any change. Use only your own isolated lab. Follow the domain policy owner for managed computers.

## Steps

### Kerberos and destination logons

Start with the [computer GPO method](group-policy.md). On DCs select **Account Logon → Audit Kerberos Authentication Service**, **Audit Kerberos Service Ticket Operations** and **Audit Credential Validation**. Configure Success and Failure. On the server accepting the request enable **Logon/Logoff → Audit Logon** with both outcomes, **Logoff** and **Special Logon** with Success. Include **Account Lockout** with Failure for locked-account attempts. Use these local alternatives only in a locally managed practice environment.

```powershell
# DC
auditpol.exe /set /subcategory:"Kerberos Authentication Service" /success:enable /failure:enable
auditpol.exe /set /subcategory:"Kerberos Service Ticket Operations" /success:enable /failure:enable
auditpol.exe /set /subcategory:"Credential Validation" /success:enable /failure:enable
auditpol.exe /get /category:"Account Logon"
```

```powershell
# Receiving server
auditpol.exe /set /subcategory:"Logon" /success:enable /failure:enable
auditpol.exe /set /subcategory:"Logoff" /success:enable
auditpol.exe /set /subcategory:"Special Logon" /success:enable
auditpol.exe /set /subcategory:"Account Lockout" /failure:enable
auditpol.exe /get /category:"Logon/Logoff"
```

| Computer | Event | What to inspect |
|---|---|---|
| Authenticating DC | 4768 ticket granting ticket (TGT) request | Target user, address, status, pre-authentication and encryption fields |
| DC | 4771 failed Kerberos pre-authentication | Failure code, client IP, type and account. Check time synchronization and stale credentials |
| Issuing DC | 4769 service ticket request, 4770 renewal | Service, requesting user, IP, ticket options, result and encryption type |
| Account authority | 4776 credential validation | Workstation, account and status. Domain accounts normally use a DC, local accounts use the local machine |
| Receiving server | 4624 / 4625 | Logon type, authentication package, IP, workstation, status and substatus |
| Initiating computer | 4648 | A process supplied explicit credentials. Verify the destination outcome independently |
| Session host | 4672, 4647, 4634 | Assigned sensitive privileges, user-initiated sign-out and session termination |
| DC versus destination | 4740 versus 4625 | The account became locked versus an attempt failed. A locked account can produce status 0xC0000234 |

**Correction for 4772 and 4773.** Microsoft documents these as defined but not invoked. Use 4768 and 4769 failure results and the applicable 4771. Do not declare collection broken because 4772/4773 are absent.

Record `$since = Get-Date` on the servers before a new sign-in. On CL01 use an ordinary account already allowed to open the lab share. Check the cache before and after.

```powershell
whoami.exe /user
klist.exe
Get-ChildItem '\\FS01.lab.example\Reports' | Select-Object -First 1
klist.exe
```

```powershell
# Run separately on the relevant DC and receiving server
Get-WinEvent -FilterHashtable @{
    LogName='Security'
    Id=4768,4769,4770,4771,4776,4624,4625,4648,4672
    StartTime=$since
} | Select-Object TimeCreated,MachineName,Id,RecordId,Message
```

Look for a CIFS ticket [ticket for the file service], FS01 network logon type 3 and the actual AuthenticationPackageName. TicketEncryptionType 0x11/0x12 identify AES128/AES256 ticket types, 0x17 identifies RC4. Distinguish the issued ticket from the session key and advertised capabilities. Event fields change with updates. Read by XML name and version. Cross-domain referrals can involve a krbtgt service for another realm and several DCs. Track the account domain, service domain and time. A missing 4769 can mean a cached ticket. Prove NTLM with affirmative evidence before calling it fallback.

### NTLM monitoring before restrictions

Use **Computer Configuration → Policies → Windows Settings → Security Settings → Local Policies → Security Options**. Configure only the audit choices approved for the lab. Record the prior values first. Never replace an existing deny policy with Audit all to obtain sample traffic.

| GPO target | Network security → Restrict NTLM option | Observation setting and common records |
|---|---|---|
| CL01 sending a request | Outgoing NTLM traffic to remote servers | Audit all. Look for 8001 on the client |
| FS01 receiving one | Audit Incoming NTLM Traffic | Enable auditing for all accounts. Look for 8002 on the server |
| DCs | Audit NTLM authentication in this domain | Enable all. Inspect 8004 and related 8003 domain or server-side audit messages for the particular path |

For a DC monitoring deployment Microsoft documents all three audit options together for 8004. Scope that DC policy to DCs. Check the actual event text and direction before interpreting 8003. On updated Windows 11 24H2 and Server 2025 installations check availability of enhanced 4020/4021 client, 4022/4023 server and 4032/4033 DC events. Their presence depends on build and policy.

```powershell
gpupdate.exe /target:computer /force
gpresult.exe /scope computer /r
$log = 'Microsoft-Windows-NTLM/Operational'
Get-WinEvent -ListLog $log | Select-Object LogName,IsEnabled,RecordCount
# If installed, disabled and approved for the test
wevtutil.exe sl $log /e:true
Get-WinEvent -FilterHashtable @{
    LogName=$log
    Id=8001,8002,8003,8004,4020,4021,4022,4023,4032,4033
    StartTime=(Get-Date).AddHours(-1)
} | Select-Object TimeCreated,MachineName,Id,RecordId,Message
```

Observe an approved existing dependency, then compare a Kerberos-capable share. For NTLM inspect 4624/4625 on FS01 and 4776 on the account authority. 4776 alone lacks a reliable destination and client IP. A proxy or application pool can hide the original client.

**LAN Manager authentication level** governs protocol compatibility. **Minimum session security for NTLM SSP based clients** and the corresponding **servers** policies govern negotiated protections. **Add remote server exceptions** and **Add server exceptions in this domain** affect enforcement. None is a general logging switch. Document the specific dependency, owner, expiry and test result before any exception. Keep existing protection during discovery.

### LDAP on domain controllers

LDAP [directory lookup and update protocol] binds establish an identity. Directory Service events report different conditions from Security 4662. Use [the NTDS diagnostic lab](10-ntds-ldap.md) for Registry commands, channel binding, event 2889 and expensive queries. For authentication service traces see [Kerberos and Netlogon diagnostics](11-auth-traces.md). For service principal name (SPN), delegation, trust and KRBTGT changes see [sensitive object auditing](09-directory-scope.md).

## What you should see

A fresh Kerberos exchange may include DC 4768 and 4769 followed by destination 4624. NTLM validation can produce 4776 at the account authority.

## If it goes wrong

Cached tickets can remove a step. Check the destination authentication package. Do not infer NTLM from a missing Kerberos event.

## Restore and verify

Return temporary NTLM audit options, channel settings and success or failure flags to their recorded states. Leave existing deny settings intact. Refresh the policy and recheck both ends.

## References



[Credential Validation](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/audit-credential-validation) · [4772](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/event-4772) · [4773](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/event-4773) · [4769](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/event-4769) · [NTLM group policies](https://learn.microsoft.com/en-us/defender-for-identity/configure-windows-event-collection) · [New NTLM evidence](https://techcommunity.microsoft.com/blog/CoreInfrastructureandSecurityBlog/active-directory-hardening-series---part-8-%E2%80%93-disabling-ntlm/4485782) · [Logging index](README.md)

---

**Next** · [6.8 · Kerberos, Netlogon and TLS traces](11-auth-traces.md)
