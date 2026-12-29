# SMB file services — client, server, identity, share permissions, auditing and FSRM

**Chapter 08 · Further study 08.05 — Windows network file administration**

[← 08.04 NTFS and file tools](ntfs-and-file-tools.md) · [Main storage lesson](storage-complete.md) · [Course map](../../overview/docs/overview-complete.md#reading-order) · [09 Networking →](../../networking/docs/networking.md)

**Scope:** on-premises Windows 11 and Server 2022/2025. First learn local filesystem/ACLs; run the two-VM local-account file-share test only on an isolated lab with network basics understood. After [Active Directory](../../active-directory/docs/active-directory-complete.md) and [authentication](../../authentication/docs/authentication-complete.md), repeat with domain accounts. Live validation pending. Do not expose SMB to the internet, weaken policy or use production credentials.

## 1. What SMB is, from the beginning

SMB [Server Message Block] is a client/server file and resource access protocol. The SMB client presents a remote file as a path; the server owns the file system and decides access. The client doesn't access the server's disk blocks directly. This differs from [iSCSI](iscsi-dedup.md), which presents a block device and leaves filesystem ownership to the initiator, and from HTTP, which has request/response application semantics.

| Component | Owner and meaning | Inspect |
|---|---|---|
| UNC path | Universal Naming Convention path, e.g. \\FS01\Reports\sample.txt | Server name, share name, relative path |
| SMB client | Workstation service (LanmanWorkstation), Windows network redirector | Get-Service LanmanWorkstation, Get-SmbConnection |
| SMB server | Server service (LanmanServer) with kernel SMB components | Get-Service LanmanServer, Get-SmbServerConfiguration |
| SMB share | Server-side name mapped to local folder, with share access policy | Get-SmbShare, Get-SmbShareAccess |
| Session | Authenticated client context on server | Get-SmbSession |
| Tree connection | Session connects to a particular share | Get-SmbConnection from client |
| Open file | File handle scoped to SMB session/tree; server owns filesystem handle | Get-SmbOpenFile |
| Connection | Transport, normally TCP 445 for direct SMB; supported RDMA/QUIC scenarios differ | Test-NetConnection, Get-NetTCPConnection |
| Mapping | Drive letter or deviceless connection in a client user context | Get-SmbMapping, net use |
| DFS namespace | Logical path with referrals to one or more real SMB targets | DFS management, dfsutil |

C: is a local drive letter, X: could be a per-user SMB mapping, and a UNC path need not be mapped at all. Drive mapping may not exist for another token, elevated shell, scheduled task or service. Use a UNC path and a properly authorized service account when building service automation, not an interactive user's mapped drive. The share is a server resource: mapping a path doesn't create a share.

### 1.1 Follow one request

```mermaid
sequenceDiagram
    participant C as CL01 application and redirector
    participant D as DNS
    participant S as FS01 SMB server
    participant K as Credential authority
    participant N as FS01 NTFS
    C->>D: Resolve FS01
    D-->>C: Server address
    C->>S: TCP connection to 445
    C->>S: SMB NEGOTIATE dialect and capabilities
    C->>S: SESSION_SETUP authentication exchange
    S->>K: Validate identity when needed
    K-->>S: Authentication result
    S-->>C: Session established or rejected
    C->>S: TREE_CONNECT Reports
    S-->>C: Share access or denial
    C->>S: CREATE open sample.txt with desired access
    S->>N: Check file rights and existing handle share modes
    N-->>S: Handle or error
    S-->>C: Open result
    C->>S: READ/WRITE and CLOSE
    S->>N: File I/O
    S-->>C: Response
```

This depicts conceptual order; existing sessions, cached tickets, multiple channels, leasing, compound requests and reconnects modify packet sequences. CREATE means open/create according to disposition, not necessarily new file creation. On a domain, a client may contact the KDC first for a CIFS service ticket; the server validates the ticket without a separate DC exchange for every file. The server authenticates a local account using SAM when applicable. Some requests reuse an existing authenticated session without a fresh 4624. A successful TCP handshake is not a successful SMB negotiation or login.

### 1.2 Names, authentication, encryption and signing

| Dialect | Characteristics |
|---|---|
| SMB 1.0 | Legacy, no reason to enable for this lab; modern Windows normally excludes it |
| SMB 2.x | Improved request and connection model over SMB1 |
| SMB 3.0/3.02 | Encryption and advanced availability/performance features depending on versions |
| SMB 3.1.1 | Modern dialect, preauthentication integrity and negotiated security algorithms |

Negotiation chooses mutually supported dialect and capabilities. Authentication is normally Kerberos for properly configured domain hostnames/SPNs, or NTLM when applicable and allowed; a workgroup local-account test depends on permitted local authentication. Never disable restrictions to make the lab work. Kerberos authentication and SMB signing are different: authentication establishes identity/session keys; signing protects integrity/authenticity of messages; encryption protects confidentiality and integrity of SMB data; authorization still checks permissions. Windows versions/editions differ in defaults (Windows 11 24H2 Pro/Enterprise/Education require inbound and outbound signing by default; Server 2025 requires outbound signing by default according to the specific signing guidance; inspect effective local settings rather than relying on version). [Control SMB signing](https://learn.microsoft.com/en-us/windows-server/storage/file-server/smb-signing).

Hostnames, IPs and aliases can change SPN selection and observed authentication. Don't use IPs to force a protocol downgrade. Domain lab: use real host FQDN and validate DNS, time, SPN and ticket cache, not simply test an IP. See [Authentication Chapter 11](../../authentication/docs/authentication-complete.md). Rogue name resolution and relay attacks exploit weak trust/authentication paths; use signing, proper DNS, approved Kerberos and hardened NTLM policy, segment SMB and monitor anomalous connections. Do not reproduce relay attacks on shared networks.

## 2. Inspect the server and client through the terminal

### 2.1 Server: what is exported and who is connected?

```powershell
Get-Service LanmanServer,LanmanWorkstation
Get-Command -Module SmbShare | Sort-Object Name
Get-Help New-SmbShare -Full
Get-NetTCPConnection -LocalPort 445 -State Listen -ErrorAction SilentlyContinue
Get-SmbShare | Select-Object Name,Path,Description,Special,ShareState,EncryptData,
    FolderEnumerationMode,CachingMode
Get-SmbServerConfiguration | Select-Object EnableSMB1Protocol,EnableSMB2Protocol,
    RequireSecuritySignature,EncryptData,RejectUnencryptedAccess,EnableMultiChannel
Get-SmbSession | Select-Object SessionId,ClientComputerName,ClientUserName,Dialect,NumOpens
Get-SmbOpenFile | Select-Object FileId,SessionId,Path,ShareRelativePath,ClientComputerName,ClientUserName
Get-WinEvent -ListLog '*SMBServer*' | Select-Object LogName,IsEnabled,RecordCount
```

On Windows Server, Get-WindowsFeature FS-FileServer shows file-server role state. In GUI, Server Manager → File and Storage Services → Shares, or compmgmt.msc → Shared Folders → Shares/Sessions/Open Files, displays server resources. Administrative shares such as C$, ADMIN$ and IPC$ have special use/authorization. A trailing $ only hides normal enumeration, not security; don't delete built-in shares as troubleshooting.

### 2.2 Client: where does the request go?

```powershell
Resolve-DnsName FS01
Test-NetConnection FS01 -Port 445
Get-SmbClientConfiguration | Select-Object RequireSecuritySignature,EnableSecuritySignature,
    EnableMultiChannel,EnableInsecureGuestLogons
Get-SmbConnection | Select-Object ServerName,ShareName,UserName,Credential,Dialect,NumOpens,Encrypted
Get-SmbMapping | Select-Object LocalPath,RemotePath,Status
Get-NetTCPConnection -RemotePort 445 -ErrorAction SilentlyContinue |
    Select-Object LocalAddress,LocalPort,RemoteAddress,State,OwningProcess
Get-WinEvent -ListLog '*SMBClient*' | Select-Object LogName,IsEnabled,RecordCount
```

FS01 is example hostname; substitute your lab's actual DNS name. The transport owning PID may be System because the kernel networking component handles SMB, not a unique client application. Get-SmbConnection is outbound and scoped to visible client context; Get-SmbSession/Get-SmbOpenFile are inbound server resources. Use both sides to correlate. Properties such as Signed, Encrypted and dialect vary by version; Format-List * and Get-Member show the installed object shape. Absence of field is not false.

### 2.3 Native command comparison

| Command | Main options | Use |
|---|---|---|
| net share | list, share name=path, /grant:<account>,READ/CHANGE/FULL, /delete | Server share definitions; prefer SmbShare cmdlets for precise ACL and verification |
| net use | list, <drive>: \\server\share, * (prompt), /user:<identity>, /persistent:no, <drive>: /delete | Client mapping; never put password on command line or save credentials in examples |
| net session | list inbound sessions; \\client queries; /delete disconnects | Administrative session information; disconnection interrupts remote users |
| net file | list open remote files; id /close forces closure | Can discard pending client writes; identify owner and coordinate |
| Get-SmbShareAccess -Name | Share ACL entries | Not NTFS ACL |
| Get-SmbOpenFile -SessionId/-FileId/-ClientUserName | Filters live server open files | Does not list local process handles or past closed files |
| Get-SmbConnection -ServerName/-UserName | Filter active outbound connections | Per share/session/credential; not server inbound sessions |
| Get-SmbSession -ClientComputerName/-ClientUserName/-SessionId | Filter active incoming sessions | Not historical Security log |
| New-SmbMapping -LocalPath -RemotePath -Persistent | Create client mapping in relevant context | Omit plaintext password; use authorized context |
| Remove-SmbMapping -LocalPath | Remove exact mapping | Do not disconnect wildcard all |
| Close-SmbOpenFile / Close-SmbSession | Specific ID, confirmation | Impactful; not routine tests |

Service state and TCP listener don't prove share access. Do not restart LanmanServer/Workstation casually: existing sessions and dependent applications can be affected. Use [Services Chapter 05](../../services/docs/services-complete.md) and [network diagnostic commands](../../tools/docs/network-diagnostics.md).

## 3. The two permission checks

```mermaid
flowchart TD
    A["Authenticated user token on FS01"] --> B{"Share DACL allows requested operation?"}
    B -->|No| E["SMB denies request"]
    B -->|Yes| C{"NTFS DACL and file handle constraints allow?"}
    C -->|No| F["Filesystem access denied or sharing conflict"]
    C -->|Yes| D["File operation proceeds"]
    B --> G["Share access auditing: 5140 / 5145"]
    C --> H["File System auditing: matching SACL + 4656 / 4663"]
```

Remote access requires both layers to allow the desired operation. At each layer, the server evaluates the authenticated token's group SIDs, deny/allow ACE order and requested access. NTFS permissions also apply when logged locally; share access does not. Simplified matrix for the same identity, no other applicable ACEs/privileges, normal file handle.

| Share grant | NTFS effective rights | Remote outcome |
|---|---|---|
| Read | Modify | Read only |
| Change | Read & execute | Read only |
| Change | Modify | Read/write/delete as permitted by NTFS and handle rules |
| Full | Modify | Does not automatically grant ACL change |
| Denied | Full Control | No remote access |
| Read | Denied | Denied operation at filesystem |

Share **Read/Change/Full** are broad rights, while NTFS grants specific bits including FileSystemRights ReadAndExecute, Modify, FullControl and granular ACEs. Access-Based Enumeration (ABE) hides objects a user cannot access; it is not itself an authorization boundary. User token/group membership may be stale until a new logon/session; open handles retain rights. The [Accounts lesson](../../accounts/docs/accounts-complete.md) has the DACL and token model.

### 3.1 Share creation and policy parameters

| Cmdlet | Options | Purpose |
|---|---|---|
| New-SmbShare | -Name, -Path, -Description, -ReadAccess/-ChangeAccess/-FullAccess/-NoAccess | Export new local directory with chosen share ACL |
| New-SmbShare / Set-SmbShare | -EncryptData, -FolderEnumerationMode AccessBased or Unrestricted, -CachingMode, -ConcurrentUserLimit where supported | Per-share policy; identify application compatibility |
| Grant-SmbShareAccess | -Name -AccountName -AccessRight Read/Change/Full | Add allow ACE |
| Revoke-SmbShareAccess | -Name -AccountName | Remove account allow ACE |
| Block-SmbShareAccess / Unblock-SmbShareAccess | -Name -AccountName | Add/remove deny ACE; not a replacement for NTFS ACL |
| Remove-SmbShare | -Name, optional exact scope for cluster | Removes share definition and may close connections, not underlying files |
| Get-SmbShare / Get-SmbShareAccess | -Name, optional ScopeName | Validate exact share and permission list |

CachingMode concerns client Offline Files behavior; not disk write-back cache. Clustered continuously available shares have additional design requirements. Avoid granting Everyone FullControl to troubleshoot. The server maps the share path into a local folder; actual storage remains at that path.

## 4. Lab A — share from a standalone member/workgroup server

### 4.1 Requirements and controlled identity

Use two disposable Windows VMs CL01 and FS01, private test network, name resolution, console access to both. FS01 is **not a DC**. Use a supported file-serving edition; Windows Server role installed if required. Standard test users may authenticate to the isolated server using a local account subject to existing NTLM/security policy. If policy prohibits it, skip to domain version after Chapter 11, not disable controls. Use English/localized SIDs and 64-bit Windows PowerShell LocalAccounts module. No new broad firewall rules, no guest access. Existing authorized lab network rules must allow inbound TCP 445 from CL01; inspect approved scoped firewall rules if missing. No internet exposure.

On FS01 as admin, create a unique local standard account and directory on LabData R:. This is independent of Active Directory. Use current unique suffix and record the generated user/share names. Credential prompt uses SecureString rather than script plaintext.

```powershell
if ((Get-CimInstance Win32_ComputerSystem).DomainRole -ge 4) { throw 'Do not run on DC' }
if ((Get-Volume -DriveLetter R -ErrorAction Stop).FileSystem -ne 'NTFS') { throw 'Use lab NTFS volume' }
$suffix = [guid]::NewGuid().ToString('N').Substring(0,8)
$user = "SmbLab$suffix"
$share = "LabReports$suffix"
$path = Join-Path 'R:\' $share
$pw = Read-Host "Set a new strong lab-only password for $user" -AsSecureString
$u = New-LocalUser -Name $user -Password $pw -Description 'Disposable SMB lab user' -ErrorAction Stop
Remove-Variable pw
$account = "$env:COMPUTERNAME\$user"
$admins = [Security.Principal.SecurityIdentifier]::new('S-1-5-32-544')
$system = [Security.Principal.SecurityIdentifier]::new('S-1-5-18')
$adminName = $admins.Translate([Security.Principal.NTAccount]).Value

New-Item -ItemType Directory -Path $path -ErrorAction Stop | Out-Null
$acl = Get-Acl -LiteralPath $path -ErrorAction Stop
$acl.SetAccessRuleProtection($true,$false)
$inherit = [Security.AccessControl.InheritanceFlags]'ContainerInherit,ObjectInherit'
$prop = [Security.AccessControl.PropagationFlags]::None
foreach ($sid in @($admins,$system)) {
    $acl.AddAccessRule([Security.AccessControl.FileSystemAccessRule]::new(
        $sid,'FullControl',$inherit,$prop,'Allow'))
}
$acl.AddAccessRule([Security.AccessControl.FileSystemAccessRule]::new(
    $u.SID,'ReadAndExecute',$inherit,$prop,'Allow'))
Set-Acl -LiteralPath $path -AclObject $acl -ErrorAction Stop
Set-Content -LiteralPath (Join-Path $path 'sample.txt') -Value 'Read-only share marker' -ErrorAction Stop

New-SmbShare -Name $share -Path $path -ReadAccess $account -FullAccess $adminName -FolderEnumerationMode AccessBased -ErrorAction Stop
Get-SmbShare -Name $share
Get-SmbShareAccess -Name $share
(Get-Acl -LiteralPath $path).Access | Format-Table IdentityReference,FileSystemRights,AccessControlType,IsInherited
$account
$share
```

Only new folder inheritance is changed. Preserve SYSTEM and local Administrators FullControl; inspect exact ACL for unrelated ACEs. Ensure the test account isn't an administrator. Admin connects as admin and won't prove read-only behavior. Note if script stops after account creation, remove only that unique account/folder after preserving diagnostic output. Existing policies may deny network logon to local accounts; respect them.

### 4.2 Client: read allowed, write rejected

On CL01 in an ordinary user's session, use the exact FS01 hostname and printed share/user. Ensure there's no existing mapping to the same server under a different account; use fresh client user session or authorized dedicated VM instead of disconnecting others. W: must be unused.

```powershell
$server = Read-Host 'Actual FS01 hostname'
$share = Read-Host 'Exact generated share name'
$user = Read-Host 'Exact generated local account name'
if (Get-PSDrive W -ErrorAction SilentlyContinue) { throw 'W is already assigned' }
Resolve-DnsName $server
Test-NetConnection $server -Port 445
# Interactive password prompt, no plaintext or saved credentials.
$remote = "\\$server\$share"
& net.exe use W: $remote '*' "/user:$server\$user" /persistent:no
if ($LASTEXITCODE -ne 0) { throw 'Mapping failed; inspect reason, do not change authentication policy' }
Get-SmbMapping -LocalPath W:
Get-SmbConnection -ServerName $server | Format-List *
Get-Content -LiteralPath 'W:\sample.txt'
try {
    Set-Content -LiteralPath 'W:\denied.txt' -Value 'should fail' -ErrorAction Stop
    Write-Warning 'Unexpected write success: inspect both permission layers'
} catch {
    Write-Host "Write failed as expected if Access Denied: $($_.Exception.Message)"
}
```

Confirm actual error is access denied rather than no path/disk full. On FS01 inspect session identity, share ACL and file ACL. Test an open file without changing bytes: on CL01 open 'W:\sample.txt' read-only via [IO.File]::OpenRead; keep handle open briefly while FS01 runs Get-SmbOpenFile, then Dispose() in finally. Ordinary Get-Content may close handles before the server query sees them. SMB SessionId and Security LogonId are **different identifiers**; correlate using host, user, client, time, share, path and event LogonId rather than equating numbers.

### 4.3 Prove each layer separately

On FS01, only for the unique lab share, temporarily replace the user's Read share grant with Change. Leave NTFS read-only. Record original ACL. Disconnect W: on CL01, make sure no other test handle remains, remap, and expect another write denial attributable to NTFS layer. Compare share-check event and file-system failure audit if configured. Then restore Read share grant. Do not change anything on non-lab shares.

```powershell
# FS01, same session with exact unique lab values from 4.1.
Get-SmbShareAccess -Name $share
Revoke-SmbShareAccess -Name $share -AccountName $account -Confirm -ErrorAction Stop
Grant-SmbShareAccess -Name $share -AccountName $account -AccessRight Change -Confirm -ErrorAction Stop
Get-SmbShareAccess -Name $share
# After client has tested on a fresh connection, restore the original share grant.
Revoke-SmbShareAccess -Name $share -AccountName $account -Confirm -ErrorAction Stop
Grant-SmbShareAccess -Name $share -AccountName $account -AccessRight Read -Confirm -ErrorAction Stop
Get-SmbShareAccess -Name $share
```

If interrupted after the revoke, reconnect to console and restore the exact grant. Neither test changes folder ACL. If write succeeds unexpectedly, check effective account/group and inherited rights. In the later domain share lab use AGDLP [Accounts → Global groups → Domain Local groups → Permissions] on a member server instead of local user grants; see [main storage section 5](storage-complete.md#5-publish-reports-after-the-domain-lab).

### 4.4 Clean up

On CL01 close all lab handles and remove only W: mapping (net use W: /delete) after confirming it points to the generated share. Do not use net use * /delete. On FS01 verify Get-SmbOpenFile path and test identity have no opens, remove exact unique share with Remove-SmbShare -Name $share -Confirm, verify removed and preserve local sample until no longer needed. Remove only newly created account via Remove-LocalUser -Name $user -Confirm after checking account SID matches $u.SID; leave existing roles and other shares unchanged. No recursive removal of a mounted or reparse folder. The next audit exercise may need the share, so optionally retain it until completed. Data folders can be discarded with lab VM after saving external evidence.

## 5. SMB auditing and operational channels

### 5.1 Where a missing event can disappear

```mermaid
flowchart TD
    A["Client connects to FS01"] --> B["Authentication: target 4624 type 3 or 4625"]
    A --> C["DC Kerberos/NTLM records when applicable"]
    B --> D["Share creation/access: 5142-5144 / 5140"]
    D --> E["Per-object share check: 5145"]
    E --> F["NTFS request/use: 4656 / 4663 with SACL"]
    A --> G["SMBClient operational logs"]
    D --> H["SMBServer operational logs"]
    F --> I["FS01 Security log"]
    I --> J["WEF/agent to SIEM"]
```

This is evidence routing, not an assertion that all IDs occur for one request or every SMB message. On a managed file server File Share/Detailed File Share may be high volume. There is no per-share SACL to scope these policies; file-system auditing requires SACL (or effective global SACL). Microsoft specifically states 5145 failure is for denial at share level, not a denial at NTFS layer. See [event 5145](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/event-5145). Use the [complete advanced audit reference](../../logging/docs/audit-policy-reference.md) for subcategory mapping.

| Event ID | Where / policy | Meaning |
|---|---|---|
| 4624 | FS01 → Security → Logon Success | Successful network logon (typically LogonType 3) |
| 4625 | FS01 → Security → Logon Failure | Failed logon with status/substatus; not every access denied |
| 4768 / 4769 | DC/KDC → Account Logon | TGT or service ticket request; cached ticket means no new request needed |
| 4776 | Validating authority → Credential Validation | NTLM credential check, not proof of file access |
| 5140 | FS01 → File Share S/F | Share access, commonly first access to share in session |
| 5142 / 5143 / 5144 | FS01 → File Share Success | Share created, modified, removed |
| 5145 | FS01 → Detailed File Share S/F | Access check for relative path and rights; failure at share layer only |
| 5168 | FS01 → File Share Failure | SMB SPN check failed |
| 4656 / 4663 | FS01 → File System, matching SACL | Requested handle (S/F) / audited right used (S) |
| 4660 | FS01 → File System, matching delete audit | Actual object deletion, file name absent; correlate HandleId |
| 5156 / 5157 | Filtering host → Filtering Platform Connection S/F | WFP allowed/blocked connection; doesn't prove SMB login |
| SMBClient/SMBServer operational channels | Respective host and installed log | Negotiation, connectivity, security/capability and role diagnostics; event IDs version dependent |

### 5.2 Enable and verify in a disposable lab, not all production shares

On isolated FS01 before running client access, back up local policy to CSV; capture existing effective configuration. Use a separate console (not a persistent unattended production script). Confirm no domain GPO overrides or legitimate concurrent changes. These are system-wide switches for lab VM. Use locally installed names or GUIDs as [17.02](../../logging/docs/audit-policy-reference.md) explains.

```powershell
$backup = Join-Path $env:TEMP ('smb-audit-' + [guid]::NewGuid() + '.csv')
& auditpol.exe /backup "/file:$backup"
if ($LASTEXITCODE -ne 0 -or -not (Test-Path -LiteralPath $backup)) { throw 'No policy backup' }
try {
    foreach ($sub in 'Logon','File Share','Detailed File Share','File System') {
        & auditpol.exe /set "/subcategory:$sub" /success:enable /failure:enable
        if ($LASTEXITCODE -ne 0) { throw "Failed setting $sub" }
        & auditpol.exe /get "/subcategory:$sub"
    }
    $start = Get-Date
    # File System events still need matching SACL on the new folder/file.
    # Use scoped SACL on only the lab file as in 08.04, selecting the lab user SID and rights/outcomes.
    # In another session/VM repeat read and denied write; then return to this console.
    Read-Host 'Press Enter after client test and scoped SACL restore' | Out-Null
    Get-WinEvent -FilterHashtable @{
        LogName='Security'; ProviderName='Microsoft-Windows-Security-Auditing'
        Id=4624,4625,5140,5145,4656,4663; StartTime=$start
    } -ErrorAction SilentlyContinue | ForEach-Object {
        [xml]$xml = $_.ToXml()
        $f = @{}
        foreach ($field in $xml.Event.EventData.Data) {
            $f[[string]$field.Name] = [string]$field.'#text'
        }
        [pscustomobject]@{
            Time=$_.TimeCreated; Id=$_.Id; RecordId=$_.RecordId
            Subject=$f.SubjectUserName; Target=$f.TargetUserName
            SubjectLogonId=$f.SubjectLogonId; TargetLogonId=$f.TargetLogonId
            SourceIP=$f.IpAddress; Share=$f.ShareName
            RelativePath=$f.RelativeTargetName; Object=$f.ObjectName
            Mask=$f.AccessMask; Process=$f.ProcessName
        }
    } | Format-Table -AutoSize
} finally {
    & auditpol.exe /restore "/file:$backup"
    if ($LASTEXITCODE -ne 0) { Write-Warning "Restore failed; keep $backup and restore manually" }
    & auditpol.exe /get '/category:Object Access'
}
```

When selecting a SACL for failed access in GUI, file properties → Security → Advanced → Auditing → Add → exact lab user → type Failure (or All for both) → choose matching ReadData/WriteData/Delete rights. For a rejected new file creation, audit WriteData/AddFile on parent test folder because target file doesn't yet exist. Save original auditing settings and restore them on lab files/folder immediately after experiment. Do not enable Handle Manipulation if you don't need closes. Use [08.04 scoped SACL lab](ntfs-and-file-tools.md#72-lab-enable-only-needed-policy-add-a-narrow-sacl-generate-and-inspect-evidence).

Compare Security 4624 or 4625 fields (TargetLogonId for 4624) to SubjectLogonId in same FS01 audit records, within reboot/session context; 5145 shows relative target name and share path. FileSystem ProcessName may be server/system component rather than originating client application; don't attribute it to client process without client-side evidence. Failure 5145 is not expected when only NTFS rejects a write. Review all records rather than assuming an omitted message is evidence of no access. Verify original audit settings after restore; capture raw XML and actual host/ID/version/keyword/timestamp. Never publish private records or credentials.

### 5.3 Event channel diagnostics and bounded export

```powershell
Get-WinEvent -ListLog '*SMB*' |
    Select-Object LogName,IsEnabled,RecordCount,MaximumSizeInBytes
Get-WinEvent -ListProvider '*SMB*' | Select-Object Name
# Only read logs available and enabled on this host.
Get-WinEvent -ListLog '*SMBServer*' | Where-Object IsEnabled | ForEach-Object {
    Get-WinEvent -LogName $_.LogName -MaxEvents 15 -ErrorAction SilentlyContinue
} | Select-Object TimeCreated,LogName,ProviderName,Id,LevelDisplayName
```

Use [Windows logging](../../logging/docs/logging.md) for channel management, XML, sizes and forwarding. SMB operational channels and Security have separate enablement/retention. Windows Server 2025/Windows 11 24H2 offer additional signing/encryption auditing; consult installed provider metadata (Get-WinEvent -ListProvider ...). For network capture see [Pktmon and network tools](../../tools/docs/network-diagnostics.md); encryption hides payloads; capture only approved lab traffic. Do not disable encryption for an investigation.

## 6. File Server Resource Manager (FSRM) — folder policies

FSRM is a Windows Server role service. It manages classification, quotas, screens, reports and file management tasks; it is not SMB itself and applies on server storage even to applicable local operations. Use NTFS for lab. Check feature and platform support; not a client Windows feature in the same form. NTFS quotas track usage by file owner per volume; FSRM folder quotas count path/subtree usage, independent of user across applicable files. Hard quota prevents additional storage above limit; soft quota reports threshold without enforcing it. Notifications are configured separately (event/email/report etc.); a quota alone doesn't guarantee alert emission. File screens match filename patterns, not malware content; a file extension is not content validation.

```mermaid
flowchart TD
    A["Client or local process writes file"] --> B["NTFS access check"]
    B --> C["Applicable FSRM path policy"]
    C --> D{"Quota or active screen blocks?"}
    D -->|Yes| E["Reject matching write / create"]
    D -->|No| F["Continue file operation"]
    C --> G["Usage tracking and configured notifications"]
    G --> H["Application SRMSVC / storage reports"]
```

Conceptual relationship, not an exact kernel driver call order.

### 6.1 Role, cmdlets and command options

```powershell
Get-WindowsFeature FS-Resource-Manager
Get-Service SrmSvc -ErrorAction SilentlyContinue
Get-Command -Module FileServerResourceManager -ErrorAction SilentlyContinue
Get-FsrmQuota
Get-FsrmQuotaTemplate
Get-FsrmFileGroup
Get-FsrmFileScreen
Get-FsrmFileScreenTemplate
```

If role absent, on approved disposable Windows Server install Install-WindowsFeature FS-Resource-Manager -IncludeManagementTools. Use fsrm.msc (Server Manager Tools) → Quota Management → Quotas/Templates; File Screening Management → File Groups/Screens/Templates; Storage Reports Management. Legacy tools dirquota.exe, filescrn.exe, storrept.exe may exist depending on installation; use /? and modern cmdlets rather than parsing text. Do not uninstall a pre-existing role.

| Cmdlet | Core options | Meaning |
|---|---|---|
| New-FsrmQuota | -Path, -Size, -SoftLimit, -Template, -Threshold | New folder quota; default is hard limit when not soft |
| Set-FsrmQuota | -Path and configured properties | Modify exact quota |
| New-FsrmAutoQuota | -Path -Template | Generate quotas on existing/new child folders via a template |
| Get-FsrmQuota | -Path | Usage/limit/status per configured folder |
| New-FsrmFileGroup | -Name -IncludePattern/-ExcludePattern | Filename patterns |
| New-FsrmFileScreen | -Path -IncludeGroup -Active or template | Active rejects matching saves; passive monitors |
| New-FsrmFileScreenException | -Path -IncludeGroup | Explicit allowed file group exception under applicable screen |
| Remove-FsrmQuota / Remove-FsrmFileScreen / Remove-FsrmFileGroup | Exact path/name | Remove only owned test objects, not contents |
| Get-FsrmStorageReport / New-FsrmStorageReport | Report type, namespace, schedule options | Discover local parameter sets and specify storage scope |

Use Get-Help <cmdlet> -Full before changing policies. Templates apply standard thresholds and actions. In GUI configure alert thresholds (e.g. 80%, 90%, 100%), event log notification and test notification; reports may consume resources; don't point mail actions to real users in lab. Notifications are rate-limited and not a complete audit trail. See [FSRM overview](https://learn.microsoft.com/en-us/windows-server/storage/fsrm/fsrm-overview).

### 6.2 Lab B — soft versus hard quota and file screen

On dedicated NTFS R: on FS01, role installed, create unique temporary folders that contain no shares or existing quotas. Check that no inherited quota/screen affects path. Run elevated, all names generated. Write dense byte files, not sparse files. There is no need to fill the volume.

```powershell
$fsrmRoot = Join-Path 'R:\' ('LabFSRM-' + [guid]::NewGuid())
New-Item -ItemType Directory -Path $fsrmRoot -ErrorAction Stop | Out-Null
$soft = Join-Path $fsrmRoot 'soft'
$hard = Join-Path $fsrmRoot 'hard'
$screen = Join-Path $fsrmRoot 'screen'
New-Item -ItemType Directory -Path $soft,$hard,$screen -ErrorAction Stop | Out-Null
New-FsrmQuota -Path $soft -Size 2MB -SoftLimit -Description 'Disposable soft quota' -ErrorAction Stop
New-FsrmQuota -Path $hard -Size 2MB -Description 'Disposable hard quota' -ErrorAction Stop
$b = New-Object byte[] (3MB)
$rng = [Security.Cryptography.RandomNumberGenerator]::Create()
try { $rng.GetBytes($b) } finally { $rng.Dispose() }
[IO.File]::WriteAllBytes((Join-Path $soft 'large.bin'),$b)
try {
    [IO.File]::WriteAllBytes((Join-Path $hard 'large.bin'),$b)
    Write-Warning 'Unexpected success; inspect effective quota'
} catch { Write-Host "Check actual quota-related write error: $($_.Exception.Message)" }
Get-FsrmQuota -Path $soft | Format-List *
Get-FsrmQuota -Path $hard | Format-List *
$group = 'LabBlocked-' + [guid]::NewGuid().ToString('N')
New-FsrmFileGroup -Name $group -IncludePattern '*.labblocked' -ErrorAction Stop
New-FsrmFileScreen -Path $screen -IncludeGroup $group -Active:$true -ErrorAction Stop
Set-Content -LiteralPath (Join-Path $screen 'ok.txt') 'allowed' -ErrorAction Stop
try {
    Set-Content -LiteralPath (Join-Path $screen 'test.labblocked') 'test' -ErrorAction Stop
    Write-Warning 'Unexpected screen allow'
} catch { Write-Host "Check actual file-screen error: $($_.Exception.Message)" }
Get-FsrmFileScreen -Path $screen | Format-List *
Get-WinEvent -FilterHashtable @{LogName='Application';ProviderName='SRMSVC';StartTime=(Get-Date).AddMinutes(-15)} -ErrorAction SilentlyContinue |
    Select-Object TimeCreated,Id,LevelDisplayName,Message
```

Expected: soft folder accepts 3 MiB despite 2 MiB limit; hard rejects growth past limit (may leave a partial/empty file). Allowed .txt succeeds; active screen rejects .labblocked. Verify actual messages and usage because an unrelated ACL or disk-full failure isn't quota proof. No SRMSVC event is guaranteed unless a notification/action is configured. To show passive mode, create another separate folder and passive screen using -Active:$false and configured notification; do not weaken a real active screen. Use [SRMSVC diagnostic guidance](https://learn.microsoft.com/en-us/troubleshoot/windows-server/backup-and-storage/troubleshoot-file-server-resource-manager).

Cleanup only after confirming test paths: Remove-FsrmFileScreen -Path $screen -Confirm; Remove-FsrmFileGroup -Name $group -Confirm after verifying no other screen references it; Remove-FsrmQuota -Path $soft -Confirm and same for $hard. Verify absence of exact objects, leave any lab data for later removal in the disposable VM. Don't remove pre-existing FSRM setup.

## 7. SMB availability, performance and troubleshooting

### 7.1 Performance and availability concepts

A client can connect over multiple network interfaces with SMB Multichannel; SMB Direct uses supported RDMA hardware, network and configuration to reduce CPU/latency. Leases/oplocks allow controlled caching; durable/persistent handles can support reconnects in applicable deployments. Neither feature provides a separate backup copy. A standalone share is not a failover cluster. DFS Namespaces provides referrals to logical paths, DFS Replication distributes files but does not synchronize open-file locks or replace consistency/backup. See [08.02 VSS and DFSR](vss-dfsr.md) and [Failover Clustering](../../server-roles/docs/failover-clustering.md).

```powershell
# Client
Get-SmbMultichannelConnection | Format-List *
Get-SmbClientNetworkInterface
# Server
Get-SmbServerNetworkInterface
Get-NetAdapter | Select-Object Name,Status,LinkSpeed
Get-Counter -ListSet '*SMB*' | Select-Object CounterSetName,Paths
```

Empty multichannel output can mean no active connection, unsupported feature or only one eligible path. Observe actual selected interface pairs and RDMA support; no need to alter global multichannel or signing settings. Disk latency and file-server CPU can dominate SMB performance even on a fast link. Investigate client, network, server counters and storage with time-matched evidence.

### 7.2 Troubleshooting decision tree

```mermaid
flowchart TD
    A["UNC path inaccessible"] --> B{"DNS resolves correct host?"}
    B -->|No| C["Name resolution, DNS suffix / record"]
    B -->|Yes| D{"TCP 445 succeeds?"}
    D -->|No| E["Routing, scoped firewall, listener"]
    D -->|Yes| F{"SMB session established?"}
    F -->|No| G["Dialect, signing/encryption, identity, SPN, policy"]
    F -->|Yes| H{"Correct share and path?"}
    H -->|No| I["Share name, DFS referral, mapping context"]
    H -->|Yes| J{"Allowed by both ACLs?"}
    J -->|No| K["Share then NTFS effective access / token"]
    J -->|Yes| L["Handle locks, quota, file screens, disk health"]
```

| Symptom | Inspect or test | Don't assume |
|---|---|---|
| System error 53 / path not found | DNS, TCP, name and UNC | Firewall is only cause |
| System error 67 | Share name, actually hosted, DFS target | A valid hostname means share exists |
| Access denied | Session user, share access, filesystem ACL, logon rights, SACL evidence | Disable signing or broaden ACL |
| Multiple connections with same server different credentials (1219) | Existing client mapping/session, use fresh lab user context | Delete all mappings or cache passwords |
| Read works but creation fails | Share Read vs Change, parent AddFile, FSRM quota/screen | File read permission implies write |
| Access works in one shell but not scheduled task | Token/logon context, UNC path, service account | Drive mappings exist globally |
| File in use | Get-SmbOpenFile; local handles separately | Force close without owner approval |
| 5145 seen but no 4663 | Matching NTFS SACL, operation reached file layer, actual rights and host | Share access check proves actual data read |
| Slow SMB | Selected interfaces, latency, CPU, disk, retransmission, locking | Modify SMB security defaults |

## 8. Learning checkpoint

Explain the differences between TCP connection, SMB session, tree, file handle, mapping and local filesystem. Show one read and one denied write with correct server identity and both ACLs, then test denial at the NTFS layer while share permits Change. Show what 5145 and 4663 mean and where they land. Demonstrate soft/hard quota and active file screen with known marker files, then restore. Use recorded results rather than claiming live validation before running the exercise.

Read [09 Networking](../../networking/docs/networking.md), [10 AD DS](../../active-directory/docs/active-directory-complete.md), [11 Authentication](../../authentication/docs/authentication-complete.md) before domain share work, then [17 Logging](../../logging/docs/logging.md), [18 Collection](../../collection/docs/collection-complete.md) for central delivery and [08.01 iSCSI/dedup](iscsi-dedup.md), [08.02 VSS/DFSR](vss-dfsr.md) for advanced storage projects.

## References

- [SMB File Sharing overview](https://learn.microsoft.com/en-us/windows-server/storage/file-server/file-server-smb-overview)
- [SMB signing](https://learn.microsoft.com/en-us/windows-server/storage/file-server/smb-signing) · [SMB feature descriptions](https://learn.microsoft.com/en-us/windows-server/storage/file-server/smb-feature-descriptions)
- [SMB negotiation, session setup and tree connect failures](https://learn.microsoft.com/en-us/troubleshoot/windows-server/networking/negotiate-session-setup-tree-connect-fails)
- [SmbShare cmdlet reference](https://learn.microsoft.com/en-us/powershell/module/smbshare/) · [New-SmbShare](https://learn.microsoft.com/en-us/powershell/module/smbshare/new-smbshare?view=windowsserver2022-ps)
- [Audit File Share](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/audit-file-share) · [Audit Detailed File Share](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/audit-detailed-file-share) · [5145](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/event-5145)
- [FSRM overview](https://learn.microsoft.com/en-us/windows-server/storage/fsrm/fsrm-overview) · [New-FsrmQuota](https://learn.microsoft.com/en-us/powershell/module/fileserverresourcemanager/new-fsrmquota) · [New-FsrmFileScreen](https://learn.microsoft.com/en-us/powershell/module/fileserverresourcemanager/new-fsrmfilescreen)
- [SMB Direct](https://learn.microsoft.com/en-us/windows-server/storage/file-server/smb-direct)
