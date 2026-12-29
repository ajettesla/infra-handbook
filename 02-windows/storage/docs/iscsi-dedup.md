# Windows block storage: iSCSI, multipathing and data deduplication

**Chapter 08 · Further study 08.01 — Storage, file systems and SMB**

[Main lesson](storage-complete.md) · [Course map](../../overview/docs/overview-complete.md#reading-order) · [Next further study →](vss-dfsr.md)

**Implementation project** · Windows Server 2022/2025 · disposable storage and initiator VMs · live test pending

Read [storage fundamentals](storage-complete.md) and [08.03 disk and storage architecture](disks-volumes-and-spaces.md). SMB presents files; iSCSI presents block devices. Data deduplication changes how eligible file data is stored, not how the client opens it.

## 1. End-to-end storage architecture

**Block I/O across the iSCSI network.**

```mermaid
flowchart TD
    subgraph C["Initiator host"]
        A["Application"] --> F["NTFS or ReFS"]
        F --> V["Volume manager and disk driver"]
        V --> I["iSCSI initiator"]
    end
    I -->|"SCSI over TCP 3260"| T["iSCSI target service"]
    subgraph S["Storage server"]
        T --> M["Mapped virtual disk or LUN"]
        M --> H["Target file system"]
        H --> P["Physical storage"]
    end
```

An initiator is the consumer, a target is a server-side presentation endpoint, the logical unit (LUN) is a block device mapped through that target. The iSCSI qualified name (IQN) identifies a target/initiator; discovery portals are network addresses, not identities. A discovered target is not a connected session. A session is not an initialized disk; a disk is not a formatted volume; a volume is not an SMB share.

iSCSI sends SCSI commands over TCP/IP. The remote disk appears as a local block device to the OS; filesystem ownership belongs to the initiator. Never attach a writable ordinary NTFS volume simultaneously to independent servers. A supported failover cluster coordinates disk ownership and SCSI reservations. A SAN [storage area network] is a block network, not an ordinary multiple-writer file share.

## 2. Lab addresses, prerequisites and inventory

Use two new VMs STOR01 and SANCLIENT01 with a dedicated isolated second NIC, e.g. STOR01 10.10.20.10/24, SANCLIENT01 10.10.20.11/24; no default gateway on storage network. Keep existing management network unchanged. Provide STOR01 with a dedicated data disk mounted as E: and at least 15 GB free. All examples refer to those disposable machines. Confirm exact interface/drive numbers on your own lab. Do not initialize any pre-existing disk.

```powershell
Get-NetIPConfiguration
Get-Disk | Format-Table Number,FriendlyName,SerialNumber,UniqueId,Size,OperationalStatus,PartitionStyle
Get-Volume | Format-Table DriveLetter,FileSystemLabel,FileSystem,SizeRemaining,Size
```

On SANCLIENT01, Windows PowerShell elevated:

```powershell
Get-Service MSiSCSI
Start-Service MSiSCSI
Get-InitiatorPort | Format-List NodeAddress,ConnectionType,PortAddress
```

Record the actual iSCSI IQN (NodeAddress). If no iSCSI initiator appears, open iscsicpl.exe; General shows the initiator name. Do not manufacture an IQN.

## 3. Create and map a LUN (STOR01)

```powershell
Get-WindowsFeature FS-iSCSITarget-Server
Install-WindowsFeature FS-iSCSITarget-Server -IncludeManagementTools
Import-Module IscsiTarget
Get-Command -Module IscsiTarget
Get-Volume -DriveLetter E
New-Item -ItemType Directory -Path E:\LabIscsi -ErrorAction Stop
$path = 'E:\LabIscsi\LabData.vhdx'
$iqn = Read-Host 'Paste the exact SANCLIENT01 initiator IQN'
if ($iqn -notlike 'iqn.*') { throw 'Expected an IQN; check initiator' }
New-IscsiVirtualDisk -Path $path -SizeBytes 5GB
New-IscsiServerTarget -TargetName 'LabDataTarget' -InitiatorIds "IQN:$iqn"
Add-IscsiVirtualDiskTargetMapping -TargetName 'LabDataTarget' -Path $path
Get-IscsiServerTarget -TargetName 'LabDataTarget' | Format-List *
Get-IscsiVirtualDisk -Path $path | Format-List *
Get-NetTCPConnection -LocalPort 3260 -State Listen
```

GUI alternative: Server Manager > File and Storage Services > iSCSI > New iSCSI Virtual Disk. Select E:\LabIscsi, size, target name, permitted access server IQN; optionally configure CHAP. Confirm target mapping. Restrict inbound TCP 3260 to the storage NIC and SANCLIENT01 address using the role's existing firewall settings, not an unrestricted new allow rule. The actual listening interface and firewall must match the design. CHAP authenticates the connection; it is not encryption of the SCSI traffic. Where confidentiality is required, use the approved encrypted transport/network design (e.g. IPsec) and isolate storage. Never store CHAP secrets in scripts.

## 4. Discover, connect, and provision (SANCLIENT01)

```powershell
Test-NetConnection 10.10.20.10 -Port 3260
New-IscsiTargetPortal -TargetPortalAddress 10.10.20.10
Get-IscsiTarget | Format-Table NodeAddress,IsConnected
```

Copy the exact target NodeAddress corresponding to LabDataTarget; no blanket connect.

```powershell
$node = Read-Host 'Paste the discovered LabDataTarget NodeAddress'
$target = Get-IscsiTarget -NodeAddress $node -ErrorAction Stop
Connect-IscsiTarget -NodeAddress $target.NodeAddress -IsPersistent $false
Get-IscsiSession
Get-IscsiConnection
Get-Disk | Format-Table Number,BusType,UniqueId,Size,IsOffline,IsReadOnly,PartitionStyle
```

For a persistent production connection, manage boot-time MSiSCSI service and persistent session deliberately; test reboot, network recovery and dependency startup. This lab uses a nonpersistent connection. In iscsicpl.exe the Discovery tab manages portals, Targets tab connects, Sessions/Devices show assignments.

**Safety checkpoint:** compare before/after inventory. Confirm the new 5 GB disk's number, unique ID, iSCSI bus, RAW partition style and association with the intended target. If ambiguous, stop. The following code acts only on a manually verified disk and refuses an existing partitioned disk:

```powershell
$number = [int](Read-Host 'Verified new 5 GiB iSCSI LabData disk number')
$d = Get-Disk -Number $number -ErrorAction Stop
$d | Format-List Number,UniqueId,BusType,PartitionStyle,Size,IsBoot,IsSystem
if ($d.BusType -ne 'iSCSI' -or $d.PartitionStyle -ne 'RAW' -or
    $d.IsBoot -or $d.IsSystem -or $d.Size -ne 5GB) {
    throw 'Disk identity or expected RAW size does not match; stop'
}
if ((Read-Host 'Type CREATE-LAB-VOLUME after verifying UniqueId') -ne 'CREATE-LAB-VOLUME') {
    throw 'Cancelled'
}
Set-Disk -Number $number -IsOffline $false
Set-Disk -Number $number -IsReadOnly $false
Initialize-Disk -Number $number -PartitionStyle GPT
$partition = New-Partition -DiskNumber $number -UseMaximumSize -AssignDriveLetter
$volume = $partition | Format-Volume -FileSystem NTFS -NewFileSystemLabel 'LabIscsi' -Confirm
$root = "$($volume.DriveLetter):\"
Set-Content (Join-Path $root 'proof.txt') 'iSCSI lab marker'
Get-FileHash (Join-Path $root 'proof.txt')
```

If actual size differs slightly from the expected exact value, inspect it and adjust only after explicit identity verification; do not remove safety checks. Disk Management GUI provides equivalent manual online/initialize/new simple volume actions. No destructive operation is appropriate on a pre-existing LUN.

### 4.1 Understand each iSCSI command and persisted object

| Command | Important parameters/meaning |
|---|---|
| New-IscsiTargetPortal | -TargetPortalAddress, -TargetPortalPortNumber, optional -InitiatorPortalAddress; registers a discovery entry, not block ownership |
| Get-IscsiTargetPortal / Get-IscsiTarget | Discovery configuration and known IQNs; IsConnected indicates current connection state |
| Connect-IscsiTarget | -NodeAddress (target IQN), -TargetPortalAddress / -InitiatorPortalAddress where appropriate, -IsPersistent, -IsMultipathEnabled on a validated MPIO system |
| Get-IscsiSession / Get-IscsiConnection | Session and associated transport connections; inspect exact target, addresses and IDs |
| New-IscsiVirtualDisk | -Path, -SizeBytes, supported -UseFixed options; file-backed logical block device, capacity allocation separate from initiator formatting |
| New-IscsiServerTarget | -TargetName, -InitiatorIds; restrict access to explicitly approved initiators |
| Add-IscsiVirtualDiskTargetMapping | -TargetName, -Path; maps LUN to a target (not an SMB share) |
| Disconnect-IscsiTarget / Remove-IscsiTargetPortal | Exact target IQN or portal; disconnect affects mounted I/O, and removing portal is separate from disconnect |

Discover the installed parameter sets with Get-Command Connect-IscsiTarget -Syntax and Get-Help New-IscsiVirtualDisk -Full. CHAP options (-AuthenticationType, credential fields) exist in applicable cmdlets, but do not pass plaintext secrets in a script or command history. Use an approved credential/configuration process. An IQN allowlist is identification, not encryption. Authentication, target mapping, filesystem ownership and transport availability are separate. On a session, use Get-IscsiSession | Format-List * and Get-IscsiConnection | Format-List *; identify the precise target session's devices with supported Get-Disk iSCSI-session association where available, inspect local help, and compare actual disk identifiers. Verify a mapped LUN has only the intended writer.

## 5. Multipathing (production design, not enabled by one session)

MPIO combines multiple physical paths to one block device; it is distinct from NIC teaming and multiple independent disks. Plan two isolated fabrics, redundant adapters, target ports, vendor-supported device-specific module (DSM), and supported load-balance policy. Install Multipath-IO only on a dedicated host; restart if requested, use MPIO control panel and vendor documentation to claim supported iSCSI devices. Never add duplicate sessions blindly to a writable disk.

```powershell
Get-WindowsFeature Multipath-IO
Get-Command -Module MPIO -ErrorAction SilentlyContinue
mpclaim -s -d
Get-IscsiConnection | Format-Table InitiatorAddress,TargetAddress
```

Verify both paths map to one disk identity, not two disks. In a separate validated storage lab, disconnect one path and verify uninterrupted marker read, then restore and verify path recovery. Record I/O latency and errors. Do not perform cable/path failure on a nonredundant productive system.

## 6. Disconnect and rollback

Close files and applications; offline only the verified lab disk using its number, not every iSCSI disk. On SANCLIENT01:

```powershell
Set-Disk -Number $number -IsOffline $true
Disconnect-IscsiTarget -NodeAddress $node -Confirm
Get-IscsiSession
# Remove only the lab discovery portal, if no other targets use it.
Remove-IscsiTargetPortal -TargetPortalAddress 10.10.20.10 -Confirm
```

On STOR01, after confirming no initiator session/mounted filesystem:

```powershell
Remove-IscsiVirtualDiskTargetMapping -TargetName 'LabDataTarget' -Path $path
Remove-IscsiServerTarget -TargetName 'LabDataTarget' -Confirm
```

Remove the virtual disk registration/file only after backup, ownership and absence of other mappings are confirmed, using Server Manager and deliberate deletion of E:\LabIscsi\LabData.vhdx. If the role existed before lab, leave it installed.

## 7. Data Deduplication architecture

**Logical files share stored chunks.**

```mermaid
flowchart TD
    A["Eligible file A"] --> X["References to chunks"]
    B["Eligible file B"] --> Y["References to chunks"]
    X --> C["Shared chunk 1"]
    X --> D["Unique chunk 2"]
    Y --> C
    Y --> E["Unique chunk 3"]
    C --> R["Chunk store"]
    D --> R
    E --> R
    R --> S["File system reconstructs original file on read"]
```

File-based deduplication finds repeated chunks [small data segments], stores a single copy in a chunk store and rewrites eligible files as references. Reads are reconstructed by the filesystem filter. It is not RAID, compression alone, storage replication, or backup. A corrupt/missing chunk can affect multiple files; backup software must support deduplicated volumes. Space savings depend on data similarity, file age, exclusions and workload. Already-compressed, encrypted or unique data may show little gain. Do not turn on the feature for arbitrary databases, boot volumes or unsupported storage. Check current role, filesystem, workload and cluster support for the installed Windows Server release; this lab uses a dedicated NTFS data volume.

| Job | Purpose |
|---|---|
| Optimization | Finds eligible repeated data and updates chunk store |
| GarbageCollection | Reclaims unreferenced chunks |
| Scrubbing | Checks integrity and attempts supported repair |
| Unoptimization | Restores ordinary files; requires enough free capacity |

## 8. Build and measure a lab volume

Use separate disposable E: or F: NTFS disk, at least 10 GB, NOT the iSCSI target's backing location and not a production or boot volume. Below F: must be explicitly identified as the lab volume. Avoid an existing dedup configuration; capture baseline.

```powershell
Get-Volume -DriveLetter F
Get-WindowsFeature FS-Data-Deduplication
Install-WindowsFeature FS-Data-Deduplication -IncludeManagementTools
Import-Module Deduplication
Get-DedupVolume
Get-DedupSchedule
$folder = 'F:\LabDedup'
New-Item -ItemType Directory -Path $folder -ErrorAction Stop
$bytes = New-Object byte[] (8MB)
$rng = [System.Security.Cryptography.RandomNumberGenerator]::Create()
try { $rng.GetBytes($bytes) } finally { $rng.Dispose() }
[IO.File]::WriteAllBytes("$folder\source.bin",$bytes)
foreach ($i in 1..24) { Copy-Item "$folder\source.bin" "$folder\copy-$i.bin" }
$before = Get-Volume -DriveLetter F
Get-ChildItem $folder -File | Measure-Object Length -Sum
Get-FileHash "$folder\source.bin"
Enable-DedupVolume -Volume F: -UsageType Default
Set-DedupVolume -Volume F: -MinimumFileAgeDays 0
Start-DedupJob -Volume F: -Type Optimization
Get-DedupJob
```

Wait for job completion (do not repeatedly launch jobs). Compare Get-DedupStatus -Volume F:, Get-DedupMetadata -Volume F: (if available), Get-Volume free space and hashes for every copy. The logical file lengths should be unchanged; physical allocation and saved space differ. A small lab may show less apparent savings due to chunk-store overhead. Inspect dedup logs:

```powershell
Get-WinEvent -ListLog '*Dedup*' | Select LogName,RecordCount
Get-DedupVolume -Volume F: | Format-List *
Get-DedupStatus -Volume F: | Format-List *
Get-DedupSchedule
Get-ChildItem $folder -File | Get-FileHash | Group-Object Hash
```

GUI: Server Manager > File and Storage Services > Volumes > right-click lab volume > Configure Data Deduplication. Usage type, minimum file age, excluded folders/extensions and background/scheduled jobs are volume policy. Do not modify global schedules on shared servers without reviewing other volumes. Schedule optimization during capacity windows; track CPU, memory, disk latency and saved storage.

### 8.1 Job options, performance and observability

| Operation | Principal settings/observations |
|---|---|
| Enable-DedupVolume | -Volume, -UsageType (supported Default, HyperV, Backup usage profiles); check role/version/workload support |
| Set-DedupVolume | -Volume, -MinimumFileAgeDays, -ExcludeFolder, -ExcludeFileType (inspect syntax), settings affect eligible files |
| Get-DedupStatus | Logical optimized data, savings, counts, last job status; inspect installed property values |
| Get-DedupSchedule | Schedule policy, not queued/running work; changes may affect all enabled volumes |
| Start-DedupJob | -Volume, -Type Optimization/GarbageCollection/Scrubbing/Unoptimization, resource limits/scheduling options per installed module |
| Get-DedupJob / Stop-DedupJob | Active/queued job information; stop only exact lab jobs after review; not an unoptimization operation |

```powershell
Get-Command -Module Deduplication | Sort-Object Name
Get-Help Set-DedupVolume -Full
Get-Help Start-DedupJob -Full
Get-DedupStatus -Volume F: | Format-List *
Get-DedupJob
Get-WinEvent -ListLog '*Dedup*' | Select-Object LogName,IsEnabled,RecordCount
Get-WinEvent -ListLog '*Dedup*' | Where-Object IsEnabled | ForEach-Object {
    Get-WinEvent -LogName $_.LogName -MaxEvents 10 -ErrorAction SilentlyContinue
} | Select-Object TimeCreated,ProviderName,Id,LevelDisplayName
```

Compare Get-Volume SizeRemaining change, reported saved space and *logical* sum of files (hash all samples), plus storage latency during job; these values measure different layers. Small samples, delayed garbage collection and existing data can change savings. Job completed isn't evidence of backup restorability. Event IDs depend on installed provider/version: inspect actual message and provider metadata, don't invent a universal event number. [Microsoft dedup job guidance](https://learn.microsoft.com/en-us/windows-server/storage/data-deduplication/run).

## 9. Restore and troubleshoot dedup

Back up using dedup-aware supported software and test a restore to ordinary storage. For planned disabling, check unoptimization needs and sufficient capacity; do not simply uninstall the role or manually delete System Volume Information. Run a supported Unoptimization job for F: only, wait, verify completion and content hashes, then Disable-DedupVolume -Volume F: if appropriate for the installed build. Remove only the known lab files after evidence collection. Never disable a production volume to troubleshoot a single slow file.

| Symptom | Evidence |
|---|---|
| Target not discovered | TCP 3260, portal, target initiator allowlist |
| Session but no disk | Mapping, session devices, Disk Management rescan |
| Disk offline | Ownership, SAN policy; do not override blindly |
| Latency and retries | iSCSI logs, NIC errors, storage target I/O, path state |
| Dedup job skipped | Volume configuration, file age/exclusions, schedule, free space |
| Restore fails | Backup compatibility, job logs, chunk-store health |

**Acceptance:** exact target isolation; one marker survives read; no unplanned disks touched; dedup run measured and file hashes match. Live VM test pending.

References: [iSCSI Target cmdlets](https://learn.microsoft.com/en-us/powershell/module/iscsitarget/) · [iSCSI initiator cmdlets](https://learn.microsoft.com/en-us/powershell/module/iscsi/) · [Data Deduplication installation](https://learn.microsoft.com/en-us/windows-server/storage/data-deduplication/install-enable).
