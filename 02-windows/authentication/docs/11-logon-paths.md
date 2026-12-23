# Logon types, delegation and NTLM reduction

> **Status:** draft · **Last tested:** pending Windows lab · **Applies to:** Windows Server 2022 and Windows 11

## Goal

Trace one user from desktop sign-in to a remote service and identify where credentials were checked. Explain the type number, target SID, local logon ID and limits of source attribution.

## Prerequisites

- One Windows member server or workstation with a domain account and access to Security logs.
- [Windows lab overview](../../overview/docs/00-index.md) and [Kerberos, NTLM and LDAP](10-windows-authentication.md).
- [Read XML and follow a session](../../logging/docs/00-index.md#81-read-xml-and-follow-a-session).

## Steps

A single domain sign-in may involve a local interactive session, one or more DC ticket requests and later network logons on several servers. Identify the computer, account authority, protocol and resource before joining evidence.

### 1. Read a 4624 or 4625

| Type | Name | Interpretation |
|---|---|---|
| 0 | System | System account at startup on supported paths |
| 2 | Interactive | Local desktop sign-in |
| 3 | Network | Server accepts network access such as SMB. Also common for administration |
| 4 | Batch | A batch job, often a scheduled task with that logon mode |
| 5 | Service | Service Control Manager starts a service identity |
| 7 | Unlock | Existing workstation unlocked |
| 8 | NetworkCleartext | Credentials supplied to the authentication package in usable form. Transport may still be protected by TLS |
| 9 | NewCredentials | Caller retains local identity while supplying another outbound identity. Verify the destination separately |
| 10 | RemoteInteractive | Remote Desktop session, distinct from preliminary network authentication |
| 11 | CachedInteractive | Domain sign-in using cached information without contacting a DC for that check |
| 12 | CachedRemoteInteractive | Internal cached remote interactive type, rarely observed |
| 13 | CachedUnlock | Cached unlock path |

```powershell
Get-WinEvent -FilterHashtable @{LogName='Security';Id=4624,4625;StartTime=(Get-Date).AddHours(-1)} -MaxEvents 100 |
    ForEach-Object {
        [xml]$record = $_.ToXml()
        $values = @{}
        foreach ($entry in $record.Event.EventData.Data) {
            $values[$entry.GetAttribute('Name')] = $entry.InnerText
        }
        [pscustomobject]@{
            Time=$_.TimeCreated;HostName=$_.MachineName;EventId=$_.Id
            Account=$values.TargetUserName;Authority=$values.TargetDomainName
            Type=$values.LogonType;Package=$values.AuthenticationPackageName
            Detail=$values.LmPackageName;Client=$values.IpAddress
            Session=$values.TargetLogonId;Status=$values.Status;SubStatus=$values.SubStatus
        }
    } | Group-Object HostName,EventId,Type,Package -NoElement
```

Remove the last pipeline stage to inspect individual records privately. Missing fields can be normal. Compare a local sign-in, unlock and file share. A failed 4625 does not create a successful session to join. Inspect both Status and SubStatus. Common indications include 0xC0000072 disabled, 0xC0000193 account expired, 0xC0000071 password expired, 0xC0000234 locked and 0xC000006A incorrect password. Confirm the package's error namespace. Kerberos failure codes have a different meaning.

### 2. Which component made the decision?

LogonUI loads credential providers. Winlogon coordinates interactive sign-in. LSA [Local Security Authority] inside LSASS uses authentication packages. A local account can be checked against the local SAM. A domain account normally involves a DC or an eligible cached check. SSPI [Security Support Provider Interface] lets applications ask a security provider to establish a context. Negotiate can select Kerberos or NTLM. Schannel supplies TLS services. CredSSP supports credential delegation for scenarios such as RDP with Network Level Authentication.

Credential Manager and Windows Vault store selected credentials for later use. DPAPI [Data Protection API] protects application data using a user or machine context. These are distinct from interactive domain credential caching and Kerberos tickets. Investigate through approved settings, service configuration and timestamps. Do not export credential contents. A smart card uses certificate-backed authentication. Windows Hello for Business uses a device-bound credential unlocked locally. Passkeys support a relying-party-bound sign-in. Inspect sign-in method and actual policy result before inferring multifactor use.

### 3. Trace Kerberos without assuming a fresh exchange

1. AS-REQ/AS-REP is the initial exchange with the authentication service in the KDC. Pre-authentication normally verifies the client before ticket issuance. The ticket-granting ticket (TGT) allows future service requests. The domain KRBTGT account is involved in protecting the TGT.

2. TGS-REQ/TGS-REP requests a service ticket for an SPN [service principal name]. Cross-domain access can involve referrals. Review 4769 on the issuing DC. The PAC [authorization information carried with a ticket] can contain group data from before a recent change.

3. AP-REQ presents the ticket to the service. AP-REP can provide mutual authentication. Session keys support the resulting context. Check the destination's session and the application's authorization decision. Ticket use may involve no fresh DC event.

4. Run `klist.exe` before and after a permitted access to `\\FS01.lab.example\Reports`. Compare validity times, renewal limit, server and encryption types. Check `w32tm.exe /query /status`. Ticket flags and lifetimes follow policy. Kerberos armoring [FAST protection for pre-authentication exchanges] relies on compatible clients and DC settings.

### 4. Understand delegation

When APP01 needs to reach a second service on behalf of a user, identify both service accounts. Unconstrained delegation has broad scope. Traditional constrained delegation limits destination SPNs on the caller. Resource-based constrained delegation (RBCD) is controlled by the receiving resource. S4U2Self can obtain a service ticket to the service for a user. S4U2Proxy can request a permitted backend ticket using evidence of that user.

Review account protection, authentication policies, silos and allowed destinations. Use [scoped 5136 auditing](../../logging/docs/00-index.md#64-ad-scope-and-replication) on SPN, userAccountControl, msDS-AllowedToDelegateTo and msDS-AllowedToActOnBehalfOfOtherIdentity. Do not grant delegation just to test visibility.

### 5. Reduce NTLM in stages

NTLM uses Negotiate, Challenge and Authenticate messages. A member server can pass domain validation through Netlogon to a DC. A local authority can validate its own accounts. LM and NTLMv1 are legacy methods. NTLMv2 improves the exchange but still merits a dependency review. Signing protects integrity, sealing adds confidentiality where negotiated and Extended Protection can bind authentication to a service or protected channel.

1. Turn on the [three audit options](../../logging/docs/00-index.md#67-ntlm-kerberos-and-logon-results) first. Inventory client process, target service, account, destination, validation host and observed protocol version. A 4776 alone cannot establish NTLMv1.

2. Compare hostname, expected SPN owner, aliases, DNS, time, trusts and service support. Logons using IP addresses or local accounts can follow other paths. Use the application's supported service name.

3. Record application owner, traffic volume, test cases, service window and any exception expiry. Review LAN Manager authentication level and client/server minimum NTLM session security independently. A global deny can interrupt existing services.

4. Pilot a supported fix, repeat the same business action, verify a service ticket and destination logon, and compare failure rates and existing exceptions. Return to the previously approved policy on regression.

### 6. LDAP and directory diagnostics

For LDAP, use `ldp.exe` with the approved FQDN, valid TLS trust and an authenticated bind. Compare a base search at RootDSE with a subtree search limited to the lab OU using `(&(objectCategory=person)(objectClass=user))` and only `sAMAccountName` and `objectGUID`. A simple bind needs transport protection. SASL can negotiate signing or sealing. Anonymous discovery may expose limited RootDSE data. StartTLS upgrades an existing LDAP connection. LDAPS starts with TLS.

Compare the Global Catalog's partial attributes and [2889, 3039 and 1644](../../logging/docs/00-index.md#65-ldap-and-directory-diagnostics) before diagnosing a missing object.

## Verify

- The logon type, target SID, local logon ID and source attribution are explained.
- The component that made the authentication decision is identified.
- A Kerberos trace shows AS-REQ, TGS-REQ and AP-REQ where applicable.
- Delegation scope, SPN ownership and allowed destinations are reviewed.
- NTLM audit options are enabled and the inventory is complete.
- LDAP binds use approved transport protection and scoped searches.

## Troubleshooting

| Symptom | Likely cause | First check |
|---|---|---|
| 4625 with unexpected SubStatus | Disabled, expired, locked, or wrong password | Inspect Status and SubStatus, confirm the package's error namespace |
| Kerberos ticket present but service denied | SPN mismatch, delegation scope, or PAC stale | Compare `klist`, SPN owner, delegation settings, and 4769 on the issuing DC |
| NTLM used where Kerberos expected | IP address, alias, or service not supporting Kerberos | Compare hostname, SPN, DNS, and application service name |
| Delegation fails silently | Account protection, silo, or allowed destination missing | Check userAccountControl, msDS-AllowedToDelegateTo, and 5136 auditing |
| LDAP bind fails | Transport protection missing or wrong port | Check TLS trust, LDAPS vs StartTLS, and simple bind requirements |
| Cached credentials used instead of fresh DC check | Domain controller unreachable or cached check eligible | Compare 4624 Type 11 vs Type 3, check DC connectivity and caching policy |

## References

- [Authentication architecture](https://learn.microsoft.com/en-us/windows-server/security/windows-authentication/windows-authentication-architecture) · Microsoft
- [4624 fields and types](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/event-4624) · Microsoft
- [NTLM messages](https://learn.microsoft.com/en-us/windows/win32/secauthn/microsoft-ntlm) · Microsoft
- [Kerberos](https://learn.microsoft.com/en-us/windows-server/security/kerberos/kerberos-authentication-overview) · Microsoft
- [Delegation](https://learn.microsoft.com/en-us/windows-server/security/kerberos/kerberos-constrained-delegation-overview) · Microsoft
- [4768 versions and fields](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/event-4768) · Microsoft
- Continue with [WMI, WinRM, RDP and SSH](../remote-management/docs/11-remote-management.md).
- [Windows course map](../../overview/docs/01-course-map.md) · [Windows logging book](../../logging/docs/00-index.md)