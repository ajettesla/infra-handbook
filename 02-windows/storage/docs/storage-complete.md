# Windows Storage, File Systems and SMB: Complete Guide

> **Status:** draft · **Applies to:** Windows Server 2022 and Windows 11

This chapter provides a complete guide to Windows storage, from mapping Linux LVM concepts to Windows disks and pools to publishing read-only shares. Learn how to manage volumes, file systems and SMB shares, understand NTFS internals and troubleshoot common storage problems.

## Goal

Map Linux LVM concepts to Windows disks and pools, then publish a read-only share. Understand the building blocks and operational differences between Linux and Windows storage concepts.

## Prerequisites

- A disposable data disk for volume practice, and two more blank disks only for the mirror exercise.
- [Windows lab overview](../../overview/docs/overview-complete.md) and [Users, groups and permissions](../../accounts/docs/accounts-complete.md).

## 1. Map Linux LVM Concepts to Windows

### 1.1 Linux Concept vs. Windows Building Block

| Linux concept | Windows building block | Operational difference |
|---|---|---|
| **Physical device or LVM PV** | Disk visible to Windows, eligible physical disk for a pool | A VM sees a virtual controller. Some controllers hide pool eligibility or disk identity. |
| **Volume group** | Storage pool | Pool capacity includes redundancy overhead and space used by other virtual disks. |
| **Logical volume, sometimes with RAID below it** | Storage Spaces virtual disk | Layout chooses simple, mirror or parity. A VHDX file is a different kind of virtual disk, commonly used by Hyper-V. |
| **Partition and file system** | GPT partition and NTFS or ReFS volume | Expanding a backing device can leave the partition and file system unchanged. |
| **Mount point** | Drive letter, volume GUID path or empty NTFS directory | A volume can remain online without a drive letter. User drive mappings are a different feature. |
| **Snapshot** | Volume Shadow Copy Service (VSS) | Coordinates applications and storage providers. A copy on the same failed storage does not supply independent recovery. |

### 1.2 Inspect the Stack

```powershell
Get-Disk | Format-Table Number, FriendlyName, SerialNumber, PartitionStyle, Size, IsBoot, IsSystem
Get-PhysicalDisk | Select-Object FriendlyName, UniqueId, CanPool, HealthStatus, Size
Get-StoragePool -IsPrimordial $false
Get-VirtualDisk | Select-Object FriendlyName, ResiliencySettingName, Size, FootprintOnPool, HealthStatus
Get-Partition | Sort-Object DiskNumber, Offset
Get-Volume | Select-Object DriveLetter, FileSystemLabel, FileSystem, Size, SizeRemaining, HealthStatus
Get-Partition -DriveLetter C | Get-Disk
```

On a basic machine the pool and virtual disk commands may return nothing. `IsPrimordial $false` excludes the automatic grouping of eligible storage. Compare unique IDs, controller positions and sizes with KVM. Disk numbers can change. Never pipe every RAW or poolable disk into an initialization command.

## 2. Practice A — One Disposable Disk

### 2.1 Initialize and Format a Data Disk

1. Power down the member VM and attach a **new blank** 12 GiB data disk. Keep the existing OS disk intact. Restart, open `diskmgmt.msc` and compare inventory. Stop if the new disk is ambiguous, contains data or is marked Boot, System, Recovery or EFI.
2. Initialize only that disk using GPT [modern partition table]. MBR is the older format with stricter size and partition limits. On unallocated space choose New Simple Volume, allocate 6 GiB, select a free letter such as R and format NTFS with label LabData. Formatting destroys the previous file system.
3. Write a small sample, save its hash with `Get-FileHash R:\sample.txt`, then run `Get-PartitionSupportedSize -DriveLetter R`. In Disk Management choose Extend Volume and add 2 GiB from immediately adjacent free space. Verify the new size and unchanged sample hash.
4. If Extend is unavailable, inspect partition order. A recovery partition in the middle, a different disk or a file system restriction can prevent growth. Do not delete a recovery partition to satisfy this exercise. After changing guest disk size at the host, rescan disks before checking the partition.

A basic disk provides standard partitioning. Dynamic disks are a legacy volume-management option with limited remaining use. Avoid converting the OS disk when learning new pooling. A Windows "simple volume" in Disk Management and a Storage Spaces "simple layout" describe different layers.

## 3. Practice B — Pooled Storage

### 3.1 Create a Storage Pool and Virtual Disk

On a standalone member server add two **other**, equal-sized, eligible blank disks. Open Server Manager → File and Storage Services → Storage Pools → Tasks → New Storage Pool. Select the server and those two disks explicitly. Name the pool LabPool. In New Virtual Disk select LabPool → two-way mirror → fixed capacity comfortably below half the raw total. Create a GPT volume with a free letter and NTFS. Record the pool's allocated size, virtual disk size and volume free space independently.

