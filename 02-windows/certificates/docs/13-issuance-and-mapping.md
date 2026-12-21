# Follow one certificate from request to authentication

Use [CA01 and a lab client](12-certificate-services.md). A certificate binds a public key to a stated identity under an issuer's policy. A certificate being present, trusted, usable for a purpose and accepted as an account are four separate results.

## Identify the object before installing it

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

On CL01 compare `certmgr.msc` (current user) with `certlm.msc` (computer). In MMC choose the intended account before adding Certificates. Personal holds usable identities, Intermediate Certification Authorities assists chain building, Trusted Root Certification Authorities establishes trust anchors and Trusted Publishers serves publisher trust decisions. A self-signed certificate alone does not establish external trust.

```powershell
Get-ChildItem Cert:\LocalMachine\My |
    Select-Object Subject,Issuer,SerialNumber,Thumbprint,NotBefore,NotAfter,HasPrivateKey
Get-ChildItem Cert:\CurrentUser\My | Select-Object Subject,NotAfter,HasPrivateKey
certutil.exe -store My
certutil.exe -user -store My
```

On an approved **public certificate only** use `certutil.exe -dump .\lab.cer` and `certutil.exe -verify .\lab.cer`. Use `-urlfetch` only with authorized distribution endpoints. Validate under the intended service identity. A private key present under the computer account can still be unreadable by the service.

## Map the issuing path

A one-tier lab combines root and issuing roles. A two-tier design can keep the root offline and use an online subordinate issuing CA. Enterprise CAs integrate with AD templates. Standalone CAs have a different request and approval model. Separate CA administration, certificate management, enrollment and backup responsibilities. Protect the CA signing key, database, registry settings and revocation publication plan independently.

1. Inspect a disposable template in `certtmpl.msc`. Check compatibility and template version, subject source, SAN rules, EKU, validity, renewal window, private key export policy, key provider, manager approval, authorized signatures and security. Read, Enroll, Autoenroll and control of the template are distinct rights.
2. Compare `certutil.exe -catemplates` on the issuing CA. The template must also be offered by the CA. On a test OU use Computer Configuration → Policies → Windows Settings → Security Settings → Public Key Policies → Certificate Services Client – Auto-Enrollment. Review renewal and template update choices. Confirm the test computer can read and enroll.
3. Reapply the test policy. Use the normal Certificates enrollment wizard or `certutil.exe -pulse` on a prepared client to trigger evaluation. A current valid certificate may require no new request. For an approved INF-based workflow, `certreq.exe -new` creates a request, `-submit` sends it, `-retrieve` obtains a pending result by request ID and `-accept` associates an issued certificate with the original key context.
4. Follow [4886, 4887, 4888 and 4889](../../logging/docs/README.md#69-ad-cs-issuance-and-template-auditing) by CA and request ID. Compare the request, requester, template, subject, decision and serial in Issued Certificates. Compare client result with the intended binding and use. Never issue or revoke a production certificate for a log test.
5. After a planned lab renewal validate application use of the new serial before retiring the previous binding. For a disposable revoked certificate confirm updated CRL or OCSP information and how cached clients respond. Remove only the pilot policy and template assignment.

## Additional role services and controls

Web Enrollment provides a browser enrollment surface. Enrollment Policy Web Service distributes policy. Enrollment Web Service handles requests over HTTPS. NDES [Network Device Enrollment Service] provides SCEP for eligible devices. Online Responder provides OCSP status. Install only required roles. Review TLS, authorized identities and request approval separately for each. Key archival requires an eligible template, configured CA and approved key recovery agents. A CA backup alone does not recover every user's private key.

Smart card logon and certificate-based Kerberos (PKINIT) require more than a certificate with a familiar user name. On updated DCs follow current strong mapping requirements in KB5014754. Check SID extension or supported strong explicit mappings, trust and DC certificate suitability. Historical weak name-based assumptions can fail. Compare KDC messages and 4768 certificate fields when populated. LDAPS additionally requires a suitable server identity and chain on the client side.

For an ESC [AD CS configuration risk category] review, document who can request authentication-capable templates, control names, write enrollment policy, manage CA security, operate enrollment endpoints or export keys. Review overly broad rights and missing endpoint protections through configuration evidence. Pair template changes (5136) with CA reload evidence (4898–4900). Issuance alone cannot prove use or private key export. See [the cross-host exercise](../../detections/docs/02-event-sequences.md).

## Sources and next steps

- [Certificate template concepts](https://learn.microsoft.com/en-us/windows-server/identity/ad-cs/certificate-template-concepts)
- [Manage templates](https://learn.microsoft.com/en-us/windows-server/identity/ad-cs/manage-certificate-templates)
- [SCEP enrollment](https://learn.microsoft.com/en-us/intune/fundamentals/certificates/scep-infrastructure)
- [Microsoft certificate mapping enforcement](https://support.microsoft.com/en-us/servicing/os/windows-server/2022/05/kb5014754-certificate-based-authentication-changes-on-windows-domain-controllers)
- [Kerberos certificate fields](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/event-4768)
- [CA migration and recovery](https://learn.microsoft.com/en-us/windows-server/identity/ad-cs/migrate-certification-authority)
- [Windows course map](../../overview/docs/01-course-map.md) · [Windows logging book](../../logging/docs/README.md)

