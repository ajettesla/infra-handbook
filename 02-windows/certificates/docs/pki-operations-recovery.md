# 12.08 — PKI operations, renewal, backup, migration, recovery and capstone

[← 12.07 Audit and security](certificate-audit-security.md) · [Chapter guide](../../12-certificates/README.md) · [13 AD FS →](../../ad-fs/docs/ad-fs-complete.md)

**Scope:** isolated CA lab, Windows Server 2022/2025. Never restore, renew or decommission a production CA through a copied lab script. Use approved recovery authority, protected offline backup target, console access and a separate test environment. Live validation pending.

## 1. Think of CA uptime, trust uptime and enrollment uptime separately

```mermaid
flowchart LR
  A["CA service and DB"] --> I["Issue and renew"]
  B["Stable AIA and CRL / OCSP publication"] --> V["Existing certificate validation"]
  C["Certificate inventory and owner"] --> R["Renew and rebind before expiry"]
  D["Protected key, DB and configuration backup"] --> E["Restore test"]
  I --> O["PKI service health"]
  V --> O
  R --> O
  E --> O
```

Existing certificates can continue to work during CA outage when still valid, trusted and revocation data available. New requests may fail. When CRLs expire or status services break, many clients fail even if CA is running. A compromised CA key is a trust incident, not a normal service restart.

| Monitor | Actor and check | Escalation |
|---|---|---|
| CA cert NotAfter and planned renewal | CA operator, cainfo/public CA cert | enough lead for parent signing and trust rollout |
| Issuing database/service | CertSvc status, CA RPC, test authorized enrollment | distinguish service, policy and database |
| CRL ThisUpdate/NextUpdate | public file and actual client networks | alert before overlap exhausted |
| OCSP status/signing lifetime | responder admin and representative clients | separate response freshness from TLS service |
| Leaf cert validity/owner/binding | application owner and local store inventory | renew with overlap and validate binding |
| CA privileges and template drift | AD/PKI admins, scoped audits | unexpected auth-capable template or role edits |
| Backup freshness and recoverability | independent recovery operator | restore proof, not just successful task |
| Security and collection health | SOC | verify producer, local record and delivery |

Example lab alert window 30 days for end-entity cert, 90 days or longer for CA certificate (choose based on approval/maintenance lead), CRL alerts before overlap window expires. Do not use these as universal service-level values.

## 2. Read-only operational reporting and automation

On an elevated PowerShell role host, run script:

```powershell
.\Get-PkiHealthSnapshot.ps1 -Role CA -Days 60 -Minutes 30 -MaxRows 100
# For member/client or app server:
.\Get-PkiHealthSnapshot.ps1 -Role Endpoint -Days 30 -Minutes 15 -MaxRows 100
```

Script path in repo [Get-PkiHealthSnapshot.ps1](../scripts/Get-PkiHealthSnapshot.ps1). It outputs sections for current user/machine Personal certs (scope expiration), optional local CA service/config, and bounded CA Security event metadata. No remote query, CRL fetch, key export, trust change or CA mutation. A user session can't enumerate another user's Personal store via that same path; running as SYSTEM will inspect SYSTEM's user store, not Priya's. The script does not test actual binding or chain and does not include all trust stores.

Save report to authorized protected directory if desired (choose existing restricted folder):

```powershell
$report = .\Get-PkiHealthSnapshot.ps1 -Role Endpoint -Days 30 -MaxRows 100
$report | ConvertTo-Json -Depth 6
$report | Select-Object Section,State,Count,PossiblyTruncated
```

Do not write identity metadata to public directories, shared tickets or SIEM without review. To schedule inventory using [06 Task Scheduler](../../scheduled-tasks/docs/task-scheduler-reference.md), create dedicated task with absolute paths to signed/reviewed script and output folder, run only least privilege required by chosen scope, and verify LastRunTime/LastTaskResult plus recent timestamp and explicit result states. Do not auto-revoke, auto-delete or force-renew based only on expiry. If a report is incomplete, treat it as unknown.

