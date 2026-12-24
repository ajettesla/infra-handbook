# Active Directory and Group Policy

[Directory operations](10-directory-operations.md)

**Logging exercise** · [DC audit policy and user changes](../../logging/docs/logging.md#62-ad-accounts-computers-and-groups) · [Object audit rules for 5136 and 4662](../../logging/docs/logging.md#63-ad-object-changes-and-access)

> **Status:** draft · **Last tested:** pending Windows lab · **Applies to:** Windows Server 2022 and Windows 11
>
> **Files:** [`02-windows/active-directory/scripts/New-LabDirectory.ps1`](https://github.com/ajettesla/infra-handbook/blob/main/02-windows/active-directory/scripts/New-LabDirectory.ps1)

## Goal

Build a forest, join a client, create users and groups, scope policy and verify changes on a DC.

## Prerequisites

- Server 2022 with a fixed IP, a domain-capable client and a separate recovery password.
- [Windows lab overview](../../overview/docs/overview-complete.md) and [Windows networking book](../../networking/docs/networking.md).

## Steps

A workgroup asks each computer to maintain its own users. AD DS gives machines a shared identity directory, a way to locate authentication services and a mechanism to distribute policy. Applications query LDAP, clients request Kerberos tickets, and members use SMB for policy files. A DC can respond to one of those protocols while another fails.

### 1. The structure behind the consoles

- A **forest** is the top-level directory security boundary, with shared schema [definitions of object types and attributes] and configuration. A **domain** has a name, account database partition and domain policies. A tree shares a DNS naming hierarchy. A child domain is not a security wall against forest administrators.
- An **OU** groups objects for administration and policy links. A group collects identities for access. One user has one parent location and can belong to many groups. Built-in Users and Computers containers are normally CN containers, not OUs. You cannot link an OU GPO directly to them.
- A **site** groups well-connected network locations. Subnet records map clients to sites. A user can be in the Finance OU and the Hyderabad site simultaneously. Sites influence DC selection and replication [copying changes between DCs].
- A DC stores directory data in `NTDS.dit` with database transaction logs. SYSVOL separately holds policy files and scripts. NETLOGON exposes the scripts share. DFS Replication copies SYSVOL in modern domains. Directory replication health does not alone establish SYSVOL health.
- A naming context [replicated directory partition] can contain schema, forest configuration, a domain or application data such as DomainDnsZones and ForestDnsZones. A global catalog has full local domain data and selected attributes for the forest's other domains. A read-only DC limits local writable data and can cache allowed passwords according to its policy.

### 2. First DC on a clean Server 2022 VM

Confirm a unique static IP, recovery access, final machine name DC01, time and an isolated lab network. Use a new forest only in a new lab. A real organization should use an appropriate namespace it controls. `lab.example` is reserved for this example. The promotion changes the machine's role and restarts it.

1. Server Manager → Add roles and features → Role-based installation → DC01 → Active Directory Domain Services → include management tools. After installation choose Promote this server to a domain controller.
2. Choose Add a new forest → `lab.example`. Choose DNS Server and Global Catalog. Use Windows Server 2016 functional levels for this all-2022 exercise. Enter and securely save a unique DSRM recovery password.
3. Set the short NetBIOS domain name LAB. Review database, log and SYSVOL paths. In an isolated new forest without a parent DNS zone an automatic delegation warning may be expected. Investigate every other prerequisite failure before proceeding. Review script, install and restart.
4. Alternatively, use the following **instead of** the wizard. The command prompts before the planned restart.

```powershell
Install-WindowsFeature AD-Domain-Services -IncludeManagementTools
$forest = @{
    DomainName='lab.example'
    DomainNetbiosName='LAB'
    InstallDns=$true
    SafeModeAdministratorPassword=(Read-Host 'DSRM recovery secret' -AsSecureString)
}
Test-ADDSForestInstallation @forest
# Proceed only after reviewing the prerequisite results
Install-ADDSForest @forest
```

After restart sign in using the lab domain administrator for initial setup. Run the following before adding a client.

```powershell
Get-ADForest | Select-Object RootDomain, ForestMode, SchemaMaster, DomainNamingMaster
Get-ADDomain | Select-Object DNSRoot, DomainMode, PDCEmulator, RIDMaster, InfrastructureMaster
Get-ADDomainController -Filter * | Select-Object HostName, Site, IsGlobalCatalog
Get-SmbShare -Name SYSVOL,NETLOGON
dcdiag.exe /test:DNS
dcdiag.exe /test:Advertising /test:SysVolCheck
```

Resolve the LDAP and Kerberos SRV records in [Networking](../../networking/docs/networking.md#45-find-a-domain-controller-before-joining). If missing, check the DNS client on the DC, Netlogon, DNS Server and Directory Service logs before troubleshooting client passwords.

### 3. Organize computers and users

Choose **one** setup method. For the scripted lab below, start with no Lab OU [organizational unit, a container for directory objects]. If you already created it manually, skip the script. In `dsa.msc` check the Lab OU and its People, Groups, Workstations and Servers children. Use New → Organizational Unit only for missing containers. Keep accidental deletion protection. For manual setup create `priya` under People and the two security groups under Groups. Add Priya to the global `GG_ReportReaders` group, then nest it in domain-local `DL_FS01_Reports_Read`. Require an initial password change. Review existing objects before making changes.

**Scripted setup on an empty lab.** From a management shell with the AD module, review and run `02-windows/active-directory/scripts/New-LabDirectory.ps1` once. It creates the Lab OU tree, prompts for Priya’s initial password, creates the two security groups and checks nested membership.

```powershell
.\02-windows\active-directory\scripts\New-LabDirectory.ps1
```

The script stops if the lab OU or target names already exist. It does not roll back a partially completed setup. Check the results before retrying.

Direct membership should show the global group. Recursive output should include Priya. MemberOf alone does not fully expand nested groups or show the primary group. A failed initial password policy check may leave a disabled object. Inspect before retrying creation. Verify 4720, 4728 and 4732 on the DC that accepted the writes.

#### Join CL01 and FS01

Use a supported client edition. Rename before join if necessary and restart. Confirm DNS points only to the internal DNS service. On CL01 as local administrator run the following using credentials delegated to join machines into that OU. On FS01 substitute `OU=Servers`. Keep a local recovery administrator available.

```powershell
$join = @{
    DomainName='lab.example'
    OUPath='OU=Workstations,OU=Lab,DC=lab,DC=example'
    Credential=(Get-Credential -Message 'Authorized LAB join account')
}
Add-Computer @join -PassThru -Verbose
# After HasSucceeded is True and work has been saved
Restart-Computer
```

After restart run `Test-ComputerSecureChannel -Verbose` on the member, then sign in at the console as `LAB\priya` and change the initial password. Check `whoami /user`, `whoami /groups`, `$env:LOGONSERVER` and `klist.exe`. For join failures read `C:\Windows\debug\NetSetup.log`. Check pre-existing computer object ownership and join hardening before assuming a network problem. Do not remove and rejoin immediately. Preserve the error.

### 4. Manage, delegate and audit

```powershell
# Run against the same writable DC for before and after
$dc='DC01.lab.example'
$old=(Get-ADUser priya -Server $dc -Properties Description).Description
Set-ADUser priya -Server $dc -Description 'LAB-DIR-042'
Get-ADUser priya -Server $dc -Properties Description | Select-Object SID, ObjectGUID, Description
# After inspecting 5136 restore the original value
if ($null -eq $old) { Set-ADUser priya -Server $dc -Clear description }
else { Set-ADUser priya -Server $dc -Description $old }
```

Set the SACL first using [AD object auditing](../../logging/docs/logging.md#63-ad-object-changes-and-access). For normal administration, use `Disable-ADAccount`, `Enable-ADAccount`, `Unlock-ADAccount`, `Set-ADAccountExpiration`, `Set-ADAccountPassword -Reset` with a secure prompt, and `Set-ADUser -ChangePasswordAtLogon $true` against an approved identity. Unlocking without finding an old saved credential can cause immediate relock. Look at 4740 CallerComputerName and subsequent 4771, 4776 or 4625 failures. Check service, scheduled task, mapped drive and mobile clients. Review impact before resetting any application account.

For limited help desk rights create a global security group GG_LabHelpdesk. Right-click **People** → Delegate Control → select the group → Reset user passwords and force password change at next logon. Use a separate support user in that group. Test a disposable ordinary account inside People and verify an outside account is denied. Audit 4724 and the delegation ACL change. Remove the exact delegated entries through Advanced Security when the exercise ends. Delegating on an OU applies to its permitted descendants, unlike adding someone to Domain Admins.

Domain password and lockout rules normally come from domain-level account policy. A password policy linked only to a workstation OU can affect local accounts there. For different domain-user policies use fine-grained password settings in AD Administrative Center → System → Password Settings Container. Target users or global security groups. Inspect `Get-ADDefaultDomainPasswordPolicy` and `Get-ADUserResultantPasswordPolicy priya`. No resultant fine-grained object generally means the default applies.

### 5. Group Policy processing

In Group Policy Management create `LAB-Workstation-Audit` linked only to Workstations. Edit the computer-side Process Creation settings in [process creation logging](../../logging/docs/logging.md#36-record-process-creation-and-arguments). A GPO has a directory object and a file part in SYSVOL. Check both if one DC applies an older version.

- Processing normally runs local, site, domain, then parent to child OU. Lower link order wins among conflicting links at one location. Enforced links and blocked inheritance modify this. Settings can also accumulate.
- Computer policy follows the computer object. User policy normally follows the person. Loopback Merge appends the computer location's user policy. Replace uses that location's user list instead. Useful for shared kiosks.
- Security filtering needs appropriate Read and Apply Group Policy permissions. WMI filters query the target before applying. A slow query delays processing. ADMX defines policy options, ADML supplies translated text. Templates affect the editor, not proof of application.
- On CL01 run `gpupdate /target:computer /force`. Compare `gpresult /r /scope computer`, GroupPolicy/Operational, `auditpol /get /subcategory:"Process Creation"` and an actual 4688. Reboot or sign out if required. On FS01 verify the workstation-only setting did not apply.

### 6. A second DC, operations masters and recovery

Join DC02 with static addressing and internal DNS. Install AD DS, choose **Add a domain controller to an existing domain**, enter `lab.example`, set a separate DSRM password, select DNS and global catalog. After restart create a harmless description change on DC01 and query DC02 by name. Inspect `repadmin /replsummary`, `repadmin /showrepl`, `dcdiag /e` and DFS Replication events. A one-DC forest cannot demonstrate inter-DC replication.

Most writes are multi-master. Five FSMO [operations assigned to one owner at a time] roles avoid conflicting changes. Schema Master handles schema writes and Domain Naming Master handles forest domain changes. Per domain, RID Master allocates RID pools, PDC emulator coordinates password priority and time, Infrastructure Master updates cross-domain references. A lost RID Master need not halt creation immediately while pools remain. Transfer roles during planned changes. Seizing a role after permanent loss requires a recovery decision.

In Sites and Services define the subnet and site, then inspect KCC [automatic replication topology builder] connections and site links. Replication metadata records versions and originating changes. A USN [local update sequence number] is meaningful on its own DC. Deletion markers must replicate before cleanup. A long-disconnected DC needs health assessment before reintroduction.

A trust allows authentication across a boundary. If A trusts B, identities from B may be granted access to A resources. Permissions are still required. Forest trusts, external trusts, selective authentication and SID filtering affect reach and accepted identity data. Practice multi-domain administration only after one forest is stable. Enable AD Recycle Bin only after reviewing its irreversible forest-wide effect. It helps recover objects deleted after enablement. It does not replace a tested system-state backup or forest recovery procedure.
### 7. Recover a policy and a disposable directory user

Use Group Policy Management → Group Policy Objects → the lab GPO → Back Up. Choose a protected folder and add a comment with the test identifier. Use Manage Backups to inspect the backup. Restore returns a GPO to its original domain. Import Settings copies policy settings into a destination GPO and can replace existing destination settings. Use a new unlinked test GPO first. OU link order, placement and filtering decisions must be documented separately. A restored GPO that is never linked cannot affect CL01.

For object recovery open AD Administrative Center → forest domain and check whether Recycle Bin is enabled. Review forest functional level and replication health before considering Enable Recycle Bin. Once enabled it cannot be turned off. Practice only in a disposable forest where it is already enabled or the irreversible change is intended. Create a spare disabled user in People, record its SID, GUID, DN and memberships, and delete only that spare object. In Deleted Objects select the correct GUID → Restore. Restore To permits a different available container. Check the recovered object's identity and group memberships on both DCs. With the necessary auditing compare 5141 and 5138, and keep any associated account management records. A recreated name with a different SID is not the same recovery.

## Verify

Check SYSVOL and NETLOGON, test the member secure channel and identify which GPO provided the effective setting.

## Troubleshooting

| Symptom | Likely cause | Fix |
|---|---|---|
| GPO missing from reports | Wrong OU or filtering | Check computer placement, Read and Apply permissions and gpresult. |
| 5136 missing after an edit | Wrong DC or SACL | Pin the test write to DC01 and check the Description audit entry. |

## References

- Continue with [Kerberos, NTLM and LDAP](../../authentication/docs/10-windows-authentication.md).
- [Install Active Directory Domain Services on Windows Server](https://learn.microsoft.com/en-us/windows-server/identity/ad-ds/deploy/install-active-directory-domain-services--level-100-) · Microsoft
- [Naming Contexts and Directory Partitions - Win32 apps](https://learn.microsoft.com/en-us/windows/win32/ad/naming-contexts-and-partitions) · Microsoft
- [Group Policy processing for Windows](https://learn.microsoft.com/en-us/windows-server/identity/ad-ds/manage/group-policy/group-policy-processing) · Microsoft
- [New-ADUser (ActiveDirectory)](https://learn.microsoft.com/en-us/powershell/module/activedirectory/new-aduser?view=windowsserver2025-ps&viewFallbackFrom=winserver2012-ps) · Microsoft
- [Windows Authentication Concepts](https://learn.microsoft.com/en-us/windows-server/security/windows-authentication/windows-authentication-concepts) · Microsoft
- [AD and LDS diagnostic event logging - Windows Server](https://learn.microsoft.com/en-us/troubleshoot/windows-server/active-directory/configure-ad-and-lds-event-logging) · Microsoft
- [Flexible Single Master Operations roles in Windows Server](https://learn.microsoft.com/en-us/windows-server/identity/ad-ds/manage/understand-fsmo-roles) · Microsoft
- [Guidance for troubleshooting Active Directory replication - Windows Server](https://learn.microsoft.com/en-us/troubleshoot/windows-server/active-directory/troubleshoot-adreplication-guidance) · Microsoft
- [How to enable LDAP signing - Windows Server](https://learn.microsoft.com/en-us/troubleshoot/windows-server/identity/enable-ldap-signing-in-windows-server) · Microsoft
- [Delegation of Control in AD DS on Windows Server](https://learn.microsoft.com/en-us/windows-server/identity/ad-ds/manage/delegation-control-wizard) · Microsoft
- [Event ID 1644 when LDAP queries are run - Windows Server](https://learn.microsoft.com/en-us/troubleshoot/windows-server/active-directory/ldap-queries-run-slowly) · Microsoft
- [Back Up and Restore Group Policy in Windows](https://learn.microsoft.com/en-us/windows-server/identity/ad-ds/manage/group-policy/group-policy-backup-restore) · Microsoft
- [Enable Active Directory Recycle Bin in Windows Server](https://learn.microsoft.com/en-us/windows-server/identity/ad-ds/get-started/adac/active-directory-recycle-bin?src=ME_User_Academy) · Microsoft
# Replication, trusts, delegation and GPO

> **Status:** draft · **Last tested:** pending Windows lab · **Applies to:** Windows Server 2022 and Windows 11

## Goal

Build a forest, join a client, create users and groups, scope policy and verify changes on a DC. Identify where a directory update stopped: the write, the replication, or the token.

## Prerequisites

- One Windows member server or workstation with access to a lab domain.
- [Windows lab overview](../../overview/docs/overview-complete.md) and [Active Directory and Group Policy](09-active-directory.md).
- [AD accounts, computers and groups](../../logging/docs/logging.md#62-ad-accounts-computers-and-groups).

## Steps

Priya joins a group on DC01. DC02 still reports the old membership and FS01 still denies access. Check three things separately. Did the write succeed on DC01? Did the directory change reach DC02? Did Priya obtain a new token and a new network session?

### 1. Identify the data and the authority

A forest shares schema and configuration. A tree has a contiguous DNS namespace. Child domains and additional trees can coexist. An OU [organizational unit] can provide delegation and policy scope. A built-in container such as Users is different from an OU. A site describes network locality and can span domains. Define subnet objects for the actual routed prefixes in Active Directory Sites and Services.

| Component | Function | Operator evidence |
|---|---|---|
| NTDS.dit and ESE | Directory database managed by the Extensible Storage Engine. Transaction logs support consistency and recovery | Inspect Directory Service messages, free space and supported backups. Never treat a copied live database as a restore |
| Domain, configuration, schema and application partitions | Domain objects, forest services/sites, attribute definitions and selected replicated data such as DNS zones | Compare naming contexts with RootDSE on each DC |
| Global Catalog | Full replica of its own domain and selected attributes for other domains | A forest-wide search may omit a property available on the owning domain's LDAP service |
| RODC | Read-only DC for locations with specific physical risk. Password replication policy limits cached credentials | Check writable DC availability for updates and review cache eligibility separately |
| LSASS, KDC, Netlogon | Security processing, Kerberos tickets, DC location and secure channel functions | Compare authentication, DNS SRV records, site selection and member machine account health |
| SYSVOL and NETLOGON | Policy files and scripts shared from DCs. DFS Replication carries SYSVOL | Compare DFS Replication logs with the separate directory replication status |
| ADWS | Service used by AD PowerShell and Administrative Center | An LDAP query may work while AD cmdlets fail. Check ADWS and TCP 9389 |

```powershell
Get-ADForest | Format-List Domains, ForestMode, GlobalCatalogs, SchemaMaster, DomainNamingMaster
Get-ADDomain | Format-List DomainMode, PDCEmulator, RIDMaster, InfrastructureMaster
Get-ADRootDSE | Format-List defaultNamingContext, configurationNamingContext, schemaNamingContext, namingContexts
Get-ADDomainController -Filter * | Select-Object HostName, Site, IsGlobalCatalog, IsReadOnly
Get-ADReplicationSubnet -Filter * | Select-Object Name, Site
Get-ADReplicationSiteLink -Filter * | Select-Object Name, Cost, ReplicationFrequencyInMinutes
```

Functional levels govern supported directory features independently of the OS edition. Check compatibility before raising them. The forest's Schema Master controls schema changes and Domain Naming Master controls domain additions/removals. Each domain has a RID Master handing out identifier pools, a PDC Emulator important for time and password operations, and an Infrastructure Master maintaining relevant cross-domain references. Record owners before retiring a DC.

### 2. Prove replication

Use the [disabled-user exercise](../../logging/docs/logging.md#62-ad-accounts-computers-and-groups) and preserve `$u`. This test needs a healthy second DC with the same partition. Before cleanup compare the object by GUID.

```powershell
foreach ($node in 'DC01.lab.example', 'DC02.lab.example') {
    $obj = Get-ADUser -Identity $u.ObjectGUID -Server $node -Properties Description, whenChanged
    $obj | Select-Object ObjectGUID, DistinguishedName, whenChanged
    Get-ADReplicationAttributeMetadata -Object $obj.DistinguishedName -Server $node |
        Where-Object AttributeName -eq 'description' |
        Select-Object Server, Version, LastOriginatingChangeDirectoryServerIdentity, LastOriginatingChangeTime
}
repadmin.exe /replsummary
repadmin.exe /showrepl DC02
Get-ADReplicationFailure -Scope Domain -Target lab.example
dcdiag.exe /test:Advertising /test:SysVolCheck /test:NetLogons
```

The KCC [Knowledge Consistency Checker] builds replication connections. Within a site updates can trigger rapid notifications. Between sites check link costs, schedules and available partners. A USN [update sequence number] belongs to one database instance. Its invocation ID distinguishes that instance. Compare originating server, attribute version, originating time and replication status. Comparing raw local USNs on two DCs cannot establish which copy is newer.

A tombstone retains deletion information so other replicas can learn about it. A DC disconnected beyond retention may carry lingering objects [stale copies]. For replication blocks preserve the error, affected partition, last healthy partner and outage duration. Follow a supported recovery procedure before reconnecting a stale replica. Avoid forced synchronization as a first diagnostic.

### 3. Resolve membership and delegated rights

- A contact can provide directory address information without a logon account. A distribution group organizes recipients. Use security groups for resource permissions.
- AGDLP means accounts → global role group → domain local resource group → permission. AGUDLP inserts a universal group to combine roles across domains. Inspect direct, recursive and effective membership. Group scope controls which objects may be nested and where access can be granted.
- Standalone managed service accounts suit one host. A gMSA [group managed service account] supports approved hosts sharing a managed service identity. A dMSA [delegated managed service account] is a newer Server 2025 capability with additional prerequisites. Do not assume the Server 2022 lab supports it.
- In AD Administrative Center → System → Password Settings Container inspect password settings objects and precedence. Link fine-grained password policies to eligible users or global security groups. Verify `Get-ADUserResultantPasswordPolicy -Identity $u.ObjectGUID`. If none applies, check `Get-ADDefaultDomainPasswordPolicy`.
- Review the OU delegation wizard with an empty test group. Delegate one task such as editing a lab user's description. Test an allowed write in scope and an equivalent denied write on another test OU. Restore the value and remove only your delegated entries. Audit entries are separate. Check protection from accidental deletion before interpreting an access denial.
- AdminSDHolder and the SDProp process can reapply permissions to protected identities. Protected Users imposes authentication restrictions. These mechanisms serve different purposes. Review actual group history and security descriptors. Avoid experiments on privileged identities.

### 4. Follow a trust

A resource domain A that trusts account domain B can accept eligible B identities. Resource permissions are still required. A two-way trust supports both directions. Parent-child and tree-root trusts connect domains within a forest. A shortcut can shorten a path. Forest trusts connect forests without automatically trusting a third forest. External trusts target particular domains. Realm trusts can connect Kerberos realms. Transitivity determines how far a trust path extends.

Use Active Directory Domains and Trusts to inspect direction, type, selective authentication and name suffix routing. Inspect `Get-ADTrust -Filter * | Select-Object Name, Direction, TrustType, ForestTransitive, SelectiveAuthentication, SIDFilteringQuarantined, SIDFilteringForestAware`. SID filtering limits which identifiers from an outside authority can be honored. Selective authentication adds an allowed-to-authenticate check on selected computers. Review 4706, 4707, 4716, relevant Kerberos referrals and the target's 4624/4625. Never relax trust protections for a test.

### 5. Diagnose policy in five steps

1. In Group Policy Management select a single test computer OU. Check link status, order and the computer or user half. Normal processing is Local → Site → Domain → parent then child OU. At a container, link order 1 has higher precedence. Block inheritance and enforced links change this result.

2. Check Read and Apply Group Policy rights for the target, computer read requirements for retrieval, and any WMI filter result. Loopback in Merge adds user policies from the computer's location later. Replace uses the computer location's user list instead of the ordinary user list.

3. Check the editing templates. ADMX describes policy options and ADML supplies localized text. A Central Store under SYSVOL Policies\PolicyDefinitions affects editors. Copying a template alone does not deploy its settings.

4. Compare the Group Policy Container in AD with the Group Policy Template in SYSVOL. Check both versions, the link on the OU, DFS replication, script paths, software package read access and policy client events. Startup/shutdown scripts and logon/logoff scripts use different identities. Preferences can persist. Restricted Groups can replace existing membership. Pilot separately.

5. On the test computer run `gpupdate.exe /target:computer`, then `gpresult.exe /scope computer /r`. Check user scope in the actual user session. Use Resultant Set of Policy, GroupPolicy/Operational and a functional test. Compare `auditpol.exe /get /category:*`, firewall ActiveStore, Defender state, certificate enrollment and actual local groups. Some settings wait for startup or sign-in.

```powershell
Get-GPO -All | Select-Object DisplayName, Id, ModificationTime, GpoStatus
Get-GPInheritance -Target 'OU=Workstations, OU=Lab, DC=lab, DC=example'
Get-GPOReport -All -ReportType Html -Path "$out\gpos.html"
```

Use a new protected `$out` folder and the GroupPolicy module. A 5136 on the GPO or OU proves a specific directory change. It cannot prove a client received that setting. Compare the [object and file audit sources](../../logging/docs/logging.md#64-ad-scope-and-replication).

### 6. Retire a lab controller deliberately

Before normal demotion verify another writable DC, recent backups, DNS and Global Catalog availability, healthy replication and transferred role ownership. Repoint client DNS settings and dependencies. In Server Manager → Remove Roles and Features select AD DS → **Demote this domain controller**. Review prerequisites and stop at any warning about the last DC, remaining partitions or forced removal. Only proceed on a scheduled disposable secondary with a recovery plan. Check Sites and Services, DNS records, role owners, SYSVOL, sign-ins and replication afterward. Permanent loss of a DC follows the separate [forest recovery procedure](../../recovery/docs/01-restore-drills.md).

## Verify

- The write succeeded on the originating DC (check 5136, whenChanged, attribute version).
- The change replicated to the partner DC (check `repadmin /replsummary`, attribute metadata on both).
- The user obtained a new token and a new network session (check 4624, `klist`, share access).
- Trust direction, type, selective authentication and SID filtering are inspected.
- GPO link order, security filtering, WMI filters and loopback are checked.
- The DC demotion prerequisites are verified before proceeding.

## Troubleshooting

| Symptom | Likely cause | First check |
|---|---|---|
| Write succeeded on DC01 but DC02 shows old value | Replication failure, lingering object, or wrong partition | `repadmin /replsummary`, `repadmin /showrepl`, attribute metadata on both DCs |
| Group membership changed but access still denied | Token not rebuilt, or resource group not updated | Sign out and back in, check effective membership, verify resource ACL |
| GPO not applied to client | Link order, security filtering, WMI filter, or loopback | `gpresult /r`, Group Policy Management, GroupPolicy/Operational |
| Trust authentication fails | Selective authentication, SID filtering, or name routing | `Get-ADTrust`, 4706/4707/4716, Kerberos referrals |
| AD cmdlets fail but LDAP works | ADWS not running or TCP 9389 blocked | Check ADWS service, firewall, and `Test-NetConnection -Port 9389` |
| DC demotion blocked | Last DC, remaining partitions, or role ownership | Check warnings, transferred roles, DNS, GC, and replication health |

## References

- [Replication concepts](https://learn.microsoft.com/en-us/windows-server/identity/ad-ds/get-started/replication/active-directory-replication-concepts) · Microsoft
- [Stale directory objects](https://learn.microsoft.com/en-us/troubleshoot/windows-server/active-directory/information-lingering-objects) · Microsoft
- [Operations master roles](https://learn.microsoft.com/en-us/windows-server/identity/ad-ds/manage/understand-fsmo-roles) · Microsoft
- [Delegated managed service accounts](https://learn.microsoft.com/en-us/windows-server/identity/ad-ds/manage/delegated-managed-service-accounts/delegated-managed-service-accounts-overview) · Microsoft
- [Protected groups](https://learn.microsoft.com/en-us/windows-server/identity/ad-ds/plan/security-best-practices/appendix-c--protected-accounts-and-groups-in-active-directory) · Microsoft
- [Group Policy processing](https://learn.microsoft.com/en-us/windows-server/identity/ad-ds/manage/group-policy/group-policy-processing) · Microsoft
- [Loopback](https://learn.microsoft.com/en-us/troubleshoot/windows-server/group-policy/loopback-processing-of-group-policy) · Microsoft
- [Planned DC removal](https://learn.microsoft.com/en-us/windows-server/identity/ad-ds/deploy/Demoting-Domain-Controllers-and-Domains--Level-200-) · Microsoft
- Continue with [Kerberos, NTLM and LDAP](../authentication/docs/10-windows-authentication.md).
- [Windows course map](../../overview/docs/01-course-map.md) · [Windows logging book](../../logging/docs/logging.md)