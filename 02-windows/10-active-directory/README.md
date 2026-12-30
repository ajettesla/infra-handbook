# 10 Active Directory and Group Policy

[← 09 Networking](../09-networking/README.md) · [All chapters](../README.md) · [11 Windows authentication →](../11-authentication/README.md)

Read the foundation first, then the numbered implementation lessons. Complete the core domain before optional application-directory and content-protection roles.

| Lesson | What you learn |
|---|---|
| [10.00 Active Directory Domain Services](../active-directory/docs/active-directory-complete.md) | Build the forest, join clients and follow identity from directory to resource |
| [10.01 Directory engine, schema and LDAP](../active-directory/docs/directory-engine-ldap.md) | ESE, naming contexts, schema, object identities, filters, LDP and direct LDAP |
| [10.02 Identity lifecycle and delegation](../active-directory/docs/identity-lifecycle.md) | Users, groups, computer/service accounts, password policy, exact scope and permissions |
| [10.03 Replication, topology and trusts](../active-directory/docs/replication-topology.md) | DC locator, sites, metadata, Repadmin, DCDiag, GC/RODC and role lifecycle |
| [10.04 Directory audit and operations](../active-directory/docs/directory-audit-operations.md) | Audit categories, 5136/4662, LDAP logs, diagnostic settings and health inventory |
| [10.05 Group Policy internals](../active-directory/docs/group-policy.md) | GPC/GPT, version, precedence, CSE, native commands and client evidence |
| [10.06 Advanced Group Policy projects](../active-directory/docs/group-policy-advanced.md) | Filtering, WMI, loopback, Preferences, audit policy and rollback |
| [10.07 AD Lightweight Directory Services](../active-directory/docs/ad-lds.md) | Independent LDAP instance, application partition, service and secure bind |
| [10.08 AD Rights Management Services](../active-directory/docs/ad-rms.md) | Rights licenses, cluster, IIS, client enforcement and logs |
| [10.09 Integrated lab checklist](../active-directory/docs/ad-lab-checklist.md) | Alternate initial provisioning, end-to-end verification, cleanup and evidence |

**Scripts:** [New-LabDirectory.ps1](../active-directory/scripts/New-LabDirectory.ps1) (empty lab only) · [Get-DirectoryHealthSnapshot.ps1](../active-directory/scripts/Get-DirectoryHealthSnapshot.ps1) (read-only).

**Connected chapters:** [04 Accounts](../04-accounts/README.md) · [09 Networking](../09-networking/README.md) · [17.02 Audit Policy](../logging/docs/audit-policy-reference.md) · [22 Backup and recovery](../recovery/docs/backup-bare-metal-forest.md). Study authentication and certificates before deploying certificate-dependent roles.

## Source folder

[active-directory/](../active-directory/) — existing file paths retained; lesson numbers now follow the deeper AD-first reading order.
