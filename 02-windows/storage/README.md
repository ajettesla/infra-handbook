# Windows Storage

**Status:** draft · **Applies to:** Windows Server 2022 and Windows 11

## Goal

Map Linux LVM concepts to Windows disks and pools, then publish a read-only share. Trace a volume to its disk, check its file system and explain a file access result.

## Contents

| Part | Question | Practice |
|---|---|---|
| [1 · Disk and volume concepts](#part-1-disk-and-volume-concepts) | How do Windows disks and pools compare to LVM? | Compare disk layouts, partitions and file systems |
| [2 · Storage pools](#part-2-storage-pools) | How do I create and manage a storage pool? | Create a pool, add disks, create a virtual disk |
| [3 · File systems](#part-3-file-systems) | Which file system should I use? | Format a volume, check its properties |
| [4 · Shares and SMB](#part-4-shares-and-smb) | How do I publish a share and test access? | Create a share, configure permissions, test from a client |
| [5 · NTFS files and network shares](#part-5-ntfs-files-and-network-shares) | How do NTFS permissions and share permissions interact? | Compare DACL order, effective access, and share-file checks |

## Part 1 Disk and volume concepts

### 1.1 Disk types

| Disk type | Description | Typical use |
|---|---|---|
| Basic disk | Primary partition and extended partition. Supports up to 4 primary partitions or 3 primary + 1 extended. | Simple standalone servers |
| Dynamic disk | Supports volumes that span multiple disks, striped, mirrored, or RAID-5 volumes. | Advanced configurations, Storage Spaces |
| GPT [GUID Partition Table] | Partition style for disks larger than 2 TB and more than four partitions. | Modern servers, large disks |

### 1.2 Partition styles

| Style | Maximum partition size | Maximum number of partitions | Typical use |
|---|---|---|---|
| MBR [Master Boot Record] | 2 TB per partition | 4 primary partitions or 3 primary + 1 extended | Older systems, small disks |
| GPT | 18 EB per partition | 128 partitions minimum | Modern Windows, large disks |

Check the partition style before extending or converting disks.

```powershell
Get-Disk | Select-Object Number, FriendlyName, PartitionStyle, Size
```

### 1.3 Compare LVM to Windows Storage

| Linux LVM | Windows equivalent | Difference |
|---|---|---|
| Physical volume | Disk or partition | Similar concept, different implementation |
| Volume group | Storage pool | LVM groups multiple PVs; Storage Pools group multiple disks |
| Logical volume | Virtual disk | Logical volume manager vs. Storage Spaces |
| Ext4/xfs file system | NTFS / ReFS | Different file system families |

### 1.4 Read the guest adapter

Open Windows PowerShell inside a guest. Run the following read-only commands.

```powershell
Get-NetAdapter | Format-Table Name, ifIndex, Status, MacAddress, LinkSpeed
Get-NetAdapter -IncludeHidden | Select-Object Name, InterfaceDescription, Status
Get-NetIPConfiguration -All
Get-NetConnectionProfile
ipconfig.exe /all
```

Example values on a guest with one attached virtual card might look like this.

```text
Name       ifIndex  Status  MacAddress          LinkSpeed
Ethernet        12  Up      00-15-5D-11-22-33   10 Gbps
```

The friendly name `Ethernet` and index `12` belong to this example. Check yours after reinstalling a driver or adding a card. A virtual link speed describes what the virtual adapter reports. It cannot predict file transfer speed.

Use the correct name below. Read the counters twice, once before a request and once afterwards.

```powershell
$nic = Get-NetAdapter -Name 'Ethernet' -ErrorAction Stop
Get-NetAdapterBinding -Name $nic.Name | Select-Object DisplayName, ComponentID, Enabled
Get-NetAdapterStatistics -Name $nic.Name | Format-List *
Get-NetIPInterface -InterfaceIndex $nic.ifIndex |
    Select-Object AddressFamily, ConnectionState, Dhcp, InterfaceMetric, NlMtu
```

| Result | Next observation |
|---|---|
| No adapter | Check the VM hardware and Device Manager for a missing driver |
| Disabled | Confirm which adapter should operate. Use the local console before enabling it |
| Disconnected | Check the cable, virtual-switch attachment or Wi-Fi association |
| Up with no useful IPv4 address | Check the address source and lease in Part 5 |
| Errors or discards rising | Compare switch port, guest and host counters during the same transfer |
| Many hidden adapters | Match the actual route and interface index before changing anything |

Run `ncpa.cpl` for Network Connections. Double-click the matching adapter to inspect status and details. In **Properties** locate IPv4 and IPv6. Leave their bindings in place during diagnosis.

**Check yourself.** Two guests show Up. Can they still be on different switches? Yes. Compare the host switch names and VLANs before changing the guest address.

## Part 2 Storage pools

### 2.1 Create a storage pool

```powershell
# Identify available disks
Get-PhysicalDisk | Where-Object -FilterScript { $_.IsMediaPresent -and $_.FriendlyName -notlike '*' }

# Create a storage pool
$diskIDs = @(Get-PhysicalDisk | Where-Object -FilterScript { $_.IsMediaPresent -and $_.FriendlyName -notlike '*' } | Select-Object -ExpandProperty DeviceID)
New-StoragePool -FriendlyName 'Book-Pool' -StorageSubSystemName '(Storage Spaces)' -PhysicalDiskNumbers $diskIDs
```

### 2.2 Create a virtual disk

```powershell
# Create a virtual disk within the pool
$pool = Get-StoragePool -FriendlyName 'Book-Pool'
New-VirtualDisk -StoragePoolFriendlyName 'Book-Pool' -FriendlyName 'Book-Volume' -Size 20GB -ResiliencyType Mirror -ProvisioningType Thin

# Initialize and format the virtual disk
$disk = Get-VirtualDisk -FriendlyName 'Book-Volume'
Initialize-Disk -Number $disk.Number -PartitionStyle GPT
$part = New-Partition -DiskNumber $disk.Number -Size 10GB -DriveLetter D
Format-Volume -DriveLetter D -FileSystem NTFS -NewLabel 'Book-Data' -Confirm:$false
```

### 2.3 Manage a storage pool

```powershell
# Enumerate storage pools
Get-StoragePool | Select-Object FriendlyName, OperationalStatus, SizeRemaining, SizeTotal

# Add disks to a pool
$newDisk = Get-PhysicalDisk | Where-Object -FilterScript { $_.FriendlyName -eq 'NewDisk' }
Add-StoragePool -StoragePoolFriendlyName 'Book-Pool' -PhysicalDiskName $newDisk.FriendlyName

# Remove a disk from a pool (may cause resiliency degradation)
Remove-StoragePool -StoragePoolFriendlyName 'Book-Pool' -PhysicalDiskName $oldDisk.FriendlyName -RemovePhysicalDisks
```

## Part 3 File systems

### 3.1 Format a volume

```powershell
# Quick format
Format-Volume -DriveLetter D -FileSystem NTFS -NewLabel 'Book-Data' -Confirm:$false

# Format with 64K allocation unit size (recommended for VM images)
Format-Volume -DriveLetter D -FileSystem NTFS -AllocationUnitSize 65536 -NewLabel 'Book-Data' -Confirm:$false

# Format with ReFS (resilient file system)
Format-Volume -DriveLetter D -FileSystem ReFS -NewLabel 'Book-Refs' -Confirm:$false
```

### 3.2 Check file system properties

```powershell
# Get volume information
Get-Volume -DriveLetter D | Select-Object DriveLetter, FileSystemLabel, FileSystem, SizeRemaining, SizeTotal

# Get file system stats
Get-FileHash -Algorithm SHA256 'D:\Book-Data\test.txt'
```

## Part 4 Shares and SMB

### 4.1 Create a share

```powershell
# Create a simple share
New-SmbShare -Name 'Reports' -Path 'D:\Book-Data' -FullAccess 'LAB\Priya' -ReadAccess 'LAB\LabViewers'

# Share with encryption
New-SmbShare -Name 'Encrypted-Share' -Path 'D:\Encrypted' -ContinuousAvailability BackwardCompatible -EncryptData $true
```

### 4.2 Configure share permissions

```powershell
# Modify share permissions
Grant-SmbShareAccess -ShareName 'Reports' -AccountName 'LAB\John' -AccessRight Read

# Remove share access
Revoke-SmbShareAccess -ShareName 'Reports' -AccountName 'LAB\John'
```

### 4.3 Publish a read-only share

```powershell
# Create a read-only share
New-SmbShare -Name 'ReadOnly-Share' -Path 'D:\ReadOnly' -FullAccess 'LAB\Administrator' -ReadAccess 'Everyone'

# Verify share permissions
Get-SmbSharePermission -ShareName 'ReadOnly-Share'
```

## Part 5 NTFS files and network shares

### 5.1 NTFS permission basics

NTFS permissions use a **DACL** [discretionary access control list] containing **ACEs** [access control entries]. Each ACE has a principal, rights and type. Windows evaluates applicable entries in order against remaining requested rights.

| Permission | Description |
|---|---|
| Full Control | Read, write, change permissions, take ownership |
| Modify | Read, write, change permissions |
| Read & execute | Read and run executable files |
| Read | List folder contents, read file data |
| Write | Write to file, create files/folders, change file data |

### 5.2 Share permission basics

Share permissions are simpler: **Full Control**, **Change**, **Read**. They apply before NTFS permissions when accessing a share.

### 5.3 DACL order

Windows checks DACL entries in order: explicit denies, then explicit allows, then inherited entries. An explicit allow may satisfy a request before a later inherited deny. "Deny always wins" misses this ordering.

### 5.4 Effective access

Use **Properties → Security → Advanced → Effective Access** to see what access a user or group actually has. This combines share and NTFS permissions.

### 5.5 Compare share and file access

```powershell
# Check effective access for a user
$acl = Get-Acl -LiteralPath 'D:\Book-Data'
$acl.GetAccessRules($true, $true, [Security.Principal.NTAccount]) 'LAB\Priya'

# Check share permissions
Get-SmbSharePermission -ShareName 'Reports'

# Test file access from a client
net use Z: \\FS01.lab.example\Reports /persistent:no
Get-ChildItem -Path 'Z:\'
```

### 5.6 Troubleshoot permission conflicts

| Symptom | Likely cause | Fix |
|---|---|---|
| Can read but not write | NTFS Write permission missing or Deny present | Add Write permission or remove Deny ACE |
| Access denied despite Full Control | Share permission is Read only | Increase share permission to Full Control |
| Different results from client vs server | Share and NTFS permissions both apply | Check effective access on the server, then test from client |

## Sources and next steps

- [Storage Spaces](https://learn.microsoft.com/en-us/windows-server/storage/spaces/spaces-overview) · Microsoft
- [NTFS permissions](https://learn.microsoft.com/en-us/windows/win32/filemg/ntfs-permissions) · Microsoft
- [SMB sharing](https://learn.microsoft.com/en-us/windows-server/storage/file-shaging/deploy-file-share-windows-server) · Microsoft
- [Windows course map](../../overview/docs/01-course-map.md] · [Windows logging book](../../logging/docs/README.md]
