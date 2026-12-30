# Active Directory Federation Services — From Scratch to Federation Operations

**Chapter 13 — Active Directory Federation Services**

[← 12 Active Directory Certificate Services](../../certificates/docs/certificates-complete.md) · [Course map](../../overview/docs/overview-complete.md#reading-order) · [14 Remote management →](../../remote-management/docs/remote-management.md)

**On-premises identity book 3 of 3** · Windows Server 2022/2025 · 30 December 2026

**Prerequisites:** [AD DS](../../active-directory/docs/active-directory-complete.md) and [AD CS](../../certificates/docs/certificates-complete.md).

**Status:** proposed isolated lab and engineering guide; no live federation farm or application was deployed or tested.

AD FS is important for understanding and operating existing on-premises federation. This course uses it for application federation only; do not install it unless a supported application and operational requirement justify it.

## Read in order

| Lesson | Learning goal |
|---|---|
| [13.01 Federation fundamentals](federation-fundamentals.md) | AD DS vs AD FS, IdP, STS, authentication, authorization, sessions, trust and tokens. |
| [13.02 Farm architecture and deployment](farm-architecture-deployment.md) | HTTP.sys, WID/SQL, gMSA, KDS, SPN, DNS, TLS and first farm. |
| [13.03 SAML and WS-Federation trusts](saml-wsfed-trusts.md) | Bindings, metadata, identifiers, ACS, trust setup, claims providers and token validation. |
| [13.04 OAuth/OIDC and application groups](oauth-oidc-appgroups.md) | Authorization code/PKCE, discovery/JWKS, client/API setup, grants and callback validation. |
| [13.05 Claims and authentication policy](claims-authentication-policy.md) | Acceptance/issuance rules, LDAP claims, access control, roles, MFA, WIA and sessions. |
| [13.06 WAP and farm availability](wap-scale-network.md) | Split DNS, ports, proxy trust and app publication, secondary nodes and load balancing. |
| [13.07 Federation auditing and security](federation-audit-security.md) | Audit rights, policy, 1200–1207, request evidence, SIEM correlation and defense. |
| [13.08 Operations and recovery](federation-operations-recovery.md) | TLS/signing rollover, cmdlet inventory, health script, backup, restore and capstone. |

Read this foundation first, then use each companion lesson for implementation. Before any sign-in experiment, configure [13.07 auditing](federation-audit-security.md); before selecting a certificate see [12.03 enrollment](../../certificates/docs/templates-enrollment.md). Use the [numbered chapter guide](../../13-ad-fs/README.md) as the navigation entry point.

## 1. Why federation exists

Continue with [13.01](federation-fundamentals.md) for the identity, trust, redirect and session boundaries.

A web application needs to authenticate employees. Creating a second password database in every application duplicates identity, password reset and access administration. Federation lets the application trust an identity provider's cryptographically protected assertion about the user instead.

**Example:** Priya is an AD domain user. She visits the Finance web app. Instead of asking Finance to validate her AD password directly, the application redirects the browser to the federation service. AD FS authenticates Priya against configured authentication providers, applies policy, and returns a signed token to the application. The application validates that token and decides access.

| Term | Meaning |
|---|---|
| Identity provider (IdP) | Authenticates users and supplies identity claims |
| Security token service (STS) | Service that issues security tokens |
| Service provider (SP) | Common SAML term for the application receiving an assertion |
| Relying party (RP) | Application or service trusting the token issuer |
| Claim | Statement about an identity, e.g. subject or department |
| Federation trust | Configuration describing issuer, recipients, keys, identifiers, endpoints and policy |
| Single sign-on (SSO) | Reusing an established authenticated session for supported applications |
| Metadata | Machine-readable descriptions of federation identity, endpoints and public keys |
| Assertion/token | Structured representation of identity/authentication/authorization information, protected as required |

Federation does not share the user's password with the target app. SSO does not automatically grant the app permissions. A configured trust alone does not establish that the relying application accepts every token or authorizes every authenticated user.

## 2. AD DS vs AD FS vs AD CS

| Technology | Main job | Protocols/output |
|---|---|---|
| AD DS | Directory, domain logon and authentication | LDAP, Kerberos, NTLM, domain accounts |
| AD FS | Federation server using configured identity and authentication providers | SAML, WS-Federation, OAuth/OIDC and applicable WS-Trust endpoints |
| AD CS | Certificates and PKI | Certificate issuance, enrollment/revocation |

AD FS is not a DC. It runs on separate supported Windows servers. AD DS may authenticate the identity or supply attributes; AD FS transforms that information into a token suitable for the application.

## 3. Protocols and token anatomy

For the actual SAML/WS-Fed registration and token fields see [13.03](saml-wsfed-trusts.md); for OAuth grants and the client/API distinction see [13.04](oauth-oidc-appgroups.md).

### 3.1 SAML 2.0

Security Assertion Markup Language is XML-based federation. Common browser SSO involves a SAML authentication request and signed response/assertion.

**SAML browser sign-in and application authorization.**

```mermaid
sequenceDiagram
    participant U as User browser
    participant S as Service provider
    participant I as AD FS identity provider
    participant D as AD DS
    U->>S: Request protected resource
    S-->>U: Redirect with AuthnRequest
    U->>I: Present request
    I->>D: Authenticate user if necessary
    D-->>I: Identity and attributes
    I->>I: Evaluate access policy and construct claims
        I-->>U: Signed SAML response
    U->>S: POST to assertion consumer endpoint
    S->>S: Validate signature, issuer, destination, audience, time and request correlation
    S-->>U: App session or denial
```

Important fields: Issuer, Subject/NameID, AudienceRestriction, Conditions, NotBefore/NotOnOrAfter, InResponseTo (when applicable), Destination, attributes and signature. ACS URL is the application's endpoint for receiving the SAML response. Entity ID identifies the party, and is not necessarily a browsable URL.

Validate signatures over the correct assertion/response according to the agreed profile, and reject unexpected issuer, audience, response destination, expired/replayed response or invalid request correlation. Use established libraries rather than handwritten XML signature validation.

### 3.2 WS-Federation and WS-Trust

WS-Federation supports federated browser sign-in, with parameters such as realm (application identifier), reply endpoint and sign-in request. WS-Trust uses SOAP-based exchanges for supported clients and services. These protocols are distinct from SAML-P even when they carry an assertion of a similar format. Enable only needed endpoints; evaluate legacy application dependencies before removal.

### 3.3 OAuth 2.0 and OpenID Connect

OAuth is primarily authorization for API access; OpenID Connect (OIDC) adds authentication semantics and ID tokens.

| Item | Purpose |
|---|---|
| Authorization code | Short-lived code exchanged at token endpoint |
| Access token | Presented to API/resource, audience-specific |
| ID token | Intended for the client application to identify authentication result |
| Refresh token | Used when supported to obtain new tokens; highly sensitive |
| Client ID | Identifies registered application |
| Redirect URI | Approved callback address |
| Scope | Requested access scope or OIDC identity information |
| PKCE | Proof Key for Code Exchange: binds code exchange to initial client request |
| state / nonce | Correlation and replay/request protection in applicable flows |

**OAuth/OIDC authorization code flow with PKCE where applicable.**

```mermaid
sequenceDiagram
    participant C as Client and browser
    participant F as AD FS authorization service
    participant A as Resource API
    C->>F: Authorization request with client ID, redirect URI, scope, state and PKCE challenge
    F->>F: Authenticate and authorize request
    F-->>C: Redirect with authorization code
    C->>F: Token request with code, PKCE verifier and client auth if required
    F-->>C: Tokens as configured
    C->>A: Access token
    A->>A: Validate issuer, signature, audience, expiry and authorization
    A-->>C: API response or denial
```

AD FS supports PKCE for authorization code flow from Windows Server 2019; use a maintained compatible client library and documented AD FS endpoints. Public clients must not hold secrets intended for confidential applications. An ID token is not an API access token. A JWT is a representation, typically encoded header/payload and signature; decoding is not signature verification. Never paste actual tokens into public decoder sites or logs.

## 4. Federation infrastructure and component communication

The service, HTTP.sys, WID, SQL and directory dependencies are expanded in [13.02](farm-architecture-deployment.md).

**On-premises federation service paths.**

```mermaid
flowchart TD
    E["External browser"] --> W["Public DNS or load balancer"]
    W --> P["Web Application Proxy in perimeter"]
    I["Internal browser"] --> B["Internal DNS or load balancer"]
    P --> A["AD FS farm"]
    B --> A
    A --> D["AD DS authentication and attributes"]
    A --> C["Farm configuration database"]
    A --> K["TLS and signing keys, authentication providers"]
    A --> U["Browser transports token to relying application"]
```

| Component | Responsibility |
|---|---|
| Federation service name | Stable client-facing HTTPS name e.g. fs.lab.example |
| Federation nodes | Run AD FS service and process authentication/token requests |
| WID | Windows Internal Database configuration store; WID farm uses primary/secondary configuration replication |
| SQL configuration store | Alternative supported design for selected scale/features |
| Service account/gMSA | Runs federation service and requires narrowly scoped rights |
| DKM | Distributed Key Manager; protected AD containers help secure automatically managed signing/decryption secrets |
| Web Application Proxy (WAP) | Perimeter reverse proxy for supported federation and application publishing |
| Load balancer | Routes healthy traffic among deployed nodes; does not issue tokens |
| AD DS | Identity and authentication infrastructure |
| PKI | TLS and any configured additional certificate trust |

WID configuration replication is not AD DS replication. The CA's database is not the AD FS configuration database. WAP is not another federation token issuer: it forwards appropriate requests to the internal federation farm.

### 4.1 Certificates

| Certificate | Function |
|---|---|
| TLS/SSL | Secures HTTPS endpoint and service name; private key required |
| Service communications | Used for appropriate service identity/communication configuration |
| Token-signing | Signs issued tokens; relying parties trust the public certificate/key |
| Token-decrypting | Decrypts tokens encrypted to AD FS where applicable |
| RP encryption certificate | Encrypts tokens for a relying party when configured; AD FS needs RP's public key |

TLS certificate renewal does not automatically update all relying parties' token-signing trust. Signing certificate rollover does not change TLS SAN. Protect private keys, review metadata refresh and allow supported rollover overlap.

## 5. Build a single-node federation farm

Use the detailed [13.02 installation procedure](farm-architecture-deployment.md) for prerequisite validation and troubleshooting. Choose one installation method, not both. The following gives the lab map and setup overview.

### 5.1 Lab plan

| Machine | Role/address |
|---|---|
| DC01/DC02 | 10.10.10.10/.11, AD infrastructure |
| CA01 | 10.10.10.30, isolated lab CA from Book 2 |
| ADFS01 | 10.10.10.40, domain-joined Windows Server |
| ADFS02 | 10.10.10.41, optional second node |
| WAP01 | Optional isolated perimeter host |
| APP01 | 10.10.10.60, separate compatible test application |
| CL01 | 10.10.10.21 (initial static; or DHCP), browser test client |

Federation service name fs.lab.example, separate from ADFS01's computer name. Internal DNS A record points fs to ADFS01 in single-node lab, or load balancer VIP in farm. Use a valid TLS certificate with SAN fs.lab.example, appropriate server-authentication purpose, private key in Local Computer Personal store, trusted chain. Check the current certificate requirements for any additional names/features. Book 2 provides enrollment stages. Do not select a certificate by a guessed thumbprint; confirm identity, expiration, purpose and key association.

Common flows: browser/WAP to federation HTTPS on TCP 443; federation nodes to required AD DS/DNS/time/RPC services and SQL where chosen; partner metadata/CRL endpoints as designed. Some certificate-authentication configurations require additional endpoints/ports; consult actual feature requirements. Do not expose DCs, SQL or internal AD FS nodes directly to internet clients.

### 5.2 Prepare service identity

Prefer a supported gMSA. Create KDS root key only when needed under approved forest setup, and allow documented replication convergence (up to 10 hours). Book 1 explains this. Use a dedicated allowed-host group and register only the appropriate SPN(s) using the supported AD FS deployment process. Inspect existing service principal ownership beforehand.

```powershell
# On authorized AD management host; existing lab forest
$base = (Get-ADDomain).DistinguishedName
New-ADGroup -Name 'GG-ADFS-Hosts' -GroupScope Global -GroupCategory Security `
 -Path "OU=Groups,OU=Lab,$base"
Add-ADGroupMember 'GG-ADFS-Hosts' -Members (Get-ADComputer ADFS01)
New-ADServiceAccount -Name 'svcAdfs' -DNSHostName 'fs.lab.example' `
 -PrincipalsAllowedToRetrieveManagedPassword 'GG-ADFS-Hosts'
setspn -Q HOST/fs.lab.example
```

Verify that no unrelated service owns the federation SPN; use documented setup to configure correct SPN, not duplicate it. On ADFS01, confirm group membership refresh and gMSA eligibility with supported AD management tools where necessary. A gMSA does not need a manually specified password.

### 5.3 GUI install

Server Manager → Add Roles and Features → Active Directory Federation Services → Install. Post-deployment Configuration Wizard → Create first federation server in a federation server farm → authorized administrative credentials → select valid SSL certificate → federation service name and display name → supported gMSA → create WID database for this lab → review prerequisites → Configure.

First farm creation may require privileged domain preparation. Delegated installation is available through documented AD preparation workflows. Don't run daily farm administration with Enterprise Admin credentials.

### 5.4 PowerShell alternative

```powershell
Install-WindowsFeature ADFS-Federation -IncludeManagementTools
Get-ChildItem Cert:\LocalMachine\My |
 Select-Object Subject,Thumbprint,NotAfter,HasPrivateKey
$thumb = Read-Host 'Verified federation TLS certificate thumbprint'

Install-AdfsFarm -CertificateThumbprint $thumb `
 -FederationServiceName 'fs.lab.example' `
 -FederationServiceDisplayName 'LAB Lab Federation' `
 -GroupServiceAccountIdentifier 'LAB\svcAdfs$'
```

Review prerequisites and installer output. Do not use OverwriteConfiguration to bypass failures on an existing farm. Verify role-specific account/SPN and certificate permission configuration. Do not modify real relying party trusts while learning.

### 5.5 Verify endpoint and configuration

```powershell
Get-Service adfssrv
Get-AdfsProperties | Select-Object HostName,Identifier,AuditLevel,AutoCertificateRollover
Get-AdfsCertificate
Get-AdfsSslCertificate
Get-AdfsEndpoint | Select-Object Protocol,AddressPath,Enabled,Proxy
Get-AdfsSyncProperties
Resolve-DnsName fs.lab.example
Test-NetConnection fs.lab.example -Port 443
```

From CL01, open the federation metadata URL:
https://fs.lab.example/FederationMetadata/2007-06/FederationMetadata.xml

Verify HTTPS trust, correct issuer/entity ID, supported endpoints and expected public signing key information. Do not accept certificate warnings. A successful metadata response proves endpoint availability, not end-user auth or application acceptance.

For a real SSO test use a configured RP/application; the IdP-initiated test page may be disabled depending on configuration/version. Do not enable public unsolicited login features as a generic workaround.

## 6. Configure a SAML relying party

Follow [13.03](saml-wsfed-trusts.md) for a reviewed metadata import, disabled trust setup, exact endpoints and tests.

Use a maintained SAML-compatible test web application that can import IdP metadata and validate tokens. This guide does not assume a particular proprietary application; its administrator must provide the real app's SP metadata or entity ID and ACS URL. Example placeholders are https://app01.lab.example/saml/metadata and https://app01.lab.example/saml/acs — substitute endpoints actually published by the installed app.

### 6.1 Exchange metadata

1. App owner generates/configures SP metadata: correct entity ID, ACS, protocol/binding and optional public signing/encryption cert.
2. On ADFS01 open AD FS Management → Relying Party Trusts → Add Relying Party Trust → Claims aware → Start → import approved metadata from HTTPS URL/file, or enter verified details manually.
3. Give descriptive name Lab-Finance-App. Choose access control policy restricting to dedicated approved lab users/group rather than granting blanket access. Complete wizard.
4. App imports AD FS federation metadata, validates issuer and signing certificate, configures exact endpoints and expected claim mapping. Use supported library and HTTPS.
5. Check identifiers, endpoints, token signing algorithm and access policy on both sides. No guessed ACS URLs.

```powershell
Get-AdfsRelyingPartyTrust -Name 'Lab-Finance-App' |
 Select-Object Name,Identifier,Enabled,AccessControlPolicyName
```

### 6.2 Claims issuance policy

Claims provider rules govern accepted claims, issuance transform rules determine claims sent to RP, and access control policies/authorization rules govern who may receive tokens. The app separately enforces resource permissions.

In AD FS Management → Lab-Finance-App → Edit Claim Issuance Policy → Add Rule → Send LDAP Attributes as Claims → select Active Directory → map User-Principal-Name to agreed UPN claim. If SP requires a NameID, add an approved transformation from a stable agreed subject claim using required NameID format. Add only attributes the app requires. Using an email address as permanent identifier may be unsafe when addresses change; agree on durable identifiers.

Example claim fields in a sanitized conceptual output:

| Claim | Value (example only) |
|---|---|
| Issuer | Federation service identifier |
| Audience | Exact Finance application entity ID |
| NameID | Agreed stable subject |
| UPN | priya@lab.example |
| Department | Finance (only if needed) |
| Authentication context | Method evidence when defined and validated |

Inspect configuration:

```powershell
(Get-AdfsRelyingPartyTrust -Name 'Lab-Finance-App').IssuanceTransformRules
```

Claim values are not proof of authorization unless validated from trusted issuer and applied according to policy. Avoid issuing all directory groups or sensitive directory attributes. Never authorize an account using unverified user-controlled claim values.

### 6.3 Complete the test

From CL01 navigate to the test app, allow redirect to fs, sign in as approved test Priya, observe successful application session and actual authorized action. Test unauthorized lab account; application or federation should deny according to intended policy. Test one benign failed sign-in without locking account. Compare logs from app, AD FS and authenticating DC. Confirm logout/session behavior; app session and federation SSO session may have different lifetimes.

A 1200 token success on AD FS does not prove app accepted or used the token.

## 7. Configure an OIDC/OAuth application group

Follow [13.04](oauth-oidc-appgroups.md) to distinguish the client, API, tokens, PKCE and application integration.

Use an actual lab app plus maintained OIDC client library supporting AD FS. Do not reuse the SAML ACS as OAuth redirect URI.

1. AD FS Management → Application Groups → Add Application Group → select template matching app (native/server app, web API, appropriate combination).
2. Register client ID and exact HTTPS redirect URI delivered by app. Choose public/confidential client according to architecture. For confidential clients store credentials securely and rotate; never put them into frontend JavaScript.
3. If protecting a separate API, register its identifier and configure permitted client/scopes/claims and access control. Use least privilege.
4. On app configure authority/discovery, client ID, exact redirect, requested scopes, PKCE and supported client authentication. Use metadata and JWKS endpoint from validated discovery information.
5. Run authorization-code flow and confirm signed-in user and API authorization separately.

Discovery endpoint commonly:
https://fs.lab.example/adfs/.well-known/openid-configuration

Inspect from a trusted management host:

```powershell
Invoke-RestMethod 'https://fs.lab.example/adfs/.well-known/openid-configuration' |
 Select-Object issuer,authorization_endpoint,token_endpoint,jwks_uri
Get-AdfsApplicationGroup
```

Validate issuer, audiences and signing keys against discovery; never log ID/access/refresh tokens or client secrets. Use exact registered redirect URI. In API, enforce claims/scopes intended for that API, not an arbitrary token received from a client.

## 8. Authentication policies, MFA and session control

[13.05](claims-authentication-policy.md) explains actual claims rule language and policy configuration in depth.

AD FS can use Windows Integrated Authentication (WIA), forms-based authentication, certificates and supported additional providers depending on configuration. Intranet/extranet settings can differ. The app's access control rules and identity provider authentication policy are different controls.

```powershell
Get-AdfsGlobalAuthenticationPolicy
Get-AdfsProperties | Select-Object SsoLifetime,AuditLevel
Get-AdfsRelyingPartyTrust -Name 'Lab-Finance-App' |
 Select-Object Name,AccessControlPolicyName
```

In AD FS Management → Authentication Policies/Authentication Methods inspect primary and additional methods, and ensure configured MFA provider and enrollment/availability before assigning a policy requiring it. Pilot on the separate RP. Don't change all global authentication methods simply to fix a test app. Extranet lockout and modern smart lockout behavior depend on version/configuration; audit and pilot before deployment. Session expiration, SSO cookies, token expiration and app authorization are separate.

## 9. Web Application Proxy and scale-out

[13.06](wap-scale-network.md) implements DNS, WAP trust, app publication, WID secondary installation, load-balancer probes and failure isolation.

### 9.1 Perimeter design

WAP publishes supported endpoints in a perimeter network with restricted paths to internal federation servers. External DNS resolves the public federation name to WAP/load balancer; WAP itself resolves federation name to the internal federation endpoint. Internal DNS resolves internal clients to internal farm. Avoid routing WAP back to its own public VIP.

Install an appropriate TLS certificate and trust chain on WAP. Configure clock/DNS/network connectivity. Use a separate perimeter host, not a DC or CA.

```powershell
Install-WindowsFeature Web-Application-Proxy -IncludeManagementTools
$thumb = Read-Host 'Verified WAP federation TLS certificate thumbprint'
$cred = Get-Credential
Install-WebApplicationProxy -FederationServiceName 'fs.lab.example' `
 -CertificateThumbprint $thumb -FederationServiceTrustCredential $cred
```

If role name or syntax differs, check Get-WindowsFeature and local cmdlet help. Use authorized trust-registration credentials; no broad firewall relaxation. Verify Remote Access Management → Web Application Proxy and event logs. Publish only dedicated test app using approved AD FS preauthentication or pass-through as appropriate. Pass-through is not equivalent to AD FS preauthentication and does not automatically secure an app.

### 9.2 Additional nodes

For ADFS02: verify compatible OS/farm behavior level, domain, name/DNS, certificate/private key deployment through approved secret management, appropriate gMSA group permissions and network. Install role, add federation server to existing farm using Add-AdfsFarmNode or server wizard (WID primary server or documented SQL configuration). Inspect farm state and configuration synchronization on nodes. Do not create a second conflicting farm using same service name.

Deploy load balancer HTTPS health checks per AD FS guidance; preserve client/proxy assumptions and TLS. Test traffic per-node through approved monitoring, and planned node removal in lab. WID vs SQL have differing scale/feature requirements; do not assume arbitrary SQL high availability establishes functional federation without certificate/DNS/DC dependencies.

## 10. Logs: how federation operations produce evidence

[13.07](federation-audit-security.md) covers each audit control and individual IDs, provider-scoped queries, XML fields and delivery proof; read it before the lab requests.

| Stage | Evidence source |
|---|---|
| Browser connection | DNS/TLS output, reverse proxy/access logs if configured |
| WAP forwarding | WebApplicationProxy operational/admin logs |
| AD FS request processing | AD FS/Admin, optional diagnostic tracing |
| Fresh credential validation and token issuance | AD FS auditing provider in Windows Security log |
| AD identity validation | Security events on applicable DCs |
| App token acceptance and authorization | Application logs |

One event tells one boundary's outcome. Successful Windows/Kerberos sign-in, token issuance and application access are different outcomes. A reused SSO cookie may permit token issuance without a fresh credential check.

### 10.1 Enable auditing

Inspect configurations on federation nodes:

```powershell
Get-AdfsProperties | Select-Object AuditLevel
auditpol /get /subcategory:"Application Generated"
Get-WinEvent -ListLog '*AD FS*'
Get-WinEvent -ListLog '*WebApplicationProxy*'
```

In Local Security Policy / effective GPO → Local Policies → User Rights Assignment → Generate security audits, verify AD FS service account has the documented right without removing other necessary principals. In scoped GPO for AD FS servers: Advanced Audit Policy Configuration → Audit Policies → Object Access → Audit Application Generated, configure success/failure. Verify on every node. In disposable lab only, after capturing prior effective values:

```powershell
auditpol /set /subcategory:"Application Generated" /success:enable /failure:enable
Set-AdfsProperties -AuditLevel Basic
```

Use effective domain policy rather than conflicting local changes in managed production. Basic and Verbose differ in volume; diagnostic traces can include sensitive claim/request data and should be bounded in time and scope and protected. Restore previous authorized logging state after testing; do not reduce production audit coverage.

### 10.2 AD FS event IDs (Windows Server 2016+ documented basic audit model)

| ID | Meaning |
|---|---|
| 1200 | Application token success |
| 1201 | Application token issuance failure |
| 1202 | Fresh credential validation success |
| 1203 | Fresh credential validation failure |
| 1204 / 1205 | Password change request success/failure |
| 1206 / 1207 | Sign-out success/failure |

These events are in Security under the AD FS auditing provider when prerequisites are met. AD FS/Admin event 364 is useful for applicable passive federation request errors, and further IDs vary by scenario/version. Do not substitute event 1200 for 1202 or infer credential validation every time a token is issued.

### 10.3 Generate and correlate a sequence

Perform the authorized RP test from section 6, including a failed login attempt with lab-only account without approaching lockout. Note UTC time, RP, user, client, server node and Activity ID/correlation where shown.

```powershell
Get-WinEvent -FilterHashtable @{
 LogName='Security'; ProviderName='AD FS Auditing'; Id=1200,1201,1202,1203
 StartTime=(Get-Date).AddMinutes(-30)
} | Select-Object TimeCreated,ProviderName,Id,MachineName,RecordId,ActivityId

Get-WinEvent -LogName 'AD FS/Admin' -MaxEvents 20
```

Discover actual channel names with Get-WinEvent -ListLog if the name differs. Inspect raw XML of selected record using ToXml(). Capture sanitized field names/values; avoid dumping complete claims, tokens or passwords.

### 10.4 Forward to a SIEM

Configure WEF subscription or supported Windows agent to read the AD FS Security auditing events and AD FS/Admin channel (plus WAP channels on actual proxy hosts). Collect Security DC auth evidence separately. Bindplane/Splunk/Google SecOps require appropriate source and parser mapping; verify product version and effective source configuration. Preserve originating computer, original channel, provider, event ID/version, UTC time, activity ID, user, RP identifier, status and available client IP. Proxy-added source headers may be present; treat trust and actual source IP semantics carefully.

| Detection scenario | Required evidence/caveat |
|---|---|
| Repeated fresh validation failures, same source | 1203 with scoped time, account count, source reliability; distinguish guessing vs many users |
| Failure followed by success | 1203 → 1202; sequence is not definitive compromise |
| Token issuance errors | 1201 and Admin details; may indicate claim policy/certificate/app failure |
| New RP or sensitive policy change | Admin change evidence / change history plus authorized baseline, not just sign-in logs |
| Unexpected signing certificate rollover | Certificate inventory, metadata and RP acceptance; scheduled rotation may be legitimate |
| Authentication outages | Node health, arrival and synthetic test, not just no activity |

Measure source event time and ingestion time separately. Trace one real benign lab authentication end to end; a parser test without original data does not prove collection.

## 11. Certificate rollover, backups and recovery

Use [13.08](federation-operations-recovery.md) for the controlled lifecycle, read-only snapshot, backup and recovery order.

### 11.1 Lifecycle

```powershell
Get-AdfsCertificate | Select-Object CertificateType,IsPrimary,Thumbprint,Certificate
Get-AdfsSslCertificate
Get-AdfsProperties | Select-Object AutoCertificateRollover
```

For TLS renewal, acquire verified replacement cert across required nodes, check service name, private key and chain, use documented Set-AdfsSslCertificate/WAP TLS procedures appropriate to farm/version and validate endpoint. For token-signing rollover, review AutoCertificateRollover, partner metadata refresh, overlap and which certificate is primary. Do not remove previous key before RPs have accepted new signing key and dependent tokens have expired according to plan. Never distribute private signing key to relying parties.

### 11.2 Backup and availability

Protect farm configuration, service identity, DKM and AD data, certificates/private keys, custom authentication providers, RP trust settings and load balancer/DNS/proxy configuration. For supported WID/SQL combinations use Microsoft Rapid Restore tool or documented SQL backups as appropriate. WID backup is run from primary where required; restore requires supported version and account constraints. Store encrypted backups with separate access controls. Verify restore in isolated environment and re-establish partner metadata as required. A second node is not a backup.

## 12. Troubleshooting sequence

| Symptom | First checks |
|---|---|
| Cannot reach fs URL | DNS split horizon, 443, LB/WAP health, valid TLS certificate |
| Metadata available but sign-in fails | AD DC locator/time, service account, SPN, primary methods, auth logs |
| User repeatedly prompted | WIA eligibility, hostname/SPN, browser trusted settings, app redirects |
| Auth succeeds but token denied | RP identifier, access policy, claim rules, MFA status |
| Token issued but app rejects | Issuer, audience, ACS/redirect, signing key, signature algorithm, time, app library |
| External only failure | WAP registration, TLS trust, internal resolution from WAP, publishing and extranet policy |
| One node differs | Farm config synchronization, cert/private key, time, node health |
| OAuth callback failure | Registered redirect, client ID, PKCE, state/nonce validation |
| Missing 1203 | Fresh validation actually occurred? effective audit rights, Application Generated, audit level, correct node |
| SIEM absent | source Security event, actual source access, query filters, forwarding -> parser |

Read-only first. Record Activity ID and UTC time. Compare same request across layers. Do not reset farm, overwrite configuration, disable MFA, turn off signature validation, or allow all claims to solve a problem.

## 13. Operations inventory and capstone

For existing AD FS deployments, inventory relying party and application owners, endpoints, protocols, claim rules, MFA, certificate dependencies, source identity and UPN. Review application change impact, maintenance windows and rollback before any change.

**Lab completion:** valid TLS, stable federation metadata, SP-initiated SAML app login and denied account, separate OIDC app test if supported, verified Security audit events and SIEM arrival, optional WAP/second node, protected backup and rollback. Remove lab RP/app group and lab DNS/GPO changes only after confirming dependencies; retire lab nodes in the approved order.

## Official documentation

- [AD FS overview and migration recommendation](https://learn.microsoft.com/en-us/windows-server/identity/active-directory-federation-services)
- [Install-AdfsFarm](https://learn.microsoft.com/en-us/powershell/module/adfs/install-adfsfarm)
- [Delegated farm administration](https://learn.microsoft.com/en-us/windows-server/identity/ad-fs/deployment/Install-AD-FS-Delegated-Admin)
- [WID farm design](https://learn.microsoft.com/en-us/windows-server/identity/ad-fs/design/federation-server-farm-using-wid)
- [SAML interoperability](https://learn.microsoft.com/windows-server/identity/ad-fs/operations/improved-interoperability-with-saml-2.0)
- [AD FS OAuth/OIDC application scenarios](https://learn.microsoft.com/windows-server/identity/ad-fs/overview/ad-fs-openid-connect-oauth-flows-scenarios)
- [Authentication policies](https://learn.microsoft.com/en-us/windows-server/identity/ad-fs/operations/configure-authentication-policies)
- [Install Web Application Proxy](https://learn.microsoft.com/en-us/powershell/module/webapplicationproxy/install-webapplicationproxy)
- [Auditing enhancements](https://learn.microsoft.com/en-us/windows-server/identity/ad-fs/technical-reference/auditing-enhancements-to-ad-fs-in-windows-server)
- [AD FS events and troubleshooting](https://learn.microsoft.com/en-us/windows-server/identity/ad-fs/troubleshooting/ad-fs-tshoot-logging)
- [SSO troubleshooting](https://learn.microsoft.com/en-us/troubleshoot/windows-server/active-directory/troubleshoot-ad-fs-sso-issue)
- [Rapid Restore](https://learn.microsoft.com/en-us/windows-server/identity/ad-fs/operations/ad-fs-rapid-restore-tool)

**Validation boundary:** application metadata and endpoint placeholders must be replaced with actual information supplied by a compatible test app. No AD FS/WAP installation, certificate deployment, account provisioning, token issuance, portal configuration or SIEM test was performed.

## Lab walkthrough and operational checks

<a id="repository-lab-walkthrough-and-supplemental-operational-checks"></a>
<a id="1-ad-fs-fundamentals"></a>
<a id="2-trace-federation-from-application-sign-in"></a>
<a id="3-protocols-and-operations"></a>
<a id="4-certificate-changes-and-detection-design"></a>
<a id="federation-operators-checks-and-automation"></a>
<a id="verify"></a>
<a id="troubleshooting"></a>

The older repeated walkthrough is consolidated into the numbered lessons above. Use [13.02 deployment](farm-architecture-deployment.md), [13.03 SAML](saml-wsfed-trusts.md), [13.04 OAuth](oauth-oidc-appgroups.md), [13.07 audit testing](federation-audit-security.md) and [13.08 capstone](federation-operations-recovery.md) in that order, with auditing enabled before the actual application requests. The [read-only health script](../scripts/Get-AdfsHealthSnapshot.ps1) is included for local evidence.
