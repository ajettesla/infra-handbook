# 13.04 OAuth 2.0, OpenID Connect and application groups

[13.03 SAML and WS-Fed](saml-wsfed-trusts.md) · [Chapter 13](ad-fs-complete.md) · [13.05 Claims and authentication policies](claims-authentication-policy.md)

**Lab:** Windows Server 2022/2025, existing farm, disposable confidential web client and API. On-premises only. Live application tests pending.

## 1. OAuth and OIDC are different

OAuth 2.0 delegates access to a resource. OpenID Connect (OIDC) adds a standard identity layer on top of OAuth. An OAuth access token by itself is not proof of the end user's identity to an arbitrary application.

| Role | Example | Responsibility |
|---|---|---|
| Resource owner | Priya | Authorizes access through applicable policy |
| User agent | Browser | Carries redirects; not a secure token validator |
| Authorization server / OpenID provider | AD FS | Authenticates, applies policy, issues tokens |
| Client | Finance web application | Requests authorization; consumes ID token |
| Resource server | Finance API | Accepts valid access tokens intended for this API |

A client registration identifies an application, not an AD account. A resource identifier identifies a protected API. An application group can contain native clients, server applications and Web APIs; each has different settings.

## 2. Which token goes where?

| Artifact | Recipient | What is checked |
|---|---|---|
| Authorization code | Client | Short-lived, single-use, bound to client, redirect URI and PKCE where used |
| ID token | OIDC client | Issuer, audience = client ID, signature, expiration, nonce if requested |
| Access token | API | Issuer, audience = API, signature or applicable validation mechanism, expiration, permissions |
| Refresh token | Client | Protected storage; exchange at token endpoint, never send to API |
| Session cookie | App or AD FS | Local session state, not interchangeable with tokens |

A JWT (JSON Web Token) commonly has three base64url-encoded segments: header, payload and signature. Encoding is not encryption. A signing key proves integrity and origin, but a valid signature does not enforce audience or access. Never put tokens in logs or submit production tokens to online decoders.

## 3. Authorization code flow with PKCE

PKCE (Proof Key for Code Exchange) binds the authorization request to the client redeeming the code. The client generates a random verifier, computes its SHA-256 challenge encoded with base64url, sends the challenge, and keeps the original verifier for redemption.

```mermaid
sequenceDiagram
    participant B as Browser
    participant C as Finance web client
    participant F as AD FS
    participant D as AD DS
    participant A as Finance API
    B->>C: Open finance app
    C-->>B: Redirect with client ID, state, nonce and challenge
    B->>F: GET authorization endpoint
    F->>D: Authenticate or resolve directory identity
    F-->>B: Redirect with code and state
    B->>C: Registered callback
    C->>C: Validate state
    C->>F: POST code, verifier and client authentication
    F-->>C: ID token and access token if granted
    C->>C: Validate ID token and establish session
    C->>A: HTTPS request with access token
    A->>A: Validate token and enforce permission
    A-->>C: Result or access denied
```

- **state** binds the response to the original request and helps prevent request forgery.
- **nonce** binds an ID token to its original authentication request.
- **redirect_uri** is the exact registered callback; avoid wildcard or arbitrary redirects.
- Public clients cannot protect shared secrets; confidential clients can use approved client authentication. Keep secrets server-side.
- AD FS uses a resource parameter in supported OAuth scenarios to target the API; do not assume another provider's scope syntax works.
- Authorization code + PKCE is supported by AD FS 2019 and later. Verify farm version and use a maintained client library.

## 4. Endpoints and grants

From a management workstation inspect discovery without obtaining a user token.

```powershell
$fs = 'fs.lab.example'
$d = Invoke-RestMethod "https://$fs/adfs/.well-known/openid-configuration"
$d | Select-Object issuer, authorization_endpoint, token_endpoint,
    jwks_uri, end_session_endpoint, grant_types_supported,
    response_types_supported, scopes_supported, code_challenge_methods_supported
(Invoke-RestMethod $d.jwks_uri).keys | Select-Object kid,kty,use,alg
Get-Command -Module ADFS *Adfs*Application*, *Adfs*Scope*
Get-AdfsEndpoint | Where-Object { $_.FullUrl -match 'oauth|openid' } |
    Select-Object FullUrl,Enabled,Proxy
```

Discovery provides exact endpoint URLs and issuer. JWKS (JSON Web Key Set) contains public signing keys. The token header's kid (key ID) is only a selection hint. Trust discovery from configured HTTPS authority, not URLs supplied by an untrusted token.

