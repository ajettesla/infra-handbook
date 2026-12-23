# AD FS and application sign-in

[Federation](14-protocols-and-operations.md) · [AD FS audit controls](../../logging/docs/00-index.md#66-ad-fs-sign-in-and-token-auditing)

**[Set up AD FS auditing](../../logging/docs/00-index.md#66-ad-fs-sign-in-and-token-auditing)** to check the service right, Windows policy, service settings, 1200–1207, 364 and the proxy.

> **Status:** draft · **Last tested:** pending Windows lab · **Applies to:** Windows Server 2022 and Windows 11

## Goal

Trace federation from an application request through credential validation and token issuance.

## Prerequisites

- A domain member with a trusted TLS certificate and a test application for end-to-end verification.
- [Windows lab overview](../../overview/docs/00-index.md) and [Certificates and AD CS](../../certificates/docs/12-certificate-services.md).

## Steps

Active Directory Domain Services stores accounts and supports Windows authentication. Active Directory Federation Services (AD FS) accepts authentication, applies rules and issues signed identity information to a trusted application. The application need not receive Priya's AD password or query a DC. The application still owns its final access decision.

### 1. Trace a browser sign-in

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

### 2. Prepare one isolated federation server

Use a dedicated domain member ADFS01 and a supported AD FS version. Confirm DNS, time, domain health and recovery access. Use a private test application, no public exposure. Additional farm servers share configuration. Windows Internal Database (WID) is suitable for the small exercise. SQL Server changes availability and maintenance requirements.

| Dependency | Lab check |
|---|---|
| Name | Create DNS A record `fs.lab.example` → 10.10.10.40. Keep the service name distinct from ADFS01's own computer name. |
| TLS | Obtain a machine certificate for the service FQDN [complete DNS name], with server authentication purpose, private key and client trust. Check SAN and chain from CL01. |
| Service identity | Use a supported gMSA authorized for the farm computers. Prepare KDS as in [Accounts](../../accounts/docs/05-accounts-and-permissions.md). Check local service rights and key access. |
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

#### Connect the test application

In AD FS Management → Relying Party Trusts → Add Relying Party Trust → Claims aware. Import reviewed metadata from the lab application. If entering manually, use its exact identifier and HTTPS ACS URL. Verify the expected signing certificate or encryption settings out of band with the application configuration. Give access to a small test group through the appropriate access control policy. In Edit Claim Issuance Policy map only a mutually agreed identifier from AD to the application's required claim, such as a UPN mapped to a specified Name ID format. Decide how changes to that identifier will affect account linking.

Configure the application to trust AD FS using the correct issuer and public signing certificate from verified metadata. The exact application screen and reply URL are application-specific. For OIDC use an Application Group with an appropriate client type, precise redirect URI and allowed resources. A SAML relying party configuration is not interchangeable with an OIDC application. If no application is available, stop at metadata verification and audit configuration. Leave end-to-end token issuance marked untested.

### 3. Enable and prove security auditing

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

#### Troubleshooting order

If there are no records, confirm the node that actually handled the request, time zone, cached session, effective user right, Application Generated policy and farm settings. For detailed diagnostics use Event Viewer → View → Show Analytic and Debug Logs → AD FS Tracing → Debug. Enable only for a short controlled reproduction, stop, export and restore. WCF and identity framework message tracing requires additional product configuration and can expose sensitive request data. Avoid routine collection of full messages.

For external access, a WAP server in a separate network terminates the external connection and maintains a proxy trust with the federation service. External DNS normally points to the proxy or edge load balancer. Internal proxy resolution must reach the farm rather than loop back. Verify certificate names, time, proxy trust, published endpoints, WAP Admin events and Extranet Smart Lockout policy separately.

### 4. Certificate changes and detection design

TLS certificates secure the web connection. Token-signing keys prove the issuer to relying parties. Token-decrypting keys let AD FS read encrypted tokens addressed to it. Track these by use and thumbprint. When a signing certificate rolls over, relying applications must trust the new public key before the old one retires. Confirm automatic metadata refresh or arrange manual partner updates. A renewed TLS certificate alone does not rotate the signing key.

For a repeated-failure rule count distinct verified requests, then group normalized user and trustworthy source in a defined interval. Test missing IP, proxies, retries and wrong endpoint. For suspected forged federation, compare RP acceptance with available issuance, signing-key access and trust changes. Missing AD FS events, 4662 plus 4624 or a single certificate event cannot prove forged tokens. Check retention, clocks, identifiers, collection loss and all farm nodes first.

## Verify

Compare AD FS audit events, the service node and the relying application's acceptance of the token.

## Troubleshooting

| Symptom | Likely cause | Fix |
|---|---|---|
| 1203 absent | Sign-in reused a session or failed later | Identify the handling node and whether a fresh credential check occurred. |
| Metadata works but sign-in fails | Relying party settings differ | Compare the issuer, audience, reply URL and signing certificate. |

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
