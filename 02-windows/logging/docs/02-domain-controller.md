# AD accounts, computers and groups

<span id="turn-on-domain-controller-auditing-and-prove-a-group-change"></span>

**How-to** · Advanced · Server 2022 lab  
[Course home](README.md) · [Lab status](README.md#test-status) · [Glossary](glossary.md)

Follow a new account and a membership change to the domain controller that accepted the write.

## Prerequisites

Use DC01.lab.example in the [isolated AD lab](../../active-directory/docs/09-active-directory.md). A DC [domain controller] validates domain credentials and stores directory data. Changes made through a management console are audited by the DC processing the write. A local group on a workstation is audited by that workstation.

## Steps

### Capture the effective settings on DC01

Open elevated Windows PowerShell 5.1. Use an account permitted to read Security. Only a delegated lab operator should make the example directory changes. Confirm that the AD module is installed and the selected DC is writable. Follow [backup](01-log-types.md) and [Group Policy steps](group-policy.md) before changing policy.

```powershell
Import-Module ActiveDirectory
$dc = 'DC01.lab.example'
Get-ADDomainController -Identity $dc | Select-Object HostName,Site,IsReadOnly
Get-Service NTDS,Kdc,Netlogon
Get-WinEvent -ListLog Security,'Directory Service','DFS Replication' |
    Select-Object LogName,IsEnabled,RecordCount
auditpol.exe /get /category:"Account Management"
auditpol.exe /get /category:"Account Logon"
auditpol.exe /get /category:"DS Access"
auditpol.exe /get /category:"Policy Change"
```

**Security** holds the account management and access records below. **Directory Service** contains directory engine messages such as LDAP diagnostics. **DFS Replication** covers replication of files such as SYSVOL. Enabling one does not activate the others.

### Select the outcome in the DC computer policy

Under **Advanced Audit Policy Configuration → Audit Policies**, open the category shown. Add the word **Audit** to each subcategory name in the editor. S means Success. F means Failure. A selected outcome only matters for event types that support it. Keep broader approved settings already in force.

| Category → subcategory | Select | Security IDs after the corresponding operation |
|---|---|---|
| Account Management → User Account Management | S + F | 4720 create, 4722 enable, 4725 disable, 4726 delete, 4738 change, 4781 rename |
| Same user setting | S + F | 4723 own password change attempt, 4724 reset attempt, 4740 locked, 4767 unlocked. Check outcome on attempts |
| Account Management → Computer Account Management | S | 4741 create, 4742 change, 4743 delete. A join can reuse a computer object |
| Account Management → Security Group Management | S | Global 4727 create, 4728 add, 4729 remove, 4730 delete, 4737 change |
| Same group setting | S | Domain local 4731 create, 4732 add, 4733 remove, 4734 delete, 4735 change |
| Same group setting | S | Universal 4754 create, 4756 add, 4757 remove, 4758 delete, 4755 change |
| Account Logon → Kerberos Authentication Service | S + F | 4768 initial ticket request, 4771 failed pre-authentication when applicable |
| Account Logon → Kerberos Service Ticket Operations | S + F | 4769 service ticket request, 4770 renewal |
| Account Logon → Credential Validation | S + F | 4776 for applicable NTLM validation |
| DS Access → Directory Service Changes | S | 5136, 5137, 5138, 5139, 5141 with [object rules](03-directory-objects.md) |
| DS Access → Directory Service Access | S + F for scoped tests | 4662 with a matching rule for the operation and outcome |
| Policy Change → Authentication Policy Change | S | 4706/4707 trust creation/removal, 4716 trust modification, 4713 Kerberos policy, 4739 domain policy |
| Policy Change → Authorization Policy Change | S | 4704/4705 user right assigned/removed on the affected machine |
| Policy Change → Audit Policy Change | S | Includes changes to auditing. 4719 has special behavior and is logged independently of this switch |

The account and group rows do **not** need a custom object audit rule. For a distribution group inspect Distribution Group Management instead. Logon/Logoff → Account Lockout records attempts against locked accounts. It is a different control from 4740. Do not force lockouts, change production trusts or clear logs to create test data.

#### Local command alternative for a test DC

For the account lab only, use the commands below if no GPO controls these settings. Run individually and check the exit code. The equivalent helper area is `DCAccounts`. Do not run both approaches.

```powershell
auditpol.exe /set /subcategory:"User Account Management" /success:enable /failure:enable
auditpol.exe /set /subcategory:"Computer Account Management" /success:enable
auditpol.exe /set /subcategory:"Security Group Management" /success:enable
auditpol.exe /get /category:"Account Management"
```

For a separate policy monitoring exercise the local alternatives are below. Observe an approved existing change and its event. A 4719 provides the changed subcategory and audit flags. It does not say which GPO should own the setting.

```powershell
auditpol.exe /set /subcategory:"Audit Policy Change" /success:enable
auditpol.exe /set /subcategory:"Authentication Policy Change" /success:enable
auditpol.exe /set /subcategory:"Authorization Policy Change" /success:enable
auditpol.exe /get /category:"Policy Change"
```

For the other rows use [ticket and NTLM commands](06-authentication.md) or [directory change and access commands](03-directory-objects.md).

### Create one disabled user and one unused global group

Stay in the same session. Use only the prepared People and Groups OUs in the lab.example domain. The code checks the target, creates unique names and never sets a password or grants access to any resource. A disabled identity can be a group member. The group must remain unprivileged.

```powershell
$ErrorActionPreference = 'Stop'
if ((Get-ADDomain -Server $dc).DNSRoot -ne 'lab.example' -or
    (Get-ADDomainController -Identity $dc).IsReadOnly) { throw 'Check the lab domain and writable DC.' }
$people = 'OU=People,OU=Lab,DC=lab,DC=example'
$groups = 'OU=Groups,OU=Lab,DC=lab,DC=example'
Get-ADOrganizationalUnit -Identity $people -Server $dc
Get-ADOrganizationalUnit -Identity $groups -Server $dc
$tag = [guid]::NewGuid().ToString('N').Substring(0,8)
$userName = "audit-$tag"
$groupName = "gg-$tag"
$since = Get-Date
$u = New-ADUser -Name $userName -SamAccountName $userName -Enabled $false -Path $people -Server $dc -PassThru
$g = New-ADGroup -Name $groupName -SamAccountName $groupName -GroupScope Global -GroupCategory Security -Path $groups -Server $dc -PassThru
Add-ADGroupMember -Identity $g -Members $u -Server $dc
Get-ADGroupMember -Identity $g -Server $dc | Select-Object Name,SID
Remove-ADGroupMember -Identity $g -Members $u -Server $dc -Confirm
```

Confirm only the displayed disposable member and group. Expect 4720, 4727, 4728 and, after confirmation, 4729. If an operation fails, inspect the exact objects already created before continuing. Preserve `$u` for the [5136 and 4662 test](03-directory-objects.md).

### Match the actor, group and member

Run on DC01. The Windows provider shares Security with other providers. A busy server may also contain unrelated 4728 records. Filter to the test names and member SID [unique Windows security identifier].

```powershell
$filter = @{
    LogName='Security'
    ProviderName='Microsoft-Windows-Security-Auditing'
    StartTime=$since
    Id=4720,4727,4728,4729
}
$events = Get-WinEvent -FilterHashtable $filter -Oldest
foreach ($event in $events) {
    [xml]$xml = $event.ToXml()
    $fields = @{}
    foreach ($item in $xml.Event.EventData.Data) { $fields[$item.GetAttribute('Name')] = $item.InnerText }
    if ($fields.TargetUserName -in @($userName,$groupName) -or $fields.MemberSid -eq $u.SID.Value) {
        [pscustomobject]@{
            Time=$event.TimeCreated
            Id=$event.Id
            Record=$event.RecordId
            Operator=$fields.SubjectUserName
            Target=$fields.TargetUserName
            AddedOrRemovedSid=$fields.MemberSid
        }
    }
}
```

For 4728, Subject identifies the operator, Target the **group**, and MemberSid the **added account**. For 4720 the target is the new user. Compare the output with the actual member query. If no events match, verify where the write was processed and the refreshed effective policy. Replication to a second DC does not guarantee an identical administrator event there.

### Finish the lab

!!! note "Keep the test user for the next lesson"
    If you plan to test 5136 and 4662, stop before these cleanup commands. Keep this shell open. Complete [the object exercise](03-directory-objects.md) and return here afterward.

After completing the object audit exercise, inspect both objects by their stored GUIDs. Verify that the group is empty and neither object has been reused. Remove only the two objects created by this run. Stop if you have lost their identities. Record the new 4730 and 4726 events. Restore only the settings changed in the [test policy](01-log-types.md).

```powershell
Get-ADUser -Identity $u.ObjectGUID -Server $dc
Get-ADGroup -Identity $g.ObjectGUID -Server $dc
Get-ADGroupMember -Identity $g.ObjectGUID -Server $dc
Remove-ADGroup -Identity $g.ObjectGUID -Server $dc -Confirm
Remove-ADUser -Identity $u.ObjectGUID -Server $dc -Confirm
```

## What you should see

Expect 4720 for the disabled user, 4727 for the global security group and 4728 for membership. Use the member SID to identify the new account.

## If it goes wrong

Check the writing DC, group scope and outcome flags. A membership change is distinct from a group creation.

## Restore and verify

Use the Finish the lab commands above only after any linked object exercise. Recheck the two test names, restore the pilot policy and retain the evidence privately.

## References



[User accounts](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/audit-user-account-management) · [Security groups](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/audit-security-group-management) · [Computer accounts](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/audit-computer-account-management) · [4719](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/event-4719) · [Logging index](README.md)

---

**Next** · [6.3 · AD object changes and access](03-directory-objects.md)
