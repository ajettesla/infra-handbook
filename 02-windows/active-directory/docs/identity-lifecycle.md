# 10.02 — Domain identities, provisioning, groups and delegated rights

[← 10.01 Directory engine and LDAP](directory-engine-ldap.md) · [Chapter guide](../../10-active-directory/README.md) · [10.03 Replication and topology →](replication-topology.md)

**Lab:** DC01 and a management member in lab.example with AD RSAT and test OU. Read [local accounts, SIDs, tokens and ACLs](../../accounts/docs/accounts-complete.md). Domain administration is not local administration. Live validation pending.

## 1. Identity types and lifecycle

An account is a security principal, not just a name. Its SID identifies it to ACLs. A computer account represents a machine's domain trust and has its own periodically changed secret. Services may use a computer account, domain user, standalone MSA or group MSA (managed service account). Contacts store address information but cannot sign in as principals. Groups may be security-enabled or distribution-only.

```mermaid
flowchart LR
    A["Approved onboarding"] --> B["Create disabled account in OU"]
    B --> C["Assign role groups and settings"]
    C --> D["Set secret and enable"]
    D --> E["Authenticate"]
    E --> F["Fresh token and resource sessions"]
    F --> G["Role change / departure"]
    G --> H["Remove access and disable"]
    H --> I["Revoke dependent sessions where supported"]
    I --> J["Retain or delete by policy"]
```

A recreated account name does not restore the old SID. Disabling does not instantly revoke all already-issued tickets, tokens or app sessions. Review ownership, data retention, services and delegated roles before deletion.

| Operation | AD command | Meaning |
|---|---|---|
| Create | `New-ADUser` | Directory object, SID, attributes |
| Find/read | `Get-ADUser`, `Get-ADObject` | No mutation |
| Modify | `Set-ADUser` | Selected attributes |
| Rename | `Rename-ADObject` | RDN |
| Move | `Move-ADObject` | Parent OU (policy/ACL may change) |
| Disable/enable | `Disable-ADAccount` / `Enable-ADAccount` | Account state |
| Unlock | `Unlock-ADAccount` | Lockout state, not cause |
| Change/reset password | `Set-ADAccountPassword` | Account secret; different permissions |
| Expiration | `Set-ADAccountExpiration` / `Clear-ADAccountExpiration` | Account, not password expiry |
| Delete/restore | `Remove-ADUser` / `Restore-ADObject` | Object lifecycle and eligible recovery |

ADAC PowerShell History shows console-generated commands; review them before reusing. Pin one writable DC with -Server.

## 2. Lab — create, read, modify and remove a disabled user

Use the existing People OU and an approved administrator. This does not modify Priya or enable a login.

```powershell
$dc = 'DC01.lab.example'
$domain = Get-ADDomain -Server $dc
if ($domain.DNSRoot -ne 'lab.example') { throw 'Private lab only' }
$ou = "OU=People,OU=Lab,$($domain.DistinguishedName)"
Get-ADOrganizationalUnit -Identity $ou -Server $dc -ErrorAction Stop
$sam = 'lab-' + [guid]::NewGuid().ToString('N').Substring(0,12)
if (Get-ADUser -Server $dc -Filter "SamAccountName -eq '$sam'") { throw 'Name collision' }
$user = New-ADUser -Name $sam -SamAccountName $sam -UserPrincipalName "$sam@lab.example" -Path $ou -Enabled $false -Description 'Temporary handbook account' -Server $dc -PassThru -ErrorAction Stop
try {
    Get-ADUser -Identity $user.ObjectGUID -Server $dc -Properties Enabled,Description,userAccountControl |
        Format-List Name,ObjectGUID,SID,DistinguishedName,Enabled,Description,userAccountControl
    Set-ADUser -Identity $user.ObjectGUID -Server $dc -Department 'Training' -Description 'Updated lab marker'
    Get-ADUser -Identity $user.ObjectGUID -Server $dc -Properties Description,Department
    Read-Host 'Inspect audit evidence on DC01, then Enter'
} finally {
    if ((Read-Host 'Keep disabled account for PSO exercise? type KEEP or press Enter to remove') -ne 'KEEP') {
        Remove-ADUser -Identity $user.ObjectGUID -Server $dc -Confirm
    }
}
```

