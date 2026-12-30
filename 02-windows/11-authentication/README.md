# 11 Windows authentication

[← 10 Active Directory and Group Policy](../10-active-directory/README.md) · [All chapters](../README.md) · [12 Active Directory Certificate Services →](../12-certificates/README.md)

**Start here:** [Authentication](../authentication/docs/authentication-complete.md)

## Read in order

| Lesson | What you will learn |
|---|---|
| [11.00 Foundation and the Reports lab](../authentication/docs/authentication-complete.md) | Connect local sign-in, domain tickets, resource authorization and audit evidence. |
| [11.01 Local sign-in and logon sessions](../authentication/docs/local-logon-sessions.md) | Winlogon, LSA, SAM, credential providers, tokens, logon types and cached domain logon. |
| [11.02 Kerberos and ticket lifecycle](../authentication/docs/kerberos-ticket-lifecycle.md) | AS/TGS/AP, keys, SPNs, ticket cache, policy, errors and klist/setspn. |
| [11.03 NTLM, Negotiate and trust](../authentication/docs/ntlm-negotiate.md) | Challenge/response, SSPI negotiation, Netlogon, signing and staged NTLM reduction. |
| [11.04 Service authentication and delegation](../authentication/docs/service-authentication-delegation.md) | SMB, LDAP, IIS, RDP, WinRM, SSH, NPS, SPN configuration and double-hop. |
| [11.05 Credential protection](../authentication/docs/credential-protection.md) | Saved credentials, DPAPI, smart cards, Windows Hello, LSA protection and Credential Guard. |
| [11.06 Authentication auditing and investigation](../authentication/docs/authentication-evidence.md) | Audit policy, event IDs, XML fields, correlation, missing events and defensive investigation. |

## Prerequisites and related chapters

- [04 Accounts and permissions](../04-accounts/README.md), [09 Networking](../09-networking/README.md) and [10 Active Directory](../10-active-directory/README.md).
- [Audit policy by subcategory](../logging/docs/audit-policy-reference.md) for enabling evidence; [17 Logging](../17-logging/README.md) and [18 Collection](../18-collection/README.md) for the pipeline.
- [12 AD Certificate Services](../12-certificates/README.md) for certificate enrollment, then [13 AD FS](../13-ad-fs/README.md) for federation.

## Lab script

[Get-AuthenticationEvidence.ps1](../authentication/scripts/Get-AuthenticationEvidence.ps1) — bounded local Security event metadata, with explicit query result status. Run separately on the appropriate hosts; no audit-policy or credential-store changes. Live Windows validation pending.

## Source folder

[authentication/](../authentication/) — original lesson, script and configuration paths remain in place so existing links and automation keep working.
