# Server editions and first lab

[KVM and GNS3](../../labs/docs/20-enterprise-network.md)

> **Status:** draft · **Last tested:** pending Windows lab · **Applies to:** Windows Server 2022 and Windows 11

## Goal

Select a Windows edition and prepare an isolated Windows Server 2022 lab on KVM.

## Prerequisites

- A supported Windows installer and a private virtual network.
- [Windows lab overview](../../overview/docs/overview-complete.md).

## Steps

Imagine Priya signs in to `CL01`, opens `\\FS01.lab.example\Reports` and gets **Access denied**. Her password worked. DNS found the server. A ticket may have been issued. None of those decisions gave her permission to read the file. To explain this one message, you need the machine that issued the ticket, the server that checked her permissions, the actual identity Windows used and the audit settings in force **before** the attempt.

This guide builds that environment in stages. Start with a standalone workstation. Add the domain when you can explain a local sign-in. Add certificates and federation [one identity system vouching for a person to an application] after the directory works. Each chapter has sources for deeper reading.

**Conventions.** A member is a computer joined to a domain that does not run the domain directory. A DC is a domain controller, the server maintaining the directory. A role is a capability installed on a server. A feature is a supporting capability. A client is the requester for one interaction, even when it runs Windows Server. Commands assume English-language Windows and 64-bit Windows PowerShell 5.1 unless stated. Run administration steps from an elevated [Run as administrator] console on the named machine. Run user tests as the named ordinary user. Code blocks are separate exercises. Reuse variables only within an exercise. Replace example names where necessary. Read a block before pasting it.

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

### 3. Translate familiar Linux concepts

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

### 4. Administrative tools by task

`compmgmt.msc` joins local users, disks, shared folders and services. `eventvwr.msc` displays records. `services.msc` controls services. `taskschd.msc` runs scheduled work. `secpol.msc` changes local security policy. `gpedit.msc` edits local Group Policy. `gpmc.msc` manages domain policy. `dsa.msc` manages directory objects. `certlm.msc` shows the machine certificate store. `certmgr.msc` shows the current user's store. `mmc.exe` is the common host for these snap-ins [management tools loaded into a console]. Install the matching management tools if one is absent. Opening a console never grants administrative rights by itself.

**First milestone.** Record the OS edition, current user SID, DNS servers, boot time and newest System record. Explain which of those five facts could change after a restart without reinstallation. Then begin [Internals](../../internals/docs/02-boot-and-performance.md).

### 5. Equipment and testing limits

The workbook is a set of proposed exercises. Validate them on disposable lab machines first. Chapters on the local OS, accounts, PowerShell, tasks and basic logging need one machine. A DC and domain client add Kerberos and directory policy. A member server makes the client, DC and resource server distinguishable. A second DC is required for replication tests. Federation issuance needs a configured relying application, and RADIUS needs a compatible client such as a lab gateway. Cloud logs and Defender for Endpoint require a suitable tenant, licensing and access. Do not use personal sign-in secrets or production certificate keys in this lab.

The reading links at the end of each chapter include current product pages and Microsoft event-schema references, some maintained in the previous-versions library. Compare their stated versions with the XML template and effective policies of your installed build. The PowerShell and event examples are for review and supervised lab use. The worked event fragments are synthetic. This is an administration and security course, not a substitute for a production change plan or a vendor-specific recovery procedure.

## Verify

Record the edition, build, domain role, adapter and boot time on each machine.

## Troubleshooting

| Symptom | Likely cause | Fix |
|---|---|---|
| No desktop after setup | Server Core selected | Use SConfig and remote tools, or install Desktop Experience on a clean VM. |
| A second DHCP server replies | The virtual switch also supplies DHCP | Isolate the Windows scope and check the server field in ipconfig. |

## References

- Continue with [Boot and performance](../../internals/docs/02-boot-and-performance.md).
- [Comparison of Windows Server editions](https://learn.microsoft.com/en-us/windows-server/get-started/editions-comparison) · Microsoft
- [Server Core vs Server with Desktop Experience install options](https://learn.microsoft.com/en-us/windows-server/get-started/install-options-server-core-desktop-experience) · Microsoft
- [Windows Server release information](https://learn.microsoft.com/en-us/windows-server/get-started/windows-server-release-info) · Microsoft
- [Join a computer to a domain](https://learn.microsoft.com/en-us/windows-server/identity/ad-ds/manage/join-computer-to-domain) · Microsoft