Record GUID if retained and clean up after section 4. Audit 4720 (create), 4738 (change), 4726 (delete) require user account auditing; 5136 requires appropriate DS Changes policy and SACL. See [10.04](directory-audit-operations.md).

### 2.1 Attribute operations

| Set-ADUser option | Effect |
|---|---|
| `-Description ...` | Replace named single value |
| `-Add @{attribute=value}` | Add value(s) |
| `-Remove @{attribute=value}` | Remove only selected values |
| `-Replace @{attribute=value}` | Replace entire value set |
| `-Clear attribute` | Clear attribute |
| `-WhatIf` | Preview, not proof of permission or success |

Use LDAP display names for generic attributes. For multivalued attributes read old values first; prefer precise changes over replacement. Do not write calculated/system-owned attributes. Use specialized group/account cmdlets.

## 3. Groups, scope, and effective membership

Scope is not an ACL. Security-enabled groups can be used in ACLs, subject to scope/trust rules. Distribution groups ordinarily do not grant resource permissions.

| Scope | Membership | Resource permissions |
|---|---|---|
| Global | Eligible accounts/global groups from same domain | Within domains trusting it |
| Universal | Eligible accounts/global/universal groups from forest | Forest and trusting domains; GC implications |
| Domain Local | Eligible principals from trusted domains, applicable local groups in same domain | Own domain resources |

```mermaid
flowchart LR
    U["Priya"] --> G["GG_ReportReaders (global role)"]
    G --> D["DL_FS01_Reports_Read (domain local)"]
    D --> P["Reports permission"]
    P --> R["FS01 checks share + NTFS ACL"]
```

AGDLP means Accounts → Global → Domain Local → Permission. AGUDLP introduces Universal groups when multi-domain aggregation warrants them. Group changes, AD replication, token refresh and actual resource access occur separately.

```powershell
Get-ADGroup -Identity GG_ReportReaders -Server $dc -Properties Member |
    Select-Object Name,GroupScope,GroupCategory,SID,Member
Get-ADGroupMember -Identity DL_FS01_Reports_Read -Server $dc
Get-ADGroupMember -Identity DL_FS01_Reports_Read -Recursive -Server $dc
Get-ADPrincipalGroupMembership -Identity priya -Server $dc |
    Select-Object Name,GroupScope,GroupCategory
whoami.exe /user
whoami.exe /groups
```

Run whoami on CL01 as the actual test principal, not a different administrator. A group change can replicate while an existing token remains stale. Reauthenticate and create fresh service connection as appropriate. Recursive output does not include all token conditions or target ACL decisions. Primary group isn't necessarily represented by MemberOf.

Create groups with `New-ADGroup -Name ... -GroupScope Global -GroupCategory Security -Path ...`; add/remove with `Add-ADGroupMember -Identity ... -Members ...` and `Remove-ADGroupMember`. Inspect group ID and member ID before a mutation; never remove all members to undo one change. Security group addition/removal events: 4728/4729 global, 4732/4733 local, 4756/4757 universal.

## 4. Password policy, fine-grained policy, and lockout

Domain-user password/lockout policy generally comes from domain-level policy. An OU-linked member policy normally affects local accounts, not arbitrary domain users. Password Settings Objects (PSOs) implement fine-grained policies for eligible users/global security groups, not OUs. Directly assigned PSO takes precedence over group-associated PSO; the lowest precedence number among applicable PSOs of that category wins, with ties resolved by the directory.

