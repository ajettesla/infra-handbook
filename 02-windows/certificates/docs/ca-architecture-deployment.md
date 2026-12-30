# 12.02 — CA architecture, installation, database and a two-tier PKI

[← 12.01 Cryptography and stores](crypto-trust-stores.md) · [Chapter guide](../../12-certificates/README.md) · [12.03 Templates and enrollment →](templates-enrollment.md)

**Scope:** Windows Server 2022/2025 Desktop Experience or supported Server Core via PowerShell; clean disposable lab. Keep the existing one-tier exercise separate from the two-tier exercise. No CA setup should be run on an existing PKI without a reviewed change and recovery plan. Live Windows validation pending.

## 1. Design the hierarchy before installing a role

Enterprise/standalone determines integration and request policy; root/subordinate determines position in the trust chain. Four combinations exist. An enterprise root can issue user certificates, but losing that key compromises the entire hierarchy. An offline standalone root can sign only issuing CA certificates, then be disconnected between planned maintenance windows. An issuing CA remains available to enrolled clients.

```mermaid
flowchart TD
  R["ROOTCA offline standalone root"] -->|Signs CA request| I["ISSCA01 enterprise subordinate"]
  I -->|Issues end-entity cert| A["APP01 and CL01"]
  D["AD DS configuration partition: templates and enrollment services"] --> I
  D --> A
  R -->|Controlled transfer of public data| W["PKIWEB01 static AIA and CRL"]
  I -->|Publishes public data| W
  W -->|HTTP retrieval| A
  A -->|Authenticated RPC| I
```

Use the main chapter's addresses. For topology A, use CA01 at 10.10.10.30, LAB-Lab-Root-CA. For topology B, use ROOTCA (offline), ISSCA01 at 10.10.10.51, LAB-Issuing-CA, and PKIWEB01 at 10.10.10.52. Create a fresh isolated forest for topology B. APP01 and CL01 retain the earlier names. Decide CA names, purpose, crypto provider, algorithm, key protection and renewal, publication namespace, validity periods, DB/log paths, backup storage, roles and permitted enrollment channels. Keep names stable across CA host replacement.

| Decision | Lab example | Operational consequence |
|---|---|---|
| Root lifetime | 10 years in topology B | Plan renewal before issuing CA renewal |
| Issuing lifetime | 5 years, limited by parent validity | End-entity validity cannot exceed applicable issuer/template constraints |
| End-entity lifetime | 90 days or template-approved period | Shorter requires reliable automation |
| Signature/key | RSA 3072, SHA-256 in this RSA exercise | Check client compatibility, not just CA default |
| Root CRL | 26 weeks with planned publication before expiry | Offline root must be activated for refresh |
| Issuing CRL | Weekly with explicit overlap and monitoring | CA availability is separate from CRL accessibility |
| Name and publication | pki.lab.example/pki | Keep stable when CA changes host |
| Recovery | protected backup and restore test | No casual cloning of live CA database/key |

Example durations are educational, not a production policy.

## 2. Which process and files participate?

The role's CertSvc service runs certificate processing (certsrv.exe), exposes supported enrollment/admin RPC interfaces and drives policy and exit modules. The policy module determines disposition using request and enrollment policy. Exit modules receive configured notifications after processing. The ESE database tracks requests, certificates, status, attributes, extensions and revocation metadata. Its transaction logs support database consistency; they are not a Windows Event Log channel. The CA private key is managed by its provider, not stored as plaintext in each database row.

```mermaid
flowchart LR
  C["Authenticated enrollment caller"] --> R["CertSvc RPC interface"]
  R --> P["Policy module"]
  P -->|Denied or pending| D["CA database: disposition and request ID"]
  P -->|Approved| K["CA key provider: signing"]
  K --> D
  D --> X["Public certificate response or status"]
  D --> E["Exit module notifications"]
  R --> L["Windows Security audit when enabled"]
```

