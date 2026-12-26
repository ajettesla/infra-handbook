# VSS snapshots and DFS Replication: recover files and distribute data

**Chapter 08 · Further study 08.02 — Storage, file systems and SMB**

[Main lesson](storage-complete.md) · [Course map](../../overview/docs/overview-complete.md#reading-order) · [← Previous further study](iscsi-dedup.md)

**Implementation project** · Windows Server 2022/2025 · separate member servers and data volumes · live test pending

Read [storage fundamentals](storage-complete.md) and [backup recovery](../../recovery/docs/backup-bare-metal-forest.md). A shadow copy is a point-in-time view; replication copies changes between servers. Neither is by itself an independent offline backup.

## 1. Volume Shadow Copy Service (VSS)

**VSS coordinates consistent point-in-time reads.**

```mermaid
sequenceDiagram
    participant R as Backup requester
    participant V as VSS service
    participant W as Application writers
    participant P as Snapshot provider
    R->>V: Request snapshot set
    V->>W: Prepare and briefly freeze writes
    V->>P: Create shadow copy
    P-->>V: Snapshot created
    V->>W: Thaw writes
    V-->>R: Snapshot information
    R->>P: Read point-in-time data
    R->>R: Save to independent backup storage
```

* Requester: backup app or Diskshadow requesting a consistent snapshot.
* Writer: app/service component preparing a consistent state. Healthy writer states matter especially for databases and AD DS.
* Provider: software/hardware mechanism creating the shadow.
* Copy-on-write: changed blocks must preserve the older state for point-in-time view; finite shadow storage can fill and older copies may be removed.
* Crash-consistent: comparable to abrupt shutdown; application-consistent: application writer participates successfully.
* A persistent shadow lives on underlying storage and is vulnerable to volume loss or privileged deletion. It is not a substitute for protected backup.

### Observe before changing anything

```powershell
Get-Service VSS,swprv
vssadmin list writers
vssadmin list providers
vssadmin list shadows
vssadmin list shadowstorage
Get-WinEvent -FilterHashtable @{LogName='Application';ProviderName='VSS'} -MaxEvents 20 -ErrorAction SilentlyContinue
Get-WinEvent -FilterHashtable @{LogName='System';ProviderName='volsnap'} -MaxEvents 20 -ErrorAction SilentlyContinue
```

VSS being stopped between requests can be normal; demand-start is not a failure. Writers should generally be stable/no error outside operations. Inspect specific failed writer and application logs; do not restart every service or delete all shadows.

### Lab: snapshot a disposable file volume with Diskshadow

Use dedicated member server FILE01 with an unused F: NTFS lab data volume, and unused X: drive letter. Confirm no existing backups/snapshots or shadow storage constraints on F:. If using a shared system, choose the backup GUI lab instead. Diskshadow commands run in interactive admin console; record shadow ID immediately after creation.

```powershell
Get-Volume -DriveLetter F
Get-PSDrive X -ErrorAction SilentlyContinue
New-Item -ItemType Directory -Path F:\LabVss -ErrorAction Stop
Set-Content F:\LabVss\report.txt 'version one'
Get-FileHash F:\LabVss\report.txt
```

Start diskshadow.exe elevated. At the DISKSHADOW prompt:

```text
set context persistent
set verbose on
begin backup
add volume F: alias LabShadow
create
expose %LabShadow% X:
end backup
list shadows all
```

Read creation result and shadow ID, exit Diskshadow after successful END BACKUP. Do not proceed if writer/provider reports failure or X: already in use. In PowerShell:

```powershell
Set-Content F:\LabVss\report.txt 'version two'
Get-Content F:\LabVss\report.txt
Get-Content X:\LabVss\report.txt
Copy-Item X:\LabVss\report.txt F:\LabVss\report-restored.txt -ErrorAction Stop
Get-Content F:\LabVss\report-restored.txt
```

Expected live file version two, shadow version one, restored separate file version one. This proves volume snapshot and recovery of a plain file, not database recovery or durable backup. For application protection use a supported application-aware requester and validated restore. For Windows Previous Versions, GUI File Explorer > file/folder Properties > Previous Versions > Open or Copy to alternate location; snapshots must actually be configured/enabled for that volume and share. Schedule shadow copies through supported Shadow Copies UI for the dedicated volume; choose capacity and schedule deliberately; a schedule cannot guarantee a fixed count of retained snapshots.

Cleanup: enter Diskshadow again, list shadows and match exact shadow ID from the lab; UNEXPOSE X: then DELETE SHADOWS ID {recorded-lab-shadow-guid} using the actual GUID displayed, verify with list shadows all. Do not run delete shadows all, alter a production shadow storage limit, or remove snapshots you did not create. Save proof and remove only F:\LabVss if desired. 
   
## 2. DFS Namespaces versus DFS Replication

A DFS namespace gives clients a stable logical SMB path and referrals to folder targets; it does not copy files. DFS Replication (DFSR) copies changes between supported member servers using a configured replication group. Domain-based namespaces and DFSR use AD DS configuration; DFSR consumes AD configuration but is not the AD database replication engine. SYSVOL uses special DFSR management; never use the application-folder steps below for SYSVOL.

**Namespace referrals and replication are separate paths.**

```mermaid
flowchart TD
    C["Client"] --> N["Domain DFS namespace"]
    N -->|"Referral"| F1["FILE01 SMB share"]
    N -->|"Referral"| F2["FILE02 SMB share"]
    F1 --> D1["Local replicated folder and ACL"]
    F2 --> D2["Local replicated folder and ACL"]
    D1 <-->|"DFSR changes and staging"| D2
    A["AD DS replication-group configuration"] -.-> D1
    A -.-> D2
```

DFSR is multi-master replication: remote changes may arrive later, conflict resolution is not file locking, deleted files also propagate. It uses NTFS USN change journal, local DFSR database, staging area and remote differential compression where appropriate. In-use files may not replicate until eligible. Data should be seeded and verified, ACLs aligned and supported workload chosen. Not appropriate for arbitrary active databases, mail stores or a multi-writer consistency guarantee. Check supported filesystem and file behavior; this lab uses plain NTFS documents.

## 3. Prepare the two-member lab

FILE01 and FILE02 domain-joined, working DNS/time/Kerberos, dedicated D: data disk on each, common approved management and replication connectivity. Do not use domain controllers or SYSVOL. On each elevated PowerShell:

```powershell
Get-WindowsFeature FS-DFS-Replication,RSAT-DFS-Mgmt-Con
Install-WindowsFeature FS-DFS-Replication,RSAT-DFS-Mgmt-Con
Get-Service DFSR
New-Item -ItemType Directory -Path D:\LabDfsr -ErrorAction Stop
```

On FILE01 only:

```powershell
Set-Content D:\LabDfsr\initial.txt 'authoritative initial lab data'
Get-FileHash D:\LabDfsr\initial.txt
```

FILE02 initial folder must be empty. Ensure adequate staging space, working DNS and domain authentication. DFSR typically uses RPC endpoint mapper and negotiated RPC ports; use supported role firewall rules scoped to members, not broad manual opening. Confirm exact firewall policy, membership and health; Test-NetConnection -Port 135 is just a preliminary check.

## 4. Create topology and membership

GUI: Server Manager > Tools > DFS Management > Replication > New Replication Group > Multipurpose replication group. Name LabProjectsRG, select FILE01 and FILE02, full mesh (two nodes = one pair), choose lab schedule/full bandwidth, FILE01 as primary member for initial sync, folder D:\LabDfsr on FILE01, configure FILE02's local path D:\LabDfsr. Review and create. Primary means initial synchronization source, not a forever single writer.

PowerShell alternative (run once from a domain management host with DFSR tools and delegated rights, instead of wizard):

```powershell
Import-Module DFSR
$rg = 'LabProjectsRG'
$rf = 'Projects'
New-DfsReplicationGroup -GroupName $rg
New-DfsReplicatedFolder -GroupName $rg -FolderName $rf
Add-DfsrMember -GroupName $rg -ComputerName FILE01,FILE02
Add-DfsrConnection -GroupName $rg -SourceComputerName FILE01 -DestinationComputerName FILE02
Set-DfsrMembership -GroupName $rg -FolderName $rf -ComputerName FILE01 -ContentPath 'D:\LabDfsr' -PrimaryMember $true -Force
Set-DfsrMembership -GroupName $rg -FolderName $rf -ComputerName FILE02 -ContentPath 'D:\LabDfsr' -Force
Get-DfsrMember -GroupName $rg
Get-DfsrConnection -GroupName $rg
Get-DfsrMembership -GroupName $rg -FolderName $rf | Format-List *
```

A connection is bidirectional by default unless explicitly unidirectional; check returned connections. A replication group is AD configuration, so wait for AD replication and service polling. On each lab member, run Update-DfsrConfigurationFromAD if available in the installed DFSR module, or dfsrdiag PollAD with required tools. Do not repeatedly delete/recreate a group during propagation. Check DFS Replication event log for initial sync progress and errors.

```powershell
Get-WinEvent -LogName 'DFS Replication' -MaxEvents 25 |
    Select TimeCreated,Id,LevelDisplayName,Message
Get-DfsrState -ComputerName FILE01
Get-DfsrState -ComputerName FILE02
Get-DfsrBacklog -GroupName LabProjectsRG -FolderName Projects -SourceComputerName FILE01 -DestinationComputerName FILE02 -Verbose
```

When initial sync is completed, check initial.txt on FILE02 matches hash of FILE01. Backlog command output is not necessarily a complete list; verbose count and direction matter. No returned records does not establish health if configuration has not applied or command returned error.

## 5. Test changes, failover of referrals, conflicts

Create a unique file on FILE02 and observe it on FILE01. Record both directions' hashes and timestamps. Edit one file on FILE01 only, wait for replication and verify FILE02. Test a deletion only on a disposable marker and observe it propagates; this is why DFSR is not backup. Avoid intentionally editing the same file at both ends except on expendable test data with documented conflict behavior; inspect conflict/deleted records with supported tooling, not by manually editing DFSRPrivate. Do not share staging or private directories to clients.

To add a namespace separately, install FS-DFS-Namespace and management tools on an approved member. Create dedicated SMB shares on FILE01/FILE02 with appropriate share and NTFS permissions (review [storage fundamentals](storage-complete.md)). DFS Management > Namespaces > New Namespace, select host and name LabDept, choose domain-based namespace when supported. Add folder Projects with target paths \\FILE01\LabProjects and \\FILE02\LabProjects. Do this only after replication is healthy. Verify actual shares, ACLs and content. Client tests:

```powershell
Get-SmbConnection
Test-Path '\\lab.example\LabDept\Projects\initial.txt'
Get-FileHash '\\lab.example\LabDept\Projects\initial.txt'
dfsutil /pktinfo
```

Use dfsutil if the RSAT tool is installed. Referral ordering reflects sites/costs and client cache; client referral does not establish that second copy is current. For a controlled test, temporarily disable the one test folder target via DFS Management, wait for referral/cache behavior and access second target. Re-enable the test target. Do not disable SMB or DFSR service globally to simulate this.

## 6. Capacity, scheduling and troubleshooting

Set staging quota and schedule with DFS Management > Replication > group > Memberships/Connections; review expected largest files, available disk, replication interval and actual link throughput. Too-small staging may cause repeated cleanup and delay. Check both directions after maintenance and monitor event logs, queue, update time and actual client experience. Use GPO/firewall change review on RPC connectivity. Do not disable antivirus globally; use supported exclusions only when approved by security and role guidance.

| Symptom | Investigate |
|---|---|
| Group not visible | AD DS configuration, DNS, permissions and AD replication |
| Initial sync pending | Primary member correct, staging, partner reachability, event log |
| Backlog grows | Link schedule/bandwidth, disk capacity, files locked, errors |
| Deleted data appears gone everywhere | Expected replicated deletion; restore from independent backup |
| Client sees wrong copy | Namespace referral, site mapping, cache and actual share ACLs |
| Database pause after disk loss | Follow supported DFSR recovery procedure; no manual database deletion |

## 7. Rollback and recovery

Remove the lab namespace folder targets and namespace only after closing clients and verifying exact path. Preserve independent file copies. In DFS Management remove only LabProjectsRG after confirmation; this stops configuration but should not be assumed to delete all content, nor should disk files be removed automatically. Wait for config propagation, inspect event logs/member state, and remove only the test shares and dedicated test folders after backup. Leave originally installed roles and other groups intact. For a real loss, identify authoritative surviving files, restore through supported DFSR procedures and test before exposing to clients. Never apply SYSVOL recovery instructions to a general folder or vice versa.

**Acceptance:** VSS restores plain-file version from a snapshot; DFSR copies initial and reverse-direction files, confirms backlog and demonstrates replicated deletion; namespace targets resolve with correct ACLs if implemented. All require lab execution.

References: [Diskshadow](https://learn.microsoft.com/en-us/windows-server/administration/windows-commands/diskshadow) · [Install DFS Replication](https://learn.microsoft.com/en-us/windows-server/storage/dfs-replication/install-dfs-replication) · [DFSR cmdlets](https://learn.microsoft.com/en-us/powershell/module/dfsr/).
