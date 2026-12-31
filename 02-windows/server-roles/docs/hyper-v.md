# Hyper-V architecture and virtual machine implementation

**Chapter 15 · Further study 15.03 — Windows Server roles**

[Main lesson](server-roles-complete.md) · [Course map](../../overview/docs/overview-complete.md#reading-order) · [← Previous further study](iis-implementation.md) · [Next further study →](failover-clustering.md)

**Implementation project** · Windows Server 2022/2025 dedicated host with supported virtualization hardware · live test pending

Use a separate host, not the domain controller. If using a VM host, nested virtualization must be supported and explicitly enabled by the owning hypervisor; otherwise do not attempt. Read [server roles](server-roles-complete.md) and [Windows deployment](../../basics/docs/windows-deployment.md).

## 1. Architecture and resource paths

**Hyper-V partitions and physical resources.**

```mermaid
flowchart TD
    subgraph ROOT["Root partition: management OS"]
        M["VMMS and VM worker process"]
        V["Virtual switch, VHDX and service providers"]
        M --> V
    end
    subgraph GUEST["Child partition: guest"]
        OS["Guest OS and apps"]
        DEV["Synthetic virtual devices"]
        OS --> DEV
    end
    DEV <-->|"VMBus"| V
    ROOT --> H["Hyper-V hypervisor"]
    GUEST --> H
    H --> P["Physical CPU and RAM"]
    V --> IO["Physical NIC and storage"]
```

Hyper-V is a type-1 hypervisor. Installing role changes boot architecture: the management OS runs in root partition. A virtual CPU is scheduled on physical logical processors, not necessarily dedicated. Guest virtual memory is backed through host allocation and hardware address translation. Synthetic storage/network devices use VMBus and integration services; emulated legacy devices differ. VMMS manages lifecycle; vmwp.exe runs worker processes for running VMs. A guest OS has its own kernel, accounts and logs separate from host.

| Object | Function |
|---|---|
| Generation 1 | Legacy BIOS-based VM; older guest compatibility |
| Generation 2 | UEFI/Secure Boot, synthetic devices, modern supported guests |
| VHDX fixed / dynamic | Allocated up front / grows with use; host free space matters |
| Differencing disk | References parent disk; chain dependency |
| Private switch | guest-to-guest on same virtual switch, no host uplink |
| Internal switch | guests and management OS; no external uplink by itself |
| External switch | binds physical NIC; potentially affects management network |
| Checkpoint | point-in-time VM state/disk chain, not independent backup |
| Replica | asynchronous VM replication, not automatic failover cluster |

Choose Generation 2 for supported modern Windows installation. Don't attempt to switch generation of an existing VM. Secure Boot template must match guest signed bootloader; do not disable Secure Boot as routine troubleshooting.

## 2. Host preflight and installation

Verify edition, CPU virtualization and SLAT, BIOS/UEFI settings, sufficient RAM/storage and console. In nested environments CPU feature flags may be hidden. Do not bind a new external switch to the management adapter over your only remote session.

```powershell
Get-ComputerInfo | Select WindowsProductName,OsBuildNumber,HyperVisorPresent
systeminfo
Get-WindowsFeature Hyper-V
Get-Volume | Select DriveLetter,FileSystemLabel,SizeRemaining,Size
Get-NetAdapter | Format-Table Name,Status,LinkSpeed
```

Install on an approved dedicated Windows Server host, elevated:

```powershell
Install-WindowsFeature Hyper-V -IncludeManagementTools
# Inspect result; schedule restart at console if requested.
```

After restart:

```powershell
Get-WindowsFeature Hyper-V
Get-Service vmms
Get-VMHost
Get-VMHostSupportedVersion
Get-VMSwitch
Get-VM
```

GUI: Server Manager > Add Roles and Features > Hyper-V; do not auto-select production NIC for switch; restart at planned window. Hyper-V Manager then connects to local host. Role install is not proof guest can boot; verify hardware, VMMS and VM.

## 3. Create isolated virtual network and VM

Use new D: lab folder with 60+ GB available (actual usage depends on guest). Source trusted licensed Windows Server ISO; verify hash supplied by official distribution. No network access is needed for base offline installation. Create unique private switch; if name exists stop rather than reuse an unknown switch.

```powershell
$vm = 'HB-WIN01'
$sw = 'HB-Private'
$path = 'D:\HyperVLab'
$iso = 'D:\ISO\WindowsServer.iso'
if (Get-VM -Name $vm -ErrorAction SilentlyContinue) { throw 'VM already exists' }
if (Get-VMSwitch -Name $sw -ErrorAction SilentlyContinue) { throw 'Switch already exists' }
if (Test-Path $path) { throw 'Existing folder: stop' }
if (-not (Test-Path $iso -PathType Leaf)) { throw 'Supply approved ISO path' }
Get-FileHash $iso -Algorithm SHA256
New-Item -ItemType Directory -Path $path | Out-Null
New-VMSwitch -Name $sw -SwitchType Private
$settings = @{
  Name = $vm
  Generation = 2
  MemoryStartupBytes = 2GB
  NewVHDPath = "$path\$vm.vhdx"
  NewVHDSizeBytes = 60GB
  SwitchName = $sw
  Path = $path
}
New-VM @settings
Set-VMProcessor -VMName $vm -Count 2
Add-VMDvdDrive -VMName $vm -Path $iso
Set-VMFirmware -VMName $vm -FirstBootDevice (Get-VMDvdDrive -VMName $vm)
Get-VM -Name $vm
Get-VMMemory -VMName $vm
Get-VMHardDiskDrive -VMName $vm
Get-VMNetworkAdapter -VMName $vm
Start-VM -Name $vm
```

2 GB is lab startup size; use appropriate RAM for chosen guest edition and installation. From Hyper-V Manager, Connect > VM console, press key to boot ISO, install Windows using [deployment project](../../basics/docs/windows-deployment.md); the disk is newly created and empty. After setup shut down the guest properly, detach ISO using Set-VMDvdDrive -VMName $vm -Path $null, and configure boot order to disk if needed. Start guest and verify actual OS boot inside console. Hyper-V Manager can connect from a management workstation if host is Server Core; do not open broad remote access unnecessarily.

GUI alternative: Virtual Switch Manager > New virtual network switch > Private; New > Virtual Machine > Generation 2 > RAM > HB-Private > new VHDX > install OS from ISO. Review all values before Finish.

## 4. Network and resource management

**Virtual switch types and connectivity.**

```mermaid
flowchart TD
    subgraph PRIVATE["Private"]
        A["Guest A"] --- PS["Private switch"]
        B["Guest B"] --- PS
    end
    subgraph INTERNAL["Internal"]
        C["Guest C"] --- IS["Internal switch"]
        HOST["Host virtual adapter"] --- IS
    end
    subgraph EXTERNAL["External"]
        D["Guest D"] --- ES["External switch"]
        ES --- NIC["Physical NIC"]
        NIC --- LAN["Approved physical network"]
        MH["Host adapter, if shared"] -.-> ES
    end
```

For a two-guest isolated exercise, create second unique VM on same private switch, give them static unused test addressing on a lab subnet and no default gateway, verify guest-to-guest TCP connection on an approved service. Ping may be blocked by firewall; don't disable firewall. Host-to-guest needs an internal switch or another approved network; private switch intentionally has none. External switches, NAT, VLAN access/trunk, SR-IOV, switch embedded teaming and physical network settings require deliberate coordinated design. Keep management, storage, replication and workload networks purposeful; don't just create multiple switches with same subnet.

```powershell
Get-VMSwitch | Format-Table Name,SwitchType,NetAdapterInterfaceDescription
Get-VMNetworkAdapter -VMName $vm
Get-VMNetworkAdapterVlan -VMName $vm
Get-VHD -Path "$path\$vm.vhdx" | Select Path,VhdType,FileSize,Size
Get-VMProcessor -VMName $vm
Get-VMMemory -VMName $vm
Get-VMIntegrationService -VMName $vm
```

Dynamic memory (if supported guest) uses startup/minimum/maximum settings and integration components. Example on the stopped lab VM: Set-VMMemory -VMName $vm -DynamicMemoryEnabled $true -StartupBytes 2GB -MinimumBytes 1GB -MaximumBytes 4GB. Verify host free memory and actual guest demand; do not overcommit without monitoring. VHDX dynamic size max is not current host file usage; watch host free capacity, checkpoint growth and backend latency. Resize a VHD using supported procedure and then extend partition inside guest, not blindly. Shrinking has additional filesystem and disk constraints. No manual edit to a VHDX attached to a running guest.

## 5. Checkpoint, restore versus backup

Standard checkpoint includes VM runtime state and disk changes; production checkpoint uses guest VSS or supported filesystem freeze for consistent data snapshot, not guest RAM state. ProductionOnly prevents silent fallback to standard. A checkpoint creates AVHDX differencing chain on the same backend; deleting checkpoint through Hyper-V merges chain, requiring capacity and time. Never manually delete an AVHDX file.

From guest create C:\LabMarker.txt and record hash. On host:

```powershell
Set-VM -Name $vm -CheckpointType ProductionOnly
Checkpoint-VM -VMName $vm -SnapshotName 'HB-BeforeChange'
Get-VMSnapshot -VMName $vm | Select Name,CreationTime,SnapshotType
```

If checkpoint fails, inspect guest integration/VSS logs and host VMMS; do not silently downgrade. Change only marker inside guest, then decide whether to test restore (all changes after checkpoint lost). In Hyper-V Manager select HB-BeforeChange > Apply; confirm the whole VM rolls back and guest may restart. On isolated guest verify marker restored. Alternatively remove checkpoint without restore after evidence, using Hyper-V Manager Delete Checkpoint or Remove-VMSnapshot -VMName $vm -Name HB-BeforeChange -Confirm. Wait until disk merge completes; verify Get-VMSnapshot and host free capacity. Do not use checkpoints as domain controller backup. Use Hyper-V-aware backup to independent storage and perform isolated restore; see [recovery](../../recovery/docs/backup-bare-metal-forest.md).

## 6. Migration, replica and clustered availability

Live migration moves running workload execution between compatible hosts; storage migration moves VM files; both require validated networking, permissions and compatible CPU/configuration version. Plan authentication (Kerberos constrained delegation with approved SPNs or appropriate supported local authentication; version-dependent), bandwidth and storage access. Never enable unconstrained delegation or blanket CredSSP to fix migration. Hyper-V Replica asynchronously replicates VM disks to a separate host/site, with chosen interval, recovery points, authenticated transport and tested planned/test failover. Replication isn't simultaneous active-active; prevent duplicate guest network identity during test failover. Failover clustering adds node/member ownership, quorum and coordinated resources; read [failover clustering](failover-clustering.md). High availability reduces some outages, not all data loss.

### 6.1 Inspect storage chains and resource metering

```powershell
Get-VMHardDiskDrive -VMName $vm | ForEach-Object {Get-VHD -Path $_.Path} |
  Select-Object Path,VhdType,Size,FileSize,ParentPath
Get-VMIntegrationService -VMName $vm
Get-VM -Name $vm | Select-Object Name,ResourceMeteringEnabled
# If approved for the lab only:
Enable-VMResourceMetering -VMName $vm
Measure-VM -VMName $vm
```

Fixed VHDX allocates capacity up front, dynamic grows as blocks are written, differencing depends on a parent. Inspect the chain recursively via ParentPath until base disk. Do not move, rename or delete individual files under a VM. Metering accumulates CPU/memory/network/disk metrics; compare its measurement period. Reset-VMResourceMetering clears counters; only reset when starting an agreed test, and Disable-VMResourceMetering if previously disabled.

### 6.2 Move, export and replica

Inventory capability on both hosts before migration. Hyper-V Manager → Hyper-V Settings → Live Migrations, allow only approved migration network and authentication. Server 2025 Credential Guard can affect CredSSP; use supported Kerberos configuration with narrowly delegated permissions rather than weakening protection. Verify switch/network names, CPU compatibility, storage capacity, VM version and rights. In approved lab use Move wizard; choose VM and storage move according to topology. Same-host storage move example after capacity and path review:
```powershell
Get-VMHost | Select-Object VirtualMachineMigrationEnabled,VirtualMachineMigrationAuthenticationType,VirtualMachineMigrationPerformanceOption
Get-Help Move-VM -Full
Get-Help Move-VMStorage -Full
# Move-VMStorage -VMName $vm -DestinationStoragePath 'D:\HB-Migrated'
# Export-VM -Name $vm -Path 'E:\HB-Exports'
Get-VMReplication -VMName $vm -ErrorAction SilentlyContinue
Get-Help Enable-VMReplication -Full
```

Export is a copy, not automatically a backup schedule. Verify separate target, capacity and restore plan. Import-VM -Copy -GenerateNewId creates a different VM identity but not a new guest computer identity; keep imported duplicate disconnected from production, especially domain members/DCs. Replica lab: configure Hyper-V Settings → Replication Configuration on designated secondary, allow only source, HTTPS certificate authentication where appropriate and trusted certificates; select VM → Enable Replication → target, disks, interval, recovery points. Inspect Get-VMReplication and Measure-VMReplication. Use Test Failover on isolated network, check marker and shut down/remove test guest with replica controls. Do not perform unplanned failover or reverse replication without explicit recovery owner. Monitor actual RPO [potential data loss interval] and RTO [time to restore availability]; replication interval alone isn't measured RPO.

## 7. Diagnose host vs guest

```powershell
Get-VM -Name $vm | Select Name,State,Status,CPUUsage,MemoryAssigned,Uptime
Get-WinEvent -ListLog '*Hyper-V*' | Select LogName,RecordCount
Get-WinEvent -LogName 'Microsoft-Windows-Hyper-V-VMMS-Admin' -MaxEvents 20 -ErrorAction SilentlyContinue
Get-WinEvent -LogName 'Microsoft-Windows-Hyper-V-Worker-Admin' -MaxEvents 20 -ErrorAction SilentlyContinue
Get-Counter -ListSet '*Hyper-V*' | Select CounterSetName
```

Use host and guest PerfMon separately: physical CPU pressure, virtual processor run time, storage latency, network throughput, memory demand/pressure. Counter names localized; discover first. Guest high CPU may be virtual CPU scheduling pressure; host disk slow may affect many guests. Guest event logs don't prove switch or host health. Common failures: VMMS stopped, configuration version unsupported, insufficient memory, wrong ISO/boot order, switch mismatch, checkpoint storage full, ACL on VHD path. Look at exact event/error and resource before changing settings.

## 8. Safe cleanup

Shut down guest gracefully; Stop-VM only named lab VM after confirming state and integration, never -TurnOff as routine. Remove-VM -Name HB-WIN01 -Confirm removes configuration, does not automatically guarantee disk deletion. Confirm no other VM uses VHD or parent chain, then remove only dedicated disk/folder if no recovery evidence needed. Remove-VMSwitch -Name HB-Private -Confirm only if no other adapter uses it. Leave host role if it existed. If role was exclusively lab and removal approved, do via Server Manager and planned restart after verifying no other VMs.

**Acceptance:** role healthy after reboot, isolated switch, guest OS boots, marker read and checkpoint behavior verified, no impact to existing host. Live test pending.

References: [install Hyper-V](https://learn.microsoft.com/en-us/windows-server/virtualization/hyper-v/get-started/install-hyper-v) · [create VM](https://learn.microsoft.com/en-us/windows-server/virtualization/hyper-v/get-started/create-a-virtual-machine-in-hyper-v) · [PowerShell Hyper-V](https://learn.microsoft.com/en-us/windows-server/virtualization/hyper-v/powershell).
