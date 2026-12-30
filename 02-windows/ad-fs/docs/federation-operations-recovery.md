# 13.08 AD FS operations, certificate rollover, backup and recovery

[13.07 Audit and SIEM](federation-audit-security.md) · [Chapter 13](ad-fs-complete.md) · [14 Remote management](../../remote-management/docs/remote-management.md)

**Lab:** isolated AD FS farm and test application. A real rollover or restore can break all sign-ins; practice only with disposable environments and explicit recovery plan. Live Windows validation pending.

## 1. Inventory the trust dependencies

```mermaid
flowchart TD
    S["Federation service"] --> T["TLS certificate and private key on listeners"]
    S --> SC["Service communications certificate"]
    S --> K["Signing and decrypting certificates"]
    S --> D["WID or SQL database"]
    S --> A["AD service identity and DKM"]
    S --> P["WAP trust and TLS"]
    K --> M["Published public metadata"]
    M --> R["Each relying party's trusted signing keys"]
    S --> O["Authentication / claims policy"]
    R --> APP["Application token validation"]
```

| Certificate | What it protects | Consumers |
|---|---|---|
| TLS/SSL | HTTPS server identity and transport | Browser, WAP, application connections |
| Service communications | Configured federation communication certificate; distinct setting from TLS binding | Applicable service/partner communication |
| Token signing | Cryptographic signature on tokens | Relying party / application validates with public key |
| Token decrypting | Decrypts incoming encrypted assertions/tokens where used | Partner uses public encryption key |
| WAP proxy trust | WAP relationship with federation service | AD FS; distinct from WAP listener TLS |
| RP encryption certificate | Allows AD FS to encrypt applicable outgoing assertions to RP | Application decrypts with its own private key |

Do not use a TLS certificate as a replacement for the automatic signing certificate without understanding protocol and supported configuration. Renewing TLS and changing the service communications certificate are separate operations. Partner apps only need appropriate public keys/metadata, never AD FS private signing keys.

```powershell
Get-AdfsCertificate | ForEach-Object {
    [pscustomobject]@{
        Type = $_.CertificateType
        Primary = $_.IsPrimary
        Thumbprint = $_.Thumbprint
        Expires = $_.Certificate.NotAfter
    }
}
Get-AdfsSslCertificate
Get-AdfsProperties | Select-Object HostName,AutoCertificateRollover,
    CertificateDuration,CertificateGenerationThreshold,
    CertificatePromotionThreshold,CertificateCriticalThreshold
Get-AdfsRelyingPartyTrust | Select-Object Name,Enabled,Identifier,MetadataUrl,
    MonitoringEnabled,AutoUpdateEnabled,AccessControlPolicyName
```

Inventory RP owner, environment, identifier, endpoints, claims, MFA/access control, metadata refresh mechanism and evidence of acceptance; protect this inventory. Automated monitoring of a metadata URL is not a guarantee every relying party consumes the new AD FS metadata.

## 2. TLS renewal: controlled sequence

1. Inventory bindings on all federation and WAP nodes. Determine required names including applicable certauth hostname, expiry, algorithm, chain, key access and all independent certificates.
2. Obtain approved replacement certificate meeting Chapter 12 requirements, deploy to required LocalMachine\My stores with usable private key, verify chain and revocation from actual clients. Preserve old cert and approved rollback route.
3. Read the cmdlet help for the installed farm. In supported modern multi-node farms the primary Set-AdfsSslCertificate operation updates nodes under documented remote PowerShell conditions (including appropriate management access); do not assume it succeeded everywhere.
4. Update WAP SSL bindings as documented on every proxy. If explicitly required, change Service-Communications separately. Verify per node and actual external/internal paths.

```powershell
# Read-only first
Get-AdfsSslCertificate
netsh http show sslcert
Get-ChildItem Cert:\LocalMachine\My |
    Select-Object Subject,DnsNameList,Thumbprint,NotAfter,HasPrivateKey
Get-Help Set-AdfsSslCertificate -Full
Get-Help Set-AdfsCertificate -Full

# Only in an approved lab maintenance window after prechecks:
$thumb = Read-Host 'Verified replacement TLS thumbprint'
Set-AdfsSslCertificate -Thumbprint $thumb
Get-AdfsSslCertificate

# On each WAP node after replacement cert installation:
Get-Help Set-WebApplicationProxySslCertificate -Full
Set-WebApplicationProxySslCertificate -Thumbprint $thumb
Get-WebApplicationProxySslCertificate
```

If the configured service communications certificate also needs replacement, use Set-AdfsCertificate -CertificateType Service-Communications -Thumbprint with the approved certificate, after reviewing documented requirements. Do not automatically substitute the TLS certificate. Validate bindings, HTTPS discovery/metadata, WAP trust and successful application tests. Roll back with the old valid certificate using supported procedures if necessary, after ensuring dependencies still accept it. Keep protected keys until the approved retention/recovery plan allows removal.

