# Windows Authentication: Complete Guide

**Status:** draft · **Applies to:** Windows Server 2022 and Windows 11

This chapter provides a complete guide to Windows authentication, from naming the credential verifier and tracing one user from desktop sign-in to a remote service, to understanding logon types, Kerberos, NTLM and LDAP. Learn how credentials are checked at each stage and identify where authentication failures occur.

## 1. Sign-in Paths

### 1.1 Name the Credential Verifier

| Verifier | Protocol | Typical use |
|---|---|---|
| **Credential Manager** | Windows Vault, Credential Manager API | Stored passwords, certificates |
| **Kerberos** | Ticket-based sign-in, port 88 | Domain sign-in, service principal names |
| **NTLM** | Challenge-response, port 137/445 | Fallback when Kerberos fails, legacy systems |
| **CredSSP** | Delegated sign-in, port 443 | Remote desktop, remote assistance |
| **Certificate-based** | TLS, port 443 | Smart card, certificate authentication |

### 1.2 Trace One User from Desktop Sign-in to a Remote Service

```powershell
# Check the sign-in event
$filter = @{LogName='Security'; Id=4624; StartTime=(Get-Date).AddHours(-1)}
$events = @(Get-WinEvent -FilterHashtable $filter -MaxEvents 1)

# Extract sign-in details
$event = $events[0] | ForEach-Object { ConvertFrom-AuditXml -Document $_.ToXml() }
Write-Host "User: $($event.Actor)"
Write-Host "Logon Type: $($event.LogonType)"
Write-Host "Session ID: $($event.Session)"

# Check the service the user accessed
# For a file share:
net use Z: \\FS01.lab.example\Reports /persistent:no

# For a web service:
Invoke-WebRequest -Uri 'https://web.example.com' -UseBasicParsing
```

### 1.3 Identify Where Credentials Were Checked

| Check point | What is verified | Event ID |
|---|---|---|
| **Local sign-in** | Credential validity, account status | 4624 |
| **Domain controller** | Kerberos ticket validity, clock sync | 4768, 4769 |
| **File server** | Share and NTFS permissions | 4663, 5156 |
| **Remote service** | Token validity, delegation | 4624 (remote), 4625 (failed remote) |

## 2. Logon Types

### 2.1 Logon Types

| Type | Description | Typical use |
|---|---|---|
| **2** | Interactive logon | User sits at console |
| **3** | Network logon | Access to shared folder, printer |
| **4** | Batch logon | Scheduled tasks, services |
| **5** | Service logon | Service account sign-in |
| **7** | Unlock | Workstation unlock |
| **8** | NetworkCleartext | Credentials supplied in clear form to an authentication package. TLS may still protect network transport. |
| **9** | NewCredentials | Local token can retain the existing identity while outbound requests use different credentials. |
| **10** | RemoteInteractive | Remote Desktop session, distinct from preliminary network authentication |
| **11** | CachedInteractive | Domain sign-in using cached information without contacting a DC for that check |
| **12** | CachedRemoteInteractive | Internal cached remote interactive type, rarely observed |
| **13** | CachedUnlock | Cached unlock path |

### 2.2 Read XML and Follow a Session

```powershell
# Load the helper function
. .\02-windows\powershell\scripts\ConvertFrom-AuditXml.ps1

# Parse a 4624 event
$filter = @{LogName='Security'; Id=4624; StartTime=(Get-Date).AddHours(-1)}
$event = @(Get-WinEvent -FilterHashtable $filter -MaxEvents 1) | ForEach-Object { ConvertFrom-AuditXml -Document $_.ToXml() }

# Extract actor (who signed in), target (who was accessed), and session
$actor = $event.Actor
$target = $event.Target
$session = $event.Session

Write-Host "Actor (sign-in): $actor"
Write-Host "Target (accessed): $target"
Write-Host "Session ID: $session"

# Follow the session to a subsequent event (e.g., 4688 for process creation)
$filter2 = @{LogName='Security'; StartTime=$event.TimeCreated; Id=4688}
$process = @(Get-WinEvent -FilterHashtable $filter2 -MaxEvents 1) | ForEach-Object { ConvertFrom-AuditXml -Document $_.ToXml() }

Write-Host "Subsequent process: $($process.SubjectUserName)"
```

## 3. Trace Kerberos Without Assuming a Fresh Exchange

1. **AS-REQ/AS-REP** is the initial exchange with the authentication service in the KDC. Pre-authentication normally verifies the client before ticket issuance. The ticket-granting ticket (TGT) allows future service requests. The domain KRBTGT account is involved in protecting the TGT.
2. **TGS-REQ/TGS-REP** requests a service ticket for an SPN [service principal name]. Cross-domain access can involve referrals. Review 4769 on the issuing DC. The PAC [ticket authorization data including group information] can contain group data from before a recent change.
3. **AP-REQ** presents the ticket to the service. AP-REP can provide mutual authentication. Session keys support the resulting context. Check the destination's session and the application's authorization decision. Ticket use may involve no fresh DC event.
4. Run `klist.exe` before and after a permitted access to `\\FS01.lab.example\Reports`. Compare validity times, renewal limit, server and encryption types. Check `w32tm.exe /query /status`. Ticket flags and lifetimes follow policy. Kerberos armoring [FAST protection for pre-authentication exchanges] relies on compatible clients and DC settings.

