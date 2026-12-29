# Windows disks, partitions, volumes and Storage Spaces — from first principles

**Chapter 08 · Further study 08.03 — Local storage administration**

[Main storage lesson](storage-complete.md) · [Course map](../../overview/docs/overview-complete.md#reading-order) · [08.04 NTFS internals →](ntfs-and-file-tools.md)

**Scope:** Windows Server 2022/2025 and Windows 11; separate disposable VM data disks. Live Windows validation pending. Read [internals](../../internals/docs/internals-complete.md) for handles and drivers and [PowerShell](../../powershell/docs/powershell-complete.md#81-disks-partitions-volumes-and-space) for object pipelines.

## 1. Start with a byte, not a drive letter

### 1.1 Media, sectors, addresses and controllers

A storage device exposes numbered **logical block addresses (LBAs)**. The operating system reads or writes blocks; it doesn't instruct the physical platter or flash cell directly. A hard drive has mechanical seek and rotation delays. An SSD or NVMe drive uses flash translation, wear leveling and internal garbage collection. A controller may present a logical unit (LUN) assembled from multiple physical devices. A virtual machine can see a virtual SCSI/NVMe/controller disk backed by a host file or pool.

| Term | Meaning | Example or inspection |
|---|---|---|
| Logical sector | Addressable device block, often 512 or 4096 bytes | Get-Disk LogicalSectorSize |
| Physical sector | Physical device write granularity reported to Windows | PhysicalSectorSize; 512e exposes 512-byte logical sectors on 4K physical media |
| Cluster / allocation unit | File-system grouping of sectors; not a disk address itself | Get-Volume AllocationUnitSize |
| Partition offset | Starting byte offset within OS-visible disk | Get-Partition Offset |
| LBA | Logical sector number | offset divided by reported logical sector size if aligned |
| Capacity | Number of addressable bytes; decimal GB differs from binary GiB | Size / 1GB in PowerShell uses GiB |
| Queue | Outstanding device I/O, not a process list | PerfMon disk queue counters |

If a 4 KiB NTFS cluster spans eight 512-byte logical sectors, a partition starting at 1 MiB starts at LBA 2048. The cluster-to-sector calculation is relative to that volume. Virtual storage, thin provisioning, compression, RAID and SSD translation mean this is **not a prediction of a physical flash location**. Windows normally starts new GPT data partitions on aligned boundaries; don't override alignment without a device requirement.

### 1.2 How a read/write travels through Windows

```mermaid
flowchart TD
    A["Application: CreateFile, ReadFile, WriteFile"] --> B["I/O manager, file handle and access check"]
    B --> C["File-system minifilters, cache manager, NTFS or ReFS"]
    C --> D["Volume and partition mapping or Storage Spaces"]
    D --> E["Disk class driver and storage request"]
    E --> F["Storage port driver and adapter miniport, when applicable"]
    F --> G["Controller, virtual disk, SAN or physical medium"]
    G --> H["Device completion status"]
    H --> B
    C --> I["Cached data and delayed writes"]
```

This is a simplified local I/O path, not a universal driver list. An IRP [I/O request packet] is a Windows kernel request used across driver layers. Storage class drivers turn applicable requests into storage request blocks, and port/miniport drivers coordinate the adapter. Filter drivers can inspect requests for encryption, antivirus, snapshots or deduplication. A successful write can represent completion into cache rather than durable media; application flushes, controller cache behavior and power-loss protection matter. Remote SMB enters the network redirector instead of a local disk path on the client. See Microsoft's [storage driver architecture](https://learn.microsoft.com/en-us/windows-hardware/drivers/storage/storage-driver-architecture).

### 1.3 Disk, partition, volume, mount point, file system

```mermaid
flowchart LR
    A["12 GiB disk: address space"] --> B["GPT headers and partition entries"]
    B --> C["Partition 1: byte range"]
    C --> D["Volume: block address space"]
    D --> E["NTFS metadata and files"]
    E --> F["R: access path"]
    E --> G["Optional NTFS directory mount point"]
```

A disk is an address space seen by the OS; a partition describes boundaries; a volume is the addressable storage presented for a file system. A basic data volume typically corresponds to one partition. Some volume managers present volumes across several devices. Formatting builds file-system structures; mounting makes the volume discoverable through a namespace. Removing a drive letter isn't formatting. You can see a partition with no letter, a RAW volume with no recognized file system, or a disk that has no partition table at all.

| Linux command/concept | Windows starting point | Important difference |
|---|---|---|
| lsblk / blkid | Get-Disk, Get-Partition, Get-Volume | Need to join objects across layers |
| fdisk / parted | diskpart.exe, Disk Management, Storage module | DiskPart has a mutable selected-object context |
| mkfs | Format-Volume | Destroys existing file system; no automatic permission equivalence |
| mount / findmnt | Add-PartitionAccessPath, mountvol | Windows uses letters, GUID paths, folder mount points |
| df | Get-Volume, fsutil volume diskfree | Logical file-system free space |
| du | Get-ChildItem and Measure-Object | File Length is not allocated size; handles/streams/dedup affect result |
| pvs/vgs/lvs | Get-PhysicalDisk / Get-StoragePool / Get-VirtualDisk | Storage Spaces resiliency and allocation are configurable |
| iostat | Get-Counter, Resource Monitor, PerfMon | Counter instance and time interval matter |
| smartctl | Get-StorageReliabilityCounter, vendor tool | VM/RAID/SAN metadata may be absent |

## 2. Disk discovery and management state

### 2.1 Read and identify a single disk safely

Run in elevated **Windows PowerShell 5.1** or compatible installed Storage module. Take an inventory before adding any data disk, then compare. Numbers can change across reboots or hot-plug. Unique ID and serial may be blank or duplicated behind some controllers, so corroborate with the VM configuration, bus, size and before/after change.

```powershell
Get-Module -ListAvailable Storage
Get-Command -Module Storage | Sort-Object Name
Get-Help Get-Disk -Full
Get-Disk | Select-Object Number,FriendlyName,SerialNumber,UniqueId,Location,BusType,
    PartitionStyle,LogicalSectorSize,PhysicalSectorSize,Size,
    IsBoot,IsSystem,IsOffline,IsReadOnly,OperationalStatus,HealthStatus
Get-PhysicalDisk | Select-Object FriendlyName,UniqueId,SerialNumber,MediaType,
    BusType,CanPool,CannotPoolReason,Size,HealthStatus,OperationalStatus
Get-CimInstance Win32_DiskDrive | Select-Object Index,Model,SerialNumber,PNPDeviceID,Size
Get-Partition | Sort-Object DiskNumber,Offset |
    Select-Object DiskNumber,PartitionNumber,Offset,Size,Type,DriveLetter
Get-Volume | Select-Object DriveLetter,FileSystemLabel,FileSystem,AllocationUnitSize,
    Size,SizeRemaining,UniqueId,HealthStatus
```

Get-Disk presents OS-visible basic disks, Get-PhysicalDisk represents devices exposed by registered storage providers (may not correspond one-to-one), Win32_DiskDrive is a legacy CIM hardware view. Legacy dynamic volumes have limited Storage cmdlet support. Use provider-specific tools for RAID and SAN. **They are three views, not three separate physical copies.**

| Field | Interpret |
|---|---|
| Number / PartitionNumber | Current OS index, not persistent physical identity |
| UniqueId | Provider-reported disk identifier; separate from a GPT disk GUID or volume GUID |
| PartitionStyle RAW | Windows doesn't recognize a partition table; does not prove empty |
| IsReadOnly / IsOffline | Disk write protection or unavailable state; investigate why before changing |
| IsSystem / IsBoot | Windows terms usually refer to boot files and current OS, respectively; avoid either |
| CanPool | Provider currently permits use in pool; **not** proof of disposability |
| HealthStatus / OperationalStatus | Provider summary, not a complete hardware health test |
| Volume HealthStatus / SizeRemaining | File-system view, not media allocation or backup assurance |

### 2.2 Inspect a partition and its volume

```powershell
$p = Get-Partition -DriveLetter C -ErrorAction Stop
$p | Format-List DiskNumber,PartitionNumber,Type,GptType,Offset,Size,AccessPaths
$p | Get-Disk | Format-List Number,FriendlyName,UniqueId,PartitionStyle
$p | Get-Volume | Format-List DriveLetter,Path,UniqueId,FileSystem,AllocationUnitSize
mountvol.exe
fsutil.exe fsinfo drives
fsutil.exe fsinfo volumeinfo C:
```

The positional disk, partition and named volume objects answer different questions. A volume may have several access paths. Get-Partition can succeed when Get-Volume can't identify a supported file system. The [inventory script](../scripts/Get-StorageInventory.ps1) provides the existing read-only report.

### 2.3 GPT versus MBR, UEFI and reserved partitions

| | GPT | MBR |
|---|---|---|
| Layout | Protective MBR, primary GPT header and entries, backup header/entries near disk end | Partition table in initial sector, up to four primary entries, extended/logical option |
| IDs | Disk GUID and partition GUID/type GUID | 32-bit disk signature, partition type byte |
| Size | Designed for large disks | Around 2 TiB with 512-byte logical sectors |
| Boot integration | Typical UEFI Windows boot | Typical legacy BIOS Windows boot |

GPT metadata includes CRC integrity checks; backup GPT structures protect table metadata, not file contents. EFI System Partition stores boot files on supported UEFI setups, MSR is reserved for Windows partition management, Basic Data contains files, Windows Recovery partition is separate. Don't assign letters or alter reserved partitions simply to inspect them. Read [deployment](../../basics/docs/windows-deployment.md) for boot and recovery design. Basic disks are preferred for new local deployments; legacy dynamic disks differ from Storage Spaces. A RAW physical disk after a crash might be a lost partition table: stop and protect evidence instead of initializing.

## 3. DiskPart — terminal administration, not shell commands

### 3.1 Focus and discovery

DiskPart is a native interactive interpreter. Enter it from cmd.exe or PowerShell, then type DiskPart commands without a PowerShell prompt. Focus is shared across commands, and selecting a volume can move disk/partition focus. The list → select → detail pattern is essential.

```text
diskpart
list disk
select disk 2
detail disk
attributes disk
uniqueid disk
list partition
list volume
help
help create partition primary
exit
```

Number 2 is illustrative: substitute a verified disk. The commands above are read-only after selection. In scripts, DiskPart reads a plain text command file via diskpart /s; scripts should avoid noerr, which continues after errors. A safe inventory example in PowerShell that performs no mutations:

```powershell
$script = Join-Path $env:TEMP ('diskpart-inventory-' + [guid]::NewGuid() + '.txt')
try {
    @('list disk','list volume','exit') | Set-Content -LiteralPath $script -Encoding ASCII
    & diskpart.exe /s $script
    if ($LASTEXITCODE -ne 0) { throw "diskpart reported exit $LASTEXITCODE" }
} finally {
    Remove-Item -LiteralPath $script -ErrorAction SilentlyContinue
}
```

Do not parse localized DiskPart display text as a stable machine interface; PowerShell CIM objects are better for automation. Review exact DiskPart output, including the selected focus, before mutation.

### 3.2 Principal native commands and equivalents

These are syntax examples, not a script to run. Use only in a lab approved for the action.

| DiskPart command | Primary options and interpretation | PowerShell equivalent / caution |
|---|---|---|
| list disk, list partition, list volume, list vdisk | Display disks, focused partitions, volumes, virtual hard disks | Get-Disk, Get-Partition, Get-Volume |
| select disk N / select partition N / select volume N | Move focus | Get-Disk -Number; Get-Partition -DiskNumber -PartitionNumber |
| detail disk / detail partition / detail volume | Verify selected object's identity and relationships | Format-List * |
| rescan | Find newly attached devices | Update-HostStorageCache; may need hypervisor first |
| online disk / offline disk | Change reachability to OS | Set-Disk -IsOffline; not for mounted production data |
| attributes disk [set or clear] readonly | Query/change software protection flag | Set-Disk -IsReadOnly; never blindly clear SAN protection |
| uniqueid disk | Display GPT ID or MBR signature | Inspect Get-Disk properties; do not change identity casually |
| convert gpt / convert mbr | Change empty disk partition scheme | Initialize-Disk -PartitionStyle on verified RAW disk; neither is a data-preserving conversion |
| create partition primary size=6144 | New basic data partition; MB size, optional offset/alignment | New-Partition -Size 6GB; omit size only if intentionally using full remainder |
| format fs=ntfs label=LabData quick | Build file system; default allocation unless unit specified | Format-Volume; quick still destroys previous file-system metadata |
| assign letter=R / remove letter=R | Add/remove one mount path | Set-Partition, Add/Remove-PartitionAccessPath |
| extend size=2048 | Add capacity in MB, requires supported available extent | Resize-Partition uses target total size, not increment |
| shrink querymax / shrink desired=1024 minimum=1024 | Query shrink limit or shrink by MB | Get-PartitionSupportedSize, Resize-Partition; free bytes do not equal shrinkable tail |
| delete partition / delete volume | Removes selected object, data-loss operation | Remove-Partition; back up and verify object; not cleanup for production |
| clean / clean all | Removes partition metadata; all overwrites every sector | Clear-Disk destroys layout; neither is routine troubleshooting or SSD secure erase |
| san | Display SAN policy | Review Get-StorageSetting and vendor/failover documentation; don't globally online all disks |
| create vdisk / select vdisk / attach vdisk / detach vdisk | Native virtual disk file lifecycle | Hyper-V New-VHD / Mount-VHD if available; do not attach unknown untrusted images read-write |
| automount | Inspect/change default mounting policy | Get-StorageSetting; changes apply beyond lab |

The exact supported verbs vary with target type and build. Use help within DiskPart, and [Microsoft DiskPart command index](https://learn.microsoft.com/en-us/windows-server/administration/windows-commands/diskpart).

## 4. Storage PowerShell — supported command structure

### 4.1 Read, filter, select and verify

```powershell
Get-Command Get-Disk,Initialize-Disk,New-Partition,Format-Volume,Resize-Partition -Syntax
Get-Disk | Where-Object PartitionStyle -eq RAW |
    Select-Object Number,UniqueId,SerialNumber,Size,IsBoot,IsSystem
Get-PartitionSupportedSize -DriveLetter C
Get-Volume | Where-Object DriveLetter | Select-Object DriveLetter,
    @{Name='SizeGiB';Expression={[math]::Round($_.Size/1GB,2)}},
    @{Name='FreeGiB';Expression={[math]::Round($_.SizeRemaining/1GB,2)}}
```

Filtering is discovery only, never pipe the RAW list into Initialize-Disk. Where-Object selects records; Select-Object chooses fields or calculated properties; Format-Table is a presentation step, not an object to feed to another cmdlet. Get-Help <cmdlet> -Parameter * and Get-Command <cmdlet> -Syntax show the parameter sets of your installed version. Common remote parameter -CimSession targets another host; confirm name and ownership before any write.

### 4.2 Cmdlet options

| Cmdlet | Main parameters | What changes |
|---|---|---|
| Get-Disk | -Number, -UniqueId, -FriendlyName, -SerialNumber | None |
| Set-Disk | -Number or input object, -IsOffline, -IsReadOnly | State only; flags may be policy or hardware controlled |
| Initialize-Disk | -Number/-UniqueId, -PartitionStyle GPT or MBR, -PassThru | Writes partition table |
| New-Partition | -DiskNumber, -Size OR -UseMaximumSize, -AssignDriveLetter or -DriveLetter, optional -GptType | New partition; no formatted file system yet |
| Format-Volume | -DriveLetter or partition input object, -FileSystem, -NewFileSystemLabel, -AllocationUnitSize, -Full | File system creation; -Full takes longer, -Force is not a safety guard |
| Set-Volume | -DriveLetter, -NewFileSystemLabel | Volume label |
| Get-PartitionSupportedSize | -DriveLetter or disk/partition numbers | SizeMin, SizeMax at current state |
| Resize-Partition | -DriveLetter or disk/partition numbers, -Size | Total new byte size; file system geometry if supported |
| Add-PartitionAccessPath | -DiskNumber, -PartitionNumber, -AccessPath | New access path, existing empty NTFS folder for folder mount |
| Remove-PartitionAccessPath | Same identity and specific -AccessPath | Removes path, not content |
| Remove-Partition | Verified disk and partition numbers | Destructive; confirm explicitly |
| Update-HostStorageCache | No target selection in normal local use | Refresh storage provider view, not a format |

Cmdlet parameter options and availability should be verified locally. Native disk size units versus PowerShell byte counts are not interchangeable.

### 4.3 Lab A — create a volume, then grow it without losing a file

Use a new 12 GiB virtual disk on a disposable non-clustered VM; confirm in the hypervisor it is not an existing disk, capture before/after Get-Disk, and leave every pre-existing disk untouched. If R is occupied or identity is ambiguous, stop. Run all below in one elevated session. This intentionally writes a partition table and file system **only to the verified new device**. No domain required.

```powershell
$n = [int](Read-Host 'Enter disk number verified against new blank 12 GiB VM disk')
$d = Get-Disk -Number $n -ErrorAction Stop
$d | Format-List Number,UniqueId,SerialNumber,Location,Size,IsBoot,IsSystem,PartitionStyle
$id = $d.UniqueId
if ([string]::IsNullOrWhiteSpace($id) -or $d.IsBoot -or $d.IsSystem -or
    $d.PartitionStyle -ne 'RAW' -or $d.Size -lt 11GB -or $d.Size -gt 13GB -or
    $d.IsOffline -or $d.IsReadOnly) {
    throw 'Identity or state mismatch. Inspect rather than overriding policy.'
}
if (Get-PSDrive -Name R -ErrorAction SilentlyContinue) { throw 'R: is in use' }
if (Get-Volume -DriveLetter R -ErrorAction SilentlyContinue) { throw 'R: volume exists' }
if ((Read-Host 'Retype the exact UniqueId after hypervisor verification') -cne $id) {
    throw 'Cancelled'
}
$d = Get-Disk -Number $n -ErrorAction Stop
if ($d.UniqueId -ne $id -or $d.PartitionStyle -ne 'RAW' -or $d.IsBoot -or $d.IsSystem) {
    throw 'Disk changed'
}
Initialize-Disk -Number $n -PartitionStyle GPT -ErrorAction Stop
$p = New-Partition -DiskNumber $n -Size 6GB -DriveLetter R -ErrorAction Stop
$p | Format-Volume -FileSystem NTFS -NewFileSystemLabel LabData -Confirm -ErrorAction Stop
Get-Partition -DriveLetter R | Format-List DiskNumber,PartitionNumber,Size,Offset
Get-Volume -DriveLetter R | Format-List FileSystemLabel,FileSystem,Size,SizeRemaining

$marker = 'R:\proof.txt'
Set-Content -LiteralPath $marker -Value 'Storage chapter test' -ErrorAction Stop
$before = (Get-FileHash -LiteralPath $marker).Hash
$limit = Get-PartitionSupportedSize -DriveLetter R -ErrorAction Stop
$limit
$p = Get-Partition -DriveLetter R -ErrorAction Stop
if ($p.DiskNumber -ne $n -or (Get-Disk -Number $n).UniqueId -ne $id -or
    $limit.SizeMax -lt 8GB -or $limit.SizeMin -gt 8GB) {
    throw 'Growth target not supported or identity changed'
}
Resize-Partition -DriveLetter R -Size 8GB -Confirm -ErrorAction Stop
if ((Get-FileHash -LiteralPath $marker).Hash -ne $before) { throw 'Data check failed' }
Get-Partition -DriveLetter R
Get-Volume -DriveLetter R
```

**Expected:** GPT disk, one new 6 GiB data partition (reserved partition numbers may differ), NTFS volume, then 8 GiB partition with unchanged sample hash. Actual NTFS free capacity is lower than partition capacity. If the volume is absent or shrink/grow unsupported, inspect partition order, supported size, boot/system state and free extents. Don't delete the EFI/recovery partition. A hash proves this sample's contents survived, not all filesystem metadata or workload integrity.

**Rollback:** Keep R: for later labs or power off the VM and detach only the newly attached data disk after copying the marker/evidence elsewhere. Recreate the disposable VM if an earlier step failed. No need to clear any disk to finish. Do not use an unconditional Remove-Partition/clean command for cleanup.

## 5. Paths, mount manager and online/offline

### 5.1 Drive letters are not identities

The Mount Manager maintains associations between particular volumes and persistent mount names. A volume GUID path such as \\?\Volume{GUID}\ is independent of an assigned drive letter. Get-Partition AccessPaths and mountvol report associations. A volume's label is just a user-visible name. See [mountvol](https://learn.microsoft.com/en-us/windows-server/administration/windows-commands/mountvol). A per-user mapped network drive is an SMB client mapping, not a disk partition.

### 5.2 Add a second mount path in the lab

Run only with the LabData volume R: from Lab A and an NTFS host system volume; this creates a unique empty directory on the local system, no changes to other mounts. Record the exact partition, then check its AccessPaths after addition.

```powershell
$p = Get-Partition -DriveLetter R -ErrorAction Stop
if ((Get-Volume -DriveLetter R).FileSystemLabel -ne 'LabData') { throw 'Wrong volume' }
$mount = Join-Path $env:SystemDrive ('LabMount-' + [guid]::NewGuid())
New-Item -ItemType Directory -Path $mount -ErrorAction Stop | Out-Null
Add-PartitionAccessPath -DiskNumber $p.DiskNumber -PartitionNumber $p.PartitionNumber -AccessPath $mount -ErrorAction Stop
Get-Partition -DriveLetter R | Select-Object -ExpandProperty AccessPaths
Get-FileHash -LiteralPath (Join-Path $mount 'proof.txt')
Get-FileHash -LiteralPath 'R:\proof.txt'
# Unmount only the alias, then verify before removing the empty directory.
Remove-PartitionAccessPath -DiskNumber $p.DiskNumber -PartitionNumber $p.PartitionNumber -AccessPath $mount -ErrorAction Stop
if ((Get-Partition -DriveLetter R).AccessPaths | Where-Object { $_.TrimEnd('\') -eq $mount.TrimEnd('\') }) {
    throw 'Mount still present; do not delete anything'
}
Get-ChildItem -LiteralPath $mount -Force
Remove-Item -LiteralPath $mount -ErrorAction Stop
```

Don't recursively delete a mount folder; it may lead into another volume. mountvol path /l lists target GUID; /d removes a mount mapping; /p dismounts and offlines a volume and is inappropriate for routine alias removal. /n and /e change global automount behavior; /s mounts the EFI partition. Learn their effect without executing them on a live disk. In a SAN/cluster, offline state can protect shared LUNs; don't simply make all disks online.

## 6. Storage Spaces in depth

### 6.1 Layer model, copies, columns and capacity

```mermaid
flowchart TD
    A["Physical disk A"] --> P["Storage pool: shared capacity"]
    B["Physical disk B"] --> P
    C["Additional eligible disks"] --> P
    P --> M["Virtual disk: mirror, simple or parity"]
    P --> T["Second virtual disk: optional"]
    M --> D["OS-visible disk"]
    D --> H["GPT partition"]
    H --> V["NTFS or ReFS volume"]
    V --> F["Files"]
```

A storage subsystem exposes devices and pools. The primordial pool is the provider's view of unallocated eligible resources; concrete pools group assigned physical disks. The virtual disk presents block storage upward. Layout is the redundancy policy, provisioning is the physical allocation strategy, and columns/interleave shape how data spans devices. Two copies on the same physical enclosure or same backing VM host don't protect against that common failure. A hot spare or spare capacity is not an independent backup.

| Setting | Meaning | Trade-off |
|---|---|---|
| Simple | No redundant copy, usually striped | Capacity and throughput; loss of one member can lose volume |
| Mirror | Two or more copies where supported | Capacity and write overhead; failure tolerance depends on design |
| Parity | Reconstruction information | Better capacity efficiency, often higher small random write cost |
| Fixed | Reserve backing space on creation | Earlier capacity commitment |
| Thin | Allocate backing as needed | Need alerts before pool fills; file-system free bytes can mislead |
| NumberOfColumns / Interleave | Number of devices participating in a stripe and stripe-unit size | Determines geometry and later growth behavior; choose supported values, don't guess |
| PhysicalDiskRedundancy / NumberOfDataCopies | Redundant device failure targets/copies where layout supports | Provider constraints and failure domains |

Example: two separate 20 GiB physical devices offer 40 GiB raw. A two-way mirror at most roughly halves useful capacity before metadata/reservations; a fixed 12 GiB virtual disk can consume much more than 12 GiB pool capacity. NTFS then reserves its own metadata. Inspect three independent readings rather than relying on one percentage.

### 6.2 Discover and inspect only

```powershell
Get-StorageSubSystem | Format-Table FriendlyName,UniqueId,HealthStatus
Get-PhysicalDisk | Format-Table FriendlyName,UniqueId,CanPool,CannotPoolReason,Usage,Size
Get-StoragePool -IsPrimordial $false | Select-Object FriendlyName,UniqueId,Size,AllocatedSize,HealthStatus
Get-VirtualDisk | Select-Object FriendlyName,UniqueId,ResiliencySettingName,ProvisioningType,
    NumberOfColumns,NumberOfDataCopies,Size,FootprintOnPool,HealthStatus,OperationalStatus
Get-StorageJob
```

A pool may have no eligible disks in VMs behind some controller types. Do not try to bypass the provider's checks. Use the GUI supported layout wizard or approved hardware. A virtual disk may be degraded but readable; plan backup and supported repair before taking devices offline. Thin provisioning usage is not the same as volume usage.

### 6.3 Lab B — explicit two-disk mirror, not every poolable disk

Windows Server standalone lab VM, two additional verified blank devices (each around 20 GiB), not Lab A's disk. Separate failure domains are simulated only. Record the actual unique IDs and subsystem ID from inventory. The commands create pool and fixed mirror but intentionally leave formatting to Lab A's guarded method or Disk Management. No existing pools with these names. If eligible devices don't appear, stop; don't use Reset-PhysicalDisk to make them eligible.

```powershell
$ids = @(
    (Read-Host 'UniqueId of first verified new blank physical disk'),
    (Read-Host 'UniqueId of second verified new blank physical disk')
)
if ($ids[0] -eq $ids[1] -or @($ids | Where-Object { [string]::IsNullOrWhiteSpace($_) }).Count) {
    throw 'Need two distinct IDs'
}
$pd = @(Get-PhysicalDisk | Where-Object { $_.UniqueId -in $ids })
if ($pd.Count -ne 2 -or @($pd | Where-Object { -not $_.CanPool }).Count -or
    @($pd | Where-Object { $_.Size -lt 19GB -or $_.Size -gt 21GB }).Count) {
    throw 'Lab media do not match'
}
$pd | Format-Table FriendlyName,UniqueId,SerialNumber,Size,CanPool
$subs = @(Get-StorageSubSystem)
$subs | Format-Table FriendlyName,UniqueId
$sid = Read-Host 'UniqueId of verified local Windows Storage subsystem'
$sub = @($subs | Where-Object UniqueId -eq $sid)
if ($sub.Count -ne 1 -or [string]::IsNullOrWhiteSpace($sid)) { throw 'Ambiguous subsystem' }
if (Get-StoragePool -FriendlyName 'LabPool' -ErrorAction SilentlyContinue) { throw 'Pool exists' }
if (Get-VirtualDisk -FriendlyName 'LabMirror' -ErrorAction SilentlyContinue) { throw 'Virtual disk exists' }
if ((Read-Host 'Type CREATE-LAB-MIRROR after confirming the two backing disks') -cne 'CREATE-LAB-MIRROR') {
    throw 'Cancelled'
}
$pool = New-StoragePool -FriendlyName 'LabPool' -StorageSubSystemUniqueId $sid -PhysicalDisks $pd -ErrorAction Stop
$vd = New-VirtualDisk -StoragePoolFriendlyName $pool.FriendlyName -FriendlyName 'LabMirror' -ResiliencySettingName Mirror -ProvisioningType Fixed -Size 12GB -ErrorAction Stop
$vd | Format-List FriendlyName,UniqueId,Size,FootprintOnPool,ResiliencySettingName,ProvisioningType
$vd | Get-Disk | Format-List Number,FriendlyName,UniqueId,Size,PartitionStyle
$pool | Get-PhysicalDisk | Format-Table FriendlyName,UniqueId,HealthStatus
Get-StorageJob
```

Use the returned virtual-disk-to-disk mapping and repeat verified initialize/partition/format steps using a **different unused letter**. Record pool, virtual disk and volume values. No need to intentionally break a disk to learn mirroring. A real repair test requires independent backup and a validated layout that can survive the outage.

### 6.4 Administration operations and growth order

| Operation | Cmdlet family | Important condition |
|---|---|---|
| Add capacity | Add-PhysicalDisk -StoragePoolFriendlyName -PhysicalDisks | Exact approved new eligible disk(s), sufficient layout/failure domains |
| Resize virtual disk | Resize-VirtualDisk -FriendlyName -Size | New total size; eligible pool capacity; check layout |
| Refresh OS | Update-HostStorageCache | Rescan after virtual/backing change |
| Grow file space | Get-PartitionSupportedSize then Resize-Partition | Partition and file system supported |
| Repair | Repair-VirtualDisk | Supported repair after diagnosis, available capacity; Get-StorageJob |
| Rebalance | Optimize-StoragePool where supported | May generate I/O; not filesystem defrag |
| Remove member | Remove-PhysicalDisk with supported retirement/repair procedure | Never force out a live data disk |

Pool capacity → virtual disk capacity → OS disk → partition → file system. Recheck each layer and file hash. Cleanup only on disposable VM by saving evidence externally and deleting the entire lab VM/backing devices under its VM configuration; no blanket destructive pool command. Read [iSCSI/dedup](iscsi-dedup.md) for remote block storage and [Failover Clustering](../../server-roles/docs/failover-clustering.md) for supported shared ownership.

## 7. Maintenance, health and troubleshooting

### 7.1 Health is more than free space

```powershell
Get-Volume | Select-Object DriveLetter,FileSystem,HealthStatus,Size,SizeRemaining
Get-PhysicalDisk | Select-Object FriendlyName,HealthStatus,OperationalStatus,MediaType
Get-PhysicalDisk | Get-StorageReliabilityCounter -ErrorAction Continue |
    Select-Object DeviceId,Temperature,Wear,PowerOnHours,ReadErrorsTotal,WriteErrorsTotal
Get-StoragePool -IsPrimordial $false | Select-Object FriendlyName,HealthStatus,Size,AllocatedSize
Get-StorageJob
Get-WinEvent -ListLog '*Storage*' | Select-Object LogName,IsEnabled,RecordCount
```

Missing reliability counters often reflect controller, driver or virtualization limits; do not replace unknown with zero. Compare disk identity with vendor health tools. Disk latency is delay per transfer; throughput is bytes/sec; IOPS is operations/sec; queue is number of outstanding operations. High queue with high throughput may be normal; compare baseline and workload, not universal numbers.

```powershell
# English counter names; enumerate localized names with Get-Counter -ListSet.
Get-Counter -ListSet PhysicalDisk | Select-Object -ExpandProperty PathsWithInstances
Get-Counter -Counter '\PhysicalDisk(*)\Avg. Disk sec/Read',
    '\PhysicalDisk(*)\Avg. Disk sec/Write',
    '\PhysicalDisk(*)\Disk Transfers/sec',
    '\PhysicalDisk(*)\Disk Bytes/sec',
    '\PhysicalDisk(*)\Current Disk Queue Length' -SampleInterval 2 -MaxSamples 5
```

Average seconds/transfer × 1000 = milliseconds. Choose specific device instance, exclude _Total if comparing devices, and avoid simplistic conclusions (controller queues, cache and workload matter). See [diagnostic tools](../../tools/docs/system-and-performance.md).

### 7.2 Collect a repeatable read-only snapshot

From the repository root on Windows, run [Get-StorageHealthSnapshot.ps1](../scripts/Get-StorageHealthSnapshot.ps1). It returns a structured local object; no storage or audit setting is changed. The existing Get-StorageInventory script is useful for a flat disk/partition/volume join; the new script groups the hardware, capacity and candidate System events separately.

```powershell
$report = .\02-windows\storage\scripts\Get-StorageHealthSnapshot.ps1 -Hours 24 -MaxEvents 60
$report.Sections | Select-Object Name,State,Count,Error
($report.Sections | Where-Object Name -eq 'Volumes').Items
($report.Sections | Where-Object Name -eq 'SystemEvents').Items
# Optional telemetry only where the controller supports it:
$reportWithCounters = .\02-windows\storage\scripts\Get-StorageHealthSnapshot.ps1 -IncludeReliability
```

A Queried state means query finished, not healthy. Zero returned rows may be normal (no pools or jobs). QueryFailed is unknown, not zero. Event IDs are candidate IDs and the provider must still be checked. The report is bounded to at most MaxEvents matching System entries, not the entire log. Preserve locally in an approved secure location with ConvertTo-Json -Depth 8 if needed; it contains sensitive device/host identifiers, so don't submit raw reports publicly. No live validation yet.

### 7.3 System event IDs and troubleshooting sequence

These are operational events (System channel), not auditpol Object Access. Provider and event text matter; not every storage driver emits the same IDs.

| ID | Common provider / meaning | What to inspect |
|---|---|---|
| 7 | disk, bad block report | Device identity and hardware diagnostics; backup |
| 51 | disk, I/O error during paging operation | I/O path, controller and media; paging operation isn't always pagefile |
| 55 | Ntfs, filesystem structure corruption | Protect data; investigate storage cause first |
| 98 | Ntfs, volume needs check/repair | Follow provider message, schedule maintenance |
| 129 | storport-related miniport e.g. storahci, stornvme; device reset due to timeout | Path, firmware, queue and timeout diagnostics |
| 153 | disk, operation retried | Latency, load, connection, repeated failures |
| 157 | disk, surprise removal | VM/SAN/USB path, connection and device history |

```powershell
$from = (Get-Date).AddHours(-24)
Get-WinEvent -FilterHashtable @{LogName='System';StartTime=$from;Id=7,51,55,98,129,153,157} -ErrorAction SilentlyContinue |
    Where-Object ProviderName -match 'disk|ntfs|stor|scsi|space' |
    Select-Object TimeCreated,ProviderName,Id,LevelDisplayName,Message
```

Provider filtering is illustrative and may omit vendor providers. Look at exact host timestamp, volume/disk identifier and workload. One retry is not proof of failing hardware; recurring timeouts and disappearing disks warrant protecting data and checking the underlying route. [Microsoft storage corruption and disk error guidance](https://learn.microsoft.com/en-us/troubleshoot/windows-server/backup-and-storage/troubleshoot-data-corruption-and-disk-errors).

```mermaid
flowchart TD
    A["Disk or file operation fails"] --> B{"Disk visible?"}
    B -->|No| C["VM controller, cable, SAN/iSCSI path, driver"]
    B -->|Yes| D{"Partition and volume visible?"}
    D -->|No| E["Offline, RAW or partition metadata; preserve evidence"]
    D -->|Yes| F{"Healthy filesystem, capacity and path?"}
    F -->|No| G["Backup, pool capacity, errors, supported scan"]
    F -->|Yes| H["Access, sharing lock or workload performance"]
```

### 7.4 CHKDSK, Repair-Volume, defrag and TRIM

| Tool / option | Purpose | Impact |
|---|---|---|
| chkdsk R: | Reports status without requesting repair | Read-intensive; live volume may change |
| chkdsk R: /scan | NTFS online scan, supported systems | Online scan may participate in online repair; not forensic read-only guarantee |
| chkdsk R: /f | Fix detected filesystem errors | Writes metadata; may need exclusive access |
| chkdsk R: /r | Locate bad sectors and attempt readable-data recovery (includes /f) | Intensive and lengthy; don't use as first hardware test |
| chkdsk R: /x | Force dismount, includes /f | Interrupts application handles; maintenance only |
| chkdsk R: /spotfix | NTFS targeted offline fixes | Schedule downtime and backup |
| chkdsk R: /offlinescanandfix | Offline scan and repair | Maintenance window |
| Repair-Volume -DriveLetter R -Scan | Online NTFS scan; compare installed help | May queue or handle corruption |
| Repair-Volume -SpotFix / -OfflineScanAndFix | Supported repair modes | Changes metadata; plan availability |
| Optimize-Volume -DriveLetter R -Analyze | Analyze optimization status | May use CPU/I/O |
| Optimize-Volume -Defrag / -ReTrim | Layout optimization / TRIM hint | Media-aware supported operation; shouldn't arbitrarily force defrag on SSD |
| defrag R: /A /V | Analyze with verbose output | Read-oriented; avoid scheduled optimization conflicts |

TRIM/unmap informs underlying storage that logical ranges are no longer needed; it doesn't guarantee immediate erasure or return of host capacity. ReFS and third-party volumes have different integrity and repair workflows. Never run destructive tests on suspected failing original evidence; recover/copy important data first and follow supported storage procedures. Check [chkdsk syntax](https://learn.microsoft.com/en-us/windows-server/administration/windows-commands/chkdsk).

## 8. What to record before moving on

- Map a file's volume letter to partition, disk identity, device and underlying VM file or physical storage.
- Explain why initializing a RAW disk can destroy evidence, and why assigning a letter does not initialize.
- Show before/after capacity and unchanged hash for one lab marker, and verify mount aliases share content.
- Compare fixed mirror pool capacity, virtual disk size and volume size.
- Find the recent System storage messages without clearing logs. Explain the difference between a driver error, filesystem error and access denial.
- Capture command help/version, host build, actual output, time and rollback. No live results have yet been captured for this written lab.

Next: [08.04 NTFS internals and file system utilities](ntfs-and-file-tools.md) · [08.05 SMB and file service security](smb-file-services.md).

## References

- [Windows storage driver architecture](https://learn.microsoft.com/en-us/windows-hardware/drivers/storage/storage-driver-architecture)
- [DiskPart command index](https://learn.microsoft.com/en-us/windows-server/administration/windows-commands/diskpart)
- [Storage cmdlets](https://learn.microsoft.com/en-us/powershell/module/storage/)
- [Disk Management](https://learn.microsoft.com/en-us/windows-server/storage/disk-management/overview-of-disk-management)
- [Standalone Storage Spaces](https://learn.microsoft.com/en-us/windows-server/storage/storage-spaces/deploy-standalone-storage-spaces)
- [New-VirtualDisk](https://learn.microsoft.com/en-us/powershell/module/storage/new-virtualdisk)
- [Get-StorageReliabilityCounter](https://learn.microsoft.com/en-us/powershell/module/storage/get-storagereliabilitycounter)
- [Storage errors](https://learn.microsoft.com/en-us/troubleshoot/windows-server/backup-and-storage/troubleshoot-data-corruption-and-disk-errors)
