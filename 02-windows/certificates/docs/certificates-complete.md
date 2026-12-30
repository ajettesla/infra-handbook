# Active Directory Certificate Services — From Scratch to Enterprise PKI

**Chapter 12 — Active Directory Certificate Services**

[← 11 Windows authentication](../../authentication/docs/authentication-complete.md) · [Course map](../../overview/docs/overview-complete.md#reading-order) · [13 Active Directory Federation Services →](../../ad-fs/docs/ad-fs-complete.md)

**On-premises identity book 2 of 3** · Windows Server 2022/2025 · 26 December 2026  
**Status:** documentation and lab design; not executed on a live Windows environment.  
**Prerequisites:** [Book 1 — AD DS](../../active-directory/docs/active-directory-complete.md), a disposable forest, internal DNS, console access, secure lab backup storage. Production deployment requires a separately approved PKI design.

## Reading order

This foundation (12.00) connects the stages. Use the eight companion lessons for implementation and detailed command explanations. Study [12.04 publication](publication-revocation.md) and [12.07 auditing](certificate-audit-security.md) before the first issuance, even if reading the concept lessons in order. You can use the [audit policy reference](../../logging/docs/audit-policy-reference.md) for required audit settings before the full logging chapter.

| Lesson | Learning goal |
|---|---|
| [12.01 Cryptography, X.509 and stores](crypto-trust-stores.md) | Hash/signature/key exchange/TLS, ASN.1, OIDs, file formats, CNG/CSP/KSP and certificate stores. |
| [12.02 CA architecture and deployment](ca-architecture-deployment.md) | CertSvc, database, CAPolicy.inf, standalone and enterprise CAs, one-tier and offline-root two-tier implementation. |
| [12.03 Templates and enrollment](templates-enrollment.md) | Template tabs and AD attributes, permissions, INF request, approval, autoenrollment and renewal. |
| [12.04 Publication and revocation](publication-revocation.md) | AIA/CDP, CRLs, HTTP distribution, delta/OCSP, client validation and URL transitions. |
| [12.05 Certificate-consuming services](certificate-service-bindings.md) | IIS, LDAPS, RDP, WinRM, smart cards, NPS/EAP-TLS, AD FS, CEP/CES, NDES and Web Enrollment. |
| [12.06 Terminal command reference](certificate-command-reference.md) | certutil, certreq, PKI provider and cmdlets, CA database, registry and administration commands. |
| [12.07 Audit and security](certificate-audit-security.md) | All 33 CA event IDs 4868–4900, two audit layers, mask, SACLs, SIEM joins and configuration risks. |
| [12.08 Operations and recovery](pki-operations-recovery.md) | Renewal, inventory, backup, migration, recovery, key archival, decommission and capstone. |

## 1. Why certificates exist

Imagine connecting to a file server, VPN gateway or HTTPS website. You must establish that you are talking to the intended service, and often protect traffic confidentiality and integrity. A password authenticates a person or account; it is not by itself a scalable way for a service to prove its identity to every client.

A certificate is a digitally signed document that binds a public key to a subject (an identity). A private key is the corresponding secret used to prove control of that public key. The certification authority (CA) signs certificates for eligible identities based on an issuance policy.

| Concept | Meaning |
|---|---|
| Public key | May be shared; used to verify signatures or in supported cryptographic exchanges |
| Private key | Secret cryptographic key; must remain protected |
| Digital signature | Cryptographic proof of integrity and signer control of a private key |
| Certificate | Signed representation of a subject, key and certificate properties |
| Certificate authority | Trusted issuer of certificates |
| PKI | Public Key Infrastructure: people, policy, trust anchors, authorities, enrollment, revocation and operation |
| Certificate store | Logical Windows location for certificates and associated key references |
| CSR | Certificate signing request, normally containing the public key and proof of possession |
| Trust anchor | CA certificate explicitly trusted by a relying system |

A certificate is not inherently trusted because it exists, and a valid signature does not establish that the issuer was authorized to issue it. A relying application evaluates its trust configuration and the intended certificate purpose.

## 2. Encryption, signatures, hashes and TLS

Study the primitives, X.509 encoding, Windows providers and key stores in [12.01](crypto-trust-stores.md) before setting up trust.

Hash functions produce a fixed-size digest; they do not encrypt data or allow recovery of the original input. Symmetric encryption uses shared key material; asymmetric algorithms use a public/private key pair. Modern TLS combines authenticated key establishment and symmetric session protection. In contemporary ephemeral-key TLS, the server certificate usually authenticates the handshake rather than directly encrypting all application traffic.

**Simplified TLS handshake and certificate validation.**

```mermaid
sequenceDiagram
    participant C as HTTPS client
    participant S as Web server
    C->>S: ClientHello and supported parameters
    S-->>C: Server handshake and certificate
    C->>C: Verify chain, name, time and purpose
    S-->>C: Prove possession of private key
    C->>S: Complete handshake
    S-->>C: Complete handshake
    Note over C,S: Protected session keys established
    C->>S: Encrypted application request
    S-->>C: Encrypted application response
```

TLS is not the same as PKI. PKI provides certificates and trust infrastructure; TLS uses certificates in applicable authentication exchanges. Signing an email, authenticating with a smart card and serving HTTPS use certificates for different purposes.

### 2.1 Anatomy of an X.509 certificate

| Field | Why it matters |
|---|---|
| Subject / subject alternative name (SAN) | Names or identities the certificate represents; DNS SAN is central for TLS hostnames |
| Issuer | CA that signed the certificate |
| Serial number | Identifier assigned by the issuer, unique in that issuer's scope |
| Not Before / Not After | Validity interval |
| Subject public key information | Algorithm and public key |
| Key Usage | Permitted cryptographic operations |
| Extended Key Usage (EKU) | Intended application uses, e.g. Server Authentication |
| Basic Constraints | Distinguishes CA certificates from end-entity certificates and applicable path length |
| AIA | Authority Information Access, e.g. CA issuer/OCSP URLs |
| CDP | CRL Distribution Points |
| Signature algorithm/signature | How issuer signed the certificate |

A thumbprint is a digest of a certificate used as an identifier; it is not the private key or the CA's signature. A certificate renewal may have a different serial/thumbprint even if the subject remains the same.

Inspect a harmless certificate file with:

```powershell
certutil -dump C:\PKILab\app01.cer
```

### 2.2 Certificate chain and revocation

```text
Trusted offline root CA (self-signed certificate)
                     |
                signs issuing CA certificate
                     |
                Issuing CA
                     |
                signs end-entity certificate
                     |
                app01.lab.example
```

The client must construct a valid chain to a trusted root, verify signatures, time and constraints, check the intended name/use, and evaluate revocation according to application policy. Trusting an arbitrary root simply to remove a TLS error compromises the validation model.

A CRL (Certificate Revocation List) is a signed list of revoked certificates for its scope and validity interval. A delta CRL adds changes since a base CRL where configured. OCSP (Online Certificate Status Protocol) allows status queries against responders. OCSP availability does not eliminate the need to design revocation and chain distribution.

A revoked certificate may still be within its printed validity interval. Revocation affects relying applications when they retrieve and enforce applicable status information. Cached data, offline clients and application policy influence the result.

## 3. What AD CS adds to Active Directory

AD CS is a Windows Server role suite. AD DS is the directory/Kerberos system; AD CS supplies PKI. They complement one another but are not interchangeable.

| AD CS role service | Responsibility |
|---|---|
| Certification Authority | Signs certificates, maintains issuance and revocation database |
| Certification Authority Web Enrollment | Browser-based enrollment for supported scenarios |
| Certificate Enrollment Web Service | Enrollment service for supported clients |
| Certificate Enrollment Policy Web Service | Provides enrollment policy to supported clients |
| Online Responder | OCSP status responses |
| Network Device Enrollment Service (NDES) | SCEP enrollment for supported devices |

Install only required role services. An enterprise CA uses AD DS and certificate templates; a standalone CA does not use AD certificate templates. Root/subordinate describes the position in the trust hierarchy, not whether the CA is domain joined.

| Architecture | Appropriate context |
|---|---|
| One-tier enterprise root CA | Simple isolated learning lab; root is also issuing CA, so compromise affects entire hierarchy |
| Two-tier PKI | Offline standalone root, online enterprise subordinate issuing CA |
| Additional policy/issuing tiers | Specific scale, security or policy needs; complexity requires justification |

An offline root protects the root signing key from routine network exposure. It still needs controlled CRL publication, maintenance, protected backup and availability planning for subordinate enrollment/renewal.

## 4. Lab design and prerequisites

Continue Book 1 with domain lab.example. Add separate servers rather than adding CA roles to DCs.

| Machine | Address | Role |
|---|---|---|
| DC01/DC02 | 10.10.10.10/.11 | AD DS / DNS |
| CA01 | 10.10.10.30 | Initial one-tier enterprise root CA in disposable lab |
| APP01 | 10.10.10.60 | Domain-joined service/certificate requester |
| CL01 | 10.10.10.21 (initial static; or DHCP) | Domain client to validate trust |
| ROOTCA | isolated/offline | Optional second lab, standalone root |
| ISSCA01 | 10.10.10.51 | Optional second lab, enterprise issuing CA |
| PKIWEB01 | 10.10.10.52 | Optional HTTP publication point for public CA certificates and CRLs |

Do not create both a one-tier PKI and enterprise two-tier deployment casually in the same forest. Treat the second topology as a separate clean lab. Names and addresses are fictional. Use trusted recovery access, unique credentials and a protected backup target. Verify time, DNS and domain health. A CA host must have its final computer name and membership before installation.

### 4.1 Ports and data flows

| Flow | Typical transport |
|---|---|
| Enrollment with AD enterprise CA via native tools | RPC/DCOM including TCP 135 and appropriate dynamic ports |
| AD template/policy lookup / domain authentication | LDAP, Kerberos, DNS and applicable AD ports |
| Certificate/CRL HTTP retrieval | HTTP or configured distribution protocol |
| Enrollment web services | HTTPS as appropriate to the role |
| OCSP | Configured HTTP/HTTPS endpoint |
| Application TLS | Application-specific, e.g. HTTPS 443 or LDAPS 636 |

Do not expose a CA directly to the internet or allow all RPC traffic between arbitrary networks. Design routes, firewalls, supported enrollment paths and public distribution URLs independently.

## 5. Install an enterprise root CA in a disposable domain

The [12.02 deployment lesson](ca-architecture-deployment.md) supplies preflight, CAPolicy.inf, CA database anatomy, role selection and a separate offline-root lab. Review that preflight and prepare CAPolicy.inf before running setup here.

### 5.1 GUI

On CA01, Server Manager → Add Roles and Features → Active Directory Certificate Services → Certification Authority → Include management tools → Install. Then Configure AD CS on the destination server. Select required credentials (authorized Enterprise Admin for initial setup or approved equivalent), Certification Authority, Enterprise CA, Root CA, Create a new private key. Choose an approved provider, RSA 3072 or other supported policy configuration, SHA-256, common name LAB-Lab-Root-CA, lab validity and database/log paths. Review configuration before applying.

Do not reuse the DC hostname as CA identity by default. CA naming, key protection, lifecycle and distribution URLs are difficult to redesign after issuing certificates.

### 5.2 PowerShell alternative

Run on fresh CA01 in elevated Windows PowerShell, not a pre-existing CA. Use the GUI or PowerShell, not both.

```powershell
Install-WindowsFeature ADCS-Cert-Authority -IncludeManagementTools
Import-Module ADCSDeployment
Get-Command Install-AdcsCertificationAuthority -Syntax

Install-AdcsCertificationAuthority -CAType EnterpriseRootCA `
 -CACommonName 'LAB-Lab-Root-CA' `
 -CryptoProviderName 'RSA#Microsoft Software Key Storage Provider' `
 -KeyLength 3072 -HashAlgorithmName SHA256 `
 -ValidityPeriod Years -ValidityPeriodUnits 5
```

This lab validity is illustrative; production lifetimes depend on policy and renewal design. Review prompted changes. Do not force overwriting existing CA data or keys.

### 5.3 Verify

```powershell
Get-Service CertSvc
certutil -config 'CA01\LAB-Lab-Root-CA' -ping
certutil -cainfo
certutil -getreg CA\CRLPublicationURLs
certutil -getreg CA\CACertPublicationURLs
```

Open certsrv.msc → verify CA name, Certificate Templates, Issued Certificates, Failed Requests, Pending Requests and Revoked Certificates. Enterprise PKI (pkiview.msc) can inspect hierarchy, AIA/CDP and published CA/CRL locations. CA reachability alone does not demonstrate template eligibility, successful enrollment or certificate validity.

## 6. Configure CA publication before issuing certificates

Follow [12.04](publication-revocation.md) for concrete HTTP publication and CA cmdlet flags. Configure auditing in [12.07](certificate-audit-security.md) now, before requesting the first test certificate.

The CA writes certificate and CRL data locally/into configured publication locations. Clients need stable retrieval URLs, not a path to the CA server's private filesystem.

### 6.1 Lab CDP/AIA design

First inspect default locations. For one-tier AD-integrated lab, verify that domain clients can build the chain and reach applicable directory publication endpoints. For a separate HTTP publication exercise, install a static-content web server on PKIWEB01 and create a read-only client-facing path such as http://pki.lab.example/pki/. Configure DNS and restrict publishing rights; no directory browsing or writing for ordinary clients. Publish only public CA certificates and CRLs, never keys or enrollment secrets.

In certsrv.msc → CA Properties → Extensions:

- CRL Distribution Point: distinguish where the CA publishes CRLs from which URLs are inserted into issued certificates. Add a documented local/staging publication location and stable HTTP retrieval URL. Preserve required substitution variables for CA name, renewal suffix and base/delta names.
- Authority Information Access: configure issuer-certificate retrieval and optionally OCSP if deployed. Separate publication paths from included URLs.
- Save baseline configuration. Apply approved changes; restart CertSvc at the planned time. Generate and publish the CRL and copy the correct public CA certificate/CRL files to the HTTP location using an authorized publication mechanism.

```powershell
# Authorized lab CA, after reviewing configured publication locations
certutil -crl
Get-ChildItem "$env:windir\System32\CertSrv\CertEnroll"
```

Verify from CL01 via a browser/HTTP client and pkiview. Do not assume simply adding an HTTP URL makes the CA write to it. Do not edit issued certificates; URL changes affect newly issued certificates, while existing certificates retain their original values. Preserve old retrieval endpoints until dependent certificates expire or are replaced.

## 7. Certificate templates and issue a web server certificate

The [12.03 enrollment lesson](templates-enrollment.md) explains each tab, LDAP attributes, permissions, actual caller versus machine key context, publication, request dispositions and renewal.

Templates are forest-stored objects containing enrollment permissions, subject design, purpose, validity and cryptographic options. An enterprise CA publishes only selected templates for issuance.

| Template setting | Decision |
|---|---|
| Security ACL | Who can Read/Enroll/Autoenroll or administer |
| Subject Name | Built from AD when suitable, or controlled requester-supplied identity for explicitly justified service names |
| EKU/application policy | Only required purpose, e.g. Server Authentication |
| Cryptography | Modern supported provider, key size/algorithm and exportability |
| Validity/renewal | Appropriate for operation and risk |
| Request handling | Approval, signature requirements, archival where justified |
| Compatibility | Oldest intended CA/client version |

Do not enable broad enrollment for templates permitting arbitrary requester-supplied identity plus authentication EKUs. Do not add Client Authentication, Smart Card Logon or Any Purpose just to fix an HTTPS certificate.

### 7.1 Create a narrow lab template

On CA01/management station, open certtmpl.msc. Duplicate a suitable Web Server template. Use display name Lab Web Server and internal name LabWebServer. Set compatibility to supported lab platform; retain Server Authentication only. Use controlled requester-supplied DNS SAN for the specific approved APP01 use case, with enrollment restricted to dedicated APP01 computer/approved issuance administrators depending on the selected enrollment path. Remove unnecessary enrollment rights, preserve required read/admin permissions, and require certificate manager approval for this requester-supplied DNS identity lab. Record exact ACL and settings. Do not modify the built-in template.

In certsrv.msc → Certificate Templates → New → Certificate Template to Issue → select Lab Web Server. Template exists in AD but must be published by the intended CA.

### 7.2 Request through certificates MMC

On APP01 run certlm.msc (Local Computer store) → Personal → Certificates → All Tasks → Request New Certificate → Active Directory Enrollment Policy → Lab Web Server → supply the approved DNS subject/SAN app01.lab.example if requested. Submit. If pending, authorize only after independently checking requester and name in CA console. After retrieval/import, inspect Personal → certificate → General, Details and Certification Path.

Alternatively use the [complete INF and certreq workflow in 12.03 section 4](templates-enrollment.md#4-manual-request-with-mmc-or-a-repeatable-inf). The CLI caller is the approved enrollment operator, not automatically the machine account. MachineKeySet selects key scope. The issued certificate is accepted against the original key.

For the approved APP01 certificate, verify the newly issued serial, exact thumbprint and private-key association in Cert:\LocalMachine\My. Compare the request ID and CA database, then check the actual service name and chain. The [terminal command guide](certificate-command-reference.md) explains available certificate, CA and request verbs.

Do not export a private key for a routine verification exercise. A .cer is typically public certificate data; a .pfx/.p12 may contain private key material and requires strict protection.

### 7.3 Use the certificate

If using IIS on APP01 in the lab, install the Web Server role if needed and use IIS Manager → dedicated test site → Bindings → HTTPS → select the issued certificate for app01.lab.example. Do not replace a real production binding. Ensure the site/DNS name matches the SAN and client trusts the correct root. From CL01 open https://app01.lab.example and inspect the valid certificate, name and chain. Do not bypass warnings.

**What this proves:** certificate enrollment, private-key association, TLS binding and client-side validation. Issuance alone does not prove a service uses the certificate.

## 8. Certificate autoenrollment and lifecycle

For pilot group creation, machine/user differences and actual GPO steps, continue in [12.03 section 5](templates-enrollment.md#5-managed-computer-autoenrollment). Renewal and rollback are detailed in [12.08](pki-operations-recovery.md).

**Enrollment, validation and renewal.**

```mermaid
sequenceDiagram
    participant C as Domain client
    participant D as AD DS
    participant A as Enterprise CA
    participant R as Relying service
    C->>D: Read eligible certificate templates
    C->>C: Generate key pair and request
    C->>A: Authenticated enrollment request
    A->>A: Check template rights and issuance policy
    A-->>C: Certificate or pending or denied result
    C->>R: Present certificate in supported protocol
    R->>R: Verify chain, usage, name and revocation as applicable
    Note over C,A: Autoenrollment checks renewal eligibility later
```

A manually issued certificate is useful for a special service name. Autoenrollment is suitable for managed device/user certificates where policy determines the identity.

1. Duplicate appropriate Computer template in certtmpl.msc; set subject from AD, intended EKUs only, and restrict Read, Enroll and Autoenroll to a dedicated lab computer group.
2. Publish the template on CA01.
3. Create a dedicated pilot GPO linked to the workstation OU. Computer Configuration → Policies → Windows Settings → Security Settings → Public Key Policies → Certificate Services Client – Auto-Enrollment → Enabled. Configure renewal/update behavior according to intended deployment.
4. Add only an eligible test computer to the group. Plan a machine context refresh where relevant.
5. On CL01: gpupdate /target:computer /force; inspect certificates and autoenrollment operational logs.

```powershell
gpresult /r /scope computer
certutil -pulse
Get-WinEvent -ListLog '*CertificateServicesClient*'
Get-ChildItem Cert:\LocalMachine\My
```

Enrollment failure can be permissions, template publication, identity attributes, DNS/RPC, trust, CA service or GPO. Autoenrollment is not itself TLS binding. The application may need its own certificate selection/renewal procedure.

Renew before expiry; verify the new certificate's private key, SAN, chain, usage, app binding and old-certificate retirement. Track certificate ownership and expiring endpoints.

## 9. Two-tier PKI: offline root and enterprise issuing CA

Read [12.02 section 5](ca-architecture-deployment.md#5-topology-b-offline-root-to-issuing-ca) for the exact staged setup and public-only transfer workflow. Do not add it to topology A.

**Trust chain and published verification material.**

```mermaid
flowchart TD
    R["Offline root CA"] -->|"Signs issuing CA certificate"| I["Online issuing CA"]
    I -->|"Signs end-entity certificates"| C["Users, computers and services"]
    R --> P["Root CA certificate and revocation data"]
    I --> Q["Issuing CA certificate and revocation data"]
    P --> V["Relying party validates trust chain"]
    Q --> V
    C --> V
```

This is a distinct, clean lab after the one-tier exercise, not instructions to replace a working enterprise CA in place.

### 9.1 Offline root

Prepare standalone ROOTCA with no normal network connectivity and a protected console. Install Certification Authority and configure as Standalone Root CA with unique name, key, policy-appropriate lifetime and protected backups. Use the documented setup wizard or Install-AdcsCertificationAuthority -CAType StandaloneRootCA after choosing parameters. Define root CA path constraints, renewal, offline media handling and CRL periods appropriate to the design. A CAPolicy.inf design, hardware-backed keys, and offline ceremonies require organization-specific approval. Configure CDP/AIA before subordinate issuance; publish public root certificate and CRL to the stable PKIWEB location through controlled transfer.

### 9.2 Issuing CA

Join ISSCA01 to the domain. Install CA role. In AD CS Configuration choose Enterprise CA → Subordinate CA → new private key → save certificate request to file. Transfer only the CSR to ROOTCA on controlled media. On root, use certsrv.msc → Submit new request → independently validate requester, subject, intended CA role and constraints → issue the approved subordinate CA certificate. Export public issuing CA certificate plus chain as required, then return to ISSCA01 and complete role configuration using the signed response (certsrv.msc install CA certificate / supported setup workflow).

Verify root trust distribution and appropriate NTAuth publication for certificate-authentication use cases, not arbitrary trusted issuers. Configure issuing CA's AIA/CDP and CRL publication before end-entity issuance. Minimize template set and audit issuance.

### 9.3 Test chain and offline behavior

```powershell
certutil -verify -urlfetch C:\PKILab\app01.cer
```

Run from a client whose trust and network represent actual relying systems. Inspect chain and revocation retrieval details; a successful check is point-in-time proof for that client/policy, not universal availability. Verify that online issuing CA can operate while root is offline, and that root CRL remains reachable and valid. Plan root CRL renewal before expiry; an offline root does not mean abandoning publication duties.

## 10. LDAPS, smart cards, NPS and device certificate use

[12.05 certificate-consuming services](certificate-service-bindings.md) connects binding/selection, private-key access, TLS authentication and later application authorization. For AD FS obtain a service certificate for fs.lab.example; a generic computer cert does not automatically cover that alias.

| Use case | Main actors | Evidence |
|---|---|---|
| LDAPS | DC server cert, LDAP client, trusted issuer | Valid TLS name/chain, successful authorized LDAP bind |
| Smart card sign-in | User certificate/private key, DC/KDC, trusted authentication CA | Supported strong identity mapping, KDC evidence and user sign-in |
| 802.1X/EAP-TLS | Client cert, NPS/RADIUS server cert, switch/AP, CA | Network authentication, policy and certificate validation |
| VPN | Client/server certificate as configured, VPN gateway | Tunnel/authentication and certificate chain logs |
| HTTPS | Web server, TLS client | Service binding and validated handshake |
| SCEP/NDES | Device management, enrollment service and CA | Authorized device issuance, service logs |

A smart-card certificate is not just any trusted certificate with a username. Current Windows DC certificate-mapping enforcement requires supported strong mappings; review KB5014754 and applicable updates. Do not return DCs to obsolete weak mapping modes to resolve failures.

For LDAPS ensure DC has a suitable server authentication certificate, matching DNS name, private key and trusted chain. Check supported certificate selection rules for NTDS/local computer stores. From management client use ldp.exe: Connection → Connect → DC FQDN / 636 / SSL, then authorized Negotiate bind. The TLS connection and the bind are separate checks. Do not send cleartext LDAP credentials or disable validation.

## 11. CA auditing: generate evidence and deliver it to SIEM

[12.07](certificate-audit-security.md) is the full 4868–4900 event and audit mask reference, with conditional template-load auditing, scoped registry/directory SACLs and cross-host correlation.

The CA has an issuance database, Windows event logs and operational roles. The database tracks certificate/request state; a Security event records an audited operation; application TLS events show later usage. These are not interchangeable.

### 11.1 Enable both audit layers

On a dedicated lab CA OU use GPMC → Computer Configuration → Policies → Windows Settings → Security Settings → Advanced Audit Policy Configuration → Audit Policies → Object Access → Audit Certification Services (success/failure as appropriate). Apply policy and verify effective settings:

```powershell
auditpol /get /subcategory:"Certification Services"
certutil -getreg CA\AuditFilter
```

In certsrv.msc → CA Properties → Auditing tab select required operations. Save old mask and planned rollback. Microsoft documents full mask 127; full CA auditing can affect restart performance on larger databases. In disposable lab only after measuring and authorizing the change:

```powershell
certutil -setreg CA\AuditFilter 127
Restart-Service CertSvc
certutil -getreg CA\AuditFilter
```

Do not restart production CA without planned change. Audit template modifications on appropriate DCs separately using Directory Service Changes and targeted SACLs (Book 1).

### 11.2 CA event reference

Provider/channel commonly Microsoft-Windows-Security-Auditing / Security on the CA when applicable auditing is enabled.

| ID | Meaning |
|---|---|
| 4880 / 4881 | Certificate Services started / stopped |
| 4882 | Certificate Services security permissions changed |
| 4885 | CA audit filter changed |
| 4886 | Certificate request received |
| 4887 | Request approved and certificate issued |
| 4888 | Certificate request denied |
| 4889 | Certificate request set to pending |
| 4870 | Certificate revoked |
| 4871 / 4872 | Request to publish CRL / CRL published |
| 4890 | Certificate manager settings changed |
| 4898 / 4899 / 4900 | Certificate template loaded / updated / template security updated |

Verify IDs, provider, event fields and policy on the installed version. Template load/update events on CA are not equivalent to every AD modification of a template object. Query the corresponding DC 5136 events if configured.

### 11.3 Safe issuance and revocation test

Request an otherwise unused short-lived test TLS certificate under the lab template. Record request ID, template, requester, issue time and serial. Query:

```powershell
Get-WinEvent -FilterHashtable @{
 LogName='Security'; Id=4886,4887,4888,4870,4872
 StartTime=(Get-Date).AddHours(-1)
} | Select-Object TimeCreated,Id,MachineName,Message
```

Match issuance to the CA database (certsrv.msc → Issued Certificates) and the requester's certificate. Select only the unused test certificate in Issued Certificates, revoke with appropriate reason, publish new CRL using certutil -crl, update configured publication endpoint and validate from a test client. Do not revoke the active CA/server certificate or any real user's authentication certificate. Revocation is not casually reversible. Record CRL caching/validity effects; no forced cache bypass on production.

### 11.4 Collection model

**Certificate evidence resides at different trust boundaries.**

```mermaid
flowchart TD
    A["CA Security events and CA database evidence"] --> E["Authorized WEF or agent"]
    B["DC directory or template changes"] --> E
    C["Client enrollment and CAPI2 events"] --> E
    D["Application TLS or authentication logs"] --> E
    E --> G["Collector and secure gateway"]
    G --> S["SIEM parser and investigation"]
```

Discover available channels with Get-WinEvent -ListLog '*Certificate*' and '*CAPI2*'. Enable diagnostic logging only when needed and restore prior state. Collect from the actual CA hosts and relevant DCs. Preserve raw XML; map request ID, issuer, serial, template, requester, target identity, actor, outcome and timestamps where present. Request ID is CA-local, serial is issuer-scoped. Correlate with CA hostname and CA identity.

Detection examples: unusual issuance from a sensitive template, unexpected template ACL/purpose change, CA permission or audit change, revocation spike, abnormal certificate-authentication mapping errors. One issuance event cannot establish misuse; check enrollment authorization and subsequent authentication.

## 12. Security architecture, recovery and operations

See [12.08](pki-operations-recovery.md) for inventory automation, renewal boundaries, backup set, protected recovery and decommissioning.

Treat CA private keys, CA administrators, certificate managers and template administrators as highly privileged. Separate signing/issuing roles where justified; protect HSM/offline root, service accounts, privileged endpoints, backups, network and publication integrity. Review template writers/owners, enrollment scope, EKUs, issuance requirements, identity source, certificate mapping, agent rights and CA configuration. Avoid broad enrollment or legacy protocols. If using web enrollment/NDES, deploy only required secured endpoints and follow supported authentication protections.

**Backups:** CA database and logs, CA cert/key (secure hardware-backed key export/backup procedure may differ), registry/config, template definitions/assignment, publication files, dependent DNS and service configuration. Protect backup secrets offline; do not copy private keys into routine log packages. CA console → All Tasks → Back up CA follows supported backup wizard. Test recovery in isolated environment before production reliance; prevent simultaneous inconsistent CA instances using the same CA identity. An AD DS backup alone is not a CA backup.

| Symptom | First diagnostic |
|---|---|
| Template not listed | Published template, replication, compatibility, requester ACL |
| Request denied | Inspect CA request disposition/error, identity and template policy |
| Certificate has no private key | Request/import context, key store; never generate random replacement key for same cert |
| TLS name mismatch | SAN, DNS and actual binding |
| Unknown issuer | chain/trust distribution; inspect AIA |
| Revocation unavailable | CDP/OCSP reachability, CRL validity and publishing |
| Renewal not happening | autoenrollment GPO, permissions, time, CA availability |
| CA audit absent | effective audit policy, CA audit filter, action location, access |
| SIEM missing certificate event | original event, WEF/agent query, transport, raw parser |

Track expiry of CAs, CRLs, TLS/issuing certificates; failed request rates; CA/database backup; publication reachability; privileged changes. A CA outage does not necessarily immediately break previously issued valid certificates, but enrollment, renewal and revocation availability can fail.

## 13. Capstone and verification checklist

- Install new isolated enterprise CA; verify CA name, service and publication.
- Issue one restricted web certificate and bind it to a lab site.
- Validate a TLS chain on CL01 without bypasses.
- Configure a scoped autoenrollment template and verify policy/evidence.
- Issue and revoke an unused certificate; verify CRL path and events.
- Forward a request marker/ID from CA to the SIEM, compare raw and normalized record.
- Back up CA in protected location and rehearse isolated recovery with appropriate authority.
- Remove only test bindings/templates/links after checking dependencies; retire disposable VMs as planned.

<a id="repository-lab-walkthrough-and-supplemental-operational-checks"></a>
<a id="certificates-and-ad-cs"></a>

## Follow one certificate from request to authentication

This replaces the repeated walkthroughs. Start with [12.01 store inspection](crypto-trust-stores.md), then [12.03 enrollment](templates-enrollment.md). If you already installed the lab CA, skip repeated setup. Identify issued certificate, verify [12.04 chain/status](publication-revocation.md), test [12.05 service use](certificate-service-bindings.md) and correlate [12.07 evidence](certificate-audit-security.md). For hands-on completion and safe cleanup see the [12.08 capstone](pki-operations-recovery.md#81-capstone-evidence-checklist). Continue to [12.01 →](crypto-trust-stores.md).

<a id="certificate-operators-tool-and-command-map"></a>

The original tool map is replaced by the [12.06 full command reference](certificate-command-reference.md). The [numbered chapter guide](../../12-certificates/README.md) provides links to all nine lessons and the read-only operational script.

## Official documentation

- [PKI design considerations](https://learn.microsoft.com/en-us/windows-server/identity/ad-cs/pki-design-considerations)
- [Install certification authority](https://learn.microsoft.com/windows-server/networking/core-network-guide/cncg/server-certs/install-the-certification-authority)
- [Manage certificate templates](https://learn.microsoft.com/en-us/windows-server/identity/ad-cs/manage-certificate-templates)
- [Request and renew certificates](https://learn.microsoft.com/en-us/windows-server/identity/ad-cs/request-renew-certificates-certificates-mmc)
- [Server certificate deployment](https://learn.microsoft.com/en-us/windows-server/networking/core-network-guide/cncg/server-certs/server-certificate-deployment-overview)
- [AIA, path validation and revocation policy](https://learn.microsoft.com/en-us/windows-server/identity/ad-cs/configure-certificate-path-validation-revocation-policy)
- [Enterprise PKI health](https://learn.microsoft.com/en-us/windows-server/identity/ad-cs/monitor-ad-cs-health-enterprise-pki)
- [Secure, delegate and audit CA administration](https://learn.microsoft.com/en-us/windows-server/identity/ad-cs/secure-delegate-audit-certification-authority)
- [certutil](https://learn.microsoft.com/en-us/windows-server/administration/windows-commands/certutil)
- [KB5014754 certificate authentication mapping](https://support.microsoft.com/en-gb/servicing/os/windows-server/2022/05/kb5014754-certificate-based-authentication-changes-on-windows-domain-controllers)

**Validation boundary:** command examples and deployment sequence are proposed for isolated lab environments. No CA, certificate policy, registry setting or network service was changed in this preparation. Confirm platform-specific requirements, templates, URLs, policy and backups before applying.
