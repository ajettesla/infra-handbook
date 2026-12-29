# Windows Authentication: Complete Guide

**Chapter 11 — Windows authentication**

[← 10 Active Directory and Group Policy](../../active-directory/docs/active-directory-complete.md) · [Course map](../../overview/docs/overview-complete.md#reading-order) · [12 Active Directory Certificate Services →](../../certificates/docs/certificates-complete.md)

> **Status:** draft · **Applies to:** Windows Server 2022 and Windows 11

This chapter provides a complete guide to Windows authentication, from naming the credential verifier and tracing one user from desktop sign-in to a remote service, to understanding logon types, Kerberos, NTLM and LDAP. Learn how credentials are checked at each stage and identify where authentication failures occur.

## 1. Sign-in Paths — from a credential to an access token

Authentication answers **who are you?** Authorization answers **what may you do?** Auditing answers **which operation was recorded?** The three can succeed or fail independently. A correct password does not grant administrator permissions; a successful sign-in on CL01 is not proof of access to FS01.

<a id="6-local-sign-in-path"></a>

### 1.0 Start with local sign-in

LogonUI loads a credential provider for the selected tile. Winlogon coordinates interactive sign-in. The Local Security Authority in LSASS uses authentication packages and policy to determine an identity and logon session. A local account can be validated against the machine SAM. Domain credentials normally involve a DC. When the DC is unavailable, a permitted cached interactive sign-in can use locally cached verification data. That lets the user reach the desktop but cannot guarantee current access to a network resource.

Applications request Windows authentication through SSPI [Security Support Provider Interface]. Negotiate selects a mutually available package, commonly Kerberos for a correctly named domain service, sometimes NTLM when policy and circumstances allow it. An application can request one package directly. Credential Manager stores certain saved credentials. DPAPI [Data Protection API] protects data using user or machine context. Windows Hello for Business uses a key associated with a device and user. Its PIN unlocks local use of the key. It is not a domain password sent to every service. Smart cards similarly need an accessible key, certificate trust and a supported identity mapping.

Before joining a domain, sign in with your existing local test account (for example `.\LabReader`). Read the token with `whoami.exe /all` and verify its local SID with `Get-LocalUser -Name LabReader` in an authorized administrative shell. A successful local sign-in does not require the domain controller. Logon type 2 describes an interactive console sign-in; the full type table follows in section 2. Compare the process identity and the account store before adding Kerberos or NTLM.

### 1.1 Components and boundaries

| Component | Purpose | Where |
|---|---|---|
| Winlogon and LogonUI | Coordinate interactive sign-in, lock/unlock and the credential UI | Client or server desktop |
| Credential provider | Collects credential input (password, smart card or supported method); not the account authority | Signing-in system |
| LSA hosted by LSASS | Coordinates authentication packages, logon sessions, policy and token creation | Each Windows host |
| SAM | Authority for local accounts on a member/workstation; see [identity stores](../../accounts/docs/accounts-complete.md#12-where-identities-and-policy-live) | Local system |
| AD DS and KDC | Domain identity and Kerberos ticket authority; DCs also handle applicable NTLM validation via Netlogon | Domain controllers |
| Security Support Provider Interface (SSPI) | Interface applications use to establish a security context (Negotiate, Kerberos, NTLM, Schannel and others) | Client and service application |
| Credential Manager | Storage/retrieval for saved credentials; not a universal verifier | User/computer credential store |
| Resource server | Validates authentication context, establishes a token, enforces policy and resource ACLs | FS01, APP01 etc. |

**Different principal stores converge at logon.**

```mermaid
flowchart TD
    subgraph INTER["Interactive sign-in"]
        C["LogonUI / Credential Provider"] --> W["Winlogon and LSA packages"]
        W --> A{"Account context and protocol"}
        A -->|Local| S["Local SAM"]
        A -->|Domain| K["Domain controller"]
        A -->|Eligible offline| O["Cached domain sign-in"]
        S --> T["Logon session and primary token"]
        K --> T
        O --> T
        T --> P["User processes"]
    end
    subgraph NET["Network authentication"]
        P --> SS["SSPI / Negotiate"]
        SS --> N["Kerberos or NTLM to destination"]
        N --> R["Server security context or impersonation"]
        R --> X["Share, filesystem or application authorization"]
        X --> E["Access outcome"]
    end
```

A logon session is a security context on a particular host (LUID [locally unique identifier]). A process's primary token contains the user SID, group SIDs, privileges and integrity information. A thread may impersonate a remote caller; the server does not simply borrow the client's local Windows token. Resource access is evaluated on the system that owns the resource. Cached domain sign-in can permit access to a previously used workstation when a DC is unavailable, but does not mean new domain network ticket issuance will work.

### 1.2 Choose the protocol by task, not by port alone

| Task | Protocol and path | Typical transport |
|---|---|---|
| Local interactive sign-in | LSA uses local account authority, no DC required | Local interfaces |
| Kerberos | Client ↔ DC KDC for tickets, client ↔ target service for ticket presentation | 88 TCP/UDP to KDC; target's own application port |
| NTLM | Client ↔ resource server challenge/response; domain authority via Netlogon as applicable | SMB/HTTP/RPC or other carrier, not a single dedicated NTLM port |
| SMB share | Kerberos or NTLM security context; server applies share and NTFS access | TCP 445 |
| LDAP | Directory queries and modifications; SASL [authentication framework] with Kerberos/Negotiate or simple bind protected by TLS | TCP 389, 636; GC 3268/3269 |
| RDP | TLS and Network Level Authentication (NLA) using CredSSP on supported configurations; interactive session after authentication | TCP/UDP 3389 by default |
| HTTPS with certificate | TLS validates service name and trust; optional client cert, app sign-in may be separate | TCP 443 normally |
| Windows domain smart-card logon | Kerberos PKINIT [public-key initial authentication] with certificate/key and domain mapping | KDC 88; certificate trust/revocation paths as configured |
| SSH | OpenSSH server and its supported password/public-key methods; resulting Windows account and token as applicable | TCP 22 by default |
| AD FS web application | Federation service authenticates and issues configured signed tokens; RP validates claims and then authorizes | HTTPS 443 normally |

Kerberos and NTLM are providers/protocols, not account stores. LDAP is a directory protocol; DNS locates infrastructure; TLS protects a communication channel and verifies certificates; AD FS issues application tokens. See [AD DS](../../active-directory/docs/active-directory-complete.md), [AD CS](../../certificates/docs/certificates-complete.md) and [AD FS](../../ad-fs/docs/ad-fs-complete.md).

### 1.3 Follow a real sign-in path in the disposable lab

Run as ordinary Priya on CL01 after domain join and configuring the Reports share in the [AD lab](../../active-directory/docs/active-directory-complete.md) and reviewing [domain authorization](../../accounts/docs/accounts-complete.md#9-domain-accounts-and-group-design). Keep the same session and record UTC time. Do not clear existing tickets or connections on a production host.

```powershell
whoami.exe /all
$env:LOGONSERVER
klist.exe
nltest.exe /dsgetdc:lab.example
Resolve-DnsName fs01.lab.example
Test-NetConnection fs01.lab.example -Port 445
Get-ChildItem '\\FS01.lab.example\Reports'
klist.exe
```

At the resource server check Security 4624/4625 (session authentication), 5140/5145 (share access with appropriate auditing), and 4663 (audited file access, requiring SACL). At a DC check 4768/4769 for Kerberos requests or 4776 for NTLM credential validation when relevant. A cached ticket or existing SMB session can result in no fresh DC ticket event. 5156 means a Windows Filtering Platform connection was permitted, not file access. Review actual audit settings and record host, UTC time, account, logon ID and target.

## 2. Logon Types

### 2.1 Logon Types

| Type | Description | Typical use |
|---|---|---|
| **0** | System context | System account at startup on supported paths |
| **2** | Interactive | Local desktop sign-in |
| **3** | Network | Access to shared folder, printer |
| **4** | Batch | Scheduled tasks using batch logon |
| **5** | Service | Service Control Manager starts a service identity |
| **7** | Unlock | Existing workstation unlocked |
| **8** | NetworkCleartext | Credentials supplied in clear form to an authentication package. TLS may still protect network transport. |
| **9** | NewCredentials | Local token can retain the existing identity while outbound requests use different credentials. |
| **10** | RemoteInteractive | Remote Desktop session, distinct from preliminary network authentication |
| **11** | CachedInteractive | Domain sign-in using cached information without contacting a DC for that check |
| **12** | CachedRemoteInteractive | Internal cached remote interactive type, rarely observed |
| **13** | CachedUnlock | Cached unlock path |

### 2.2 Read XML and Follow a Session

Run elevated on the destination host, after confirming audit policy. This selects **successful logons for the lab user on that host**, then looks for process events with the same local logon ID. It does not confuse the Subject (reporting/requesting identity) with the New Logon (target identity). The same ID on another host does not identify this session.

```powershell
function Get-EventFields($Event) {
    $fields = @{}
    ([xml]$Event.ToXml()).Event.EventData.Data | ForEach-Object {
        $fields[[string]$_.Name] = [string]$_.'#text'
    }
    $fields
}
$start = (Get-Date).AddHours(-1)
$logon = Get-WinEvent -FilterHashtable @{LogName='Security';Id=4624;StartTime=$start} |
    Where-Object { (Get-EventFields $_).TargetUserName -eq 'priya' } |
    Select-Object -First 1
if ($logon) {
    $d = Get-EventFields $logon
    $d | Format-Table -AutoSize
    $id = $d.TargetLogonId
    Get-WinEvent -FilterHashtable @{LogName='Security';Id=4688;StartTime=$logon.TimeCreated} |
        Where-Object {
            $p = Get-EventFields $_
            ($p.SubjectLogonId -eq $id) -or ($p.TargetLogonId -eq $id)
        } | Select-Object TimeCreated,Id,MachineName,RecordId
} else { 'No matching logon in this time window; check the host, time, account and audit policy.' }
```

Process creation auditing must be enabled to see 4688. A network-only SMB session need not create a new process as Priya. Review event version and named XML fields; don't infer causation from a nearby timestamp. For a network logon, look for sharing events with a corresponding SubjectLogonId if generated.

### 2.3 NTLM and the machine secure channel

NTLM uses a challenge sent by the server and a response derived from the client's credential; the password itself is not transmitted as plaintext by that exchange. With a local identity, validation occurs against the accepting machine's authority. With a domain identity, the accepting member can use Netlogon and its secure relationship with a DC to ask the domain authority to validate. No TGT or service ticket is issued by NTLM. Negotiate can select a supported protocol depending on identity, target name, application and policy; don't infer the result from a TCP port or from the word Negotiate alone. Inspect the authentication package and associated DC evidence.

A domain computer account has its own machine password and secure channel; this is separate from the human user's password. A failed machine trust after a snapshot or long offline period may disrupt domain operations even when Priya's password is correct.

```powershell
# On domain member CL01 or FS01 only; read-only checks, not repair.
Test-ComputerSecureChannel -Verbose
nltest.exe /sc_query:lab.example
w32tm.exe /query /status
```

Use the [AD DS troubleshooting sequence](../../active-directory/docs/active-directory-complete.md) for DNS, replication and trust; diagnose before any reset. Do not weaken NTLM, LDAP signing, certificate validation or Kerberos settings to obtain a successful lab result.

## 3. Trace Kerberos Without Assuming a Fresh Exchange

### 3.1 Kerberos Exchange Steps

1. **AS-REQ/AS-REP** is the initial exchange with the authentication service in the KDC. Pre-authentication normally verifies the client before ticket issuance. The ticket-granting ticket (TGT) allows future service requests. The domain KRBTGT account is involved in protecting the TGT.
2. **TGS-REQ/TGS-REP** requests a service ticket for an SPN [service principal name]. Cross-domain access can involve referrals. Review 4769 on the issuing DC. The PAC [ticket authorization data including group information] can contain group data from before a recent change.
3. **AP-REQ** presents the ticket to the service. AP-REP can provide mutual authentication. Session keys support the resulting context. Check the destination's session and the application's authorization decision. Ticket use may involve no fresh DC event.
4. Run `klist.exe` before and after a permitted access to `\\FS01.lab.example\Reports`. Compare validity times, renewal limit, server and encryption types. Check `w32tm.exe /query /status`. Ticket flags and lifetimes follow policy. Kerberos armoring [FAST protection for pre-authentication exchanges] relies on compatible clients and DC settings.

### 3.2 Kerberos in the Reports Lab

The KDC [ticket service on a DC] acts as both authentication server and ticket granting server. An SPN [service principal name] identifies the account serving a particular network name. For ordinary SMB on FS01, the computer account normally holds the relevant host identity. Windows maps some service classes to HOST. An explicit CIFS entry need not be visible for every working share.

1. CL01 finds a DC using DNS. On a fresh domain sign-in its authentication service request (AS-REQ) normally contains pre-authentication [proof of access to the account credential]. The AS-REP returns a ticket-granting ticket (TGT) and protected client session information. Inspect DC Security 4768 and failures such as 4771.
2. Priya opens `\\FS01.lab.example\Reports`. Without a cached suitable service ticket, the client sends a TGS-REQ using the TGT. The KDC returns a TGS-REP containing a service ticket protected for the target service. Look for 4769 on the issuing DC. ServiceName may be an account like FS01$, even when `klist` shows a CIFS SPN.
3. CL01 presents the service ticket and authenticator to FS01 in an AP-REQ. Mutual authentication can include an AP-REP. The service validates the ticket. The PAC supports building the user's security context.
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

### 3.3 Delegation

When APP01 needs to reach a second service on behalf of a user, identify both service accounts. Unconstrained delegation has broad scope. Traditional constrained delegation limits destination SPNs on the caller. Resource-based constrained delegation (RBCD) is controlled by the receiving resource. S4U2Self can obtain a service ticket to the service for a user. S4U2Proxy can request a permitted backend ticket using evidence of that user.

Review account protection, authentication policies, silos and allowed destinations. Use [scoped 5136 auditing](../../logging/docs/logging.md#64-ad-scope-and-replication) on SPN, userAccountControl, msDS-AllowedToDelegateTo and msDS-AllowedToActOnBehalfOfOtherIdentity. Do not grant delegation just to test visibility.

## 4. Reduce NTLM in Stages

### 4.1 NTLM Audit and Inventory

NTLM uses Negotiate, Challenge and Authenticate messages. A member server can pass domain validation through Netlogon to a DC. A local authority can validate its own accounts. LM and NTLMv1 are legacy methods. NTLMv2 improves the exchange but still merits a dependency review. Signing protects integrity, sealing adds confidentiality where negotiated and Extended Protection can bind authentication to a service or protected channel.

1. Turn on the [three audit options](../../logging/docs/logging.md#67-ntlm-kerberos-and-logon-results) first. Inventory client process, target service, account, destination, validation host and observed protocol version. A 4776 alone cannot establish NTLMv1.
2. Compare hostname, expected SPN owner, aliases, DNS, time, trusts and service support. Logons using IP addresses or local accounts can follow other paths. Use the application's supported service name.
3. Record application owner, traffic volume, test cases, service window and any exception expiry. Review LAN Manager authentication level and client/server minimum NTLM session security independently. A global deny can interrupt existing services.
4. Pilot a supported fix, repeat the same business action, verify a service ticket and destination logon, and compare failure rates and existing exceptions. Return to the previously approved policy on regression.

For LDAP, use `ldp.exe` with the approved FQDN, valid TLS trust and an authenticated bind. Compare a base search at RootDSE with a subtree search limited to the lab OU using `(&(objectCategory=person)(objectClass=user))` and only `sAMAccountName` and `objectGUID`. A simple bind needs transport protection. SASL can negotiate signing or sealing. Anonymous discovery may expose limited RootDSE data. StartTLS upgrades an existing LDAP connection. LDAPS starts with TLS. Compare the Global Catalog's partial attributes and [2889, 3039 and 1644](../../logging/docs/logging.md#65-ldap-and-directory-diagnostics) before diagnosing a missing object.

### 4.2 Focused Identity Checks

For suspected password guessing, test a trial threshold of ten distinct failed requests in ten minutes for one user and verified client. For spraying compare at least five identities and fifteen failed requests from the same verified client in ten minutes. These are lab thresholds only. Reject empty client addresses, count a request once and confirm whether the proxy address represents multiple users. Separate a later successful credential check (1202) from token issuance (1200) and application acceptance.

For suspected NTLM relay or credential reuse compare account, device, target, session protection, expected protocol and source process. NTLM use alone cannot identify the method. For suspected Kerberos abuse compare unusual service diversity, changes in ticket encryption, pre-authentication settings, ticket use and account history. A cache, renewal, referral or another DC can explain missing requests. Treat labels such as Kerberoasting, AS-REP roasting, Golden Ticket, Silver Ticket and Pass-the-Ticket as investigation hypotheses [possible explanations requiring evidence]. Avoid identifying a specific technique from a single 4769 or a missing 4768.

For suspected Golden SAML examine token-signing certificate custody, trusted issuer, changes to claim rules, privileged access and the application's validation record. Compare on-premises application's sign-ins and expected AD FS issuance across all handling nodes. A monitoring gap or an existing session is a plausible alternative. Review configuration and proxy history privately before attributing forgery.

For a change to publication, signing or MFA policy, compare the actor and exact setting in the management audit with the authorized plan. Confirm policy propagation, an affected transaction and the observed result. Keep the detection inactive when essential join fields are absent.

## 5. LDAP Security and Diagnostic Logs

LDAP [directory query and update protocol] uses a bind to establish identity. The client specifies a base DN, search depth, filter and desired attributes. In `ldp.exe` connect to DC01.lab.example, bind as the current domain user using integrated authentication and search `OU=People,OU=Lab,DC=lab,DC=example` with subtree scope and `(sAMAccountName=priya)`. Request only `displayName`, `sAMAccountName` and `objectGUID`. Compare the returned DN with `Get-ADUser priya`. AD PowerShell commonly uses AD Web Services and is not a direct LDAP packet test.

LDAP signing protects message integrity. TLS protects the channel. Channel binding links supported authentication to the TLS connection. A simple bind with no protected channel can expose a password. Use integrated signed authentication or validated TLS. LDAPS normally starts TLS on 636. StartTLS upgrades a connection on 389. Verify certificate name, chain, validity and private key. Do not bypass validation to make a test pass.

For a short DC audit, record the existing DWORD `16 LDAP Interface Events` under `HKLM\SYSTEM\CurrentControlSet\Services\NTDS\Diagnostics`. Set it to decimal **2** for the observation window. Directory Service 2889 can identify unsigned or otherwise insecure bind attempts covered by this diagnostic. Compare summary and rejection records 2886–2888. A properly protected test can correctly produce no 2889. Review channel binding records such as 3039 where supported. Restore the original value after collecting results.

Expensive searches are a different investigation. The `15 Field Engineering` category at level 5 with applicable search thresholds can generate 1644 in Directory Service. This can be very noisy. Use a bounded window on a test DC, preserve the original value and inspect entries visited versus returned, filter and client. A legitimate but poorly indexed query can be expensive. Restore your original diagnostic level. Plan signing and binding enforcement after checking every application owner and testing compatible clients.

## 6. Authentication abuse and defensive investigation

### Kerberoasting: weak service account keys

A domain user can legitimately request a service ticket for a registered SPN [service principal name]. The service portion is protected using a key associated with the service identity. A stolen or collected ticket can be subjected to offline password guesses; success depends on the strength of the service account's secret, not on how many online sign-in failures the domain allows. AES helps but does not make a weak password safe. This differs from a forged ticket and does not mean every service-ticket request is hostile.

Monitor DC Security 4769 with Kerberos service-ticket auditing enabled, comparing unusual request volumes, requesting accounts, SPNs and encryption types against an approved baseline. RC4 is a review signal, not proof; AES tickets can also be targets. Prefer gMSAs where supported, long unique managed secrets, modern supported encryption and least privilege. Inventory SPN owners and investigate unexpected changes with the AD team. Normal service use also generates 4769.

### Pass-the-hash: misuse of an NTLM-equivalent secret

NTLM authentication proves knowledge of a credential-derived secret through a challenge/response exchange. If that secret is compromised, it may be misused to authenticate without ever recovering the clear-text password. It is not the same as guessing a Kerberos service account password or relaying a live authentication exchange. Access still depends on the identity's rights and the target's policy.

Limit privileged logon to approved administration hosts, use Windows LAPS for unique local administrator passwords, deploy Credential Guard where supported, and inventory and reduce NTLM with the staged process in section 4. On the destination, compare Security 4624 type 3 (network), authentication package, source and account with process/service/file evidence; inspect 4776 on the validating authority where applicable. These records cannot prove whether the user had a password or a hash. Correlate with endpoint credential compromise alerts and ownership before reaching a conclusion.

```mermaid
flowchart TD
    A["Authentication evidence"] --> B["Kerberos service ticket requests"]
    A --> C["NTLM network logon"]
    B --> D["4769 + SPN owner + baseline"]
    C --> E["4624 destination + 4776 authority"]
    D --> F["Correlate with account, host and endpoint evidence"]
    E --> F
```

Further reading: [Credential Guard](https://learn.microsoft.com/en-us/windows/security/identity-protection/credential-guard/), [Windows LAPS](https://learn.microsoft.com/en-us/windows-server/identity/laps/laps-overview), [event 4769](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/event-4769). See [networking](../../networking/docs/networking.md#64-follow-the-file-request-from-both-ends) for the separate SMB relay boundary.

## 7. NTLM in the Same Environment

**NTLM challenge-response path for domain credentials.**

```mermaid
sequenceDiagram
    participant C as Client
    participant S as Target server
    participant D as Domain controller
    C->>S: Negotiate NTLM
    S-->>C: Challenge
    C->>S: Authenticate response
    S->>D: Validate via Netlogon secure channel
    D-->>S: Validation result and account information
    S->>S: Construct logon context and check authorization
    S-->>C: Access result
```

NTLM [NT LAN Manager] uses a challenge and response. A client and server negotiate features. The server sends a fresh challenge. The client returns a response derived from credential material and the exchange. A local account can be validated locally. For a domain account the receiving machine normally uses its Netlogon secure channel to obtain validation from a DC. Authentication does not require sending a reusable clear password in those messages. This does not provide the same service identity guarantees as Kerberos.

Legacy LM and NTLMv1 have serious protection limitations. Inventory use before tightening policy. NTLMv2 still needs protections such as service signing, channel binding where supported and a plan to remove unnecessary fallback. Access by IP address, an alias with a missing service identity, non-domain devices and older applications are common leads. An IP connection alone does not prove NTLM.

### 7.1 Configure Observation Before Restrictions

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

## Authentication tools by decision and failure boundary

| Decision | Tool | What is not proved |
|---|---|---|
| Local token | whoami /all, Task Manager Details | network server token may differ |
| Domain member trust | Test-ComputerSecureChannel (member only), nltest /sc_query:lab.example | not user's password |
| DC locator/time | nltest /dsgetdc:lab.example, Resolve-DnsName, w32tm /query /status | ticket issuance not guaranteed |
| Kerberos cache | klist (current session) | ticket use or new issuance at destination |
| SPN ownership | setspn -Q specific SPN | target service config or access |
| LDAP | ldp.exe secure bind and search, Test-NetConnection for port | TCP success not valid bind/TLS |
| RDP/WinRM/SMB | matching service/client commands, logs on server | protocol listener not permission |
| Certificates | certlm.msc, certutil, actual TLS client | certificate exists not valid service binding |
| Web federation | AD FS/admin and Security, application validation logs | token issuance not app authorization |

Use explicit on-premises identity names and approved credentials; never ask an ordinary user for passwords in a script. Inspect current logon type, package, target user, account domain and local logon ID in 4624/4625 before correlating. For a cached domain logon or existing service session, do not assume there must be a fresh DC ticket event. Compare negative test (read-only user denied write) with successful sign-in to distinguish authorization, authentication and network failures. See [network diagnostics](../../tools/docs/network-diagnostics.md) and [log archive operations](../../logging/docs/log-lifecycle.md) for proof retention. Do not clear tickets, reset trust or weaken NTLM/LDAP/TLS policy to debug a production path.

## Verify

Compare the client ticket cache, the DC's records and the receiving server's session for the same request.

- The logon type, target SID, local logon ID and source attribution are explained.
- The component that made the authentication decision is identified.
- A Kerberos trace shows AS-REQ, TGS-REQ and AP-REQ where applicable.
- Delegation scope, SPN ownership and allowed destinations are reviewed.
- NTLM audit options are enabled and the inventory is complete.
- LDAP binds use approved transport protection and scoped searches.

## Troubleshooting

| Symptom | Likely cause | Fix |
|---|---|---|
| No new 4769 | Existing service ticket | Review ticket start times and established SMB connections. |
| No 2889 on a secure query | The diagnostic targets insecure binds | Confirm connection protection and avoid weakening LDAP. |
| 4625 with unexpected SubStatus | Disabled, expired, locked, or wrong password | Inspect Status and SubStatus, confirm the package's error namespace |
| Kerberos ticket present but service denied | SPN mismatch, delegation scope, or PAC stale | Compare `klist`, SPN owner, delegation settings, and 4769 on the issuing DC |
| NTLM used where Kerberos expected | IP address, alias, or service not supporting Kerberos | Compare hostname, SPN, DNS, and application service name |
| Delegation fails silently | Account protection, silo, or allowed destination missing | Check userAccountControl, msDS-AllowedToDelegateTo, and 5136 auditing |
| LDAP bind fails | Transport protection missing or wrong port | Check TLS trust, LDAPS vs StartTLS, and simple bind requirements |
| Cached credentials used instead of fresh DC check | Domain controller unreachable or cached check eligible | Compare 4624 Type 11 vs Type 3, check DC connectivity and caching policy |

## References

- [Windows authentication architecture](https://learn.microsoft.com/en-us/windows-server/security/windows-authentication/windows-authentication-architecture)
- [Credentials processes in Windows authentication](https://learn.microsoft.com/windows-server/security/windows-authentication/credentials-processes-in-windows-authentication)
- [4624 logon events](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/event-4624)


- Related lesson: [WMI, WinRM, RDP and SSH](../../remote-management/docs/remote-management.md).
- [Authentication architecture](https://learn.microsoft.com/en-us/windows-server/security/windows-authentication/windows-authentication-architecture) · Microsoft
- [4624 fields and types](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/event-4624) · Microsoft
- [NTLM messages](https://learn.microsoft.com/en-us/windows/win32/secauthn/microsoft-ntlm) · Microsoft
- [Kerberos](https://learn.microsoft.com/en-us/windows-server/security/kerberos/kerberos-authentication-overview) · Microsoft
- [Delegation](https://learn.microsoft.com/en-us/windows-server/security/kerberos/kerberos-constrained-delegation-overview) · Microsoft
- [4768 versions and fields](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/event-4768) · Microsoft
- [4769(S, F) A Kerberos service ticket was requested. - Windows 10](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/event-4769) · Microsoft
- [4776(S, F) The computer attempted to validate the credentials for an account. - Windows 10](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/event-4776) · Microsoft
- [LDAP Signing Overview for Active Directory](https://learn.microsoft.com/en-us/windows-server/identity/ad-ds/ldap-signing) · Microsoft
- [Audit Kerberos Authentication Service - Windows 10](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/audit-kerberos-authentication-service) · Microsoft
- [Kerberos Constrained Delegation Overview in Windows Server](https://learn.microsoft.com/en-us/windows-server/security/kerberos/kerberos-constrained-delegation-overview) · Microsoft
- [Network security Restrict NTLM Audit NTLM authentication in this domain - Windows 10](https://learn.microsoft.com/en-us/windows/security/threat-protection/security-policy-settings/network-security-restrict-ntlm-audit-ntlm-authentication-in-this-domain) · Microsoft
- [Network security Restrict NTLM Audit incoming NTLM traffic - Windows 10](https://learn.microsoft.com/en-us/previous-versions/windows/it-pro/windows-10/security/threat-protection/security-policy-settings/network-security-restrict-ntlm-audit-incoming-ntlm-traffic) · Microsoft archive
- [How Windows Hello for Business authentication works](https://learn.microsoft.com/en-us/windows/security/identity-protection/hello-for-business/how-it-works-authentication) · Microsoft
- [How to enable LDAP signing - Windows Server](https://learn.microsoft.com/en-us/troubleshoot/windows-server/identity/enable-ldap-signing-in-windows-server) · Microsoft
- [Event ID 1644 when LDAP queries are run - Windows Server](https://learn.microsoft.com/en-us/troubleshoot/windows-server/active-directory/ldap-queries-run-slowly) · Microsoft
- [4625(F) An account failed to log on. - Windows 10](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/event-4625) · Microsoft
- [AD and LDS diagnostic event logging - Windows Server](https://learn.microsoft.com/en-us/troubleshoot/windows-server/active-directory/configure-ad-and-lds-event-logging) · Microsoft
- [Windows course map](../../overview/docs/overview-complete.md#windows-course-map) · [Windows logging book](../../logging/docs/logging.md)
