# 13.03 — SAML, WS-Federation, WS-Trust and relying-party/claims-provider trusts

[← 13.02 Farm deployment](farm-architecture-deployment.md) · [Chapter guide](../../13-ad-fs/README.md) · [13.04 OAuth and OpenID Connect →](oauth-oidc-appgroups.md)

**Lab:** fs.lab.example AD FS and APP01 compatible **on-premises** SAML application. The actual SP must provide its metadata and endpoints. This lesson uses generic protocol examples, no usable assertions or real tokens. If the app is absent, complete discovery and trust review only; no claim of end-to-end deployment. Live Windows validation pending.

## 1. SAML protocol vocabulary

SAML 2.0 distinguishes assertions (claims about subject/authentication/attributes), protocol messages (AuthnRequest, Response, LogoutRequest etc.), bindings (how messages travel over HTTP Redirect, POST, Artifact, SOAP), profiles (which messages/bindings produce a use case), and metadata (entity identity, endpoints, keys). An entityID is a stable exact string, often a URI; an ACS URL is a reachable HTTPS endpoint on the SP. The IdP SSO URL is a separate endpoint on AD FS.

```mermaid
sequenceDiagram
  participant B as Browser
  participant S as Finance SP
  participant F as AD FS IdP
  participant D as AD DS
  B->>S: GET protected resource without app session
  S-->>B: Redirect with AuthnRequest and RelayState
  B->>F: AuthnRequest at IdP SSO endpoint
  F->>D: Authenticate if fresh credentials needed
  D-->>F: Authentication result
  F->>F: Access decision and claims issuance
  F-->>B: HTML form containing signed SAML response
  B->>S: POST response to registered ACS
  S->>S: Validate signature and transaction
  S-->>B: Create app session or reject
```

SP-initiated sign-in begins with SP request ID and stored transaction state. IdP-initiated unsolicited response has no prior SP request and requires explicit intended support/policy; keep disabled unless justified. A second RP with reusable AD FS SSO may get an assertion without renewed password validation. The browser transporting the SAML response does not validate it for the app.

## 2. Read protocol structure without real credentials

Illustrative **incomplete, unsigned, non-valid** XML shapes. They document fields, are not executable requests or accepted tokens.

```xml
<AuthnRequest ID="_lab_example" IssueInstant="2026-12-30T00:00:00Z"
              Destination="https://fs.lab.example/adfs/ls/"
              AssertionConsumerServiceURL="https://app01.lab.example/saml/acs">
  <Issuer>urn:lab:finance:sp</Issuer>
  <NameIDPolicy Format="urn:oasis:names:tc:SAML:2.0:nameid-format:persistent"/>
</AuthnRequest>
```

```xml
<Response ID="_illustration" InResponseTo="_lab_example"
          Destination="https://app01.lab.example/saml/acs">
  <Issuer>https://fs.lab.example/adfs/services/trust</Issuer>
  <Status>illustrative status</Status>
  <Assertion>
    <Subject>
      <NameID>lab-subject-123</NameID>
    </Subject>
    <Conditions NotBefore="..." NotOnOrAfter="...">
      <AudienceRestriction><Audience>urn:lab:finance:sp</Audience></AudienceRestriction>
    </Conditions>
    <AuthnStatement AuthnInstant="..."/>
    <AttributeStatement>illustrative attributes</AttributeStatement>
  </Assertion>
</Response>
```

The actual XML has namespaces and protocol-required fields, signature on response/assertion per profile, SubjectConfirmationData for bearer assertion (recipient, validity, request binding), status code and potentially encrypted assertions. The snippets omit signatures and real subject values intentionally. Do not manually construct or submit responses; use a maintained SAML library.