## 3. Renew leaf certificates before changing bindings

```mermaid
flowchart TD
  A["Record current binding/key and consumers"] --> B["Request renewal/new certificate"]
  B --> C["Check new chain, name, purpose, status, key"]
  C --> D["Update one pilot service binding"]
  D --> E{"Independent client accepts new leaf?"}
  E -->|Yes| F["Roll forward approval; owner verifies dependencies"]
  E -->|No| G["Restore prior valid binding and diagnose"]
  F --> H["Retire only old certs no longer needed"]
```

Renewal generates a new certificate with its own validity/serial; new key or permitted reuse depends on policy. It does not automatically update an arbitrary app binding. Record old and new thumbprint, application owner, old cert validity and rollback. Review associated pinning, load balancer, mutual TLS and partner trust dependencies. Use [12.05](certificate-service-bindings.md) to examine actual peer presentation after renewal. For smart-card renewal, key loss, expired card or mapping mismatch follow approved identity verification and lifecycle. Don't revoke an active old cert before confirming migration unless incident policy requires emergency action.

## 4. CA certificate renewal is different

A CA cert's renewal changes issuer key/certificate version and can alter publication suffixes, chain building and status material. Plan well before expiration. Parent approval for subordinate renewal may require offline ceremony; root renewal may require distribution of new trust anchors. Retaining a key versus generating a new one has different cryptographic and operational consequences. Old certificates and CRLs remain relevant for certificates under previous signing keys.

Plan sequence:

1. Inventory CA cert versions, validity, key provider, public files, old CRL/CDP/AIA URLs, dependent templates/client networks and authority approvals. Verify recovery backup first.
2. Document renewal settings including CAPolicy.inf, parent validity and desired constraints; choose new key or reuse only under approved security policy.
3. Use Certification Authority console → All Tasks → Renew CA Certificate under planned service interruption. If subordinate, follow documented parent approval request/response workflow. For hardware key use vendor procedure. certutil -renewCert is a mutating native alternative, not an inventory command.
4. Publish correct new CA certificate(s) and CRL versions with original suffixes; maintain old public files and trust where required. Verify NTAuth authorization for supported certificate authentication, not all CA certs by default.
5. Issue fresh test leaf and validate **both old and new** chains/CRLs from representative clients, verify service state, database continuity, renewed CA serial, and SIEM events.
6. Update ownership/renewal calendar, protected backup and rely-party metadata. Never delete old CA private key simply because new CA cert exists: previous CRL issuance and recovery can depend on it, per CA policy.

## 5. Backup components and private-key handling

```mermaid
flowchart TD
  A["CA DB and transaction logs"] --> Z["Protected backup set"]
  B["CA certificate and key / HSM recovery"] --> Z
  C["CA registry configuration + CAPolicy.inf"] --> Z
  D["Published files and endpoint configuration"] --> Z
  E["AD templates, assignments and authorized trust"] --> X["Directory recovery plan"]
  Z --> Y["Isolated CA restore rehearsal"]
  X --> Y
```

| Item | Why |
|---|---|
| CA DB and transaction logs | disposition history, serial/requests, revocations |
| CA signing certificate+private key, all required versions | signing identity; software backup or hardware provider ceremony |
| Registry CA config | modules, policy, DB paths, publication and audit config |
| CAPolicy.inf | setup/renewal policy inputs |
| Template definitions, ACLs and publication list | forest policy and correct restoration |
| Public CA certs, CRLs, URLs, DNS and web config | maintain old and new chain validation |
| HSM/provider recovery, KRA material as applicable | protected separate recovery requirements |
| Service account/configuration and firewall/GPO | service availability and permissions |

System-state backup of DCs is not a CA backup. A CA database backup doesn't include every software/private key. A CA backup can contain highly sensitive signing keys. Treat it as equivalent in sensitivity to the CA itself; restrict access, encrypt, use protected offline copies, keep key passwords/escrow separate and test recoverability. Do not use routine file share or repo. ESE transaction logs are not log rotation outputs; do not delete by age or size manually.

