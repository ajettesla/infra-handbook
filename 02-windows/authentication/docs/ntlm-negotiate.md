# 11.03 — NTLM, Negotiate, machine trust and safe migration

[← 11.02 Kerberos](kerberos-ticket-lifecycle.md) · [Chapter guide](../../11-authentication/README.md) · [11.04 Service authentication →](service-authentication-delegation.md)

**Scope:** private Windows member/workgroup systems and AD lab, Server 2022/2025, Windows 11. Use existing approved authentication routes and ordinary test identities. Do not enable legacy protocols or weaken protections to reproduce events. Live validation pending.

## 1. NTLM is a security package/protocol, not a user database

An account can be local (SAM on receiving machine) or domain (AD on DC). NTLM proves knowledge of credential-derived material through challenge/response rather than issuing Kerberos tickets. The target resource receives protocol messages; a domain member can obtain validation from a DC via its machine secure channel. The receiving service still constructs a local security context and checks resource permissions.

```mermaid
sequenceDiagram
    participant C as Client
    participant S as Target resource server
    participant D as Account authority
    C->>S: Type 1 NEGOTIATE (capabilities)
    S-->>C: Type 2 CHALLENGE (fresh challenge, flags, target info)
    C->>S: Type 3 AUTHENTICATE (proof and identity)
    alt Domain account
        S->>D: Validation over Netlogon secure channel
        D-->>S: Result and relevant account/session data
    else Server-local account
        S->>S: Validate with local SAM authority
    end
    S->>S: Local security context and permissions
    S-->>C: Application outcome
```

NTLM messages may be embedded in SMB Session Setup, HTTP authentication or RPC/security-provider tokens. NTLM has no single dedicated client-server port. Netlogon uses separate RPC mechanisms. Local SAM account authentication is possible without an AD domain.

## 2. Message types and negotiated features

| Message | Logical contents | Why it exists |
|---|---|---|
| Type 1 NEGOTIATE_MESSAGE | Capabilities/preference flags | Client initiates connection-oriented security negotiation |
| Type 2 CHALLENGE_MESSAGE | Server challenge; flags; target name/info where supported | Server asks client to demonstrate credential possession |
| Type 3 AUTHENTICATE_MESSAGE | Client identity, response, negotiated context data; message integrity information where applicable | Server/authority verifies proof |
| Message signatures | Integrity data when negotiated and requested by app | Protect application message integrity using session context |

The NTLM version is selected/configured by the client and server policy; it is not an ordinary "negotiate best version" mechanism. Capability flags negotiate things such as Unicode, signing, sealing and key exchange. A Type 3 message contains sensitive authentication data, although not the clear password. Do not collect or publicly share authentication message bytes.

### 2.1 What is a hash? What is a response?

A password is human-entered secret. A hash is a deterministic derived value used by some credential systems. A challenge is fresh server data; a response is computed using credentials and protocol inputs. Protect both verifier-like credential material and recorded responses. An NTLMv2 response is not the same thing as an NT hash, and a challenge/response is not a Kerberos ticket. NTLMv2 incorporates challenge-response protections that improve on legacy variants but does not provide the same service identity guarantees as Kerberos.

| Method | Security/compatibility context |
|---|---|
| LM | Historical weak credential/response design, obsolete |
| NTLMv1 | Legacy weak challenge-response, removed starting in Windows 11 24H2 and Server 2025 |
| NTLMv2 | Still present for compatibility; inventory and migrate where possible |
| Kerberos | Different trusted-ticket design with named service identity and mutual authentication where used |

Modern Windows is moving away from NTLM. Removal of NTLMv1 doesn't mean all NTLM usage disappeared; check actual build, patch level and Microsoft documentation before a migration.

### 2.2 Signing, sealing, TLS and Extended Protection

NTLM session signing protects integrity where requested/negotiated; sealing protects confidentiality where supported. SMB message signing is an application protocol protection, separate from the fact that NTLM authenticated the session. TLS protects traffic and verifies certificates; Extended Protection for Authentication (EPA) can bind integrated authentication to service/channel information. Channel binding ties applicable authentication to TLS channel, and service binding checks intended service identities. Signing requirements, EPA and certificate validation can disrupt unsupported clients if changed blindly; pilot compatibility.

