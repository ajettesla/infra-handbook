# Windows installation, imaging, Sysprep and deployment

**Chapter 01 · Further study 01.01 — Installation and Windows basics**

[Main lesson](01-server-basics.md) · [Course map](../../overview/docs/overview-complete.md#reading-order) · [Next further study →](windows-packaging-servicing.md)

For hands-on command practice, see [Chapter 03 — DiskPart and Storage module command practice](../../powershell/docs/powershell-complete.md#81-disks-partitions-volumes-and-space).

**Implementation project** · Windows Server 2022/2025 and supported Windows client where noted · new disposable UEFI VMs · expanded depth review 28 December 2026 · live test pending

Read [server basics](01-server-basics.md), [boot internals](../../internals/docs/internals-complete.md) and [Hyper-V](../../server-roles/docs/hyper-v.md).

## 1. Installation architecture and media

**Installation media to first operational boot.**

```mermaid
flowchart TD
    U["UEFI firmware"] --> E["EFI boot manager"]
    E --> W["WinPE or Setup from boot.wim"]
    W --> T["Select approved image and target disk"]
    I["install.wim or install.esd"] --> T
    T --> A["Apply Windows files"]
    A --> B["Boot files and BCD"]
    B --> F["First boot: specialize and OOBE"]
    F --> O["Drivers, updates, identity, roles and apps"]
    O --> V["Verify boot, recovery and workload"]
```

ISO is bootable distribution media; boot.wim contains Windows PE/Setup images, install.wim or install.esd contains one or multiple OS image indexes. WIM is file-based and can store editions/indexes; VHDX is a virtual block disk and is not equivalent to WIM. WinPE is minimal temporary environment for installation/recovery, not general-purpose licensed desktop. Windows RE is recovery environment. UEFI normally uses GPT disk, EFI System Partition (FAT32), Microsoft Reserved partition, Windows NTFS and recovery partition as appropriate for build. BIOS/MBR legacy differs. Do not copy a partition layout from a different architecture without checking official deployment design.

Server Core versus Desktop Experience is an installation choice; modern server versions generally do not support conversion by adding graphical shell later. Match media product, edition, architecture, language, licensing and supported deployment target. Use valid license/evaluation according to terms. Record source hash, build, install option, image index, update level, recovery plan. Do not put product key, password or domain join secret in Git.

### 1.1 Understand the image, partition and boot artifacts

| Artifact | Format | What it contains | What it does not contain |
|---|---|---|---|
| ISO | Optical media filesystem | Setup program, boot files, image files and support files | Running installed OS |
| boot.wim | Windows Imaging Format | One or more bootable Windows PE/Setup environments | Complete target OS automatically |
| install.wim | WIM with indexed file trees | Deployable Windows partitions/editions; file resources can be shared within WIM | Entire physical disk layout |
| install.esd | Highly compressed deployment image | Deployable indexes; supported operations differ from WIM | A writable general-purpose mount |
| VHD/VHDX | Virtual hard disk | Block-level disk content, potentially partitions and filesystems | Automatically generalized Windows installation |
| FFU | Full Flash Update image | Disk-level deployment image with layout | Ordinary file-based WIM equivalent |
| WinRE.wim | Recovery image | Recovery environment and tools | Normal full OS install |

File-based imaging preserves file tree and associated supported metadata; different image indexes can reference common resources inside a WIM. Capture a Windows partition with WIM and separately arrange EFI/MSR/recovery partitions; an FFU deployment has different scope and disk requirements. A virtual disk snapshot is not an independent deployable image unless its backing chain and supported workflow are preserved.

### 1.2 UEFI/GPT layout explained from disk to boot loader

```mermaid
flowchart LR
    A["UEFI firmware"] --> B["ESP FAT32: EFI boot manager"]
    B --> C["BCD: boot selection"]
    C --> D["Windows loader on OS partition"]
    D --> E["Kernel and boot drivers"]
    E --> F["User-mode startup"]
    C -.-> G["Configured Windows RE recovery environment"]
```

A GPT disk has a protective MBR, GPT header and partition entries with redundant GPT metadata at the end of disk. Each partition has a type GUID and its own boundaries. EFI firmware reads the ESP, while Windows loads from a separate NTFS partition. The MSR is reserved space with no normal filesystem. Windows RE occupies a recovery partition where configured; a recovery partition is not itself a full backup. Use [Microsoft's UEFI/GPT layout](https://learn.microsoft.com/en-us/windows-hardware/manufacture/desktop/configure-uefigpt-based-hard-drive-partitions) for actual sizes, offsets, partition types and recovery requirements appropriate to your release rather than copying a decade-old layout.

| DiskPart concept | Example | Explanation |
|---|---|---|
| list disks | `list disk` | Display visible devices and GPT indication |
| focus | `select disk N` / `detail disk` | Select object by number then verify identity; selection is not formatting |
| initialize/partition | `convert gpt`, `create partition efi`, `create partition msr`, `create partition primary` | Writes partition metadata; use only on verified new disposable target |
| format | `format fs=fat32 quick` / `format fs=ntfs quick` | Writes filesystem structures to selected partition; destroys previous filesystem data access |
| mount | `assign letter=S` | Assign temporary access path; not a format |
| recovery type and attributes | Use official layout script for target release | GUID plus GPT attributes identify/protect recovery partition |
| destructive reset | `clean` / `clean all` | Remove partition metadata or zero blocks; never use on unidentified disk |

The next manual build lets Setup create the partition layout. In [section 7](#7-apply-to-a-new-empty-uefi-target) an explicitly isolated target is used for custom partition placement and image application. See [storage](../../storage/docs/storage-complete.md) for partition and volume internals.

## 2. Manual first build

Use a fresh Hyper-V Gen 2 or supported VM, new virtual disk, trusted official ISO and isolated network. Verify SHA256 against official distribution record when available. Start ISO > language/time/keyboard > edition (Core or Desktop Experience) > Custom install > select only unallocated dedicated virtual disk. Never delete partitions on real system because an example says so. Setup creates required partitions. After first boot set strong unique local Administrator credential through secure UI, configure name/time/network as appropriate, keep console. Install approved updates/drivers, verify licensing status and required features, record changes.

```powershell
Get-ComputerInfo | Select WindowsProductName,WindowsVersion,OsBuildNumber,OsArchitecture
Get-Disk | Format-Table Number,FriendlyName,PartitionStyle,Size,IsBoot,IsSystem
Get-Partition | Format-Table DiskNumber,PartitionNumber,DriveLetter,Type,Size
Get-Volume | Format-Table DriveLetter,FileSystemLabel,FileSystem,Size
bcdedit /enum
reagentc /info
Get-WindowsFeature | Where-Object Installed
```

On client use Get-WindowsOptionalFeature -Online instead of ServerManager module. bcdedit /enum is read-only inspection; do not change BCD without recovery plan. Console Setup logs include X:\Windows\Panther while running WinPE, local Panther after setup, setupact.log/setuperr.log and SetupAPI driver log; exact paths depend phase. See [driver diagnostics](../../internals/docs/kernel-drivers-memory.md).

### 2.1 Read Setup logs in the correct phase

Setup is a multi-phase process. If Setup is running from WinPE, `X:` is commonly its temporary RAM disk and not the target OS. Find the log for the current phase; after a reboot earlier transient logs may no longer be available unless copied. Typical locations (exact location depends on setup scenario):

| Phase | Evidence to inspect |
|---|---|
| WinPE / early setup | `X:\Windows\Panther` when present; `$Windows.~BT\Sources\Panther` on working volume as applicable |
| Applied OS / configuration | `%SystemRoot%\Panther\setupact.log` and `setuperr.log` |
| Device installation | `%SystemRoot%\INF\setupapi.dev.log` |
| Answer-file processing | Panther setup logs and cached answer file; sensitive |
| Sysprep | `%SystemRoot%\System32\Sysprep\Panther` |
| In-place upgrade rollback | Setup-specific Panther/Rollback paths under `$Windows.~BT\Sources` |

On the running Windows lab after a successful installation:

```powershell
$panther = Join-Path $env:SystemRoot 'Panther'
Get-ChildItem $panther -Filter '*.log' -ErrorAction SilentlyContinue |
    Select-Object Name, Length, LastWriteTime
Get-Content (Join-Path $panther 'setupact.log') -Tail 40 -ErrorAction SilentlyContinue
Get-Content (Join-Path $panther 'setuperr.log') -Tail 40 -ErrorAction SilentlyContinue
```

This reads recent lines, not every failure. Search a confirmed error code and its preceding phase/context. An empty error log does not prove Setup completed; the installed OS build, boot, recovery and application tests do. Panther files can include configuration/account information; preserve approved evidence privately, not in source control.

## 3. Image discovery, ADK and WinPE

On technician Windows machine install version-compatible Windows ADK Deployment Tools and matching separate WinPE add-on (verify current compatibility for target release). Use Windows System Image Manager (WSIM) to create and validate answer files against exact image/index. Deployment and Imaging Tools Environment is an elevated tool shell. Official signed packages only; do not download custom preactivated media.

```cmd
dism /Get-WimInfo /WimFile:D:\sources\install.wim
dism /Get-WimInfo /WimFile:D:\sources\install.wim /Index:1
```

If media has install.esd, use actual filename and supported read/export workflow; index 1 is example only, never assume edition. Make a separate copy for customization. In Deployment and Imaging Tools Environment, create a new WinPE working folder and ISO:

```cmd
copype amd64 C:\LabWinPE
MakeWinPEMedia /ISO C:\LabWinPE C:\LabWinPE.iso
```

Use architecture matching target. ISO creation avoids wiping removable media. Verify WinPE boots a fresh VM with storage/network drivers; add only signed required WinPE drivers through supported DISM image mount/servicing, not whole OS driver forest. WinPE drive letters are temporary and can differ from installed Windows. Identify volumes each boot.

### 3.1 DISM image management is different from servicing

DISM [Deployment Image Servicing and Management] is a native tool plus supporting interfaces. It can read image metadata, mount an image to a directory, service selected packages and write image files. Image management (capture/apply/mount/export) and OS servicing (packages/features/capabilities) have distinct command grammar. The latter is taught in [01.02 Servicing](windows-packaging-servicing.md).

```powershell
Get-Command dism.exe
dism.exe /?
dism.exe /Get-ImageInfo /?
dism.exe /Mount-Image /?
dism.exe /Capture-Image /?
dism.exe /Apply-Image /?
Get-Command -Module Dism
```

In Command Prompt a parameter is `/Name:value`. PowerShell's DISM module uses separate cmdlets with named parameters and returns objects. Use compatible host tooling; running a very old DISM against a newer image may fail.

| Image operation | Meaning | PowerShell equivalent where supported |
|---|---|---|
| `/Get-ImageInfo /ImageFile:...` | List indexes or details with `/Index:n`/`/Name:name` | `Get-WindowsImage -ImagePath path` |
| `/Mount-Image /ImageFile:... /Index:n /MountDir:path` | Expose selected image in an empty directory | `Mount-WindowsImage` |
| `/ReadOnly` on mount | Prevent editing image contents | `-ReadOnly` |
| `/Get-MountedImageInfo` | Show active mount paths and status | `Get-WindowsImage -Mounted` |
| `/Commit-Image /MountDir:path` | Save changes without unmounting | `Save-WindowsImage` |
| `/Unmount-Image ... /Commit` or `/Discard` | Save or discard mount changes and detach | `Dismount-WindowsImage -Save/-Discard` |
| `/Export-Image /SourceImageFile:... /SourceIndex:n /DestinationImageFile:...` | Copy selected index/resources to another WIM/ESD where supported | `Export-WindowsImage` |
| `/Capture-Image /CaptureDir:...` | Create image from directory tree | `New-WindowsImage` |
| `/Append-Image` | Add index to existing WIM | `Add-WindowsImage` |
| `/Apply-Image /ApplyDir:...` | Expand image onto target directory/partition | `Expand-WindowsImage` |
| `/Split-Image /SWMFile:... /FileSize:...` | Split WIM for size-limited transport | `Split-WindowsImage` |
| `/Delete-Image` | Remove image index; destructive to WIM | `Remove-WindowsImage` |

Never use Delete-Image on original media or an archive. If a mount fails, inspect mounted images and exact error. Cleanup/remount operations may affect existing mounts; do not run global cleanup on a host with active deployment work.

### 3.2 Read an actual image index and mount read-only

On an elevated technician workstation or VM, confirm the ISO is D: in this example and that `install.wim` exists. Copy it to a newly created lab directory for any later write experiment.

```powershell
$media = 'D:\sources\install.wim'
Get-Item -LiteralPath $media
Get-FileHash -LiteralPath $media -Algorithm SHA256
Get-WindowsImage -ImagePath $media |
    Select-Object ImageIndex, ImageName, ImageDescription, ImageSize
```

Illustrative output (the actual index depends on media):

```text
ImageIndex ImageName
---------- ---------
1          Windows Server Standard
2          Windows Server Standard (Desktop Experience)
```

Choose the actual required index based on displayed names, architecture and build. `ImageSize` is size of the image content, not necessarily bytes of the compressed ISO. Verify detail using `Get-WindowsImage -ImagePath $media -Index 2` (replace 2). Then inspect the selected WIM with a read-only mount on a new writable location with space. Do not reuse an existing mounted directory.

```powershell
$index = 2 # change to the index identified above
$lab = Join-Path $env:TEMP ('HBImage-' + [guid]::NewGuid().ToString('N'))
$mount = Join-Path $lab 'Mount'
New-Item -ItemType Directory -Path $mount | Out-Null
$copy = Join-Path $lab 'inspection.wim'
Copy-Item -LiteralPath $media -Destination $copy
(Get-Item -LiteralPath $copy).IsReadOnly = $false
Mount-WindowsImage -ImagePath $copy -Index $index -Path $mount -ReadOnly -ErrorAction Stop
try {
    Get-WindowsImage -Mounted | Format-List *
    Get-ChildItem -LiteralPath $mount
    Test-Path (Join-Path $mount 'Windows\System32')
} finally {
    Dismount-WindowsImage -Path $mount -Discard -ErrorAction Stop
}
Get-WindowsImage -Mounted
```

Proves that the identified image's file tree was exposed for inspection, not that it boots. Verify that your mount is no longer reported and archive the hash if needed. Remove only the dedicated lab folder after unmount has succeeded, or keep the copy for the separate servicing project. Do not delete a live mount.

### 3.3 WinPE environment and boot media

ADK [Assessment and Deployment Kit] includes Windows deployment tools; compatible WinPE is a separate add-on. WSIM is an answer-file authoring tool. `copype` builds a working directory; `MakeWinPEMedia` creates bootable media from it. WinPE boots into a temporary environment with limited APIs/services; scripts should not assume there is a user profile, full PowerShell, or every networking/storage cmdlet.

After `copype amd64 C:\LabWinPE`, inspect the working directory:

```text
C:\LabWinPE\
  Media\
    sources\boot.wim
    ... EFI/boot support files ...
  Mount\
```

The initial boot image is copied into Media's boot.wim. Use a **matching** ADK/WinPE architecture and build, create only an ISO for the disposable VM using `MakeWinPEMedia /ISO`; `/UFD` writes/reformats removable media and is not used here. `MakeWinPEMedia /?` shows version-specific options. If the guest cannot see a disk in WinPE, it probably lacks a required storage driver or the VM disk attachment is wrong; verify the attachment before adding drivers.

From WinPE Command Prompt:

```cmd
wpeinit
ipconfig /all
diskpart
list disk
list volume
exit
```

`wpeinit` initializes Plug and Play, network support and supported answer settings and writes its initialization log (commonly `%SystemRoot%\System32\wpeinit.log`). It may already have run from Startnet.cmd; inspect output rather than assuming it must run again. `drvload path.inf` can load an approved compatible driver into the running WinPE session. Adding the driver persistently to a copied boot.wim uses offline DISM servicing and requires commit/unmount. A WinPE driver is not necessarily the same package as the installed Windows driver. See [kernel and drivers](../../internals/docs/kernel-drivers-memory.md).

## 4. Unattended setup: what answer file controls

Answer file XML is processed in configuration passes, not one script fired at every boot.

| Pass | Examples |
|---|---|
| windowsPE | Setup language, image selection and disk configuration |
| offlineServicing | Packages applied to offline Windows |
| specialize | Machine-specific settings after generalize |
| auditSystem / auditUser | Reference image customization |
| oobeSystem | First-run settings for installed image |
| generalize | Settings processed during Sysprep generalization |

WSIM workflow: File > Select Windows Image > approved install.wim/index; create catalog using compatible tools/permissions; File > New Answer File; add appropriate component for pass and architecture; edit only required supported settings; Tools > Validate Answer File. Never copy indefinite automatic disk wipe or plaintext AutoLogon/domain join credentials. Example minimal specialize computer name setting for amd64 image (validate in WSIM against actual build; not a full unattended deployment):

```xml
<?xml version="1.0" encoding="utf-8"?>
<unattend xmlns="urn:schemas-microsoft-com:unattend">
  <settings pass="specialize">
    <component name="Microsoft-Windows-Shell-Setup"
      processorArchitecture="amd64"
      publicKeyToken="31bf3856ad364e35"
      language="neutral" versionScope="nonSxS">
      <ComputerName>HBDEPLOY01</ComputerName>
    </component>
  </settings>
</unattend>
```

Save as C:\LabDeployment\LabUnattend.xml. This static name is only for one isolated target; generate unique approved names for fleet. Use Setup /unattend:path with supported media (or use Sysprep /unattend for matching pass); Windows Setup also searches documented answer-file locations with precedence, e.g. AutoUnattend.xml on removable media, cached Panther file. Avoid two conflicting answer files. Use secure post-setup provisioning for credentials and domain join. Inspect Panther setup logs and realized settings, not just absence of prompt. File may be cached on target; do not include sensitive data and protect retained XML.

### 4.1 Execution order, configuration passes and file precedence

```mermaid
flowchart TD
    A["Setup boots WinPE"] --> B["windowsPE: choose image and target"]
    B --> C["offlineServicing: edit offline image"]
    C --> D{"Reference or deployment?"}
    D -->|Reference customization| E["auditSystem and auditUser"]
    E --> F["Sysprep generalize"]
    F --> G["Capture and apply to target"]
    D -->|Direct installation| H["specialize"]
    G --> H
    H --> I["oobeSystem and first-use configuration"]
```

This is a simplified sequence for the workflows in this chapter, not a promise that every setup pass runs on every boot. `generalize` runs when Sysprep generalizes, and `auditSystem/auditUser` run when booting audit mode. An ordinary clean setup can go directly to specialize/OOBE.

A configuration component is identified by its name, architecture and schema. XML being well-formed only means its grammar is valid; it may still be incompatible with the selected Windows image. Validate with Windows SIM. An answer file with two components for the same pass may cause conflicting or unsupported settings; avoid mixed snippets from unrelated builds.

Setup searches known answer-file locations at the start of each pass. Explicit `/unattend:path`, the configured registry pointer `HKLM\System\Setup\UnattendFile` and documented cached Panther/installation media locations have defined precedence. Setup caches the selected answer file to its working Panther directory, then to the installed Windows Panther directory. The highest applicable file is used; merely editing the USB copy might not override an already cached answer. Use [the exact search order](https://learn.microsoft.com/en-us/windows-hardware/manufacture/desktop/windows-setup-automation-overview) for the target build and inspect the log to determine the actual file consumed. Do not manually edit the setup registry pointer just to force a file.

| Setup command option (reference) | What it selects |
|---|---|
| `setup.exe /?` | Supported syntax by version/context |
| `/unattend:path` | Apply the validated answer file in a supported setup invocation |
| `/imageindex n` | Select a specific image index for supported Setup contexts |
| `/installfrom path` | Alternative supported source image location |
| `/auto upgrade` | In-place upgrade workflow with distinct prerequisites; not a WinPE bare-metal command |
| `/dynamicupdate` | Setup dynamic update behavior where supported; verify release/options and approved update source |

Do not copy installation/upgrade flags between booted WinPE and running Windows without reading the version's Setup command-line support table. Keep credentials out of answer files; WSIM hiding a password does not make it a secure secret store.

For the simple XML in section 4, deploy one dedicated target with intended name `HBDEPLOY01`. Check the actual hostname after specialize, then verify Panther evidence. For repeatable image preparation, keep a template with environment-specific values populated before validation; maintain the source and test results privately. The local hostname does not establish domain membership.

## 5. Reference image / audit mode / Sysprep

**Generalize, capture and deploy to a new target.**

```mermaid
flowchart TD
    R["Clean workgroup reference VM"] --> A["Approved customization and updates"]
    A --> G["Sysprep generalize and shut down"]
    G --> W["Boot reference into WinPE"]
    W --> C["Capture Windows partition to separate WIM"]
    C --> V["Verify image index and hash"]
    V --> T["Apply to independently verified new target"]
    T --> B["Create boot environment and boot"]
    B --> S["Specialize and validate unique identity"]
```

Reference build is a clean Windows installation prepared for imaging. It must not be a domain controller, joined production server or host with user secrets. Some server roles/applications cannot be generalized; install those after deploying according to vendor guidance. Workgroup base, approved applications, supported package updates, no user data. Audit mode lets technician customize supported reference image before end-user setup; on applicable client OOBE, Ctrl+Shift+F3 enters audit mode, or use supported Sysprep /audit path. Server install/final setup differs; confirm correct workflow for selected edition.

Capture version/hashes of installed packages and driver choices; test role-free base. Verify no outstanding servicing/reboot and Sysprep restrictions ( Store apps user-specific/provisioned mismatch is common on client). Preserve pre-generalization reference backup if authorized. Generalization removes machine-specific identity information; do not use as fix for arbitrary application clone problem.

```cmd
%windir%\System32\Sysprep\Sysprep.exe /generalize /oobe /shutdown
```

Run only from dedicated reference VM when ready to capture. With validated answer file, optional /unattend:C:\LabDeployment\LabUnattend.xml (if correct for reference/deploy phases). Do not boot generalized reference back into normal Windows before capture; boot WinPE. Sysprep logs in %windir%\System32\Sysprep\Panther. If it fails, inspect setupact/setuperr and documented cause, do not delete registry state/rearm counters to bypass unsupported condition.

### 5.1 Sysprep options and machine identity lifecycle

Sysprep is an executable that orchestrates Windows setup preparation. It is not a disk-cloning tool: it changes setup state of the reference installation before capture. Generalization removes/reinitializes specified machine-specific state; it is not justification to copy a domain-joined server, private keys, application secrets or licensed workloads. The target still needs uniquely configured identity and application provisioning.

```cmd
%windir%\System32\Sysprep\Sysprep.exe /?
```

| Switch | Action |
|---|---|
| `/generalize` | Prepare installation for cloning to another supported computer |
| `/oobe` | Next normal boot enters first-use configuration path |
| `/audit` | Next boot enters audit mode for compatible reference customization |
| `/shutdown` | Power off on successful processing so image can be captured offline |
| `/reboot` | Reboot rather than power off; unsuitable when you intend immediate offline capture |
| `/quit` | Finish Sysprep without reboot/shutdown; still not a reason to continue normal use of a generalized reference |
| `/quiet` | Suppress UI; errors still require log review |
| `/unattend:path` | Use the validated answer file |

`/oobe` and `/audit` select different next-start behavior. Capture only after successful generalization and shutdown. The resulting WIM can be reused, but every target must go through its own specialize/configuration and security verification. If reference customization is still being tested, take an authorized clean snapshot before Sysprep. Recover the pre-generalization state or rebuild the reference if needed; never manipulate Sysprep state to circumvent product restrictions.

Check the actual Sysprep result and Panther logs. On the target verify hostname, local account access, build, hardware/driver state and domain state separately. A generalized image does not join Active Directory merely because its reference once knew a domain. Use [AD DS](../../active-directory/docs/active-directory-complete.md) for authorized join and [accounts](../../accounts/docs/accounts-complete.md) for the actual SID/token model.

## 6. Capture Windows partition from WinPE

Attach separate lab image storage (e.g. new second VHDX approved for WIM) and boot reference from WinPE ISO after Sysprep shutdown. Command Prompt in WinPE:

```cmd
diskpart
list disk
list volume
exit
```

Confirm actual Windows partition by directory containing Windows, Program Files, and System32; assume W: only after identification, and separate image destination E: with capacity and writable empty path. If letters differ substitute. Never save captured WIM inside partition being captured. Capture Windows partition (not EFI/recovery), keep partition layout instructions separately.

```cmd
dir W:\Windows\System32
dir E:\
md E:\Images
dism /Capture-Image /ImageFile:E:\Images\HB-Server.wim /CaptureDir:W:\ /Name:"HB Server base" /Description:"Generalized lab reference" /Compress:max /CheckIntegrity /Verify
dism /Get-WimInfo /WimFile:E:\Images\HB-Server.wim /Index:1
```

Inspect exit code, logs, image size and later compute SHA256 on technician host. Capture success is not a bootable complete system; WIM does not contain every separate partition. For special custom layouts capture all required components through supported procedure.

### 6.1 Capture and compression options explained

| Capture argument | Meaning |
|---|---|
| `/ImageFile:...` | Destination WIM path on separate writable storage |
| `/CaptureDir:...` | Root of the directory tree to capture, not disk number |
| `/Name:...` / `/Description:...` | Image metadata label; not OS activation or computer name |
| `/Compress:fast/max/none` | Compression choice; changes time/size, not target license/edition |
| `/CheckIntegrity` | Add/check WIM integrity information as supported |
| `/Verify` | Verify image processing according to DISM; not a boot test |
| `/ConfigFile:...` | Approved capture configuration with documented exclusions where needed |

Record image file digest, image index/name, capture date, OS build, reference configuration and official media identity. Do not include application data or keys in reference images. If capture writes a file successfully, independently deploy it to the empty target. A matching SHA256 hash verifies file identity against your trusted baseline, not the publisher's trust or operational readiness.

## 7. Apply to a new empty UEFI target

Use separate new disposable VM and disk, attach WinPE and image storage read-only where possible. Do not attach any production disk. Use the verified new-disk procedure in [section 7.1](#71-prepare-gpt-partitions-safely-alternative-to-setup-created-layout) or the official UEFI/GPT creation script for the target Windows release after reviewing exact disk identity; do not run a generic disk reset. On this fresh VM you can first let Windows Setup create normal target partitions using approved media, then shut down before commissioning, boot into WinPE and identify dedicated Windows partition; use official capture/apply layout with correct EFI/system/recovery partitions. Formatting/replacing Windows target is destructive; verify empty/disposable target and the correct volume separately from image disk. Assign temporary W: Windows and S: EFI through Diskpart selecting only verified volume (list volume, select volume N, detail volume, assign letter=S). Ensure W: is intended empty/formatted NTFS target, S: FAT32 EFI partition. If uncertain stop. Never format image media.

```cmd
dir E:\Images
dism /Get-WimInfo /WimFile:E:\Images\HB-Server.wim
dism /Apply-Image /ImageFile:E:\Images\HB-Server.wim /Index:1 /ApplyDir:W:\ /CheckIntegrity /Verify
bcdboot W:\Windows /s S: /f UEFI
```

DISM applies OS files; BCDBoot creates boot environment on chosen ESP. For a normal deployment with unambiguous system partition/firmware, Microsoft documents invoking BCDBoot without /s; the explicit /s example is for the selected deployment disk and has the UEFI firmware behavior explained in section 7.2. Check commands success, proper partition attributes and WinRE setup per official target layout; WinRE may need explicit supported registration. Detach WinPE, boot target, observe specialize/OOBE and unique credentials/name. Verify bcdedit, reagentc /info, device status, network, OS edition, patch status, application functionality and reboot. Do not clone a running joined machine or skip generalization. Join domain only after unique machine configuration and network/DNS checks. Preserve clean backup and handoff evidence.

### 7.1 Prepare GPT partitions safely (alternative to Setup-created layout)

Use a **new, empty, dedicated virtual disk attached to an otherwise empty target VM**. Attach WinPE ISO and separate WIM image storage; no other writable hard disk containing data. Use the Microsoft UEFI/GPT partitioning script for the target release, read it line by line, then adjust its disk selection and size values against actual disk inventory. The reference layout below explains the commands, and intentionally leaves sizing/number selection to the actual verified disk and official release-specific script.

```cmd
diskpart
list disk
select disk N
detail disk
list partition
exit
```

Replace N only after verifying target disk size/model and no existing partitions or data; if anything is uncertain, stop. DiskPart maintains focus, so every subsequent create/format operation affects the selected object. GPT initialization of a verified blank target is different from `clean`. There is no reason to run `clean` on a new unpartitioned disk.

In the official script, inspect these steps:

1. Initialize GPT (`convert gpt`).
2. Create the ESP (`create partition efi size=...`), format FAT32 and assign temporary S:.
3. Create the reserved partition (`create partition msr size=...`), using the supported size.
4. Create the Windows primary partition, format NTFS, assign W:, and leave room for recovery according to the layout.
5. Create the recovery partition, format as required, apply the documented recovery type GUID/attributes, use a temporary recovery letter if the official procedure needs one.
6. Verify layout with `list partition` and `list volume`; exit DiskPart.

The layout script is **destructive if used on the wrong disk**. On a new empty target, review all commands before execution, and run the steps individually if you cannot verify a script's disk focus. After setup, remove temporary letters only using the documented layout procedure, not by deleting partitions. Use the official [UEFI/GPT layout](https://learn.microsoft.com/en-us/windows-hardware/manufacture/desktop/configure-uefigpt-based-hard-drive-partitions) and [sample deployment scripts](https://learn.microsoft.com/en-us/windows-hardware/manufacture/desktop/capture-and-apply-windows-using-a-single-wim).

For a worked lab **only**, suppose the new virtual disk is 80 GiB, the ESP and recovery need no custom content beyond the inspected WinRE image, and S:, W:, R: are unused. Select the actual blank disk number with the preceding check. Do not reuse the image-source disk. These example sizes (512 MiB ESP, 16 MiB MSR, 2 GiB recovery) are not universal; verify recovery image size plus required servicing free space and the target release's requirements. Run the following inside the same DiskPart session **after** explicitly selecting and verifying that blank target.

```text
convert gpt
create partition efi size=512
format quick fs=fat32 label="System"
assign letter=S

create partition msr size=16

create partition primary
format quick fs=ntfs label="Windows"
assign letter=W
shrink desired=2048 minimum=2048

create partition primary
format quick fs=ntfs label="Recovery"
assign letter=R
set id=de94bba4-06d1-4d40-a16a-bfd50179d6ac
gpt attributes=0x8000000000000001

list partition
list volume
exit
```

**Expected layout (illustrative):** ESP FAT32, MSR with no filesystem, Windows NTFS, recovery NTFS immediately following Windows. The GUID marks the recovery type; attributes mark it required and prevent automatic assignment of a normal drive letter. If shrink or another step fails, stop and inspect `list partition`/`detail partition`; do not continue with shifted focus. Rollback a failed dedicated VM by rebuilding only its newly created target disk, not the source or an existing machine. Then run section 7's image apply and boot-file steps.

If the target's own supported `W:\Windows\System32\Recovery\Winre.wim` exists and R: is verified to be the new recovery partition with adequate space, follow the current supported recovery placement procedure. Example after image apply and BCDBoot, in WinPE (use target-compatible REAgentC and only the lab image):

```cmd
dir /a W:\Windows\System32\Recovery\Winre.wim
md R:\Recovery\WindowsRE
copy /y W:\Windows\System32\Recovery\Winre.wim R:\Recovery\WindowsRE\
W:\Windows\System32\reagentc.exe /setreimage /path R:\Recovery\WindowsRE /target W:\Windows
W:\Windows\System32\reagentc.exe /info /target W:\Windows
```

If the image is absent, do not substitute an unrelated WinRE WIM: use the supported procedure for that installation. After normal boot, use `reagentc /info`; enable WinRE only if not already enabled and the recovery image/location is validated. Remove only temporary assignments using the documented DiskPart procedure on verified partitions. Reboot/test from console. A registered recovery image is not a verified whole-machine restore.

### 7.2 BCDBoot, BCDEdit and REAgentC

Applying a WIM delivers Windows files. BCDBoot constructs boot files and BCD from the selected Windows directory. BCDEdit queries/edits a BCD store. REAgentC manages recovery environment registration/configuration. These tools are related but cannot substitute for each other.

| Tool and option | Meaning |
|---|---|
| `bcdboot W:\Windows` | Source Windows directory for boot environment files |
| `/s S:` | Explicit system partition; on UEFI this changes firmware entry behavior |
| `/f UEFI` | Write UEFI boot environment when supported (different from BIOS/ALL) |
| `/l en-us` | Boot environment locale |
| `bcdedit /enum all` | Enumerate entries in currently selected system store |
| `bcdedit /store S:\EFI\Microsoft\Boot\BCD /enum all` | Read explicitly selected offline BCD; only if file exists |
| `bcdedit /export path` | Export supported system BCD store to backup; not full recovery |
| `reagentc /info` | Show WinRE status and associated location on running OS |
| `reagentc /info /target W:\Windows` | Inspect offline installation where supported |
| `reagentc /setreimage /path ...` | Associate correct recovery environment location; a write |
| `reagentc /enable` / `/disable` | Changes recovery registration/state; not a default repair |

With explicit `/s` on UEFI, BCDBoot generally does not create a new NVRAM firmware boot entry and relies on the default firmware boot path; check the documented behavior and actual VM firmware boot order. If the target does not boot, distinguish missing boot files from missing firmware selection, wrong virtual disk/controller and OS loader failures. Do not modify Secure Boot settings as a generic remedy.

After the preceding BCDBoot operation, inspect the new BCD and actual EFI directory from WinPE. No edit is needed to inspect:

```cmd
dir S:\EFI\Microsoft\Boot
bcdedit /store S:\EFI\Microsoft\Boot\BCD /enum all
reagentc /info /target W:\Windows
```

If REAgentC reports no registered recovery environment, use the supported target-version recovery deployment instructions, copying the correct WinRE.wim into the prepared recovery partition when necessary and registering it through documented REAgentC options. After boot, verify status again and test the intended recovery route from the VM console. Do not disable recovery simply to hide a failed configuration. See [backup/recovery](../../recovery/docs/backup-bare-metal-forest.md).

## 8. Network and repeatable deployment

PXE boot uses DHCP/network discovery, boot infrastructure and approved image; boot environment then contacts content source and runs OS deployment workflow. WDS role availability and support for modern install-media boot.wim workflows differ by Windows version; check current documentation and feature availability. Do not assume WDS alone supports unattended end-to-end install of every modern OS. Use approved supported WinPE boot image and deployment solution; avoid obsolete toolchain recommendations. DHCP, PXE responder, TFTP/HTTP content and authentication require isolated test VLAN; unauthorized network boot responder can disrupt many hosts. No PXE setup on production subnet for lab.
   
Automation blueprint: authorized source -> immutable image/index hash -> validated answer file (no secrets) -> target inventory and explicit disk selection -> apply -> unique naming -> secure domain join by delegated operator -> servicing -> role/app configuration -> GPO/DSC -> health and evidence. Use versioned artifacts, canary VM, failure paths and rollback. For driver packages, offline DISM injection vs post-boot pnputil differ. For packages/updates read [servicing and packaging](windows-packaging-servicing.md).

### 8.1 PXE: what moves over the network?

```mermaid
sequenceDiagram
    participant C as New VM firmware
    participant D as DHCP service
    participant P as Approved PXE responder
    participant W as WinPE/content server
    C->>D: Discover/request network settings
    D-->>C: Address and lease configuration
    C->>P: Discover approved network boot program
    P-->>C: Boot metadata/program location
    C->>W: Fetch approved boot environment
    W-->>C: WinPE and boot files
    C->>W: Authenticated deployment/content access
    W-->>C: Approved OS image and configuration
```

This is a logical flow; exact message ordering and responder design depend on PXE firmware, DHCP/proxy DHCP, boot platform and protocol. DHCP gives address information; PXE supplies boot discovery; TFTP or HTTP may deliver boot files; the booted environment accesses the deployment content using the deployment system's approved protocol and authentication. Neither DHCP nor WDS by itself is equivalent to the Windows OS image.

Keep DHCP and PXE responders inside the isolated virtual network, record whether an existing libvirt DHCP server supplies leases, and avoid competing boot responders. A DHCP lease is not proof of successful PXE boot. Verify adapter/firmware, approved responder, the boot file architecture, transfer, WinPE device/network state and content access separately. [Networking Part 5](../../networking/docs/networking.md#part-5-automatic-settings) explains DHCP lease flow; [server roles](../../server-roles/docs/roles-operations.md) covers installed service configuration. Test modern OS support with current official WDS/WinPE rules before enabling WDS.

## 9. Troubleshooting and rollback

| Phase | Evidence |
|---|---|
| ISO doesn't boot | firmware, boot order, Secure Boot and architecture |
| WinPE can't see disk | storage controller, supported signed WinPE driver |
| Wrong edition | WIM index, media/answer file, activation |
| Sysprep fails | Panther logs, apps/updates and supported role restrictions |
| Apply fails | WIM source hash, storage capacity, target path, dism.log |
| No boot | UEFI/GPT/ESP/BCDBoot and partition identity |
| Setup settings ignored | pass, architecture, validation, cached answer file and Panther |
| Domain join fails | DNS, time, delegated rights, name collision |

Undo only by discarding dedicated failed target VM and rebuilding from approved source, or restore earlier full backup when authorized. Preserve reference image and previous validated version; don't overwrite your last good image. Do not delete boot or recovery partitions from productive disks.

**Acceptance:** media source documented; reference generalized and captured; image target boots with unique identity, intended edition and WinRE/updates checked. Live lab test pending.

References: [Sysprep overview](https://learn.microsoft.com/en-us/windows-hardware/manufacture/desktop/sysprep--system-preparation--overview) · [Capture and apply WIM](https://learn.microsoft.com/en-us/windows-hardware/manufacture/desktop/capture-and-apply-windows-using-a-single-wim) · [ADK](https://learn.microsoft.com/en-us/windows-hardware/get-started/adk-install) · [DISM image management options](https://learn.microsoft.com/en-us/windows-hardware/manufacture/desktop/dism-image-management-command-line-options-s14) · [Setup command options](https://learn.microsoft.com/en-us/windows-hardware/manufacture/desktop/windows-setup-command-line-options) · [Setup logs](https://learn.microsoft.com/en-us/windows-hardware/manufacture/desktop/windows-setup-log-files-and-event-logs) · [Sysprep command-line options](https://learn.microsoft.com/en-us/windows-hardware/manufacture/desktop/sysprep-command-line-options) · [BCDBoot options](https://learn.microsoft.com/en-us/windows-hardware/manufacture/desktop/bcdboot-command-line-options-techref-di) · [REAgentC options](https://learn.microsoft.com/en-us/windows-hardware/manufacture/desktop/reagentc-command-line-options).

For network bootstrap and custom WinPE, see [15.09 WDS/PXE deployment](../../server-roles/docs/wds-pxe-deployment.md); check the release-specific restrictions before choosing WDS.