| Authorization request parameter | Example |
|---|---|
| client_id | Registered Finance web client GUID |
| response_type | code |
| redirect_uri | https://app01.lab.example:8443/signin-oidc |
| scope | openid, plus approved scopes |
| resource | https://api.lab.example/finance |
| state / nonce | Random per request |
| code_challenge / code_challenge_method | Derived from verifier / S256 |

The token request is a form-encoded POST with grant_type=authorization_code, code, client_id, redirect_uri, code_verifier where applicable and configured client authentication. Let a maintained library perform the exchange; do not collect passwords or tokens in a diagnostic script.

| Grant | Use |
|---|---|
| Authorization code + PKCE | Interactive user sign-in |
| Client credentials | Service-to-service confidential client, no human user |
| Refresh token | Continue authorized session if allowed |
| Specialized grants | Only if the farm supports them and the application requires them |
| Implicit / password credentials | Legacy compatibility; avoid for new designs |

## 5. Register the client and API

Before enabling the application, create the restricted access policy described in 13.05 and enable auditing in 13.07. Read forward for these prerequisites, then return to this exercise.

In AD FS Management select **Application Groups → Add Application Group → Server application accessing a Web API** (verify the installed template).

1. Name the group Lab-Finance-OIDC. Copy the generated client identifier; enter the actual HTTPS callback, e.g. https://app01.lab.example:8443/signin-oidc.
2. Generate the required client authentication credential and transfer directly to a protected client secret store. Never copy it into logs, Git or screenshots.
3. Set Web API identifier to https://api.lab.example/finance. The identifier may differ from the real endpoint URL; client and API must agree.
4. Select the limited access control policy created in [13.05](claims-authentication-policy.md); review claim issuance and approve only necessary scopes.
5. Finish and confirm the client ID, API ID, exact redirect URI and authorized grants.

```powershell
Get-AdfsApplicationGroup -Name 'Lab-Finance-OIDC' | Format-List
Get-AdfsServerApplication | Select-Object Name,Identifier,RedirectUri
Get-AdfsNativeClientApplication | Select-Object Name,Identifier,RedirectUri
Get-AdfsWebApiApplication | Select-Object Name,Identifier,AccessControlPolicyName
Get-AdfsApplicationPermission | Format-List
Get-AdfsScopeDescription | Select-Object Name,Description
Get-Help New-AdfsApplicationGroup -Full
Get-Help Add-AdfsServerApplication -Full
Get-Help Add-AdfsWebApiApplication -Full
Get-Help Grant-AdfsApplicationPermission -Full
```

For automation the creation sequence is New-AdfsApplicationGroup, Add-AdfsServerApplication (or Add-AdfsNativeClientApplication), Add-AdfsWebApiApplication, Grant-AdfsApplicationPermission. The latter links ClientRoleIdentifier to ServerRoleIdentifier using ScopeNames. Inspect parameter sets, use unique explicit IDs, protect generated secret output, and confirm existing permission state before changing anything. Client credentials cannot be reconstructed from ordinary inventory exports.

### 5.1 PowerShell alternative: native client with PKCE

This is a *separate* lab registration for a real public/native client supporting AD FS and PKCE, not a confidential web app with its secret removed. Use the native application's actual registered callback, a distinct API identifier, and the same pre-created restricted policy. Start disabled, stop on any error and inspect before enabling. Run only on a disposable federation farm.

```powershell
$ErrorActionPreference = 'Stop'
$groupId = [guid]::NewGuid().Guid
$clientId = [guid]::NewGuid().Guid
$apiId = 'https://api.lab.example/native-finance'
$callback = Read-Host 'Exact callback supported by the lab native client'
if (-not (Get-AdfsAccessControlPolicy -Name 'Lab-Finance-Readers')) { throw 'Create the dedicated policy first' }
if (Get-AdfsWebApiApplication | Where-Object { $_.Identifier -contains $apiId }) { throw 'API ID already exists' }
if (Get-AdfsApplicationGroup | Where-Object { $_.Name -eq 'Lab-Finance-Native' }) { throw 'Group already exists' }
Get-AdfsScopeDescription | Select-Object Name
# Confirm openid is present and required; client and resource are distinct.
New-AdfsApplicationGroup -Name 'Lab-Finance-Native' -ApplicationGroupIdentifier $groupId -Disabled
Add-AdfsNativeClientApplication -ApplicationGroupIdentifier $groupId -Name 'Lab native client' -Identifier $clientId -RedirectUri $callback
Add-AdfsWebApiApplication -ApplicationGroupIdentifier $groupId -Name 'Lab native API' -Identifier $apiId -AccessControlPolicyName 'Lab-Finance-Readers'
Grant-AdfsApplicationPermission -ClientRoleIdentifier $clientId -ServerRoleIdentifier $apiId -ScopeNames 'openid'
Get-AdfsApplicationGroup -Name 'Lab-Finance-Native'
Get-AdfsApplicationPermission | Where-Object { $_.ClientRoleIdentifier -eq $clientId }
[pscustomobject]@{ GroupId=$groupId; ClientId=$clientId; Resource=$apiId; Callback=$callback }
```

