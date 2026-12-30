# Active Directory Rights Management Services (AD RMS)

**Chapter 10 · Further study 10.08 — Active Directory and Group Policy**

[Main lesson](active-directory-complete.md) · [Course map](../../overview/docs/overview-complete.md#reading-order) · [← Previous further study](ad-lds.md)

**Implementation project** · on-premises Windows Server member VM · isolated test domain · client compatibility and live test pending

AD RMS protects content beyond the filesystem ACL: it applies rights to encrypted documents that supported applications enforce. This is separate from AD DS authentication, AD FS federation, BitLocker disk encryption, EFS file encryption and SMB permissions. Start with [AD DS](active-directory-complete.md) and [role operations](../../server-roles/docs/roles-operations.md).

## 1. Understand the components

| Component | Responsibility |
|---|---|
| Author / publishing client | Chooses permitted users and usage rights, encrypts content, requests publishing license |
| Root certification cluster | Establishes trust and provides certification/licensing services |
| Rights account certificate (RAC) | Associates a user's identity with rights-management keys |
| Client licensor certificate (CLC) | Supports publishing in compatible client flows |
| Publishing license | Binds protected content and policy, including intended licensing service |
| Use license | Authorizes a recipient and conveys permitted rights and key material |
| Licensing service | Evaluates identities and policy, issues use licenses to entitled users |
| Service connection point (SCP) | Directory discovery of certification service |
| Configuration and logging databases | Cluster configuration, certificates/keys as applicable, request and operation data |
| Rights policy template | Reusable centrally administered set of rights, recipients, validity and conditions |

**Publishing and consuming protected content.**

```mermaid
sequenceDiagram
    participant A as Author client
    participant R as AD RMS services
    participant F as File transport
    participant U as Recipient client
    A->>R: Authenticate and obtain publishing credentials
    R-->>A: Certification or licensing response
    A->>A: Encrypt content and attach publishing license
    A->>F: Save or transfer protected document
    F-->>U: Deliver protected document
    U->>R: Authenticate and request use license
    alt Recipient is entitled
        R-->>U: Use license with granted rights
        U->>U: Decrypt and enforce allowed use
    else Recipient is not entitled
        R-->>U: License denied
    end
```

AD authentication proves who a user is. RMS licensing decides what that user may do with protected content. File ACLs still control access to the file itself. RMS cannot prevent a person photographing a screen or all application-level leakage; rights enforcement depends on a compatible trusted client. An offline cached use license may remain usable until expiry even after a policy change. Do not promise instant revocation of all copies.

## 2. Design and prerequisites

Use RMS01, lab.example domain, an isolated Desktop Experience member server, and two test users Alice and Bob (plus a third denied user if desired). Plan an HTTPS name rms.lab.example and trusted CA-issued server certificate matching that name. Allocate DNS records, port 443 connectivity, controlled CA trust, SQL connectivity if using an external SQL instance, and a supported client application that demonstrably implements **on-premises AD RMS**. Verify server role, edition/build, client and SQL support before proceeding; modern app versions may not support this legacy rights-management workflow. Do not confuse an installed role with a complete supported solution.

```powershell
Get-ComputerInfo | Select WindowsProductName,OsBuildNumber
Get-WindowsFeature | Where-Object Name -like 'ADRMS*' |
    Format-Table DisplayName,Name,InstallState
Resolve-DnsName rms.lab.example
Get-ChildItem Cert:\LocalMachine\My |
    Select Subject,Thumbprint,NotAfter,HasPrivateKey
```

Use a dedicated nonprivileged domain service account assigned according to role prerequisites, not Domain Admin. Store secrets in an approved vault; never add a password to the repository. Set mail attributes for the protected lab users using lab-only values and ensure they match identities expected by the client. A single-server root cluster can use a supported Windows Internal Database choice if offered, whereas a multi-node design needs a supported shared SQL backend and load balancing. Plan supported cluster-key storage and protect its recovery password separately from the database backup.

## 3. Install and configure a root cluster

Run Windows PowerShell 5.1 elevated:

```powershell
Get-WindowsFeature ADRMS
Install-WindowsFeature ADRMS -IncludeManagementTools
Get-WindowsFeature ADRMS,Web-Server
Get-Command -Module ADRMS
```

If role not present or prerequisite check fails, stop and document. Installation adds role binaries and dependencies; configuration creates the working service. Use Server Manager notifications > Perform additional configuration > AD RMS configuration wizard:

1. Choose **Create a new AD RMS root cluster** (not joining or a licensing-only cluster). In a shared existing domain use a separate lab forest instead; registration can change discovery.
2. Select supported database configuration. Record server/instance and backups; a WID lab is not a high-availability design.
3. Enter dedicated service-account credentials securely in wizard; check required SQL permissions and service-account rights, not permanent high privilege.
4. Choose cryptographic mode supported by every participating client (prefer the stronger offered mode; do not downgrade a production cluster to fit obsolete software).
5. Select supported centrally managed cluster-key mechanism. Enter a high-entropy private-key protection password in wizard and preserve recoverable escrow [secure storage for recovery]. Do not put the key/password in logs.
6. Choose dedicated IIS site and HTTPS cluster URL rms.lab.example; select the trusted TLS certificate. URL is a long-lived identity embedded in licensing flows; do not casually rename the service.
7. Name the Server Licensor Certificate (SLC) so inventory can identify the cluster.
8. Register SCP only after confirming the isolated forest has no existing RMS discovery service and the operator is delegated required access. Alternatively leave unregistered and use the supported client explicit discovery method for testing.
9. Review summary carefully and configure. Restart/logoff only if wizard requires it.

The ADRMS PowerShell installation provider exposes a configuration drive for RootCluster, LicensingCluster or JoinCluster. Do not script guessed provider property names or rerun Install-ADRMS on a configured cluster:

```powershell
Import-Module ADRMS
Get-Help Install-ADRMS -Full
Get-PSProvider | Where-Object Name -like '*RMS*'
Get-Command -Module ADRMS
# Inspect actual role provider syntax before writing provisioning automation.
```

The configuration wizard is the canonical implementation path here. If automating, build and validate the provider drive with New-PSDrive and Set-ItemProperty for the exact documented version, protect secret inputs using the supported credential type, review the complete configuration and call Install-ADRMS once. Keep the approved settings (without secrets) in change control.

## 4. Verify each layer

```powershell
Resolve-DnsName rms.lab.example
Test-NetConnection rms.lab.example -Port 443
Import-Module WebAdministration
Get-Website | Select Name,State,Bindings
Get-ChildItem IIS:\AppPools | ForEach-Object { Get-WebAppPoolState -Name $_.Name }
Get-WinEvent -ListLog '*RMS*' -ErrorAction SilentlyContinue |
    Select LogName,RecordCount
```

Open AD RMS console (Server Manager > Tools), confirm configured cluster URL, license/certification settings, SCP registration state and service connection. Inspect IIS binding certificate in IIS Manager. Browse the cluster HTTPS endpoints via supported client/discovery tools and verify trusted TLS. Expected IIS authentication challenge may be normal; a 200 on an arbitrary web page is not a usable RMS license. Check application, IIS and database logs and test with actual RMS-aware application. Check the client service-discovery and domain time; avoid bypassing TLS verification.

## 5. Publish, consume and deny access

Use a compatible test client and create a harmless training document. First save an unprotected copy in a dedicated lab share that all three users may read. In the AD RMS console open Rights Policy Templates, create a lab template with explicit recipient group(s), choose read-only rights for Bob (allow no print/edit if supported), set a sensible test expiration, and distribute the template using the supported client template distribution mechanism. Client UI varies by product and build; verify it displays the on-premises RMS template.

1. Log on as Alice, author the document, choose Restrict Access/Permissions in the RMS-compatible application's protection UI, select template, and save a new protected copy. Verify it visibly shows protection.
2. Sign in on a separate clean client as Bob, copy the protected file locally, open it online and verify read succeeds. Attempt a prohibited edit or print within that app; expected restriction.
3. Sign in as a different user not covered by the rights policy. The share grants read so the user can copy the file, but the client must not obtain permission to open it. This separates SMB authorization from RMS licensing.
4. If testing offline behavior, first acquire a valid use license then disconnect the lab client. Record whether offline open succeeds, expiry and refresh policy. Test only with non-sensitive content.
5. Record time, document name, user, template, client version and request evidence. Do not infer use-license issuance from an IIS access line alone.

## 6. Production architecture and operations

Multiple load-balanced RMS nodes share a configured cluster, keys, supported SQL and stable HTTPS identity. Plan DNS and TLS certificates, SQL resiliency, service account password rotation, database backup, key escrow, templates, client onboarding and endpoint monitoring together. Back up SQL configuration and needed logging/directory data with supported tools, encryption key material and recovery password, service configuration, certificate chain/private key as permitted, deployment notes, rights templates and URL/SCP state. Test restoration in a disconnected recovery forest with compatible clients. Preserve the ability to license previously protected content before decommissioning.

The security boundary is not the web page. Every layer must work: DNS -> TLS -> IIS -> authentication -> service account/SQL -> certification/licensing -> client enforcement. Check IIS status, Windows event logs, SQL errors, AD discovery and client identity independently. If a licensing failure affects only one document, inspect its publishing license/rights template before restarting services. If everybody fails after certificate rollover, compare the DNS name, trust, binding and private-key access.

## 7. Rollback and lifecycle

Remove test templates only after retaining any required evidence; archive the plaintext lab original so cleanup cannot leave only unreadable documents. Do not uninstall a live RMS cluster until all protected content and required recovery keys have been dealt with. In this disposable forest, deregister only the lab SCP using supported AD RMS tools, then decommission the dedicated cluster with the console, remove role if no dependencies, and remove only the lab DNS record/certificate binding. Coordinate account/database cleanup separately. Do not delete the cluster-key backup or SQL database as an automatic uninstall step.

**Acceptance:** role available on actual build; trusted HTTPS; root cluster healthy; Alice publishes; authorized Bob can open but not perform prohibited action; denied user cannot open despite read access to file; backup/recovery tested separately. The role and client behavior require a live isolated lab; this chapter is not a report of successful deployment.

## 8. Inside the publishing and consumption protocol

RMS is application-level data protection. A protected document contains encrypted content and licensing information; it does not contain an unrestricted plaintext content key. The service and client use certificates and licenses for authorized access. The document can travel through SMB, mail or other storage independently of the RMS service. The recipient needs both file access and rights to obtain/use a license.

```mermaid
flowchart LR
    A["Plaintext author document"] --> B["Compatible RMS client creates content key"]
    B --> C["Encrypt content, attach publishing license"]
    C --> D["Protected file in SMB / storage"]
    D --> E["Recipient app"]
    E --> F["HTTPS licensing request to RMS"]
    F --> G{"Approved identity and rights?"}
    G -->|Yes| H["Use license; trusted client decrypts"]
    G -->|No| I["Deny license"]
```

| Certificate/license | Lifecycle difference |
|---|---|
| TLS server certificate | Secures HTTPS identity/transport; renew binding safely |
| Server Licensor Certificate (SLC) | RMS cluster signing/trust identity; long-lived service recovery dependency |
| RAC | Associates authenticated user with RMS key identity |
| CLC | Enables applicable publishing workflows |
| Publishing license | Policy and encrypted key information attached to content |
| Use license | Recipient-specific authorization and crypto material; may be cached |
| Rights template | Reusable rules used for publication, not proof of already-revoked cached licenses |

TLS renewal is not the same as replacing cluster signing keys. Protect configuration and key backup together, including cluster password and supported restore procedure. Certificate expiration, rights license validity, and offline use are distinct clock-dependent conditions.

### 8.1 IIS and service endpoint inspection

AD RMS normally uses web-service paths beneath the configured IIS site (commonly `/_wmcs`). Exact endpoints and authentication settings depend on installation. Do not expose a role or change bindings just to make a browser display a success page.

```powershell
Import-Module WebAdministration
Get-Website | Select Name,State,PhysicalPath,Bindings
Get-WebApplication | Select Path,ApplicationPool,PhysicalPath
Get-WebBinding -Protocol https | Select protocol,bindingInformation,certificateHash,certificateStoreName
Get-ChildItem IIS:\AppPools | Select Name,state
Get-WinEvent -ListLog '*RMS*' -ErrorAction SilentlyContinue |
    Select LogName,IsEnabled,RecordCount
```

Identify which IIS application serves certification/licensing and its app pool. In IIS Manager select that application → Authentication and inspect configured Windows authentication providers/anonymous setting, then SSL Settings and binding certificate. Do not change auth providers or recycle the pool without planning. For IIS architecture, troubleshooting status codes and app identity see [IIS project](../../server-roles/docs/iis-implementation.md).

To inspect deployment surfaces in PowerShell, `New-PSDrive -PSProvider ADRMSInstall -Name RMSPlan -Root RootCluster` is a supported root-cluster provisioning namespace (on a role install before configuration). Read the installed help and provider namespace, do not call Install-ADRMS without an approved complete plan. Provider property-setting is version-specific; wizard remains lab installation path.

```powershell
Get-Command -Module ADRMS
Get-Help Install-ADRMS -Full
Get-Help Update-ADRMS -Full
Get-Help Uninstall-ADRMS -Full
```

Install configures role deployment, Update changes existing deployment as documented, Uninstall removes configuration; none is a status query. On a configured server inventory running services/application pools, database and actual client test instead.

## 9. RMS logs and correlation

| Evidence | Producer/store | What to verify |
|---|---|---|
| HTTPS request | IIS W3C logs per configured site | URI, client IP, HTTP/substatus, elapsed time; no license content by default |
| Authentication | Windows Security where configured | Logon type, account SID and underlying validation |
| RMS role errors | Actual installed RMS event channels / Application | Certification or licensing failure, workload context |
| Cluster logging database | RMS logging if configured | Request/operation and service configuration; use approved reports |
| SQL/WID and system | Database/service logs | Connectivity, database permissions, capacity |
| Application enforcement | Recipient RMS-aware client | License obtained or denied, actual permitted action |

Use IIS Manager to read actual logging directory and site ID, then select bounded current W3C records using their field header. Default-style path might be `%SystemDrive%\inetpub\logs\LogFiles\W3SVC<siteID>`; verify before assuming. HTTP 200 can contain application-level denial. If evidence is missing, check log volume/retention, clock, client cache and whether the request went to the expected service. Do not treat a license denial as evidence of user compromise independent of identity and context.

**Check yourself:** Bob can copy the protected file but cannot open it — is SMB ACL enforcement working? Why can cached offline license continue after a rights policy edit? Why must the cluster key survive TLS renewal and database restore?

**References for deeper study:** [ADRMS cmdlets](https://learn.microsoft.com/en-us/powershell/module/adrms/) · [Install-ADRMS](https://learn.microsoft.com/en-us/powershell/module/adrms/install-adrms) · [IIS project](../../server-roles/docs/iis-implementation.md).


Reference: [Install-ADRMS](https://learn.microsoft.com/en-us/powershell/module/adrms/install-adrms?view=windowsserver2025-ps) · [IIS application pool identities](https://learn.microsoft.com/en-us/iis/manage/configuring-security/application-pool-identities) · [backup project](../../recovery/docs/backup-bare-metal-forest.md).
