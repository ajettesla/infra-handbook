# Identify the user whose permission was checked

Priya signs in to CL01, starts an elevated console and accesses Reports on FS01. The same display name can describe different accounts, and the same account can have several tokens [security contexts attached to a process or thread]. Inspect the decision on the computer that made it.

## Name the identity precisely

| Identifier | Scope | Useful comparison |
|---|---|---|
| SID and RID | A SID identifies a Windows security principal. A typical account SID ends with its RID [relative identifier] following its local machine or domain SID | A name can be reused after deletion. A newly created account normally has a different SID |
| Well-known SID | S-1-5-18 is SYSTEM, S-1-5-19 Local Service, S-1-5-20 Network Service. S-1-5-32-544 identifies built-in Administrators | Localized display names vary. Group membership and token status still matter |
| ObjectGUID, ObjectSID, SIDHistory | GUID identifies a directory object across renames. Security principals have SIDs. SIDHistory can preserve earlier permission matches during migration | Check migration approval, trust filtering and 4765/4766 where applicable |
| UPN and sAMAccountName | User principal name typically looks like user@lab.example. A short name needs its authority, such as LAB\user | UPN suffix can differ from the DNS domain and mailbox address |
| DN and canonical name | `CN=Priya,OU=People,DC=lab,DC=example` and `lab.example/People/Priya` describe location | A move changes location. Join by stable identifier |
| Logon ID and logon GUID | A logon ID is local to a machine and boot period. A populated logon GUID can connect supported authentication events | Do not join zero GUIDs, display names or unrelated computers' logon IDs |

A local user belongs to the local SAM [account database]. A domain account is managed through AD. A personal Microsoft account and a work or school Entra account have different authorities. Check `whoami /user` and `dsregcmd.exe /status` in the user's session. A locally cached profile is a directory of preferences and files. Deleting a profile is different from deleting the account. A roaming profile copies selected state between machines and can introduce sign-in delays or conflicts.

## Follow a token

The sign-in service issues a primary token for the user session. A server thread may use an impersonation token [the caller's context for an operation]. A restricted token can have privileges removed and extra limits. With User Account Control (UAC) in Admin Approval Mode, an administrator can start with a filtered token. Consent or another authorized credential can produce a different elevated context.

```powershell
whoami.exe /all
whoami.exe /groups
whoami.exe /priv
Get-CimInstance Win32_UserProfile | Select-Object SID,LocalPath,Loaded,Special,LastUseTime
(Get-Acl 'C:\LabAudit') | Format-List Owner,AreAccessRulesProtected,AccessToString
```

Use the [disposable folder](../../logging/docs/README.md#615-ntfs-files-and-network-shares). Run the identity commands once normally and once in an approved elevated shell. Compare user SID, Administrators group attributes, privileges and integrity label. A deny-only group can match a denial without granting access. Low, medium, high and system integrity levels separate trust levels. Mandatory Integrity Control can prevent a lower-integrity writer from changing a higher-integrity object even with apparently permissive file rules.

A security descriptor contains ownership, a DACL [access rules] and a SACL [audit and other system rules]. Each ACE [individual rule] has a principal, rights, type and scope. Windows evaluates applicable entries in order against remaining requested rights. Explicit entries normally precede inherited ones, with deny before allow in each applicable group. A blanket rule that every denial wins is unreliable. Check **Properties → Security → Advanced → Effective Access** and test as the intended user. Network shares impose a separate share access check. Compare a read and a write from the client.

## Rights that deserve review

| Right | Operational reason and review question |
|---|---|
| SeBackupPrivilege / SeRestorePrivilege | Backup software can use special read or restore semantics. Restrict to approved agents and operators |
| SeTakeOwnershipPrivilege | Can take ownership. Verify resulting owner and permission changes separately |
| SeSecurityPrivilege | Manages auditing and Security log access. Ordinary readers should use delegated read access where possible |
| SeDebugPrivilege | Debugs processes subject to additional protections. Limit to approved support roles |
| SeImpersonatePrivilege | Lets authorized services act for authenticated clients. Review service need |
| SeLoadDriverPrivilege | Loads or unloads drivers subject to platform controls. Review signer and driver policy |
| SeTcbPrivilege / SeCreateTokenPrivilege | Highly trusted operating system functions. Investigate unexpected assignments |

Compare 4704/4705 (assignment), 4672 (sensitive privileges on a new logon) and 4673/4674 (applicable uses). A token containing a privilege, a currently enabled privilege and an actual operation are three different facts. After a group change create a fresh sign-in for the test. A policy refresh alone need not rebuild an existing token.

## Close the account lifecycle

Use [local users and managed identities](05-accounts-and-permissions.md) and [the DC group exercise](../../logging/docs/README.md#62-ad-accounts-computers-and-groups). For AD check `Get-ADUser -Identity $u.ObjectGUID -Properties Enabled,AccountExpirationDate,LockedOut,PasswordExpired,PasswordLastSet,LastLogonDate`. Lockout, administrative disablement, password expiry and account expiry have distinct causes. LastLogonDate derives from a replicated value that can lag. Check fresh events before concluding an account is dormant.

In AD Administrative Center open the disposable user's properties. Record the account expiration and restrictions. Set a future lab expiration on the disabled test identity, re-read it and restore the original. Compare 4738 with the attribute-specific rule for accountExpires. Use 4723 for password change attempts and 4724 for resets. Avoid creating a lockout for testing. Review membership in Administrators, Backup Operators and Remote Desktop Users separately. Remote Desktop also requires the logon right, no overriding denial, a listener and a permitted network path.

## Sources and next steps

- [Access tokens](https://learn.microsoft.com/en-us/windows/desktop/SecAuthZ/access-tokens)
- [Privilege constants](https://learn.microsoft.com/en-us/windows/desktop/secauthz/privilege-constants)
- [Mandatory integrity control](https://learn.microsoft.com/en-us/windows/win32/secauthz/mandatory-integrity-control)
- [Security identifiers](https://learn.microsoft.com/en-us/windows/win32/secauthz/security-identifiers)
- [Protected accounts](https://learn.microsoft.com/en-us/windows-server/identity/ad-ds/plan/security-best-practices/appendix-c--protected-accounts-and-groups-in-active-directory)
- [Windows course map](../../overview/docs/01-course-map.md) · [Windows logging book](../../logging/docs/README.md)