After verifying configuration in the administration console and on the compatible client, enable only this group:

```powershell
Enable-AdfsApplicationGroup -TargetApplicationGroupIdentifier $groupId
```

For a confidential client, use Add-AdfsServerApplication with the exact redirect URI and documented client authentication options (GenerateClientSecret or configured signing certificate/JWKS as appropriate). Generating a secret changes state and can return sensitive output; use the GUI procedure above unless automation already has an approved secure secret handoff. Roll back this isolated native group by disabling it with Disable-AdfsApplicationGroup -TargetApplicationGroupIdentifier and removing it only after confirming no dependent client/API. Avoid using AllowAllRegisteredClients.

## 6. Connect a test application

Use a disposable ASP.NET Core or other supported web app with maintained OIDC middleware. These are integration settings, not a complete application project.

| Setting | Value |
|---|---|
| Authority | https://fs.lab.example/adfs |
| ClientId | Server application ID |
| ClientSecret | Protected secret store |
| ResponseType | code |
| UsePkce | true |
| CallbackPath | /signin-oidc, exact registered callback |
| Scope | openid and only needed scopes |
| Resource | Finance API identifier when requesting API access |
| RequireHttpsMetadata | true |
| Validate issuer, audience, lifetime, signature | true; trusted discovery and keys |
| Session | Secure, HttpOnly cookies with appropriate framework SameSite settings |

Use TLS for app01.lab.example (Chapter 12). In ASP.NET Core use AddAuthentication, AddCookie, AddOpenIdConnect, UseAuthentication, UseAuthorization and RequireAuthorization on the protected route. Use the framework protocol-message API to attach resource when needed. The API uses separate JWT bearer middleware checking the API audience, issuer, lifetime, signature and permissions; reject ID tokens. The test app should show success or a permitted stable identifier, never raw tokens.

## 7. Trace and troubleshoot

Enable [13.07 auditing](federation-audit-security.md) first. Use fresh browser sessions for two authorized lab test identities (one outside the permitted group).

| Test | Expected |
|---|---|
| Open app | Redirect to AD FS and registered callback |
| Permitted user | Client validates ID token, API succeeds only with valid permission |
| User outside allowed group | No unauthorized access; distinguish AD FS and API denial |
| Wrong callback in isolated config | Rejected before code delivered |
| ID token sent to API using controlled test harness | API rejects |
| Metadata key refresh after planned rollover | Supported middleware accepts new trusted key |

Record timestamps, hosts, HTTP status and correlation identifiers, not tokens. A 1200 event does not prove the app or API accepted a token. For invalid_client inspect client ID/type/credential; invalid_grant check code reuse, callback, verifier and time; issuer/audience/signature errors check discovery, intended consumer, signing key refresh and clock. Never disable validation to pass a test.

## References

- [AD FS OAuth and OIDC concepts](https://learn.microsoft.com/en-us/windows-server/identity/ad-fs/overview/ad-fs-open-id-connect-oauth-concepts)
- [AD FS OAuth flows](https://learn.microsoft.com/en-us/windows-server/identity/ad-fs/overview/ad-fs-open-id-connect-oauth-flows-scenarios)
- [AD FS PowerShell](https://learn.microsoft.com/en-us/powershell/module/adfs/)
- [OAuth security best current practice](https://www.rfc-editor.org/rfc/rfc9700.html)
- [ASP.NET Core OIDC client](https://learn.microsoft.com/en-us/aspnet/core/security/authentication/configure-oidc-web-authentication)

[13.05 Claims rules and authentication policies →](claims-authentication-policy.md)