## 3. Token signing and decryption rollover

AD FS automatic certificate rollover can generate a secondary certificate in advance of expiry and later promote it to primary. Signing certificate public keys must reach relying parties before promotion. Decryption partners may need the replacement public key before encrypting to it.

```mermaid
flowchart LR
    A["Current primary key"] --> B["Create secondary key before expiry"]
    B --> C["Publish public metadata and notify partners"]
    C --> D["Confirm consumers can validate new key"]
    D --> E["Promote new primary at approved time"]
    E --> F["Validate all apps and retain prior key during overlap"]
    F --> G["Retire old key under approved policy"]
```

```powershell
Get-AdfsProperties | Select-Object AutoCertificateRollover,
    CertificateDuration,CertificateGenerationThreshold,CertificatePromotionThreshold
Get-AdfsCertificate -CertificateType Token-Signing
Get-AdfsCertificate -CertificateType Token-Decrypting
Get-Help Update-AdfsCertificate -Full
Get-Help Add-AdfsCertificate -Full
Get-Help Set-AdfsCertificate -Full
# Public metadata and JWKS from a trusted client
$metadata = Invoke-WebRequest 'https://fs.lab.example/FederationMetadata/2007-06/FederationMetadata.xml' -UseBasicParsing
$d = Invoke-RestMethod 'https://fs.lab.example/adfs/.well-known/openid-configuration'
(Invoke-RestMethod $d.jwks_uri).keys | Select-Object kid,kty,use
```

For automatic mode the supported Update-AdfsCertificate -CertificateType Token-Signing can trigger the documented certificate generation/rollover process. It is a farm change, not a read-only inspection. Avoid -Urgent for routine rotation; it can immediately change trust dependencies. For intentionally manually managed certificates, Add-AdfsCertificate and Set-AdfsCertificate with the appropriate type/thumbprint/primary settings are version- and configuration-dependent; follow the documented manual procedure. Do not switch AutoCertificateRollover off merely to force a lab or production test.

Allow sufficient partner key propagation, token lifetimes, clock tolerance and application cache refresh before removing old keys. During suspected compromise, follow incident response may require immediate key replacement and session revocation rather than the ordinary overlap plan. Verify actual partner acceptance and denied invalid token tests, not just metadata presence.

## 4. Daily command reference

| Goal | Native tool / cmdlet |
|---|---|
| Is role installed? | Get-WindowsFeature ADFS-Federation |
| Is service running and under expected identity? | Get-Service adfssrv; Get-CimInstance Win32_Service |
| Farm version and state | Get-AdfsFarmInformation |
| WID role and replication | Get-AdfsSyncProperties |
| Configure WID role in authorized recovery | Set-AdfsSyncProperties |
| Farm settings | Get-AdfsProperties / Set-AdfsProperties |
| RP and claims provider trusts | Get-AdfsRelyingPartyTrust / Get-AdfsClaimsProviderTrust |
| Create/change/remove managed RP | Add-, Set-, Remove-AdfsRelyingPartyTrust |
| Refresh RP metadata when applicable | Update-AdfsRelyingPartyTrust |
| OAuth groups and permissions | Get-AdfsApplicationGroup / Get-AdfsApplicationPermission |
| Authentication and policy | Get-AdfsGlobalAuthenticationPolicy / Get-AdfsAccessControlPolicy |
| Claims and attribute store | Get-AdfsClaimDescription / Get-AdfsAttributeStore |
| Endpoints and proxy exposure | Get-AdfsEndpoint / Set-AdfsEndpoint |
| Signing/decryption certificate | Get-AdfsCertificate / Update-AdfsCertificate |
| TLS binding | Get-AdfsSslCertificate / Set-AdfsSslCertificate |
| WAP inventory | Get-WebApplicationProxyConfiguration / Get-WebApplicationProxyHealth |
| WAP published applications | Get-WebApplicationProxyApplication |
| WAP TLS renewal | Set-WebApplicationProxySslCertificate |
| Service / listener owners | Get-NetTCPConnection; netsh http show servicestate; netsh http show sslcert |
| DNS/TLS/authentication path | Resolve-DnsName; Test-NetConnection; Invoke-WebRequest; klist; w32tm |
| Audit and evidence | auditpol /get; Get-WinEvent |

Discover installed command options rather than assuming every command exists in a particular release:

```powershell
Get-Module -ListAvailable ADFS,WebApplicationProxy
Get-Command -Module ADFS | Sort-Object Name | Select-Object Name
Get-Command Set-AdfsRelyingPartyTrust -Syntax
Get-Help Set-AdfsRelyingPartyTrust -Full
```

Command inventory is not an instruction to execute every verb. Most Set/Add/Remove cmdlets change the farm; confirm scope, authorization, prerequisites, expected state and rollback first.

## 5. Repeatable read-only health snapshot

