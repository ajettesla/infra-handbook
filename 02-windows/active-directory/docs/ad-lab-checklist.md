# 10.09 — Integrated AD lab verification checklist

[← 10.08 AD RMS](ad-rms.md) · [Chapter guide](../../10-active-directory/README.md) · [11 Windows authentication →](../../authentication/docs/authentication-complete.md)

This replaces the two older repeated walkthroughs with one sequence of checkpoints. It is **not a second forest deployment**. Read [10.00](active-directory-complete.md) and use one setup route. The optional AD LDS/RMS role labs are not needed for the core domain exercise. Live validation pending.

## 1. Build and locate the first DC

Use DC01 (10.10.10.10) in the existing private topology, static IP, internal DNS, planned time and an offline-preserved DSRM password. Follow [forest deployment](active-directory-complete.md#7-lab-build-the-first-forest-and-dc). Verify before joining any member:

```powershell
Get-ADForest | Select RootDomain,ForestMode
Get-ADDomain | Select DNSRoot,DomainMode
Get-SmbShare -Name SYSVOL,NETLOGON
dcdiag.exe /test:DNS
dcdiag.exe /test:Advertising /test:SysVolCheck
```

If DNS locator is absent, return to [09 DNS/DHCP](../../networking/docs/dns-dhcp-implementation.md); no amount of user password resets will fix DC discovery.

## 2. Organize objects and join members

The optional [New-LabDirectory.ps1](../scripts/New-LabDirectory.ps1) provisions the OU tree, Priya and two role/resource groups in an **empty** lab. Run it once from the repository root instead of the main manual setup; it refuses a pre-existing Lab OU and target name collisions. It does not automatically roll back partial writes; inspect results before any retry.

```powershell
.\02-windows\active-directory\scripts\New-LabDirectory.ps1
Get-ADGroupMember DL_FS01_Reports_Read -Recursive
Get-ADUser priya -Properties Enabled,MemberOf
```

Join CL01 to Workstations and FS01 to Servers following [main join](active-directory-complete.md#82-domain-join). For join failure preserve `C:\Windows\debug\NetSetup.log`, check DC locator, time, delegated join permissions and pre-existing account reuse hardening. Do not immediately remove and rejoin.

On CL01 as a member computer:

```powershell
Test-ComputerSecureChannel -Verbose
nltest.exe /dsgetsite
whoami.exe /user
whoami.exe /groups
klist.exe
```

Use the actual Priya session for token evidence. Do [SMB and permissions](../../storage/docs/smb-file-services.md) separately to create the Reports share and confirm allowed/denied access.

## 3. Prove write, replication, and authentication separately

Add DC02 with [main promotion](active-directory-complete.md#152-deploy-dc02). Perform the unique-object [10.03 experiment](replication-topology.md) and [10.04 auditing](directory-audit-operations.md).

```mermaid
flowchart LR
    A["Write accepted on DC01"] --> B["Inspect attribute metadata"]
    B --> C["Read same GUID on DC02"]
    C --> D["Fresh token / ticket on CL01"]
    D --> E["New FS01 session"]
    E --> F["Resource authorization"]
```

Solving an earlier step does not prove the later one. A replicated membership change is not an updated token; a Kerberos ticket does not guarantee file rights. Use evidence at the responsible host.

## 4. Prove workstation policy and audit generation

Use [10.05](group-policy.md) for test marker and GPC/GPT, then [10.06](group-policy-advanced.md) for pilot controls and Audit Process Creation. Compare CL01 and untouched CL02. Document GPO ID, link, target, version, result, actual auditpol state and 4688. Remove unique lab GPOs only after their links are removed and settings verified/restored.

## 5. Exercise recovery and operational readiness

GPO backup/restore and import are different; verify an imported test GPO while it is unlinked. If AD Recycle Bin is already enabled (or planned irreversible feature enablement approved), use a spare disabled user, record SID/GUID/DN and memberships, delete and restore eligible object, verify original SID and replicate. Compare 5141 and 5138 when auditing configured. If disabled, do not casually enable forest-wide feature.

Before deliberately demoting DC02, check another writable DC remains healthy, role ownership, DNS and GC capacity, SYSVOL, clients and tested backups. Use supported normal demotion on a designated disposable secondary; stop at warnings about last DC, partitions or forced removal. Verify site/DNS metadata and sign-ins afterwards. Permanent loss or compromise belongs to [forest recovery](../../recovery/docs/backup-bare-metal-forest.md).

## 6. Record actual outcomes

| Test | Host | Expected proof | Actual / time |
|---|---|---|---|
| Forest healthy | DC01 | Locator, SYSVOL, NETLOGON | Record |
| Object lifecycle | DC01 | Account GUID and Security audit | Record |
| Directory replication | DC02 | Same value/origin metadata | Record |
| Domain sign-in | CL01 | Fresh token, logon evidence | Record |
| Resource access | FS01 | Correct effective ACL outcome | Record |
| GPO application | CL01 | RSoP, active setting, 4688 if configured | Record |
| Negative controls | CL02 / separate user | Out-of-scope setting/action denied | Record |
| Collection | Collector | Raw record and normalized event aligned | Record |
| Recovery/cleanup | Each owning host | Baseline restored, lab objects removed | Record |

No expected outcome in this checklist is a recorded result. Preserve evidence securely; use [logging](../../logging/docs/logging.md) and [collection](../../collection/docs/collection-complete.md) to confirm ingestion.
