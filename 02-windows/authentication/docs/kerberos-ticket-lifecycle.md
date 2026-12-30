# 11.02 — Kerberos: cryptographic identities, tickets, SPNs and investigation

[← 11.01 Local logon](local-logon-sessions.md) · [Chapter guide](../../11-authentication/README.md) · [11.03 NTLM and Negotiate →](ntlm-negotiate.md)

**Lab:** DC01/DC02, CL01 and FS01 from [10 AD DS](../../active-directory/docs/active-directory-complete.md), Priya standard domain user and authorized Reports share. Use console access and existing permissions. This lesson studies normal Kerberos exchanges and records, not ticket extraction, modification or forgery. Live validation pending.

## 1. Why use tickets instead of passwords for every service?

Kerberos is a network authentication protocol based on a trusted Key Distribution Center (KDC). In AD, a DC runs the KDC for its domain/realm. The client demonstrates access to suitable credential material to the Authentication Service (AS), obtains a ticket-granting ticket (TGT), then asks the Ticket Granting Service (TGS) for tickets to named services. The password isn't transmitted in the ticket exchanges. Services have their own account keys. Client and service can authenticate to each other using a ticket and session key.

| Term | Meaning |
|---|---|
| Principal | Named authentication identity (user, computer, service) |
| Realm | Kerberos administrative namespace, commonly AD DNS domain uppercased |
| KDC | Authority issuing tickets; includes AS and TGS |
| SPN | Service principal name associating a service name with its account |
| Long-term key | Account cryptographic key held/protected by authority and relevant party |
| Session key | Temporary shared cryptographic key for a particular security relationship |
| TGT | Ticket for TGS, protected using KRBTGT key |
| Service ticket | Ticket for particular service account, protected using its key |
| Authenticator | Fresh proof using a session key (includes time/client context) |
| PAC | Windows authorization data carried in tickets, with integrity protections |

A ticket is not a password, and a TGT is not a network share permission. Possession of a valid service authentication context is only one input to resource authorization.

## 2. AS, TGS and AP message flow

```mermaid
sequenceDiagram
    participant C as CL01 (Priya)
    participant A as DC KDC AS
    participant T as DC KDC TGS
    participant S as FS01 CIFS
    C->>A: AS-REQ: identity, requested realm, pre-auth proof
    A-->>C: AS-REP: encrypted TGT + protected client/TGS session data
    C->>T: TGS-REQ: TGT, authenticator, cifs/FS01
    T-->>C: TGS-REP: encrypted service ticket + protected client/service session data
    C->>S: AP-REQ: service ticket + fresh authenticator
    S-->>C: AP-REP if mutual authentication requested/used
    C->>S: SMB protected session and share operation
    S-->>C: Resource authorization result
```

### 2.1 AS exchange

AS-REQ identifies the client realm, principal, requested ticket options, supported encryption types and nonce. Normal password-based preauthentication proves possession of the account key through a protected timestamp or other supported mechanism; initial discovery can result in KDC_ERR_PREAUTH_REQUIRED and continuation. PKINIT uses public-key proof instead (see [11.05](credential-protection.md)). Account restrictions and KDC policy are also checked.

AS-REP includes an encrypted TGT the client cannot decrypt using its user key (protected for KRBTGT), plus client-readable, protected reply data including the client/TGS session key. The ticket contains identity/time/authorization information for the KDC, not plaintext password. DC Security 4768 and 4771 can record relevant outcomes, contingent on audit and event behavior.

### 2.2 TGS exchange

For a service not already cached, the client requests a ticket for its SPN. The TGT and authenticator prove a current context to the TGS. TGS-REP includes a service ticket encrypted for the service account, plus protected response information usable by the client. A service ticket request may be a referral to a different realm in cross-domain access. The service does not learn the user's password or need the user's TGT to accept ordinary AP authentication.

### 2.3 AP exchange

AP-REQ is carried inside the application protocol (SMB, HTTP Negotiate, LDAP SASL and others), not necessarily TCP/88. Target service decrypts its ticket with its own account key and validates proof, ticket time and applicable restrictions. AP-REP (if mutual authentication negotiated) proves the service can use the shared session key. Windows may validate PAC with the domain under applicable conditions. Service establishes its own local authentication/security context, then resource ACLs apply. A successful TGS request doesn't prove successful AP or share access.

### 2.4 Keys and encryption

Separate the ticket's encryption type from the session key encryption type and client's advertised types. The service ticket's encryption depends on service-account keys, policy, compatibility and negotiation; the encrypted part of the reply has a different recipient. AES-based Kerberos suites are preferred in modern deployments; RC4 and DES are legacy, availability dependent on version/policy. Do not assume all domain computers have the same supported types.

| Kerberos encryption type value (hex) | Meaning |
|---|---|
| 0x11 | AES128-CTS-HMAC-SHA1-96 |
| 0x12 | AES256-CTS-HMAC-SHA1-96 |
| 0x17 | RC4-HMAC (legacy) |
| 0x1 / 0x3 | Legacy DES variants |