| Field | Validation |
|---|---|
| AuthnRequest issuer | registered SP exact identifier |
| Destination | expected IdP request endpoint or SP response destination |
| AssertionConsumerServiceURL | only registered/approved SP receiver |
| InResponseTo | match outstanding SP transaction when required |
| Issuer | expected IdP entity ID from verified metadata |
| Signature | verify correct response/assertion using trusted keys and profile constraints |
| NameID and format | map agreed durable identity |
| SubjectConfirmationData | recipient, lifetime and correlation |
| Conditions/AudienceRestriction | intended SP, valid time, other restrictions |
| AuthnContext | actual authentication method evidence when required |
| RelayState | opaque app transaction/return reference; validate it, never unrestricted redirect |

HTTP Redirect typically transports an encoded compressed request, with optional signature according to binding. HTTP POST transports encoded XML in form body, including signed response where applicable. Artifact binding exchanges a reference followed by back-channel resolution; note WID limitations. Encoding is not security; logs must avoid complete SAMLResponse, SAMLRequest and cookies.

## 3. Metadata exchange

SP metadata EntityDescriptor commonly contains SPSSODescriptor, AssertionConsumerService with Binding/Location/index, NameID formats, KeyDescriptor for public signing/encryption keys and possible logout endpoints. AD FS metadata describes IdP entity ID, endpoints, signing keys and applicable role descriptors. Validate origin, integrity and exact expected identifiers/public fingerprints before importing metadata, including file-based imports.

```powershell
$uri = 'https://fs.lab.example/FederationMetadata/2007-06/FederationMetadata.xml'
$doc = Invoke-WebRequest -Uri $uri -UseBasicParsing -ErrorAction Stop
# Parse metadata XML locally; do not parse real user responses with this method.
[xml]$meta = $doc.Content
$meta.DocumentElement.GetAttribute('entityID')
$ns = New-Object System.Xml.XmlNamespaceManager($meta.NameTable)
$ns.AddNamespace('md','urn:oasis:names:tc:SAML:2.0:metadata')
$meta.SelectNodes('//md:IDPSSODescriptor/md:SingleSignOnService',$ns) |
    ForEach-Object { [pscustomobject]@{Binding=$_.Binding;Location=$_.Location} }
$meta.SelectNodes('//md:KeyDescriptor',$ns) | Select-Object use
```

Federation metadata can contain multiple role descriptors and keys, and actual entity ID may use http scheme even though connections use HTTPS. Do not rewrite issuer strings. Metadata refresh changes trust material; automatic update only from verified owner-controlled URL, monitor new keys/config changes. Confirm partner refresh behavior before rotating.

## 4. Create one narrow SAML relying-party trust

Before app config, create dedicated lab group GG-Lab-FinanceReaders containing only authorized Priya (ADUC or approved New-ADGroup/Add-ADGroupMember in lab OU); keep unauthorized test account separate. Refresh user membership as documented. The application should also enforce role/permission independently. Name Lab-Finance-App, use actual metadata not example URL.

1. On APP01's installed SAML app obtain SP entityID, HTTPS ACS URL, binding, request signing policy, required NameID format, exact claim mapping and any encryption public cert. Verify the server TLS name and protect private keys.
2. AD FS Management → Relying Party Trusts → Add Relying Party Trust → Claims aware → import reviewed metadata from file or validated owner URL. If manually configured, specify SAML 2.0 WebSSO protocol and exact ACS, identifiers, optional signature/encryption certs as applicable.
3. Choose access control policy that permits only authorized test group. If using a parameterized built-in policy, inspect its actual name and group parameter in GUI, not "Permit everyone". The wizard supports choosing an access policy later; while preparing, prevent public/unauthorized access and keep trust disabled until approved.
4. Edit Claim Issuance Policy → Send LDAP Attributes as Claims, or custom rule in [13.05](claims-authentication-policy.md), to release only the agreed subject identifier and necessary claim(s).
5. On SP import verified AD FS federation metadata, enforce signature validation and expected exact issuer, audience, ACS destination, request correlation, lifetime, replay protection, proper NameID and role mapping. Select SP's supported signature signing algorithm, generally SHA-256 compatible; don't allow SHA-1 merely to test an old app.
6. Test user and group, then one unauthorized user and inspect both AD FS and SP event.

