# AD FS and Federation Services: Complete Guide

> **Status:** draft · **Applies to:** Windows Server 2022 and Windows 11

This chapter provides a complete guide to Active Directory Federation Services (AD FS), from fundamentals through federation protocols, settings, protection, logging, and certificate management. Learn how to trace federation from an application request through credential validation and token issuance.

## 1. AD FS Fundamentals

### 1.1 AD FS Setup

Install the AD FS role:

```powershell
# Install the AD FS role
Add-WindowsFeature FS-AD-FS -IncludeManagementTools

# Create the AD FS farm
$fs = New-AdfsFarm -FederalizerName 'fs.lab.example' -AllowUnencryptedSupport $true

# Add a relying party trust
$trust = New-AdfsRelyingPartyTrust -Name 'Test Application' -Identifier 'https://sp.example.com/federation/metadata/xml'

# Configure claim rules
$claimRule = 'c:[Type == "http://schemas.microsoft.com/ws/2008/06/identity/claims/windowsaccountname"] => issue(type = "http://schemas.microsoft.com/claims/identity", value = c.Value)'
Add-AdfsClaimRule -Name 'Windows Account Name' -ClaimRule $claimRule
```

### 1.2 Federation

```powershell
# Verify the federation endpoints
Test-AdfsEndpoint -Group 'http://schemas.microsoft.com/Federation/2009/02/'

# Check federation metadata
Get-AdfsEndpoint -Name 'fs.lab.example' | Select-Object URL, Target, Protocol

# Configure multi-factor authentication
Set-AdfsGlobalAuthentication -SignInPageDefinitionFile 'C:\Adfs\Mfa.html'
```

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
| Service identity | Use a supported gMSA authorized for the farm computers. Prepare KDS as in [Accounts](../../accounts/docs/ad-fs-complete.md). Check local service rights and key access. |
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

Internal integrated authentication can reuse Windows sign-in. Forms, certificate sign-in, MFA and device registration depend on enabled methods and access policy. Confirm device registration separately. Match the actual external address through a trusted proxy chain. Use [Extranet Smart Lockout diagnostics](../../logging/docs/00-index.md#66-ad-fs-sign-in-and-token-auditing) before interpreting 1210 or 4740.

### 3.5 Change One Trust Dependency at a Time

| Dependency | Verify before and after a change |
|---|---|
| TLS and service communications | Hostname, chain, private key access, service binding and WAP binding. Changing a service communications certificate alone need not update the TLS binding |
| Token signing | Primary and secondary certificates, expiry, metadata publication and each partner's refresh interval. Confirm application acceptance during planned overlap |
| Token decryption | Incoming encrypted tokens and partners using the correct public key. Preserve required old keys through the approved transition |
| Configuration store | WID [Windows Internal Database] farm has a primary write node. A SQL-backed farm depends on SQL availability. Verify propagation on all members |
| Availability | Drain one test member only after checking alternate capacity. Verify a full application transaction, local audit evidence and monitoring on each member |

For suspicious federation changes compare an approved before/after configuration, change ticket, operator, certificate access, proxy activity and application acceptance. A cloud session with no corresponding local issuance can result from token reuse, another issuer, clock differences or lost logs. Investigate suspected forged federation tokens through multiple independent sources. Record gaps explicitly. Test recovery in a [separate environment](../../recovery/docs/recovery-complete.md).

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
| Cloud session with no local issuance | Token reuse, another issuer, clock difference, or lost logs | Compare Activity ID, check multiple sources, record gaps |

## References

- Continue with [Audit settings by role](../../logging/docs/00-index.md#75-audit-settings-by-role).
- [Troubleshoot Active Directory Federation Services with events and logging](https://learn.microsoft.com/en-us/windows-server/identity/ad-fs/troubleshooting/ad-fs-tshoot-logging) · Microsoft
- [Set up AD FS federation - Microsoft Entra External ID](https://learn.microsoft.com/en-us/entra/external-id/direct-federation-adfs) · Microsoft
- [Manage TLS/SSL Certificates in AD FS and WAP in Windows Server 2016](https://learn.microsoft.com/en-us/windows-server/identity/ad-fs/operations/manage-ssl-certificates-ad-fs-wap) · Microsoft
- [Obtain and configure token signing and token decryption certificates for AD FS](https://learn.microsoft.com/en-us/windows-server/identity/ad-fs/operations/configure-ts-td-certs-ad-fs) · Microsoft
- [Install-AdfsFarm (ADFS)](https://learn.microsoft.com/en-us/powershell/module/adfs/install-adfsfarm?view=windowsserver2025-ps) · Microsoft
- [AD FS 2016 Requirements](https://learn.microsoft.com/en-us/windows-server/identity/ad-fs/overview/ad-fs-requirements) · Microsoft
- [Auditing Enhancements to AD FS in Windows Server 2016](https://learn.microsoft.com/en-us/windows-server/identity/ad-fs/technical-reference/auditing-enhancements-to-ad-fs-in-windows-server) · Microsoft
- [Add-AdfsRelyingPartyTrust (ADFS)](https://learn.microsoft.com/en-us/powershell/module/adfs/add-adfsrelyingpartytrust?view=windowsserver2025-ps) · Microsoft

---

*This chapter consolidates AD FS fundamentals, federation protocols, settings and protection, certificate management, and logging into one complete guide for administrators and investigators.*