```powershell
Get-ADDefaultDomainPasswordPolicy -Server $dc
Get-ADFineGrainedPasswordPolicy -Filter * -Server $dc |
    Select-Object Name,Precedence,MinPasswordLength,LockoutThreshold,MaxPasswordAge
Get-ADUserResultantPasswordPolicy -Identity priya -Server $dc
Get-ADUser -Identity priya -Server $dc -Properties PasswordLastSet,PasswordExpired,LockedOut,AccountExpirationDate,msDS-UserPasswordExpiryTimeComputed |
    Select-Object SamAccountName,PasswordLastSet,PasswordExpired,LockedOut,AccountExpirationDate,msDS-UserPasswordExpiryTimeComputed
Search-ADAccount -LockedOut -UsersOnly -Server $dc
Search-ADAccount -AccountDisabled -UsersOnly -SearchBase $ou -Server $dc
```

No resultant PSO normally means default domain policy. Some computed times use special sentinel values; do not blindly convert every number with FromFileTime. lastLogonDate is approximate replicated tracking; lastLogon is per-DC. For precise latest relevant lastLogon query all appropriate healthy DCs and compare maximum. Service accounts may not log on interactively.

### 4.1 PSO experiment on only the disabled lab user

Retain the user from section 2. Use its GUID. This example configures a test PSO with explicit values on a disabled disposable identity; it is not a production policy recommendation. Do not modify global/default policy.

```powershell
$test = Get-ADUser -Identity (Read-Host 'GUID of your disabled lab user') -Server $dc -ErrorAction Stop
if ($test.Enabled -or $test.SamAccountName -notlike 'lab-*' -or $test.DistinguishedName -notlike ("*," + $ou)) { throw 'Dedicated disabled lab account required' }
$psoName = 'HandbookPSO-' + [guid]::NewGuid().ToString('N')
$pso = New-ADFineGrainedPasswordPolicy -Name $psoName -Precedence 100 -ComplexityEnabled $true -MinPasswordLength 16 -PasswordHistoryCount 24 -MinPasswordAge (New-TimeSpan -Days 1) -MaxPasswordAge (New-TimeSpan -Days 90) -LockoutThreshold 5 -LockoutDuration (New-TimeSpan -Minutes 15) -LockoutObservationWindow (New-TimeSpan -Minutes 15) -ReversibleEncryptionEnabled $false -Server $dc -PassThru
try {
    Add-ADFineGrainedPasswordPolicySubject -Identity $pso -Subjects $test -Server $dc
    Get-ADFineGrainedPasswordPolicySubject -Identity $pso -Server $dc
    Get-ADUserResultantPasswordPolicy -Identity $test -Server $dc
} finally {
    Remove-ADFineGrainedPasswordPolicySubject -Identity $pso -Subjects $test -Server $dc -Confirm:$false
    Remove-ADFineGrainedPasswordPolicy -Identity $pso -Server $dc -Confirm
}
```

If another directly assigned PSO has higher precedence the test may not be resultant. Do not alter it. Verify test PSO no longer exists, then delete the exact disposable user GUID if still retained.

### 4.2 Password reset versus change

Changing a password typically uses the old password or the current authenticated context; a reset is administrative and uses the Reset Password extended right. Use a secure prompt, not plaintext history. The following commands are commented for review, not to run on a real account.

```powershell
# $test must be your approved disposable account
# Set-ADAccountPassword -Identity $test -Server $dc -Reset -NewPassword (Read-Host 'New initial password' -AsSecureString)
# Set-ADUser -Identity $test -Server $dc -ChangePasswordAtLogon $true
# Unlock-ADAccount -Identity $test -Server $dc
```

4723 = attempt to change password; 4724 = attempt to reset; 4740 = locked; 4767 = unlocked. Check success/failure, caller computer and SID. Old credentials in a service, scheduled task, mapped drive or app can cause repeated lockout; resetting again does not fix that source.

## 5. Machine and service identities

Domain join creates/reuses a computer account and establishes a machine secure channel with a shared secret. On a member, not a DC:

```powershell
Test-ComputerSecureChannel -Verbose
nltest.exe /sc_query:lab.example
Get-ADComputer -Identity CL01 -Server $dc -Properties DNSHostName,PasswordLastSet,ServicePrincipalName,Enabled |
    Select-Object Name,DNSHostName,PasswordLastSet,ServicePrincipalName,Enabled
```