#### Storage Layout Options

| Layout | Description | Usable Space |
|---|---|---|
| **Simple** | Stripes [spreads blocks across devices] without a redundant copy. Suitable only for replaceable test data. | Full disk capacity |
| **Two-way mirror** | Maintains two copies. Two 20 GiB disks provide less than or roughly 20 GiB usable before formatting and reservations. Availability depends on separate failure domains. | ~20 GiB from two 20 GiB disks |
| **Parity** | Stores reconstruction information and needs additional disks, commonly at least three for single parity. Small random writes can cost more. Use the wizard to confirm eligible layouts. | Reduced capacity for parity |
| **Fixed** | Reserves capacity now. **Thin** | allocates as data is written. A nearly empty thin volume can fail writes when the underlying pool fills. Monitor `AllocatedSize`, `FootprintOnPool` and `SizeRemaining` at their respective layers. | 

For growth, first confirm pool free space and layout requirements. Add eligible capacity if needed. Extend the virtual disk, refresh the OS view, then extend the partition and verify the file system. `Get-StorageJob` reports repair or optimization work. Storage Spaces Direct pools across supported cluster nodes and has separate edition and hardware requirements.

### 3.2 Storage Layout Details

- **Simple** stripes [spreads blocks across devices] without a redundant copy. Suitable only for replaceable test data.
- **Two-way mirror** maintains two copies. Two 20 GiB disks provide less than or roughly 20 GiB usable before formatting and reservations. Availability depends on separate failure domains.
- **Parity** stores reconstruction information and needs additional disks, commonly at least three for single parity. Small random writes can cost more. Use the wizard to confirm eligible layouts.
- **Fixed** reserves capacity now. **Thin** allocates as data is written. A nearly empty thin volume can fail writes when the underlying pool fills. Monitor `AllocatedSize`, `FootprintOnPool` and `SizeRemaining` at their respective layers.

## 4. File System Internals

### 4.1 NTFS

NTFS tracks each file through an MFT [master file table] record. File names are directory entries. Hard links can refer to the same underlying file. Deleting one link can leave others. A symbolic link refers to a target path. A junction redirects a directory. Recursive collection can cross such boundaries. The USN change journal records changes and can wrap. It cannot reliably tell you who read a file. NTFS alternate data streams store named data such as `Zone.Identifier` attached to some downloads. Inspect a test file with `Get-Item -LiteralPath R:\sample.txt -Stream *`. Copying to another file system may drop streams.

NTFS supports boot, ACLs, compression and EFS [per-file encryption tied to certificates]. ReFS emphasizes integrity, scale and supported data workloads such as virtualization. Feature support differs by version. Check application requirements before choosing it. FAT32 offers broad compatibility but a file must be smaller than 4 GiB. exFAT supports large removable files and lacks the NTFS permission model. BitLocker protects a volume at rest. Once unlocked, normal file permissions still matter.

### 4.2 ReFS

ReFS [Resilient File System] emphasizes integrity, scale and supported data workloads such as virtualization. Feature support differs by version. Check application requirements before choosing it.

## 5. Publish Reports After the Domain Lab

### 5.1 Create a Read-Only Share

On FS01 use an ordinary member server with the AD groups from [Active Directory](../../active-directory/docs/active-directory-complete.md). Create a **new** `C:\LabShares\Reports`. Open Properties → Security → Advanced. Review inherited access. For the lab folder only, preserve SYSTEM and Administrators Full Control, give `LAB\DL_FS01_Reports_Read` Read & execute on the folder and contents, remove unintended broad grants after checking the effective result. Place a harmless `sample.txt` there.

```powershell
New-SmbShare -Name Reports -Path C:\LabShares\Reports -ReadAccess 'LAB\DL_FS01_Reports_Read' -FullAccess 'BUILTIN\Administrators'
Get-SmbShareAccess -Name Reports
(Get-Acl C:\LabShares\Reports).Access
Get-SmbSession | Select-Object ClientComputerName, ClientUserName, NumOpens
Get-SmbOpenFile
```

### 5.2 SMB Access Checks

On CL01 sign out and back in as Priya. Read `\\FS01.lab.example\Reports\sample.txt` and try creating a second file. Expect read success and write denial. A local path bypasses share permissions. Over SMB [network file sharing], both share and file checks must allow the operation. A denial at the share can prevent a file system audit from ever firing. Check `Get-SmbConnection` on CL01 for an older connection under other credentials. A hidden share ending in `$` hides browsing, without granting protection.

### 5.3 SMB Auditing

