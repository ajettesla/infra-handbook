# Advanced Group Policy implementation projects

**Chapter 10 · Further study 10.06 — Active Directory and Group Policy**

[Main lesson](active-directory-complete.md) · [Course map](../../overview/docs/overview-complete.md#reading-order) · [← Previous further study](group-policy.md) · [Next further study →](ad-lds.md)

> Draft · lab.example, DC01, CL01 and optional CL02 · Windows Server 2022/2025 · live test pending. Read [Group Policy architecture](group-policy.md) and [AD DS](active-directory-complete.md).

## 1. Design the policy lab instead of changing baseline GPOs

This workbook separates five mechanisms: GPO scope, security filtering, WMI filtering, loopback and Preferences item targeting. Do not edit Default Domain Policy/Default Domain Controllers Policy, domain-root links or existing enterprise settings. Use a separate test child OU under OU=Workstations,OU=Lab, and an isolated user OU under OU=People,OU=Lab (created if approved). Create CL02 or use a second disposable machine for negative control. Record existing OU locations and resultant policy before moving objects. Keep a second local administrator and console access. A policy which prevents new sign-in, networking or administrative access requires explicit separate review.

| Object | Purpose |
|---|---|
| OU=PolicyLab,OU=Workstations,OU=Lab | only CL01/CL02 test computers |
| OU=PolicyPeople,OU=People,OU=Lab | test ordinary users (do not move existing work users without review) |
| GG_PolicyPilot | global security group containing approved test computer(s) |
| GG_PolicyLabUsers | global security group containing test user(s) |
| Unique GPOs named Handbook-GP-* | independent configuration per project |
| Private backup folder | old policy reports, exact scope and test results |

On authorized management host (RSAT GroupPolicy/ActiveDirectory):

```powershell
$base = (Get-ADDomain).DistinguishedName
$workstations = "OU=Workstations,OU=Lab,$base"
$people = "OU=People,OU=Lab,$base"
Get-ADOrganizationalUnit -SearchBase "OU=Lab,$base" -Filter * | Select Name,DistinguishedName
Get-ADComputer CL01 -Properties DistinguishedName
Get-GPInheritance -Target $workstations
Get-GPO -All | Select DisplayName,Id,GpoStatus
```

Create OUs in ADUC with accidental deletion protection. Record object IDs, old DN and target. Use New-ADOrganizationalUnit -Name PolicyLab -Path $workstations only if absent, and similar user OU; move only known lab accounts in ADUC or Move-ADObject -Identity exact object DN -TargetPath exact test OU. Verify AD replication and OU scope. New users should be ordinary and use an initial secure password, not copied administrator account. For each experiment create a unique GPO, link only to its test OU, check user/computer section status and back up configuration. Keep a notebook with GPO GUID, links, filter, exact marker and rollback.

## 2. Experiment A — security filtering vs delegation

**A candidate GPO must pass every applicability test.**

```mermaid
flowchart TD
    A["Candidate GPO link in applicable scope"] --> B{"Link and relevant section enabled?"}
    B -->|No| N["Not applied"]
    B -->|Yes| C{"Read and Apply rights?"}
    C -->|No| N
    C -->|Yes| D{"WMI filter true, if configured?"}
    D -->|No| N
    D -->|Yes| E["Process applicable settings by precedence"]
    E --> F["Client-side extension attempts application"]
    F --> G["gpresult plus actual registry or application state"]
```

GPO application requires Read and Apply Group Policy permissions; the GPO ACL controls who can read, apply or edit. Link permissions on the OU are separate. A computer can process computer settings with its computer token; for user GPO retrieval the computer also needs appropriate Read access (post-MS16-072 behavior). Removing Authenticated Users entirely can break retrieval; retain necessary read without Apply. Do not explicitly deny Apply as a casual exclusion: deny can override an intended allow.

Create GG_PolicyPilot under OU=Groups,OU=Lab and add CL01 computer account only; CL02 remains outside. For a test computer GPO set a unique harmless Registry marker through Set-GPRegistryValue, link to PolicyLab, configure security filtering in GPMC Scope: remove broad Apply, add GG_PolicyPilot with Read/Apply; in Delegation > Advanced verify permissions and preserve required read for computers. Do not remove admin/system permissions. For user GPO use test user group and computer Read as needed. Group membership change may require restart for a fresh machine token or sign-out/in for user token.

```powershell
$ou = "OU=PolicyLab,$workstations"
$gpoName = 'Handbook-GP-Filter-' + [guid]::NewGuid().ToString('N')
$g = New-GPO -Name $gpoName -Comment 'Disposable computer policy filter'
$key = "HKLM\Software\Policies\Handbook\$gpoName"
Set-GPRegistryValue -Guid $g.Id -Key $key -ValueName Pilot -Type String -Value 'Applied'
# Configure filtering before linking in GPMC. Equivalent on this newly created GPO:
# Set-GPPermission -Guid $g.Id -TargetName 'Authenticated Users' -TargetType Group -PermissionLevel GpoRead -Replace
# Set-GPPermission -Guid $g.Id -TargetName 'GG_PolicyPilot' -TargetType Group -PermissionLevel GpoApply
Get-GPPermission -Guid $g.Id -All
# Only after verifying pilot-only Apply rights:
# New-GPLink -Guid $g.Id -Target $ou -LinkEnabled Yes
Get-GPInheritance -Target $ou
```

Configure and verify filter while the GPO is unlinked; then create the link to the isolated OU. Use GPMC to ensure only approved pilot group applies. On both endpoints elevated:

```powershell
gpupdate.exe /target:computer
gpresult.exe /scope computer /r
Get-WinEvent -LogName 'Microsoft-Windows-GroupPolicy/Operational' -MaxEvents 20 |
    Select TimeCreated,Id,ActivityId
```

Test marker on CL01 using exact provider path HKLM:\Software\Policies\Handbook\... from recorded key. Expected CL01 applied, CL02 denied/absent. If not, compare membership, machine token refresh, link, AD/DFSR, Read and Apply. Verify actual marker and not just gpresult. Remove exact link, refresh both, check marker removed; if remains, review owner and remove only unique lab value. Delete only unique GPO and group if no dependencies.

## 3. Experiment B — WMI filtering and link precedence

WMI filter evaluates query against target computer in WMI namespace, even for a user-linked GPO. Keep query inexpensive and test locally first; WMI filters are separate directory objects and can be shared by multiple GPOs. A query returning no instance evaluates false; WMI errors/timeouts may block policy. For Windows client type, Win32_OperatingSystem ProductType 1 means workstation; 2 DC and 3 member server. Do not use version prefix alone to distinguish Windows 10 and 11 (both can report 10.0).

```powershell
Get-CimInstance -Namespace root/cimv2 -Query 'SELECT * FROM Win32_OperatingSystem WHERE ProductType=1' |
    Select Caption,Version,ProductType
```

GPMC > WMI Filters > New (unique name), Add query namespace root\CIMv2, query above. Create separate harmless computer marker GPO on test OU and select the WMI filter in Scope. Verify one supported client applies; obtain false result on a lab member server by running query there, or link a separate test OU containing only an approved lab server. Do not move DCs. Report applied/denied GPO and operational events. Remove link and filter only after checking no other GPO uses it. No standard GroupPolicy cmdlet for full WMI filter creation/manipulation; use supported GPMC or documented API rather than editing directory attributes.

**Precedence test:** two unique GPOs with same harmless marker, one linked to parent test OU and one to child OU, values Parent and Child. Verify closest child normally wins. At same OU choose link order 1 highest precedence and compare. In a separate isolated child OU test Block Inheritance, and separately Enforced link; record which non-enforced links were blocked. Block Inheritance is not a way to bypass security controls; keep all existing baseline policies in scope. Use only a disposable isolated branch where removing inherited lab policies is approved. Enforced affects precedence and blocks overriding; don't use it broadly. Revert link order/enforced/block state, remove the two test GPOs and verify actual client state.

```powershell
Get-GPInheritance -Target $ou | Format-List *
Get-GPOReport -Guid $g.Id -ReportType Xml
# On an isolated test link only:
# Set-GPLink -Guid $g.Id -Target $ou -Order 1
# Set-GPLink -Guid $g.Id -Target $ou -Enforced Yes
# Set-GPInheritance -Target $ou -IsBlocked Yes
```

## 4. Experiment C — user policy loopback Merge and Replace

**Compare ordinary user policy with loopback.**

```mermaid
flowchart TD
    A["User signs in to lab computer"] --> B{"Loopback mode?"}
    B -->|Disabled| C["User GPOs from user location"]
    B -->|Merge| D["User-location GPOs first"]
    D --> E["Then user settings from computer-location GPOs"]
    B -->|Replace| F["Only user settings from computer-location GPOs"]
    C --> G["Resultant user policy"]
    E --> G
    F --> G
```

Normal user policy follows the user's site/domain/OU scope, while computer policy follows computer scope. Loopback changes how *user* settings are selected based on the computer. Merge combines user's ordinary list then computer-location user GPOs (latter can win); Replace uses computer-location user GPO list rather than usual user-location list (subject to applicable filters). Useful for shared terminals, kiosks or RDS; not a general workstation default.

Create unique user GPO linked to PolicyPeople with user Registry marker HKCU\Software\Policies\Handbook\LoopbackLab value Mode = UserOU; create separate user-section GPO linked to PolicyLab setting the same value Mode = ComputerOU and a second marker OnlyComputer = Yes. Ensure test users can read/apply relevant GPOs and computers can read. Create another separate computer GPO on PolicyLab: Computer Configuration > Policies > Administrative Templates > System > Group Policy > Configure user Group Policy loopback processing mode. Use unique GPO, Enable Merge. On CL01 apply computer policy and sign out/in with test user. Confirm gpresult /scope user /r, correct setting HKCU (in actual test user's session) and GroupPolicy Operational. Compare same user on CL02 outside test branch.

Then choose Replace in the same unique computer GPO. Add user-only marker to user's OU GPO which is not in computer OU GPO, to differentiate Merge vs Replace. Repeat sign-out/in and inspect both markers and resultant policy. Expected Merge includes both lists; Replace no longer applies normal user-only marker. Some settings persist depending on CSE; verify result and remove lab-specific stale values after review. Undo loopback to Not Configured and unlink exact test GPOs; refresh and sign in again, compare baseline.

```powershell
# In test user's non-elevated session (HKCU is this user):
whoami.exe
gpresult.exe /scope user /r
Get-ItemProperty 'HKCU:\Software\Policies\Handbook\LoopbackLab' -ErrorAction SilentlyContinue
```

Do not run user result checks from a different elevated administrator context. Group Policy Results in GPMC retrieves actual RSoP; Modeling simulates assumed conditions and can differ.

## 5. Experiment D — Group Policy Preferences and item targeting

Policies and Preferences are not the same. Preference CSE (client-side extension) applies configured items; application can persist after unlink. Create = add only if missing, Update = amend/create, Replace = delete/recreate, Delete = remove. Replace can disrupt shared drives or local groups. Test on a harmless preference rather than a security setting.

### Registry preference lab

Create unique user GPO linked to PolicyPeople. Edit User Configuration > Preferences > Windows Settings > Registry > New Registry Item. Action Update, Hive HKEY_CURRENT_USER, Key Path Software\Handbook\PreferenceLab, Value Name GroupMarker, Value Type REG_SZ, value Pilot. Common tab > Item-level targeting > Targeting > New Item > Security Group, choose GG_PolicyLabUsers. Verify positive user belongs, negative user does not. Choose Run in logged-on user's security context if appropriate for the user preference and supported. Deliberately do not configure real application or credential data. Refresh user policy/sign in; read key as each user. Add a second item using a different harmless marker and combine two targeting conditions AND/OR; record actual results. If using Remove this item when it is no longer applied, understand that behavior (may imply Replace) and test unlink/removal separately. Never assume a preference unlinks cleanly.

### Drive map and scheduled-task project design

After Reports share exists, create separate user GPP Drive Maps Update item with a previously unused drive letter, exact UNC \\FS01.lab.example\Reports, and item-level targeting to GG_ReportReaders. Read actual share/NTFS ACL; mapping does not grant access. Check/Get-SmbMapping and Get-PSDrive in actual user session. Undo only that lab mapping, not existing drives. Avoid Replace for occupied drive letters; never embed passwords in GPP. For GPP Scheduled Tasks choose a harmless pre-reviewed read-only report, protected script path, explicit principal and appropriate trigger, verify task XML/history/fresh result. Use [scheduler reference](../../scheduled-tasks/docs/task-scheduler-reference.md); do not store account passwords in GPO preferences or compete with local task ownership.

## 6. ADMX central store, deployment and security policy

ADMX defines setting schema and mapping; ADML has localized text. Editors read templates, clients read resulting GPO settings, not ADMX directly. Central Store is optional. Do not replace whole existing PolicyDefinitions directory without backup. On management workstation record local %windir%\PolicyDefinitions and language folders; inspect actual SYSVOL central store:

```powershell
$domain = (Get-ADDomain).DNSRoot
$central = "\\$domain\SYSVOL\$domain\Policies\PolicyDefinitions"
Test-Path -LiteralPath $central
if (Test-Path -LiteralPath $central) { Get-ChildItem -LiteralPath $central -Filter '*.admx' | Select -First 10 Name,LastWriteTimeUtc }
```

Choose compatible vendor-approved templates and matching ADML languages, verify versions/hash, back up central store, stage change in dedicated domain and confirm GPMC displays expected definitions. Template availability does not imply setting enabled. Use [deployment project](../../basics/docs/windows-deployment.md) for MSI-based application delivery; Computer Configuration > Policies > Software Settings > Software installation requires UNC source accessible to computer accounts, compatible MSI, planned restart/foreground processing and rollback. Avoid arbitrary scripts/risky installers. Do not store credentials in GPO scripts. Startup scripts run with computer context, logon scripts with user; protect code and ensure network availability, version and execution policy.

Security Settings may include password/account lockout policies, audit, user rights and system services. Domain account policy normally set at domain scope (or fine-grained password policy for chosen user/group); OU-linked account policy can affect local accounts on members, not arbitrary domain accounts. Pilot restrictive changes and keep separate access. Verify effective auditpol, rights, firewall and app control. Never disable UAC or policies to obtain a marker.

## 7. Backup, migration and drift report

GPMC Group Policy Objects > Back Up for the lab GPO; save protected backup. Also export XML/HTML report, link topology, WMI/security filter and environment-specific dependency mapping. A backup is not a portable recreation of every link or WMI filter. Restore-GPO restores in original domain, Import-GPO imports settings into specified target; Copy-GPO can copy to another domain with approved migration table. Import into **new isolated GPO only** during practice.

```powershell
# On management host with approved existing private folder:
$backupPath = 'D:\LabGpoBackups'
Get-Acl -LiteralPath $backupPath
Backup-GPO -Guid $g.Id -Path $backupPath
Get-GPOReport -Guid $g.Id -ReportType Xml -Path (Join-Path $backupPath "$($g.Id).xml")
Get-GPPermission -Guid $g.Id -All
Get-GPInheritance -Target $ou
```

Create new unique target GPO with no links, import approved backup by actual backup ID, compare report while unlinked. Review security principals/UNC references and filters separately before ever linking. Remove only unlinked test target after validation. Automated read-only inventory of GPO IDs/status/modified timestamps and exact known OU link scope can alert on drift, but modification time alone does not prove which setting changed; do not automatically repair GPOs. For client reports use gpresult /h to new restricted file and actual RSoP; collect no secrets.

## 8. Troubleshoot by layer and clean up

| Symptom | First check | Proof |
|---|---|---|
| GPO missing | user/computer OU, site/domain links, section enabled | GPMC scope and actual gpresult |
| denied security | Read/Apply, user or computer token | group membership/fresh logon and ACL |
| denied WMI | actual query and WMI service | local CIM query and GroupPolicy events |
| marker wrong | order, enforced, block, loopback, preference conflict | RSoP and actual registry |
| remote client missing | DNS, DC locator, time, SYSVOL/AD replication | nltest, repadmin and exact UNC |
| GPO shows applied, work fails | CSE context, app/UNC/policy rights | application output, CSE events |
| old marker persists | preference behavior/foreground processing | exact value and owner, approved restore |

Remove links first; refresh on relevant host/context; confirm baseline; remove only known lab GPOs, WMI filters, groups and OUs after checking references. Restore original computer/user OU memberships and group memberships, remove only unique marker/mapping after checking they are not still managed. Save pre/post policy reports privately. Read [logging](../../logging/docs/logging.md) for audit 5136, SYSVOL access and GroupPolicy Operational; do not assume one DC event proves client enforcement.

## 9. Practice a real audit policy from GPO to log

This connects the older workstation audit lab to the policy engine. Do not use the Default Domain Policy or Default Domain Controllers Policy. Use a disposable CL01 in PolicyLab and CL02 as negative control with known policy scope. Preserve baseline from both: GPO result, effective advanced audit settings, and Security channel size. Follow [17.02](../../logging/docs/audit-policy-reference.md) for each subcategory's meaning and GUID; all-enabling is not the goal.

1. On management host create a unique GPO in GPMC, leave **unlinked** until reviewed. Edit Computer Configuration → Policies → Windows Settings → Security Settings → Advanced Audit Policy Configuration → Audit Policies → Detailed Tracking → Audit Process Creation. Choose Success for this specific lab. Review the separate setting that forces subcategories to override legacy category settings (Security Options); do not change unrelated policy if it is already configured.
2. If appropriate for the authorized lab, in Computer Configuration → Policies → Administrative Templates → System → Audit Process Creation inspect Include command line in process creation events. Command lines may contain secrets; default to not collecting them if not needed. No passwords in test commands.
3. Link only to PolicyLab with pilot filter and computer section enabled. Refresh on CL01; check result as elevated admin. Check CL02 baseline unchanged.
4. Generate a harmless process creation on CL01, not a credential-bearing command.

```powershell
gpresult.exe /scope computer /r
auditpol.exe /get /subcategory:"Process Creation"
$t = Get-Date
Start-Process -FilePath "$env:SystemRoot\System32\whoami.exe" -Wait
Get-WinEvent -FilterHashtable @{LogName='Security';Id=4688;StartTime=$t} -MaxEvents 30 |
    Select TimeCreated,Id,RecordId
```

Proof chain: GPO linked → replicated GPC/GPT → client scope → actual auditpol → actual process event. Compare event generation independently with SIEM delivery. A configured Success setting in GPMC is not proof the endpoint has it. Cleanup by removing exact lab link, refreshing, verifying auditpol and restoring baseline via approved policy. Some security settings persist; do not blindly overwrite other settings with an old entire audit backup.

## 10. PowerShell configuration families and inspection

| Command | Target and effect |
|---|---|
| `New-GPO -Name ... -Comment ...` | New unlinked object |
| `New-GPLink -Guid ... -Target ... -LinkEnabled Yes` | Link existing GPO at precise container |
| `Set-GPLink -Guid ... -Target ... -Order ... -Enforced ...` | Modify link, not every link to that GPO |
| `Remove-GPLink -Guid ... -Target ...` | Remove link, GPO remains |
| `Set-GPRegistryValue -Guid ... -Key ... -ValueName ... -Type ... -Value ...` | Registry policy setting |
| `Remove-GPRegistryValue -Guid ... -Key ... -ValueName ...` | Remove specified setting from GPO |
| `Set-GPPermission -Guid ... -TargetName ... -TargetType ... -PermissionLevel ...` | Change GPO ACL, separate from OU link rights |
| `Get-GPRegistryValue -Guid ... -Key ...` | Read configured values |
| `Get-GPPrefRegistryValue / Set-GPPrefRegistryValue` | Registry *preference* entries; different from policy |
| `Set-GPInheritance -Target ... -IsBlocked ...` | Change block inheritance on container |
| `Backup-GPO / Restore-GPO / Import-GPO` | Different backup and restoration/import operations |

Use `Get-Help Set-GPPrefRegistryValue -Full` for actual parameter sets and preference context, action, key, type and order. Not every settings family has a high-level GroupPolicy cmdlet: use GPMC or supported extension-specific tooling rather than modifying Registry.pol, preference XML or security templates manually. Inspect reports before and after changes.

Compare one unique setting with its GPO and client-side extension evidence. XML reports and SYSVOL files can contain sensitive scripts/UNC references; do not indiscriminately export full GPOs to public storage.

```powershell
$gpoId = [guid](Read-Host 'GUID of your lab GPO')
Get-GPO -Guid $gpoId | Select DisplayName,Id,GpoStatus,ModificationTime
Get-GPPermission -Guid $gpoId -All |
    Select Trustee,Permission,Inherited
Get-GPOReport -Guid $gpoId -ReportType Xml
```

**Check yourself:** a GPO has GpoApply permission for a user but the computer has no read permission; why can policy retrieval fail? A preference mapped drive remains after unlink; what does this prove about policy removal? Why is a 5136 on gPLink not proof that auditing was enabled on CL01?


References: [Group Policy processing](https://learn.microsoft.com/windows-server/identity/ad-ds/manage/group-policy/group-policy-processing), [Preferences](https://learn.microsoft.com/windows-server/identity/ad-ds/manage/group-policy/group-policy-preferences), [central store](https://learn.microsoft.com/troubleshoot/windows-client/group-policy/create-and-manage-central-store), [loopback](https://learn.microsoft.com/troubleshoot/windows-server/group-policy/loopback-processing-of-group-policy), [GroupPolicy cmdlets](https://learn.microsoft.com/powershell/module/grouppolicy/).
