# SAML, OIDC, proxy and certificate changes

> **Status:** draft · **Last tested:** pending Windows lab · **Applies to:** Windows Server 2022 and Windows 11

## Goal

Compare SAML assertions, ID tokens and access tokens and identify the intended consumer. Check trust endpoints, proxy path, certificate use and rollover ownership.

## Prerequisites

- One AD FS farm with at least one relying party trust and one claims provider trust.
- [Windows lab overview](../../overview/docs/00-index.md) and [AD FS and application sign-in](13-ad-fs.md).
- [AD FS audit controls](../../logging/docs/00-index.md#66-ad-fs-sign-in-and-token-auditing).

## Steps

Use the existing APP01 relying party and enable auditing on every AD FS node. AD DS holds directory identities. AD FS accepts an identity from a trusted provider and issues statements for applications. Entra ID can act as a separate cloud identity provider or participate in a federated sign-in. Establish which issuer the application actually trusts.

### 1. Identify the protocol at the application

| Flow | Trace | Normal evidence and limits |
|---|---|---|
| SAML 2.0 SP-initiated | Application creates an AuthnRequest. Browser goes to the identity provider, then returns a response to the application's assertion consumer service (ACS) | Match issuer, audience, destination, validity and request correlation. Application checks the applicable signature and claims |
| SAML IdP-initiated | User begins at the identity provider for a supported trust | Request correlation differs. Do not enable an extra endpoint just for testing |
| WS-Federation and WS-Trust | Passive browser redirects use realm and reply address. Active clients use supported token service endpoints | Check endpoint, caller and audience. Legacy clients may have different authentication requirements |
| OAuth 2.0 authorization code | Client directs the user to authorization, receives a short-lived code, then exchanges it at the token endpoint. Use PKCE [proof of possession of the request verifier] where supported | Access token is intended for the resource API. A refresh token can allow later renewal without another interactive session |
| OpenID Connect | Adds an identity layer to OAuth. An ID token describes the authenticated identity to the client | Validate issuer, audience, signature, expiry and nonce as required by the flow. JWT is a format. Decoding one does not verify it |

A signed SAML assertion can contain attributes such as a role. A token being issued successfully does not guarantee application acceptance or permission to a resource. Application logout, federation single logout and revocation of downstream sessions can differ. Keep tokens and full browser captures out of ordinary tickets.

### 2. Set up a controlled relying party test

1. In AD FS Management review **Claims Provider Trusts** and **Relying Party Trusts**. A claims provider supplies incoming identity data. A relying party receives the outgoing token. Compare the exact identifier and reply URL to the application registration, including scheme, path and trailing slash.

2. On an isolated test trust use **Edit Claim Issuance Policy**. Review the incoming claim, permitted attribute source, transformation and outgoing type. Release only a harmless lab attribute needed by APP01. Scope access with a dedicated test group. Record previous rules and access policy before changes.

3. For OIDC use **Application Groups** and choose the template matching the client and API. Record the client identifier, exact redirect URI, resource identifier, permitted scopes and client type. Keep confidential client credentials in the supported secret store. Grant no unnecessary application permission. Configure the relying application with its supported identity library.

4. Test one allowed lab identity and one ordinary identity outside the allowed group. Compare whether the denial occurred before issuance, during authorization or inside the application. Verify the application received only the expected attributes. Restore previous policy and remove test-only assignments.

5. Compare a fresh sign-in with an existing session, a user sign-out and another attempt. Look for 1202/1203, 1200/1201, 1206/1207 and Admin 364 according to the actual path. Record Activity ID and processing node. Never count each record as an independent person.

### 3. Inspect farm configuration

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

### 4. Internal, external and device paths

Internal DNS for `fs.lab.example` should resolve to the internal federation service. External lab DNS should resolve to WAP01 [Web Application Proxy]. WAP must itself reach the internal service and trust the chain. Compare the certificate presented on each path and inspect WAP logs.

On the test proxy use Server Manager → Remote Access → Web Application Proxy → post-deployment configuration. Enter the federation service name, authorized setup identity and matching endpoint certificate. Publish only intended services. Verify external routing, proxy trust and health without exposing the internal farm directly.

Internal integrated authentication can reuse Windows sign-in. Forms, certificate sign-in, MFA and device registration depend on enabled methods and access policy. Confirm device registration separately. Match the actual external address through a trusted proxy chain. Use [Extranet Smart Lockout diagnostics](../../logging/docs/00-index.md#66-ad-fs-sign-in-and-token-auditing) before interpreting 1210 or 4740.

### 5. Change one trust dependency at a time

| Dependency | Verify before and after a change |
|---|---|
| TLS and service communications | Hostname, chain, private key access, service binding and WAP binding. Changing a service communications certificate alone need not update the TLS binding |
| Token signing | Primary and secondary certificates, expiry, metadata publication and each partner's refresh interval. Confirm application acceptance during planned overlap |
| Token decryption | Incoming encrypted tokens and partners using the correct public key. Preserve required old keys through the approved transition |
| Configuration store | WID [Windows Internal Database] farm has a primary write node. A SQL-backed farm depends on SQL availability. Verify propagation on all members |
| Availability | Drain one test member only after checking alternate capacity. Verify a full application transaction, local audit evidence and monitoring on each member |

For suspicious federation changes compare an approved before/after configuration, change ticket, operator, certificate access, proxy activity and application acceptance. A cloud session with no corresponding local issuance can result from token reuse, another issuer, clock differences or lost logs. Investigate suspected forged federation tokens through multiple independent sources. Record gaps explicitly. Test recovery in a [separate environment](../../recovery/docs/01-restore-drills.md).

## Verify

- The protocol, issuer, audience and reply URL match the application registration.
- Claim issuance policy releases only the expected attributes.
- A fresh sign-in and an existing session produce different audit records.
- Farm certificates, endpoints and proxy bindings are consistent.
- Internal and external DNS resolve to the intended service.
- A trust dependency change is verified on all farm members.
- Test-only assignments and policies are removed after testing.

## Troubleshooting

| Symptom | Likely cause | First check |
|---|---|---|
| Application rejects the token | Audience, signature, or claim mismatch | Compare the issued token with the application's expected configuration |
| Sign-in works internally but fails externally | WAP binding, proxy trust, or DNS | Compare certificates on each path, check WAP logs |
| Token issued but application denies access | Access control policy or missing claim | Check the RP trust access policy and claim issuance rules |
| Certificate rollover breaks sign-in | Partner has not refreshed metadata, or old key removed too early | Check partner refresh interval, keep secondary key during overlap |
| No 1203 for a known sign-in | Audit level, node, or path mismatch | Confirm AuditLevel, check the node that served the request, verify the actual path |
| Cloud session with no local issuance | Token reuse, another issuer, clock difference, or lost logs | Compare Activity ID, check multiple sources, record gaps |

## References

- [AD FS protocol concepts](https://learn.microsoft.com/en-us/windows-server/identity/ad-fs/development/ad-fs-openid-connect-oauth-concepts) · Microsoft
- [OAuth and OIDC scenarios](https://learn.microsoft.com/en-us/windows-server/identity/ad-fs/overview/ad-fs-openid-connect-oauth-flows-scenarios) · Microsoft
- [OIDC logout](https://learn.microsoft.com/en-us/windows-server/identity/ad-fs/development/ad-fs-logout-openid-connect) · Microsoft
- [Authorization claim rules](https://learn.microsoft.com/en-us/windows-server/identity/ad-fs/technical-reference/when-to-use-an-authorization-claim-rule) · Microsoft
- [Token certificates](https://learn.microsoft.com/en-us/windows-server/identity/ad-fs/operations/configure-ts-td-certs-ad-fs) · Microsoft
- [AD FS recovery](https://learn.microsoft.com/en-us/windows-server/identity/ad-fs/operations/ad-fs-rapid-restore-tool) · Microsoft
- Continue with [Server roles](../server-roles/docs/18-server-roles.md).
- [Windows course map](../../overview/docs/01-course-map.md) · [Windows logging book](../../logging/docs/00-index.md)