| Component/location | Meaning |
|---|---|
| HKLM\SYSTEM\CurrentControlSet\Services\CertSvc\Configuration | Active CA configuration registry tree, CA-specific subkey |
| DBDirectory, DBLogDirectory, DBSystemDirectory, DBTempDirectory configuration | Actual configured DB/log/system/temp paths; do not assume defaults |
| %windir%\System32\CertLog | Common default for database and transaction logs |
| %windir%\System32\CertSrv\CertEnroll | Common public certificate/CRL staging location |
| %windir%\CAPolicy.inf | Setup/renewal-time policy file, not live continuous policy |
| AD Configuration → Services → Public Key Services | Forest-wide templates, enrollment services, AIA/CDP, certification authorities, NTAuth objects |
| Key provider storage | Private signing key and provider-specific recovery requirement |
| Security log | Audited operations, distinct from issuance database |

Check on a configured CA without changing it:

```powershell
Get-Service CertSvc
Get-CimInstance Win32_Service -Filter "Name='CertSvc'" |
    Select-Object Name,State,StartName,PathName,ProcessId
Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Services\CertSvc\Configuration' |
    Select-Object Active
Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Services\CertSvc\Configuration' |
    Select-Object DBDirectory,DBLogDirectory,DBSystemDirectory,DBTempDirectory
certutil.exe -getreg CA\CACertHash
certutil.exe -cainfo
```

Do not manipulate ESE files while the CA is running or use log removal as a disk-space remedy. Use supported CA backups and maintenance; see [12.08](pki-operations-recovery.md).

## 3. Preflight and CAPolicy.inf

On CA01 or ISSCA01 check the final hostname, fixed address, domain membership, time and DNS before installing anything:

```powershell
hostname.exe
Get-CimInstance Win32_ComputerSystem | Select-Object Name,Domain,PartOfDomain
Get-NetIPConfiguration
Resolve-DnsName -Type SRV '_ldap._tcp.dc._msdcs.lab.example'
w32tm.exe /query /status
Test-ComputerSecureChannel -Verbose
Get-WindowsFeature AD-Certificate,ADCS-Cert-Authority
Test-Path "$env:windir\CAPolicy.inf"
```

On offline ROOTCA skip domain-specific commands; confirm the standalone system is isolated and has a reliable clock and protected console. Record the CA admin and file owner roles. Enterprise installation needs authorized directory setup permissions; ongoing enrollment does not require Enterprise Admin. See [10.02 identity lifecycle](../../active-directory/docs/identity-lifecycle.md).

Prepare the following as C:\Windows\CAPolicy.inf **before** new CA configuration (verify the actual SystemRoot, no hidden .txt suffix). This minimal example controls loading default templates and renewal choices; it is not a complete production CPS (certificate practice statement). Do not overwrite an existing file blindly.

```ini
[Version]
Signature="$Windows NT$"
[Certsrv_Server]
LoadDefaultTemplates=0
RenewalKeyLength=3072
RenewalValidityPeriod=Years
RenewalValidityPeriodUnits=5
```

On ROOTCA choose renewal lifetime suitable for the root and omit template loading concerns for standalone. Additional sections can specify policy OIDs, CPS publication, root AIA/CDP extensions, and CA constraints as supported. If the organization needs precise subordinate path constraints, design them with the signing parent before issuance and verify the signed result. Do not use invented policy OIDs. CAPolicy.inf is read during supported installation/renewal; different registry settings control ongoing CRL schedules and issuance lifetimes. The subordinate's signed validity and constraints are ultimately determined by its parent.

## 4. Topology A: a minimal enterprise root

On fresh CA01 in elevated Windows PowerShell (one-time installation):

```powershell
Install-WindowsFeature ADCS-Cert-Authority -IncludeManagementTools
Import-Module ADCSDeployment
Get-Command Install-AdcsCertificationAuthority -Syntax
Install-AdcsCertificationAuthority -CAType EnterpriseRootCA -CACommonName 'LAB-Lab-Root-CA' -CryptoProviderName 'RSA#Microsoft Software Key Storage Provider' -KeyLength 3072 -HashAlgorithmName SHA256 -ValidityPeriod Years -ValidityPeriodUnits 5
```