### 5.1 Approved isolated backup

Use elevated CA console → right-click CA → All Tasks → Back up CA. Select Private key and CA certificate and Certificate database and certificate database log, write to a new protected location, supply protected passphrase. For HSM keys follow provider backup/recovery; ordinary export may be unavailable/destructive. Save registry configuration separately; choose secure target, baseline file list and permissions.

PowerShell alternative only for authorized **software-key lab CA**, using newly created restricted target (example volume E: already secured and authorized). Verify locally installed cmdlet syntax:

```powershell
Get-Command Backup-CARoleService -Syntax
Get-Help Backup-CARoleService -Full
$target = 'E:\PrivateCABackups\CA01-lab'
if (Test-Path -LiteralPath $target) { throw 'Choose an unused protected backup target' }
New-Item -ItemType Directory -Path $target -ErrorAction Stop | Out-Null
$secret = Read-Host 'Backup protection passphrase' -AsSecureString
try {
    Backup-CARoleService -Path $target -Password $secret -ErrorAction Stop
} finally {
    if ($secret) { $secret.Dispose() }
}
```

Do not automate passwords in plaintext; prompts may be unsuitable for unattended tasks. A scheduled backup requires approved secret vault/key recovery plan and supported backup product. Separately back up CertSvc configuration registry, CAPolicy.inf and public distribution config into the protected set, e.g. export registry with reg.exe export targeting the exact CA configuration path; do not export key material into ordinary evidence or shared logs. Record actual database/log storage paths and template assignment with certutil -catemplates. Review file hashes, timestamps, secure transfer and offline custody; no key-content display.

## 6. Recover or migrate CA without creating duplicate authorities

A planned migration preserving the CA identity and an emergency recovery after lost key/DB are different. If the signing key is compromised, restoring a copied key is not a solution; follow incident response, assess domain/PKI trust impact, replacement and revocation plan.

### 6.1 Rehearse in an isolated network

1. Obtain approved backup set, confirm integrity, origin, expected CA identity and date. Prevent live CA and restored instance with same identity from accepting independent requests in the same forest/network. Use an isolated corresponding test environment or documented migration cutover. Do not clone domain services casually.
2. Match supported OS/provider/key compatibility, host naming and paths from Microsoft migration procedure. Preserve CA common name. Install required role binaries. Configure with existing CA certificate/key through supported setup or provider procedure, not a newly generated signing key for the same name.
3. Stop CertSvc during approved database restore window. Review backed-up registry path values and restore/migrate only appropriate configuration (including paths and machine-specific dependencies); don't import stale registry into a running CA.
4. Restore database using CA console Restore CA or approved Restore-CARoleService -DatabaseOnly on the prepared replacement. Use exact backup path and restore mode from installed cmdlet. Restore key only through appropriate supported setup/KeyOnly procedure; protect password. Check original service account/provider access.
5. Start service, verify identity/key version and DB dispositions/revocations. Validate CA name, template assignments and discovery object, public URLs, current CRLs, test issue and revoke disposable test cert. Ensure no loss of issuance continuity; recover intervening authorized records per plan.
6. Confirm that CA events, collector and backups work on replacement. Update DNS/firewall/publication dependencies but keep old URLs available. Only re-enable production issuance under approved cutover. Retire or securely isolate old service/key copies according to recovery policy.

```powershell
# Inspection on prepared isolated recovery server
Get-Command Restore-CARoleService -Syntax
Get-Help Restore-CARoleService -Full
Get-Service CertSvc
certutil.exe -cainfo
Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Services\CertSvc\Configuration' |
    Select-Object DBDirectory,DBLogDirectory,DBSystemDirectory,DBTempDirectory
certutil.exe -catemplates
```

The exact restore command/steps are conditional on whether the key is software/HSM, registry/database path changes, CA OS/version, CA identity, and migration scenario. The documented Microsoft migration sequence is the authority; never run a generic destructive restore against a working CA. A successful backup-completed event is not proof of successful restore.

