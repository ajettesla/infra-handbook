# AD scope and replication

<span id="select-ad-objects-inheritance-and-replication-audits"></span>

**How-to** · Advanced · Server 2022 lab  
[Course home](README.md) · [Lab status](README.md#test-status) · [Glossary](glossary.md)

An audit rule can cover one attribute, a container or a class of child objects. Choosing the wrong scope hides changes or creates excessive volume.

## Prerequisites

Start with the [single-object lab](03-directory-objects.md). A security group edit can produce a high-level event such as 4728 and, with a separate rule on the member property, a 5136 change. A read of the same group is different. Auditing every read of the domain root can fill Security quickly.

Record the [starting settings](01-log-types.md) before any change. Use only your own isolated lab. Follow the domain policy owner for managed computers.

## Steps

### Plan the scope before adding an entry

On a disposable OU use **dsa.msc → View → Advanced Features → OU Properties → Security → Advanced → Auditing → Add**. Select a dedicated operator, Success and **Descendant User objects**. Choose Write description. Check the inherited rule on an ordinary user inside the OU. Compare the same permitted action on a separate disposable user outside its scope. For a failed operation select a separate Failure rule matching a right the test operator already lacks. Check 4662. Never grant that right to make an audit test pass.

**This object only** applies to the selected object. **Descendant objects** apply by inheritance where allowed. Creating children is checked on the parent container. Permissions and auditing are separate tabs. Protected accounts can have different inheritance. Confirm the effective audit entry on the specific target. For advanced objects use an authorized directory console connected to the correct naming context [directory partition]. Inspect these locations first. Practice writes on disposable equivalents only.

| Target | Location and narrowly selected operation | Verify on the writing DC |
|---|---|---|
| Domain root | Domain DN, this object only, change permissions or owner, selected extended rights | 4662, changed rights and subject. Check the specific GUID before judging a control access |
| User | People OU → descendant users, selected write such as description or userAccountControl | 5136 attribute, old/new values when present, 4738 where applicable |
| Computer | Lab computer, write dNSHostName or servicePrincipalName | 5136, 4742, computer identity and service owner |
| Security group | Group object, Write members (member) | 5136 and scope-appropriate add/remove IDs |
| OU | Selected child class create on parent, delete on object, write on chosen descendants | 5137, 5138, 5139 and 5141 use different target rules |
| AdminSDHolder | CN=AdminSDHolder,CN=System in the domain, this object only, change permissions/owner | Inspect protected object permissions separately. Changes can propagate to protected objects |
| Group Policy Object | CN=Policies,CN=System, specific policy GUID, versionNumber and extension attributes. Also audit gPLink on the linked OU | 5136 for directory change, 4663 on selected SYSVOL files, GroupPolicy/Operational on the client |
| KRBTGT | Locate the actual domain account, review reset, identity and security changes | 4724/4738 and scoped attribute events. Never request account secrets or reset it for a test |
| Service accounts | Specific account, servicePrincipalName, msDS-AllowedToDelegateTo, userAccountControl. Inspect msDS-AllowedToActOnBehalfOfOtherIdentity on resource computers | 5136 for selected writes. Compare service owner and approved delegation targets |
| Certificate templates | Configuration → Services → Public Key Services → Certificate Templates, chosen template only | 5136 for attribute changes, 4662 for rights, [CA-side template events](12-certificates.md) separately |
| Domain Controllers OU | Selected descendant computers, group policy link changes on OU itself | 4742, 5136, actual computer policy on the DC |
| DNS objects | MicrosoftDNS under DomainDnsZones or ForestDnsZones, or legacy System container | dnsRecord writes on selected dnsNode objects. Compare DNS Server Audit and record type |
| Trust | Specific trustedDomain object under CN=System | 4706, 4707, 4716 plus selected attribute writes and actor. Use approved history |
| Schema | Schema naming context, classSchema and attributeSchema creations or changes | 5137/5136 and approved schema extension record. Avoid schema edits for testing |
| AD FS configuration | Domain → Program Data → Microsoft → ADFS, selected object access. Review Microsoft's broader Defender for Identity scope separately | 4662 on DC, scoped 5136 for writes. Correlate with farm evidence |

```powershell
Import-Module ActiveDirectory
$dc = 'DC01.lab.example'
Get-ADRootDSE -Server $dc | Select-Object defaultNamingContext,configurationNamingContext,schemaNamingContext,namingContexts
Get-ADUser -Identity krbtgt -Server $dc -Properties PasswordLastSet |
    Select-Object DistinguishedName,SID,PasswordLastSet
Get-ADReplicationAttributeMetadata -Object $u.DistinguishedName -Server $dc |
    Where-Object AttributeName -eq 'description' |
    Select-Object AttributeName,Version,LastOriginatingChangeTime,LastOriginatingChangeDirectoryServerIdentity
```

The last command uses the still-existing `$u` from the account lab. Metadata can identify the originating DC and version. It does not identify the operator. Use Security there. For a GPO edited through Group Policy Management, compare its AD version and `\\lab.example\SYSVOL\lab.example\Policies\{policy-guid}\GPT.INI`. Limit filesystem auditing to a practice GPO. Verify the winning setting on the receiving computer. A directory edit by itself cannot prove deployment.

### Less common policies

Use the same computer policy root as [DC accounts](02-domain-controller.md). Begin with read-only `auditpol /get`. These are separate local lab alternatives, not a universal baseline.

| Category → audit subcategory | Outcome and Security IDs | Controlled check |
|---|---|---|
| Account Management → Distribution Group Management | S, local 4744–4748, global 4749–4753, universal 4759–4763 | Add/remove a member from an empty lab distribution group, compare 4751/4752 for global |
| Account Management → Other Account Management Events | S, 4782 and 4793 on applicable paths | Review historical events. Ordinary user creation will not exercise these uncommon operations |
| DS Access → Directory Service Replication | S + F, 4932 start and 4933 end | Observe scheduled synchronization between two practice DCs |
| DS Access → Detailed Directory Service Replication | S + F, 4928–4931 partner changes, 4934 attributes, 4935/4936 failure start/end, 4937 lingering object removed | Short diagnostic window only. Compare current replication status and measure volume |
| Privilege Use → Sensitive Privilege Use | S + F, 4673/4674 | Review an approved privileged operation. 4672 alone reports rights assigned at logon |

```powershell
auditpol.exe /set /subcategory:"Distribution Group Management" /success:enable
auditpol.exe /set /subcategory:"Other Account Management Events" /success:enable
auditpol.exe /set /subcategory:"Directory Service Replication" /success:enable /failure:enable
auditpol.exe /set /subcategory:"Detailed Directory Service Replication" /success:enable /failure:enable
auditpol.exe /set /subcategory:"Sensitive Privilege Use" /success:enable /failure:enable
repadmin.exe /showrepl DC01
repadmin.exe /replsummary
Get-WinEvent -FilterHashtable @{LogName='Security';Id=4928,4929,4930,4931,4932,4933,4934,4935,4936,4937;StartTime=(Get-Date).AddMinutes(-10)}
```

On a single DC there may be no partner activity. On two DCs, distinguish directory replication from DFS Replication for SYSVOL. Export the observation, compare rates and return the test settings to their prior values.

## What you should see

With two partners, compare 4932 and 4933 where selected. Match a directory change to its original writer separately.

## If it goes wrong

Check the object receiving the rule and whether inheritance is blocked. A single DC has no replication partner.

## Restore and verify

Review the previous scope. Remove only temporary entries and restore the selected flags. Check that unrelated object rules survived.

## References



[Directory auditing and inheritance](https://learn.microsoft.com/en-us/defender-for-identity/configure-windows-event-collection) · [Distribution groups](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/audit-distribution-group-management) · [Replication](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/audit-directory-service-replication) · [Detailed replication](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/audit-detailed-directory-service-replication) · [Logging index](README.md)

---

**Next** · [6.5 · LDAP and directory diagnostics](10-ntds-ldap.md)
