# Certificates and AD CS

[Issuance and mapping](13-issuance-and-mapping.md)

[Enable CA auditing, template monitoring and enrollment logs](../../logging/docs/logging.md#69-ad-cs-issuance-and-template-auditing).

> **Status:** draft · **Last tested:** pending Windows lab · **Applies to:** Windows Server 2022 and Windows 11

## Goal

Configure an isolated certification authority, issue a machine certificate and follow the request into the audit log.

## Prerequisites

- A dedicated domain member for the test CA and an authorized enrollment group.
- [Windows lab overview](../../overview/docs/overview-complete.md) and [WMI, WinRM, RDP and SSH](../../remote-management/docs/11-remote-management.md).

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

- Continue with [AD FS and application sign-in](../../ad-fs/docs/13-ad-fs.md).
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
- [Windows lab overview](../../overview/docs/overview-complete.md) and [Certificates and AD CS](12-certificate-services.md).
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

Pair template changes (5136) with CA reload evidence (4898–4900). Issuance alone cannot prove use or private key export. See [the cross-host exercise](../../detections/docs/02-event-sequences.md).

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
- Continue with [AD FS and application sign-in](../ad-fs/docs/13-ad-fs.md).
- [Windows course map](../../overview/docs/01-course-map.md) · [Windows logging book](../../logging/docs/logging.md)