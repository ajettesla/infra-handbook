# 13 Active Directory Federation Services

[← 12 Active Directory Certificate Services](../12-certificates/README.md) · [All chapters](../README.md) · [14 Remote management →](../14-remote-management/README.md)

**Start here:** [AD FS and application sign-in](../ad-fs/docs/ad-fs-complete.md)

## Read in order

| Lesson | Learning goal |
|---|---|
| [13.00 Federation foundation and lab map](../ad-fs/docs/ad-fs-complete.md) | Follow the story from domain identity through token validation and evidence. |
| [13.01 Federation fundamentals](../ad-fs/docs/federation-fundamentals.md) | AD DS vs AD FS, IdP, STS, authentication, authorization, sessions, trust and tokens. |
| [13.02 Farm architecture and deployment](../ad-fs/docs/farm-architecture-deployment.md) | HTTP.sys, WID/SQL, gMSA, KDS, SPN, DNS, TLS and first farm. |
| [13.03 SAML and WS-Federation trusts](../ad-fs/docs/saml-wsfed-trusts.md) | Bindings, metadata, identifiers, ACS, trust setup, claims providers and token validation. |
| [13.04 OAuth/OIDC and application groups](../ad-fs/docs/oauth-oidc-appgroups.md) | Authorization code/PKCE, discovery/JWKS, client/API setup, grants and callback validation. |
| [13.05 Claims and authentication policy](../ad-fs/docs/claims-authentication-policy.md) | Acceptance/issuance rules, LDAP claims, access control, roles, MFA, WIA and sessions. |
| [13.06 WAP and farm availability](../ad-fs/docs/wap-scale-network.md) | Split DNS, ports, proxy trust and app publication, secondary nodes and load balancing. |
| [13.07 Federation auditing and security](../ad-fs/docs/federation-audit-security.md) | Audit rights, policy, 1200–1207, request evidence, SIEM correlation and defense. |
| [13.08 Operations and recovery](../ad-fs/docs/federation-operations-recovery.md) | TLS/signing rollover, cmdlet inventory, health script, backup, restore and capstone. |

## Prerequisites and related chapters

- [09 Networking](../09-networking/README.md), [10 AD DS/GPO](../10-active-directory/README.md), [11 Windows authentication](../11-authentication/README.md) and [12 AD CS](../12-certificates/README.md).
- Enable [federation-specific auditing](../ad-fs/docs/federation-audit-security.md) before sign-in tests, then study [17 Logging](../17-logging/README.md) and [18 Collection](../18-collection/README.md).
- [14 Remote management](../14-remote-management/README.md), [15 Server roles](../15-server-roles/README.md) and [22 Recovery](../22-recovery/README.md) extend administration and recovery.

## Read-only script

[Get-AdfsHealthSnapshot.ps1](../ad-fs/scripts/Get-AdfsHealthSnapshot.ps1) — bounded local service, trust, certificate, endpoint and event-header inventory on a federation/proxy host. No private keys, raw token contents or state changes; live Windows validation pending.

## Source folder

[ad-fs/](../ad-fs/) — original lesson, script and configuration paths remain in place so existing links and automation keep working.