The directory's msDS-SupportedEncryptionTypes is a **bitmask**, not one of the above protocol enum values. A null/zero setting does not alone prove a particular ticket encryption. Account password/key history, patch level and policy matter. Modern updated 4768/4769 versions expose additional negotiated/available key fields; preserve raw XML and treat absent fields as unknown. Never weaken encryption to generate a test event.

## 3. SPN and service account resolution

The SPN's common form is service-class/hostname[:port], with instance forms where documented. Examples cifs/FS01.lab.example, HTTP/app01.lab.example, MSSQLSvc/db01.lab.example:1433. The service account owns the SPN: local system on a member commonly uses that computer account; custom application/service account may need distinct approved registrations. HOST mappings can cover several service classes, so missing explicit CIFS record is not conclusive.

```mermaid
flowchart LR
    A["Requested service target name"] --> B["SPN service-class/host"]
    B --> C["KDC lookup in directory"]
    C --> D{"Unique correct service identity?"}
    D -->|Yes| E["Issue ticket protected for service account"]
    D -->|Missing / ambiguous| F["Principal resolution error or different negotiated path"]
    E --> G["Service validates ticket with its key"]
    G --> H["Actual access decision"]
```

DNS identifies a destination address, not an account key. Using an alias may require the correct SPN on the real service identity. IP literal typically does not select ordinary hostname-based Kerberos; special configuration exists, so do not assume IP always implies NTLM.

```powershell
Resolve-DnsName fs01.lab.example
setspn.exe -L LAB\FS01
setspn.exe -Q cifs/FS01.lab.example
setspn.exe -Q HOST/FS01.lab.example
Get-ADComputer -Identity FS01 -Properties servicePrincipalName,msDS-SupportedEncryptionTypes |
    Select Name,servicePrincipalName,msDS-SupportedEncryptionTypes
```

| setspn option | Effect |
|---|---|
| -L account | List account's registered SPNs |
| -Q SPN | Query owner(s) of a particular SPN |
| -X | Search duplicates; broad scan may be expensive |
| -F | Search forest scope with applicable queries |
| -S SPN account | Add after duplicate check (authorized service-owner change) |
| -D SPN account | Remove exact registration (can break service) |
| -R account | Reset default computer SPNs; not a diagnostic step |

Use read-only options first. Service migration requires an approved registration plan, actual service identity, duplicate check, and rollback. Do not add the same SPN to another account to see what happens.

## 4. Ticket cache, flags and lifetimes

Ticket cache is maintained per logon session. A process under another SID/LUID or a service account may have different tickets on the same host. A new TGS request is not required every time the same service is accessed, and ticket use can persist in an existing application session.

```powershell
klist.exe
klist.exe tickets
klist.exe tgt
klist.exe sessions
klist.exe query_bind
```

Run as Priya, ordinary shell; some klist commands require additional rights/visibility. Inspect only your approved lab session.

| Field in klist | Interpretation |
|---|---|
| Client | Ticket principal |
| Server | Ticket target SPN/realm |
| KerbTicket Encryption Type | Encryption type of ticket |
| Session Key Type | Cipher type for session key |
| Ticket Flags | Properties (forwardable, renewable, initial, pre-auth etc.) |
| Start / End Time | Validity interval |
| Renew Time | Maximum renew-until limit if renewable |
| Kdc Called | Issuing KDC where available |
| LogonId displayed | LUID of inspected cache |

| Command | Effect |
|---|---|
| klist tickets / tgt | Inspect current tickets/TGT |
| klist sessions | Enumerate visible logon sessions, rights may restrict |
| klist get SPN | Legitimate ticket request in current context; may use cache |
| klist kcd_cache | Inspect supported constrained-delegation cache information |
| klist -li / -lh ... | Select LUID low/high parts, approved access only |
| klist purge | Clears selected ticket cache; **disruptive**, not default diagnosis |
| klist query_bind | Display cached preferred DC bindings |
| add_bind / purge_bind | Change binding cache; do not alter for this lab |

Forwardable permits specified forwarding scenarios; renewable permits authorized renewal before renewable limit; initial indicates initial authentication ticket; pre-auth indicates preauthentication; ok-as-delegate may relate to delegation suitability. Flags do not alone prove delegation occurred. AD Kerberos policy typically controls user/service lifetime, renewal and clock tolerance through domain policy; common defaults (e.g. 10-hour user ticket, 7-day renewal and 5-minute clock tolerance) are not guaranteed in every domain. Read actual policy using GPMC and effective endpoint evidence. A password reset or group change does not immediately invalidate every session or cached authorization context.

## 5. Lab — follow one ordinary SMB request

On CL01 sign in as the permitted existing Priya test account. Save work first; if a fresh session is required, sign out/in rather than purging all caches. From her ordinary shell:

```powershell
$start = Get-Date
whoami.exe /user
klist.exe tgt
klist.exe tickets
Resolve-DnsName fs01.lab.example
Test-NetConnection fs01.lab.example -Port 445
Get-Content '\\FS01.lab.example\Reports\sample.txt'
klist.exe tickets
Get-SmbConnection | Select ServerName,ShareName,UserName,Dialect
```

Record client local UTC time, service SPN and start time. If read succeeds and a CIFS ticket appears, compare the pre/post snapshots. If no new ticket, cache may already exist. If another package authenticated, investigate without changing policy. Optionally request your actual approved service via `klist get cifs/FS01.lab.example`; this tests ticket acquisition separately from a resource operation. Do not export ticket bytes.

On issuing DC, use [11.06](authentication-evidence.md) to find 4768/4769 and on FS01 4624 (type 3 where applicable), 5140/5145 or scoped file audit. Logon IDs are host-local; don't join DC LUID to FS01 LUID. Repeat read while connection exists; compare absence/presence of new events. Use a separate authorized denied resource operation (a read-only test share write attempt in [SMB lab](../../storage/docs/smb-file-services.md)) to separate authentication from authorization.

## 6. Diagnose error codes at the correct layer

| Kerberos protocol error | Meaning / next check |
|---|---|
| 0x6 KDC_ERR_C_PRINCIPAL_UNKNOWN | Client principal unknown, correct realm/name and authority |
| 0x7 KDC_ERR_S_PRINCIPAL_UNKNOWN | Service principal not found; check service class/SPN owner |
| 0x8 KDC_ERR_PRINCIPAL_NOT_UNIQUE | Multiple principal match; verify directory ownership |
| 0xE KDC_ERR_ETYPE_NOSUPP | No supported encryption type, inspect policy/keys/versions |
| 0x12 KDC_ERR_CLIENT_REVOKED | Account revoked/disabled/locked as applicable |
| 0x17 KDC_ERR_KEY_EXPIRED | Client key/password expired |
| 0x18 KDC_ERR_PREAUTH_FAILED | Invalid preauthentication; check supplied credential/account |
| 0x19 KDC_ERR_PREAUTH_REQUIRED | Normal preauth negotiation may produce this |
| 0x20 KRB_AP_ERR_TKT_EXPIRED | Ticket expired |
| 0x25 KRB_AP_ERR_SKEW | Time outside tolerance |
| 0x29 KRB_AP_ERR_MODIFIED | Service cannot validate/decrypt as expected; potential SPN/key/config mismatch |

Event field namespaces differ: KDC result/failure codes are not NTSTATUS 0xC000... codes in 4625. AP errors may be in target/client operational logs, not 4769. Diagnostic steps (no resync or reset):

```powershell
nltest.exe /dsgetdc:lab.example
w32tm.exe /query /status
w32tm.exe /query /source
Resolve-DnsName '_kerberos._tcp.lab.example' -Type SRV
Test-NetConnection DC01.lab.example -Port 88
Get-ADDomainController -Filter * | Select HostName,Site,IsGlobalCatalog
```

TCP port 88 test doesn't prove UDP, successful KDC operation or AP authentication. See [replication and locator](../../active-directory/docs/replication-topology.md), [routing](../../networking/docs/interfaces-routing.md). Kerberos FAST/armoring protects relevant pre-auth exchanges with compatible clients/DC configuration. Enabling it requires version/policy/application validation.

## 7. Security implications, not abuse instructions

Weak service account passwords can expose Kerberos service ticket encryption to offline guessing (Kerberoasting). Pre-auth-disabled accounts may expose AS reply material to offline guessing (AS-REP roasting). Stolen valid tickets can be misused; compromised domain or service keys can undermine ticket trust. These risks do not imply every unusual 4769 is malicious. Prefer managed service accounts/long strong secrets, supported AES, pre-authentication, limited privileges, DC/key protection and service-level validation. [11.06](authentication-evidence.md) explains field interpretation and defensive correlations without acquiring or misusing tickets.

**Check yourself:** which party decrypts TGT? Why may 4769 be logged while the file does not open? What differs between ticket encryption type and account bitmask? Why can access continue without contacting the KDC on every file read?

**References:** [Kerberos overview](https://learn.microsoft.com/en-us/windows-server/security/kerberos/kerberos-authentication-overview) · [Kerberos RFC 4120](https://www.rfc-editor.org/rfc/rfc4120) · [MS-KILE](https://learn.microsoft.com/en-us/openspecs/windows_protocols/ms-kile/) · [klist](https://learn.microsoft.com/en-us/windows-server/administration/windows-commands/klist) · [setspn](https://learn.microsoft.com/en-us/windows-server/administration/windows-commands/setspn) · [4768](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/event-4768) · [4769](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/event-4769)

[← 11.01 Local logon](local-logon-sessions.md) · [11.03 NTLM and Negotiate →](ntlm-negotiate.md)
