# 13.01 — Federation, SSO, claims, tokens and trust boundaries

[← 13.00 AD FS foundation](ad-fs-complete.md) · [Chapter guide](../../13-ad-fs/README.md) · [13.02 Farm architecture and deployment →](farm-architecture-deployment.md)

**Scope:** Windows Server 2022/2025, isolated on-premises federation. AD FS is for supported application federation requirements, not a mandatory part of AD DS. Microsoft recommends migration away from AD FS for many modern deployments; this handbook studies existing on-premises installations. Live Windows validation pending.

## 1. Follow a real authentication problem

Priya signs into CL01 using an AD account and opens a Finance web application. The application needs to know who she is, which identity authority authenticated her, and whether she is allowed to read Finance records. It should not maintain her domain password. The app could authenticate using Windows Integrated Authentication (WIA), directly query an approved directory, or delegate authentication to an identity provider. These are different designs, not different names for the same protocol.

| Task | Windows component / protocol | Evidence |
|---|---|---|
| Domain sign-in | Winlogon, LSASS, Kerberos or applicable local/cached path | Windows logon session |
| Get a service ticket for SMB | KDC, Kerberos service ticket | KDC 4769 when new ticket issued, FS01 session |
| Query directory attributes | LDAP / AD Web Services | Actual query result |
| Authenticate browser to AD FS | WIA, forms, certificate or configured provider | AD FS authentication result |
| Issue assertion/token for app | AD FS security token service | Token issuance decision |
| Accept application login | App validates token and maps subject | Application session |
| Authorize an operation | App policy/ACL | App resource operation |

Review [11 Windows authentication](../../authentication/docs/authentication-complete.md) for local and network logon, and [12 certificate trust](../../certificates/docs/crypto-trust-stores.md) for signing and TLS.

```mermaid
flowchart TD
  A["Priya opens Finance app"] --> B{"App session already present?"}
  B -->|Yes| H["App evaluates resource permission"]
  B -->|No| C["Redirect to AD FS"]
  C --> D{"AD FS SSO session usable?"}
  D -->|No| E["Primary authentication and required extra factors"]
  D -->|Yes| F["Evaluate access policy and claims"]
  E --> F
  F --> G["Issue protected token to intended recipient"]
  G --> V["App validates token and creates its own session"]
  V --> H
  H --> J["Allow or deny"]
```

Federation means trusting another administrative or identity boundary to assert information under an agreed policy. That trust can exist within one organization as in this lab, or between independent organizations. A federation trust is not an AD domain trust: the former establishes trust in issuer, token, metadata, protocol and policy; AD trust permits domain authentication relationships.

## 2. Name the actors before reading a packet

| Term | Meaning |
|---|---|
| Identity provider (IdP) | Authenticates end user or accepts a trusted identity assertion |
| Claims provider (CP) | Supplies claims to the federation service; can be local AD or external IdP |
| Security token service (STS) | Creates tokens for other parties |
| Relying party (RP) | Consumes trusted token and maps to application identity |
| Service provider (SP) | SAML term for receiving service |
| Authorization server | OAuth role issuing access tokens |
| Client | OAuth/OIDC application requesting authority |
| Resource server / API | Consumes access token and enforces permissions |
| Resource owner | Entity authorizing access in OAuth context |
| User agent | Browser or application interface transporting requests |
| WAP | Web Application Proxy, federation/application edge, not the identity issuer |

AD FS can act as an IdP/STS to an app, or as a federation broker accepting a token from another approved claims provider and issuing a different token for another RP. Each leg has its own audience, issuer and signature policy. Never treat claims from every upstream provider as equally authoritative.

```mermaid
flowchart LR
  U["User browser"] --> RP["Finance RP"]
  RP --> F["AD FS STS"]
  AD["Local AD DS"] --> F
  CP["Optional partner IdP"] -->|Accepted claims under CP trust| F
  F -->|New token for Finance only| RP
  RP --> R["Application account and policy"]
```

## 3. Claims are data; a claim rule is policy

A claim has a type (often a URI), a value, and may have value type, issuer, original issuer and properties. Example conceptual values for a synthetic test user:

| Type | Example | Interpretation |
|---|---|---|
| nameidentifier | lab-subject-123 | agreed application user identity |
| upn | priya@lab.example | directory login name, not necessarily permanent |
| emailaddress | priya@lab.example | contact/login attribute; potentially mutable |
| role | FinanceReader | only meaningful under agreed issuer and policy |
| groupsid | directory group SID | directory group assertion, not app's final ACL |
| authenticationmethod | method identifier | authenticated method claim; not a separate password |
| authn context / amr | protocol-specific method evidence | must match app policy, not guessed from display name |

An issuer can assert a value only under trusted issuance policy. A user-editable property such as a display name should not authorize administration. Use stable subject identifiers according to application contract, minimize released attributes, document how renamed or recreated accounts are handled. Claim rules transform inputs to outputs, not a directory ACL bypass. See [13.05 claims rules](claims-authentication-policy.md).

## 4. Tokens, encoding and cryptographic proof

SAML assertions are XML. OIDC ID tokens are JWTs. OAuth access tokens may be JWTs or opaque handles; clients should treat them as opaque unless acting as the intended validating resource server. A signed JWT normally has three Base64url-separated sections: header, payload and signature. A compact encrypted JWE has five sections. Base64url encoding does not encrypt. A JWT signature demonstrates integrity against a trusted key after verification; it does not protect payload secrecy. TLS protects transport separately.

