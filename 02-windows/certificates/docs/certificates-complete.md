# Active Directory Certificate Services — From Scratch to Enterprise PKI

**Chapter 12 — Active Directory Certificate Services**

[← 11 Windows authentication](../../authentication/docs/authentication-complete.md) · [Course map](../../overview/docs/overview-complete.md#reading-order) · [13 Active Directory Federation Services →](../../ad-fs/docs/ad-fs-complete.md)

**On-premises identity book 2 of 3** · Windows Server 2022/2025 · 26 December 2026  
**Status:** documentation and lab design; not executed on a live Windows environment.  
**Prerequisites:** [Book 1 — AD DS](../../active-directory/docs/active-directory-complete.md), a disposable forest, internal DNS, console access, secure lab backup storage. Production deployment requires a separately approved PKI design.

## 1. Why certificates exist

Imagine connecting to a file server, VPN gateway or HTTPS website. You must establish that you are talking to the intended service, and often protect traffic confidentiality and integrity. A password authenticates a person or account; it is not by itself a scalable way for a service to prove its identity to every client.

A certificate is a digitally signed document that binds a public key to a subject (an identity). A private key is the corresponding secret used to prove control of that public key. The certification authority (CA) signs certifications for eligible identities based on an issuance policy.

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

On CA01/management station, open certtmpl.msc. Duplicate a suitable Web Server template. Name it Lab-Web-Server. Set compatibility to supported lab platform; retain Server Authentication only. Use controlled requester-supplied DNS SAN for the specific approved APP01 use case, with enrollment restricted to dedicated APP01 computer/approved issuance administrators. Remove unnecessary enrollment rights, preserve required read/admin permissions, and consider CA manager approval for identity-sensitive issuance. Record exact ACL and settings. Do not modify the built-in template.

In certsrv.msc → Certificate Templates → New → Certificate Template to Issue → select Lab-Web-Server. Template exists in AD but must be published by the intended CA.

### 7.2 Request through certificates MMC

On APP01 run certlm.msc (Local Computer store) → Personal → Certificates → All Tasks → Request New Certificate → Active Directory Enrollment Policy → Lab-Web-Server → supply the approved DNS subject/SAN app01.lab.example if requested. Submit. If pending, authorize only after independently checking requester and name in CA console. After retrieval/import, inspect Personal → certificate → General, Details and Certification Path.

Alternatively use an approved request file with certreq. This sample assumes enterprise lab template internal name LabWebServer, published and scoped correctly; adjust to the actual template name.

```ini
; C:\PKILab\app.inf
[Version]
Signature="$Windows NT$"
[NewRequest]
Subject = "CN=app01.lab.example"
MachineKeySet = TRUE
Exportable = FALSE
KeyLength = 3072
KeyAlgorithm = RSA
ProviderName = "Microsoft Software Key Storage Provider"
HashAlgorithm = sha256
RequestType = PKCS10
[Extensions]
2.5.29.17 = "{text}"
_continue_ = "dns=app01.lab.example"
[RequestAttributes]
CertificateTemplate = LabWebServer
```

Run on APP01 as the approved enrollment identity, using machine context if required. The security decision is on the template and CA; do not broaden enrollment or impersonate another identity to make it work.

```powershell
certreq -new C:\PKILab\app.inf C:\PKILab\app.req
certreq -submit -config 'CA01\LAB-Lab-Root-CA' C:\PKILab\app.req C:\PKILab\app.cer
# If pending, record request ID, approve legitimately on CA, retrieve with certreq -retrieve.
certreq -accept C:\PKILab\app.cer
```

Inspect the certificate and private-key association:

```powershell
Get-ChildItem Cert:\LocalMachine\My |
 Select-Object Subject,Thumbprint,NotAfter,HasPrivateKey
certutil -store My
```

Do not export a private key for a routine verification exercise. A .cer is typically public certificate data; a .pfx/.p12 may contain private key material and requires strict protection.

### 7.3 Use the certificate

If using IIS on APP01 in the lab, install the Web Server role if needed and use IIS Manager → dedicated test site → Bindings → HTTPS → select the issued certificate for app01.lab.example. Do not replace a real production binding. Ensure the site/DNS name matches the SAN and client trusts the correct root. From CL01 open https://app01.lab.example and inspect the valid certificate, name and chain. Do not bypass warnings.

**What this proves:** certificate enrollment, private-key association, TLS binding and client-side validation. Issuance alone does not prove a service uses the certificate.

## 8. Certificate autoenrollment and lifecycle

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

Prepare standalone ROOTCA with no normal network connectivity and a protected console. Install Certification Authority and configure as Standalone Root CA with unique name, key, policy-appropriate lifetime and protected backups. Use the documented setup wizard or Install-AdcsCertificationAuthority -CAType StandaloneRootCA after choosing parameters. Define root CA path constraints, renewal, offline media handling and CRL periods appropriate to the design. A policy.inf design, hardware-backed keys, and offline ceremonies require organization-specific approval. Configure CDP/AIA before subordinate issuance; publish public root certificate and CRL to the stable PKIWEB location through controlled transfer.

### 9.2 Issuing CA

Join ISSCA01 to the domain. Install CA role. In AD CS Configuration choose Enterprise CA → Subordinate CA → new private key → save certificate request to file. Transfer only the CSR to ROOTCA on controlled media. On root, use certsrv.msc → Submit new request → independently validate requester, subject, intended CA role and constraints → issue the approved subordinate CA certificate. Export public issuing CA certificate plus chain as required, then return to ISSCA01 and complete role configuration using the signed response (certsrv.msc install CA certificate / supported setup workflow).

Verify root trust distribution and appropriate NTAuth publication for certificate-authentication use cases, not arbitrary trusted issuers. Configure issuing CA's AIA/CDP and CRL publication before end-entity issuance. Minimize template set and audit issuance.

### 9.3 Test chain and offline behavior

```powershell
certutil -verify -urlfetch C:\PKILab\app01.cer
```

Run from a client whose trust and network represent actual relying systems. Inspect chain and revocation retrieval details; a successful check is point-in-time proof for that client/policy, not universal availability. Verify that online issuing CA can operate while root is offline, and that root CRL remains reachable and valid. Plan root CRL renewal before expiry; an offline root does not mean abandoning publication duties.

## 10. LDAPS, smart cards, NPS and device certificate use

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

---

# Repository lab walkthrough and supplemental operational checks

The following established exercises are retained for the shared handbook topology. They are an alternate practical route or follow-up verification, not a second installation. If the preceding book already configured the role or lab objects, skip creation and repeat only read-only verification or explicitly planned isolated changes. Use the main book's current deployment steps, naming, and safety requirements.

# Certificates and AD CS

[Issuance and mapping](#follow-one-certificate-from-request-to-authentication)

[Enable CA auditing, template monitoring and enrollment logs](../../logging/docs/logging.md#69-ad-cs-issuance-and-template-auditing).

> **Status:** draft · **Last tested:** pending Windows lab · **Applies to:** Windows Server 2022 and Windows 11

## Goal

Configure an isolated certification authority, issue a machine certificate and follow the request into the audit log.

## Prerequisites

- A dedicated domain member for the test CA and an authorized enrollment group.
- [Windows lab overview](../../overview/docs/overview-complete.md) and [WMI, WinRM, RDP and SSH](../../remote-management/docs/remote-management.md).

## Steps

A browser connecting to `fs.lab.example` needs evidence that the other end holds a key authorized for that name. A certificate binds a public key to names or identities under an issuer's signature. In TLS the server also demonstrates possession of the associated private key. Copying only the public certificate to a new server cannot make it serve the same identity.

### 1. Read one certificate before issuing one

Open `certlm.msc` for the machine or `certmgr.msc` for the signed-in user. Under Personal → Certificates open a certificate. Compare General, Details and Certification Path. An empty Personal store on a new VM is plausible. Open a trusted root to study its fields, but do not edit the root store.

```powershell
Get-ChildItem Cert:\LocalMachine\My |
    Select-Object Subject, Issuer, NotBefore, NotAfter, Thumbprint, HasPrivateKey, DnsNameList, EnhancedKeyUsageList
Get-ChildItem Cert:\CurrentUser\My | Select-Object Subject, HasPrivateKey, NotAfter
```

| Field | Decision it supports |
|---|---|
| Subject and SAN [Subject Alternative Name] | Check exact requested DNS name or applicable identity. A friendly name is only a local label. |
| Issuer, serial number | Identify one issued certificate within the issuing CA. Keep the CA name alongside the serial. |
| Thumbprint | Local certificate fingerprint for selecting a specific copy. Renewal changes it. It is not a password. |
| NotBefore and NotAfter | Check actual validity against the relying machine's time. |
| Key Usage, Extended Key Usage (EKU) | Limit operations and permitted uses. A Server Authentication certificate is not automatically appropriate for a smart card. |
| Basic Constraints | Distinguish a CA able to issue certificates from an end entity such as a web server. |
| AIA, CDP and OCSP | Locations to obtain issuer information, revocation lists or online certificate status where configured. |

A trusted path runs from the presented leaf through intermediates to an explicitly trusted root. Trust in the root is a local policy decision. Each issuer signature, time, intended purpose and relevant restrictions must pass. A chain can build on an administrator's machine with cached intermediates while a fresh client fails. Test from the actual service network. A missing private-key permission can also defeat a service even when its administrator sees a valid certificate.

A CSR [certificate signing request] carries the public key and requested information. A CER or CRT commonly contains a public certificate. PEM is text armor around encoded content and may contain public or private material. DER is binary encoding. P7B normally carries certificates and chains. PFX/P12 can include a private key. Treat any private-key export as a sensitive credential. CSP and KSP are provider interfaces for key operations. An HSM [special hardware controlling key use] can keep private keys outside ordinary software storage.

### 2. Lab CA design

An enterprise CA integrates with AD templates and directory policy. A standalone CA does not require AD and is often used for an offline root. A one-tier enterprise root is convenient for this disposable forest. A production hierarchy commonly keeps a root offline and issues through a subordinate CA. Designing publication URLs, backup keys, revocation availability, administrator separation and CA lifetime must precede production issuance. Keep test roots out of personal and production trust stores.

1. Join a dedicated patched CA01 to LAB with its final name and static address. Confirm DNS and time. Before setup plan the CA name, key protection and who is authorized to install and publish in the forest.
2. Server Manager → Add Roles and Features → Active Directory Certificate Services → Certification Authority. Include management tools. Leave Web Enrollment, NDES and other endpoints uninstalled unless a lab needs them.
3. In Configure AD CS select the authorized setup identity → Certification Authority → Enterprise CA → Root CA → create a new private key. Choose a supported KSP and SHA-2 signature. Record an appropriate lab validity period, unique CA name and protected database/log paths. Complete and review.
4. In `certsrv.msc` verify the running service, Issued Certificates, Failed Requests, Pending Requests, Revoked Certificates and Certificate Templates. Record the active certificate and its publication locations. On CL01 check that the intended lab trust chain is available before enrollment.

```powershell
Get-Service CertSvc
certutil.exe -getreg CA\AuditFilter
certutil.exe -getreg CA\CRLPublicationURLs
certutil.exe -getreg CA\CACertPublicationURLs
```

### 3. Turn on the two CA audit controls

On CA01 configure Advanced Audit Policy → Object Access → **Audit Certification Services**, Success and Failure. Then Certification Authority console → right-click CA → Properties → Auditing. Select issue and manage certificate requests for the first test. Review changes to CA configuration and security settings, revocation and CRL publication, backup and restore, service start and stop, and key recovery separately. Record the prior filter. In the lab restart Certificate Services in a planned window after changing the filter. Other requests can be interrupted.

```powershell
auditpol.exe /get /subcategory:"Certification Services"
certutil.exe -getreg CA\AuditFilter
Get-WinEvent -FilterHashtable @{LogName='Security';Id=4885, 4886, 4887, 4888, 4889, 4891;StartTime=(Get-Date).AddHours(-2)} -MaxEvents 30
```

Run the event query again **after** the request. A template object change is written to AD on a DC, so also enable Directory Service Changes with a suitable SACL on the relevant template under Configuration → Services → Public Key Services → Certificate Templates. A CA loading a template and an administrator editing it are different operations.

### 4. Issue one certificate to CL01

1. Create a security group `GG_LabCertComputers` for approved test computers only. Add CL01$ in AD Users and Computers using Object Types → Computers. Refresh computer membership with a planned restart.
2. In `certtmpl.msc` duplicate a compatible Computer template. Call it `LabComputer`. Review compatibility, minimum key requirements, validity, renewal, subject and EKUs. For this test build identity from AD and keep keys nonexportable. Restrict enrollment to the test group. Preserve required CA and administrator read permissions. Review inherited and broad Enroll or Autoenroll grants.
3. In `certsrv.msc` → Certificate Templates → New → Certificate Template to Issue select LabComputer. Replication and client template refresh can take time. Publishing makes it available. A matching principal still needs Read and Enroll.
4. On CL01 as administrator use `certlm.msc` → Personal → Certificates → All Tasks → Request New Certificate → AD enrollment policy → LabComputer → Enroll. Expand any unavailable-template details rather than granting broad permission.
5. Check subject, private key, intended use and chain. On CA01 locate the request in Issued Certificates. Compare Security 4886 request with 4887 issuance using CA and Request ID. Check 4888 denial or 4889 pending separately. An issued certificate may never have been installed or used.

To automate, grant the test group Autoenroll in addition to Read and Enroll. In a GPO scoped to CL01 configure Computer Configuration → Policies → Windows Settings → Security Settings → Public Key Policies → Certificate Services Client – Auto-Enrollment. Enable renewal/pending/revocation management and template updates as appropriate. Refresh policy and use `certutil.exe -pulse` for a machine enrollment check. A valid existing certificate may suppress a new request. Inspect CertificateServicesClient channels on CL01. Use CAPI2/Operational for detailed chain-building evidence during a short reproduction.

### 5. Apply the same reasoning to LDAPS and AD FS

A DC's LDAPS certificate needs a matching DC DNS name, Server Authentication use, trusted chain and accessible private key in a supported machine or service store. Select a suitable DC template. Confirm TCP 636, then connect with `ldp.exe` using the exact DC name and SSL. A successful TCP probe alone cannot validate the certificate. For AD FS use a service TLS certificate covering `fs.lab.example`. The preceding general computer exercise does not automatically issue that alias.

Before planned renewal inventory bindings, service key access and relying applications. Install a replacement, update bindings through the product's tooling, test from a fresh client and retain rollback until confirmed. For a disposable revoked test certificate use the CA console to revoke the correct serial, publish an updated CRL and verify distribution and client status. Cached status can delay visible effects. Revocation does not remove an already installed key.

NDES translates SCEP requests from supported devices. Enrollment policy and enrollment web services provide additional remote enrollment paths. An online responder answers OCSP queries. Key archival and recovery require protected recovery-agent keys. Each service adds a trust and auditing requirement. Review overly broad template editing, requester-controlled names, authentication-capable EKUs, enrollment agent rights, CA permissions and exposed web endpoints together. A 4887 alone is not a private-key export event. For suspected export examine endpoint processes, certificate storage, file creation and approved key-management records.

## Verify

Check the issued certificate chain, purpose and private key on CL01, then pair 4886 and 4887 by CA and request ID.

## Troubleshooting

| Symptom | Likely cause | Fix |
|---|---|---|
| Template unavailable | Unpublished or no Enroll right | Check the issuing CA template list and effective template permissions. |
| No CA audit records | Only one auditing layer active | Check the CA filter and effective Certification Services auditing. |

## References

- Continue with [AD FS and application sign-in](../../ad-fs/docs/ad-fs-complete.md).
- [Install the Certification Authority on Windows Server](https://learn.microsoft.com/en-us/windows-server/networking/core-network-guide/cncg/server-certs/install-the-certification-authority) · Microsoft
- [Secure, Delegate, Audit AD CS Administration - Windows Server](https://learn.microsoft.com/en-us/windows-server/identity/ad-cs/secure-delegate-audit-certification-authority) · Microsoft
- [Manage Certificate Templates in Windows Server](https://learn.microsoft.com/en-us/windows-server/identity/ad-cs/manage-certificate-templates) · Microsoft
- [Configure AIA and Path Validation in AD CS - Windows Server](https://learn.microsoft.com/en-us/windows-server/identity/ad-cs/configure-certificate-path-validation-revocation-policy) · Microsoft
- [Enable Lightweight Directory Access Protocol (LDAP) over Secure Sockets Layer (SSL) - Windows Server](https://learn.microsoft.com/en-us/troubleshoot/windows-server/identity/enable-ldap-over-ssl-3rd-certification-authority) · Microsoft
- [Configure Certificate Auto-Enrollment for Network Policy Server](https://learn.microsoft.com/en-us/windows-server/networking/core-network-guide/cncg/server-certs/configure-server-certificate-auto-enrollment) · Microsoft
- [Securing PKI: Monitoring Public Key Infrastructure](https://learn.microsoft.com/en-us/previous-versions/windows/it-pro/windows-server-2012-R2-and-2012/dn786432%28v%3Dws.11%29) · Microsoft archive
- [5136(S) A directory service object was modified. - Windows 10](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/event-5136) · Microsoft
# Follow one certificate from request to authentication

> **Status:** draft · **Last tested:** pending Windows lab · **Applies to:** Windows Server 2022 and Windows 11

## Goal

Identify certificate authority, template and request ID from request through issue. Check a certificate chain, purpose, host name, private key location and expiry.

## Prerequisites

- One Windows member server or workstation with access to a lab certification authority.
- [Windows lab overview](../../overview/docs/overview-complete.md) and [Certificates and AD CS](#certificates-and-ad-cs).
- [AD CS issuance and template auditing](../../logging/docs/logging.md#69-ad-cs-issuance-and-template-auditing).

## Steps

A certificate binds a public key to a stated identity under an issuer's policy. A certificate being present, trusted, usable for a purpose and accepted as an account are four separate results. Use an approved **public certificate only** for external validation. Never issue or revoke a production certificate for a log test.

### 1. Identify the object before installing it

Symmetric encryption uses shared secret material to protect data. Asymmetric systems separate a public key from a private key. A hash is a digest [a fixed-length summary of bytes]. A signature can establish integrity and possession of the signing key when verified against a trusted public key. TLS uses these building blocks through the platform's supported libraries.

| Item | Operational interpretation |
|---|---|
| X.509 subject, CN and SAN | Subject describes the holder. Modern hostname verification checks applicable Subject Alternative Names. A matching common name alone is insufficient |
| Issuer and serial | Identify a certificate within an issuer. Normalize serial format and byte order before comparing products |
| Thumbprint | Digest of a particular certificate. Renewal can change it. A match identifies a copy without proving private key possession or trust |
| Key Usage and EKU | Permitted operations and application purposes, such as server authentication or client authentication. Check actual application requirements |
| AIA and CDP | Locations for issuer information and revocation lists. OCSP provides status from a responder. Test reachability from the relying service |
| Validity, renewal and revocation | Check the clock, chain, expiration, status freshness and application policy. Pinning [restricting expected keys or certificates] adds a dependency during rollover |
| CER / CRT, PEM / DER | File suffixes are hints. DER is a binary encoding. PEM is a text representation that can contain different objects. Inspect content safely |
| P7B, PFX/P12, KEY | P7B commonly carries certificates and chain data. PKCS#12 can include a private key. A KEY file may contain sensitive private material. Keep these off shared report paths |
| CSR | A certificate signing request conveys a public key and requested identity. The issuer decides what may be certified. The request does not grant trust |

### 2. Inspect the local certificate stores

On CL01 compare `certmgr.msc` (current user) with `certlm.msc` (computer). In MMC choose the intended account before adding Certificates. Personal holds usable identities, Intermediate Certification Authorities assists chain building, Trusted Root Certification Authorities establishes trust anchors and Trusted Publishers serves publisher trust decisions. A self-signed certificate alone does not establish external trust.

```powershell
# Computer store
Get-ChildItem Cert:\LocalMachine\My |
    Select-Object Subject, Issuer, SerialNumber, Thumbprint, NotBefore, NotAfter, HasPrivateKey

# Current user store
Get-ChildItem Cert:\CurrentUser\My | Select-Object Subject, NotAfter, HasPrivateKey

# Detailed inspection
certutil.exe -store My
certutil.exe -user -store My
```

On an approved **public certificate only** use `certutil.exe -dump .\lab.cer` and `certutil.exe -verify .\lab.cer`. Use `-urlfetch` only with authorized distribution endpoints. Validate under the intended service identity. A private key present under the computer account can still be unreadable by the service.

### 3. Map the issuing path

A one-tier lab combines root and issuing roles. A two-tier design can keep the root offline and use an online subordinate issuing CA. Enterprise CAs integrate with AD templates. Standalone CAs have a different request and approval model.

Separate CA administration, certificate management, enrollment and backup responsibilities. Protect the CA signing key, database, registry settings and revocation publication plan independently.

### 4. Inspect and test a template

1. Inspect a disposable template in `certtmpl.msc`. Check compatibility and template version, subject source, SAN rules, EKU, validity, renewal window, private key export policy, key provider, manager approval, authorized signatures and security. Read, Enroll, Autoenroll and control of the template are distinct rights.

2. Compare `certutil.exe -catemplates` on the issuing CA. The template must also be offered by the CA. On a test OU use Computer Configuration → Policies → Windows Settings → Security Settings → Public Key Policies → Certificate Services Client – Auto-Enrollment. Review renewal and template update choices. Confirm the test computer can read and enroll.

3. Reapply the test policy. Use the normal Certificates enrollment wizard or `certutil.exe -pulse` on a prepared client to trigger evaluation. A current valid certificate may require no new request. For an approved INF-based workflow, `certreq.exe -new` creates a request, `-submit` sends it, `-retrieve` obtains a pending result by request ID and `-accept` associates an issued certificate with the original key context.

4. Follow [4886, 4887, 4888 and 4889](../../logging/docs/logging.md#69-ad-cs-issuance-and-template-auditing) by CA and request ID. Compare the request, requester, template, subject, decision and serial in Issued Certificates. Compare client result with the intended binding and use.

5. After a planned lab renewal validate application use of the new serial before retiring the previous binding. For a disposable revoked certificate confirm updated CRL or OCSP information and how cached clients respond. Remove only the pilot policy and template assignment.

### 5. Additional role services and controls

Web Enrollment provides a browser enrollment surface. Enrollment Policy Web Service distributes policy. Enrollment Web Service handles requests over HTTPS. NDES [Network Device Enrollment Service] provides SCEP for eligible devices. Online Responder provides OCSP status. Install only required roles. Review TLS, authorized identities and request approval separately for each.

Key archival requires an eligible template, configured CA and approved key recovery agents. A CA backup alone does not recover every user's private key.

### 6. Smart card and certificate-based Kerberos

Smart card logon and certificate-based Kerberos (PKINIT) require more than a certificate with a familiar user name. On updated DCs follow current strong mapping requirements in KB5014754. Check SID extension or supported strong explicit mappings, trust and DC certificate suitability. Historical weak name-based assumptions can fail. Compare KDC messages and 4768 certificate fields when populated.

LDAPS additionally requires a suitable server identity and chain on the client side.

### 7. ESC review and configuration evidence

For an ESC [AD CS configuration risk category] review, document who can request authentication-capable templates, control names, write enrollment policy, manage CA security, operate enrollment endpoints or export keys. Review overly broad rights and missing endpoint protections through configuration evidence.

Pair template changes (5136) with CA reload evidence (4898–4900). Issuance alone cannot prove use or private key export. See [the cross-host exercise](../../detections/docs/detections-complete.md).

## Verify

- The certificate subject, issuer, serial, thumbprint and validity are recorded.
- The chain builds correctly under the intended trust anchor.
- Key Usage and EKU match the application requirement.
- The private key is present and readable by the service identity.
- AIA and CDP locations are reachable from the relying service.
- Template inspection shows the expected rights and settings.
- CA audit events (4886–4889) match the request and issuance.

## Troubleshooting

| Symptom | Likely cause | First check |
|---|---|---|
| Certificate not trusted | Missing chain, wrong store, or untrusted root | Check chain build in `certutil -verify`, confirm root is in Trusted Root store |
| Private key not usable | Key not present, wrong store, or service identity lacks read access | Check `HasPrivateKey`, compare `certlm.msc` with `certmgr.msc` |
| Enrollment fails | Missing Read/Enroll rights, template not offered by CA, or policy not applied | Check template security, `certutil -catemplates`, and GPO application |
| Hostname mismatch | SAN missing or CN-only certificate | Compare certificate SAN with the requested hostname |
| Revocation not checked | CRL or OCSP unreachable, or client policy skips status | Test AIA/CDP reachability, check client revocation settings |
| Smart card logon fails | Weak mapping, missing SID extension, or DC certificate unsuitable | Check KB5014754 requirements, compare 4768 certificate fields |

## References

- [Certificate template concepts](https://learn.microsoft.com/en-us/windows-server/identity/ad-cs/certificate-template-concepts) · Microsoft
- [Manage templates](https://learn.microsoft.com/en-us/windows-server/identity/ad-cs/manage-certificate-templates) · Microsoft
- [SCEP enrollment](https://learn.microsoft.com/en-us/intune/fundamentals/certificates/scep-infrastructure) · Microsoft
- [Microsoft certificate mapping enforcement](https://support.microsoft.com/en-us/servicing/os/windows-server/2022/05/kb5014754-certificate-based-authentication-changes-on-windows-domain-controllers) · Microsoft
- [Kerberos certificate fields](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/event-4768) · Microsoft
- [CA migration and recovery](https://learn.microsoft.com/en-us/windows-server/identity/ad-cs/migrate-certification-authority) · Microsoft
- Continue with [AD FS and application sign-in](../../ad-fs/docs/ad-fs-complete.md).
- [Windows course map](../../overview/docs/overview-complete.md#windows-course-map) · [Windows logging book](../../logging/docs/logging.md)

---

## Certificate operator's tool and command map

| Need | GUI | PowerShell/native |
|---|---|---|
| User vs computer store | certmgr.msc vs certlm.msc | Get-ChildItem Cert:\CurrentUser, Cert:\LocalMachine |
| Request/renew | MMC Certificates enrollment | Get-Certificate; certreq.exe |
| CA management | certsrv.msc | ADCSAdministration, certutil |
| AD template | certtmpl.msc | Get-CATemplate (published templates), AD directory read with approved ACL |
| Issuer health and publication | pkiview.msc | certutil -ping, certutil -verify (approved sample) |
| Trust/send certificate | MMC export public certificate only | Export-Certificate, Import-Certificate under authorized trust policy |
| TLS binding | IIS Manager / applicable service | Get-WebBinding, netsh http show sslcert (HTTP.sys bindings, not all TLS apps) |

```powershell
Get-ChildItem Cert:\LocalMachine\My | Select Subject,Issuer,Thumbprint,NotBefore,NotAfter,HasPrivateKey
Get-ChildItem Cert:\LocalMachine\Root | Select -First 10 Subject,Thumbprint,NotAfter
Get-Command -Module PKI
netsh.exe http show sslcert
```

HasPrivateKey indicates association, not that the service account can use it. Store scope, certificate chain, identity SAN, EKU, expiration, revocation status, key ACL, binding and app policy are separate decisions. Test the actual intended hostname using a supported TLS client; port reachability alone is insufficient. Report expiring certificates by date and service dependency without exporting keys. Schedule an inventory under the account with permission to see intended stores and verify fresh results; don't automatically renew or replace bindings based on expiration alone. See [Task Scheduler](../../scheduled-tasks/docs/task-scheduler-reference.md) and [PowerShell](../../powershell/docs/powershell-complete.md#111-find-every-command-available-to-your-windows-installation).