### 4.1 PowerShell: import disabled, inspect, apply policy, enable

On authorized AD FS management node (WID primary for writes). Download/copy verified SP metadata from the real application to a private file, not a guessed document. Do not import unreviewed remote file.

```powershell
$name = 'Lab-Finance-App'
$metaPath = 'C:\ADFS-Lab\finance-sp-metadata.xml'
Get-Command Add-AdfsRelyingPartyTrust -Syntax
if (Get-AdfsRelyingPartyTrust -Name $name -ErrorAction SilentlyContinue) { throw 'Existing RP; do not overwrite' }
if (-not (Test-Path -LiteralPath $metaPath -PathType Leaf)) { throw 'Verified SP metadata required' }
# -Enabled parameter is supported by installed version; check syntax above.
Add-AdfsRelyingPartyTrust -Name $name -MetadataFile $metaPath -Enabled $false
Get-AdfsRelyingPartyTrust -Name $name |
    Select-Object Name,Identifier,Enabled,AccessControlPolicyName,SamlEndpoints,WSFedEndpoint
Get-AdfsAccessControlPolicy | Select-Object Name,Identifier
```

In Management UI configure correct access policy, claim rules and exact trust settings; require review of metadata and approved test group. Then enable only this configured RP via Enable-AdfsRelyingPartyTrust -TargetName $name or UI, after app-side validation. If no supported parameter combination for your build, use wizard with planned disabled trust. For ongoing changes use Set-AdfsRelyingPartyTrust, not remove/add. Record baseline identifier, endpoints, policy, monitoring/auto-update, signing algorithm and issuance rules before changes. Never bulk-enable all relying parties.

### 4.2 Manual endpoint construction reference

New-AdfsSamlEndpoint can create a typed endpoint object for configuration by supported commands. Example for *actual* app HTTPS ACS using verified endpoint (substitute actual URL, verify syntax):

```powershell
Get-Command New-AdfsSamlEndpoint -Syntax
$acs = 'https://app01.lab.example/saml/acs'
$endpoint = New-AdfsSamlEndpoint -Binding POST -Protocol SAMLAssertionConsumer -Uri $acs -Index 0 -IsDefault $true
$endpoint | Format-List
```

This object creation doesn't register anything. Only apply during reviewed trust creation or change; it can replace existing endpoints if used incorrectly. A guessed ACS is not a deployed SP.

## 5. Claim provider trust and federation broker

AD FS has the built-in Active Directory claims provider. A separate partner IdP can supply assertions to AD FS under a claims provider trust. Do not change AD provider globally when setting up one RP. In AD FS Management → Claims Provider Trusts → Add Claims Provider Trust, import verified partner metadata, configure acceptance transformations and signing/key policy. Restrict allowed RPs and identity provider selection by approved trust policy. Do not trust arbitrary incoming role/group values; transform or reject based on original issuer.

```mermaid
sequenceDiagram
  participant U as Browser
  participant A as Finance RP
  participant F as LAB AD FS trust broker
  participant P as External partner IdP in lab
  U->>A: Protected resource
  A-->>U: Redirect to LAB AD FS
  U->>F: Federation request
  F-->>U: Redirect to selected approved CP
  U->>P: Authentication
  P-->>U: Signed token for LAB AD FS
  U->>F: Present upstream token
  F->>F: Verify incoming trust, transform claims and authorize
  F-->>U: Separate token for Finance RP
  U->>A: Present new token
```

On farm inspect read-only:

```powershell
Get-AdfsClaimsProviderTrust | Select-Object Name,Identifier,Enabled,AcceptanceTransformRules
Get-AdfsRelyingPartyTrust -Name 'Lab-Finance-App' |
    Select-Object Name,ClaimsProviderName,Identifier,AccessControlPolicyName
```