```mermaid
flowchart TD
  P["Claims plus issuer, audience and validity"] --> S["AD FS signing key"]
  S --> T["Signed assertion or token"]
  T --> V["Recipient validates using configured public key"]
  K["Verified metadata or JWKS"] --> V
  V --> C["Check intended recipient, time, request binding and policy"]
  C --> A["Create local session or authorize specific API"]
```

| Check | Why |
|---|---|
| Issuer | expected federation identity, exact configured value |
| Audience | token intended for this app/resource, not another |
| Signature/key | verify allowed algorithms against trusted public signing keys, not arbitrary header-supplied keys |
| Validity/time | verify token lifetime, time synchronization and bounded skew |
| Destination/request binding | verify relevant response endpoint, state/nonce/InResponseTo as applicable |
| Replay protection | enforce transaction/session constraints, applicable token or assertion replay protection |
| Subject and claims | application maps subject and permissions only after validation |
| Confidentiality | TLS plus token encryption when mandated; signing alone is not encryption |

Never write a custom XML signature verifier or accept JWTs based on having three sections. Maintained protocol libraries implement canonicalization, signature processing, metadata keys and validation with appropriate options.

## 5. Local synthetic encoding demonstration

No AD FS installation required. This is deliberately **not a token** (no signature, not eligible for authentication). It explains why a readable encoded payload does not imply trust.

```powershell
$payload = '{"sub":"lab-subject-123","role":"FinanceReader","iss":"lab-illustration"}'
$bytes = [Text.Encoding]::UTF8.GetBytes($payload)
$encoding = [Convert]::ToBase64String($bytes).TrimEnd('=').Replace('+','-').Replace('/','_')
$encoding
$base64 = $encoding.Replace('-','+').Replace('_','/')
$base64 += '=' * ((4 - ($base64.Length % 4)) % 4)
[Text.Encoding]::UTF8.GetString([Convert]::FromBase64String($base64))
```

Do not decode or store real user tokens in the example. Real tokens are sensitive, often immediately usable by their holder.

## 6. Which protocol fits which application?

| Protocol | Flow and typical use | Consumer |
|---|---|---|
| SAML 2.0 Protocol | Browser redirect/POST, XML assertion | SP |
| WS-Federation | Browser passive federation with realm/reply parameters | RP |
| WS-Trust | Active SOAP token negotiation, e.g. supported legacy clients | configured service |
| OAuth 2.0 | Authorization code/token exchange or other supported grant | API consumes access token |
| OIDC | Identity layer over OAuth, ID token and discovery | client consumes ID token |
| Kerberos | Ticket exchange with KDC and server | Windows service; can authenticate user to AD FS via WIA |
| TLS | secure connection and server certificate validation | TLS peer, not app authorization |

Do not conflate SAML assertion and SAML protocol: a WS-Federation/WS-Trust exchange can carry SAML token syntax without using SAML-P. OAuth is not automatically a login protocol; OIDC adds defined authentication semantics. JWT is a format, not a grant or a login protocol.

## 7. SSO and logout involve independent clocks

| State / cookie | Owner | Meaning |
|---|---|---|
| Windows session and Kerberos tickets | OS/KDC | authentication to Windows services |
| AD FS SSO cookie | federation service | can reuse prior authentication subject to policy |
| RP session cookie | application | local login after successful token checks |
| Access token | authorization server/resource | limited time and audience |
| Refresh token | client + authorization server | may request further tokens under policy |
| Browser session/cookie attributes | browser + server | persistence/transport constraints |

A successful second browser request may not cause new AD FS issuance if RP local cookie is used. A second RP can trigger a new token request with existing AD FS SSO, but not fresh credential validation. Changing a password, removing a group or signing out at one RP does not necessarily invalidate previously issued tokens or all other application sessions immediately. Logout protocols and revocation/session policies must be tested for each supported application.

## 8. Plan evidence before configuring

On a disposable CL01 after farm exists, use browser developer tools Network to observe **only** hosts, status codes, redirect paths and timing. Keep token bodies, query codes, cookies, credentials and authorization headers out of shared screenshots/HAR exports. Close tools after test. Record test user, exact RP, UTC time, fresh/existing session, internal/external path. Compare AD FS 1202/1203 (fresh validation), 1200/1201 (token result), and app authorization. Absence of 1202 after reusing SSO is not a missing event by itself.

**Checkpoint:** explain why a valid certificate alone doesn't establish user identity, why a correct token may still receive HTTP 403, and why a successful local Windows logon does not mean a federation request was processed.

## References

- [AD FS overview](https://learn.microsoft.com/en-us/windows-server/identity/active-directory-federation-services)
- [AD FS OIDC/OAuth concepts](https://learn.microsoft.com/en-us/windows-server/identity/ad-fs/development/ad-fs-openid-connect-oauth-concepts)
- [SAML 2.0 technical overview](https://docs.oasis-open.org/security/saml/Post2.0/sstc-saml-tech-overview-2.0.html)
- [OpenID Connect Core](https://openid.net/specs/openid-connect-core-1_0.html)
- [OAuth 2.0 security best current practice](https://www.rfc-editor.org/rfc/rfc9700)

[13.02 Farm architecture and deployment →](farm-architecture-deployment.md)
