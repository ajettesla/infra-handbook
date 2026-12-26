# Windows recovery projects — file, system state, bare metal and AD forest

**Chapter 22 · Further study 22.01 — Backup and recovery**

[Main lesson](recovery-complete.md) · [Course map](../../overview/docs/overview-complete.md#reading-order)

> Lab workbook · Windows Server 2022/2025 · disposable infrastructure only · live execution pending. Read [recovery fundamentals](recovery-complete.md), [AD DS](../../active-directory/docs/active-directory-complete.md), [storage](../../storage/docs/storage-complete.md) and [log lifecycle](../../logging/docs/log-lifecycle.md). This is a staged recovery rehearsal, not a production incident runbook.

## 1. Choose what is being protected before choosing a restore command

A backup copy is independent of the source and retained under a documented policy. A VSS snapshot is a point-in-time view used by a requester, writer and provider; without exporting it to independently retained storage, losing the disk can lose the snapshot. VM checkpoints are not equivalent to application-consistent backup. A backup can be successful but unusable for the requested recovery unit.

**Backup creation and isolated recovery.**

```mermaid
flowchart TD
    A["Application or AD DS"] --> W["VSS writer prepares consistent data"]
    V["Source volume"] --> P["VSS provider creates snapshot"]
    W --> P
    P --> R["Backup requester reads snapshot"]
    R --> T["Protected backup target"]
    T --> O["Separately retained copy"]
    C["Catalog, recovery media and keys"] --> I["Isolated recovery"]
    O --> I
    I --> E["Restore acceptance tests"]
```

| Recovery unit | Backup content | Target | Proof |
|---|---|---|---|
| One file or directory | Data and metadata (ACL if supported) | alternate folder | comparison of content/hash, owner, ACL and access |
| Data volume | filesystem/image | separate approved volume | volume mount, workload integrity |
| System state | OS configuration/registry, boot/system components, role-specific components such as AD DS/SYSVOL on DC | supported same OS instance | role operation and configuration, not entire data volume |
| Bare metal | critical volumes needed to boot; include data volumes explicitly if needed | compatible replacement machine | WinRE restores bootable server and roles |
| Full server | selected/all required volumes and application-aware configuration | isolated replacement | dependent workloads, identity, network, data |
| AD forest | one known-good writable DC backup per domain, separate recovery material; role backups | network-isolated forest | restored trust baseline, healthy directory/DNS/SYSVOL and authentication |

RPO [recovery point objective] specifies maximum tolerable loss of data since a trusted recovery point; RTO [recovery time objective] specifies tolerated downtime. Measure actual start/finish and unavailable operations; a backup age alone is not RTO. Plan backup coverage for role databases, keys, DNS, GPOs, local configuration, shares, certificates, applications and separate dependencies. Application logs are evidence, not a replacement for data.

## 2. Lab topology and prerequisities

- Start with a **separate Windows Server member VM BACKUPLAB**; do not use DC01 for the first destructive recovery. Create an additional empty virtual disk as backup target; example E: only after proving the intended disk. A separate destination or immutable/offline protected copy is required before realistic disaster testing.
- Use licensed installation media matching build, architecture and firmware (UEFI/BIOS); keep recovery media and VM console access available. Record disk layout, drivers, BitLocker recovery material via approved custody, roles, system version and network identity. Never put recovery keys, DSRM passwords, backup file contents or real secrets in Git.
- For forest project create a completely isolated duplicate *lab forest* with no network route or shared DNS to the existing forest. Either use a separate forest created for this exercise or a restored lab copy on a disconnected virtual switch. Never attach recovered duplicate DCs to production or an original lab domain.
- Design backup targets with least privilege, capacity, retention, recovery key custody, and a distinct authorized backup/recovery admin. Maintain change approval even for disposable exercises. Do not mount unknown backups on shared systems.

```powershell
Get-ComputerInfo -Property WindowsProductName,OsBuildNumber,WindowsInstallationType
Get-Disk | Select Number,FriendlyName,PartitionStyle,Size,OperationalStatus
Get-Partition
Get-Volume | Select DriveLetter,FileSystem,HealthStatus,SizeRemaining
Get-WindowsFeature Windows-Server-Backup
Get-Service VSS
vssadmin.exe list writers
```

Some VSS writers are workload-specific. An error writer state is a failure boundary; capture the actual event and fix the workload before trusting backup. Do not reset all writers arbitrarily.

## 3. Project A — restore a small file to an alternate folder

### Configure the backup role

On BACKUPLAB, Server Manager > Add Roles and Features > Features > Windows Server Backup. Alternatively, in an elevated console, review and install only on this lab:

```powershell
Install-WindowsFeature Windows-Server-Backup -IncludeManagementTools
Get-WindowsFeature Windows-Server-Backup
Get-Command -Module WindowsServerBackup
wbadmin.exe get status
```

Inspect Windows Server Backup console (wbadmin.msc), Local Backup, Backup Once vs Backup Schedule. Scheduled backup target choices differ: dedicated disk may be reformatted and hidden, a volume consumes allocated space, a remote share can have overwrite/credential/retention limitations. Do not choose an existing data disk. Use a new dedicated test target only. Review VSS full vs copy: copy does not affect other backup products' incremental history; use full only with an agreed backup strategy.

### Generate and preserve a lab file

```powershell
$lab = Join-Path $env:SystemDrive ('HandbookBackup-' + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $lab -ErrorAction Stop | Out-Null
$file = Join-Path $lab 'sample.txt'
Set-Content -LiteralPath $file -Value 'Original lab record v1' -Encoding UTF8
$original = (Get-FileHash -LiteralPath $file -Algorithm SHA256).Hash
Get-Acl -LiteralPath $file | Format-List Owner,Access
$lab
$original
```

Document the exact private path, hash and ACL. In WSB > Backup Once > Different options > Custom > Add Items > choose that folder, destination local dedicated E: only after verification, advanced VSS setting choose copy for independent exercise. Review summary and run. CLI alternative in elevated shell, not both:

```powershell
# E: is an example dedicated backup-only volume. Check before proceeding:
Get-Volume -DriveLetter E
# Confirm backup volume is NOT source, critical, or containing irreplaceable data.
wbadmin.exe start backup "-backupTarget:E:" "-include:$lab" -vssCopy
if ($LASTEXITCODE -ne 0) { throw 'Backup exited with an error; inspect status' }
wbadmin.exe get versions -backupTarget:E:
```

Accept only if catalog shows version, machine, backup and intended items. Inventory versions using the exact displayed version identifier (format may be localized). WSB can report successful backup yet not include the expected data. Check version content before altering the file.

```powershell
$version = Read-Host 'Enter exact identifier shown by wbadmin get versions'
wbadmin.exe get items "-version:$version" -backupTarget:E:
```

### Restore and verify

Change only the unique lab file to v2, keeping v1 hash in notes. In Recover wizard choose This server, select backup date, Files and Folders, exact file, recover to **another location** with Create copies option if available; restore access permissions as intended. CLI example (inspect help and substitute exact lab path):

```powershell
$restore = Join-Path $env:SystemDrive ('HandbookRestore-' + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $restore -ErrorAction Stop | Out-Null
Set-Content -LiteralPath $file -Value 'Changed lab record v2' -Encoding UTF8
wbadmin.exe start recovery "-version:$version" "-items:$file" -itemType:File -backupTarget:E: "-recoveryTarget:$restore" -overwrite:CreateCopy
Get-ChildItem -LiteralPath $restore -Recurse -File | Select FullName,Length
```

The recovered path may include the relative hierarchy; identify exact restored sample, compare SHA256 to the recorded original and ensure live v2 is unchanged. Check ACL/owner separately and try an authorized ordinary user read. Record restore duration and recovery point. Do not mark a restore successful solely from WSB status. Delete only newly created lab folders when evidence retention permits; keep version until the next project passes.

## 4. Project B — full server backup and bare-metal recovery

Bare-metal restore replaces entire selected disks. Perform on a disconnected blank recovery VM, NEVER on the source. Same build/architecture, firmware mode, comparable compatible hardware/drivers and disk layout/capacity. Ensure backup includes all boot/critical volumes and explicit workload data volumes. VSS-consistent apps may still need app-specific recovery (SQL database, CA, cluster etc.).

### Record pre-backup state

On member VM create a harmless test service/config data or use test marker from Project A. Record OS, hostname/domain, firmware mode, partition layout, installed roles and test application state. Verify backup target and space, separate from critical volumes. In WSB Backup Once choose Full server or Custom > Bare metal recovery with explicit additional data volumes. CLI alternatives:

```powershell
# Critical boot/system volumes, plus any required data volumes chosen separately:
# Run on dedicated member VM after approval, not a DC or cluster.
wbadmin.exe start backup -backupTarget:E: -allCritical -vssCopy
wbadmin.exe get versions -backupTarget:E:
# For data volume D: too, choose a separate approved backup operation:
# wbadmin.exe start backup -backupTarget:E: -allCritical -include:D: -vssCopy
```

Do not select E: as source. Critical may not include all data. Verify catalog; record volume IDs and protected backup copy. If BitLocker is in use, plan recovery keys and supported recovery procedure; do not decrypt disks to make the lab easier.

### Restore to compatible blank VM

1. Stop before changing disk layout; create replacement VM with no production network, matching firmware, sufficient blank disks and backup target accessible read-only where feasible. Preserve source intact, label VM RECOVERLAB. Avoid duplicate computer names/IPs reachable together.
2. Boot matching Windows installation ISO, choose Repair your computer / Troubleshoot > System Image Recovery on a supported environment. If backup on network, use an isolated authorized share and appropriate credentials; do not expose credentials in a command line. Supply compatible storage/network drivers if needed.
3. Select exact machine/image/version. Review all affected disks and exclude destination backup disks. The restore is destructive to selected replacement disks; confirm only blank disposable virtual disks before starting. Never use re-create disks against source.
4. After restore, boot on isolated network. Verify startup, System log, disks, file/hash, roles, service startup and configured local accounts. Ensure no restored service contacts shared infrastructure. If domain member, use isolated directory appropriate to that restored state, or test local sign-in and service without network. Do not repair trust against the live domain as a lab shortcut.

WinRE provides wbadmin start sysrecovery on supported Windows recovery environments. Read actual command help and Microsoft guidance with version and target; GUI is recommended for the first destructive test. Do not automate unattended system recovery. Record RTO, backup age, missing data, driver/firmware mismatches and manual recovery steps. The source machine remains untouched. Cleanup: shut down recovered copy, disconnect isolated backup target and dispose only the recovery VM after acceptance and evidence review.

## 5. System state vs directory object restore

System state is a specific backup type. On authorized isolated DC with WSB feature:

```powershell
# Read first and confirm this is the designated isolated DC.
hostname.exe
Get-Service NTDS,DFSR,DNS
wbadmin.exe get versions -backupTarget:E:
# Approved backup (not a restore):
wbadmin.exe start systemstatebackup -backupTarget:E:
wbadmin.exe get versions -backupTarget:E:
```

Keep a known-good full server backup AND an explicit system-state backup, per forest recovery design. A file-level backup of NTDS.dit or SYSVOL is not an AD-aware backup. Keep old backup versions only within supported age constraints, including tombstone lifetime/backup lifetime and trusted date relative to compromise. System-state recovery is typically onto the same OS installation/compatible state, not an arbitrary new Server build. Do not roll back a snapshot of a production DC; VM-Generation ID support reduces certain virtualization hazards but is not a forest recovery plan.

If a single AD object was accidentally deleted and AD Recycle Bin was enabled before deletion, use supported Recycle Bin recovery (main AD DS guide). A single failed DC in a healthy domain is often rebuilt and promoted from healthy DCs; object recovery, DC rebuild and forest recovery are distinct. An authoritative object restore makes selected restored objects replicate with higher version; nonauthoritative restore allows replication from peers where healthy; authoritative SYSVOL is a separate DFSR operation. Do not perform authoritative operations unless required by the approved plan.

## 6. Forest recovery rehearsal from scratch

This is a full-disaster scenario, not ordinary replication repair. Before failure, build a **separate intentionally disposable forest** with root domain, DC01 and DC02; optional child domain only after root rehearsal. Create a test user, group and GPO, record GUID/SID and policy version, backup at known-good time, create a later harmless marker change to demonstrate expected RPO loss. Record all role owners, domain/forest functional levels, DNS topology, GC, trust, time hierarchy, DSRM account custody, restore media, protected system-state/full backups, isolated network and known-good privileged credentials. Use the same build and Microsoft version-specific forest recovery guide. Have a written approval/stop point after each phase.

**Forest recovery decision path (isolated rehearsal).**

```mermaid
flowchart TD
    A["Declare recovery and choose trusted backup for each domain"] --> B["Isolate old DCs and recovery network"]
    B --> C["Restore first writable DC in forest root"]
    C --> D["Recover AD nonauthoritatively and SYSVOL authoritatively per guide"]
    D --> E{"Root directory, DNS and SYSVOL healthy?"}
    E -->|No| F["Stop and resolve using recovery guide"]
    E -->|Yes| G["Recover first writable DC in each child domain in order"]
    G --> H["Clean stale metadata, secure role owners and reset required secrets per guide"]
    H --> I["Rebuild remaining DCs and validate DNS, GC and SYSVOL"]
    I --> J["Verify replication, trust, authentication and policy"]
    J --> K["Restore dependent services and approve controlled reconnection"]
```

### Phase 1 — assessment and isolation

Determine whether forest recovery is necessary, incident scope, trusted backup point, surviving infrastructure, security risks, and dependencies. For compromise, assume previously privileged credentials may be unsafe; coordinate incident response, preserve evidence and choose verified clean backup. Shut down/isolate failed or suspect DCs before restoring. Never reconnect an old DC to this recovered forest. Record trusted time and exact backup IDs. For multi-domain forest restore one writable DC per domain, root first then appropriate parent/child order; do not start all backups at once.

### Phase 2 — first writable DC

On isolated compatible recovery VM restore full server backup through recovery environment if needed. Follow Microsoft's current procedure to boot Directory Services Restore Mode (DSRM) with separately held DSRM credential and restore system state using the exact validated version, not a copied database. For root forest first DC, Microsoft specifies nonauthoritative AD DS plus authoritative SYSVOL; subsequent DCs resynchronize from it. Check whether SYSVOL uses DFSR; use supported procedure for that replication engine. This is a stop-and-verify point. Use current official [nonauthoritative AD DS](https://learn.microsoft.com/windows-server/identity/ad-ds/manage/forest-recovery-guide/ad-forest-recovery-perform-nonauthoritative-restore) and [authoritative SYSVOL](https://learn.microsoft.com/windows-server/identity/ad-ds/manage/forest-recovery-guide/ad-forest-recovery-authoritative-recovery-sysvol) instructions for restore flags and exact sequence. Do not apply a generic -authsysvol to multiple DCs or directly manipulate DFSR registry/AD attributes from an unrelated runbook.

### Phase 3 — restore domain infrastructure and secure baseline

Follow the official forest recovery checklist for assigning/seizing required FSMO roles (only when previous owner is permanently removed), removing metadata for DCs never returning, DNS and necessary GC, time, resetting affected DC machine passwords/trusts and KRBTGT according to Microsoft guidance. Plan password changes for privileged accounts and service identities; two KRBTGT resets are separated by verified replication convergence and applicable ticket lifetime requirements, not immediate arbitrary repetition. Restore group membership and ACLs from a trusted state; inspect unexpected changes instead of automatically restoring everything. Avoid direct commands for high-impact metadata/secret operations outside the exact official runbook, since topology and compromise scope determine the safe order.

On recovered root, run read-only health checks before proceeding:

```powershell
Get-ADDomain
Get-ADForest
Get-ADDomainController -Filter * | Select Name,Site,IsGlobalCatalog
netdom.exe query fsmo
dcdiag.exe /test:Advertising /test:SysVolCheck /test:DNS
Get-SmbShare -Name SYSVOL,NETLOGON
Resolve-DnsName -Type SRV _ldap._tcp.dc._msdcs.lab.example
repadmin.exe /showrepl
w32tm.exe /query /status
```

Use the actual isolated forest DNS name. A one-DC recovered domain cannot yet prove multi-DC replication. Stale deleted peers can cause expected errors before cleanup; do not suppress them. Verify SYSVOL and NETLOGON shares and DNS registration, service status, logs, GPO files and AD metadata. Confirm recovery point: test user and original GPO available, later marker absent if after backup. Compare object GUID and SID from notes. Do not sync changes with old DC.

### Phase 4 — add clean DCs, verify replication and dependencies

Build clean patched second DC using official promotion procedure, join only recovered network, choose DNS appropriately, verify new role and replication, then validate SYSVOL/NETLOGON. For child domain, apply official domain-specific recovery sequence. Recreate/restore required CA, AD FS, DHCP, file server and apps with independent backups and dependency plans; avoid using old certificates/keys or trust secrets after suspected compromise until security review.

```powershell
repadmin.exe /replsummary
Get-ADReplicationPartnerMetadata -Target DC01 -Scope Server |
    Select Partner,LastReplicationSuccess,LastReplicationResult
Get-ADReplicationFailure -Target DC01 -Scope Server
Get-GPO -All | Select DisplayName,Id,GpoStatus
```

Create a new harmless lab attribute change, confirm both DCs show it, prove new SYSVOL policy processing on a dedicated client, fresh sign-in and approved file share access. Verify user vs machine secure channel; compare actual Kerberos/authentication and application logs. Restore monitoring, backups and baseline secret/key custody. Reconnect dependencies only after signed-off acceptance; in a disposable rehearsal never reconnect recovered duplicates to original network.

## 7. Recovery evidence and stop conditions

| Stage | Expected | Stop if |
|---|---|---|
| Backup selection | version, machine, correct volumes, known-good data | backup inaccessible, VSS writer errors, uncertain trust/copy |
| File restore | correct hash, ACL and owner, original untouched | wrong file or overwrite target |
| Bare metal | isolated restored server boots, test app works | disk mismatch, wrong destination or duplicate network identity |
| Forest first DC | AD service, DNS, SYSVOL/NETLOGON, selected recovery point | wrong domain, backup age, unsafe network or SYSVOL mismatch |
| Additional DC | healthy new replication, converged SYSVOL and DNS | persistent failures or old DC returns |
| Reconnect | clean authorized credentials, app assertion and backup/monitoring | unresolved compromise or missing dependencies |

Read Windows Backup/Operational (discover exact provider/channel on build), VSS/Application, System, Directory Service, DFS Replication, DNS Server and Security on affected role. Export authorized evidence with [archive procedure](../../logging/docs/log-lifecycle.md). Record UTC, role, backup ID, recovery target, command/operator, check, actual time, data loss and rollback boundary. Use backup inventory to report staleness (not blindly purge). A successful backup event does not establish a successful restore.

## 8. Automation and rollback

Use Get-WBPolicy/Get-WBBackupSet/Get-WBJob and wbadmin get versions with authorized target; never treat inaccessible as none. Schedule reporting via [Task Scheduler](../../scheduled-tasks/docs/task-scheduler-reference.md) with least privilege and protected output. Monitor VSS writer health, backup age, disk capacity, off-host copy and most recent restore rehearsal. Backup deletion and recovery require explicit human approval, distinct credentials and hold checks. Rollback during a rehearsal means abandon the isolated recovered copy and return to preserved source or approved pre-test state; in an actual disaster follow incident command and forest recovery decision points, not arbitrary restore loops.

References: [Windows Server Backup commands](https://learn.microsoft.com/windows-server/administration/windows-commands/windows-server-backup-command-reference), [wbadmin start backup](https://learn.microsoft.com/windows-server/administration/windows-commands/wbadmin-start-backup), [wbadmin start recovery](https://learn.microsoft.com/windows-server/administration/windows-commands/wbadmin-start-recovery), [forest recovery guide](https://learn.microsoft.com/windows-server/identity/ad-ds/manage/forest-recovery-guide/ad-forest-recovery-guide), [initial recovery](https://learn.microsoft.com/windows-server/identity/ad-ds/manage/forest-recovery-guide/ad-forest-recovery-perform-initial-recovery), [full-server backup](https://learn.microsoft.com/windows-server/identity/ad-ds/manage/forest-recovery-guide/ad-forest-recovery-backing-up-a-full-server), [system-state backup](https://learn.microsoft.com/windows-server/administration/windows-commands/wbadmin-start-systemstatebackup).
