# NTFS and Windows file-system tools — metadata, data, permissions and evidence

**Chapter 08 · Further study 08.04 — File system internals and terminal operation**

[← 08.03 Disks, volumes and pools](disks-volumes-and-spaces.md) · [Main storage lesson](storage-complete.md) · [Course map](../../overview/docs/overview-complete.md#reading-order) · [08.05 SMB and file services →](smb-file-services.md)

**Scope:** Windows 11 and Server 2022/2025, local NTFS disposable volume. Examples use elevated Windows PowerShell. Read-only commands may require privilege; experiments only touch a unique new lab directory. Live validation pending.

## 1. What does a file system do?

A disk doesn't understand "report.txt". It understands blocks. A file system implements names, typed metadata, allocation, namespace traversal, file handles, permissions, concurrency, and consistency during crashes. NTFS (New Technology File System) is Windows' general-purpose filesystem. ReFS is a separate filesystem with different structures; do not apply NTFS internals blindly to ReFS.

### 1.1 Map a filename to bytes

```mermaid
flowchart TD
    A["R:\Lab\report.txt"] --> B["Directory name index"]
    B --> C["MFT record / file reference"]
    C --> D["Attributes: names, standard information, security ID"]
    C --> E["Unnamed DATA attribute"]
    C --> F["Optional named DATA stream"]
    E -->|Resident| G["Small bytes inside MFT record"]
    E -->|Nonresident| H["Data runs: VCN ranges to LCN ranges"]
    H --> I["Allocated file-system clusters"]
    I --> J["Volume sectors and underlying device"]
    K["Allocation bitmap"] --> I
```

**Master File Table ($MFT):** an internal NTFS file containing records for files/directories, including metadata files. An MFT entry has a record number and sequence information; a reference isn't just a path. A file can have more than one filename (hard links) and may use extension records if its attributes don't fit. An MFT record is often 1024 bytes, but inspect actual Bytes Per FileRecord Segment, don't assume. $MFTMirr preserves selected critical MFT records, not a complete clone.

**Resident** means attribute data fits within a record, not a fixed maximum user-file size. **Nonresident** attributes point to extents [contiguous allocation ranges]. VCN is relative to a file attribute; LCN is relative to the volume. Data runs can map nonconsecutive ranges and sparse holes. A file can have logical length far greater than actual allocation. Format choice, compression, sparse regions and named streams matter.

### 1.2 Internal metadata files and attributes

| Name | Function | What it cannot show |
|---|---|---|
| $MFT | Record of NTFS file objects and metadata attributes | Full historical content for every file |
| $MFTMirr | Selected mirrored MFT records | Backup of user's files |
| $LogFile | Transaction log for filesystem metadata crash recovery | User activity audit or reversible content history |
| $Bitmap | Which clusters are in use | Actor or time of each file access |
| $Boot | Boot/volume parameters | Proof the OS booted from the data volume |
| $Secure | Shared security descriptor data referenced by files | Entire history of access-control changes |
| $BadClus | Tracks filesystem-marked bad clusters | Complete hardware diagnosis |
| $Extend\$UsnJrnl | Change journal, including $J records and $Max configuration data | Full file bytes or actor/process for each change |
| Directory attributes / indexes | Filename-to-record lookup and directory index data | One-to-one link/name relationship |
| $STANDARD_INFORMATION / $FILE_NAME | Common timestamps, flags and filename-related metadata | A trustworthy account of every reader or creator |
| $DATA | Unnamed file content or named alternate stream | All metadata/permission information |

These are system-managed NTFS structures, not normal user files to edit. Windows can reuse freed MFT records and cluster allocation. Use supported FSCTLs [file system control operations], forensic tooling and preserved disk copies when investigating. Do not attempt to alter metadata files directly. [Microsoft MFT documentation](https://learn.microsoft.com/en-us/windows/win32/fileio/master-file-table).

### 1.3 Read, write, rename, close and delete

```mermaid
sequenceDiagram
    participant A as Application
    participant I as I/O manager
    participant N as NTFS
    participant C as Cache / storage
    A->>I: Open path with requested rights and sharing mode
    I->>N: Resolve name, check security, create/open file
    N-->>A: Handle with granted access
    A->>I: Write using handle
    I->>N: Dispatch write
    N->>C: Update data/cache and metadata
    N-->>A: Operation status
    A->>I: Flush if durability needed, then close
    I->>N: Release handle
    N->>C: Finish required metadata/data work
```

Windows checks the requested access when it opens a handle, and the handle keeps its granted rights. Later permission changes do not normally revoke already-granted rights. New opens are evaluated afresh. Share modes restrict conflicting opens (including delete sharing); a file lock, ACL denial and read-only attribute are different problems. A rename changes a directory entry; a move within a volume can keep the same file identity; moving across volumes normally requires copy/delete rather than the same physical object. File deletion can be pending while handles remain and other hard links can keep data alive.

### 1.4 File times and crash consistency

NTFS timestamps are recorded in metadata, typically represented in UTC-based FILETIME. Display converts to local time. Creation, last write, last access and metadata change time differ; file copy, backup, rename, time policy and applications may preserve or modify them. Last access updates can be disabled or delayed; ordinary Get-Item provides CreationTimeUtc, LastWriteTimeUtc and LastAccessTimeUtc but not every on-disk timestamp. Do not infer which person read a file from timestamps. A file's data not being stale after a reboot cannot be proven from metadata logging alone. NTFS journal replay restores metadata consistency, while VSS and backup manage recovery of data versions.

## 2. Filesystem choices and feature tradeoffs

| Feature | NTFS | ReFS | exFAT/FAT32 |
|---|---|---|---|
| Use | General local Windows system/data volumes | Supported large data/virtualization workloads | Removable and compatibility |
| Metadata | MFT + log/bitmap | Different metadata/checksum architecture | Different structures; not NTFS |
| ACL permissions | Yes | Yes | No NTFS-style per-file Windows ACL model |
| Hard links/streams | NTFS supports | Modern ReFS builds support many features; consult compatibility table | Different/no NTFS streams |
| Encryption | EFS where edition supports; BitLocker volume-level | BitLocker volume-level; per-file encryption is version dependent | No NTFS EFS |
| Quotas, compression | NTFS quotas and compression | Feature availability differs; NTFS quotas not available | No NTFS quotas |
| Integrity/block cloning | NTFS metadata recovery | Checksums for metadata, optional file data integrity, supported block cloning | Not ReFS |
| Boot | Standard supported Windows OS filesystem for system volume data | Not general Windows boot filesystem replacement | FAT32 EFI system partition in standard UEFI install |

FAT32 single file maximum is 4 GiB minus one byte, not a total-disk limit. exFAT supports larger files and cross-platform use but not NTFS security. ReFS file-data integrity streams depend on workload/configuration, correction depends on redundant verified copies; no promise of recovery when no good copy exists. Feature support depends on Windows release/build and storage/workload. See [ReFS features](https://learn.microsoft.com/en-us/windows-server/storage/refs/refs-overview). BitLocker protects volume contents at rest; when the volume is unlocked, access checks remain needed. See [host protection](../../security/docs/security-complete.md).

## 3. Discover actual file geometry and names with fsutil

### 3.1 What is fsutil?

fsutil.exe is a Windows native administration utility that accesses filesystem/volume functions; many subcommands need administrator privileges. It is not a generic file copying shell. Syntax is command-group then operation then target; discover the group with fsutil /? and fsutil file /? or local help output. Some subcommands modify global or per-volume settings. Use query variants first.

```powershell
Get-Command fsutil.exe
fsutil.exe fsinfo drives
fsutil.exe fsinfo drivetype C:
fsutil.exe fsinfo volumeinfo C:
fsutil.exe fsinfo ntfsinfo C:
fsutil.exe fsinfo sectorinfo C:
fsutil.exe volume diskfree C:
fsutil.exe dirty query C:
fsutil.exe behavior query DisableLastAccess
fsutil.exe behavior query DisableDeleteNotify
```

On your NTFS volume R: substitute R:. fsinfo reports volume serial and flags; serial isn't the PhysicalDisk UniqueId. Bytes Per Sector and Bytes Per Cluster are geometry. MFT Valid Data Length is metadata file size in use, not sum of file sizes. Total/free clusters can differ from usable bytes under quotas. Dirty means filesystem may require checking; don't clear it blindly. DisableDeleteNotify zero means deletion notification enabled for reported filesystem, not promise that a device physically erased anything.

### 3.2 Main command groups and options

Examples show syntax; only commands marked read/query are for inspection. Mutation commands require exact lab target and approved purpose.

| Group and example | Task | Notes |
|---|---|---|
| fsinfo drives / drivetype / volumeinfo / ntfsinfo / sectorinfo | Query FS and geometry | Specific information varies by filesystem |
| volume diskfree R: / allocationreport R: (where available) | Free capacity and allocation | Can be expensive; verify local command support |
| volume querycluster R: <LCN> | Identify allocations using specified volume cluster | Metadata/current state only, privileges |
| file queryfileid <path> | Current file identity | Volume-specific, may be reused |
| file queryfilenamebyid R: <fileid> | Resolve a currently existing ID | Names can be ambiguous, permissions apply |
| file queryextents <file> [start VCN] [count] | Map logical file clusters to volume extents | Resident / sparse data may differ; not media LBA map |
| file queryallocranges offset=0 length=N <file> | Query possibly allocated byte ranges | Especially useful with sparse files |
| file createnew <newfile> <length> | Create file with length in bytes | New disposable path only; may allocate real space |
| file queryvaliddata <file> | Query valid-data length where supported | Different from logical size; never use setvaliddata for routine tests |
| hardlink list <path> / create <new> <existing> | Query/create hard link | Same volume only; same file object |
| reparsepoint query <path> | Inspect tag and reparse data | Do not use delete to remove ordinary directories |
| sparse queryflag / queryrange <file> | Check sparse attribute and ranges | Only inspect supported filesystems |
| sparse setflag <file> / setrange <file> offset length | Mark sparse / deallocate zero range | Changes data allocation, setrange replaces range with zeros: lab only |
| usn queryjournal R: / readdata <path> / readjournal | Change journal metadata / records | Do not dump unbounded production journal |
| usn createjournal / deletejournal | Create/configure or remove journal | Changes metadata and can break backup/indexer tracking; no routine cleanup |
| quota query R: | NTFS quota reporting | If enabled; not FSRM folder quota |
| quota track / enforce / modify / disable | Volume user-based quota management | Changes whole volume; approved design only |
| behavior query DisableLastAccess / DisableDeleteNotify | Global policy inspection | set affects system behavior; avoid blanket changes |
| dirty query / set | Dirty bit query/mark | set requests later check; do not set for test |
| objectid query <file> | Query optional persistent object ID | Different from MFT file reference; not every file has object ID |

[Microsoft fsutil command index](https://learn.microsoft.com/en-us/windows-server/administration/windows-commands/fsutil) · [fsutil file](https://learn.microsoft.com/en-us/windows-server/administration/windows-commands/fsutil-file).

### 3.3 Lab directory and geometry

Use the disposable NTFS R: from 08.03, or an explicitly approved separate NTFS lab data volume. This folder contains all following experiments. Do not substitute a production path. Run in the same session.

```powershell
if ((Get-Volume -DriveLetter R -ErrorAction Stop).FileSystem -ne 'NTFS') { throw 'Need lab NTFS volume' }
$lab = Join-Path 'R:\' ('LabNTFS-' + [guid]::NewGuid())
New-Item -ItemType Directory -Path $lab -ErrorAction Stop | Out-Null
$small = Join-Path $lab 'small.txt'
$large = Join-Path $lab 'large.bin'
Set-Content -LiteralPath $small -Value 'test marker' -ErrorAction Stop
$bytes = New-Object byte[] (1MB)
$rng = [Security.Cryptography.RandomNumberGenerator]::Create()
try { $rng.GetBytes($bytes) } finally { $rng.Dispose() }
[IO.File]::WriteAllBytes($large,$bytes)
Get-Item -LiteralPath $small,$large | Select-Object Name,Length,CreationTimeUtc,LastWriteTimeUtc
fsutil.exe file queryfileid $small
fsutil.exe file queryextents $small
fsutil.exe file queryextents $large
fsutil.exe file queryallocranges offset=0 length=1048576 $large
```

The small file may be resident and report no ordinary allocation runs. The random 1 MiB file should have nonresident data, potentially one or more extents. Example illustrative output: VCN 0, clusters 0x100, LCN 0x12345. With 4096-byte clusters, 0x100 = 256 clusters = 1 MiB. VCN starts at offset within file stream, LCN maps to volume cluster number. Files can be relocated by optimization; don't pin an LCN as identity. Query exit failure is not proof that a file is resident—inspect error and actual file state.

## 4. Names, alternate streams, links and sparse files

### 4.1 Hard links versus symbolic links

| Mechanism | Target | Effect of removing name |
|---|---|---|
| Hard link | Another name for same file object on same volume | Other names still reference same content |
| Symbolic link | Reparse point with target path, absolute/relative supported | Removing link normally doesn't remove target; target can disappear |
| Directory junction | Reparse point to local directory path | Traversal redirects to target directory |
| Volume mount point | Reparse point linking to volume root | Remove mapping, not volume contents |
| Shortcut .lnk | Ordinary file interpreted by shell | Not a filesystem redirect |

```powershell
$link = Join-Path $lab 'small-alias.txt'
fsutil.exe hardlink create $link $small
if ($LASTEXITCODE -ne 0) { throw 'Hard-link creation failed' }
fsutil.exe hardlink list $small
fsutil.exe file queryfileid $small
fsutil.exe file queryfileid $link
Add-Content -LiteralPath $link -Value 'same underlying file'
Get-Content -LiteralPath $small
Remove-Item -LiteralPath $link -ErrorAction Stop
Test-Path -LiteralPath $small
```

This proves changing one link changes the same file and removing one name preserves another. No copy is involved. For link creation from PowerShell, New-Item -ItemType HardLink -Path <new> -Target <existing>; -ItemType SymbolicLink may require privilege/developer policy; -ItemType Junction applies to directories. Never recursively follow reparse points when scanning unknown directories. Get-Item -Force then inspect Attributes, LinkType and Target; fsutil reparsepoint query on a known link shows its tag and data.

### 4.2 Alternate data streams (ADS)

An NTFS unnamed DATA attribute is the usual file content; named DATA attributes attach additional data streams to a file. A file's plain Length reports unnamed stream length. A stream may be lost if copied to a filesystem/tool that doesn't support it. Zone.Identifier is a common stream created by some downloads. It is not proof of maliciousness; don't remove it to bypass security checks.

```powershell
# Add a harmless stream to the test file only.
Set-Content -LiteralPath $small -Stream 'LabNote' -Value 'extra test metadata'
Get-Item -LiteralPath $small -Stream *
Get-Content -LiteralPath $small -Stream 'LabNote'
Get-FileHash -LiteralPath $small
Remove-Item -LiteralPath $small -Stream 'LabNote'
Get-Item -LiteralPath $small -Stream *
```

Get-FileHash by ordinary path covers the unnamed stream, not all streams or ACLs. Some tools preserve streams automatically on NTFS, others do not. For evidence capture, separately inventory all streams and use approved acquisition tools.

### 4.3 Sparse, compression and allocation

A sparse range reads as zeros without requiring storage blocks for every zero. Compression reduces backing data of compressible files. Dedup stores shared chunks across eligible files. These mechanisms differ. File Length is end-of-file size, allocation is storage reserved or used for that file, valid data length relates to initialized bytes. On NTFS, different lengths can exist; never use privileged setvaliddata for experiments, as it can expose previously allocated data.

```powershell
$sparse = Join-Path $lab 'sparse.bin'
New-Item -ItemType File -Path $sparse -ErrorAction Stop | Out-Null
fsutil.exe sparse setflag $sparse
if ($LASTEXITCODE -ne 0) { throw 'Sparse feature unavailable; skip this lab' }
$stream = [IO.File]::Open($sparse,[IO.FileMode]::Open,[IO.FileAccess]::Write)
try {
    $stream.SetLength(32MB)
    $stream.Position = 16MB
    $stream.WriteByte(65)
    $stream.Flush()
} finally { $stream.Dispose() }
Get-Item -LiteralPath $sparse | Select-Object Name,Length,Attributes
fsutil.exe sparse queryflag $sparse
fsutil.exe sparse queryrange $sparse
fsutil.exe file queryallocranges offset=0 length=33554432 $sparse
```

Expected length 32 MiB with one or a few allocated ranges around the byte written, subject to allocation granularity. fsutil sparse setrange changes the selected range to zero-backed sparse data; don't use on existing files. If the filesystem doesn't support sparse behavior, stop. Do not infer actual host disk usage from these ranges alone (compression, thin VHDX and storage provider may alter it).

## 5. PowerShell and native tools for day-to-day file administration

### 5.1 Navigate, find and filter file objects

PowerShell treats FileInfo/DirectoryInfo as objects, not lines. The FileSystem provider supplies Get-ChildItem, Get-Item, New-Item, Copy-Item, Move-Item, Remove-Item. File system paths are not registry provider paths. Use -LiteralPath to avoid pattern interpretation.

```powershell
Get-ChildItem -LiteralPath $lab -Force
Get-ChildItem -LiteralPath $lab -File -Filter '*.txt'
Get-ChildItem -LiteralPath $lab -File |
    Where-Object LastWriteTimeUtc -ge ([datetime]::UtcNow.AddHours(-1)) |
    Sort-Object Length -Descending |
    Select-Object Name,Length,LastWriteTimeUtc
Get-ChildItem -LiteralPath $lab -File |
    Measure-Object -Property Length -Sum
Select-String -LiteralPath $small -Pattern '^test|underlying'
Get-FileHash -LiteralPath $large -Algorithm SHA256
```

-Filter is provider-side wildcard filtering; -Include/-Exclude are PowerShell path patterns with behavior depending on recursion/path syntax; Where-Object works on returned objects; -match uses regex; Select-String returns match objects with line numbers and text. PowerShell globbing isn't regex. Use Get-ChildItem -Directory/-File/-Hidden/-Force; -Recurse with -Depth on supported versions, and do not follow unknown links. Measure-Object sums logical lengths, double-counts hard links, and misses allocation/streams/ACL access errors. The Linux analogue is not exactly du.

### 5.2 Native commands and useful parameters

| Tool | Main options | Meaning |
|---|---|---|
| dir /a /s /b /o:n | Show attributes, recurse, bare output, sort | In PowerShell run cmd.exe /c dir for native switch syntax; dir is also an alias |
| attrib <file> | View attributes; +R/-R, +H/-H, +S/-S, +A/-A modify flags; /S /D recurse/include dirs | Attribute changes not NTFS rights; avoid recursion on system paths |
| compact /Q <path> | Query NTFS compression; /C compress, /U uncompress, /S:<dir> recurse | File contents stay logically equivalent; support varies and workload cost matters |
| cipher /c <file> | Display EFS status; /E encrypt /D decrypt on supported NTFS editions; /X backup EFS certificate/key | Encryption is tied to cert/key recovery; do not enable casually or expose keys |
| icacls <path> | View DACL; /grant[:r], /remove, /inheritance, /save, /restore, /verify | Permissions, not attributes; see Accounts chapter |
| fsutil quota query <volume> | Inspect NTFS user quota | Quotas track per-volume ownership, not per-share folders |
| robocopy source dest [files] | Copy trees and selected metadata | Exit code is bitmask-like; 8+ failure |
| where.exe /R <dir> <pattern> | Find paths; where alias in PowerShell means Where-Object | Use explicit .exe; different from file-content grep |
| findstr /I /R /N /S | Native text case-insensitive/basic regex/line number/recursive | Limited regex/encoding; Select-String handles PowerShell objects/text |

cipher /w overwrites available unused space and is not safe maintenance or reliable SSD physical sanitization; don't run in this lab. EFS keys and BitLocker recovery keys need secure storage and a tested recovery process. Compact and encryption behavior may interact; avoid arbitrary combinations. On a disposable copy, use hash and expected file metadata to verify actions.

### 5.3 Robocopy deep dive: repeatable copy, not backup by itself

Robocopy copies directory trees, with restartable transfer, retries, timestamps and optional security metadata. It is an executable (Robocopy.exe), not a PowerShell cmdlet. Source and destination are directories, optional filename specification such as *.txt. Copy flags D=data, A=attributes, T=timestamps, S=DACL, O=owner, U=auditing/SACL. /COPY:DAT is common default file metadata set; /DCOPY:T includes directory timestamps as part of selected flags. Copying all security may require extra privileges and may transfer permissions the destination shouldn't have.

| Options | Effect / safe use |
|---|---|
| /S /E | Include subdirectories, /E includes empty ones |
| /L | List only (preview changes) |
| /COPY:DAT /DCOPY:DAT | File and directory metadata selection |
| /COPYALL | All file metadata DATSOU; privileged, not default |
| /SEC | Copies data/attributes/times and security DACL |
| /Z /B /ZB | Restartable, backup mode, fallback to backup mode; backup privileges intentionally bypass ordinary ACL checks, use only authorized backup work |
| /R:n /W:n | Limit retry count and wait seconds; defaults can be very large |
| /MT:n | Parallel transfers; balance load |
| /XJ /SL | Exclude junctions / copy symbolic link instead of target where appropriate; assess all reparse points |
| /MAX:n /MIN:n /MAXAGE /MINAGE | Select by size/age constraints |
| /XF /XD | Exclude file or directory patterns |
| /LOG:<file> /TEE /NP | Save output, also console, suppress progress |
| /MIR /PURGE | Remove destination extras; data-loss risk, not a versioned backup |
| /MOV /MOVE | Remove source after copy; don't use for backup |

Lab uses two fresh directories on R:; this verifies mechanics, **not independent recovery**. Avoid copying the sparse file if the destination's sparse behavior is unknown. No production tree, no /MIR.

```powershell
$src = Join-Path $lab 'source'
$dst = Join-Path $lab 'copy'
New-Item -ItemType Directory -Path $src,$dst -ErrorAction Stop | Out-Null
Copy-Item -LiteralPath $small -Destination (Join-Path $src 'proof.txt') -ErrorAction Stop
& robocopy.exe $src $dst '*.txt' /E /COPY:DAT /DCOPY:DAT /XJ /R:1 /W:1 /L
if ($LASTEXITCODE -ge 8) { throw "Preview failed: $LASTEXITCODE" }
& robocopy.exe $src $dst '*.txt' /E /COPY:DAT /DCOPY:DAT /XJ /R:1 /W:1 /NP
$rc = $LASTEXITCODE
if ($rc -ge 8) { throw "Copy has failures: $rc" }
$h1 = (Get-FileHash -LiteralPath (Join-Path $src 'proof.txt')).Hash
$h2 = (Get-FileHash -LiteralPath (Join-Path $dst 'proof.txt')).Hash
if ($h1 -ne $h2) { throw 'Copied file mismatch' }
Get-Acl -LiteralPath (Join-Path $dst 'proof.txt') | Select-Object Owner,AccessToString
```

0 means no file copied/no failure, 1 commonly indicates copied, flags 2 and 4 indicate extra/mismatched conditions; 8 or above indicates at least one failure. Confirm the summary and check expected files, not simply exit code zero. File data hash and ACL verification are separate. Copying within same disk is not recovery if the disk dies. [Robocopy](https://learn.microsoft.com/en-us/windows-server/administration/windows-commands/robocopy/).

## 6. The USN journal, NTFS log, VSS and Security are different

```mermaid
flowchart LR
    A["File operation"] --> B["NTFS $LogFile: crash consistency"]
    A --> C["USN change journal: changed object and reason"]
    A --> D["Security provider: only audited operation"]
    A --> E["File timestamps and metadata"]
    F["VSS request at a point in time"] --> G["Snapshot view"]
    D --> H["Security.evtx and collector"]
```

USN [update sequence number] is a change-journal position, not the MFT sequence number. Journal records can include file reference, parent reference, reason flags (data overwrite/extend/truncate, file create/delete, rename old/new name, basic info, security change, close), timestamp and filename. Some reasons accumulate before a close, and a path is reconstructed using parent references. It is a rolling history with a journal ID, FirstUsn, NextUsn and size settings. A reader keeps journal ID and offset; if the ID changes or recorded cursor is older than retained records, it must reconcile from a new scan. It is not a copy of every file version, nor a log of all reads, usernames or process names.

### 6.1 Read-only journal experiment

```powershell
fsutil.exe usn queryjournal R:
fsutil.exe usn readdata $small
Add-Content -LiteralPath $small -Value 'journal marker'
fsutil.exe usn readdata $small
fsutil.exe usn queryjournal R:
```

If there is no journal, do not create one on production just to read it. On a disposable existing journal, use locally documented fsutil usn readjournal syntax or an approved bounded parser and record only your marker path; do not dump a large OS-volume journal. Compare reason flags and before/after NextUsn; background activity means unrelated records can intervene. readdata shows the file's current USN information, not all changes. A full historical read needs correct journal identifier/cursor and support for installed record versions. See [fsutil usn](https://learn.microsoft.com/en-us/windows-server/administration/windows-commands/fsutil-usn) and [READ_USN_JOURNAL_DATA](https://learn.microsoft.com/en-us/windows/win32/api/winioctl/ns-winioctl-read_usn_journal_data_v1).

### 6.2 Which source answers which question?

| Question | Evidence | Limitation |
|---|---|---|
| Did NTFS recover a consistent volume after crash? | NTFS metadata log, filesystem health and events | Not proof of latest content durability |
| Was a file renamed or modified? | USN reason/file reference + relevant metadata | Wrap, reuse and missing path context |
| Which process requested or used a right? | Security 4656/4663 with SACL; Procmon trace | Auditing and tracing must be active/scope matched |
| What content existed at 10:00? | Retained snapshot/independent backup, authorized acquisition | Snapshot retention and backing failure |
| Did a person read the file? | Audited operation actor/process, corroborating session/app evidence | A program on behalf of an account doesn't prove a human viewed bytes |
| What was collected centrally? | WEF/agent/SIEM raw event | Collection delay, filtering and retention |

## 7. Permissions and audit: what Windows checks

A security descriptor stores owner, group, DACL (authorization) and SACL (audit selection). Inherited ACEs [access control entries] depend on container/object inheritance flags; folder inheritance does not grant all rights on every descendant automatically if child inheritance is protected. File rights (ReadData, WriteData/AppendData, ExecuteFile, Delete, ReadPermissions, ChangePermissions, TakeOwnership) map differently for files and directories. Traverse/execute isn't list/read. Delete may be allowed by file Delete or parent DeleteChild; a read-only Windows attribute is separate. See [Accounts Chapter 04](../../accounts/docs/accounts-complete.md#6-security-descriptors-acls-and-access-checks) for ownership, DACL, token and effective access, and [08.05](smb-file-services.md) for the second SMB layer.

```powershell
whoami.exe /user
whoami.exe /groups
whoami.exe /priv
Get-Acl -LiteralPath $small | Format-List Owner,Group,AccessToString,Sddl
(Get-Acl -LiteralPath $small).Access |
    Select-Object IdentityReference,FileSystemRights,AccessControlType,IsInherited,InheritanceFlags,PropagationFlags
icacls.exe $small
```

Use SID-aware tools for localized names; verify effective access in a new low-privilege session, not only in elevated administrator token. The Security log **is not** the NTFS $LogFile or USN journal.

### 7.1 File-system event mapping

See [17.02 Audit policy reference](../../logging/docs/audit-policy-reference.md) for every category and outcome. These IDs belong to Microsoft-Windows-Security-Auditing in Security on the **computer storing the filesystem**, and matching SACL conditions matter.

| Event | Policy | Interpretation |
|---|---|---|
| 4656 S/F | Object Access → File System | Requested object handle/access; failure can indicate denied request |
| 4663 S | File System | Audited right used; check AccessMask, ObjectType, ObjectName |
| 4660 S | File System, matching Delete audit | Object actually deleted; event lacks file name; join handle within context |
| 4658 S | File System plus Handle Manipulation success | Handle closed |
| 4664 S | File System | Hard link attempted, relevant audit conditions |
| 4670 S | File System matching Write DAC/Write Owner audit condition | Permissions changed, not SACL change |
| 4907 S | Policy Change → Audit Policy Change | Object audit settings changed where applicable |
| 4719 S | Audit Policy Change | System audit policy changed |
| 6416 S | Detailed Tracking → Plug and Play Events | New external device recognized, not proof of transferred file |

Useful access mask bits (file vs directory semantics vary): 0x1 ReadData/ListDirectory, 0x2 WriteData/AddFile, 0x4 AppendData/AddSubdirectory, 0x20 Execute/Traverse, 0x10000 Delete, 0x40000 WriteDac, 0x80000 WriteOwner. Masks are bitfields, so a record can describe multiple rights. Use raw provider XML, not language-dependent message substring alone. A 4663 with DELETE can also appear for rename; correlate 4660, path and observed operation. Do not treat 4656 success as proof of actual file reads.

### 7.2 Lab: enable only needed policy, add a narrow SACL, generate and inspect evidence

Use an isolated standalone disposable VM and the new $lab directory with no other legitimate policy changes occurring. Admin rights and SeSecurityPrivilege [manage auditing and security log] are required to read/write the SACL. If a baseline or GPO manages policies, do not bypass it. This lab uses a single newly created file and current user SID; it does not add permissive access to other users. Save policy first and never clear logs. On non-English Windows derive subcategory GUID via auditpol /list /subcategory:* /v. Back up audit policy outside the audited file.

```powershell
$test = Join-Path $lab 'audited.txt'
Set-Content -LiteralPath $test -Value 'before audit' -ErrorAction Stop
$backup = Join-Path $env:TEMP ('audit-before-ntfs-' + [guid]::NewGuid() + '.csv')
& auditpol.exe /backup "/file:$backup"
if ($LASTEXITCODE -ne 0 -or -not (Test-Path -LiteralPath $backup)) { throw 'No policy backup' }
$oldAcl = Get-Acl -LiteralPath $test -Audit -ErrorAction Stop
$sid = [Security.Principal.WindowsIdentity]::GetCurrent().User
try {
    & auditpol.exe /set '/subcategory:File System' /success:enable
    if ($LASTEXITCODE -ne 0) { throw 'Audit policy change failed' }
    & auditpol.exe /get '/subcategory:File System'
    $acl = Get-Acl -LiteralPath $test -Audit -ErrorAction Stop
    $rule = [System.Security.AccessControl.FileSystemAuditRule]::new(
        $sid, [Security.AccessControl.FileSystemRights]'ReadData,WriteData,AppendData',
        [Security.AccessControl.AuditFlags]::Success
    )
    $acl.AddAuditRule($rule)
    Set-Acl -LiteralPath $test -AclObject $acl -ErrorAction Stop
    (Get-Acl -LiteralPath $test -Audit -ErrorAction Stop).Audit
    $start = Get-Date
    Get-Content -LiteralPath $test
    Add-Content -LiteralPath $test -Value 'audited operation'
    Start-Sleep -Seconds 2

    Get-WinEvent -FilterHashtable @{
        LogName='Security'; ProviderName='Microsoft-Windows-Security-Auditing'
        Id=4656,4663; StartTime=$start
    } -ErrorAction SilentlyContinue | ForEach-Object {
        [xml]$xml = $_.ToXml()
        $fields = @{}
        foreach ($field in $xml.Event.EventData.Data) {
            $fields[[string]$field.Name] = [string]$field.'#text'
        }
        if ($fields.ObjectName -ieq $test -and $fields.ObjectType -eq 'File') {
            [pscustomobject]@{
                Time=$_.TimeCreated; RecordId=$_.RecordId; Id=$_.Id
                Account=$fields.SubjectUserName; Object=$fields.ObjectName
                Mask=$fields.AccessMask; Process=$fields.ProcessName
                Handle=$fields.HandleId; LogonId=$fields.SubjectLogonId
            }
        }
    }
} finally {
    try { Set-Acl -LiteralPath $test -AclObject $oldAcl -ErrorAction Stop }
    finally {
        & auditpol.exe /restore "/file:$backup"
        if ($LASTEXITCODE -ne 0) { Write-Warning "Restore failed; preserve $backup" }
        & auditpol.exe /get '/subcategory:File System'
    }
}
```

Before relying on result, inspect restored SACL and effective policy against saved baseline. If $oldAcl read failed before applying anything, keep backup and stop; if restore failed, retain file/backup and manually restore on isolated VM. Expected at least one matching 4663 for a used audited read/write right, depending on exact access requested and local policy; verify raw XML and actual result. On builds that render ObjectName in different path form (device path, different casing), inspect recent events before filtering; don't assume missing based on a path string. Negative control: do the same operation after restoring SACL and policy; a matching record may still exist if a global/inherited audit policy was already enabled. This test doesn't establish File Share, Sysmon, USN or forwarding.

## 8. Troubleshooting and evidence preservation

| Symptom | Test first | Avoid |
|---|---|---|
| File length bigger than disk usage | Stream list, sparse flag, allocated ranges, compression/dedup | Summing filenames and treating as physical bytes |
| Access denied | whoami, DACL and share access, resolved target and effective rights | Taking ownership or granting Everyone Full Control |
| File in use | Inspect process/handle via Resource Monitor/Process Explorer; on remote server Get-SmbOpenFile | Killing unknown process or force close |
| File missing but directory appears | Hidden/system attributes, correct mapped path, local/remote view, reparse points | Recursively deleting/recreating folders |
| No change journal record | Journal ID, FirstUsn, cursor/version, record coalescing | Deleting journal or turning fsutil behavior off |
| No Security audit | Correct host, subcategory, SACL, rights/outcome, log retention | Enabling success/failure for entire volume indiscriminately |
| Unexpected file write delay | Performance counters, System/NTFS events, cache/disk path | Running repair before protecting data |
| File corruption | Read-only observation and independent backup, supported volume repair plan | Raw disk edits or assuming USN contains original bytes |

Only remove lab-owned ordinary files you've enumerated after audit rollback; preserve actual captured output externally. Do not recursively delete any reparse point/mount or unknown target. If you own the disposable VM, discarding it after saving test evidence is simpler. Follow [forensics](../../forensics/docs/forensics-complete.md) for evidence preservation and [recovery](../../recovery/docs/recovery-complete.md) for actual recovery procedures.

## 9. Self-check

1. Why can two hard links have different names yet the same file identity?
2. How do resident data, sparse allocation and named streams affect a Length-based usage report?
3. What differs between $LogFile, USN, Security audit and VSS?
4. What does 4656 prove? What extra evidence does 4663 provide?
5. How do you safely preview a recursive copy and verify that it succeeded?
6. Why might a 4663 event be missing even though File System success is enabled?

Answers: same MFT-backed file; Length doesn't identify actual allocation/streams/duplicate references; recovery metadata vs changes vs actor/right audit vs snapshot; request vs audited right used; Robocopy /L, exit status and hashes/metadata; matching SACL/right/host/outcome or retention missing.

[Next: SMB, FSRM and file-service permission flow →](smb-file-services.md)

## References

- [Master file table](https://learn.microsoft.com/en-us/windows/win32/fileio/master-file-table) · [Files and clusters](https://learn.microsoft.com/en-us/windows/win32/fileio/files-and-clusters)
- [fsutil command families](https://learn.microsoft.com/en-us/windows-server/administration/windows-commands/fsutil) · [sparse files](https://learn.microsoft.com/en-us/windows-server/administration/windows-commands/fsutil-sparse) · [hard links](https://learn.microsoft.com/en-us/windows-server/administration/windows-commands/fsutil-hardlink)
- [USN change journal](https://learn.microsoft.com/en-us/windows-server/administration/windows-commands/fsutil-usn) · [change journal records](https://learn.microsoft.com/en-us/windows/win32/fileio/change-journal-records)
- [ReFS overview](https://learn.microsoft.com/en-us/windows-server/storage/refs/refs-overview)
- [Robocopy](https://learn.microsoft.com/en-us/windows-server/administration/windows-commands/robocopy)
- [Audit File System](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/audit-file-system) · [4656](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/event-4656) · [4663](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/event-4663) · [4660](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/event-4660) · [4670](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/event-4670)
