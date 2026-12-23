# Kerberos, NTLM and LDAP

[Sign-in paths](11-logon-paths.md)

[Compare Kerberos and NTLM events](../../logging/docs/00-index.md#67-ntlm-kerberos-and-logon-results) and [diagnose LDAP binds](../../logging/docs/00-index.md#65-ldap-and-directory-diagnostics).

> **Status:** draft · **Last tested:** pending Windows lab · **Applies to:** Windows Server 2022 and Windows 11

## Goal

Trace one user from desktop sign-in to a remote service and identify where credentials were checked.

## Prerequisites

- A joined client, a working DC and a test share.
- [Windows lab overview](../../overview/docs/00-index.md) and [Active Directory and Group Policy](../../active-directory/docs/09-active-directory.md).

## Steps

A person can unlock a laptop, access a file share and sign into a web application without typing another password. These can represent three independent checks. The desktop may reuse a session, SMB may present a Kerberos ticket and the browser may present a cookie. Counting password events will miss part of the story.

### 1. The local sign-in path

LogonUI loads a credential provider for the selected tile. Winlogon coordinates interactive sign-in. The Local Security Authority in LSASS uses authentication packages and policy to determine an identity and logon session. A local account can be validated against the machine SAM. Domain credentials normally involve a DC. When the DC is unavailable, a permitted cached interactive sign-in can use locally cached verification data. That lets the user reach the desktop but cannot guarantee current access to a network resource.

Applications request Windows authentication through SSPI [Security Support Provider Interface]. Negotiate selects a mutually available package, commonly Kerberos for a correctly named domain service, sometimes NTLM when policy and circumstances allow it. An application can request one package directly. Credential Manager stores certain saved credentials. DPAPI [Data Protection API] protects data using user or machine context. Windows Hello for Business uses a key associated with a device and user. Its PIN unlocks local use of the key. It is not a domain password sent to every service. Smart cards similarly need an accessible key, certificate trust and a supported identity mapping.

| 4624 logon type | Meaning and useful check |
|---|---|
| 0 | System context, often startup related |
| 2 | Interactive console sign-in. Check destination and account authority. |
| 3 | Network access. Could be SMB, remote management or an application. Identify the service independently. |
| 4 / 5 | Batch job / service. Compare task principal or service account. |
| 7 | Unlock of an existing workstation session |
| 8 | NetworkCleartext. Credentials were supplied in clear form to an authentication package. TLS may still protect network transport. |
| 9 | NewCredentials. Local token can retain the existing identity while outbound requests use different credentials. |
| 10 | RemoteInteractive, commonly RDP. Look for session manager events. |
| 11 / 12 / 13 | CachedInteractive, CachedRemoteInteractive, CachedUnlock. Occurrence depends on the path and build. |

### 2. Kerberos in the Reports lab

The KDC [ticket service on a DC] acts as both authentication server and ticket granting server. An SPN [service principal name] identifies the account serving a particular network name. For ordinary SMB on FS01, the computer account normally holds the relevant host identity. Windows maps some service classes to HOST. An explicit CIFS entry need not be visible for every working share.

1. CL01 finds a DC using DNS. On a fresh domain sign-in its authentication service request (AS-REQ) normally contains pre-authentication [proof of access to the account credential]. The AS-REP returns a ticket-granting ticket (TGT) and protected client session information. Inspect DC Security 4768 and failures such as 4771.
2. Priya opens `\\FS01.lab.example\Reports`. Without a cached suitable service ticket, the client sends a TGS-REQ using the TGT. The KDC returns a TGS-REP containing a service ticket protected for the target service. Look for 4769 on the issuing DC. ServiceName may be an account like FS01$, even when `klist` shows a CIFS SPN.
3. CL01 presents the service ticket and authenticator to FS01 in an AP-REQ. Mutual authentication can include an AP-REP. The service validates the ticket. The PAC [ticket authorization data including group information] supports building the user's security context.
4. FS01 can record 4624 type 3. It evaluates share and file access independently. A successful 4769 says that a DC issued a ticket. Priya can still receive Access denied, or never present the ticket at all.

```powershell
# Run in Priya's ordinary session on CL01
whoami.exe /user
klist.exe
Get-Content '\\FS01.lab.example\Reports\sample.txt'
klist.exe
Get-SmbConnection | Select-Object ServerName, ShareName, UserName, Dialect
```

Repeat the read. A cached ticket or established SMB session can remove the need for another ticket or logon event. Record ticket start, end, renewal limits, server and encryption type. Different sessions on the same machine have different caches. For a fresh test sign out and sign back in after saving work. Avoid clearing unrelated users' tickets. Check DNS, clock skew [time difference], service name and duplicate registrations when a service fails. Compare event versions and fields before alerting on encryption types. Legacy RC4 use deserves compatibility review, especially compared with AES-capable accounts and clients. It is not proof of compromise.

#### Delegation

When APP01 receives an authenticated request, a later call to FS01 normally uses the app's own identity unless an appropriate delegation design exists. Unconstrained delegation grants wide trust. Constrained delegation names permitted downstream services. Resource-based constrained delegation places permission on the destination account. S4U2Self lets a service obtain a ticket to itself representing a user under applicable rules. S4U2Proxy supports a permitted downstream request. Protect who can edit service identities, SPNs and delegation attributes. Review 5136 changes to `servicePrincipalName`, `msDS-AllowedToDelegateTo`, `msDS-AllowedToActOnBehalfOfOtherIdentity` and relevant `userAccountControl` flags. Use a matching SACL. Review the actor and the previous state, not just the presence of an attribute.

### 3. NTLM in the same environment

NTLM [NT LAN Manager] uses a challenge and response. A client and server negotiate features. The server sends a fresh challenge. The client returns a response derived from credential material and the exchange. A local account can be validated locally. For a domain account the receiving machine normally uses its Netlogon secure channel to obtain validation from a DC. Authentication does not require sending a reusable clear password in those messages. This does not provide the same service identity guarantees as Kerberos.

Legacy LM and NTLMv1 have serious protection limitations. Inventory use before tightening policy. NTLMv2 still needs protections such as service signing, channel binding where supported and a plan to remove unnecessary fallback. Access by IP address, an alias with a missing service identity, non-domain devices and older applications are common leads. An IP connection alone does not prove NTLM.

#### Configure observation before restrictions

In a test GPO under Computer Configuration → Policies → Windows Settings → Security Settings → Local Policies → Security Options use the following **audit choices**, not deny choices.

| Host | Security option under Network security → Restrict NTLM | Lab selection |
|---|---|---|
| CL01 | Outgoing NTLM traffic to remote servers | Audit all |
| FS01 | Audit Incoming NTLM Traffic | Enable auditing for all accounts |
| DCs | Audit NTLM authentication in this domain | Enable all |

Refresh computer policy and verify `Microsoft-Windows-NTLM/Operational` locally. Examine applicable 8001–8004 records by message, provider and machine. These audit events are conditional on the selected policy, traffic and version. Enable Account Logon → Audit Credential Validation on the validating system and Logon/Logoff → Audit Logon on the receiving system. Separate these from **LAN Manager authentication level**, which controls allowed protocol behavior. Do not re-enable legacy protocols to manufacture events.

On an isolated member with a local test account, one normal local-account network sign-in from a separate session can provide a comparison if existing policy allows it. Use a test share that permits that local identity and a credential prompt. Verify the package from the destination record. If policy blocks the test, retain that outcome. Do not relax the restriction. For an existing application dependency record the owner, target name, package and remediation before piloting enforcement.

- **4776** records validation at the account authority. Source Workstation is a name and may be absent. This event does not reliably give the destination or client IP.
- **4624 / 4625** record a successful or failed logon on the endpoint accepting the request. Compare LogonType, AuthenticationPackageName, workstation, IP and NTLM package detail where available.
- **4648** indicates use of explicit credentials. It is not proof of successful remote authentication.
- **4740** reports lockout. CallerComputerName can point to an intermediary [system forwarding the request]. Inspect jobs and stored credentials before interpreting repeated failures.

For 4625 inspect both Status and SubStatus. Examples include 0xC0000064 unknown user, 0xC000006A wrong password, 0xC0000234 locked out, 0xC0000072 disabled, 0xC000015B requested logon type not granted. A generic status can conceal detail. Kerberos errors have a separate code system. Never reuse a Windows NTSTATUS lookup for a KDC failure code.

### 4. LDAP security and diagnostic logs

LDAP [directory query and update protocol] uses a bind to establish identity. The client specifies a base DN, search depth, filter and desired attributes. In `ldp.exe` connect to DC01.lab.example, bind as the current domain user using integrated authentication and search `OU=People,OU=Lab,DC=lab,DC=example` with subtree scope and `(sAMAccountName=priya)`. Request only `displayName`, `sAMAccountName` and `objectGUID`. Compare the returned DN with `Get-ADUser priya`. AD PowerShell commonly uses AD Web Services and is not a direct LDAP packet test.

LDAP signing protects message integrity. TLS protects the channel. Channel binding links supported authentication to the TLS connection. A simple bind with no protected channel can expose a password. Use integrated signed authentication or validated TLS. LDAPS normally starts TLS on 636. StartTLS upgrades a connection on 389. Verify certificate name, chain, validity and private key. Do not bypass validation to make a test pass.

For a short DC audit, record the existing DWORD `16 LDAP Interface Events` under `HKLM\SYSTEM\CurrentControlSet\Services\NTDS\Diagnostics`. Set it to decimal **2** for the observation window. Directory Service 2889 can identify unsigned or otherwise insecure bind attempts covered by this diagnostic. Compare summary and rejection records 2886–2888. A properly protected test can correctly produce no 2889. Review channel binding records such as 3039 where supported. Restore the original value after collecting results.

Expensive searches are a different investigation. The `15 Field Engineering` category at level 5 with applicable search thresholds can generate 1644 in Directory Service. This can be very noisy. Use a bounded window on a test DC, preserve the original value and inspect entries visited versus returned, filter and client. A legitimate but poorly indexed query can be expensive. Restore your original diagnostic level. Plan signing and binding enforcement after checking every application owner and testing compatible clients.

## Verify

Compare the client ticket cache, the DC's records and the receiving server's session for the same request.

## Troubleshooting

| Symptom | Likely cause | Fix |
|---|---|---|
| No new 4769 | Existing service ticket | Review ticket start times and established SMB connections. |
| No 2889 on a secure query | The diagnostic targets insecure binds | Confirm connection protection and avoid weakening LDAP. |

## References

- Continue with [WMI, WinRM, RDP and SSH](../../remote-management/docs/11-remote-management.md).
- [Kerberos authentication overview in Windows Server](https://learn.microsoft.com/en-us/windows-server/security/kerberos/kerberos-authentication-overview?src=ME_User_Academy) · Microsoft
- [NTLM user authentication - Windows Server](https://learn.microsoft.com/en-us/troubleshoot/windows-server/windows-security/ntlm-user-authentication) · Microsoft
- [Network security Restrict NTLM Audit NTLM authentication in this domain - Windows 10](https://learn.microsoft.com/en-us/windows/security/threat-protection/security-policy-settings/network-security-restrict-ntlm-audit-ntlm-authentication-in-this-domain) · Microsoft
- [4624(S) An account was successfully logged on. - Windows 10](https://learn.microsoft.com/en-us/previous-versions/windows/it-pro/windows-10/security/threat-protection/auditing/event-4624) · Microsoft archive
- [4769(S, F) A Kerberos service ticket was requested. - Windows 10](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/event-4769) · Microsoft
- [4776(S, F) The computer attempted to validate the credentials for an account. - Windows 10](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/event-4776) · Microsoft
- [LDAP Signing Overview for Active Directory](https://learn.microsoft.com/en-us/windows-server/identity/ad-ds/ldap-signing) · Microsoft
- [Audit Kerberos Authentication Service - Windows 10](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/audit-kerberos-authentication-service) · Microsoft
- [Kerberos Constrained Delegation Overview in Windows Server](https://learn.microsoft.com/en-us/windows-server/security/kerberos/kerberos-constrained-delegation-overview) · Microsoft
- [Network security Restrict NTLM Audit incoming NTLM traffic - Windows 10](https://learn.microsoft.com/en-us/previous-versions/windows/it-pro/windows-10/security/threat-protection/security-policy-settings/network-security-restrict-ntlm-audit-incoming-ntlm-traffic) · Microsoft archive
- [How Windows Hello for Business authentication works](https://learn.microsoft.com/en-us/windows/security/identity-protection/hello-for-business/how-it-works-authentication) · Microsoft
- [How to enable LDAP signing - Windows Server](https://learn.microsoft.com/en-us/troubleshoot/windows-server/identity/enable-ldap-signing-in-windows-server) · Microsoft
- [Event ID 1644 when LDAP queries are run - Windows Server](https://learn.microsoft.com/en-us/troubleshoot/windows-server/active-directory/ldap-queries-run-slowly) · Microsoft
- [4625(F) An account failed to log on. - Windows 10](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/event-4625) · Microsoft
- [AD and LDS diagnostic event logging - Windows Server](https://learn.microsoft.com/en-us/troubleshoot/windows-server/active-directory/configure-ad-and-lds-event-logging) · Microsoft
