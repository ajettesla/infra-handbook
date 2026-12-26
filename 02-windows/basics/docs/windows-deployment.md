# Windows installation, imaging, Sysprep and deployment

**Chapter 01 · Further study 01.01 — Installation and Windows basics**

[Main lesson](01-server-basics.md) · [Course map](../../overview/docs/overview-complete.md#reading-order) · [Next further study →](windows-packaging-servicing.md)

**Implementation project** · Windows Server 2022/2025 and supported Windows client where noted · new disposable UEFI VMs · live test pending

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

## 7. Apply to a new empty UEFI target

Use separate new disposable VM and disk, attach WinPE and image storage read-only where possible. Do not attach any production disk. Use official UEFI/GPT partition creation script for target Windows version after reviewing exact disk identity; avoid generic diskpart clean commands in documentation. On this fresh VM you can first let Windows Setup create normal target partitions using approved media, then shut down before commissioning, boot into WinPE and identify dedicated Windows partition; use official capture/apply layout with correct EFI/system/recovery partitions. Formatting/replacing Windows target is destructive; verify empty/disposable target and the correct volume separately from image disk. Assign temporary W: Windows and S: EFI through Diskpart selecting only verified volume (list volume, select volume N, detail volume, assign letter=S). Ensure W: is intended empty/formatted NTFS target, S: FAT32 EFI partition. If uncertain stop. Never format image media.

```cmd
dir E:\Images
dism /Get-WimInfo /WimFile:E:\Images\HB-Server.wim
dism /Apply-Image /ImageFile:E:\Images\HB-Server.wim /Index:1 /ApplyDir:W:\ /CheckIntegrity /Verify
bcdboot W:\Windows /s S: /f UEFI
```

DISM applies OS files; BCDBoot creates boot environment on chosen ESP. Check commands success, proper partition attributes and WinRE setup per official target layout; WinRE may need explicit supported registration. Detach WinPE, boot target, observe specialize/OOBE and unique credentials/name. Verify bcdedit, reagentc /info, device status, network, OS edition, patch status, application functionality and reboot. Do not clone a running joined machine or skip generalization. Join domain only after unique machine configuration and network/DNS checks. Preserve clean backup and handoff evidence.

## 8. Network and repeatable deployment

PXE boot uses DHCP/network discovery, boot infrastructure and approved image; boot environment then contacts content source and runs OS deployment workflow. WDS role availability and support for modern install-media boot.wim workflows differ by Windows version; check current documentation and feature availability. Do not assume WDS alone supports unattended end-to-end install of every modern OS. Use approved supported WinPE boot image and deployment solution; avoid obsolete toolchain recommendations. DHCP, PXE responder, TFTP/HTTP content and authentication require isolated test VLAN; unauthorized network boot responder can disrupt many hosts. No PXE setup on production subnet for lab.
   
Automation blueprint: authorized source -> immutable image/index hash -> validated answer file (no secrets) -> target inventory and explicit disk selection -> apply -> unique naming -> secure domain join by delegated operator -> servicing -> role/app configuration -> GPO/DSC -> health and evidence. Use versioned artifacts, canary VM, failure paths and rollback. For driver packages, offline DISM injection vs post-boot pnputil differ. For packages/updates read [servicing and packaging](windows-packaging-servicing.md).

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

References: [Sysprep overview](https://learn.microsoft.com/en-us/windows-hardware/manufacture/desktop/sysprep--system-preparation--overview) · [Capture and apply WIM](https://learn.microsoft.com/en-us/windows-hardware/manufacture/desktop/capture-and-apply-windows-using-a-single-wim) · [ADK](https://learn.microsoft.com/en-us/windows-hardware/get-started/adk-install).
