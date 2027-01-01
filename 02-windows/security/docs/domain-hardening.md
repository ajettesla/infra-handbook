# Active Directory and domain hardening

**Chapter 19 · Further study 19.10**

[Main book](security-complete.md) · [Previous → LAPS](windows-laps.md) · [Next → Servicing](patch-management.md)

> Isolated on-premises forest. Administrative tiering, authentication and policy decisions depend on application compatibility and recovery. Live validation pending. Review [AD DS](../../active-directory/docs/active-directory-complete.md), [Kerberos](../../authentication/docs/kerberos-ticket-lifecycle.md), [GPO](../../active-directory/docs/group-policy-advanced.md), [AD CS](../../certificates/docs/certificate-audit-security.md) and [AD FS](../../ad-fs/docs/federation-audit-security.md).

## 1. Protect the authority, not just the workstation

```mermaid
flowchart TD
    A["Dedicated admin account and protected workstation"] --> B["Approved administrative interface"]
    B --> D["DCs / AD authority"]
    D --> P["GPO and identity decisions"]
    P --> S["Member servers"]
    P --> W["Workstations"]
    K["CA / AD FS / privileged service identities"] --> D
    D --> L["Directory and authentication evidence"]
    S --> L
    W --> L
```

The domain controller is the authority for domain identity, so its compromise can affect all participating systems. Protect DCs, AD CS trust, AD FS signing and privileged identity management as an administrative boundary. A privileged-access workstation (PAW) is a dedicated trusted management endpoint, not an ordinary browsing or mail machine. Separate everyday, server and directory administration identities. Restrict which systems privileged users may sign into; plan explicit emergency access. Avoid granting Domain Admins for a routine application.

| Topic | Understand and verify |
|---|---|
| AdminSDHolder / SDProp | Protection of certain privileged directory objects; delegated OU permissions may not apply |
| Groups and delegated ACLs | Membership, nested access, who can change membership/object properties |
| Fine-grained password policy | Password Settings Objects affect eligible users/global security groups; not OUs directly |
| gMSA | Directory-managed service credential; limit retrieval to dedicated service hosts |
| SPN | Maps service instance to its account; uniqueness and correct owner matter |
| Delegation | Kerberos delegation choices affect which identities a service can represent |
| Protected Users | Additional authentication restrictions; test compatibility |
| Authentication policy/silo | Limits authentication contexts for scoped identities under supported conditions |

## 2. Start with read-only inventory

```powershell
Import-Module ActiveDirectory
Get-ADDomain | Select-Object DNSRoot,DomainMode,PDCEmulator
Get-ADForest | Select-Object RootDomain,ForestMode,Domains
Get-ADGroupMember -Identity 'Domain Admins' |
    Select-Object Name,ObjectClass,DistinguishedName
Get-ADDefaultDomainPasswordPolicy
Get-ADFineGrainedPasswordPolicy -Filter *
Get-ADUser -Identity 'Priya' -Properties Enabled,PasswordLastSet,AccountNotDelegated |
    Select-Object SamAccountName,Enabled,PasswordLastSet,AccountNotDelegated
Get-ADServiceAccount -Filter * | Select-Object Name,Enabled
repadmin /replsummary
dcdiag /test:Advertising
```

Use actual identities and local language group name (or the correct group SID). Do not export private credential attributes, entire directory object dumps, or secrets. Review admin-equivalent rights on GPOs, certificate templates, OU ACLs and service owners. Read [certificate auditing](../../certificates/docs/certificate-audit-security.md) for certificate enrollment conditions and [directory auditing](../../active-directory/docs/directory-audit-operations.md) for attribute evidence.

## 3. Harden protocols in phases

LDAP signing provides integrity for applicable LDAP authentication traffic; LDAP channel binding binds supported authentication to the TLS channel and helps prevent relay [forwarding authentication to another service without authorization]. LDAPS is LDAP over TLS; confirm hostname trust, certificate usage and chain, not just an open port. SMB signing provides message integrity/authenticity; SMB encryption adds confidentiality. NTLM restrictions and Kerberos alternatives must be designed after inventory.

```powershell
Get-SmbServerConfiguration |
    Select-Object EnableSMB1Protocol,EnableSMB2Protocol,RequireSecuritySignature,EncryptData
Get-SmbClientConfiguration | Select-Object RequireSecuritySignature
Get-SmbConnection | Select-Object ServerName,ShareName,Dialect,Signed,Encrypted
Get-WinEvent -FilterHashtable @{LogName='Directory Service';Id=2886,2887,2888,2889,3039,3040,3041;
    StartTime=(Get-Date).AddDays(-7)} -MaxEvents 100
```

Run directory event query on a DC with permission. 2887 provides periodic unsigned-bind summary under documented conditions; 2889 provides client detail when suitable LDAP interface diagnostic logging is configured. 2886/2888 and 3039–3041 report signing/channel-binding conditions on relevant builds. Read the message and Microsoft guidance; do not equate all with attack attempts. Diagnostic logging can expose client identities and increase volume.

| Policy location | Pilot consideration |
|---|---|
| Security Settings > Local Policies > Security Options > Domain controller: LDAP server signing requirements | DC-side signing; test client support |
| Domain controller: LDAP server channel binding token requirements | Test TLS-based authentication and older applications |
| Microsoft network server/client: Digitally sign communications (always) | Verify negotiated SMB signing |
| Network security: Restrict NTLM audit settings | Measure dependencies before restriction |
| User Rights Assignment | Review privileged interactive/network/service logon rights and nested membership |

Keep DC-targeting policies distinct from member-server GPOs. Domain controller policy rollout requires coordinated redundant DCs and recovery plan, not merely moving a DC to a test OU. Use an isolated forest for the first end-to-end experiment.

## 4. Lab: one controlled authentication improvement

Create a new lab file share with only test content as in [SMB](../../storage/docs/smb-file-services.md). Verify client/server support, existing GPO, share ACL and a successful normal connection. Create a dedicated GPO linked to only the isolated pilot client OU; require SMB client signing if not already required. Apply with gpupdate /target:computer, verify effective gpresult and reconnect to the lab share using the documented normal account. Compare Get-SmbConnection properties and successful file read. If signing was already required, report no configuration delta rather than claiming a new control. Restore the dedicated test GPO change and normal test access. Do not turn off existing signing to create a contrast.

## 5. Follow evidence by system

| Security events (where configured) | Investigation |
|---|---|
| 4624 / 4625 / 4776 | Logon and NTLM credential validation; identify host and result |
| 4768 / 4769 / 4771 | Kerberos TGT, service ticket and pre-authentication failure on DC |
| 4728 / 4732 / 4756 | Member added to global/local/universal security group |
| 5136 / 4662 | Directory modification/operation if policy and SACL support it |
| 4719 / 4739 | Audit policy/domain policy changes |

Correlate machine, original account SID, target principal, logon context, ticket/service identity and time. Report missing audit coverage, expected service activity and administrative approval separately. See [audit policy reference](../../logging/docs/audit-policy-reference.md) and [collection acceptance](../../collection/docs/collection-validation.md). Forest recovery must be tested with isolated backup restore, not assumed from running replication.

**References:** [AD security best practices](https://learn.microsoft.com/en-us/windows-server/identity/ad-ds/plan/security-best-practices/best-practices-for-securing-active-directory) · [LDAP signing](https://learn.microsoft.com/en-us/troubleshoot/windows-server/active-directory/enable-ldap-signing-in-windows-server) · [SMB signing](https://learn.microsoft.com/en-us/windows-server/storage/file-server/smb-signing).
