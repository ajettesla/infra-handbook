# Windows terminal administration for Linux users

**Chapter 03 · Companion 03.02.1 — Practical Windows command-line administration**

[Main PowerShell lesson](powershell-complete.md) · [Command reference](command-reference.md) · [Course map](../../overview/docs/overview-complete.md#reading-order) · [Next advanced lesson: DSC](dsc.md)

> Expanded writing pass · Windows PowerShell 5.1 and Windows 11 / Windows Server 2022 or later member VM · PowerShell 7 and optional tools explicitly marked · live Windows lab validation pending.

This is the terminal-first bridge for an administrator who already manages Linux through Bash. Start with native Command Prompt and PowerShell, then look at Windows processes, services, sockets, routing, disks, users, packages, and logs. You do not need a graphical desktop to perform most operations; Server Core follows the same management interfaces with edition and role differences. Do not confuse Windows Terminal (the host window), CMD (cmd.exe), PowerShell (an object-oriented shell and automation engine), and individual programs such as diskpart.exe or netsh.exe.

Read [03.01](language-and-engine.md) for the engine and [03.02](command-reference.md) for detailed object, filtering and filesystem command behavior. The following workflows teach the routine operational commands before the specialized tools and advanced projects. Use the local console of a disposable lab member VM for changes; most inventory commands are read-only. Never run disk, network, permission, package, service or account changes against production merely to follow this chapter.

## 1. The Linux-to-Windows command map

| Linux task | PowerShell | Native Windows / other tool | Further study |
|---|---|---|---|
| pwd, cd, ls, find | Get-Location, Set-Location, Get-ChildItem | cd, dir, tree, where.exe | [Paths](command-reference.md#24-files-directories-and-provider-paths) |
| cat, head, tail, grep, sed, awk | Get-Content, Select-String, Where-Object, ForEach-Object, regex | type, more, find.exe, findstr.exe | [Search](command-reference.md#27-grep-style-search-filtering-and-extraction) |
| cp, mv, rm, mkdir, rmdir | Copy-Item, Move-Item, Remove-Item, New-Item | copy, move, ren, del, md, rd, robocopy.exe | [Files](command-reference.md#24-files-directories-and-provider-paths) |
| chmod, chown, getfacl, setfacl | Get-Acl, Set-Acl | icacls.exe, takeown.exe | [Permissions](#3-permissions-ownership-and-accounts) |
| useradd, passwd, chpasswd, groupadd, usermod, id | New-LocalUser, Set-LocalUser, New-LocalGroup, Add-LocalGroupMember | net user, net localgroup, whoami | [Accounts](#33-local-user-and-group-management) |
| fdisk, parted, lsblk, df, mount | Get-Disk, Get-Partition, Get-Volume, New-Partition, Format-Volume | diskpart.exe, mountvol.exe, fsutil.exe | [Disk administration](#4-disks-partitions-volumes-and-space) |
| ps, top, free, uptime | Get-Process, Get-Counter, Get-CimInstance | tasklist.exe, systeminfo.exe, typeperf.exe | [Processes](#5-processes-services-and-background-work) |
| kill, killall, jobs, nohup | Stop-Process, Start-Process, Start-Job, Wait-Job | taskkill.exe, schtasks.exe | [Background work](#54-background-jobs-versus-services-and-tasks) |
| systemctl, service | Get-Service, Start-Service, Stop-Service, CIM | sc.exe, net start/stop | [Services](#53-service-management-from-the-terminal) |
| ss, netstat, lsof -i | Get-NetTCPConnection, Get-NetUDPEndpoint | netstat.exe | [Sockets](#61-sockets-listeners-and-owning-processes) |
| ip addr, ip link, ip route, arp | Get-NetAdapter, Get-NetIPAddress, Get-NetRoute, Get-NetNeighbor | ipconfig.exe, route.exe, arp.exe, netsh.exe | [Network](#62-interface-address-route-and-dns-inventory) |
| ping, traceroute, dig, nslookup, nc -z | Test-Connection, Test-NetConnection, Resolve-DnsName | ping.exe, tracert.exe, nslookup.exe | [Connectivity](#64-network-connectivity-and-dns) |
| tcpdump | pktmon.exe (invoked by PowerShell) | Pktmon, optional TShark/dumpcap | [Capture](#65-packet-capture-and-packet-analysis) |
| journalctl, tail -f, logger | Get-WinEvent, Get-Content -Wait | wevtutil.exe, eventcreate.exe | [Logs](#7-logs-from-the-terminal) |
| apt-get, dnf, yum, rpm, dpkg | PackageManagement/PowerShellGet for corresponding provider/module | winget.exe, optional choco.exe, msiexec.exe, DISM | [Packages](#8-manage-software-and-powershell-packages) |
| crontab, systemd timers | ScheduledTasks cmdlets | schtasks.exe | [Task Scheduler](../../scheduled-tasks/docs/task-scheduler-reference.md) |
| sysctl, configuration files | Get/Set-ItemProperty, role-specific cmdlets and APIs | reg.exe, netsh.exe, powercfg.exe | [Registry](../../registry/docs/registry-complete.md) |

These are functional comparisons, not claims that the OS implementations are identical. For example Windows uses the NT security descriptor rather than Unix mode bits; a Windows service is registered with the Service Control Manager; EVTX is not the systemd journal database; winget and Chocolatey are not the OS component store.

## 2. Start at the terminal: working directory, files and output

### 2.1 Know what shell is executing the command

```powershell
$PSVersionTable
$Host.Name
(Get-Process -Id $PID).Path
Get-Location
whoami.exe /user
Get-Command ls,cat,sort,where,sc -All -ErrorAction SilentlyContinue
Get-Command where.exe,sort.exe,sc.exe -CommandType Application
```

Command Prompt's built-in commands are interpreted by cmd.exe. For example `dir` in PowerShell is an alias of Get-ChildItem, while `dir /a /s` is CMD syntax, so it is not portable between the two shells. Use the full PowerShell name, or explicitly call CMD to run an authorized fixed command such as `cmd.exe /d /c ver`. Don't construct CMD command strings from untrusted values. Use full paths/explicit executable names in automated tasks.

| Task | In CMD | In PowerShell |
|---|---|---|
| Current directory | cd | Get-Location |
| Change drive/path | cd /d C:\Lab | Set-Location -LiteralPath C:\Lab |
| List hidden and normal | dir /a | Get-ChildItem -Force |
| Recursive filenames | dir /s /b | Get-ChildItem -File -Recurse |
| View text | type app.txt, more app.txt | Get-Content -LiteralPath app.txt |
| Show environment variable | echo %TEMP% | $env:TEMP |
| Set process variable | set HB_MODE=demo | $env:HB_MODE='demo' |
| Command output to file | >, >> | Set-Content/Out-File or >, >> (encoding differs) |
| Successful native call | inspect %ERRORLEVEL% immediately | $LASTEXITCODE immediately |
| Command search | where.exe powershell.exe | Get-Command powershell.exe -All |
| Find full path | dir /s /b name.txt in chosen folder | Get-ChildItem -Filter name.txt -Recurse |

CMD's `setx` changes a persistent user or machine environment variable for future processes (limits and expansion matter); do not use it as an equivalent to Bash's temporary export. PowerShell environment values are per process and inherited by children. For persistent settings use the supported environment-variable APIs and test a fresh process. Avoid displaying complete environment dumps where credentials might be present.

### 2.2 A safe CMD mini-lab

Run in **cmd.exe**, not PowerShell, in a new disposable folder. The example uses a fixed path, so first check it doesn't exist. If it exists, choose another unused directory. No administrator privileges are needed.

```bat
set "HBLAB=%TEMP%\HBTerminalLab"
if exist "%HBLAB%" echo STOP: choose an unused folder
```

Continue only if the folder is absent:

```bat
md "%HBLAB%"
cd /d "%HBLAB%"
echo INFO starting> app.log
echo ERROR service failed>> app.log
echo INFO done>> app.log
dir /a
type app.log
find /i /n "error" app.log
find /c "INFO" app.log
findstr /i /n /l /c:"service failed" app.log
findstr /v /i /l "ERROR" app.log
copy app.log backup.log
fc app.log backup.log
ren backup.log renamed.log
tree /f
where powershell.exe
```

Expected: one error line, two matching INFO lines, and matching copies. Read the native program status immediately rather than checking after a later echo. `find` returns code 0 if found, 1 if not found, 2 for errors such as missing file or bad switches. `findstr` uses a smaller regex grammar than PowerShell/.NET; `/l` is literal, `/r` regex, `/i` ignore case, `/s` recurse, `/n` line number, `/v` inverse, `/m` file names, `/b` and `/e` match line start/end, `/x` whole line. Use `/c:"phrase"` for a phrase with spaces; `/l` explicitly disables regex. Read [find](https://learn.microsoft.com/windows-server/administration/windows-commands/find) and [findstr](https://learn.microsoft.com/windows-server/administration/windows-commands/findstr). For full regex and group extraction use [03.01 regex](language-and-engine.md#44-regular-expressions-from-first-principles).

Cleanup only these known files and leave the directory before removing it:

```bat
del app.log renamed.log
cd /d "%TEMP%"
rd "%HBLAB%"
set HBLAB=
```

Do not use `del /s /q` or `rd /s /q` on arbitrary paths. In CMD `for /f` tokenizes text lines using delimiter/tokens options, skipping blank lines by default; the loop variable is `%I` at an interactive prompt, `%%I` in a batch file. It is not a general CSV/XML parser. CMD `&&` and `||` chain success/failure; PowerShell 5.1 needs explicit status handling, PowerShell 7 supports pipeline chain operators.

### 2.3 Filter tables and native command output correctly

```mermaid
flowchart LR
    A["PowerShell cmdlet"] --> B["Typed objects"]
    B --> C["Where filter and Select fields"]
    C --> D["Sort / Group / Measure"]
    D --> E["Format-Table for display"]
    D --> F["CSV / JSON for automation"]
    G["Native executable"] --> H["Text stdout + exit code"]
    H --> I["Select-String or parse documented format"]
    I --> C
```

A common Linux approach is to parse the displayed table using awk. In PowerShell avoid formatting until the final display. Check which data type was returned:

```powershell
$p = Get-Process -Id $PID
$p | Get-Member
$p | Select-Object Id,Name,CPU,WorkingSet64
Get-Process | Where-Object WorkingSet64 -gt 100MB |
    Sort-Object WorkingSet64 -Descending |
    Select-Object -First 5 Id,Name,@{n='MiB';e={[math]::Round($_.WorkingSet64/1MB,1)}}
```

For actual text lines use [Select-String examples](command-reference.md#27-grep-style-search-filtering-and-extraction) and [regex](language-and-engine.md#44-regular-expressions-from-first-principles). Native `robocopy` has a documented nonzero success-status range; do not handle all native commands with a single generic failure code. Use `robocopy /?`, `/L` for listing-only preview, `/E` to copy subdirectories including empty ones, `/Z` restartable copying, `/R:n` retry count, `/W:n` wait; `/MIR` also deletes destination extras and is not a normal safe copy. Backup data/ACL copying has separate semantics. Read output and verify the destination before deleting a source.

## 3. Permissions, ownership and accounts

### 3.1 Why Windows has no exact chmod 755 equivalent

Unix file mode bits are a compact owner/group/other permission model (with further POSIX ACLs where configured). Windows has a security descriptor: owner SID, primary group SID, DACL (authorization entries), SACL (audit and other system entries). Each access control entry (ACE) grants or denies specified rights to a security identifier. Multiple groups can contribute to a token; inheritance, explicit entries, requested rights, share permissions and privileges all affect the result.

```mermaid
flowchart TD
    U["Account authenticates"] --> T["Token: user SID, group SIDs, privileges"]
    T --> R["Request Read / Write / Execute / Delete etc."]
    R --> A["Object's security descriptor / DACL"]
    A --> G{"Applicable access check"}
    G -->|Allow| O["Handle with granted rights"]
    G -->|Deny| E["Access denied"]
    O --> S["Audit if matching policy and SACL"]
```

Ownership is not the same as full control of file contents. Taking ownership alone does not automatically grant all data access. A previously opened handle normally retains its granted rights even if the ACL later changes. Changing a group membership doesn't rewrite every active token; sign-in or a fresh relevant authentication may be necessary. Read [04 Accounts and permissions](../../accounts/docs/accounts-complete.md) for token/effective access mechanics.

| Operation | Command and options |
|---|---|
| Current identity | whoami.exe /user, /groups, /priv, /all |
| View security descriptor | Get-Acl -LiteralPath path; inspect Owner, Access, Sddl; icacls.exe path |
| Grant explicit access | icacls.exe path /grant SID:rights |
| Replace explicit grant for this SID | /grant:r SID:rights (not a complete reset of every ACE) |
| Remove explicit grants / denies | /remove:g SID or /remove:d SID |
| Deny | /deny SID:rights; can cause broad unexpected denials, avoid routine use |
| Inheritance | /inheritance:e enable; :d disable and copy inherited ACEs; :r disable and remove inherited ACEs (check installed help) |
| Basic access | F full control, M modify, RX read/execute, R read, W write, D delete |
| Propagation flags | (OI) file/object inherit, (CI) container inherit, (IO) inherit-only, (NP) no propagate |
| Ownership | takeown.exe /f exact-file (optional /a for Administrators); icacls.exe /setowner approved-principal |
| Save/restore | icacls /save saves DACLs (not full ownership/SACL/file data); /restore applies DACL backup relative to appropriate parent |
| Programmatic ACL | Get-Acl, FileSystemAccessRule, AddAccessRule/SetAccessRule, Set-Acl -AclObject; inspect actual DACL first |

A numeric SID in icacls needs a leading asterisk (e.g. *S-1-5-32-545 for built-in Users). Resolve the intended principal exactly. A local user and a domain user can have the same display name and different SID. The /t recursive option can affect a whole tree; never run it on C:\ or production shares without change plan, backup and verification.

### 3.2 Lab: inspect, grant, verify and restore on one new file

Use only artificial content, a new GUID directory and an NTFS volume with normal ACL support. This exercise grants **read** of the new synthetic file to the built-in Users group. It does not delegate administrative rights or alter any existing resource. Compare explicit ACEs rather than testing with the already privileged owner.

```powershell
$root = Join-Path $env:TEMP ('HBACL-'+[guid]::NewGuid().ToString('N'))
$null = New-Item -ItemType Directory -Path $root -ErrorAction Stop
$file = Join-Path $root 'example.txt'
$before = $null
try {
    Set-Content -LiteralPath $file -Value 'Artificial lab data only' -ErrorAction Stop
    $before = Get-Acl -LiteralPath $file -ErrorAction Stop
    $before | Select-Object Owner,AreAccessRulesProtected,Sddl
    $before.Access | Select-Object IdentityReference,FileSystemRights,AccessControlType,IsInherited
    icacls.exe $file /grant:r '*S-1-5-32-545:R'
    if ($LASTEXITCODE -ne 0) { throw 'ACL grant failed' }
    $after = Get-Acl -LiteralPath $file -ErrorAction Stop
    $after.Access | Select-Object IdentityReference,FileSystemRights,AccessControlType,IsInherited
    # Restore the captured access descriptor of this newly created file only.
    Set-Acl -LiteralPath $file -AclObject $before -ErrorAction Stop
    (Get-Acl -LiteralPath $file).Access | Select-Object IdentityReference,FileSystemRights,IsInherited
    # Repeat by using an ACL object rather than a native utility.
    $acl = Get-Acl -LiteralPath $file -ErrorAction Stop
    $sid = [System.Security.Principal.SecurityIdentifier]::new('S-1-5-32-545')
    $rule = [System.Security.AccessControl.FileSystemAccessRule]::new(
        $sid,[System.Security.AccessControl.FileSystemRights]::Read,
        [System.Security.AccessControl.AccessControlType]::Allow)
    $acl.AddAccessRule($rule)
    Set-Acl -LiteralPath $file -AclObject $acl -ErrorAction Stop
    Get-Acl -LiteralPath $file | Select-Object Owner,AccessToString
} finally {
    if ($before -and (Test-Path -LiteralPath $file)) {
        Set-Acl -LiteralPath $file -AclObject $before -ErrorAction Stop
    }
    Remove-Item -LiteralPath $root -Recurse -ErrorAction Stop
}
```

Get-Acl returns descriptor data; the rule is modified in memory until Set-Acl applies it. The original descriptor captured here is used as lab restoration, not a full enterprise backup; reading SACL requires appropriate audit privilege. The user who executes this script may already have access through owner/group/inherited rights, so a real effective-access test requires a distinct authorized test identity and accessible parent path. For an owner change, use `takeown.exe /f <exact-file>` or `icacls.exe <exact-file> /setowner <approved-user>` only on a disposable file and only after learning the necessary rights and restoration plan. Do not use /r or /t to take ownership of protected Windows files.

### 3.3 Local user and group management

Windows stores normal local users/groups in the Security Account Manager (SAM). AD domain controllers use directory accounts rather than a normal member-server local user database. Use 64-bit Windows PowerShell on a client/member machine with Microsoft.PowerShell.LocalAccounts installed; not a domain controller. Administrative rights and password policy apply.

| Linux concept | PowerShell command | Native CMD equivalent |
|---|---|---|
| List users | Get-LocalUser | net user |
| List groups | Get-LocalGroup | net localgroup |
| Inspect membership | Get-LocalGroupMember -Group group | net localgroup group |
| Create user | New-LocalUser -Name ... -Password SecureString | net user name * /add |
| Create group | New-LocalGroup -Name ... | net localgroup group /add |
| Add supplementary membership | Add-LocalGroupMember -Group ... -Member ... | net localgroup group MACHINE\user /add |
| Remove membership | Remove-LocalGroupMember | net localgroup group MACHINE\user /delete |
| Disable/enable | Disable-LocalUser / Enable-LocalUser | net user name /active:no or /active:yes |
| Administrator password reset | Set-LocalUser -Name ... -Password SecureString | net user name * |
| Rename | Rename-LocalUser / Rename-LocalGroup | use supported PowerShell cmdlet |
| Delete | Remove-LocalUser / Remove-LocalGroup | net user name /delete; net localgroup group /delete |
| Account policy inspection | effective local/domain policy; net accounts | net accounts (read only) |

The Linux `passwd` self-service password-change operation (old password + new) differs from an administrator reset (`chpasswd` is usually administrative). For a signed-in Windows user's own password, use Ctrl+Alt+Delete → Change a password (in RDP usually Ctrl+Alt+End) and the approved identity system. An administrative reset is not equivalent to verifying the old password; it can affect access to protected data under that identity. Never place passwords directly in command lines, scripts, logs or transcripts. `net user name *` prompts rather than putting the password in a command; use it only for a known authorized identity.

#### Lab: create a disabled local account, group, check SID and cleanup

Elevated shell on an isolated member VM. No Administrators group modification. The account remains disabled throughout; no login test is performed. Each operation targets an object uniquely created for this run.

```powershell
$suffix = [guid]::NewGuid().ToString('N').Substring(0,8)
$userName = 'HBUsr'+$suffix
$groupName = 'HBGrp'+$suffix
if (Get-LocalUser -Name $userName -ErrorAction SilentlyContinue) { throw 'Existing user' }
if (Get-LocalGroup -Name $groupName -ErrorAction SilentlyContinue) { throw 'Existing group' }
$u = $null; $g = $null
try {
    $password = Read-Host 'Enter distinct disposable lab password' -AsSecureString
    $u = New-LocalUser -Name $userName -Password $password -Disabled -Description 'Disposable terminal lab' -ErrorAction Stop
    $g = New-LocalGroup -Name $groupName -Description 'Disposable terminal lab group' -ErrorAction Stop
    Add-LocalGroupMember -SID $g.SID -Member $u -ErrorAction Stop
    Get-LocalUser -SID $u.SID | Select-Object Name,SID,Enabled,PasswordLastSet
    Get-LocalGroupMember -SID $g.SID | Select-Object Name,SID,ObjectClass,PrincipalSource
    # Optional authorized administrative reset for just the disabled lab account.
    $newPassword = Read-Host 'Enter replacement disposable lab password' -AsSecureString
    Set-LocalUser -SID $u.SID -Password $newPassword -ErrorAction Stop
    Get-LocalUser -SID $u.SID | Select-Object Name,Enabled,PasswordLastSet
    Remove-LocalGroupMember -SID $g.SID -Member $u -ErrorAction Stop
    Get-LocalGroupMember -SID $g.SID
} finally {
    if ($u) { Remove-LocalUser -SID $u.SID -ErrorAction Continue }
    if ($g) { Remove-LocalGroup -SID $g.SID -ErrorAction Continue }
    Remove-Variable -Name password,newPassword -ErrorAction SilentlyContinue
}
```

Expect distinct SIDs, disabled user, one membership before removal, updated PasswordLastSet after reset and no group members after removal. Inspect cleanup errors; verify both created names are absent. In CMD on a member, equivalent creation would use an unused name, `net user HBTestUser * /add /active:no`, `net localgroup HBTestGroup /add`, `net localgroup HBTestGroup COMPUTERNAME\HBTestUser /add`; replace COMPUTERNAME with the actual local host and run only the corresponding isolated workflow, **not both examples**. For reset use `net user HBTestUser *`, for cleanup remove the exact membership, delete the created user/group. Never add /domain just to make a failed local command run. See [Chapter 04](../../accounts/docs/accounts-complete.md) and [AD DS](../../active-directory/docs/active-directory-complete.md).

## 4. Disks, partitions, volumes and space

### 4.1 Read the actual storage topology

Linux `lsblk` shows block devices, `df` filesystem capacity, `du` directory/file capacity, `mount` attaches filesystems. Windows separates disk, partition, volume, filesystem and drive letter/mount path. Disk number and drive letter can change; a missing drive letter does not mean a partition is unused. Before change identify the unique disk ID, serial/size, bus and role.

```powershell
Get-Disk | Select-Object Number,FriendlyName,SerialNumber,UniqueId,Size,PartitionStyle,IsBoot,IsSystem,IsOffline,IsReadOnly
Get-Partition | Select-Object DiskNumber,PartitionNumber,DriveLetter,Offset,Size,Type
Get-Volume | Select-Object DriveLetter,FileSystemLabel,FileSystem,HealthStatus,
    @{n='SizeGiB';e={[math]::Round($_.Size/1GB,2)}},
    @{n='FreeGiB';e={[math]::Round($_.SizeRemaining/1GB,2)}}
Get-PSDrive -PSProvider FileSystem
Get-Partition -DriveLetter C | Get-Disk
mountvol.exe
```

Directory usage requires enumerating authorized files, can miss protected files, junctions, alternate streams and deduplicated/sparse allocations, and may be expensive. Limit it to a known lab folder:

```powershell
Get-ChildItem -LiteralPath $env:TEMP -File -ErrorAction Stop |
    Measure-Object -Property Length -Sum
```

This sums logical lengths of only immediate files, not filesystem allocated bytes. Do not recurse all of C:\ to estimate disk space.

### 4.2 DiskPart command language and PowerShell Storage module

DiskPart is a stateful native interpreter, not a PowerShell cmdlet. Run elevated at console, inspect help and choose the approved lab disk by identity. Inside DiskPart:

```text
diskpart
list disk
list volume
select disk N
detail disk
list partition
exit
```

Replace N with the confirmed **disposable disk** number. Selection changes DiskPart focus but is not formatting. Each subsequent command operates on selected disk, partition or volume. Use `help` or `help <command>` inside the interpreter. DiskPart scripts use `diskpart /s <reviewed-file>` and are especially dangerous if hard-coded disk numbers change; do not run automated disk scripts against unidentified devices.

| DiskPart | PowerShell counterpart | Impact |
|---|---|---|
| list disk, detail disk | Get-Disk | Read inventory |
| list partition | Get-Partition | Read partitions |
| list volume | Get-Volume | Read volumes |
| online disk / offline disk | Set-Disk -IsOffline false/true | Changes availability |
| attributes disk | Get-Disk / Set-Disk -IsReadOnly | Read/change flags |
| convert gpt / mbr | Initialize-Disk -PartitionStyle GPT/MBR for RAW disk | Writes partition metadata; prerequisites differ |
| create partition primary | New-Partition | Allocate partition |
| format fs=ntfs quick | Format-Volume -FileSystem NTFS | Creates filesystem; existing content affected |
| assign letter | Set-Partition -NewDriveLetter / Add-PartitionAccessPath | Assign access path |
| extend / shrink | Resize-Partition, Get-PartitionSupportedSize | Changes size, verify FS and free space |
| remove letter | Remove-PartitionAccessPath | Remove access mapping |
| delete partition / clean / clean all | Remove-Partition / Clear-Disk | Destructive; no routine use |

#### Worked terminal procedure on an additional new empty VHD only

First complete [deployment disk safety](../../basics/docs/windows-deployment.md#71-prepare-gpt-partitions-safely-alternative-to-setup-created-layout) and [storage disposable disk exercise](../../storage/docs/storage-complete.md#21-initialize-and-format-a-data-disk). Attach a dedicated blank virtual disk to a disposable VM, and record its expected unique ID and size. Ensure it is not boot/system, has no partitions and no data; confirm from console. If uncertain, stop. The following script previews choices and shows exact commands only as comments; uncomment approved state changes deliberately after verifying the identity.

```powershell
$id = Read-Host 'UniqueId of newly attached disposable RAW disk'
$disk = @(Get-Disk -UniqueId $id -ErrorAction Stop)
if ($disk.Count -ne 1 -or $disk[0].IsBoot -or $disk[0].IsSystem -or
    $disk[0].PartitionStyle -ne 'RAW' -or $disk[0].IsOffline -or $disk[0].IsReadOnly) {
    throw 'Not a single online writable RAW non-system disk'
}
$disk[0] | Format-List Number,UniqueId,SerialNumber,Size,PartitionStyle,IsBoot,IsSystem
# After separate verification of exact lab identity and empty disk:
# Initialize-Disk -UniqueId $id -PartitionStyle GPT -Confirm -ErrorAction Stop
# $verified = Get-Disk -UniqueId $id -ErrorAction Stop
# $partition = New-Partition -DiskNumber $verified.Number -UseMaximumSize -AssignDriveLetter -ErrorAction Stop
# Format-Volume -Partition $partition -FileSystem NTFS -NewFileSystemLabel HBData -Confirm -ErrorAction Stop
# $partition | Get-Volume
```

Equivalent DiskPart procedure only on a confirmed suitable blank disk, after selection and detail verification: convert gpt if needed/supported for the selected empty disk, create partition primary, format fs=ntfs quick label=HBData, assign, list volume. Do not use clean to make an ambiguous target acceptable. Do not execute both methods. Restore by detaching/discarding only the new VM-owned disk according to the lab plan. These operations are not a reversible "preview". [Chapter 08 Storage](../../storage/docs/storage-complete.md) covers block/volume layers, NTFS, shares and advanced storage.

## 5. Processes, services and background work

### 5.1 Inventory processes like ps, top and free

```powershell
Get-Process | Select-Object -First 10 Id,ProcessName,CPU,WorkingSet64,Handles
Get-Process -Id $PID | Select-Object Id,ProcessName,StartTime,TotalProcessorTime,WorkingSet64,PrivateMemorySize64,Threads
Get-CimInstance Win32_Process | Select-Object -First 10 ProcessId,ParentProcessId,Name,CreationDate
tasklist.exe
tasklist.exe /fi 'PID eq 4'
tasklist.exe /svc
Get-CimInstance Win32_OperatingSystem |
    Select-Object LastBootUpTime,TotalVisibleMemorySize,FreePhysicalMemory
```

`Get-Process CPU` is accumulated processor seconds across the lifetime of the process, not current CPU percent. WorkingSet64 is resident memory and PrivateMemorySize64 relates to private commit; shared working sets may be double counted. The thread is the scheduling entity, a Windows process contains threads and handles. For actual top-like sampling:

```powershell
# Three bounded snapshots, using formatted CIM performance counters.
for ($i=1; $i -le 3; $i++) {
    Get-Date
    Get-CimInstance Win32_PerfFormattedData_PerfProc_Process |
        Where-Object { $_.Name -notin @('_Total','Idle') -and $_.IDProcess -ne 0 } |
        Sort-Object PercentProcessorTime -Descending |
        Select-Object -First 8 Name,IDProcess,PercentProcessorTime,
            @{n='WorkingSetMiB';e={[math]::Round($_.WorkingSet/1MB,1)}} |
        Format-Table -AutoSize
    if ($i -lt 3) { Start-Sleep -Seconds 2 }
}
# English counter names; discover via Get-Counter -ListSet on localized hosts.
Get-Counter '\Processor(_Total)\% Processor Time','\Memory\Available MBytes' -SampleInterval 2 -MaxSamples 3
```

Performance counters can be unavailable, localized, or return changing process instances; PercentProcessorTime for a process can exceed 100 across logical processors, not a normalized whole-host fraction. Correlate process names with IDProcess in the same sample. Use `Get-CimInstance Win32_PerfFormattedData_PerfOS_Memory`, `Get-Counter -ListSet Memory`, and `typeperf.exe -q` to discover resource metrics. For higher fidelity, [Chapter 02 Internals](../../internals/docs/internals-complete.md) explains cpu scheduling, memory, handle counts, counters and ETW. Task Manager, Resource Monitor, Process Explorer and PerfMon are optional interfaces for the same questions, not prerequisites for terminal administration.

### 5.2 Process start, termination, parent/child and "zombies"

Linux zombies are exited children whose parent has not collected their exit status via wait. Windows has no directly equivalent Unix process-table zombie state or general waitpid-reaping requirement. When a Windows process exits, its execution ends and many resources are reclaimed. A signaled process object, exit code and some metadata can remain while another process holds an open handle to the object. Outstanding kernel references can retain objects independently of a running process. Do not call a hung process, suspended thread, orphaned child or TIME_WAIT socket a zombie. A child can outlive its parent; parent PID may be stale or reused. Job objects can group processes and define supported lifetime/resource policies. Compare PID plus creation time, not PID alone.

```mermaid
stateDiagram-v2
    [*] --> Running: creation
    Running --> Waiting: thread waits for work
    Waiting --> Running: thread becomes runnable
    Running --> Exited: normal return or termination
    Waiting --> Exited: process termination
    Exited --> ReferencedObject: external handle still open
    Exited --> Reclaimed: no references
    ReferencedObject --> Reclaimed: final reference released
    Reclaimed --> [*]
```

This is a teaching simplification: Windows schedules thread states; not every process has a single Running/Waiting state. Inspect only your own harmless child:

```powershell
$exe = (Get-Command powershell.exe -CommandType Application -ErrorAction Stop).Source
$child = Start-Process -FilePath $exe -ArgumentList '-NoProfile','-NonInteractive','-Command','Start-Sleep -Seconds 5' -PassThru
try {
    Get-CimInstance Win32_Process -Filter "ProcessId=$($child.Id)" |
        Select-Object ProcessId,ParentProcessId,CreationDate,Name
    if (-not $child.WaitForExit(15000)) { throw 'Child did not exit in time' }
    $child.Refresh()
    [pscustomobject]@{Id=$child.Id;HasExited=$child.HasExited;ExitCode=$child.ExitCode}
} finally {
    if (-not $child.HasExited) { Stop-Process -InputObject $child -ErrorAction Stop }
    $child.Dispose()
}
```

The child exits normally and parent can inspect its exit code while the process object is available. WaitForExit bounds the wait, does not terminate. The cleanup terminates only the created process if it is unexpectedly still running. `Get-Process -Id` may fail after exit; never terminate by a historical PID without revalidating identity. See [Microsoft process termination](https://learn.microsoft.com/en-us/windows/win32/procthread/terminating-a-process).

| Operation | PowerShell | Native |
|---|---|---|
| Find PID/name | Get-Process -Id/-Name | tasklist /fi "PID eq N", /fo csv, /v |
| Start executable | Start-Process -FilePath -ArgumentList -WorkingDirectory -PassThru | start (CMD built-in) |
| Wait for exit | Wait-Process -Id/-InputObject -Timeout | wait through owning application or process API |
| Stop exact owned process | Stop-Process -InputObject or -Id with verified creation | taskkill /pid N; /t includes descendants, /f forces termination |
| Service-to-PID association | Get-CimInstance Win32_Service -Filter ... | tasklist /svc, sc.exe queryex |

Use normal application shutdown when available; process termination is not service stop, and can lose data. Do not kill multiple processes by image name merely because they look similar.

### 5.3 Service management from the terminal

Linux systemctl manages service units; Windows Service Control Manager (SCM) controls registered services. Some own a process; others share a host; kernel drivers are a separate service type. A service may be demand-started/triggers; stopped does not inherently mean failed.

```powershell
Get-Service | Group-Object Status
Get-Service | Where-Object Status -eq Running | Select-Object -First 10 Name,DisplayName,Status
Get-Service -Name W32Time | Select-Object Name,Status,StartType
Get-Service -Name W32Time -RequiredServices
Get-CimInstance Win32_Service -Filter "Name='W32Time'" |
    Select-Object Name,State,StartMode,StartName,ProcessId,PathName
sc.exe query W32Time
sc.exe qc W32Time
sc.exe queryex W32Time
sc.exe qfailure W32Time
sc.exe qtriggerinfo W32Time
```

Name is the service's SCM identifier; DisplayName is presentation. PathName is configured executable command line; StartName configured identity, not proof of currently running token. Queryex adds process status including PID. qc queries startup config, qfailure failure actions, qtriggerinfo triggers.

| systemctl action | PowerShell / native |
|---|---|
| status / list-units | Get-Service -Name, Get-CimInstance Win32_Service, sc.exe query/queryex |
| start / stop / restart | Start-Service / Stop-Service / Restart-Service -Name exact-service |
| enable / disable | Set-Service -StartupType Automatic/Disabled (startup semantics differ) |
| show configuration | sc.exe qc, Get-CimInstance Win32_Service, Get-ItemProperty on approved service key |
| show dependencies | Get-Service -RequiredServices/-DependentServices, sc.exe enumdepend |
| show service logs | Get-WinEvent channel/provider/time filters (not one universal -u service selector) |

For read-only inspection use the actual commands above; for configuration and safe rollback use [05 Services](../../services/docs/services-complete.md). Do not stop WinRM, scheduling, Event Log, Defender or network services casually. Restore the exact prior startup configuration and runtime state if changing an approved lab service; do not always set Automatic. `sc.exe` has native syntax including required spaces after options like `start=`; PowerShell `sc` may be an alias for Set-Content. A background program is not a service simply because its window is hidden.

### 5.4 Background jobs versus services and tasks

| Need | Mechanism | Lifetime |
|---|---|---|
| Keep prompt free while working | Start-Job, PS7 Start-ThreadJob | Job tied to engine/session management; not durable service |
| Launch separate executable | Start-Process -PassThru | Child process with independent lifecycle, environment, identity and session limitations |
| Persistent managed application | Installed supported Windows service | SCM supervises lifecycle, identity, dependencies and recovery |
| Repeated/on-boot/noninteractive job | Task Scheduler / schtasks.exe | Configured task with explicit action, principal, trigger, conditions |
| Concurrent read-only workers | Runspaces / ForEach-Object -Parallel (PS7) | In-process execution contexts; bounded concurrency |

```powershell
$j = Start-Job -Name HBBackground -ScriptBlock {
    1..3 | ForEach-Object { [pscustomobject]@{Sample=$_;Utc=[datetime]::UtcNow}; Start-Sleep -Seconds 1 }
}
try {
    if (-not (Wait-Job -Job $j -Timeout 20)) { throw 'Job wait expired' }
    $result = @(Receive-Job -Job $j -ErrorAction Stop)
    if ($j.State -ne 'Completed' -or $result.Count -ne 3) { throw 'Job failed or incomplete output' }
    $result
} finally {
    if ($j.State -notin 'Completed','Failed','Stopped') { Stop-Job -Job $j }
    Remove-Job -Job $j
}
```

`Get-Job` shows jobs in the session; Receive-Job retrieves output; `-Keep` retains already read results, so repeated collection can duplicate rows; Wait-Job -Timeout doesn't stop execution. Do not use Start-Job as nohup or assume it survives terminating the parent shell. For deliberate scheduled background log collection see [06 Task Scheduler](../../scheduled-tasks/docs/task-scheduler-reference.md), [runspaces](runspaces.md) and the following log section. A random executable cannot simply be registered as a functioning Windows service unless it implements the required service control interface or uses an approved wrapper design.

## 6. Network management from the terminal

### 6.1 Sockets, listeners and owning processes

`ss -tulnp` in Linux answers "what listening sockets and process owners exist?" In Windows use TCP and UDP cmdlets separately. TCP is connection-oriented; a UDP local endpoint does not have a TCP-style Listen/Established/TIME_WAIT state. A TCP LISTEN socket only indicates a local bind/listen; it does not prove useful reachability through firewall, routing and application authorization.

```powershell
netstat.exe -ano
netstat.exe -ano -p tcp
netstat.exe -ano -p udp
Get-NetTCPConnection -State Listen |
    Select-Object LocalAddress,LocalPort,State,OwningProcess
Get-NetTCPConnection -State Established |
    Select-Object LocalAddress,LocalPort,RemoteAddress,RemotePort,State,OwningProcess
Get-NetUDPEndpoint | Select-Object LocalAddress,LocalPort,OwningProcess
Get-NetTCPConnection |
    Group-Object State -NoElement | Sort-Object Count -Descending
Get-NetTCPConnection -State Listen | Where-Object LocalPort -eq 443
```

| netstat option | Meaning |
|---|---|
| -a | All connections and listening ports |
| -n | Numeric addresses/ports (avoid name resolution) |
| -o | Owning PID |
| -b | Attempt associated executable/component information (elevation often required; slower) |
| -p tcp/udp/tcpv6/udpv6 | Protocol filter |
| -r | Routing table |
| -s | Protocol statistics |
| interval | Repeat display periodically; Ctrl+C to stop |

`Get-NetTCPConnection` has filters `-LocalAddress`, `-LocalPort`, `-RemoteAddress`, `-RemotePort`, `-State`, `-OwningProcess`, and supported CIM session options. `Get-NetUDPEndpoint` exposes local address/port and process, not an established connection list. `0.0.0.0` and `::` may represent wildcard binds for the corresponding family; `127.0.0.1` / `::1` loopback only; actual dual-stack behavior depends on socket config. TCP TIME_WAIT is protocol cleanup state, not a zombie process; a row may lack a currently attributable live PID. Connections disappear and PIDs get reused, so keep timestamps and verify fresh process info.

#### Lab: open and close a local-only socket

This loopback-only test uses an ephemeral assigned port, no firewall change, no external network access and no application data. It demonstrates the listener/PID relationship:

```powershell
$listener = [System.Net.Sockets.TcpListener]::new([System.Net.IPAddress]::Loopback,0)
try {
    $listener.Start()
    $port = $listener.LocalEndpoint.Port
    Get-NetTCPConnection -LocalAddress 127.0.0.1 -LocalPort $port -State Listen -OwningProcess $PID |
        Select-Object LocalAddress,LocalPort,State,OwningProcess
    Get-Process -Id $PID | Select-Object Id,ProcessName,StartTime
    # Native text for comparison; exact fields preferable to substring matches.
    netstat.exe -ano | Select-String -SimpleMatch "127.0.0.1:$port "
    Test-NetConnection -ComputerName 127.0.0.1 -Port $port -InformationLevel Detailed
} finally {
    $listener.Stop()
}
Get-NetTCPConnection -LocalPort $port -State Listen -ErrorAction SilentlyContinue
```

Expected: loopback LISTEN row with the PowerShell PID and successful local TCP test while listener runs. After Stop no matching listener from this lab; ephemeral port may later be reused. For a production endpoint first identify socket, owning process creation time, installed service(s) if any, binding, route, firewall and authorized application protocol. For connections of a shared service host, `tasklist /svc` and `Get-CimInstance Win32_Service -Filter "ProcessId=..."` list associated services; they do not by themselves prove which one owns a given socket.

### 6.2 Interface, address, route and DNS inventory

```mermaid
flowchart LR
    A["Adapter / interface index"] --> I["IPv4 / IPv6 address + prefix"]
    I --> R["Routing table and next hop"]
    R --> N["Neighbor cache / gateway resolution"]
    I --> D["DNS client servers and suffixes"]
    D --> C["Resolve destination name"]
    C --> R
    N --> T["TCP / UDP sockets"]
    T --> P["Owning Windows process"]
```

```powershell
Get-NetAdapter | Select-Object Name,InterfaceIndex,Status,MacAddress,LinkSpeed,InterfaceDescription
Get-NetIPConfiguration -Detailed
Get-NetIPInterface -AddressFamily IPv4 |
    Select-Object InterfaceAlias,InterfaceIndex,Dhcp,InterfaceMetric,ConnectionState
Get-NetIPAddress -AddressFamily IPv4 |
    Select-Object InterfaceAlias,InterfaceIndex,IPAddress,PrefixLength,AddressState,PrefixOrigin
Get-NetRoute -AddressFamily IPv4 |
    Select-Object DestinationPrefix,NextHop,InterfaceIndex,RouteMetric,PolicyStore
Get-NetNeighbor -AddressFamily IPv4 | Select-Object InterfaceIndex,IPAddress,LinkLayerAddress,State
Get-DnsClientServerAddress -AddressFamily IPv4
Get-DnsClientCache
ipconfig.exe /all
route.exe print
arp.exe -a
netsh.exe interface ipv4 show config
```

InterfaceIndex connects adapter, IP interface, addresses, route and DNS records while that interface exists. A physical adapter and virtual/tunnel adapters need not all be configured alike. DHCP addresses, link-local/APIPA, static address, route metric and prefix length are independent. Choose the longest applicable prefix and then relevant route/interface metrics as Windows implements selection; inspect chosen path using Test-NetConnection diagnostics. DNS configuration does not create a route. ARP maps IPv4 on-link next hop to link address, IPv6 uses neighbor discovery. Do not clear caches or disable adapters merely because a query fails.

### 6.3 Configure a lab IP interface through PowerShell

Compare Linux `ip addr add` / `ip link set` / `ip route add` with Windows cmdlets:

| Change | Windows command |
|---|---|
| Enable/disable exact adapter | Enable-NetAdapter -Name / Disable-NetAdapter -Name (disconnect risk) |
| Configure DHCP | Set-NetIPInterface -InterfaceIndex N -AddressFamily IPv4 -Dhcp Enabled/Disabled |
| Configure IPv4 | New-NetIPAddress -InterfaceIndex N -IPAddress address -PrefixLength 24 (optional -DefaultGateway) |
| Update/remove exact IP | Set-NetIPAddress / Remove-NetIPAddress with IP and interface selectors |
| Add/remove specific route | New-NetRoute / Remove-NetRoute -DestinationPrefix ... -InterfaceIndex N -NextHop ... |
| DNS server list | Set-DnsClientServerAddress -InterfaceIndex N -ServerAddresses ... |
| Restore automatic DNS | Set-DnsClientServerAddress -InterfaceIndex N -ResetServerAddresses (only if baseline used automatic DNS) |
| Renew/release DHCP | ipconfig.exe /renew /release with adapter selector; disruptive |
| Interface MTU/metric | Set-NetIPInterface -InterfaceIndex N -NlMtuBytes / -InterfaceMetric (where supported) |

**Practice:** Use two newly provisioned VMs on an isolated virtual network, each with a separate lab-only NIC; keep console access and a different management NIC. Use documentation range 192.0.2.0/24 only on isolated segments. Assign peer 192.0.2.20/24 and local 192.0.2.10/24 (with no default gateway for this same-subnet exercise). Do not configure a production NIC, VPN, DHCP-managed server or the only remote management interface. Capture actual baseline before writing.

```powershell
Get-NetAdapter | Select-Object Name,InterfaceIndex,Status,InterfaceDescription
$ifIndex = [int](Read-Host 'Index of separate disposable lab NIC')
Get-NetIPConfiguration -InterfaceIndex $ifIndex -Detailed
Get-NetIPInterface -InterfaceIndex $ifIndex -AddressFamily IPv4
Get-NetIPAddress -InterfaceIndex $ifIndex -AddressFamily IPv4
Get-NetRoute -InterfaceIndex $ifIndex -AddressFamily IPv4
Get-DnsClientServerAddress -InterfaceIndex $ifIndex -AddressFamily IPv4
netsh.exe interface ipv4 show dnsservers
```

Only proceed after verifying the actual adapter and its baseline: a separately provisioned disposable DHCP-enabled NIC with no required static settings, no existing lab address/route, no active management path, and automatic DNS. On that isolated NIC, run these commands (elevated) deliberately, first preview where supported. New-NetIPAddress can disable DHCP automatically on the selected interface.

```powershell
# Controlled lab only; replace no other adapter.
# Set-NetIPInterface -InterfaceIndex $ifIndex -AddressFamily IPv4 -Dhcp Disabled -ErrorAction Stop
# New-NetIPAddress -InterfaceIndex $ifIndex -IPAddress '192.0.2.10' -PrefixLength 24 -ErrorAction Stop
# Get-NetIPConfiguration -InterfaceIndex $ifIndex
# Test-NetConnection -ComputerName '192.0.2.20' -InformationLevel Detailed
# Optional only if a real lab router is at 192.0.2.1 and serves that destination:
# New-NetRoute -InterfaceIndex $ifIndex -DestinationPrefix '198.51.100.0/24' -NextHop '192.0.2.1' -RouteMetric 10
# Optional only if an actual lab DNS server exists at 192.0.2.53:
# Set-DnsClientServerAddress -InterfaceIndex $ifIndex -ServerAddresses '192.0.2.53'
```

Expected same-subnet connected route after address assignment. Confirm address state Preferred (duplicate-address detection can take time), actual source/interface, reachability of authorized peer, and route selection. If the peer blocks ICMP, a TCP application test may still succeed; ICMP failure alone is not proof of no route. Adding another default gateway can break management; this lab intentionally uses no default route. Static DNS overrides DHCP DNS on the chosen interface.

Restore the exact baseline: remove only the route if you created it, remove only the new exact address, restore DHCP and DNS automatic only because these were verified as baseline. Recheck adapter/interface/addresses/routes/DNS and management path afterward.

```powershell
# Only if each matching entry was created by this lab:
# Remove-NetRoute -InterfaceIndex $ifIndex -DestinationPrefix '198.51.100.0/24' -NextHop '192.0.2.1' -Confirm
# Remove-NetIPAddress -InterfaceIndex $ifIndex -IPAddress '192.0.2.10' -Confirm
# Set-NetIPInterface -InterfaceIndex $ifIndex -AddressFamily IPv4 -Dhcp Enabled
# Set-DnsClientServerAddress -InterfaceIndex $ifIndex -ResetServerAddresses
Get-NetIPConfiguration -InterfaceIndex $ifIndex -Detailed
```

To change physical link administration (like ip link set up/down), use Get-NetAdapter and Enable-NetAdapter / Disable-NetAdapter -Name exact-adapter. These operations change the adapter rather than its IP configuration. Do not disable your management NIC; only test on the verified spare lab adapter and restore its previous state. For DHCP lease renewal, use ipconfig.exe /renew with the exact adapter name (only on a DHCP interface). Use `netsh interface ipv4 set address` / `set dnsservers` or `add route` as alternate native workflows, not simultaneous competing changes. The detailed contextual help, parameters and configuration stores are in [Netsh from first principles](../../tools/docs/netsh.md); protocol, DNS/DHCP, routing material in [09 Networking](../../networking/docs/networking.md). Address/route persistence varies by cmdlet/PolicyStore and OS version; verify before/after reboot when persistence is part of the change. Do not use wildcard selectors in write operations.

### 6.4 Network connectivity and DNS

```powershell
Test-Connection -ComputerName localhost -Count 2
Test-NetConnection -ComputerName 127.0.0.1 -Port 135 -InformationLevel Detailed
# Use actual approved lab names/addresses after setup:
# Resolve-DnsName fs01.lab.example -Type A -Server 192.0.2.53
# Resolve-DnsName _ldap._tcp.dc._msdcs.lab.example -Type SRV
# Test-NetConnection -ComputerName fs01.lab.example -Port 445
# tracert.exe -d 192.0.2.20
# pathping.exe -n 192.0.2.20
```

Port 135 is an example of a local connection test, not proof an RPC service is correctly configured or remotely reachable. Test-NetConnection fields include source address, interface alias, remote address/port and TcpTestSucceeded; use boolean property rather than grepping text. Resolve-DnsName returns resource record objects; `-Type` chooses record kind, `-Server` uses specified resolver, and `-DnsOnly` avoids other resolution paths where supported. `nslookup.exe`, tracert and pathping are native utilities with separate timing and diagnostic behavior; routers may rate-limit ICMP. Inspect effective firewall with `Get-NetFirewallProfile` and `Get-NetFirewallRule -PolicyStore ActiveStore`; rule presence alone is not packet-match proof. See [Network diagnostic tools](../../tools/docs/network-diagnostics.md).

### 6.5 Packet capture and packet analysis

Socket inventory answers which endpoints exist now. Packet capture answers which traffic traversed a specific capture point. Windows inbox Packet Monitor, `pktmon.exe`, can observe packets at network stack components, including drops. It is not a live packet-text clone of tcpdump; record ETL, then convert to text or PCAPNG for analysis. For Wireshark command-line capture, optional dumpcap/TShark with approved Npcap is a separate installation. Never capture other people's traffic, credentials or production payload without authorization and approved retention/handling.

```mermaid
flowchart LR
    A["Authorized traffic on selected lab NIC"] --> B["Pktmon filter and capture point"]
    B --> C["Bounded ETL file"]
    C --> D["etl2txt: textual records"]
    C --> E["etl2pcap: PCAPNG"]
    E --> F["Offline Wireshark or TShark analysis"]
    C --> G["Correlate UTC, endpoint and process evidence"]
```

| Pktmon operation | Meaning |
|---|---|
| pktmon status | Check active capture/session state |
| pktmon list | List monitoring components; local older syntax may differ |
| pktmon filter list | List current filters |
| pktmon filter add `<name>` -t TCP -i IP -p port | Narrow matching; both directions; filter conditions within one filter AND, across filters OR |
| pktmon start --capture --comp nics | Capture at NIC components (or specified component IDs) |
| --pkt-size 128 | Limit captured bytes per packet; still sensitive headers/data |
| --file-name / --file-size / --log-mode circular | Set output, maximum MB and circular policy on supported release |
| pktmon counters | Inspect counters/drops |
| pktmon stop | Stop active capture, not just your unrelated job |
| pktmon etl2txt / etl2pcap | Convert ETL to text or PCAPNG |
| pktmon filter remove | Remove filters; inspect help and current filter list first; never delete another operator’s filters |

Run elevated on a disposable isolated VM. First use `pktmon status`, `pktmon filter list`, `pktmon help start`, `pktmon help filter`, `pktmon help etl2pcap`. Confirm no capture and no filters already exist; do not interfere with other sessions. The following uses the documented current syntax, check installed options and actual test peer first. Generate limited traffic to the exact authorized peer running a lab TCP service on 443 (if unavailable, choose a real lab port).

```powershell
$root = Join-Path $env:TEMP ('HBPacket-'+[guid]::NewGuid().ToString('N'))
$null = New-Item -ItemType Directory -Path $root -ErrorAction Stop
$etl = Join-Path $root 'trace.etl'
$pcap = Join-Path $root 'trace.pcapng'
pktmon.exe status
pktmon.exe filter list
# Proceed manually ONLY after confirming idle/no pre-existing filters and peer.
# pktmon.exe filter add HBTerminal -t TCP -i 192.0.2.20 -p 443
# pktmon.exe start --capture --comp nics --pkt-size 128 --file-name $etl --file-size 16 --log-mode circular
# Check $LASTEXITCODE immediately after start. Only if started by you:
# try { Test-NetConnection -ComputerName 192.0.2.20 -Port 443 }
# finally { pktmon.exe stop }
# pktmon.exe etl2pcap $etl -o $pcap
# Get-Item -LiteralPath $pcap
# pktmon.exe filter list
# Only if the list contains ONLY your HBTerminal filter and the capture is stopped:
# pktmon.exe filter remove
# pktmon.exe filter list
```

Inspect converted data locally; version-dependent options may use older names. Size and duration must be bounded; stop in finally only if your start succeeded. A NIC-level capture may not include loopback or traffic on another virtual stack component, and observing at multiple components can duplicate representations. A packet capture alone does not always identify initiating process; correlate timestamps and socket/PID data. If optional Wireshark tools are approved/installed, use `tshark -D` to list interfaces, `tshark -i <verified-interface-id> -f "tcp port 443 and host 192.0.2.20" -a duration:10 -c 100 -w <private-path>` for a bounded lab capture; `tshark -r <approved.pcapng> -Y "tcp.port == 443"` for offline display filtering. Capture filters (BPF) differ from Wireshark display filters and regular expressions. Do not install capture drivers or enable unrestricted capture just for a read-only inventory. See [Pktmon](https://learn.microsoft.com/windows-server/administration/windows-commands/pktmon), [capture options](https://learn.microsoft.com/windows-server/administration/windows-commands/pktmon-start), [filter grammar](https://learn.microsoft.com/windows-server/administration/windows-commands/pktmon-filter-add), [Wireshark TShark manual](https://www.wireshark.org/docs/man-pages/tshark.html) and [Windows network diagnostics](../../tools/docs/network-diagnostics.md).

## 7. Logs from the terminal

### 7.1 What is the Windows equivalent of journald?

Linux journald stores system journal records, syslog daemons can receive/forward text messages, and applications can write their own log files. Windows has several separate mechanisms:

```mermaid
flowchart TD
    APP["Apps, OS components, services"] --> PROV["Event provider / ETW"]
    PROV --> WL["Windows Event Log service / channel configuration"]
    WL --> EV["EVTX files"]
    EV --> Q["Get-WinEvent / wevtutil / Event Viewer"]
    WL --> WEF["Windows Event Forwarding / WEC"]
    WEF --> C["Collector channel / authorized agent"]
    APP --> TXT["Application-managed text logs"]
    TXT --> TAIL["Get-Content / Select-String / file collector"]
    PROV --> TRACE["ETW real-time or ETL trace"]
    TRACE --> WPA["WPR / WPA / trace consumers"]
```

The Event Log service is not a universal text syslog daemon. Each event has a provider, channel, EventID, RecordId, time and schema; EventID alone does not identify meaning. Applications may generate text logs independently; ETW traces can record diagnostics without persistent EVTX records. The normal default EVTX folder is `%SystemRoot%\System32\winevt\Logs`; configured channel paths may differ. Don't tail binary EVTX with Get-Content, don't edit EVTX files directly. Query Event Log service or authorized offline file using native APIs. [17 Logging](../../logging/docs/logging.md) teaches providers, event generation, SACL/audit policy and channels; [18 Collection](../../collection/docs/collection-complete.md) covers remote delivery and WEF. This section is the terminal workflow, not a second logging book.

### 7.2 Read, filter, export and follow records

| Linux journalctl/log tool task | Windows equivalent |
|---|---|
| journalctl -n 50 | Get-WinEvent -LogName System -MaxEvents 50 |
| journalctl -p warning | Get-WinEvent -FilterHashtable using channel, level arrays and time |
| journalctl --since ... | FilterHashtable StartTime / EndTime |
| journalctl -u unit | Filter specific channel/provider/event data for that service; service name is not universal event provider |
| journalctl -o json | Select properties then ConvertTo-Json; preserve native XML via ToXml |
| journalctl -f | Event Log subscription/bookmark-capable collector or bounded polling; PowerShell prior versions have no Get-WinEvent -Follow |
| tail -f file | Get-Content -LiteralPath file -Tail 10 -Wait (text only) |
| journalctl --disk-usage | Get-WinEvent -ListLog ... channel file/size/max/record count; wevtutil gl |
| journalctl retention settings | Channel size, LogMode/retention, automatic archive and policy; [log lifecycle](../../logging/docs/log-lifecycle.md) |
| logger | eventcreate.exe for supported Application/System test event (administrative requirements; not Security audit event) |
| syslog forwarding | WEF/WEC for Windows events, approved log agent for EVTX/text, separately configured transport |

```powershell
Get-Service -Name EventLog
Get-WinEvent -ListLog System | Select-Object LogName,IsEnabled,LogMode,RecordCount,LogFilePath,MaximumSizeInBytes,FileSize
Get-WinEvent -LogName System -MaxEvents 10 |
    Select-Object TimeCreated,ProviderName,Id,LevelDisplayName,RecordId,Message
Get-WinEvent -FilterHashtable @{LogName='System';StartTime=(Get-Date).AddHours(-2);Level=1,2,3} -MaxEvents 20 |
    Select-Object TimeCreated,ProviderName,Id,RecordId
wevtutil.exe el
wevtutil.exe gl System
wevtutil.exe qe System /c:5 /rd:true /f:text
```

Level 1 critical, 2 error, 3 warning; provider-specific events need schema. The filters use event query APIs and reduce data at source; use Where-Object only for additional property constraints. Read Security logs only with appropriate permission; unavailable/denied is not zero. `Get-WinEvent -FilterHashtable ... -ErrorAction Stop` with no matches may raise NoMatchingEventsFound; distinguish it from denied or corrupt log. `wevtutil epl System <new-approved-file.evtx>` exports records, not automatic ongoing collection; verify path, count and protected retention. `wevtutil sl` changes channel configuration, `cl` clears channel; do not use them for inspection. See [log lifecycle](../../logging/docs/log-lifecycle.md) for retention/archive, event XML and export details.

#### Generate a marker like logger

In an elevated shell on the disposable VM, create an informational event in Application and read it back. Use a unique message so you do not mistake an older record for your test.

```powershell
$marker = 'HBTerminal-' + [guid]::NewGuid().ToString('N')
$since = Get-Date
eventcreate.exe /L APPLICATION /T INFORMATION /ID 100 /D $marker
if ($LASTEXITCODE -ne 0) { throw 'eventcreate failed' }
Get-WinEvent -FilterHashtable @{LogName='Application';Id=100;StartTime=$since} -ErrorAction Stop |
    Where-Object { $_.Message -like "*$marker*" } |
    Select-Object TimeCreated,ProviderName,Id,RecordId,Message
```

The /L option selects Application or System, /T selects the event type, /ID identifies the custom event (1–1000), and /D supplies a message. This event is intentionally synthetic; do not impersonate a security provider. The event remains until normal retention removes it. A local event proves local generation, not remote ingestion. Compare its exact marker and time against the authorized collector if configured. No channel clearing is needed. [eventcreate reference](https://learn.microsoft.com/windows-server/administration/windows-commands/eventcreate).

#### Bounded Event Log follow (teaching only)

Polling creates an overlapping recent time window and de-duplicates by System channel RecordId. This is an example to see new events on console within a finite duration, **not** production guaranteed collection: records can arrive late, rotate, be reset/cleared, or exceed bounds. Durable collectors keep bookmark/checkpoint and delivery state.

```powershell
$seen = [System.Collections.Generic.HashSet[long]]::new()
for ($i=1; $i -le 5; $i++) {
    $since = (Get-Date).AddMinutes(-1)
    try {
        $batch = @(Get-WinEvent -FilterHashtable @{LogName='System';StartTime=$since} -MaxEvents 200 -ErrorAction Stop)
        foreach ($event in ($batch | Sort-Object RecordId)) {
            if ($seen.Add([long]$event.RecordId)) {
                $event | Select-Object TimeCreated,ProviderName,Id,RecordId,Message
            }
        }
    } catch {
        if ($_.FullyQualifiedErrorId -notlike 'NoMatchingEventsFound*') { throw }
    }
    if ($i -lt 5) { Start-Sleep -Seconds 5 }
}
```

No new records during the polling window is possible. Use EventLogWatcher/subscription or a production WEF/agent with tested bookmark persistence, error handling, backpressure and rotation behavior rather than an infinite console polling loop. Do not query every event log without time/channel boundaries.

### 7.3 Background text-log generation and follow

To understand `tail -f` and background processes, make a bounded artificial writer job in a new folder. The script below creates only synthetic app lines in your temp directory. Open another PowerShell terminal to follow the printed path.

```powershell
$root = Join-Path $env:TEMP ('HBLog-'+[guid]::NewGuid().ToString('N'))
$null = New-Item -ItemType Directory -Path $root -ErrorAction Stop
$log = Join-Path $root 'demo.log'
New-Item -ItemType File -Path $log -ErrorAction Stop | Out-Null
$log
$job = Start-Job -Name HBLogWriter -ArgumentList $log -ScriptBlock {
    param([string]$path)
    foreach ($n in 1..12) {
        $state = if ($n % 3 -eq 0) { 'ERROR' } else { 'INFO' }
        Add-Content -LiteralPath $path -Encoding UTF8 -Value "$([datetime]::UtcNow.ToString('o')) level=$state sample=$n" -ErrorAction Stop
        Start-Sleep -Seconds 2
    }
}
Get-Job -Id $job.Id
```

In a second terminal, enter the exact printed private path:

```powershell
$log = Read-Host 'Full path printed by the first terminal'
Get-Content -LiteralPath $log -Tail 5 -Wait -Encoding UTF8 |
    Select-String -Pattern 'level=ERROR'
```

Press Ctrl+C to stop following. Get-Content -Wait can continue waiting after the writer exits; rotating/truncated/replaced files have additional behavior to test. This is text-file following only. Return to the original terminal:

```powershell
try {
    if (-not (Wait-Job -Job $job -Timeout 40)) { throw 'Writer wait timed out' }
    Receive-Job -Job $job -ErrorAction Stop
    if ($job.State -ne 'Completed') { throw "Writer state $($job.State)" }
    $records = @(Get-Content -LiteralPath $log -Encoding UTF8)
    $errors = @($records | Select-String -SimpleMatch 'level=ERROR')
    [pscustomobject]@{Lines=$records.Count;Errors=$errors.Count}
    if ($records.Count -ne 12 -or $errors.Count -ne 4) { throw 'Unexpected synthetic log contents' }
} finally {
    if ($job.State -notin 'Completed','Failed','Stopped') { Stop-Job -Job $job }
    Remove-Job -Job $job
    # Stop the second terminal's follower first, then remove only the lab files.
    Remove-Item -LiteralPath $root -Recurse -ErrorAction Stop
}
```

Expected twelve lines and four error lines. A job is not a reliable persistent log daemon: it is managed by the creating PowerShell session. For recurring Windows Event Log or file collector services, install/configure the approved agent or scheduled task under its actual service identity. Review spool/checkpoint, read access, host and UTC timestamps, incremental reads, rotation, lost-event detection, retries and remote collector destination in [17 Logging](../../logging/docs/logging.md), [18 Collection](../../collection/docs/collection-complete.md) and [06 Scheduling](../../scheduled-tasks/docs/task-scheduler-reference.md). Verify source record exists independently of ingestion. This is the Windows equivalent of investigating whether journald, rsyslog or a file tailer actually recorded and delivered something.

## 8. Manage software and PowerShell packages

### 8.1 Windows packaging is several separate systems

Unix apt or dnf coordinates distribution libraries and applications through a package database. Windows has native MSI/MSIX installers, WinGet catalog manifests, optional Chocolatey packages/scripts, PowerShell modules and providers, Windows capability/feature/component servicing, Windows Update/WSUS and application-managed updaters. They have different ownership and state. Do not assume that uninstalling a PowerShell module removes a Windows application or that WinGet manages the OS component store.

```mermaid
flowchart TD
    A["Install / update requirement"] --> B{"What is being managed?"}
    B -->|Windows application| W["WinGet or approved Chocolatey source"]
    W --> M["Installer / package scripts / MSI or MSIX"]
    B -->|PowerShell module| P["PowerShellGet / PSResourceGet"]
    P --> R["Approved module repository and version"]
    B -->|OS feature or component| D["ServerManager / DISM"]
    B -->|Operating system updates| U["Windows Update / WSUS"]
    M --> V["Verify app version / installer state"]
    R --> V
    D --> V
    U --> V
```

| What you want | Tool |
|---|---|
| Discover/install/update Windows desktop application | winget.exe (supported installation/availability), Chocolatey (third-party approved) |
| Install PowerShell command module | PowerShellGet Install-Module or PSResourceGet Install-PSResource |
| MSI installer | msiexec.exe with approved package, logging, documented properties |
| MSIX/AppX | Appx package cmdlets / deployment mechanism |
| Install Windows Server role | Get-WindowsFeature / Install-WindowsFeature (ServerManager) |
| Optional feature/capability/package | Get-WindowsOptionalFeature, Get-WindowsCapability, Get-WindowsPackage and their matching servicing commands |
| OS updates | Approved Windows Update/WSUS/servicing process |
| Installed package inventory | WinGet list, Chocolatey list (own packages), PackageManagement providers, supported uninstall registry views; scope and completeness differ |

Check installed tools and versions:

```powershell
Get-Command winget.exe,choco.exe,Get-Package,Get-InstalledModule,Get-InstalledPSResource,Get-WindowsFeature -ErrorAction SilentlyContinue |
    Select-Object Name,Source,Version
Get-Module -ListAvailable PowerShellGet,Microsoft.PowerShell.PSResourceGet,PackageManagement |
    Select-Object Name,Version,Path
Get-PackageProvider
```

WinGet is supplied through App Installer on supported systems (including supported Windows Server editions/builds such as Server 2025; do not assume availability on Server 2022/Core). Chocolatey is optional and may require organization licensing/configuration. Do not install an unknown executable or relax execution policy just because a command is absent. Use the official installation instructions, approved distribution process or offline package repository. Verify binary/source/version and package content before running elevated code.

### 8.2 WinGet: search, examine, install, upgrade, remove

| Linux-like operation | WinGet |
|---|---|
| Search catalog | winget search `<query>` / --id `<ID>` --exact |
| Show metadata | winget show --id `<ID>` --exact --source `<source>` |
| List installed | winget list |
| Inspect available updates | winget upgrade (no target, list available upgrades) |
| Install one | winget install --id `<ID>` --exact --source `<source>` |
| Pin exact installer version | --version `<approved-version>` on applicable install/upgrade command |
| Upgrade one | winget upgrade --id `<ID>` --exact |
| Uninstall one | winget uninstall --id `<ID>` --exact |
| Source inventory / refresh | winget source list / winget source update |
| Export / import app list | winget export -o `<file>`, winget import -i `<reviewed-file>` |

```powershell
winget.exe --version
winget.exe source list
winget.exe search --id 7zip.7zip --exact --source winget
winget.exe show --id 7zip.7zip --exact --source winget
winget.exe list --id 7zip.7zip --exact
# Only on approved disposable VM, choose exactly one package manager for the application:
# winget.exe install --id 7zip.7zip --exact --source winget --version <approved-version>
# winget.exe upgrade --id 7zip.7zip --exact --source winget
# winget.exe uninstall --id 7zip.7zip --exact
```

Search/show access configured repository metadata; a source agreement/prompt may appear, do not accept unknown repositories blindly. The ID is an example; verify real package source, current version, publisher, scope, installer type/hash, license and required administrative rights before running. If no version is specified, selection depends on current source metadata. Prefer explicit version and reviewed interactive prompts; silent switches and source/package agreements may trigger automated installation, not an authorization mechanism. Do not run `winget upgrade --all` or import arbitrary manifests on production. WinGet launches underlying installers; a successful command alone does not guarantee application functionality. Check exit code, installed version and functional read. Uninstall only a package uniquely installed for this disposable exercise.

### 8.3 Chocolatey: apt-like third-party package management

Chocolatey uses NuGet-based packages, which may contain executable PowerShell install/uninstall scripts and references to external installers. It is not preinstalled Windows capability management. To install Chocolatey itself, use the [official Chocolatey setup documentation](https://docs.chocolatey.org/en-us/choco/setup/) on a disposable approved machine, download/install through an approved distribution process, inspect the bootstrap script/package source and verify integrity as provided by publisher/organization. Do not pipe an unreviewed web response to Invoke-Expression or switch execution policy to Bypass. On managed hosts use the organization's internal repository and deployment process. Start a new shell to check availability.

For an approved local setup script, examine the file before execution. The path below is an example; obtain the installer and its expected hash through your organization’s approved distribution process.

```powershell
# $setup = 'C:\ApprovedPackages\install-chocolatey.ps1'
# Get-FileHash -LiteralPath $setup -Algorithm SHA256
# Get-AuthenticodeSignature -LiteralPath $setup
# Get-Content -LiteralPath $setup
# Only after verifying integrity, provenance, content and policy:
# & $setup
# Open new shell, then run choco.exe --version
```

A signature status is not a substitute for independently verifying an approved publisher or expected hash.

| Operation | Chocolatey CLI v2 |
|---|---|
| Version / help | choco --version; choco -?; choco `<command>` --help |
| Repositories | choco source list |
| Search approved source | choco search `<id>` --exact --source=`<approved-name>` |
| Package details | choco info `<id>` --source=`<approved-name>` |
| Local package inventory | choco list (v2 defaults to local; older versions use different flags) |
| Outdated packages | choco outdated |
| Install one | choco install `<id>` --version=`<approved-version>` --source=`<approved-name>` |
| Upgrade one | choco upgrade `<id>` (can install if missing; verify before upgrade) |
| Remove one | choco uninstall `<id>` |
| Add approved source | choco source add --name=`<name>` --source=`<reviewed-uri>` (changes client config) |
| Disable/remove source | choco source disable/remove --name=`<exact-approved-name>` |
| Log evidence | Chocolatey log/config path and installer-specific logs; protect sensitive output |

```powershell
choco.exe --version
choco.exe source list
choco.exe search 7zip.install --exact
choco.exe info 7zip.install
choco.exe list --exact 7zip.install
choco.exe outdated
# Optional approved isolated lab, only if WinGet hasn't installed the same app:
# choco.exe install 7zip.install --version=<approved-version> --source=<approved-source>
# choco.exe upgrade 7zip.install --version=<approved-version> --source=<approved-source>
# choco.exe uninstall 7zip.install
```

The chosen package may run installer scripts under administrative rights. Pin package versions, control source and installer hashes, review script content, observe license/network requirements and restore plan. Do not disable checksum verification, add insecure sources, use source URLs with plaintext credentials, or use `--force` to resolve unexamined failures. Use `--yes` only in approved unattended deployment with agreement and change plan. Capture `$LASTEXITCODE` immediately and interpret according to installed Chocolatey version/configuration; package-manager record and underlying app installation can differ. Do not assume uninstalling a package removes underlying application when uninstall support is absent. [Chocolatey command reference](https://docs.chocolatey.org/en-us/choco/commands/).

### 8.4 PowerShell modules and PackageManagement

PowerShell modules install commands into the relevant module paths. `Get-Module` lists loaded modules; `Get-Module -ListAvailable` lists discoverable modules; `Get-InstalledModule` shows PowerShellGet-managed packages. They are not the same inventory. Use PowerShellGet 1.x/2.x or approved newer PSResourceGet (if installed), noting command differences.

```powershell
Get-PSRepository
Get-Module -ListAvailable -Name Pester
Get-InstalledModule -Name Pester -ErrorAction SilentlyContinue
Get-Command Find-Module,Save-Module,Install-Module,Update-Module,Uninstall-Module -Syntax
# Query an approved repository and version only; may require network:
# Find-Module -Name Pester -Repository <approved-repository> -RequiredVersion <approved-version>
# Save-Module -Name Pester -RequiredVersion <approved-version> -Repository <approved-repository> -Path <new-private-review-folder>
# Install-Module -Name Pester -RequiredVersion <approved-version> -Repository <approved-repository> -Scope CurrentUser
# Import-Module -Name Pester -RequiredVersion <approved-version>
# Get-Module Pester | Select-Object Name,Version,Path
# Uninstall-Module -Name Pester -RequiredVersion <approved-version>
```

Read the approved code/scripts before import; module discovery/import can execute initialization. CurrentUser avoids machine-wide path changes but does not bypass policies. Register-PSRepository or Register-PSResourceRepository is a configuration change; don't mark an untrusted feed as trusted to suppress prompts. Offline use Save-Module into a private staging area, verify dependencies and exact version, deploy controlled module directories to the target and verify module path and command metadata. PSResourceGet uses Find-PSResource, Save-PSResource, Install-PSResource, Get-InstalledPSResource, Update-PSResource, Uninstall-PSResource and installed repository commands. Discover version-specific syntax rather than mixing PowerShellGet flags blindly.

```powershell
Get-PackageProvider | Select-Object Name,Version
Get-PackageSource
Get-Command Get-Package,Find-Package,Install-Package,Uninstall-Package -Syntax
Get-Package | Select-Object -First 10 Name,Version,ProviderName
```

PackageManagement brokers provider-specific packages. The supported provider, its package type, source, version and installer behavior determine the operation; not a universal apt replacement. `Get-Package` may not inventory every installed application. Use the provider appropriate to the package, inspect source and policy, use specific package/version selectors, capture provider errors, verify resulting software separately.

### 8.5 Windows servicing from terminal

```powershell
# Server with ServerManager tools:
# Get-WindowsFeature | Where-Object Installed
# Client/server as appropriate, elevated servicing queries:
# Get-WindowsOptionalFeature -Online | Where-Object State -eq Enabled
# Get-WindowsCapability -Online | Where-Object State -eq Installed
# Get-WindowsPackage -Online | Select-Object PackageName,PackageState
Get-HotFix | Sort-Object InstalledOn -Descending | Select-Object -First 10
Get-AppxPackage | Select-Object Name,Version
```

Get-HotFix is not an exhaustive Windows Update inventory, and Get-AppxPackage is user-scoped by default on systems with Appx module. For MSI installs use `msiexec.exe /i <approved.msi> /L*v <private-log>`, with appropriate approved properties; uninstall requires known product/installer reference and restoration plan. Avoid blindly querying `Win32_Product` as it may trigger MSI consistency/repair. For full installation, maintenance, DISM, SFC, MSI, MSIX, servicing and recovery see [01 Windows Packaging and Servicing](../../basics/docs/windows-packaging-servicing.md). These are distinct from application or PowerShell packages.

## 9. Other everyday CLI tools and what to learn next

| Need | Terminal tool/cmdlet | Owning Windows lesson |
|---|---|---|
| Device/driver inventory | pnputil, driverquery, Get-PnpDevice | [02 Drivers and kernel diagnostics](../../internals/docs/kernel-drivers-memory.md) |
| Performance and memory | typeperf, logman, relog, Get-Counter, WPR/WPA | [02 Internals](../../internals/docs/internals-complete.md) |
| Service configuration | sc.exe config, New/Set-Service, failure recovery | [05 Services](../../services/docs/services-complete.md) |
| Task definition/trigger | schtasks.exe, ScheduledTasks module | [06 Task Scheduler](../../scheduled-tasks/docs/task-scheduler-reference.md) |
| Registry | reg.exe query/export/import, Get/Set-ItemProperty | [07 Registry](../../registry/docs/registry-complete.md) |
| File integrity/copy | certutil -hashfile (where supported), Get-FileHash, robocopy, fsutil, chkdsk | [08 Storage](../../storage/docs/storage-complete.md) |
| Shares / network files | net share, Get-SmbShare, Get-SmbConnection | [08 Storage](../../storage/docs/storage-complete.md) |
| DNS & DHCP server | Resolve-DnsName, DnsServer / DhcpServer cmdlets | [09 Networking](../../networking/docs/networking.md) |
| Domain and policy | nltest, dcdiag, repadmin, netdom, gpresult, AD/GPO cmdlets | [10 AD / GPO](../../active-directory/docs/active-directory-complete.md) |
| Tickets / certificates | klist, certutil, certreq, PKI cmdlets | [Authentication](../../authentication/docs/authentication-complete.md) / [AD CS](../../certificates/docs/certificates-complete.md) |
| Remote administration | Test-WSMan, New-PSSession, Invoke-Command, CIM, OpenSSH | [14 Remote management](../../remote-management/docs/remote-management.md) |
| Firewall | Get-NetFirewallRule, New-NetFirewallRule, netsh advfirewall | [09 Networking](../../networking/docs/networking.md) / [19 Security](../../security/docs/security-complete.md) |
| Event and audit | auditpol.exe, wevtutil.exe, Get-WinEvent | [17 Logging](../../logging/docs/logging.md) |
| Defender / App Control | Get-MpComputerStatus, Get-MpPreference, supported policy tools | [19 Security](../../security/docs/security-complete.md) |
| Backup / recovery | wbadmin, vssadmin, reagentc, manage-bde | [22 Recovery](../../recovery/docs/recovery-complete.md) |

Each tool needs its own deeper command grammar, authorization, state impact, options, expected output, evidence and rollback in the linked role chapter. A native utility is almost always callable from PowerShell, so "through PowerShell" does not mean every command must be replaced by a cmdlet. Learn the terminal first, then select each specialized tool for the actual task.

## 10. Verification and reading order

- Distinguish terminal, shell, command implementation, text stream and object pipeline.
- Demonstrate literal/regex search, negative filter, matching line count, match extraction and sorting/grouping without parsing a formatted table.
- Explain Windows security descriptor/SID versus chmod/chown; create, inspect and remove only disposable local identities and ACL lab data.
- Identify disk, partition, volume, filesystem and access path; never run writes on the boot/system disk.
- Explain process lifetime, CPU time vs sampled percentage, process/PID vs service identity, Windows exited process objects versus Unix zombies, and in-session job vs durable service/task.
- Open a loopback listener, correlate owning PID, close it; read current IP/interface/route/DNS state and practice reversible configuration only on lab NIC.
- Explain packet capture vs sockets vs flow/event logs and the bounded authorized Packet Monitor workflow.
- Read EVTX via Event Log APIs, follow text log, verify job output and preserve distinct missing/unknown states.
- Verify application/installer versus PowerShell module versus OS servicing packages, use exact reviewed version/source and remove only your lab app.
- Record actual Windows build/tools/versions, commands, expected and observed output, permission context, failure modes, rollback and cleanup. Static document/diagram validation is not live lab validation.

**Continue** with [04 Accounts and permissions](../../accounts/docs/accounts-complete.md) for how identity and permissions control all the administration above; [05 Services](../../services/docs/services-complete.md), [06 Tasks](../../scheduled-tasks/docs/scheduled-tasks-complete.md), [08 Storage](../../storage/docs/storage-complete.md), [09 Networking](../../networking/docs/networking.md), [16 Tools](../../tools/docs/system-and-performance.md) and [17 Logging](../../logging/docs/logging.md) for deeper role-specific work. The advanced [DSC](dsc.md), [JEA](jea.md), [runspaces](runspaces.md) projects still follow core command study, subject to their prerequisites.

Official documentation: [Windows command reference](https://learn.microsoft.com/windows-server/administration/windows-commands/windows-commands) · [LocalAccounts](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.localaccounts/?view=powershell-5.1) · [icacls](https://learn.microsoft.com/windows-server/administration/windows-commands/icacls) · [DiskPart](https://learn.microsoft.com/windows-server/administration/windows-commands/diskpart) · [NetTCPIP](https://learn.microsoft.com/powershell/module/nettcpip/) · [Get-WinEvent](https://learn.microsoft.com/powershell/module/microsoft.powershell.diagnostics/get-winevent) · [WinGet](https://learn.microsoft.com/windows/package-manager/winget/) · [Chocolatey setup](https://docs.chocolatey.org/en-us/choco/setup/) · [PowerShellGet Install-Module](https://learn.microsoft.com/en-us/powershell/module/powershellget/install-module).
