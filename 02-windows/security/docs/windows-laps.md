# Windows LAPS: local administrative password lifecycle

**Chapter 19 · Further study 19.09**

[Main book](security-complete.md) · [Previous → Boot and encryption](boot-disk-encryption.md) · [Next → Domain hardening](domain-hardening.md)

> On-premises Active Directory only; Windows LAPS requires supported, serviced versions. Disposable forest and client, separate administrative sessions. Live validation pending. Read [accounts](../../accounts/docs/accounts-complete.md) and [AD identity lifecycle](../../active-directory/docs/identity-lifecycle.md).

## 1. Why individual local administrator credentials matter

A local account on PC01 is identified by PC01's local SID authority even if PC02 has an account with the same name. Reused credentials therefore create risk across machines. Windows Local Administrator Password Solution (LAPS) generates a rotating password for the managed local account and backs it up to the selected directory. It is not a password manager for ordinary domain users.

```mermaid
sequenceDiagram
    participant G as Group Policy
    participant C as Managed client
    participant A as Active Directory DC
    participant R as Authorized recovery operator
    G->>C: LAPS policy and target account
    C->>C: Generate random password
    C->>A: Back up password and expiry (authorized computer)
    C->>C: Update local managed account
    R->>A: Request password via delegated rights
    A-->>R: Authorized result (decrypt rights if encrypted)
    C->>C: Policy cycle or requested rotation
```

Legacy Microsoft LAPS used ms-Mcs-AdmPwd and ms-Mcs-AdmPwdExpirationTime. Windows LAPS uses attributes including msLAPS-Password, msLAPS-EncryptedPassword and msLAPS-PasswordExpirationTime. Use Windows LAPS and plan migration from legacy policy, not simultaneous conflicting account management. Encryption of AD-backed passwords requires supported AD functional level (Windows Server 2016 or later); directory read permission and authorized decryption are different rights. DSRM password backup for DC recovery is a separate planned feature; do not enable it casually.

## 2. Deploy in a newly created lab forest

1. Install current servicing updates. On clients/DC verify Get-Command -Module LAPS and supported version. Establish a dedicated workstation OU, a single new lab endpoint and separate recovery/reset groups. Verify current account existence/status; older releases do not automatically create a custom managed account. The built-in administrator is identified by RID 500 if default selection is used.
2. Schema preparation is forest-wide and replicates. Confirm schema ownership, healthy replication, backup and approval. Only in a fresh lab forest preview Update-LapsADSchema -WhatIf if supported; then authorized schema administrator runs Update-LapsADSchema and verifies replication. Schema changes are not reversed just by removing a GPO.
3. Delegate computer self-write permission to the scoped OU; separately grant approved read and expiration-reset permissions. Replace the OU and group names with actual lab objects.

```powershell
Import-Module LAPS
$ou = 'OU=LAPS-Lab,DC=lab,DC=example'
Find-LapsADExtendedRights -Identity $ou
Set-LapsADComputerSelfPermission -Identity $ou
Set-LapsADReadPasswordPermission -Identity $ou -AllowedPrincipals 'LAB\HB-LAPS-Recovery'
Set-LapsADResetPasswordPermission -Identity $ou -AllowedPrincipals 'LAB\HB-LAPS-Reset'
Find-LapsADExtendedRights -Identity $ou
```

Only use dedicated test identities. Review inherited extended rights and group memberships, including custom ACLs. Read permission for encrypted data does not necessarily grant decrypt permission; explicitly choose the approved AD password encryption principal.

4. In GPMC create a GPO linked **only** to the lab OU. Computer Configuration > Policies > Administrative Templates > System > LAPS: Configure password backup directory = Active Directory; choose password length, age and complexity, and supported password encryption/decryption policy. Select managed account setting according to build. Newer automatic account management settings are version-dependent. Do not use a shared account password or configure DSRM management here.
5. Apply and inspect on lab computer.

```powershell
gpupdate /target:computer
Invoke-LapsPolicyProcessing
Get-WinEvent -FilterHashtable @{
    LogName='Microsoft-Windows-LAPS/Operational'
    StartTime=(Get-Date).AddHours(-1)
} -MaxEvents 30 | Select-Object TimeCreated,Id,LevelDisplayName,Message
```

## 3. Verify the entire lifecycle without exporting credentials

On approved management workstation as the lab recovery operator (not in a logged command transcript), inspect metadata only:

```powershell
Get-LapsADPassword -Identity 'CL01' |
    Select-Object ComputerName,Account,PasswordUpdateTime,ExpirationTimestamp,Source,DecryptionStatus,AuthorizedDecryptor
```

This cmdlet can return sensitive credential material. Keep output restricted to explicit metadata. Never export its full objects, use -AsPlainText in automation or include recovered passwords in screenshots. Have an authorized operator validate the managed account using an approved interactive method. Confirm an unrelated test identity cannot recover it; do not grant broader directory permissions to fix a denied request.

Set-LapsADPasswordExpirationTime requests an expiration change in AD, which the endpoint processes; Reset-LapsPassword on the endpoint requests immediate rotation. Invoke-LapsPolicyProcessing requests policy processing. Coordinate one lab rotation with the recovery operator and check timestamps plus local account authentication. Do not rotate an active production emergency account without coordination.

| Event | Windows LAPS Operational meaning |
|---|---|
| 10003 | Policy processing began |
| 10004 | Policy processing succeeded |
| 10005 | Policy processing failed; inspect error |
| 10018 | AD password update succeeded |
| 10020 | Local managed account password update succeeded |

AD directory access/change auditing can complement endpoint events where relevant SACL/subcategory is present; avoid collecting sensitive attribute values. Use [directory audit operations](../../active-directory/docs/directory-audit-operations.md).

Cleanup: retire isolated OU/VM and GPO after checking authorized administrative access; don't remove permissions from shared production OUs. Schema remains unless retiring the entire lab forest. Missing update? Check supported build/module, OU scope, AD write/replication, account selection, functional level, encryption principal and event errors. An endpoint event alone does not prove the authorized recovery operator can retrieve and use the current credential.

**References:** [Windows LAPS overview](https://learn.microsoft.com/en-us/windows-server/identity/laps/laps-overview) · [AD deployment](https://learn.microsoft.com/en-us/windows-server/identity/laps/laps-scenarios-windows-server-active-directory) · [Policy settings](https://learn.microsoft.com/en-us/windows-server/identity/laps/laps-management-policy-settings) · [Event log](https://learn.microsoft.com/en-us/windows-server/identity/laps/laps-management-event-log).