```mermaid
flowchart TB
    A["Account proof: NTLM"] --> B["Established security context"]
    B --> C["Application authentication outcome"]
    C --> D["SMB signing or HTTP/IIS security policy"]
    E["TLS + certificate trust where applicable"] --> D
    F["Channel/service binding where supported"] --> D
    D --> G["Resource authorization"]
```

Relay is misuse of a legitimate authentication exchange forwarded to another service that accepts it without adequate binding/protection; credential possession/reuse is different. A challenge alone is not protection against all forwarding. Require supported signing, EPA/channel binding, least privilege, service isolation and Kerberos wherever feasible. No attack simulation or credential extraction is required to learn these distinctions.

## 3. Negotiate (SPNEGO) and the application

SSPI is the Windows API contract for security contexts, not a protocol itself. The Negotiate package uses SPNEGO (Simple and Protected GSS-API Negotiation Mechanism) to choose an available mechanism, commonly Kerberos if identity/target/environment allow, otherwise NTLM where allowed; applications can request a package directly. Negotiation metadata, server/client support and policy all matter. A failure after choosing Kerberos does not guarantee NTLM fallback.

```mermaid
flowchart TD
    A["Application requests SSPI Negotiate for target"] --> B["Mechanism and capability negotiation"]
    B --> K{"Suitable Kerberos context?"}
    K -->|Yes| C["Kerberos service ticket / AP exchange"]
    K -->|No, fallback permitted| D["NTLM challenge-response"]
    K -->|No permitted mechanism| F["Authentication failure"]
    C --> E["Service security context"]
    D --> E
    E --> G["App permissions"]
```

Reasons to examine: local authority identity, no domain trust/DC reachability, non-domain client, missing/incorrect service principal, application requesting NTLM explicitly, alias or IP-based target name, service not supporting Kerberos. Use destination 4624 package fields and application evidence. "Negotiate" alone may not expose chosen mechanism; correlate with relevant ticket/credential-validation records when available. See [11.04](service-authentication-delegation.md).

## 4. Machine secure channel

A domain member computer account (e.g. CL01$) has its own SID and shared trust secret with the domain. Netlogon helps locate DCs and validates domain authentication through its secure channel. The machine secret is not Priya's password. A broken secure channel can affect normal domain auth, policy and membership despite correct human credentials.

```powershell
Get-Service Netlogon
Test-ComputerSecureChannel -Verbose
nltest.exe /sc_query:lab.example
nltest.exe /dsgetdc:lab.example
Get-ADComputer CL01 -Properties PasswordLastSet,DNSHostName,Enabled |
    Select Name,PasswordLastSet,DNSHostName,Enabled
w32tm.exe /query /status
```

Run Test-ComputerSecureChannel on a member/workstation, not DC. Select actual member account/state on management host. Verify name resolution, time, network, selected DC and machine state before a repair decision. `Test-ComputerSecureChannel -Repair`, `Reset-ComputerMachinePassword` and trust-reset commands mutate trust and can disrupt access; use only supported authorized recovery after capturing evidence and console access. Do not automatically unjoin/rejoin because it can mask the cause and change computer-account state. See [10.03](../../active-directory/docs/replication-topology.md).

## 5. Configuration: audit before restriction

NTLM policy lives in Computer Configuration → Windows Settings → Security Settings → Local Policies → Security Options. Apply the [10 GPO pilot method](../../active-directory/docs/group-policy-advanced.md). A local change may be overridden by domain policy.

| Host | Policy name under Network security | Observation |
|---|---|---|
| Client | Restrict NTLM: Outgoing NTLM traffic to remote servers | Audit all (not deny), inventory app/target |
| Resource server | Restrict NTLM: Audit Incoming NTLM Traffic | Enable auditing for all accounts (where supported) |
| DC | Restrict NTLM: Audit NTLM authentication in this domain | Enable all; audit domain validation |
| DC | Restrict NTLM: NTLM authentication in this domain | Restriction/deny policy, separate from audit |
| Client/server | LAN Manager authentication level | Compatibility/protocol behavior |
| Client/server | Minimum session security for NTLM SSP based clients/servers | Session security requirements |
| Client/DC | Approved exceptions | Narrow documented exceptions to restriction policy, not blanket allow |

Do not set deny policies while experimenting. Audit options generate NTLM Operational evidence independently of Advanced Audit Policy. Credential Validation and Logon policy create Security events. Set by responsible host role; monitor volume and app dependency. Inspect effective resultant policy and actual installed channels rather than relying on one registry value.

