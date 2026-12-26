# Windows Server from the first installation to a verified lab

**Chapter 01 — Installation and Windows basics**

[← 00 Start here and course map](../../overview/docs/overview-complete.md) · [Course map](../../overview/docs/overview-complete.md#reading-order) · [02 Windows internals →](../../internals/docs/internals-complete.md)

**Further study:** [OS installation, imaging, Sysprep and deployment](windows-deployment.md) · [Servicing, MSI and MSIX](windows-packaging-servicing.md). See the course map for prerequisites; complete the main path first if these labs require later chapters.

[KVM and GNS3](../../labs/docs/labs-complete.md#part-2-kvm-and-gns3-enterprise-lab)

> **Status:** draft · **Last tested:** pending Windows lab · **Applies to:** Windows Server 2022/2025 and Windows 11; use Server 2022 in the worked lab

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

#### 3.2 Assign the computer name before roles

Use Server Manager → Local Server → Computer name → Change, or the following equivalent **only** on the new standalone server, after checking the actual name:

```powershell
hostname
(Get-CimInstance Win32_ComputerSystem).PartOfDomain
# After verifying this is the intended new VM and saving work:
Rename-Computer -NewName DC01 -Restart
```

After restart verify hostname and PartOfDomain again. Never casually rename a promoted DC, configured CA or federation server. Such roles have additional naming and service dependencies.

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

#### 4.2 Minimal feature-management exercise

Run on fresh DC01 before promotion. Choose a noncritical management feature only if not installed and supported; this example demonstrates Windows Server Backup tools. Use the GUI Add Roles and Features wizard or the PowerShell equivalent.

```powershell
Get-WindowsFeature -Name Windows-Server-Backup
# Only if absent, authorized and the correct disposable server:
Install-WindowsFeature -Name Windows-Server-Backup
Get-WindowsFeature -Name Windows-Server-Backup
```

Check Success/RestartNeeded in installation result and confirm feature state. Backup capability is installed; no backup job, target or recovery test has been configured. If it was absent beforehand and no subsequent lab requires it, use Uninstall-WindowsFeature -Name Windows-Server-Backup and verify restoration. Do not uninstall built-in/required components. The [recovery book](../../recovery/docs/recovery-complete.md) covers role-aware backup.

#### 4.3 Server Core alternate lab

On a second disposable Server Core VM, sign in using console and open `sconfig`. Menu labels differ by version; inspect computer name, domain/workgroup, network settings, update settings and activation/restart options. Verify settings with PowerShell rather than assuming menu selection succeeded. Use an approved management host with RSAT [remote server administration tools] for compatible remote administration. Do not enable every remote-management protocol just to reproduce desktop screenshots. Keep firewall scope and console recovery intact.

#### 4.4 Updates, activation and installation versus upgrade

Inspect Settings/Server Manager → Windows Update and Windows activation through supported tools; record edition, channel, OS build and update state. Get-HotFix is a useful partial view of some installed updates; it is not an authoritative list of all servicing packages. For Server Core use SConfig and vendor servicing procedures. Restart only after saving work and document pending reboot:

```powershell
Get-HotFix | Sort-Object InstalledOn -Descending | Select-Object -First 10
Get-CimInstance Win32_OperatingSystem | Select-Object LastBootUpTime
```

A clean installation replaces the OS, an in-place upgrade retains supported settings/data, migration transfers workloads, and a role upgrade has its own prerequisites. Never treat a successful VM upgrade as proof that an existing directory, CA or app survived. Check role-specific support and recovery first.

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

**First milestone.** Record the OS edition, current user SID, DNS servers, boot time and newest System record. Explain which of those five facts could change after a restart without reinstallation. Then begin [Internals](../../internals/docs/internals-complete.md).

### 8. Equipment and testing limits

The workbook is a set of proposed exercises. Validate them on disposable lab machines first. Chapters on the local OS, accounts, PowerShell, tasks and basic logging need one machine. A DC and domain client add Kerberos and directory policy. A member server makes the client, DC and resource server distinguishable. A second DC is required for replication tests. Federation issuance needs a configured relying application, and RADIUS needs a compatible client such as a lab gateway. Cloud logs and Defender for Endpoint require a suitable tenant, licensing and access. Do not use personal sign-in secrets or production certificate keys in this lab.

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

Use Server Manager Local Server to compare host name, domain/workgroup, remote management, IP, time, activation and update setting. Review tool availability in [native Windows tools](../../tools/docs/system-and-performance.md). On a desktop open Task Manager, Resource Monitor, Event Viewer, services.msc and taskschd.msc; locate one running process, one current service, one task definition and an actual event. Explain why each object differs. On Core use the cmdlets and approved remote console. Then learn the [PowerShell language](../../powershell/docs/language-and-engine.md) and [command reference](../../powershell/docs/command-reference.md).

## Next implementation projects

- [Installation, imaging, Sysprep and deployment](windows-deployment.md): from trusted ISO and WinPE to a generalized reference WIM, automated setup and separate target verification.
- [Windows servicing, MSI and MSIX](windows-packaging-servicing.md): OS component store, offline WIM updates, installer inventory, deployment and rollback.