When APP01 needs to reach a second service on behalf of a user, identify both service accounts. Unconstrained delegation has broad scope. Traditional constrained delegation limits destination SPNs on the caller. Resource-based constrained delegation (RBCD) is controlled by the receiving resource. S4U2Self can obtain a service ticket to the service for a user. S4U2Proxy can request a permitted backend ticket using evidence of that user. Review account protection, authentication policies, silos and allowed destinations. Use [scoped 5136 auditing](../../logging/docs/00-index.md#64-ad-scope-and-replication) on SPN, userAccountControl, msDS-AllowedToDelegateTo and msDS-AllowedToActOnBehalfOfOtherIdentity. Do not grant delegation just to test visibility.

## 4. Reduce NTLM in Stages

### 4.1 NTLM Audit and Inventory

NTLM uses Negotiate, Challenge and Authenticate messages. A member server can pass domain validation through Netlogon to a DC. A local authority can validate its own accounts. LM and NTLMv1 are legacy methods. NTLMv2 improves the exchange but still merits a dependency review. Signing protects integrity, sealing adds confidentiality where negotiated and Extended Protection can bind authentication to a service or protected channel.

1. Turn on the [three audit options](../../logging/docs/00-index.md#67-ntlm-kerberos-and-logon-results) first. Inventory client process, target service, account, destination, validation host and observed protocol version. A 4776 alone cannot establish NTLMv1.
2. Compare hostname, expected SPN owner, aliases, DNS, time, trusts and service support. Logons using IP addresses or local accounts can follow other paths. Use the application's supported service name.
3. Record application owner, traffic volume, test cases, service window and any exception expiry. Review LAN Manager authentication level and client/server minimum NTLM session security independently. A global deny can interrupt existing services.
4. Pilot a supported fix, repeat the same business action, verify a service ticket and destination logon, and compare failure rates and existing exceptions. Return to the previously approved policy on regression.

For LDAP, use `ldp.exe` with the approved FQDN, valid TLS trust and an authenticated bind. Compare a base search at RootDSE with a subtree search limited to the lab OU using `(&(objectCategory=person)(objectClass=user))` and only `sAMAccountName` and `objectGUID`. A simple bind needs transport protection. SASL can negotiate signing or sealing. Anonymous discovery may expose limited RootDSE data. StartTLS upgrades an existing LDAP connection. LDAPS starts with TLS. Compare the Global Catalog's partial attributes and [2889, 3039 and 1644](../../logging/docs/00-index.md#65-ldap-and-directory-diagnostics) before diagnosing a missing object.

### 4.2 Focused Identity Checks

For suspected password guessing, test a trial threshold of ten distinct failed requests in ten minutes for one user and verified client. For spraying compare at least five identities and fifteen failed requests from the same verified client in ten minutes. These are lab thresholds only. Reject empty client addresses, count a request once and confirm whether the proxy address represents multiple users. Separate a later successful credential check (1202) from token issuance (1200) and application acceptance.

For suspected NTLM relay or credential reuse compare account, device, target, session protection, expected protocol and source process. NTLM use alone cannot identify the method. For suspected Kerberos abuse compare unusual service diversity, changes in ticket encryption, pre-authentication settings, ticket use and account history. A cache, renewal, referral or another DC can explain missing requests. Treat labels such as Kerberoasting, AS-REP roasting, Golden Ticket, Silver Ticket and Pass-the-Ticket as investigation hypotheses [possible explanations requiring evidence]. Avoid identifying a specific technique from a single 4769 or a missing 4768.

For suspected Golden SAML examine token-signing certificate custody, trusted issuer, changes to claim rules, privileged access and the application's validation record. Compare cloud sign-ins and expected AD FS issuance across all handling nodes. A monitoring gap or an existing session is a plausible alternative. Review configuration and proxy history privately before attributing forgery.

For a change to publication, signing or MFA policy, compare the actor and exact setting in the management audit with the authorized plan. Confirm policy propagation, an affected transaction and the observed result. Keep the detection inactive when essential join fields are absent.

## Sources and Next Steps

- [Authentication architecture](https://learn.microsoft.com/en-us/windows-server/security/windows-authentication/windows-authentication-architecture)
- [4624 fields and types](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/event-4624)
- [NTLM messages](https://learn.microsoft.com/en-us/windows/win32/secauthn/microsoft-ntlm)
- [Kerberos](https://learn.microsoft.com/en-us/windows-server/security/kerberos/kerberos-authentication-overview)
- [Delegation](https://learn.microsoft.com/en-us/windows-server/security/kerberos/kerberos-constrained-delegation-overview)
- [4768 versions and fields](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/event-4768)
- [Windows course map](../../overview/docs/01-course-map.md] · [Windows logging book](../../logging/docs/00-index.md]

---

*This chapter provides comprehensive coverage of Windows authentication from sign-in paths and logon types to Kerberos, NTLM and LDAP tracing, consolidating all exercise stages into one complete guide for administrators and investigators.*