```powershell
gpresult.exe /scope computer /r
Get-WinEvent -ListLog '*NTLM*' -ErrorAction SilentlyContinue |
    Select LogName,IsEnabled,RecordCount,MaximumSizeInBytes
auditpol.exe /get /subcategory:"Credential Validation"
auditpol.exe /get /subcategory:"Logon"
```

Use [17.02](../../logging/docs/audit-policy-reference.md) for exact syntax/subcategory GUIDs on localized systems. NTLM Operational events in the 800x range depend on audit/block policy, role and version. Read provider message and XML; don't force a fixed set of IDs to be emitted on every machine.

## 6. Lab — ordinary local-account resource authentication

Use a separate disposable workgroup server or member FS01 with a **dedicated server-local standard user**, approved test share and expected local user permission. Do not use a local administrator (remote UAC filtering can complicate result) or a privileged domain account. From a separate test client session use the supported Windows credential prompt for that exact share; never embed passwords. Ensure no pre-existing session to the same server with other credentials beforehand (Windows can reject conflicting connections). If existing policy blocks NTLM, record expected denial and stop.

On receiving VM check:

```powershell
Get-SmbSession | Select ClientComputerName,ClientUserName,Dialect
$since = (Get-Date).AddMinutes(-10)
Get-WinEvent -FilterHashtable @{LogName='Security';Id=4624,4625,4776;StartTime=$since} -MaxEvents 100 |
    Select TimeCreated,Id,RecordId,MachineName
Get-WinEvent -LogName 'Microsoft-Windows-NTLM/Operational' -MaxEvents 30 -ErrorAction SilentlyContinue |
    Select TimeCreated,Id,RecordId,ProviderName
```

Use [11.06](authentication-evidence.md) to read XML. Check target authority is FS01, client workstation and logon type, selected package, and 4776 on local authority if generated. For domain-account validation locate the handling DC instead. Test share read separately; disconnect only your lab session and clean up only the created share/user after restoring baseline. If account or policy not approved, skip mutating setup and use existing normal evidence.

Do not capture real NTLM exchanges for this exercise. Windows event metadata and application state provide the teaching evidence without collecting challenge/response data.

## 7. Error interpretation and improvement plan

| Observation | Check next |
|---|---|
| 4776 success | Credential validated by authority; destination and application outcome separate |
| 4625 Status/SubStatus | Target package, account state, logon right, source data |
| 4624 NTLM package | Normal compatibility vs unexpected source/target; not proof of abuse |
| Source Workstation only | Not necessarily IP or destination; correlate independent endpoint/service evidence |
| Name/alias fails Kerberos | Owner SPN, service identity, DNS and app support |
| NTLM absent after migration | Check actual business action still succeeds, audit scope and all relevant hosts |

A staged migration:
1. Inventory expected clients, apps, identities, target names, NTLM Operational events and Security validation.
2. Fix supported Kerberos name/SPN setup and app configuration without disabling protections.
3. Pilot on a limited client/server group. Compare same action, destination package, ticket evidence and app result.
4. Define time-bounded compatibility exceptions with owner and remediation, if required.
5. Restrict progressively once compatibility and rollback are approved. Monitor failures and telemetry gaps. Roll back only according to the reviewed policy plan; baseline is the previously approved config, not enabling NTLMv1.

**Check yourself:** what does 4776 prove? Why is a challenge response not a password hash? Can Kerberos work but an application still choose NTLM? Why do SMB signing and channel binding address separate parts of the problem?

**References:** [MS-NLMP call flow](https://learn.microsoft.com/en-us/openspecs/windows_protocols/ms-nlmp/1fbf5c3b-04c1-4591-a4be-9dc232c4744b) · [Version negotiation](https://learn.microsoft.com/en-us/openspecs/windows_protocols/ms-nlmp/10691036-e7f7-46d6-8aad-cab283993bd8) · [NTLM domain restriction](https://learn.microsoft.com/en-us/windows/security/threat-protection/security-policy-settings/network-security-restrict-ntlm-ntlm-authentication-in-this-domain) · [Deprecated feature resources](https://learn.microsoft.com/en-us/windows/whats-new/deprecated-features-resources) · [4776](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/event-4776)

[← 11.02 Kerberos](kerberos-ticket-lifecycle.md) · [11.04 Service authentication →](service-authentication-delegation.md)