Choose GUI Server Manager → Configure AD CS or PowerShell, not both. The cmdlet's different parameter sets cover new key, existing key and certificate/PFX installation. -DatabaseDirectory and -LogDirectory specify predefined protected volumes; -CACommonName is a persistent CA identity, -CAType selects integration/hierarchy, -CryptoProviderName selects implementation, -HashAlgorithmName selects signing hash. Existing key/database overwrite parameters are for approved recovery cases, not basic installation.

Verify before enrollment:

```powershell
Get-Service CertSvc
certutil.exe -config 'CA01\LAB-Lab-Root-CA' -ping
certutil.exe -config 'CA01\LAB-Lab-Root-CA' -cainfo
certutil.exe -catemplates
certutil.exe -getreg CA\ValidityPeriod
certutil.exe -getreg CA\ValidityPeriodUnits
```

No templates should be intentionally issued until reviewed. Check [12.04 publication configuration](publication-revocation.md) and [12.07 audit setup](certificate-audit-security.md) before issuing test certificates. A running service or ping does not prove an eligible template or trust.

## 5. Topology B: offline root to issuing CA

### 5.1 Create the root

On offline ROOTCA, use approved CAPolicy.inf and unique identity. In elevated PowerShell:

```powershell
Install-WindowsFeature ADCS-Cert-Authority -IncludeManagementTools
Install-AdcsCertificationAuthority -CAType StandaloneRootCA -CACommonName 'LAB-Offline-Root-CA' -CryptoProviderName 'RSA#Microsoft Software Key Storage Provider' -KeyLength 3072 -HashAlgorithmName SHA256 -ValidityPeriod Years -ValidityPeriodUnits 10
Get-Service CertSvc
```

Configure parent CDP/AIA *before* signing ISSCA01. Use [12.04](publication-revocation.md) to separate local/public paths. Example parent policy in this isolated lab: inspect the original CA\ValidityPeriod and CA\ValidityPeriodUnits, plan 5-year issued CA certificates, and set those issuance limits using the authorized admin session:

```powershell
certutil.exe -getreg CA\ValidityPeriod
certutil.exe -getreg CA\ValidityPeriodUnits
# Fresh offline root only, after recording baseline and approving duration
certutil.exe -setreg CA\ValidityPeriod Years
certutil.exe -setreg CA\ValidityPeriodUnits 5
Restart-Service CertSvc
```

The root signing certificate itself has its setup validity; changing these issuance settings does not change that certificate. Configure and publish the root CRL and public CA certificate. Use controlled removable media and record file hashes. Never transfer the root key to the issuing CA. Publish the root certificate into the **test** forest using dedicated trust GPO (Trusted Root Certification Authorities), verifying its fingerprint against the offline ceremony record. Root trust is a high-impact change; do not install a root into production or personal systems for this exercise.

### 5.2 Generate the subordinate CA request

On fresh domain-joined ISSCA01 prepare private request directory and CAPolicy.inf. Install role and request a new key, distinct from the root.

```powershell
if (-not (Test-Path -LiteralPath C:\PKILab)) { New-Item -Path C:\PKILab -ItemType Directory -ErrorAction Stop }
Install-WindowsFeature ADCS-Cert-Authority -IncludeManagementTools
Install-AdcsCertificationAuthority -CAType EnterpriseSubordinateCA -CACommonName 'LAB-Issuing-CA' -CryptoProviderName 'RSA#Microsoft Software Key Storage Provider' -KeyLength 3072 -HashAlgorithmName SHA256 -OutputCertRequestFile 'C:\PKILab\issca.req'
certutil.exe -dump C:\PKILab\issca.req
```

Alternatively use setup wizard option to save the request, never submit to an unreachable offline CA as if online. The CA may remain unstarted/pending until the signed response is installed. Confirm the output path and subject; do not generate a second key or repeat setup because the service is not yet active.

### 5.3 Approve on parent, then complete on the issuing host

Transfer only the request using approved media. On ROOTCA authenticate the request independently, review requested CA subject, intended key usage/constraints, public key and documented authorization. Use Certification Authority console → All Tasks → Submit new request; locate the request by ID in Pending Requests. Only the designated approver issues the authorized subordinate certificate. Export the public certificate using All Tasks → Export Binary Data or retrieve the issued result using certreq (see [12.06](certificate-command-reference.md)). Review the certificate for CA=TRUE, keyCertSign/cRLSign as appropriate, path constraints, signature, validity and expected issuer. If wrong, stop rather than bypass policy.