From the role host run [Get-AdfsHealthSnapshot.ps1](../scripts/Get-AdfsHealthSnapshot.ps1) in an authorized elevated PowerShell session. It returns bounded structured metadata about services, trusts/endpoints, certificates and selected recent event headers without retrieving private keys or token contents.

```powershell
# From repository root, on federation server:
.\02-windows\ad-fs\scripts\Get-AdfsHealthSnapshot.ps1 -Role Federation -Minutes 30 -MaxRows 50
# On WAP:
.\02-windows\ad-fs\scripts\Get-AdfsHealthSnapshot.ps1 -Role Proxy -Minutes 30 -MaxRows 50
```

Capture results into an approved protected admin directory using ConvertTo-Json -Depth 6 and Set-Content if persistent records are required. Treat hostnames and trust names as confidential infrastructure data. Use an approved existing monitoring identity with least privileges; see [Task Scheduler](../../scheduled-tasks/docs/scheduled-tasks-complete.md) for registering a time-triggered task with bounded retention and no embedded credentials. A query failure is not healthy; no events within the time window is a separate state. For full assurance use a real synthetic approved app sign-in, not just this script.

## 6. Backups and recovery

| Component | Recovery dependency |
|---|---|
| WID or SQL configuration | Supported farm backup or SQL backup/restore procedure |
| AD FS encryption/key material and DKM | Protected AD/AD FS backup according to supported tool and topology |
| Service identity | AD availability, SPNs, rights and gMSA settings |
| Certificates with required private keys | Protected supported certificate backup/provider recovery |
| Custom MFA/provider binaries and config | Exact supported versions and secured recovery files |
| Trust and application settings | RP owners, redirect URLs, metadata refresh/verification |
| WAP and network | WAP trust establishment, DNS, load balancer and firewall configuration |

Microsoft AD FS Rapid Restore is a separate tool, not an installed default AD FS cmdlet. For supported versions/topologies, obtain the approved tool from Microsoft's documented location, install it, and use Get-Help Backup-ADFS -Full and Get-Help Restore-ADFS -Full for its exact parameter sets. Run backups from the supported farm node (primary for WID where required). Set a protected output location and approved encryption/secret custody; do not include passwords in command lines, transcripts or this repo. SQL HA/backup must be coordinated with database administrators. A redundant federation node is not a protected backup.

```mermaid
flowchart TD
    A["Loss or planned recovery"] --> B["Identify affected farm and backup version"]
    B --> C["Isolated recovery network and supported OS"]
    C --> D["Restore AD identity and protected prerequisites"]
    D --> E["Restore compatible farm configuration and required keys"]
    E --> F["Verify service, time, WID/SQL and actual bindings"]
    F --> G["Verify metadata and each test app"]
    G --> H["Re-establish WAP trust and controlled cutover"]
    H --> I["Monitor event delivery and application decisions"]
```

Restore in isolation with no duplicate live federation service names or competing primaries. Verify backup accessibility, integrity, version compatibility, service account, required private keys and secrets before outage. Re-establish or reconfigure partner trust if restored metadata differs; do not point live DNS at an untested replacement. Backup alone is insufficient: record successful restore evidence and recovery time. Full domain/forest recovery belongs in [Chapter 22](../../recovery/docs/recovery-complete.md).

## 7. Capstone and decommission

Complete the following in order:

- Resolve federation DNS and prove valid TLS; inspect HTTP.sys, service identity and WID/SQL role.
- Trace SAML SP-initiated login and denial, then separate OAuth/OIDC client and API.
- Prove claims and group policy with two lab identities.
- If configured, distinguish internal and WAP external login; drain a disposable node and verify another serves requests.
- Capture source Security 1200–1203 when applicable, Admin diagnostics and app decision; prove SIEM arrival and parsed fields.
- Document certificate expiry, rotation plan, rollback, protected backup and isolated restore.

To retire the lab, remove only dedicated app trusts/groups after confirming no dependencies, then app publishing, proxy, farm nodes and lab DNS/GPO changes according to topology; retain audit evidence. Never delete shared service identities or certificates before checking other dependencies.

## References

- [TLS certificate management](https://learn.microsoft.com/en-us/windows-server/identity/ad-fs/operations/manage-ssl-certificates-ad-fs-wap)
- [Token certificate rollover](https://learn.microsoft.com/en-us/windows-server/identity/ad-fs/operations/configure-ts-td-certs-ad-fs)
- [AD FS Rapid Restore](https://learn.microsoft.com/en-us/windows-server/identity/ad-fs/operations/ad-fs-rapid-restore-tool)
- [AD FS PowerShell reference](https://learn.microsoft.com/en-us/powershell/module/adfs/)
- [WAP PowerShell reference](https://learn.microsoft.com/en-us/powershell/module/webapplicationproxy/)

[Chapter 14 — Remote management →](../../remote-management/docs/remote-management.md)