## 7. Key archival and recovery

Archival is distinct from CA backup. Eligible encryption certificates can request key archival through properly configured template and CA policy. Key Recovery Agent (KRA) certificate/key is specifically authorized for recovering archived key material under controlled business process. Not all keys are archivably designed; signing/authentication keys should not be recovered casually. A nonexportable key provider may not support the workflow, and escrow requirements differ.

Review CA Properties → Recovery Agents, enabled agent identities/certificates, template request-handling options, role separation and organization policy. CA audits 4893/4894 archival and 4883 retrieval, subject to audit configuration; retrieval isn't necessarily subsequent decryption/use. Require dual control, independent approval and custody records. Never export actual recovered keys to create a detection exercise.

## 8. Decommission, troubleshooting and proof

If retiring a PKI, inventory all unexpired certificates, remaining trust relationships, root/subordinate dependency, revocation publication duty, NDES/CES/NPS/IIS/AD FS paths, archived-key requirements and historical evidence. Disable new issuance in approved order, migrate/revoke where appropriate, preserve old CRLs/trust only as required, then use documented CA decommission procedure. Do not remove CA directory objects or roots until owners confirm dependencies. An uninstall isn't a revocation plan.

| Failure | Diagnose by evidence |
|---|---|
| CA start fails after restore | correct CA signing key/provider ACL, DB paths and consistency, Application/System, original configuration |
| Clients fail after renewal | actual presented cert, old/new chain, trust, URL suffix, CRL freshness |
| No issuance despite available service | policy/template publication, caller rights, disposition, RPC |
| Certificate expired but report shows none | scope/user context, query failure, report freshness, bound cert outside My |
| CRL publish says success but endpoint stale | transfer job, correct filename/version, HTTP retrieval and cache |
| Some apps fail only after root rollover | old anchors, pinned certs, cross-cert/alternate chains, policy |
| CA backup succeeded but cannot restore | key/provider recovery, backup age/consistency and required directory/config data |

### 8.1 Capstone evidence checklist

1. Prove a synthetic local certificate is not automatically trusted (12.01).
2. Prepare one-tier CA, explain two-tier alternative and offline root plan (12.02).
3. Check certificate templates and both CA audit layers before issuance (12.03/12.07).
4. Publish CA cert/CRL and inspect actual newly issued cert URLs (12.04).
5. Issue approved APP01 cert, capture CA request ID, actual requester, template and serial. Verify private key association without export.
6. Bind to dedicated IIS site and validate from CL01 with correct hostname and trust (12.05).
7. Run one controlled CL01 computer autoenrollment, verify effective GPO and eligible cert. Existing valid cert may rightly prevent new issuance.
8. Revoke a distinct unused cert, publish signed CRL, verify distribution and client status. Record caching limits.
9. Match raw Security CA/DC events and actual SIEM events; document missing fields without guessing.
10. Inventory and backup with authorized operator; rehearse isolated recovery. Restore previous pilot-only changes and remove disposable systems according to plan.

Write outcomes in the [Windows course map](../../overview/docs/overview-complete.md#windows-course-map) and lab worksheet. Maintain separate machine names, issuer identities, request IDs, UTC time and proof descriptions. Keep real secrets out of evidence. Documentation and static checks are not live lab validation.

## References

- [Migrate a certification authority](https://learn.microsoft.com/en-us/windows-server/identity/ad-cs/migrate-certification-authority)
- [Backup-CARoleService](https://learn.microsoft.com/en-us/powershell/module/adcsadministration/backup-caroleservice)
- [Restore-CARoleService](https://learn.microsoft.com/en-us/powershell/module/adcsadministration/restore-caroleservice)
- [Enterprise PKI health](https://learn.microsoft.com/en-us/windows-server/identity/ad-cs/monitor-ad-cs-health-enterprise-pki)

[13 AD FS →](../../ad-fs/docs/ad-fs-complete.md)