Bring the signed subordinate certificate, public root certificate and current root CRL to ISSCA01 via approved media. Verify hashes. Confirm root trust is deployed. On ISSCA01 in CA console choose Install CA Certificate for the pending setup, or:

```powershell
certutil.exe -installcert C:\PKILab\issca.cer
Start-Service CertSvc
Get-Service CertSvc
certutil.exe -config 'ISSCA01\LAB-Issuing-CA' -ping
certutil.exe -cainfo
```

If a key association or chain check fails, inspect the actual pending request and trust. Do not reinstall with new keys. On the issuing host, configure its own publication URLs/CRL periods, verify enterprise enrollment service object, confirm only intended templates and audit before end-entity issuance. For AD authentication, inspect the enterprise NTAuth store and ensure only the approved CA is authorized; normal enterprise CA setup can publish needed directory objects. NTAuth is not a general-purpose trust-all list.

### 5.4 Verify separation and planned root operation

Issue a narrow test TLS certificate using [12.03](templates-enrollment.md), changing CA name in commands only for topology B. Use representative CL01 to verify certificate path, issuer certificates and CRLs. Shut down ROOTCA normally after publication/backup. Confirm new leaf issuance from ISSCA01 still works and chain status checks retrieve public root CRL from PKIWEB01. Monitor root CRL NextUpdate and rehearse controlled renewal before expiry. Do not pretend that the root is permanently inactive after signing once.

## 6. AD discovery and network boundary

```powershell
# Domain management station with RSAT ActiveDirectory
Import-Module ActiveDirectory
$config = (Get-ADRootDSE).configurationNamingContext
$pks = "CN=Public Key Services,CN=Services,$config"
Get-ADObject -SearchBase "CN=Enrollment Services,$pks" -LDAPFilter '(objectClass=pKIEnrollmentService)' -Properties dNSHostName,certificateTemplates |
    Select-Object Name,dNSHostName,certificateTemplates
certutil.exe -ADCA
certutil.exe -enterprise -viewstore NTAuth
```

Clients discover enterprise enrollment services and policy using AD/DNS, then use supported RPC/DCOM or configured HTTPS services. TCP 135 is endpoint mapper discovery; dynamic RPC port access must be allowed to approved CA endpoints. Port 135 alone proves no successful enrollment. Publication to HTTP 80 is retrieval of signed public data and does not require opening CA RPC to the same clients or exposing CertSvc externally.

## 7. Troubleshoot only the failed stage

| Observation | Inspect next |
|---|---|
| Install fails | role prerequisites, authorized identity, final hostname, existing CA identity/key, installation logs |
| Subordinate service not started | pending request and signed response association, root chain, role setup state |
| CA visible in AD but RPC fails | DNS, endpoint mapper/dynamic path, service, firewall scope, authentication |
| RPC ping works but template missing | directory replication, template permissions/publication/version |
| Certificate issued but chain fails | issuer publication, root trust, time and revocation |
| Root offline and issuer renewals fail | parent renewal procedure, root validity, CRL freshness, issuing CA certificate |

**Checkpoint:** write down which machine may sign a CA certificate, which signs a TLS cert, which merely publishes public bytes, and which accepts a certificate. If all are one machine in topology A, understand why topology B separates them.

## References

- [CA role architecture](https://learn.microsoft.com/en-us/windows-server/identity/ad-cs/certification-authority-role)
- [PKI design](https://learn.microsoft.com/en-us/windows-server/identity/ad-cs/pki-design-considerations)
- [CAPolicy.inf](https://learn.microsoft.com/en-us/windows-server/networking/core-network-guide/cncg/server-certs/prepare-the-capolicy-inf-file)
- [Install-AdcsCertificationAuthority](https://learn.microsoft.com/en-us/powershell/module/adcsdeployment/install-adcscertificationauthority)

[12.03 Templates and enrollment →](templates-enrollment.md)
