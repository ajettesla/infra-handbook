# AD object changes and access

<span id="record-an-ad-object-change-with-5136-and-4662"></span>

**How-to** · Advanced · Server 2022 lab  
[Course home](README.md) · [Lab status](README.md#test-status) · [Glossary](glossary.md)

A domain controller can report 4720 for account creation without recording later changes to its description.

## Prerequisites

Complete the [account exercise](02-domain-controller.md) through membership verification first. Keep the same PowerShell session with `$u` and defer its cleanup. Directory auditing makes two decisions. The DC's policy selects the event family. The object's **SACL** [system access control list, the audit rules attached to the object] selects whose actions, which rights and which outcomes matter. The DACL [permission rules] controls who can perform the operation. Leave permissions unchanged.

Record the [starting settings](01-log-types.md) before any change. Use only your own isolated lab. Follow the domain policy owner for managed computers.

## Steps

### How to choose the right audit

```mermaid
flowchart TD
    A["Update reaches a writable DC"] --> B{"What do you need to prove?"}
    B --> C["A value changed"]
    B --> D["An operation used a right"]
    C --> E["Directory Service Changes"]
    D --> F["Directory Service Access"]
    E --> G["Matching write audit entry"]
    F --> H["Matching right and outcome"]
    G --> I["Security 5136"]
    H --> J["Security 4662"]
```

Both can apply to one operation. A matching audit entry belongs on the object or must apply through inheritance. The policy belongs on the DC. An access rule alone cannot enable either event family.

### Select the correct operation

| Security ID | Audit subcategory | Entry to check | Expected evidence |
|---|---|---|---|
| 5136 | Directory Service Changes, Success | Write the selected attribute on the existing object | Attribute, object DN [directory path], operation and available values |
| 5137 | Directory Service Changes, Success | Create the selected child class on the **parent** | New object class, name and GUID |
| 5138 | Directory Service Changes, Success | Create the restored class on the **restore destination** | Restored object and location. Requires an actual supported restore |
| 5139 | Directory Service Changes, Success | Create the moved class on the **destination container** | Previous and new names for the moved object |
| 5141 | Directory Service Changes, Success | Delete on the **object being removed** | Deleted object identity |
| 4662 | Directory Service Access, Success and/or Failure | Matching operation, object, actor and outcome | AccessMask, Properties, ObjectType, ObjectName, subject and outcome |

For example, a rule on the source OU alone can miss a move. A denied write cannot produce the same successful attribute change as a completed write. A matching failure audit can produce 4662. The directory schema [definitions of objects and properties] also limits which changes are recorded.

### 1. Enable the family on the DC

Use the dedicated **DC computer GPO → Advanced Audit Policy Configuration → Audit Policies → DS Access**. Select **Audit Directory Service Changes → Success**. Add **Audit Directory Service Access → Success and Failure** only for a scoped access test. Even a small policy change can activate existing broad audit rules. Measure volume first. Refresh and verify all DCs that may process the write.

The following local alternatives are for a disposable DC without a governing policy. The equivalent helper areas are `DCChanges` and `DCAccess`. Capture [the previous settings](01-log-types.md) first.

```powershell
auditpol.exe /set /subcategory:"Directory Service Changes" /success:enable
auditpol.exe /set /subcategory:"Directory Service Access" /success:enable /failure:enable
auditpol.exe /get /subcategory:"Directory Service Changes"
auditpol.exe /get /subcategory:"Directory Service Access"
```

### 2. Add one audit entry manually

Use the disabled `$u` from [the account lab](02-domain-controller.md) and keep its PowerShell session open. You need permission to manage audit rules, usually including Manage auditing and security log. The account performing the **write** must already have permission to update the test user.

1. Run `whoami.exe /user` in the PowerShell session that will write the description. Record the operator. The disabled user is the **target**.
2. Open `dsa.msc` → **View → Advanced Features**. Right-click the domain → **Change Domain Controller**, select DC01.lab.example and confirm the selected DC.
3. Open **Lab → People → the newly created audit user → Properties → Security → Advanced → Auditing**. Record previous direct and inherited entries. If the tab is missing or fails to load, check Advanced Features, your audit privileges and the selected DC.
4. Choose **Add → Select a principal**. Select the operator from step 1. Set **Type → Success** and **Applies to → This object only**. Clear preselected permissions on this *new auditing entry* and select **Write description** under the property list. Leave other entries alone. If only a broader property set is available, document its extra scope before using it on this single test user.
5. Apply, close and reopen the Auditing tab. Confirm operator, type, property and scope. Do not grant Write access on the Permissions tab. A successful audit entry observes an allowed change.

For 5137 on a later test, add **Create User objects** on the test People OU **before** creating the next disposable user. A rule attached to the existing user cannot retroactively capture its own creation. Avoid broad read auditing on a domain root.

### 3. Make one traceable change and restore it

Run as the selected operator on DC01. Retain the original description in case the console closes. The script refuses a different domain, enabled account or unexpected target. It restores only its own marker, and stops if another administrator changed the value. The restoration itself can generate more events.

```powershell
$dc = 'DC01.lab.example'
$target = Get-ADUser -Identity $u.ObjectGUID -Server $dc -Properties Description -ErrorAction Stop
if ($target.Enabled -or $target.SamAccountName -notmatch '^audit-[0-9a-f]{8}$' -or
    $target.DistinguishedName -notlike 'CN=*,OU=People,OU=Lab,DC=lab,DC=example') {
    throw 'Use only the disabled account created in the preceding lab.'
}
$old = $target.Description
$marker = 'LAB-AUDIT-' + [guid]::NewGuid().ToString('N')
$editStart = Get-Date
Set-ADUser -Identity $target.ObjectGUID -Server $dc -Description $marker -ErrorAction Stop
try {
    Get-ADUser -Identity $target.ObjectGUID -Server $dc -Properties Description |
        Select-Object DistinguishedName,ObjectGUID,Description
} finally {
    $now = Get-ADUser -Identity $target.ObjectGUID -Server $dc -Properties Description -ErrorAction Stop
    if ($now.Description -ne $marker) { throw 'Concurrent change. Review before restoring.' }
    if ($null -eq $old) { Set-ADUser -Identity $target.ObjectGUID -Server $dc -Clear description }
    else { Set-ADUser -Identity $target.ObjectGUID -Server $dc -Description $old }
}
```

### 4. Read only the relevant evidence

Use the same DC and session. Look for the marker without printing unrelated attribute values. Preserve original XML in restricted storage where required.

```powershell
$match = Get-WinEvent -FilterHashtable @{
    LogName='Security'
    ProviderName='Microsoft-Windows-Security-Auditing'
    Id=5136
    StartTime=$editStart
} | Where-Object { $_.ToXml().Contains($marker) }
foreach ($record in $match) {
    [xml]$xml = $record.ToXml()
    $data = @{}
    foreach ($node in $xml.Event.EventData.Data) { $data[$node.GetAttribute('Name')] = $node.InnerText }
    [pscustomobject]@{
        Record=$record.RecordId
        Actor=$data.SubjectUserName
        Object=$data.ObjectDN
        Attribute=$data.AttributeLDAPDisplayName
        Operation=$data.OperationType
        Change=$data.OpCorrelationID
        ActorSession=$data.SubjectLogonId
    }
}
```

Expect the test DN and `description`. A replacement may be two records, one removing the old value and another adding the new value. A marker filter excludes a different old value. Inspect the full change using OpCorrelationID, ObjectGUID, attribute, host and time. A subsequent restoration is a separate operation. Do not count every row as a separate administrator edit.

```powershell
Get-WinEvent -FilterHashtable @{LogName='Security'; Id=4662; StartTime=$editStart} |
    Select-Object TimeCreated,MachineName,RecordId,KeywordsDisplayNames,Message
$schema = (Get-ADRootDSE -Server $dc).schemaNamingContext
$attr = Get-ADObject -Server $dc -SearchBase $schema -LDAPFilter '(lDAPDisplayName=description)' -Properties schemaIDGUID
[guid]::new([byte[]]$attr.schemaIDGUID)
```

For 4662 inspect the actor, object and right. `0x10` means Read Property, `0x20` Write Property and `0x100` Control Access. The last needs the actual extended right. Compare the returned schema GUID with the Properties list when it contains an attribute GUID. Some entries identify a class, property set or extended right instead. Look up extended rights in the configuration partition. Match SubjectLogonId to a 4624 on the **same DC** within the relevant session where available. One 4662 alone cannot establish a compromise.

## What you should see

Here is a shortened illustrative comparison. The example identifiers are invented.

| Field | 5136 change | 4662 operation |
|---|---|---|
| Subject | LAB operator | Same operator on DC01 |
| Object | Test user’s directory path | Verify the directory object identity |
| Evidence | Attribute `description` with the new test string | Access mask `0x20` and a property identifier for a write |
| Useful comparison | Group related values by operation ID | Compare the subject session on this same DC |

An operation audit can exist without a resulting change. Check the outcome and the named right before linking these records.

Look for 5136 on the writing DC with AttributeLDAPDisplayName `description` and the marker value. One replacement can remove an old value and add the new one. For 4662 compare the actual right, actor and object.

<span id="5-compare-a-control-and-clean-up"></span>

## If it goes wrong

Read the description without writing. A read by itself should not produce a new 5136 change. If 4738 appears without 5136, check the writing DC, effective DS Changes policy and the actual operator's SACL. If 5136 appears without 4662, check DS Access, the selected right and outcome. Also check the local log's oldest record and errors reading Security.

## Restore and verify

Confirm the description returned to its original value. Remove only the specific lab auditing entry you added. Remove any separate test container entries, restore the lab policy and use the [account cleanup](02-domain-controller.md#finish-the-lab). Keep the original logs.

## References



[Directory changes](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/audit-directory-service-changes) · [Microsoft object auditing](https://learn.microsoft.com/en-us/defender-for-identity/configure-windows-event-collection) · [4662 rights](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/event-4662) · [5136](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/event-5136) · [5137](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/event-5137) · [5138](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/event-5138) · [5139](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/event-5139) · [5141](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/event-5141) · [Logging index](README.md)

---

**Next** · [6.4 · AD scope and replication](09-directory-scope.md)
