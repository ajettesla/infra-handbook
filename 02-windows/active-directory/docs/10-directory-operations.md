# Replication, trusts, delegation and GPO

> **Status:** draft · **Last tested:** pending Windows lab · **Applies to:** Windows Server 2022 and Windows 11

## Goal

Build a forest, join a client, create users and groups, scope policy and verify changes on a DC. Identify where a directory update stopped: the write, the replication, or the token.

## Prerequisites

- One Windows member server or workstation with access to a lab domain.
- [Windows lab overview](../../overview/docs/00-index.md) and [Active Directory and Group Policy](09-active-directory.md).
- [AD accounts, computers and groups](../../logging/docs/README.md#62-ad-accounts-computers-and-groups).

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

Use the [disabled-user exercise](../../logging/docs/README.md#62-ad-accounts-computers-and-groups) and preserve `$u`. This test needs a healthy second DC with the same partition. Before cleanup compare the object by GUID.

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

Use a new protected `$out` folder and the GroupPolicy module. A 5136 on the GPO or OU proves a specific directory change. It cannot prove a client received that setting. Compare the [object and file audit sources](../../logging/docs/README.md#64-ad-scope-and-replication).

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
- [Windows course map](../../overview/docs/01-course-map.md) · [Windows logging book](../../logging/docs/README.md)