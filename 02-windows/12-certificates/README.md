# 12 Active Directory Certificate Services

[← 11 Windows authentication](../11-authentication/README.md) · [All chapters](../README.md) · [13 Active Directory Federation Services →](../13-ad-fs/README.md)

**Start here:** [Active Directory Certificate Services](../certificates/docs/certificates-complete.md)

## Read in order

| Lesson | Learning goal |
|---|---|
| [12.00 PKI foundation and lab map](../certificates/docs/certificates-complete.md) | Connect trust, issuance, certificate use and evidence in the lab. |
| [12.01 Cryptography, X.509 and stores](../certificates/docs/crypto-trust-stores.md) | Hash/signature/key exchange/TLS, ASN.1, OIDs, file formats, CNG/CSP/KSP and certificate stores. |
| [12.02 CA architecture and deployment](../certificates/docs/ca-architecture-deployment.md) | CertSvc, database, CAPolicy.inf, standalone and enterprise CAs, one-tier and offline-root two-tier implementation. |
| [12.03 Templates and enrollment](../certificates/docs/templates-enrollment.md) | Template tabs and AD attributes, permissions, INF request, approval, autoenrollment and renewal. |
| [12.04 Publication and revocation](../certificates/docs/publication-revocation.md) | AIA/CDP, CRLs, HTTP distribution, delta/OCSP, client validation and URL transitions. |
| [12.05 Certificate-consuming services](../certificates/docs/certificate-service-bindings.md) | IIS, LDAPS, RDP, WinRM, smart cards, NPS/EAP-TLS, AD FS, CEP/CES, NDES and Web Enrollment. |
| [12.06 Terminal command reference](../certificates/docs/certificate-command-reference.md) | certutil, certreq, PKI provider and cmdlets, CA database, registry and administration commands. |
| [12.07 Audit and security](../certificates/docs/certificate-audit-security.md) | All 33 CA event IDs 4868–4900, two audit layers, mask, SACLs, SIEM joins and configuration risks. |
| [12.08 Operations and recovery](../certificates/docs/pki-operations-recovery.md) | Renewal, inventory, backup, migration, recovery, key archival, decommission and capstone. |

## Prerequisites and related chapters

- [10 AD DS and Group Policy](../10-active-directory/README.md) and [11 Authentication](../11-authentication/README.md).
- Before issuing anything, configure [publication](../certificates/docs/publication-revocation.md) and [CA auditing](../certificates/docs/certificate-audit-security.md).
- For evidence and transport: [17 Logging](../17-logging/README.md) and [18 Collection](../18-collection/README.md).
- For applying certificates: [13 AD FS](../13-ad-fs/README.md), [14 Remote management](../14-remote-management/README.md), [15 Server roles](../15-server-roles/README.md).
- [22 Recovery](../22-recovery/README.md) covers wider Windows and forest recovery.

## Read-only PowerShell script

[Get-PkiHealthSnapshot.ps1](../certificates/scripts/Get-PkiHealthSnapshot.ps1) — local certificate expiry metadata, optional CA status/configuration and bounded audit evidence with explicit failure state. No key exports or CA changes; live Windows validation pending.

## Source folder

[certificates/](../certificates/) — original lesson, script and configuration paths remain in place so existing links and automation keep working.
