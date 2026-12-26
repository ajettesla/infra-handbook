# Active Directory Federation Services — From Scratch to Federation Operations

**Chapter 13 — Active Directory Federation Services**

[← 12 Active Directory Certificate Services](../../certificates/docs/certificates-complete.md) · [Course map](../../overview/docs/overview-complete.md#reading-order) · [14 Remote management →](../../remote-management/docs/remote-management.md)

**On-premises identity book 3 of 3** · Windows Server 2022/2025 · 26 December 2026  
**Prerequisites:** [AD DS](../../active-directory/docs/active-directory-complete.md) and [AD CS](../../certificates/docs/certificates-complete.md).

**Status:** proposed isolated lab and engineering guide; no live federation farm or application was deployed or tested.

AD FS is important for understanding and operating existing on-premises federation. This course uses it for application federation only; do not install it unless a supported application and operational requirement justify it.

## 1. Why federation exists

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

AD FS can use Windows Integrated Authentication (WIA), forms-based authentication, certificates and supported additional providers depending on configuration. Intranet/extranet settings can differ. The app's access control rules and identity provider authentication policy are different controls.

```powershell
Get-AdfsGlobalAuthenticationPolicy
Get-AdfsProperties | Select-Object SsoLifetime,AuditLevel
Get-AdfsRelyingPartyTrust -Name 'Lab-Finance-App' |
 Select-Object Name,AccessControlPolicyName
```

In AD FS Management → Authentication Policies/Authentication Methods inspect primary and additional methods, and ensure configured MFA provider and enrollment/availability before assigning a policy requiring it. Pilot on the separate RP. Don't change all global authentication methods simply to fix a test app. Extranet lockout and modern smart lockout behavior depend on version/configuration; audit and pilot before deployment. Session expiration, SSO cookies, token expiration and app authorization are separate.

## 9. Web Application Proxy and scale-out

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

Perform the authorized RP test from Chapter 6, including a failed login attempt with lab-only account without approaching lockout. Note UTC time, RP, user, client, server node and Activity ID/correlation where shown.

```powershell
Get-WinEvent -FilterHashtable @{
 LogName='Security'; Id=1200,1201,1202,1203
 StartTime=(Get-Date).AddMinutes(-30)
} | Select-Object TimeCreated,ProviderName,Id,MachineName,Message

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

---

# Repository lab walkthrough and supplemental operational checks

The following established exercises are retained for the shared handbook topology. They are an alternate practical route or follow-up verification, not a second installation. If the preceding book already configured the role or lab objects, skip creation and repeat only read-only verification or explicitly planned isolated changes. Use the main book's current deployment steps, naming, and safety requirements.

## 1. AD FS Fundamentals

Use the main book's first five chapters for fundamentals and the supported farm installation procedure. The earlier preliminary command snippets are superseded by those instructions.

## 2. Trace Federation from Application Sign-In

### 2.1 Trace a Browser Sign-In

Active Directory Domain Services stores accounts and supports Windows authentication. Active Directory Federation Services (AD FS) accepts authentication, applies rules and issues signed identity information to a trusted application. The application need not receive Priya's AD password or query a DC. The application still owns its final access decision.

1. Priya requests APP01. The application, called a relying party (RP) or SAML service provider, finds no local session. It sends the browser to the federation service with an authentication request.
2. The browser connects to `https://fs.lab.example`. TLS identifies the web service. Internally Windows Integrated Authentication may use an existing Windows identity. Externally a Web Application Proxy (WAP) can forward the request. Forms, certificate authentication or an additional factor may apply under policy.
3. AD FS accepts an identity from a claims provider [trusted identity source] such as AD. It evaluates access policies and claims rules. A claim is a statement such as a stable user identifier or a role. Issuing only the application's required attributes limits exposure.
4. In SAML the browser delivers the signed response to the application's ACS [assertion consumer service, the endpoint receiving the response]. The application checks signature, trusted issuer, intended audience, destination, validity, request binding and other protocol rules. It maps the result to an application session.
5. A second request can use a local cookie. Another RP can use an AD FS single sign-on session. Neither necessarily repeats password validation. Logging out of one application does not guarantee termination of every session.

| Protocol | Information exchanged | Investigation question |
|---|---|---|
| SAML 2.0 | XML assertion [signed identity statement] in a response, entity identifiers and ACS | Did this RP accept a response intended for it? |
| WS-Federation / WS-Trust | Browser federation or active token requests from a client | Which endpoint and client initiated the request? |
| OAuth 2.0 | Authorization code, access token for an API, sometimes a refresh token | Which client, resource and permissions were authorized? |
| OpenID Connect | Identity layer using an ID token for the client | Did the application validate the issuer, audience and login transaction? |

An access token is intended for a resource. An ID token is intended for a client. JWT is a representation format, not a protocol. Never paste real tokens or cookies into public decoders or course records.

### 2.2 Prepare One Isolated Federation Server

Use a dedicated domain member ADFS01 and a supported AD FS version. Confirm DNS, time, domain health and recovery access. Use a private test application, no public exposure. Additional farm servers share configuration. Windows Internal Database (WID) is suitable for the small exercise. SQL Server changes availability and maintenance requirements.

| Dependency | Lab check |
|---|---|
| Name | Create DNS A record `fs.lab.example` → 10.10.10.40. Keep the service name distinct from ADFS01's own computer name. |
| TLS | Obtain a machine certificate for the service FQDN [complete DNS name], with server authentication purpose, private key and client trust. Check SAN and chain from CL01. |
| Service identity | Use a supported gMSA authorized for the farm computers. Prepare KDS as in [Accounts](../../accounts/docs/accounts-complete.md). Check local service rights and key access. |
| SPN | The farm setup normally registers the federation HOST service identity. Review warnings and check `setspn.exe -Q HOST/fs.lab.example`. Investigate duplicate ownership before any change. |
| Relying application | Obtain the real test application's identifier, metadata or exact endpoints, supported signing requirements and accepted claims. A DNS record alone cannot create an application. |

On ADFS01 install the role with `Install-WindowsFeature ADFS-Federation -IncludeManagementTools`. Open Server Manager notifications → Configure the federation service on this server. Select the first server in a new farm, authorized domain credentials, matching TLS certificate, federation service name and display name. Select the approved service identity, choose WID for this exercise, review prerequisites and complete. Use the wizard's generated script for exact environment-specific options. Do not reinstall if the machine already belongs to a farm.

```powershell
Get-Service adfssrv
Get-AdfsProperties | Select-Object HostName, AuditLevel, AutoCertificateRollover
Get-AdfsSslCertificate
Get-AdfsCertificate | Select-Object CertificateType,IsPrimary,
    @{Name="Thumbprint";Expression={$_.Certificate.Thumbprint}},
    @{Name="NotAfter";Expression={$_.Certificate.NotAfter}}
Get-AdfsEndpoint | Select-Object AddressPath, Enabled, Proxy
Get-AdfsRelyingPartyTrust | Select-Object Name, Enabled, Identifier
```

From CL01 validate `https://fs.lab.example/FederationMetadata/2007-06/FederationMetadata.xml`. A valid metadata response establishes a working HTTPS path to that endpoint. It does not test user authentication or authorization. The IdP-initiated sign-on page can be disabled. Use an application-initiated test.

#### Connect the Test Application

In AD FS Management → Relying Party Trusts → Add Relying Party Trust → Claims aware. Import reviewed metadata from the lab application. If entering manually, use its exact identifier and HTTPS ACS URL. Verify the expected signing certificate or encryption settings out of band with the application configuration. Give access to a small test group through the appropriate access control policy. In Edit Claim Issuance Policy map only a mutually agreed identifier from AD to the application's required claim, such as a UPN mapped to a specified Name ID format. Decide how changes to that identifier will affect account linking.

Configure the application to trust AD FS using the correct issuer and public signing certificate from verified metadata. The exact application screen and reply URL are application-specific. For OIDC use an Application Group with an appropriate client type, precise redirect URI and allowed resources. A SAML relying party configuration is not interchangeable with an OIDC application. If no application is available, stop at metadata verification and audit configuration. Leave end-to-end token issuance marked untested.

### 2.3 Enable and Prove Security Auditing

A visible AD FS/Admin channel is insufficient evidence of Security audit coverage. Check these layers on each node, including after policy refresh. Use a dedicated member-server GPO when centrally managed.

1. In `secpol.msc` → Local Policies → User Rights Assignment → **Generate security audits**, verify required AD FS accounts and service identities. Check the actual configured service account, applicable `NT SERVICE\adfssrv` and `NT SERVICE\drs` rights and Log on as a service. Preserve existing required principals. A domain user-rights assignment can replace a local list.
2. Advanced Audit Policy Configuration → Object Access → **Audit Application Generated** → Success and Failure. Confirm using the commands below. The local set command is for a standalone policy test on the lab member. Use the governing GPO when managed.
3. AD FS Management → Edit Federation Service Properties → Events → select **Success audits** and **Failure audits** → OK.
4. Record the current AD FS audit level. Basic limits per-request detail. Verbose gives more detail and volume. None disables this auditing. A farm property change can affect multiple nodes. Use a bounded test in the isolated farm.
5. Inspect Windows Logs → Security for the AD FS auditing provider. Separately inspect Applications and Services Logs → AD FS → Admin. Record the provider and XML from the test server itself.

```powershell
auditpol.exe /get /subcategory:"Application Generated"
# Local policy test only when this machine is not managed for this setting
auditpol.exe /set /subcategory:"Application Generated" /success:enable /failure:enable
auditpol.exe /get /subcategory:"Application Generated"
$originalLevel=(Get-AdfsProperties).AuditLevel
$originalLevel
Set-AdfsProperties -AuditLevel Verbose
$started=Get-Date
```

From CL01 open a new application session. Perform one successful login. If the test app offers a password form and account lockout limits allow, perform one intentionally incorrect test entry on a disposable identity. Avoid repeated failures. Integrated authentication may sign in silently. A private window can still use Windows credentials. Never disable protections merely to generate 1203.

```powershell
Get-WinEvent -FilterHashtable @{
    LogName='Security'
    Id=1200, 1201, 1202, 1203, 1204, 1205, 1206, 1207
    StartTime=$started
} | Select-Object TimeCreated, MachineName, ProviderName, Id, RecordId, Message
Get-WinEvent -ListLog '*AD*FS*' -Force | Select-Object LogName, IsEnabled
# After collecting evidence in this same session
Set-AdfsProperties -AuditLevel $originalLevel
```

| ID pair | Meaning | Common mistake |
|---|---|---|
| 1202 / 1203 | Fresh credential validation succeeded / failed | Assuming every visit caused a fresh password check |
| 1200 / 1201 | Application token issued / issuance failed | Treating a token as proof the RP accepted it |
| 1204 / 1205 | Password change succeeded / failed | Confusing password maintenance with a login |
| 1206 / 1207 | Sign-out request succeeded / failed | Inferring every downstream session ended |
| 364, AD FS/Admin | Request processing error | Counting every protocol or configuration error as a bad password |

Compare Activity ID and related request details where populated across Admin, Security and short traces. Retain the application identifier, endpoint, authentication method, account, observed network peer and server name. A proxy IP can represent hundreds of people. Verify any forwarded client addresses against a trusted proxy path. A missing IP is a data quality issue, not a common source address. A DC's credential check, an AD FS issuance and an application's acceptance are three different records.

#### Troubleshooting Order

If there are no records, confirm the node that actually handled the request, time zone, cached session, effective user right, Application Generated policy and farm settings. For detailed diagnostics use Event Viewer → View → Show Analytic and Debug Logs → AD FS Tracing → Debug. Enable only for a short controlled reproduction, stop, export and restore. WCF and identity framework message tracing requires additional product configuration and can expose sensitive request data. Avoid routine collection of full messages.

For external access, a WAP server in a separate network terminates the external connection and maintains a proxy trust with the federation service. External DNS normally points to the proxy or edge load balancer. Internal proxy resolution must reach the farm rather than loop back. Verify certificate names, time, proxy trust, published endpoints, WAP Admin events and Extranet Smart Lockout policy separately.

## 3. Protocols and Operations

### 3.1 Identify the Protocol at the Application

| Flow | Trace | Normal evidence and limits |
|---|---|---|
| SAML 2.0 SP-initiated | Application creates an AuthnRequest. Browser goes to the identity provider, then returns a response to the application's assertion consumer service (ACS) | Match issuer, audience, destination, validity and request correlation. Application checks the applicable signature and claims |
| SAML IdP-initiated | User begins at the identity provider for a supported trust | Request correlation differs. Do not enable an extra endpoint just for testing |
| WS-Federation and WS-Trust | Passive browser redirects use realm and reply address. Active clients use supported token service endpoints | Check endpoint, caller and audience. Legacy clients may have different authentication requirements |
| OAuth 2.0 authorization code | Client directs the user to authorization, receives a short-lived code, then exchanges it at the token endpoint. Use PKCE [proof of possession of the request verifier] where supported | Access token is intended for the resource API. A refresh token can allow later renewal without another interactive session |
| OpenID Connect | Adds an identity layer to OAuth. An ID token describes the authenticated identity to the client | Validate issuer, audience, signature, expiry and nonce as required by the flow. JWT is a format. Decoding one does not verify it |

A signed SAML assertion can contain attributes such as a role. A token being issued successfully does not guarantee application acceptance or permission to a resource. Application logout, federation single logout and revocation of downstream sessions can differ. Keep tokens and full browser captures out of ordinary tickets.

### 3.2 Set Up a Controlled Relying Party Test

1. In AD FS Management review **Claims Provider Trusts** and **Relying Party Trusts**. A claims provider supplies incoming identity data. A relying party receives the outgoing token. Compare the exact identifier and reply URL to the application registration, including scheme, path and trailing slash.

2. On an isolated test trust use **Edit Claim Issuance Policy**. Review the incoming claim, permitted attribute source, transformation and outgoing type. Release only a harmless lab attribute needed by APP01. Scope access with a dedicated test group. Record previous rules and access policy before changes.

3. For OIDC use **Application Groups** and choose the template matching the client and API. Record the client identifier, exact redirect URI, resource identifier, permitted scopes and client type. Keep confidential client credentials in the supported secret store. Grant no unnecessary application permission. Configure the relying application with its supported identity library.

4. Test one allowed lab identity and one ordinary identity outside the allowed group. Compare whether the denial occurred before issuance, during authorization or inside the application. Verify the application received only the expected attributes. Restore previous policy and remove test-only assignments.

5. Compare a fresh sign-in with an existing session, a user sign-out and another attempt. Look for 1202/1203, 1200/1201, 1206/1207 and Admin 364 according to the actual path. Record Activity ID and processing node. Never count each record as an independent person.

### 3.3 Inspect Farm Configuration

```powershell
# Farm properties
Get-AdfsProperties | Select-Object HostName, AuditLevel, AutoCertificateRollover

# Trusts
Get-AdfsRelyingPartyTrust | Select-Object Name, Enabled, Identifier, AccessControlPolicyName
Get-AdfsClaimsProviderTrust | Select-Object Name, Enabled, Identifier

# OIDC application groups
Get-AdfsApplicationGroup | Select-Object Name, ApplicationGroupIdentifier

# Endpoints and proxy
Get-AdfsEndpoint | Select-Object AddressPath, Enabled, Proxy

# Authentication policy
Get-AdfsGlobalAuthenticationPolicy

# Certificates
Get-AdfsCertificate | Select-Object CertificateType, IsPrimary,
    @{Name="Thumbprint";Expression={$_.Certificate.Thumbprint}},
    @{Name="NotAfter";Expression={$_.Certificate.NotAfter}}
Get-AdfsSslCertificate
```

Check the underlying certificate object when properties are nested. A read-only request for federation metadata verifies publication and TLS access. It does not exercise sign-in. Inspect actual claim rule changes and trust state only in restricted administrator reports.

### 3.4 Internal, External and Device Paths

Internal DNS for `fs.lab.example` should resolve to the internal federation service. External lab DNS should resolve to WAP01 [Web Application Proxy]. WAP must itself reach the internal service and trust the chain. Compare the certificate presented on each path and inspect WAP logs.

On the test proxy use Server Manager → Remote Access → Web Application Proxy → post-deployment configuration. Enter the federation service name, authorized setup identity and matching endpoint certificate. Publish only intended services. Verify external routing, proxy trust and health without exposing the internal farm directly.

Internal integrated authentication can reuse Windows sign-in. Forms, certificate sign-in, MFA and device registration depend on enabled methods and access policy. Confirm device registration separately. Match the actual external address through a trusted proxy chain. Use [Extranet Smart Lockout diagnostics](../../logging/docs/logging.md#66-ad-fs-sign-in-and-token-auditing) before interpreting 1210 or 4740.

### 3.5 Change One Trust Dependency at a Time

| Dependency | Verify before and after a change |
|---|---|
| TLS and service communications | Hostname, chain, private key access, service binding and WAP binding. Changing a service communications certificate alone need not update the TLS binding |
| Token signing | Primary and secondary certificates, expiry, metadata publication and each partner's refresh interval. Confirm application acceptance during planned overlap |
| Token decryption | Incoming encrypted tokens and partners using the correct public key. Preserve required old keys through the approved transition |
| Configuration store | WID [Windows Internal Database] farm has a primary write node. A SQL-backed farm depends on SQL availability. Verify propagation on all members |
| Availability | Drain one test member only after checking alternate capacity. Verify a full application transaction, local audit evidence and monitoring on each member |

For suspicious federation changes compare an approved before/after configuration, change ticket, operator, certificate access, proxy activity and application acceptance. An application session with no corresponding AD FS issuance can result from token reuse, another issuer, clock differences or lost logs. Investigate suspected forged federation tokens through multiple independent sources. Record gaps explicitly. Test recovery in a [separate environment](../../recovery/docs/recovery-complete.md).

## 4. Certificate Changes and Detection Design

TLS certificates secure the web connection. Token-signing keys prove the issuer to relying parties. Token-decrypting keys let AD FS read encrypted tokens addressed to it. Track these by use and thumbprint. When a signing certificate rolls over, relying applications must trust the new public key before the old one retires. Confirm automatic metadata refresh or arrange manual partner updates. A renewed TLS certificate alone does not rotate the signing key.

For a repeated-failure rule count distinct verified requests, then group normalized user and trustworthy source in a defined interval. Test missing IP, proxies, retries and wrong endpoint. For suspected forged federation, compare RP acceptance with available issuance, signing-key access and trust changes. Missing AD FS events, 4662 plus 4624 or a single certificate event cannot prove forged tokens. Check retention, clocks, identifiers, collection loss and all farm nodes first.

## Verify

Compare AD FS audit events, the service node and the relying application's acceptance of the token.

- The protocol, issuer, audience and reply URL match the application registration.
- Claim issuance policy releases only the expected attributes.
- A fresh sign-in and an existing session produce different audit records.
- Farm certificates, endpoints and proxy bindings are consistent.
- Internal and external DNS resolve to the intended service.
- A trust dependency change is verified on all farm members.
- Test-only assignments and policies are removed after testing.

## Troubleshooting

| Symptom | Likely cause | Fix |
|---|---|---|
| 1203 absent | Sign-in reused a session or failed later | Identify the handling node and whether a fresh credential check occurred. |
| Metadata works but sign-in fails | Relying party settings differ | Compare the issuer, audience, reply URL and signing certificate. |
| Application rejects the token | Audience, signature, or claim mismatch | Compare the issued token with the application's expected configuration |
| Sign-in works internally but fails externally | WAP binding, proxy trust, or DNS | Compare certificates on each path, check WAP logs |
| Token issued but application denies access | Access control policy or missing claim | Check the RP trust access policy and claim issuance rules |
| Certificate rollover breaks sign-in | Partner has not refreshed metadata, or old key removed too early | Check partner refresh interval, keep secondary key during overlap |
| No 1203 for a known sign-in | Audit level, node, or path mismatch | Confirm AuditLevel, check the node that served the request, verify the actual path |
| Application session with no AD FS issuance | Token reuse, another issuer, clock difference, or lost logs | Compare Activity ID, check multiple sources, record gaps |

## References

- Related lesson: [Audit settings by role](../../logging/docs/logging.md#75-audit-settings-by-role).
- [Troubleshoot Active Directory Federation Services with events and logging](https://learn.microsoft.com/en-us/windows-server/identity/ad-fs/troubleshooting/ad-fs-tshoot-logging) · Microsoft
- [Manage TLS/SSL Certificates in AD FS and WAP in Windows Server 2016](https://learn.microsoft.com/en-us/windows-server/identity/ad-fs/operations/manage-ssl-certificates-ad-fs-wap) · Microsoft
- [Obtain and configure token signing and token decryption certificates for AD FS](https://learn.microsoft.com/en-us/windows-server/identity/ad-fs/operations/configure-ts-td-certs-ad-fs) · Microsoft
- [Install-AdfsFarm (ADFS)](https://learn.microsoft.com/en-us/powershell/module/adfs/install-adfsfarm?view=windowsserver2025-ps) · Microsoft
- [AD FS 2016 Requirements](https://learn.microsoft.com/en-us/windows-server/identity/ad-fs/overview/ad-fs-requirements) · Microsoft
- [Auditing Enhancements to AD FS in Windows Server 2016](https://learn.microsoft.com/en-us/windows-server/identity/ad-fs/technical-reference/auditing-enhancements-to-ad-fs-in-windows-server) · Microsoft
- [Add-AdfsRelyingPartyTrust (ADFS)](https://learn.microsoft.com/en-us/powershell/module/adfs/add-adfsrelyingpartytrust?view=windowsserver2025-ps) · Microsoft

---

*This chapter consolidates AD FS fundamentals, federation protocols, settings and protection, certificate management, and logging into one complete guide for administrators and investigators.*

---

## Federation operator's checks and automation

AD FS role management is a separate control plane from the application and AD DS. Use adfsmgmt.msc on a farm management server (or supported remote tools), certificate store and AD FS cmdlets; check both the federation service and relying party (RP) configuration. A browser request can reach TLS and metadata endpoint without an issued token.

```powershell
Get-Service adfssrv
Get-Command -Module ADFS
Get-AdfsProperties | Select HostName,Identifier,AuditLevel
Get-AdfsCertificate | Select CertificateType,IsPrimary,Thumbprint
Get-AdfsRelyingPartyTrust | Select Name,Identifier,Enabled
Get-AdfsEndpoint | Select AddressPath,Protocol,Enabled,Proxy
```

Read-only on designated authorized federation node. Compare each node, actual service host name and TLS certificate (not token-signing certificate), issuer, RP audience, signing key rollover and client/application clock. Do not dump token contents containing real claims or private keys. For a maintenance inventory record expiry, service status, metadata reachability, known test application result and last verified audit marker. Use protected task identity and [scheduled task](../../scheduled-tasks/docs/task-scheduler-reference.md) with no token/credential output; verify a fresh report and independent app test. Archive relevant event logs per [log lifecycle](../../logging/docs/log-lifecycle.md). Do not auto-replace certificates or modify claim rules based on monitoring alone.