On FS01 inspect Security 4624 type 3, 5140, 5145 and 4663 according to [Audit Labs](../../logging/docs/logging.md#75-audit-settings-by-role). Record user, share, relative name and underlying local path. SMB signing protects message integrity. Encryption also hides content in transit. Neither substitutes for a DACL. Remove the lab share through Shared Folders → Shares → Stop Sharing after closing test handles. Removing a share leaves the underlying data.

## 6. Restore One File Before Relying on Backups

A VSS requester starts a backup, writers coordinate application state, and a provider creates the point-in-time view. Check `vssadmin.exe list writers` after a failed backup and inspect Application VSS and System storage events. A successful snapshot alone says little about off-host recovery. Save a sample and hash, back it up to independent storage, restore to a different directory, compare content, owner and ACL. Test from the intended user. Record restore time and the newest recoverable change.

## Verify

Compare volume size and the test file hash after growth. Verify read success and write denial on the remote share.

## Troubleshooting

| Symptom | Likely cause | Fix |
|---|---|---|
| **Extend Volume unavailable** | No adjacent free space | Inspect partition order and rescan without touching recovery partitions. |
| **Share permissions look correct but reads fail** | NTFS or cached credentials restrict access | Check both DACLs and Get-SmbConnection. |

## Read-only Inventory

Run `./02-windows/storage/scripts/Get-StorageInventory.ps1` from a Windows checkout. Match DiskNumber to Disk Management, then check partition number, file system and free bytes. An offline disk, an empty disk and a partition without an accessible volume produce different results. VolumeQueryFailed needs investigation before drawing a conclusion about storage. This report makes no disk changes.

## References

- Continue with [Registry, services and scheduled tasks](../../registry/docs/registry-complete.md).
- [Deploy Storage Spaces on a stand-alone server](https://learn.microsoft.com/en-us/windows-server/storage/storage-spaces/deploy-standalone-storage-spaces) · Microsoft
- [Basic and Dynamic Disks - Win32 apps](https://learn.microsoft.com/en-us/windows/win32/fileio/basic-and-dynamic-disks) · Microsoft
- [Resilient File System (ReFS) overview](https://learn.microsoft.com/en-us/windows-server/storage/refs/refs-overview) · Microsoft
- [New-SmbShare (SmbShare)](https://learn.microsoft.com/en-us/powershell/module/smbshare/new-smbshare?view=windowsserver2022-ps) · Microsoft
- [Volume Shadow Copy Service (VSS)](https://learn.microsoft.com/en-us/windows-server/storage/file-server/volume-shadow-copy-service) · Microsoft
- [AD Forest Recovery - Backing up the System State data](https://learn.microsoft.com/en-us/windows-server/identity/ad-ds/manage/forest-recovery-guide/ad-forest-recovery-backing-up-system-state) · Microsoft
- [Extend a basic or dynamic volume in Windows and Windows Server](https://learn.microsoft.com/en-us/windows-server/storage/disk-management/extend-a-basic-volume) · Microsoft
- [Negotiate, Session Setup, and Tree Connect failures - Windows Server](https://learn.microsoft.com/en-us/troubleshoot/windows-server/networking/negotiate-session-setup-tree-connect-fails) · Microsoft
- [Overview of Server Message Block signing in Windows](https://learn.microsoft.com/en-us/windows-server/storage/file-server/smb-signing-overview) · Microsoft
- [BitLocker FAQ](https://learn.microsoft.com/en-us/windows/security/operating-system-security/data-protection/bitlocker/faq?adhoc_referrer=5643158014) · Microsoft
- [wbadmin get versions](https://learn.microsoft.com/en-us/windows-server/administration/windows-commands/wbadmin-get-versions) · Microsoft

---

*This chapter consolidates Linux LVM concepts mapping, disk pooling, file systems, SMB sharing and forensic considerations into one complete guide for Windows storage administration.*

---

## 7. Storage management from device to workload

**Physical disks, volumes and the shared file service.**

```mermaid
flowchart TD
    D["Physical or virtual disk"] --> P["Partition or storage pool"]
    P --> V["Volume"]
    V --> F["NTFS or ReFS"]
    F --> A["Application local file access"]
    F --> S["SMB share"]
    S --> T["Client on TCP 445"]
    X["NTFS ACL"] --> A
    X --> S
    Y["Share ACL"] --> S
```

### 7.1 The block, volume and file layers

A disk controller exposes blocks; a partition table divides address ranges (GPT is the normal modern choice; MBR has legacy limitations); a partition or virtual disk backs a volume; NTFS or ReFS manages files on that volume. A drive letter or mount point is only a namespace [a way to name an object]. Storage Spaces pools physical capacity and creates virtual disks; a thin virtual disk can advertise more capacity than currently available, so monitor pool free space, not just drive letters. Hardware RAID and SAN LUNs expose logical disks before Windows sees them. Do not initialize a disk merely because its state is Unknown.

| Inspect | GUI | PowerShell |
|---|---|---|
| Physical storage and health | diskmgmt.msc, Server Manager File and Storage Services | Get-Disk, Get-PhysicalDisk, Get-StorageReliabilityCounter |
| Partition and volume mapping | Disk Management | Get-Partition, Get-Volume |
| Virtual/pool layers | Storage Pools | Get-StoragePool, Get-VirtualDisk |
| File and folder ownership | Explorer Security Advanced | Get-Acl, icacls.exe |
| Share sessions and open files | compmgmt.msc > Shared Folders | Get-SmbSession, Get-SmbOpenFile |
| Quotas and file screens | fsrm.msc, if installed | Get-FsrmQuota, Get-FsrmFileScreen |
| Snapshot providers | System Properties / role backup tool | vssadmin.exe list writers, list shadows |

Read-only first in an elevated member server console:

```powershell
Get-Disk | Select Number,FriendlyName,PartitionStyle,OperationalStatus,Size
Get-Partition | Select DiskNumber,PartitionNumber,DriveLetter,Size,Type
Get-Volume | Select DriveLetter,FileSystem,HealthStatus,Size,SizeRemaining
Get-StoragePool | Select FriendlyName,HealthStatus,Size,AllocatedSize
Get-SmbShare | Select Name,Path,ScopeName
Get-SmbConnection | Select ServerName,ShareName,Dialect,UserName
vssadmin.exe list writers
```

Compare disk number to partition number to drive letter. Do not interpret absence of Storage Spaces or SMB connections as failure. On a server, Get-SmbSession shows inbound sessions; Get-SmbConnection shows outbound client connections. NTFS journaling enables filesystem consistency after failures; it is not the same as a security audit or backup. The USN change journal tracks file changes and can wrap. File contents, metadata, access times, audit events and snapshots answer different questions.

### 7.2 File services: SMB, DFS and FSRM

SMB negotiates a dialect and authentication, creates a session, connects to a share, then opens a file. Share and NTFS permissions both apply; SMB encryption and signing protect the channel but do not grant rights. DFS Namespaces provides stable logical paths with referrals to targets; DFS Replication replicates eligible data between participants, not open file locks or a backup history.

```powershell
Get-WindowsFeature FS-FileServer,FS-DFS-Namespace,FS-DFS-Replication,FS-Resource-Manager
Get-SmbServerConfiguration | Select EnableSMB1Protocol,EnableSMB2Protocol,RequireSecuritySignature,EncryptData
Get-SmbShareAccess -Name Reports
Get-Acl 'C:\Reports' | Format-List Owner,Access
# On an existing server with DFS management tools:
Get-Command -Module DFSN,DFSR,FileServerResourceManager -ErrorAction SilentlyContinue
```

On a disposable existing report share, compare one ordinary user's successful read and rejected write with share and folder ACL, then confirm the same user/session on FS01. Never change signing, SMB1, encryption or ACL settings to make connectivity work. FSRM quotas can apply to folders and file screens can block file patterns; they are not NTFS per-user quotas or malware detection. Use File Server Resource Manager > Quota Management to create a soft quota on a new temporary directory, copy a small file, compare quota usage, remove only that lab quota. Check available cmdlets and help before changing anything.

### 7.3 Disk capacity, health and maintenance

Distinguish free volume capacity, allocated pool backing, disk latency, queue depth, throughput, hardware health and filesystem corruption. Use Resource Monitor and Performance Monitor (see [tools](../../tools/docs/system-and-performance.md)); investigate sustained delay with workload baseline, not a universal threshold. Read recent System storage events before choosing a supported read-only filesystem check. Do not run repair, format, defrag or volume shrink against a live workload without backup and a maintenance plan. VSS snapshots provide a point in time for supported backup writers; verify restoration from separately retained backup rather than assuming a snapshot protects against device loss.

References: [Storage Spaces](https://learn.microsoft.com/windows-server/storage/storage-spaces/overview), [SMB](https://learn.microsoft.com/windows-server/storage/file-server/file-server-smb-overview), [FSRM](https://learn.microsoft.com/windows-server/storage/fsrm/fsrm-overview), [DFS Namespaces](https://learn.microsoft.com/windows-server/storage/dfs-namespaces/dfs-overview).

## Advanced implementation projects

- [iSCSI and data deduplication](iscsi-dedup.md): target, initiator, block device, MPIO design and dedup jobs.
- [VSS and DFS Replication](vss-dfsr.md): snapshot and alternate file restore, replicated folder and namespace referral, convergence and negative evidence.
- [Failover clustering](../../server-roles/docs/failover-clustering.md): supported shared storage ownership and quorum.
