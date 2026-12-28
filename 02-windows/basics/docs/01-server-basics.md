# Windows Server from the first installation to a verified lab

**Chapter 01 — Installation and Windows basics**

[← 00 Start here and course map](../../overview/docs/overview-complete.md) · [Course map](../../overview/docs/overview-complete.md#reading-order) · [02 Windows internals →](../../internals/docs/internals-complete.md)

**Further study:** [OS installation, imaging, Sysprep and deployment](windows-deployment.md) · [Servicing, MSI and MSIX](windows-packaging-servicing.md). See the course map for prerequisites; complete the main path first if these labs require later chapters.

[KVM and GNS3](../../labs/docs/labs-complete.md#part-2-kvm-and-gns3-enterprise-lab)

> **Status:** expanded depth review, 28 December 2026 · **Last tested:** pending Windows lab · **Applies to:** Windows Server 2022/2025 and Windows 11; use Server 2022 in the worked lab

## Goal

Understand the Windows operating system, select a suitable edition and installation option, build an isolated Windows Server and Windows 11 lab, and verify a local sign-in and the first operating-system baseline before adding domain roles.

## Prerequisites

- A supported Windows installer and a private virtual network.
- [Windows lab overview](../../overview/docs/overview-complete.md).

## Steps

**First-server installation and handoff.**

```mermaid
flowchart TD
    A["Choose edition, media and disposable VM"] --> B["Install Windows"]
    B --> C["Local administrator and console"]
    C --> D["Name, time and management network"]
    D --> E["Drivers, licensing and approved updates"]
    E --> F["Install intended role if required"]
    F --> G["Verify services and first reboot"]
    G --> H["Record baseline and join lab domain when appropriate"]
```

Imagine Priya signs in to `CL01`, opens `\\FS01.lab.example\Reports` and gets **Access denied**. Her password worked. DNS found the server. A ticket may have been issued. None of those decisions gave her permission to read the file. To explain this one message, you need the machine that issued the ticket, the server that checked her permissions, the actual identity Windows used and the audit settings in force **before** the attempt.

This guide builds that environment in stages. Start with a standalone workstation. Add the domain when you can explain a local sign-in. Add certificates and federation [one identity system vouching for a person to an application] after the directory works. Each chapter has sources for deeper reading.

**Conventions.** A member is a computer joined to a domain that does not run the domain directory. A DC is a domain controller, the server maintaining the directory. A role is a capability installed on a server. A feature is a supporting capability. A client is the requester for one interaction, even when it runs Windows Server. Commands assume English-language Windows and 64-bit Windows PowerShell 5.1 unless stated. Run administration steps from an elevated [Run as administrator] console on the named machine. Run user tests as the named ordinary user. Code blocks are separate exercises. Reuse variables only within an exercise. Replace example names where necessary. Read a block before pasting it.

### 0. What Windows is and why an organization uses Windows Server

An operating system sits between applications and hardware. It schedules processor time, provides memory, presents files and devices to applications, manages identities and permissions, and supplies network interfaces. Windows 11 and Windows Server use related Windows NT technology, but are designed and licensed for different workloads. A server is a computer providing a service to other systems; the operating system installed on it does not by itself determine whether it is a server in every interaction.

```text
User / administrator
         |
Applications, management tools, services (user mode)
         |
Windows APIs and system services
         |
Kernel, executive, device drivers (kernel mode)
         |
CPU, memory, disks, network adapters / virtual hardware
```

User mode limits ordinary applications' access to system memory and hardware; kernel mode is where the operating system kernel and many drivers execute with much greater privilege. Administrator is a security identity, not a processor mode. An elevated PowerShell process still runs in user mode. Read the next [internals chapter](../../internals/docs/internals-complete.md) for boot, process and memory detail.

| Term | What it is | Example |
|---|---|---|
| Host | Physical system or operating system hosting guests | Ubuntu laptop running KVM/libvirt |
| Hypervisor | Software providing virtual machine isolation and virtual hardware | KVM or Hyper-V |
| Guest / VM | Independent virtual computer | Windows Server DC01 |
| Operating system | Kernel, system services and supporting components | Windows Server 2022 |
| Application | Program providing a user or business function | Browser, database server |
| Role | Server workload grouping | DNS Server, AD DS, DHCP Server |
| Feature | Supporting operating-system capability | Windows Server Backup |
| Management tool | Interface to configure and inspect a workload | Active Directory Users and Computers |
| Windows service | Process or service component managed by Service Control Manager | DNS Server service |

Installing a role adds capability; configuring it creates a working instance; starting its service enables runtime behavior; opening a port allows an applicable connection. None of those by itself proves client-side success.

#### 0.1 From an application request to the operating system

An application is not the operating system. A program is stored code; a **process** is a running instance with an address space and access token. A **thread** is an execution unit scheduled on a CPU. A **service** is a managed background workload; a service may run in its own process or share a host process with other services. A driver is a component that implements a device or operating-system interface. Some drivers run in user mode; many run in kernel mode.

Suppose Priya saves a text file. The application sends a Windows API request, Windows evaluates access to the file, the I/O system sends work through the filesystem and storage drivers, and the virtual or physical disk receives writes. Closing the application and writing the data to storage are distinct actions; caching and flushing can affect durability. A successful save is not evidence that the computer has a backup.

```mermaid
flowchart TD
    A["User starts program"] --> B["Process, thread and security token"]
    B --> C["Windows API: create or write file"]
    C --> D["Kernel: object access and I/O"]
    D --> E["File system and storage driver"]
    E --> F["Physical or virtual disk"]
    D --> G["Result returned to application"]
    D -.-> H["Applicable audit or trace provider"]
```

The central distinctions recur throughout this handbook: identity is not permission; configuration is not running state; a running process is not necessarily a service; a logged event is not a guarantee that another collector received it. The later [internals lesson](../../internals/docs/internals-complete.md), [accounts lesson](../../accounts/docs/accounts-complete.md), [storage lesson](../../storage/docs/storage-complete.md) and [logging lesson](../../logging/docs/logging.md) expand those layers.

#### 0.2 Where Windows and applications live

Windows uses drive letters, volume mount points, a registry namespace and per-user profiles. The installed volume need not always be C:, and WinPE drive letters can change. Avoid hard-coded assumptions in scripts.

| Namespace or path (typical) | Purpose | Scope and caution |
|---|---|---|
| `%SystemRoot%` (normally `C:\Windows`) | Installed OS files and logs | Owned by Windows; do not manually delete component files |
| `%SystemRoot%\System32` | Native system tools and libraries | On 64-bit Windows native binaries are generally 64-bit; WOW64 redirection can affect 32-bit processes |
| `%SystemRoot%\SysWOW64` | 32-bit Windows components on x64 | Name does not indicate 64-bit binaries |
| `%ProgramFiles%` / `%ProgramFiles(x86)%` | Installed machine applications on typical x64 OS | Depends on app, architecture and installer |
| `%ProgramData%` | Shared application data | Individual directories have their own permissions |
| `%USERPROFILE%`, `%LOCALAPPDATA%`, `%APPDATA%` | Current user's profile, local and roaming application data | These refer to the current execution identity, not necessarily the signed-in desktop user |
| `HKLM` / `HKCU` | Machine and current-user Registry views | Policy and process architecture can change effective view |
| `\\server\share` | Remote UNC path [network file path] | Network identity, share permissions and file permissions all matter |

```powershell
$env:SystemRoot
$env:ProgramFiles
$env:ProgramData
$env:USERPROFILE
$env:LOCALAPPDATA
[Environment]::Is64BitOperatingSystem
[Environment]::Is64BitProcess
Get-PSDrive -PSProvider FileSystem
Get-PSDrive -PSProvider Registry
```

`$env:` addresses the current process's environment. A child process normally inherits it. Changing one environment variable in a PowerShell session is not the same as writing a machine-wide setting. Changes to persisted variables need appropriate permission and usually a new process to observe them. See [PowerShell providers](../../powershell/docs/powershell-complete.md) and [Registry](../../registry/docs/registry-complete.md).

#### Workgroup before domain

A standalone Windows computer owns its local identities (normally in its local SAM account database), groups, policies and permissions. A workgroup is a collection of independently administered computers. In an AD domain, a computer has a trusted relationship with the shared domain directory. The domain controller validates applicable domain credentials, but a resource server still evaluates its own permissions.

Start CL01 and DC01 as standalone computers. In this chapter DC01 is only a name for the future domain controller, not an already promoted domain controller. Confirm DomainRole and PartOfDomain. Do not start creating a forest until the basic machine and networking checks succeed.

### 1. Choose the operating system

| Choice | Practical effect in this lab |
|---|---|
| Windows 11 Home | Can access shares with credentials. Cannot join a traditional AD domain. Use Pro or a suitable Enterprise or Education edition for the domain exercises. |
| Windows 11 Pro | Client for domain join, Group Policy, BitLocker and hosting Remote Desktop where supported. A client installation does not become a domain controller by installing admin tools. |
| Enterprise / Education | Client editions with additional management and deployment rights. Some protections also depend on hardware, subscriptions and build. Check the feature page before designing a policy. |
| Server Standard | Enough for AD DS, DNS, DHCP, IIS, AD FS, AD CS and the standalone storage exercises. |
| Server Datacenter | Adds capabilities such as Storage Spaces Direct and software-defined networking. Licensing also differs for large numbers of virtual machines. A single DC needs neither of those capabilities. |
| Datacenter Azure Edition | Intended for supported Azure environments. Check placement and update requirements before choosing an image. |
| Server Core | No normal desktop shell. Use SConfig, PowerShell or remote consoles. Reduced local GUI dependencies. Verify that the role and management tool support Core. |
| Desktop Experience | Includes the desktop and graphical management consoles. Easiest for following the first labs. Switching between Core and Desktop Experience on Server 2022 requires a clean install. |

Edition, installation option, installed role and patch level are four different facts. Server 2016, 2019, 2022 and 2025 are different long-term release generations. An AD domain functional level controls shared directory features. Installing Server 2022 does not create a “2022 functional level”. Server 2022 uses at most the 2016 AD functional level. Newer builds may add XML fields to an existing event. Record the build and installed update when comparing two machines. Windows 10 support depends on release and servicing program. Use a supported release for a connected lab.

```powershell
Get-CimInstance Win32_OperatingSystem |
    Select-Object Caption, Version, BuildNumber, OSArchitecture, LastBootUpTime
Get-CimInstance Win32_ComputerSystem |
    Select-Object Name, Domain, PartOfDomain, DomainRole, TotalPhysicalMemory
Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion' |
    Select-Object EditionID, InstallationType, DisplayVersion, CurrentBuild, UBR
# Windows Server only
Get-WindowsFeature | Where-Object Installed
```

`UBR` is the update revision of the build. The kernel version alone can say 10.0 on both Windows 10 and 11. Save the caption and build together. On clients use `Get-WindowsOptionalFeature -Online` for optional features and `Get-WindowsCapability -Online` for packages such as RSAT [remote server administration tools].

#### Inventory tools: read the machine identity instead of guessing it

Different tools answer different inventory questions. `systeminfo.exe` is a native text reporting utility, not a configuration service. `msinfo32.exe` opens System Information and reports hardware, components and software environment through Windows information providers. `Get-CimInstance` queries a management class and returns objects with named properties. None installs drivers or changes system edition.

```powershell
systeminfo.exe /?
systeminfo.exe /fo LIST
systeminfo.exe /fo CSV /nh
Get-CimInstance -ClassName Win32_OperatingSystem |
    Select-Object Caption, Version, BuildNumber, OSArchitecture, LastBootUpTime
Get-CimInstance -ClassName Win32_ComputerSystem |
    Select-Object Manufacturer, Model, Name, Domain, PartOfDomain, DomainRole
Get-CimInstance -ClassName Win32_BIOS |
    Select-Object Manufacturer, SMBIOSBIOSVersion
Get-ComputerInfo -Property WindowsProductName, WindowsInstallationType, OsBuildNumber
```

| Tool and option | What it does | Use case |
|---|---|---|
| `systeminfo /fo TABLE` | Tabular text | Brief native report |
| `/fo LIST` | Label/value text | Inspect fields by eye |
| `/fo CSV` with optional `/nh` | CSV format; omit header if requested | A known-version text export; prefer CIM for scripting |
| `/s computer` | Query a specified authorized remote host | Needs management access, not a network discovery scan |
| `/u` and `/p` | Remote credentials | Avoid command-line secrets; use approved authenticated remoting |
| `msinfo32` | Local GUI inventory | System Summary, Components, Software Environment |
| `msinfo32 /nfo path` | Saves a System Information file | Share only approved private reports |
| `msinfo32 /report path` | Text report | Useful for support; output can be large |
| `msinfo32 /showcategories` | Display category identifiers in UI | Discover category selection |
| `msinfo32 /category id` / `/categories ...` | Select one or more report/UI categories | Inspect local help; category identifiers vary |

On Desktop Experience, open `msinfo32` and compare System Summary with the guest settings. Firmware mode, Secure Boot State, installed RAM and OS build are different fields. A hypervisor can expose synthetic hardware names; those names are not the physical host inventory.

**Illustrative output — not a measured capture:**

```text
Caption       : Microsoft Windows Server 2022 Standard
Version       : 10.0.20348
BuildNumber   : 20348
OSArchitecture: 64-bit
PartOfDomain  : False
DomainRole    : 2
```

DomainRole 2 means standalone server; 3 means member server. For a client, 0 is standalone workstation and 1 member workstation; 4 and 5 describe domain controllers in the class's terminology, not the current FSMO role inventory. Do not conclude a DC owns a specific role merely from this field.

Use local PowerShell help `Get-Help Get-CimInstance -Full`, then inspect returned objects using `Get-Member`. `-ClassName` selects a CIM class [a model of managed objects], not an executable; `-Filter` is a server/provider-side query filter (different syntax from `Where-Object`), `-Property` narrows requested properties, and `-CimSession` refers to an existing approved management session. Compare with [remote management](../../remote-management/docs/remote-management.md) only after learning credentials and remoting.

#### 1.1 Make four decisions before downloading an image

1. **Release:** Server 2022 is the reference lab; Server 2025 is an alternative if the role and commands are supported. Record build and update revision.
2. **Edition:** Standard is sufficient for the reference lab. Datacenter features and licensing differ. Do not choose an edition solely on its name or assume virtualization rights are identical; use official terms for the actual host.
3. **Installation option:** Desktop Experience includes local GUI; Server Core is managed through command-line and remote tooling. In Server 2022/2025 changing between them requires reinstallation; adding an MMC tool is not conversion.
4. **Media/license:** use authorized Microsoft installation/evaluation media and the intended licensing/activation route; evaluation has its own restrictions and expiry. A license or activation state is distinct from edition, build and role.

Check the ISO's published integrity information where available. Never use modified installation media or bypass the guest OS's supported hardware checks. On a management Windows system, the read-only command below can inspect images in mounted installation media when the file exists:

```powershell
# D: is an example mounted ISO drive; inspect its actual drive letter.
Get-Volume | Select-Object DriveLetter,FileSystemLabel,DriveType
dism /Get-WimInfo /WimFile:D:\sources\install.wim
```

Some media uses install.esd rather than install.wim; use the actual file. Do not apply a WIM or modify installation media just to enumerate it.

#### 1.2 Bare metal, VM and cloud are different deployment choices

| Environment | What you control | Lab considerations |
|---|---|---|
| Physical server | Firmware, physical disks and adapters, Windows | Requires equipment; disk selection destructive on install |
| KVM/libvirt VM | Guest definition, vCPU, memory, virtual disks, virtual network | Best for an isolated laptop lab; host capacity is shared |
| Hyper-V VM | Hyper-V host and VM resources | Windows host must support feature and virtualization |
| Cloud VM | Guest OS, assigned virtual network and provider resources | Provider controls physical hardware; costs, image and identity restrictions apply |

Use the VM route in this book. Virtualization [running an isolated guest computer through software] makes a lab reproducible, but a snapshot is not the same as a protected independent backup, especially after installing stateful roles.

### 2. Build a small network on KVM and GNS3

Use an isolated virtual switch on Ubuntu. Give each VM a unique MAC address. Attach one router interface to the switch. Use its other interface for outbound NAT [sharing an upstream address] through the host when updates are needed. Keep the lab DHCP broadcasts away from the household or office network. A GNS3 internal switch works when the laptop's physical Ethernet port has no carrier. A libvirt NAT network may already supply DHCP. Verify who answers before enabling a second service.

| Machine | Address | Responsibility |
|---|---|---|
| R1 | 10.10.10.1/24 | Lab gateway. No DHCP service on this segment when DHCP01 serves it. |
| DC01 | 10.10.10.10 | First DC, DNS and time hierarchy |
| DC02 | 10.10.10.11 | Optional second DC and DNS for replication exercises |
| DHCP01 | 10.10.10.12 | Optional member hosting DHCP. For a small lab use DC01 initially. |
| CL01 | DHCP 10.10.10.100–180 | Windows 11 Pro or equivalent test workstation |
| FS01 | 10.10.10.20 | Member file server, remote management and scheduled tasks |
| CA01 | 10.10.10.30 | Dedicated test certification authority |
| ADFS01 | 10.10.10.40 | Federation service using `fs.lab.example` |
| WEC01 | 10.10.10.50 | Optional Windows event collector |
| APP01 | 10.10.10.60 | Test application, separate from the sign-in service |

Start with DC01 and CL01. Use CL01 for standalone local exercises before joining. Add FS01 to compare a client, server and DC. Power up other roles when required. On a single laptop, two virtual disks may still share one physical SSD. A virtual mirror cannot protect against that SSD failing.

#### Initial installation and checkpoints

1. Use an authorized ISO. Create a VM with firmware suitable for the guest, a private NIC [network adapter] and a new disk. Windows 11 needs supported hardware including TPM 2.0 and Secure Boot capable firmware. Use a virtual TPM and UEFI where supported. If Setup cannot see a VirtIO disk, supply the matching trusted storage driver or use an emulated controller for the first install.
2. Select Server 2022 Standard **Desktop Experience** for DC01. Use a new blank disk and let Setup create the boot partitions. Set a unique administrator password in the console. Apply updates. Confirm the clock and time zone. Record the VM disk, firmware and TPM state together.
3. Name machines before installing roles. Confirm console access before any IP or firewall change. Use the network chapter for addressing, then create the forest, then configure DHCP and join clients. Do not clone a promoted DC as a shortcut.
4. Create separate ordinary and administrative identities. Keep a local recovery route for member machines. Record recovery secrets outside the VM with restricted access. Do not publish management ports to the Internet.
5. Make a clean pre-role copy while powered down. After directory or CA deployment, practice supported role backups. Rolling back one active DC independently can invalidate your experiments.

#### 2.1 Resource budget and virtual network

The following values are suggested lab allocations, not vendor minimums or production sizing.

| VM | vCPU | RAM | OS disk | First use |
|---|---:|---:|---:|---|
| DC01 with Desktop Experience | 2 | 4–6 GiB | 64 GiB | Initial server |
| CL01 Windows 11 | 2–4 | 4–8 GiB | 64–80 GiB | Local user and later domain join |
| FS01 | 2 | 4 GiB | 64 GiB plus optional lab data disk | Resource access |
| DC02 | 2 | 4 GiB | 64 GiB | Replication |

Guest allocations use host resources; reserve enough RAM and storage for the Ubuntu host, and power off machines not needed. These are isolated test workloads; apply official requirements and additional space for updates, logs and features. Provisioning a thin virtual disk does not reserve all its physical backing capacity. Monitor both virtual and actual remaining host disk space.

```text
Internet (optional for authorized updates)
    |
Host uplink / NAT
    |
Router R1 (optional, 10.10.10.1)
    |
Private virtual switch (10.10.10.0/24)
   |----------|-----------|
 DC01        CL01        FS01
 .10      DHCP later      .20
```

Distinguish a private virtual network without external routing, a NAT network allowing controlled outbound traffic, and a bridge onto a physical network. The last may expose DHCP and other test services to real devices. Use the private switch; inspect actual gateway and DHCP behavior. No domain service needs an internet-facing inbound port. The [networking book](../../networking/docs/networking.md) and [enterprise lab](../../labs/docs/labs-complete.md#part-2-kvm-and-gns3-enterprise-lab) cover wiring, routing and packet-level proof.

#### 2.1.1 Why firmware, controller and ISO choices matter

Firmware starts before Windows and selects the boot device. UEFI understands EFI boot applications; legacy BIOS uses a different bootstrap path. GPT is a disk partitioning format; NTFS is a filesystem within a partition, not a replacement for GPT. Secure Boot validates the permitted boot chain; TPM provides protected cryptographic functions, not additional RAM or storage. A guest may have a virtual TPM even when applications inside it cannot access the host's physical TPM.

```mermaid
flowchart LR
    A["Host CPU, RAM and disk"] --> B["KVM / hypervisor"]
    B --> C["Guest vCPU, RAM, disk and NIC"]
    B --> D["UEFI firmware and virtual TPM"]
    D --> E["ISO boot or guest EFI partition"]
    E --> F["Windows setup or installed Windows"]
    C --> F
```

A VM disk file (for example qcow2 on KVM or VHDX on Hyper-V) is block storage from the guest's perspective. An ISO is read-only installation media. Each needs its own attachment. Deleting a VM definition and deleting its disk files are not identical operations.

On the Ubuntu lab host, these read-only commands show different objects. Use the correct libvirt connection and named test VM, not a host disk.

```bash
lscpu
virsh uri
virsh list --all
virsh net-list --all
virsh dominfo DC01
virsh domblklist DC01 --details
virsh domiflist DC01
```

`virsh list --all` shows stopped and running VMs, `domblklist` shows disk targets and backing sources, `domiflist` shows interfaces and their network source/MAC, and `net-list --all` reveals defined networks including inactive ones. These are host-side facts. After setup repeat guest `Get-Disk`, `Get-NetAdapter` and System Information to correlate the two sides. A libvirt network name is not necessarily a subnet or physical adapter name. If the host has more than one libvirt session, use the intended connection and compare the returned VM inventory before creating anything.

#### 2.2 Create the first VM using virt-manager on Ubuntu

The following describes the GUI workflow, because storage and network names vary by host. Check that the host supports virtualization: from an Ubuntu shell inspect `lscpu`, `virsh list --all` and `virsh net-list --all` using the correct libvirt connection/permissions. Confirm a private network already exists or create one through the host's supported management interface. Do not attach to an office network.

1. In virt-manager, choose Create a new virtual machine → Local install media. Select the authorized Windows Server ISO. Choose the matching OS profile or supported nearest profile.
2. Allocate vCPUs, memory and new virtual disk using the lab table; choose a fresh dedicated storage location. Do not select any physical host drive or previous VM disk.
3. Choose Customize configuration before install. Set UEFI where supported; select a supported virtual storage controller. Verify firmware, network adapter and private network attachment. For CL01 choose a Windows 11-supported VM configuration with virtual TPM 2.0 and Secure Boot-capable UEFI as appropriate.
4. Start the guest from the ISO. If Windows Setup cannot recognize a VirtIO disk or NIC, attach the trusted signed driver media matching the virtual hardware/guest or use a compatible emulated controller. Do not download unknown boot drivers.
5. On the host, verify the VM has its own unique MAC and virtual disk. Keep VM console access open before changing addresses.

The same learning sequence works on Hyper-V with the corresponding private/internal switch and supported generation/firmware. Do not attach the same writable VHD to multiple independent guests.

#### 2.3 Windows Server initial installation

In the newly created guest, boot the ISO. Setup UI varies with release:

1. Select language, keyboard and installation choice. Choose the intended licensed/evaluation option.
2. Choose Windows Server Standard **with Desktop Experience** for DC01. Select the correct edition and read the license terms.
3. Select a custom/clean installation (new blank virtual disk). Identify the correct virtual disk by size; do not delete any unrelated partitions. Let Setup create the needed boot/recovery partitions.
4. Wait for install and restart, disconnect installation media or adjust boot order once necessary to avoid returning to setup. Set the initial local Administrator credential through the console; use a unique strong credential and protect it.
5. Sign in, open Server Manager → Local Server, record computer name, workgroup/domain, operating system, memory, network and Windows Update state. Apply approved updates and reboot if required.
6. Install the trusted guest integration drivers as needed. Verify Device Manager or PnP inventory has no unexpected missing storage/network driver.

Repeat with authorized Windows 11 Pro/eligible equivalent for CL01. Leave CL01 standalone until the directory chapter.

**Never** disable Secure Boot, firewall or endpoint protection as a generic installation fix. Solve the actual driver, firmware or connectivity issue. A private VM still needs appropriate security.

#### 2.4 Read the first boot partition map

After setup, inspect—not modify—the newly created drive. The exact partition sizes depend on the supported setup layout, not a fixed handbook number.

```powershell
Get-Disk | Select-Object Number, FriendlyName, PartitionStyle, Size, IsBoot, IsSystem
Get-Partition | Sort-Object DiskNumber, PartitionNumber |
    Format-Table DiskNumber, PartitionNumber, DriveLetter, Type, Size
Get-Volume | Select-Object DriveLetter, FileSystem, HealthStatus, Size, SizeRemaining
bcdedit.exe /enum
reagentc.exe /info
```

| Object | Meaning |
|---|---|
| EFI System Partition (ESP) | FAT32 partition with EFI boot applications and boot configuration |
| MSR | Microsoft Reserved partition for GPT disk management; not a data volume |
| Windows partition | OS files, ordinarily NTFS |
| Recovery partition | Windows RE tools where present and configured |
| BCD | Boot Configuration Data; entries selecting and configuring boot applications |

`Get-Disk` enumerates disks, `Get-Partition` enumerates partitions and `Get-Volume` enumerates filesystem volumes. An unlettered partition can be essential; absence of a drive letter is not evidence it is unused. `IsSystem` indicates the disk has the system partition; `IsBoot` identifies the disk containing the running Windows boot partition. A system that boots can still have Windows RE disabled or misconfigured. `reagentc /info` reports its configuration; do not change the recovery layout here. The [deployment project](windows-deployment.md#1-installation-architecture-and-media) takes these concepts through WinPE, WIM and BCDBoot.

### 3. First boot: establish the server identity and baseline

Now you have a guest with an operating system, not a configured domain controller.

#### 3.1 Open the correct PowerShell context

Start Menu → Windows PowerShell; run as administrator only for actions that require elevation. The prompt path is not a privilege indicator. For the first checks, normal and elevated shells can yield different access/results:

```powershell
$PSVersionTable
whoami /user
whoami /groups
hostname
Get-Date
Get-TimeZone
Get-CimInstance Win32_OperatingSystem |
  Select-Object Caption, Version, BuildNumber, LastBootUpTime
```

The account name identifies the user; its SID [security identifier] identifies the security principal; group membership contributes to the current access token. Elevation changes the access context; it does not turn the process into kernel mode. Continue with the [PowerShell guide](../../powershell/docs/powershell-complete.md) and [accounts guide](../../accounts/docs/accounts-complete.md) for a deeper explanation.

#### 3.1.1 Shell, environment and privilege

A terminal displays and accepts text; a shell interprets commands; a native executable has its own syntax. Windows Terminal, classic console windows, CMD, Windows PowerShell 5.1 and PowerShell 7 are different layers or programs. CMD uses `%NAME%` for expansion and `%ERRORLEVEL%` for the last native return status; PowerShell accesses environment variables using `$env:NAME` and native exit status using `$LASTEXITCODE`. Both can launch `whoami.exe` or `systeminfo.exe`.

```powershell
Get-Command powershell.exe, cmd.exe, whoami.exe, systeminfo.exe
Get-Command pwsh.exe -ErrorAction SilentlyContinue
$PSVersionTable
whoami.exe /?
whoami.exe /user
whoami.exe /groups
whoami.exe /priv
whoami.exe /all
```

| Option | Interpretation |
|---|---|
| `/user` | Account and SID in the current security context |
| `/groups` | Group SIDs and attributes included in the token, including deny-only or enabled flags |
| `/priv` | Token privileges and enabled/disabled state; not all NTFS access rights |
| `/all` | Combined identity, group and privilege report |
| `/logonid` | Logon identifier of the current security context |
| `/fo LIST`, `/fo CSV` | Alternate formats for supported report modes; check `/?` |

Compare normal and elevated consoles for your own administrator account. UAC [User Account Control] may use a filtered token for the ordinary process and a full elevated token after consent. A group shown as deny-only is not usable for allow access through that token. A privilege being listed is not proof it was used. Running as SYSTEM is a different identity from an elevated user. See [accounts](../../accounts/docs/accounts-complete.md) for token construction and access decisions.

Native tools advertise `/?` or their own help. PowerShell cmdlets use `Get-Help Command -Full`; avoid assuming `ls` behaves like GNU/Linux `ls` (it is usually an alias for `Get-ChildItem`). Test the actual command with `Get-Command -All ls`. Detailed shell lessons belong in [PowerShell](../../powershell/docs/powershell-complete.md), not an unexplained command table here.

#### 3.2 Assign the computer name before roles

Use Server Manager → Local Server → Computer name → Change, or the following equivalent **only** on the new standalone server, after checking the actual name:

```powershell
hostname
(Get-CimInstance Win32_ComputerSystem).PartOfDomain
# After verifying this is the intended new VM and saving work:
Rename-Computer -NewName DC01 -WhatIf
```

The preview checks intent; perform the actual rename and planned restart as described next. After restart verify hostname and PartOfDomain again. Never casually rename a promoted DC, configured CA or federation server. Such roles have additional naming and service dependencies.

#### 3.2.1 Name, identity and restart are different state changes

`hostname.exe` reports the current host name and takes no configuration parameters. `Rename-Computer` schedules the name change; its options include `-NewName`, `-PassThru`, `-WhatIf` and `-Restart`. The supported remote variants have different privileges and credential requirements; do not rename a remote server without console recovery and an approved plan.

On a standalone test VM, first record the old name and avoid a forced reboot.

```powershell
$oldName = (Get-CimInstance Win32_ComputerSystem).Name
Get-Help Rename-Computer -Full
Rename-Computer -NewName 'DC01' -WhatIf
# If the new name is unique, and only for the intended unjoined VM:
# Rename-Computer -NewName 'DC01' -PassThru
# After saving work: Restart-Computer
```

The last two lines complete the preview above; uncomment only after the prerequisites are satisfied. The `-Restart` parameter is an alternative that automatically restarts the machine. After the reboot, verify the new name. If this standalone lab must be restored, use the recorded old name and another planned restart before installing roles. Do not change names of deployed directory or certificate servers with this generic procedure.

`shutdown.exe` has distinct controls: `/s` shuts down, `/r` restarts, `/l` signs out, `/a` cancels a pending timed shutdown, `/t seconds` sets a delay, `/c "comment"` records a reason comment and `/d p:major:minor` identifies a planned reason. `/f` can force applications closed and lose work; a nonzero `/t` can imply forced closure. Do not use `/f` for convenience. `Restart-Computer` is the object-shell counterpart, not the same executable. Later [internals](../../internals/docs/internals-complete.md) covers the real shutdown/boot sequence; [logging](../../logging/docs/logging.md) covers restart evidence.

#### 3.3 Network and time baseline, before promotion

```powershell
Get-NetAdapter
Get-NetIPConfiguration
Get-DnsClientServerAddress -AddressFamily IPv4
Get-NetRoute -AddressFamily IPv4
Get-NetConnectionProfile
w32tm /query /status
w32tm /query /source
```

A NIC name, its IPv4 address, subnet prefix, default gateway and DNS servers are distinct facts. A link up does not mean connectivity, name resolution or service availability. Follow [addresses and paths](../../networking/docs/networking.md) for safe static IP configuration. DC01 uses 10.10.10.10/24 in this lab; only configure a gateway if R1 exists. Before DNS role configuration, do not assume DNS at the server's own IP is already operational; follow the AD DS plan for the transition. When AD DNS is functioning, domain members should use designated internal DNS resolvers, not public DNS as fallback.

For standalone testing, verify the clock and time zone; the domain time hierarchy comes later. Do not change clocks to make authentication tests appear successful.

#### 3.3.1 Time is not just the number on the clock

The system clock and displayed timezone are independent. Windows Time (`W32Time`) maintains time according to configuration; external NTP [Network Time Protocol] or, after domain join, the domain time hierarchy can be a source. Virtualization time integration may also affect guests. A timezone change affects display, not the underlying UTC timestamp. Time is a prerequisite for certificates, Kerberos and log correlation.

```powershell
Get-Date
(Get-Date).ToUniversalTime()
Get-TimeZone
Get-Service W32Time
w32tm.exe /query /status /verbose
w32tm.exe /query /source
w32tm.exe /query /configuration
w32tm.exe /query /peers
```

Use an elevated shell for supported w32tm diagnostics. If the service is not running, examine its baseline and intended startup policy; do not force automatic startup merely because an example requires it.

| Report | What to inspect |
|---|---|
| `/query /status` | Source, stratum, last successful synchronization, poll interval; stale result requires investigation |
| `/query /source` | Selected source, not a full measure of accuracy |
| `/query /configuration` | Effective settings and their source (local/policy) |
| `/query /peers` | Candidate or configured peers and state |
| `/stripchart /computer:10.10.10.1 /samples:5 /dataonly` | Measure offset against an authorized NTP target; substitute a real lab time server, not an arbitrary router |
| `/resync` | Requests synchronization; may change system time |
| `/config ... /update` | Changes W32Time configuration; policy may override it |

A response from a time server proves reachability for that request, not that the service selected it. Use [networking — time before sign-in](../../networking/docs/networking.md#61-check-time-before-interpreting-a-sign-in) for intended domain time design and controlled configuration. Do not reset time or overwrite domain policy while collecting incident evidence.

#### 3.4 Local user versus administrator lab

Perform on standalone CL01 using authorized administrative PowerShell. First confirm PartOfDomain is False. Create a test local ordinary user (not in Administrators) with a uniquely chosen compliant password. If the username already exists, stop and choose another.

```powershell
Get-LocalUser
$pw = Read-Host 'Unique temporary lab password' -AsSecureString
New-LocalUser -Name 'LabReader' -Password $pw -Description 'Disposable baseline user'
Get-LocalUser -Name 'LabReader' | Select-Object Name,Enabled,SID
```

Ensure the user is in the appropriate local Users group if necessary (use the actual localized group name or UI). Open Computer Management → Local Users and Groups → Groups and verify LabReader has no unintended administrative membership. Sign out from the administrator session, sign in as .\LabReader, open an ordinary PowerShell and run whoami /user, whoami /groups. Create a file in the user's own Documents directory and read it. Do not access other users' data.

```powershell
$dir = Join-Path ([Environment]::GetFolderPath('MyDocuments')) 'WindowsLab'
New-Item -ItemType Directory -Path $dir -Force
Set-Content -Path (Join-Path $dir 'first-file.txt') -Value 'First local user exercise'
Get-Content (Join-Path $dir 'first-file.txt')
```

A file create/read in the user's directory proves that permissions permitted those operations only; it does not prove administrative rights. Sign out; use administrative console to read applicable Security events if effective logon auditing permits. Leave user for subsequent accounts exercises or remove only LabReader and its lab data after verifying no other dependencies. Do not delete the built-in Administrator or change UAC simply to avoid a prompt.

#### 3.4.1 Local account commands and membership verification

A local account is an identity defined in the machine's SAM [Security Accounts Manager] database. Its SID is specific to the machine/account. An account's membership in a group is stored configuration; a process's token represents applicable identity and groups at logon. If membership changes, a new sign-in normally is needed for a fresh token. Do not inspect or modify SAM files directly.

```powershell
Get-Help New-LocalUser -Full
Get-LocalUser | Select-Object Name, Enabled, SID, LastLogon
Get-LocalGroup | Select-Object Name, SID
$users = Get-LocalGroup -SID 'S-1-5-32-545'
$admins = Get-LocalGroup -SID 'S-1-5-32-544'
Get-LocalGroupMember -Group $users
Get-LocalGroupMember -Group $admins
```

Well-known built-in group SIDs avoid assuming English group names. Use LocalAccounts cmdlets on the intended standalone Windows machine in supported 64-bit PowerShell, not a promoted DC. Verify the account by SID rather than substring matching.

| Command/parameter | Meaning |
|---|---|
| `New-LocalUser -Name` / `-Password` | Unique account and SecureString credential read from secure prompt |
| `-FullName` / `-Description` | Descriptive metadata, not permissions |
| `-AccountExpires` | Account expiration; separate from password expiration |
| `Get-LocalUser -Name` / `-SID` | Retrieve exact account |
| `Set-LocalUser` | Modify existing settings; review local help/policy |
| `Add-LocalGroupMember -Group` / `-Member` | Add exact principal to selected group |
| `Remove-LocalGroupMember` | Remove selected membership |
| `Disable-LocalUser` / `Enable-LocalUser` | Change whether account can sign in, not delete profile |
| `Remove-LocalUser` | Delete identity; not necessarily all its files |

The previous exercise creates only `LabReader`, with password from `Read-Host -AsSecureString` (not typed into a command line). If it is not in Users, add only that newly created account using `Add-LocalGroupMember -Group $users -Member (Get-LocalUser -Name LabReader)` in the admin shell. Check by SID that it is not an administrator and inspect its normal-user token after sign-in. Do not add admin membership. Cleanup is optional because the accounts chapter can reuse this identity. If cleaning up, sign out of the lab account first, then remove only that known test user from the elevated console and independently review its test data/profile. Never remove a pre-existing account just because it uses the example name.

### 4. Roles, features and basic management before the first workload

#### 4.1 Understand the software state

On Server:

```powershell
Get-WindowsFeature | Where-Object Installed |
 Select-Object Name,DisplayName,InstallState
Get-Service | Select-Object -First 15 Name,Status,StartType
Get-NetTCPConnection -State Listen | Select-Object -First 15 LocalAddress,LocalPort,OwningProcess
```

A role installation, its configuration, service status and socket listener are different evidence. DNS software installed does not guarantee a zone exists, the correct IP is listening or any query succeeds. An active listener is not proof that firewall/route/authorization permits remote access. The later [services](../../services/docs/services-complete.md) and [networking](../../networking/docs/networking.md) books go deeper.

#### 4.1.1 What actually installs a role?

Server Manager is an administration client. On Server, the ServerManager PowerShell module presents role, role-service and feature metadata, and the OS servicing system installs the required components. The installed binaries, configuration and runtime service are separate layers. RSAT installs administration tools, not the server roles they control.

```mermaid
flowchart TD
    A["Server Manager wizard / ServerManager cmdlets"] --> B["Role and feature inventory"]
    B --> C["Servicing engine: packages and dependencies"]
    C --> D["Installed files and component registration"]
    D --> E["Role-specific configuration"]
    E --> F["Service / process / listener"]
    F --> G["Client test with expected identity"]
    C --> H["Servicing logs and setup state"]
```

```powershell
Get-Command -Module ServerManager
Get-Help Get-WindowsFeature -Full
Get-WindowsFeature -Name '*DNS*' |
    Select-Object Name, DisplayName, FeatureType, InstallState, Installed
Get-WindowsFeature -Name Windows-Server-Backup |
    Format-List *
```

**Illustrative inventory:**

```text
DisplayName            Name                   InstallState
-----------            ----                   ------------
DNS Server             DNS                    Available
Windows Server Backup  Windows-Server-Backup  Available
```

| InstallState | Meaning |
|---|---|
| Installed | Feature is installed; configuration and service still need verification |
| Available | Not installed but available to install |
| Removed | Feature payload removed; matching repair/feature source may be needed |

`Get-WindowsFeature -Name` filters the Server Manager feature name (not always a display name). `-ComputerName` and `-Vhd` target an authorized remote server or supported offline image; never accidentally target a production server. Role dependencies may install additional features automatically.

On Windows 11, the equivalent inventory is not identical:

```powershell
# Client (or supported OS for these DISM cmdlets):
Get-WindowsOptionalFeature -Online | Select-Object -First 10 FeatureName, State
Get-WindowsCapability -Online | Where-Object Name -like 'Rsat*' |
    Select-Object Name, State
```

`Get-WindowsOptionalFeature` reports named OS features; `Get-WindowsCapability` reports capabilities with names/version identifiers. Their state and naming schemes differ from ServerManager features. The tool family is determined by the actual OS and target. For packages and capabilities, read [servicing](windows-packaging-servicing.md#1-component-servicing-architecture).

#### 4.2 Minimal feature-management exercise

Run on fresh DC01 before promotion. Choose a noncritical management feature only if not installed and supported; this example demonstrates Windows Server Backup tools. Use the GUI Add Roles and Features wizard or the PowerShell equivalent.

```powershell
Get-WindowsFeature -Name Windows-Server-Backup
# Only if absent, authorized and the correct disposable server:
Install-WindowsFeature -Name Windows-Server-Backup
Get-WindowsFeature -Name Windows-Server-Backup
```

Check Success/RestartNeeded in installation result and confirm feature state. Run the detailed exercise below instead of repeating the install if you want the full result object. Backup capability is installed; no backup job, target or recovery test has been configured. If it was absent beforehand and no subsequent lab requires it, use Uninstall-WindowsFeature -Name Windows-Server-Backup and verify restoration. Do not uninstall built-in/required components. The [recovery book](../../recovery/docs/recovery-complete.md) covers role-aware backup.

#### 4.2.1 Feature installation parameters and result objects

```powershell
Get-Help Install-WindowsFeature -Full
Get-Help Uninstall-WindowsFeature -Full
Install-WindowsFeature -Name Windows-Server-Backup -WhatIf
```

| Parameter | What it controls |
|---|---|
| `-Name` | Exact feature identifier(s) from inventory |
| `-IncludeManagementTools` | Adds supported management tools; not enabled by default by the cmdlet |
| `-IncludeAllSubFeature` | Includes all subordinate features; avoid unnecessary components |
| `-Source` | Approved source(s) for missing payload, matching build/edition |
| `-ComputerName` / `-Credential` | Authorized remote target and credential object |
| `-Vhd` | Supported offline VHD target; not the currently running OS |
| `-ConfigurationFilePath` | Supported exported role/feature configuration XML instead of ad hoc feature list |
| `-Restart` | Automatically restarts when required; omit in manual lab |
| `-LogPath` | Private path for operation log |
| `-WhatIf` / `-Confirm` | Preview/prompt; verify actual dependencies and result rather than trusting preview alone |

An extended version of the previous backup-feature exercise can record the result without invoking a second install. Use this instead of that sequence on an initially absent feature, not after installing it.

```powershell
$feature = 'Windows-Server-Backup'
$before = Get-WindowsFeature -Name $feature
if ($before.InstallState -ne 'Available') {
    throw "Stop: this lab expects an available, absent feature"
}
$result = Install-WindowsFeature -Name $feature
$result | Format-List Success, RestartNeeded, ExitCode, FeatureResult
Get-WindowsFeature -Name $feature | Select-Object Name, InstallState
```

Example expected result is `Success=True` and `InstallState=Installed`; `RestartNeeded` and `FeatureResult` depend on actual changes. If a reboot is required, use the console and perform it deliberately. If the install fails, inspect servicing logs, source/payload and dependency state. Undo only the feature added in this experiment, after verifying it is unused. Use `Uninstall-WindowsFeature -Name $feature` (not `-Remove`, which removes payload) and compare initial/post-rollback state; report any additional dependency changes or restore the clean VM snapshot. This verifies capability installation, not a successful backup.

#### 4.3 Server Core alternate lab

On a second disposable Server Core VM, sign in using console and open `sconfig`. Menu labels differ by version; inspect computer name, domain/workgroup, network settings, update settings and activation/restart options. Verify settings with PowerShell rather than assuming menu selection succeeded. Use an approved management host with RSAT [remote server administration tools] for compatible remote administration. Do not enable every remote-management protocol just to reproduce desktop screenshots. Keep firewall scope and console recovery intact.

Server Core is not a command-line-only kernel; it is an installation option that omits much of the desktop environment. SConfig exposes common administration actions, while PowerShell and supported remote tools access the actual services and stores. On Server 2022/2025 Core, SConfig normally launches after sign-in; `sconfig` opens it when available. Select menu items by their displayed labels, not by memorizing version-specific numbers. Do not enable remote access if the lab does not need it.

| SConfig area | Underlying check |
|---|---|
| Computer name / domain | `hostname`, `Get-CimInstance Win32_ComputerSystem` |
| Network | `Get-NetIPConfiguration` and `Get-NetConnectionProfile` |
| Updates | Installed update/servicing state; restart verification |
| Remote management | Role/tool availability, WinRM service/listener and firewall scope |
| Date/time | `Get-Date`, `Get-TimeZone`, `w32tm /query` |
| Activation | Software Protection status, authorized license |
| Shutdown/restart | Save work and verify boot time after restart |

SConfig is not a second configuration database: verify the effective state through the corresponding system owner. See [remote management](../../remote-management/docs/remote-management.md) before connecting from a management host.

#### 4.4 Updates, activation and installation versus upgrade

Inspect Settings/Server Manager → Windows Update and Windows activation through supported tools; record edition, channel, OS build and update state. Get-HotFix is a useful partial view of some installed updates; it is not an authoritative list of all servicing packages. For Server Core use SConfig and vendor servicing procedures. Restart only after saving work and document pending reboot:

```powershell
Get-HotFix | Sort-Object InstalledOn -Descending | Select-Object -First 10
Get-CimInstance Win32_OperatingSystem | Select-Object LastBootUpTime
```

A clean installation replaces the OS, an in-place upgrade retains supported settings/data, migration transfers workloads, and a role upgrade has its own prerequisites. Never treat a successful VM upgrade as proof that an existing directory, CA or app survived. Check role-specific support and recovery first.

#### 4.4.1 Activation, licensing and servicing are different

Activation is a mechanism that validates or establishes license activation state; the applicable license rights remain a separate legal/contractual question. Retail, OEM, evaluation, MAK and KMS licensing routes use different authorized activation methods. KMS [Key Management Service] is infrastructure for volume activation, not an AD domain controller requirement. Do not attempt unsupported license resets or third-party activators.

`cscript.exe` is the console script host; `slmgr.vbs` is the Windows licensing administration script. The Software Protection service participates in licensing. Use read-only status commands on your own lab:

```powershell
$slmgr = Join-Path $env:SystemRoot 'System32\slmgr.vbs'
cscript.exe //Nologo $slmgr /dli
cscript.exe //Nologo $slmgr /dlv
cscript.exe //Nologo $slmgr /xpr
Get-Service sppsvc -ErrorAction SilentlyContinue
```

`/dli` displays basic licensing information, `/dlv` expands activation channel and related status, and `/xpr` displays activation expiration where relevant. A licensed/activated status does not prove all use is entitled or that an evaluation has permanent rights. Avoid storing detailed licensing IDs in Git or tickets. `/ipk` installs a product key and `/ato` requests activation; these are not discovery commands and are excluded from this read-only lab. Use the authorized licensing procedure and secure UI when entering actual keys. DISM package inventory and update evidence are taught in [01.02 Servicing](windows-packaging-servicing.md), not by activation commands.

### 5. Generate and inspect the first record

To connect basic administration to logging, generate one harmless custom Application event in the disposable VM from an elevated shell:

```powershell
$marker = "WindowsLab-" + [guid]::NewGuid().ToString()
eventcreate /l APPLICATION /t INFORMATION /id 901 /d "$marker"
Get-WinEvent -FilterHashtable @{
 LogName='Application'; Id=901; StartTime=(Get-Date).AddMinutes(-5)
} | Where-Object {$_.ToXml() -like "*$marker*"} |
 Select-Object TimeCreated,ProviderName,Id,RecordId,MachineName,Message
```

Observe the provider rather than guessing it. Open Event Viewer → Windows Logs → Application → find matching event with marker; inspect Details/XML. The Windows Event Log service and channel are not the application itself. This tests that the local event path is usable, not domain auditing, agent forwarding or SIEM. Keep test record until normal retention. Do not clear the channel for cleanup. The full [Windows logging book](../../logging/docs/logging.md) explains generation and collection.

#### 5.1 Why the event appears and what options matter

`eventcreate.exe` requests a custom event through Windows Event Log mechanisms. The caller, event source/provider and channel are different. The Event Log service accepts supported events, and the specified log stores the resulting record according to its retention settings.

| Option | Meaning |
|---|---|
| `/l APPLICATION` or `SYSTEM` | Destination log (not Security) |
| `/so source` | Event source name; choose an appropriate known/test source and channel |
| `/t INFORMATION`, `WARNING`, `ERROR` | Severity/type; it does not turn a marker into a real fault |
| `/id 901` | Custom event ID (eventcreate accepts 1–1000); not a universal Windows event identity |
| `/d "message"` | Message text |
| `/s`, `/u`, `/p` | Remote operations/credentials; excluded here to avoid scope and password exposure |

The earliest event is read from the same local machine with a narrow time window. A record ID identifies a record in its channel; the event ID identifies a provider-defined event type. A marker is not authentication evidence, an alert or a network packet. If it is not found, inspect `$LASTEXITCODE` immediately after native invocation, log name, time and caller permissions. Use `Get-WinEvent -ListLog Application` to inspect channel status, access and retention; view event XML and note the provider. Do not clear the log to undo the test. Later [17 Logging](../../logging/docs/logging.md) explains the distinction between ETW providers, event channels and Windows Event Forwarding.

### 6. Translate familiar Linux concepts

| Linux starting point | Windows starting point | Difference worth remembering |
|---|---|---|
| root, sudo | Administrator, UAC, SYSTEM | SYSTEM belongs to the OS. An administrator can have a filtered token in a normal shell. |
| /etc, dotfiles | Registry, ProgramData, AppData and application files | Settings can come from different scopes and be overwritten by policy. |
| systemd units, cron | Service Control Manager, Task Scheduler | The service or task has a separate identity and logon right. |
| journalctl | Event Viewer, Get-WinEvent, application files | A provider defines fields. A channel stores events. Some providers write only when enabled. |
| LVM and md | Storage Spaces and volumes | Pool, virtual disk, partition and file system remain separate layers. |
| /proc, top, iostat | Task Manager, Resource Monitor, PerfMon, CIM | Check counter units and whether the metric belongs to one process, a disk or the entire guest. |
| ssh and Ansible | OpenSSH, WinRM, PowerShell remoting, Ansible | A remote session has its own credentials. Access from that session to a third host is another decision. |
| chmod, POSIX ACL | Security descriptors and access control entries | A token can contain many group identifiers. Remote file access crosses share and file checks. |

### 7. Administrative tools by task

`compmgmt.msc` joins local users, disks, shared folders and services. `eventvwr.msc` displays records. `services.msc` controls services. `taskschd.msc` runs scheduled work. `secpol.msc` changes local security policy. `gpedit.msc` edits local Group Policy. `gpmc.msc` manages domain policy. `dsa.msc` manages directory objects. `certlm.msc` shows the machine certificate store. `certmgr.msc` shows the current user's store. `mmc.exe` is the common host for these snap-ins [management tools loaded into a console]. Install the matching management tools if one is absent. Opening a console never grants administrative rights by itself.

#### 7.1 Microsoft Management Console (MMC) and administration clients

MMC is a host application, not a service that performs all administrative operations. A snap-in supplies the UI for a particular management API. `.msc` is a saved console definition. When you run `services.msc`, MMC loads the Services snap-in, which talks to the Service Control Manager. Opening `diskmgmt.msc` loads Disk Management, not the event log service.

```powershell
Get-Command mmc.exe, compmgmt.msc, eventvwr.msc, services.msc -ErrorAction SilentlyContinue
Get-ChildItem "$env:SystemRoot\System32" -Filter '*.msc' |
    Select-Object Name, FullName
```

On Desktop Experience, run `mmc.exe`, choose File → Add/Remove Snap-in, add Event Viewer or Services for the local computer, and save the console as a new `.msc` in your private lab directory. Reopen it to verify the console definition. That file stores the UI/snap-in selection; it does not copy event logs or SCM settings. Delete only the lab-created console to undo. Some snap-ins require elevation or an installed management feature; a remote snap-in uses the target host's access control and management protocol.

| Console | What to inspect before configuring | Deeper owner |
|---|---|---|
| `compmgmt.msc` | Local computer, shared folders, users and groups | [Accounts](../../accounts/docs/accounts-complete.md) |
| `services.msc` | Service name, status, start type | [Services](../../services/docs/services-complete.md) |
| `taskschd.msc` | Task folder, definition, history, last result | [Scheduled tasks](../../scheduled-tasks/docs/scheduled-tasks-complete.md) |
| `diskmgmt.msc` | Disk, partition and volume identity | [Storage](../../storage/docs/storage-complete.md) |
| `devmgmt.msc` | Device status, driver details and hardware IDs | [Kernel and drivers](../../internals/docs/kernel-drivers-memory.md) |
| `eventvwr.msc` | Log channel, provider, ID, XML, record ID | [Logging](../../logging/docs/logging.md) |
| `perfmon.msc` / `resmon.exe` | Counters, processes, resources and sampling | [Diagnostic tools](../../tools/docs/system-and-performance.md) |
| `gpedit.msc` / `gpmc.msc` | Local versus domain policy, managed scope | [Group Policy](../../active-directory/docs/group-policy.md) |
| `certmgr.msc` / `certlm.msc` | Current-user vs local-machine certificate store | [Certificates](../../certificates/docs/certificates-complete.md) |

`Get-ChildItem` here lists available console files, not an exhaustive inventory of all installed management capabilities. Use RSAT only for the roles and target rights that your job requires.

**First milestone.** Record the OS edition, current user SID, DNS servers, boot time and newest System record. Explain which of those five facts could change after a restart without reinstallation. Then begin [Internals](../../internals/docs/internals-complete.md).

### 8. Equipment and testing limits

The workbook is a set of proposed exercises. Validate them on disposable lab machines first. Chapters on the local OS, accounts, PowerShell, tasks and basic logging need one machine. A DC and domain client add Kerberos and directory policy. A member server makes the client, DC and resource server distinguishable. A second DC is required for replication tests. Federation issuance needs a configured relying application, and RADIUS needs a compatible client such as a lab gateway. Cloud-dependent exercises are outside this on-premises course. Do not use personal sign-in secrets or production certificate keys in this lab.

The reading links at the end of each chapter include current product pages and Microsoft event-schema references, some maintained in the previous-versions library. Compare their stated versions with the XML template and effective policies of your installed build. The PowerShell and event examples are for review and supervised lab use. The worked event fragments are synthetic. This is an administration and security course, not a substitute for a production change plan or a vendor-specific recovery procedure.

## Verify

Do not move to Active Directory until the following are satisfied on the intended machines.

| Check | How to verify | Expected evidence |
|---|---|---|
| Supported guest configuration | OS caption/build, firmware/VM record | Correct release, installation option, unique VM |
| Host identity | hostname; Win32_ComputerSystem | DC01/CL01 are unique; standalone until planned join |
| Local access | Console sign-in as administrator and normal user | Both appropriate identities work, normal user not admin |
| Network | Get-NetAdapter, Get-NetIPConfiguration, DNS/route inspection | Intended private segment, no competing DHCP |
| Time | Get-Date, Get-TimeZone, w32tm /query /status | Correct local clock; source recorded |
| Roles/features | Get-WindowsFeature on Server | Only intended features, no unplanned AD DS promotion |
| Local evidence | Application marker and XML | Correct original host/provider/time/message |
| Recoverability | Clean pre-role copy; note recovery access | Lab can be safely rebuilt |

If a test fails, fix that layer before adding the next service. Document actual command output separately from expected result; do not mark a command tested simply because it was printed in this guide.

## Troubleshooting

| Symptom | Likely layer | First action |
|---|---|---|
| Setup has no disk | Virtual storage driver/controller | Verify VM disk and signed guest driver, not host disk |
| Windows 11 setup rejects hardware | Guest hardware/firmware | Verify supported VM configuration, TPM and Secure Boot capabilities |
| No desktop after setup | Server Core selected | Use SConfig and remote tools, or clean-install intended Desktop Experience option |
| Guest shows a missing NIC | Virtual adapter/driver | Verify virtual hardware attachment and guest driver |
| A second DHCP server replies | Lab network | Isolate scope and inspect actual server field in ipconfig /all |
| Can't reach another VM | Network path | Check private switch attachment, IP/prefix, route, firewall and specific service separately |
| PowerShell access denied | Identity/token | Verify current account and documented permissions; don't turn off UAC |
| Feature installed but service not usable | Workload configuration | Check role state, service, binding/listener, firewall, permissions and client test |
| Application marker missing | Logging path | Check eventcreate result, channel, search timeframe and query authorization |
| Restart did not apply name or feature | Pending operation | Inspect actual machine name, installation result and system events |
| Local user can sign in but domain join fails later | Domain discovery/policy | Verify internal DNS, time, DC discovery and authorized join prerequisites |

## References

- [Systeminfo](https://learn.microsoft.com/en-us/windows-server/administration/windows-commands/systeminfo) · [System Information](https://learn.microsoft.com/en-us/windows-server/administration/windows-commands/msinfo32) · [Whoami](https://learn.microsoft.com/en-us/windows-server/administration/windows-commands/whoami)
- [Windows Time Service tools](https://learn.microsoft.com/en-us/windows-server/networking/windows-time-service/windows-time-service-tools-and-settings) · [Shutdown](https://learn.microsoft.com/en-us/windows-server/administration/windows-commands/shutdown) · [Slmgr licensing options](https://learn.microsoft.com/en-us/windows-server/get-started/activation-slmgr-vbs-options)
- [Install-WindowsFeature](https://learn.microsoft.com/en-us/powershell/module/servermanager/install-windowsfeature) · [Add/remove roles and features](https://learn.microsoft.com/en-us/windows-server/administration/server-manager/add-remove-roles-features) · [LocalAccounts module](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.localaccounts/)

- Continue with [Boot and performance](../../internals/docs/internals-complete.md).
- [Comparison of Windows Server editions](https://learn.microsoft.com/en-us/windows-server/get-started/editions-comparison) · Microsoft
- [Server Core vs Server with Desktop Experience install options](https://learn.microsoft.com/en-us/windows-server/get-started/install-options-server-core-desktop-experience) · Microsoft
- [Windows Server release information](https://learn.microsoft.com/en-us/windows-server/get-started/windows-server-release-info) · Microsoft
- [Windows Server overview](https://learn.microsoft.com/en-us/windows-server/get-started/overview) · Microsoft
- [Configure Server Core with SConfig](https://learn.microsoft.com/en-us/windows-server/administration/server-core/server-core-sconfig) · Microsoft
- [eventcreate](https://learn.microsoft.com/en-us/windows-server/administration/windows-commands/eventcreate) · Microsoft
- [Join a computer to a domain](https://learn.microsoft.com/en-us/windows-server/identity/ad-ds/manage/join-computer-to-domain) · Microsoft

---

## First-week Windows administrator checklist

A Windows installation has OS edition/build, installation type (Desktop Experience/Core), patches, activation, host name, time, network, local identity policy, storage, installed role features, software, services and logs. Record these before installing roles. Server Core is not a different server kernel; management surfaces differ. RSAT installs management clients; it does not convert your workstation into a DC or CA.

```powershell
$PSVersionTable
Get-ComputerInfo -Property WindowsProductName,WindowsInstallationType,OsBuildNumber
Get-CimInstance Win32_OperatingSystem | Select Caption,Version,LastBootUpTime
Get-NetIPConfiguration
Get-Volume | Select DriveLetter,FileSystem,SizeRemaining
Get-WinEvent -ListLog System,Application | Select LogName,IsEnabled,LogMode,RecordCount
Get-Service | Group-Object Status
# On Windows Server:
# Get-WindowsFeature | Where-Object Installed
```

Use Server Manager Local Server to compare host name, domain/workgroup, remote management, IP, time, activation and update setting. Review tool availability in [native Windows tools](../../tools/docs/system-and-performance.md). On a desktop open Task Manager, Resource Monitor, Event Viewer, services.msc and taskschd.msc; locate one running process, one current service, one task definition and an actual event. Explain why each object differs. On Core use the cmdlets and approved remote console. Then learn the [PowerShell language](../../powershell/docs/powershell-complete.md#13-powershell-execution-architecture-terminal-host-engine-and-os) and [command reference](../../powershell/docs/powershell-complete.md#111-find-every-command-available-to-your-windows-installation).

## Next implementation projects

- [Installation, imaging, Sysprep and deployment](windows-deployment.md): from trusted ISO and WinPE to a generalized reference WIM, automated setup and separate target verification.
- [Windows servicing, MSI and MSIX](windows-packaging-servicing.md): OS component store, offline WIM updates, installer inventory, deployment and rollback.