If practicing broker mode requires a second isolated actual IdP, don't pretend that adding a placeholder trust generates partner tokens. Restrict and independently validate partner acceptance, issuer, audience, signature, expiry, replay and application policy. Test local AD path separately. A DNS string isn't a trust. SAML artifact resolution and certain token replay detection capabilities may require SQL; see 13.02.

## 6. WS-Federation (browser) vs WS-Trust (active SOAP)

WS-Federation passive sign-in uses browser parameters such as wa=wsignin1.0, wtrealm (registered RP identifier), wreply (approved return endpoint), wctx (opaque transaction context). The browser returns a token response, typically wresult, to RP. Apply exact reply endpoint validation and state handling. wctx is not an authorization claim. Some deployments reuse /adfs/ls/ for SAML-P and WS-Fed; the protocol is determined by message, not port/path alone.

WS-Trust active clients send SOAP RequestSecurityToken (RST) to supported STS endpoint; response RSTR carries requested protected token as appropriate to profile and authentication type. It can use username/password, Windows transport, certificate or other supported bindings. A WS-Trust endpoint is not an OAuth /token endpoint and may not support modern interactive MFA. Do not enable legacy WS-Trust or username-mixed paths to solve a browser SSO problem. Confirm exact client requirements and secure supported protocols.

```mermaid
flowchart LR
  B["Browser"] -->|"WS-Fed realm and reply"| F["AD FS /adfs/ls/"]
  F -->|"Browser carries response"| R["WS-Fed RP"]
  C["Approved active client"] -->|"WS-Trust RST SOAP"| T["Selected WS-Trust endpoint"]
  T -->|"RSTR under supported binding"| C
```

```powershell
Get-AdfsEndpoint | Where-Object { $_.AddressPath -match '/adfs/(ls|services/trust)' } |
    Select-Object AddressPath,Protocol,Enabled,Proxy
```

For a legacy WS-Fed application use actual realm, approved HTTPS reply, issuer, signature and claim settings in a dedicated relying party trust, test one eligible and one denied user. For active WS-Trust clients inventory real application version, supported binding, endpoint and policy; no credential-bearing SOAP snippets or unsupported direct login against a real environment.

## 7. Validate app acceptance, not only federation issuance

On CL01 sign out of the test application and use fresh browser profile for one test. Observe redirect host, status code and timing only. Record expected subject, app resource, authorization and source login evidence. Run unauthorized account using normal application path, distinguish 1201 denial or app-side denial after token success. Confirm actual app logs record issuer/audience and validation reason without full token content. Logout from app and federation as supported, compare remaining sessions.

| Failure | First checks |
|---|---|
| Redirect loops | wrong realm/issuer, cookie state, SP session, WAP hostname and TLS |
| AD FS rejects trust | SP entity ID, configured endpoint, request signing, app enabled |
| App rejects token | signing key/metadata, audience, issuer, destination, InResponseTo, time |
| User accepted but app denies operation | missing role or actual app authorization, not necessarily login failure |
| SSO no fresh validation | existing AD FS session, expected under policy |
| Partner IdP path differs | CP selection, acceptance rules, original issuer, separate trust |

## References

- [SAML interoperability](https://learn.microsoft.com/en-us/windows-server/identity/ad-fs/operations/improved-interoperability-with-saml-2.0)
- [Add-AdfsRelyingPartyTrust](https://learn.microsoft.com/en-us/powershell/module/adfs/add-adfsrelyingpartytrust)
- [New-AdfsSamlEndpoint](https://learn.microsoft.com/en-us/powershell/module/adfs/new-adfssamlendpoint)
- [OASIS SAML specifications](https://www.oasis-open.org/standard/saml/)
- [WS-Federation specification](https://docs.oasis-open.org/wsfed/federation/v1.2/ws-federation.html)

[13.04 OAuth and OpenID Connect →](oauth-oidc-appgroups.md)