SPN identifies a service and its account. Duplicate/wrongly assigned SPN can impede Kerberos. Read specific service records with `setspn -Q cifs/FS01.lab.example` and machine SPNs with `setspn -L LAB\FS01`. HOST mappings can cover some service classes; missing explicit entry alone does not prove failure. Check actual ownership and approved naming before editing SPNs.

| Identity | Operating scope |
|---|---|
| LocalSystem / NetworkService | Built-in; network authentication commonly uses computer identity |
| LocalService | Built-in; normally anonymous network identity |
| Domain user | AD DS; owners manage rotation and dependencies |
| sMSA | AD DS, single eligible host |
| gMSA | AD DS, approved hosts, managed secret using KDS |
| dMSA | New Server 2025 capability with extra prerequisites; not Server 2022 assumption |

```powershell
Get-ADServiceAccount -Filter * -Server $dc -Properties DNSHostName,PrincipalsAllowedToRetrieveManagedPassword |
    Select-Object Name,ObjectClass,DNSHostName,PrincipalsAllowedToRetrieveManagedPassword
Get-KdsRootKey | Select-Object KeyId,EffectiveTime
```

Use the main [gMSA project](active-directory-complete.md#143-gmsa-group-managed-service-account) for eligible-host group, installation and Test-ADServiceAccount. KDS root key propagation requires planning; don't backdate production keys to bypass waiting. [Windows LAPS](active-directory-complete.md#142-windows-laps) manages local administrator credentials, not service identities. Never export managed password data alongside ordinary inventory.

## 6. Delegation: rights at object and attribute granularity

Directory objects have security descriptors: owner, DACL (permissions), SACL (audit). ACEs can grant general rights, specific attributes, property sets, extended rights or creation/deletion of particular child classes. ObjectType/InheritedObjectType GUIDs can refer to schema objects or control-access rights. Effective access depends on token, ACE order, inheritance and protected objects.

```powershell
$ou = 'OU=People,OU=Lab,DC=lab,DC=example'
dsacls.exe "$ou"
# AD provider normally targets a DC selected for the drive
$acl = Get-Acl -LiteralPath "AD:\$ou"
$acl.Access |
    Select-Object IdentityReference,ActiveDirectoryRights,AccessControlType,
        ObjectType,InheritedObjectType,InheritanceType,IsInherited
```

Scope AD provider/DC explicitly when comparing replicas. `GenericAll` grants broad control, `WriteDacl` can alter permissions, `WriteOwner` changes ownership, and extended rights can perform privileged operations. Do not grant broad control for convenience.

**Helpdesk exercise:** follow the [main delegation lab](active-directory-complete.md#124-delegate-ad-administrative-control-without-domain-admin). Record test OU DACL with ADUC Advanced Features. Delegate only reset-password operation to test helpdesk group. Inspect added ACEs; use separate ordinary helper with fresh token. Verify success on a disposable in-scope user and denial on an out-of-scope disposable user. Remove only exact added ACEs and compare original DACL. A 4724 event requires appropriate audit settings.

AdminSDHolder is the protected ACL reference for designated privileged accounts/groups; SDProp periodically enforces protected behavior. OU inheritance may not apply. adminCount can remain after membership changes; it does not prove current privilege. Do not edit the template to fix ordinary helpdesk access.

**Check yourself:** why doesn't recreating the same user restore access? Why might replicated group membership not affect existing sessions? How does an extended reset-password right differ from generic write access?

**References:** [ActiveDirectory module](https://learn.microsoft.com/en-us/powershell/module/activedirectory/) · [Fine-grained password policies](https://learn.microsoft.com/en-us/windows-server/identity/ad-ds/get-started/adac/fine-grained-password-policies) · [Delegation wizard](https://learn.microsoft.com/en-us/windows-server/identity/ad-ds/manage/delegation-control-wizard) · [gMSA](https://learn.microsoft.com/en-us/windows-server/identity/ad-ds/manage/group-managed-service-accounts/group-managed-service-accounts-overview)

[← 10.01 Directory engine and LDAP](directory-engine-ldap.md) · [10.03 Replication and topology →](replication-topology.md)
