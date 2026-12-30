# 14.06 — Windows OpenSSH server, keys, SFTP and PowerShell over SSH

[14.05 RDP](rdp-rds.md) · [Chapter guide](../../14-remote-management/README.md) · [14.07 JEA and remote automation →](delegated-automation.md)

**Lab:** FS01 Windows Server 2022/2025 or supported Windows client; CL01 / Ubuntu management client. Isolated network, fixed management source and local console. Live Windows validation pending.

## 1. What SSH does

SSH (Secure Shell) is a protocol providing protected transport, server identity, user authentication and channel multiplexing [multiple logical streams within one connection]. Like Linux sshd, Windows OpenSSH server listens on TCP 22 by default. Windows accounts and access tokens still govern the resulting process. The server is separate from Windows Terminal and PowerShell.

```mermaid
sequenceDiagram
    participant C as SSH client
    participant S as Windows sshd
    participant A as Windows account validation
    participant P as Shell or configured subsystem
    C->>S: TCP connection and SSH negotiation
    C->>S: Key exchange, verify server host key
    S-->>C: Encrypted integrity-protected transport
    C->>S: User public-key signature or approved authentication
    S->>A: Account and authorization checks
    A-->>S: Identity and result
    C->>S: Channel request
    S->>P: Shell, command or SFTP/PSRP subsystem
    P-->>C: Output over encrypted channel
```

Host key proves server identity: compare fingerprint over a separate trusted channel. User private key proves possession of that credential by signature, not by transmitting private key. User public key and server host public key are different. Key exchange (e.g. supported ephemeral algorithms) derives session keys; symmetric encryption protects data, integrity mechanisms authenticate messages. Negotiate only algorithms allowed by up-to-date server/client and organizational policy. Do not force obsolete algorithms to make an old client connect.

## 2. Windows binaries and configuration

| Item | Location / function |
|---|---|
| ssh.exe | Client |
| sshd.exe | Server daemon [background service program] |
| ssh-keygen.exe | Key generation and fingerprints |
| ssh-agent.exe / ssh-add.exe | Optional local protected key handling |
| scp.exe / sftp.exe | Supported file-transfer clients |
| Service sshd | Incoming server |
| %ProgramData%\ssh\sshd_config | Server configuration |
| %ProgramData%\ssh\ssh_host_*_key | Private host keys, protected |
| %USERPROFILE%\.ssh\authorized_keys | Non-administrator per-user accepted public keys (default) |
| %USERPROFILE%\.ssh\known_hosts | Client's remembered server host keys |
| %USERPROFILE%\.ssh\config | Client options |
| %ProgramData%\ssh\administrators_authorized_keys | Default Windows administrator group match file |

Windows defaults and features vary by bundled OpenSSH version. Check installed state, not just a guide:

```powershell
Get-WindowsCapability -Online -Name 'OpenSSH*' | Select-Object Name,State
Get-Service sshd,ssh-agent -ErrorAction SilentlyContinue
Get-Command ssh.exe,sshd.exe,ssh-keygen.exe -ErrorAction SilentlyContinue
ssh.exe -V
```

Server 2025 includes OpenSSH by default; older supported Windows releases may need optional capability installation. Client capability alone cannot accept connections.

## 3. Install and start deliberately

Console on destination, elevated. Check Windows update/Features on Demand source per Chapter 01 if offline. Use approved package source. Only install missing server capability:

```powershell
$c = Get-WindowsCapability -Online -Name 'OpenSSH.Server*'
$c | Select-Object Name,State
if ($c.State -ne 'Installed') { Add-WindowsCapability -Online -Name $c.Name }
Get-Service sshd
Get-NetFirewallRule -Name 'OpenSSH-Server-In-TCP' -ErrorAction SilentlyContinue |
    Select-Object Name,Enabled,Profile,Direction,Action
```

Installation can create a broad inbound rule. Inspect its remote address and profile. Restrict active rule to actual management source and appropriate profile; do not add a narrow rule while leaving a broader parallel allow. In an unmanaged disposable domain lab only, after capturing previous rule/filter and confirming name:

```powershell
$rule = Get-NetFirewallRule -Name 'OpenSSH-Server-In-TCP' -ErrorAction Stop
$rule | Get-NetFirewallAddressFilter
$src = [ipaddress](Read-Host 'Actual fixed management IP')
# Local rule only; use GPO if managed. Review other allow rules first.
Set-NetFirewallRule -Name $rule.Name -Profile Domain -RemoteAddress $src.IPAddressToString
Start-Service sshd
Get-NetTCPConnection -State Listen -LocalPort 22
```

If automatic rule absent, create a separately named TCP 22 inbound allow limited to approved IP/profile and service requirements. If the first start creates default config and host keys, keep exposure to the restricted source and configure account exclusions before allowing further users. Set-Service sshd -StartupType Automatic only if lab requires persistence. Do not open a public SSH listener.

## 4. Read configuration like Linux

Open in elevated editor (preserve ACL and backup protected prior file). If absent, supported initial service start creates default config. Inspect installed binary version and actual config; use Windows-specific options documentation.

```powershell
$cfg = Join-Path $env:ProgramData 'ssh\sshd_config'
Get-Content -LiteralPath $cfg |
    Where-Object { $_ -match '^\s*(Port|ListenAddress|PasswordAuthentication|PubkeyAuthentication|AuthorizedKeysFile|AllowUsers|AllowGroups|DenyUsers|DenyGroups|Subsystem|Match|LogLevel|SyslogFacility)\b' }
$cfg
Get-Command sshd.exe
sshd.exe -t -f $cfg
```

| Setting | Meaning |
|---|---|
| Port, ListenAddress | Listener; does not update firewall automatically |
| PubkeyAuthentication | Allow public key identity |
| PasswordAuthentication | Allow password auth through SSH's protected transport |
| AuthorizedKeysFile | Accepted user public keys path |
| AllowUsers / AllowGroups | Permit explicitly authorized users/groups |
| DenyUsers / DenyGroups | Exclude identities |
| Match | Conditional block, affects following options until next Match/end |
| Subsystem | Maps request (e.g. sftp or powershell) to a program |
| AllowTcpForwarding | Whether applicable forwarding channel is allowed |
| LogLevel, SyslogFacility | Logging behavior |

Not every Linux OpenSSH directive is supported on Windows. Account matching uses Windows name-resolution rules; use documented lower-case user/group pattern, test real domain form. Windows OpenSSH only documents password and publickey as available authentication methods in current supported configuration; do not assume arbitrary PAM/GSSAPI server behavior from Linux.

Create dedicated local group Lab-SSH-Users on FS01 with intended domain user only; on Server 2025 explore built-in OpenSSH Users according to role guidance. The authorized-key lab uses a nonadministrator user. Prefer explicit AllowGroups for the reviewed group, and review any existing Allow/Deny patterns.

On FS01 as administrator, for a new isolated member only, create the narrowly scoped local group and add the actual existing domain lab identity. Stop if an existing group has the same name; do not overwrite membership. Confirm the test user has no independent administrator membership.

```powershell
$group = 'Lab-SSH-Users'
if (Get-LocalGroup -Name $group -ErrorAction SilentlyContinue) { throw 'Group already exists; review before reuse' }
New-LocalGroup -Name $group -Description 'Authorized lab SSH users' -ErrorAction Stop
Add-LocalGroupMember -Group $group -Member 'LAB\priya' -ErrorAction Stop
Get-LocalGroupMember -Group $group
```

Substitute the actual domain name and test account. On cleanup remove only the newly added group and membership if no other dependencies exist.

Example intended **global** settings, edit existing lines before any Match block, do not append duplicate contradictory values:

```text
PubkeyAuthentication yes
AllowGroups lab-ssh-users
AllowTcpForwarding no
SyslogFacility AUTH
LogLevel INFO
```

Keep current authentication policy until approved key test succeeds over a second session and console; then if key-only intended change PasswordAuthentication no in the appropriate global context. Do not lock out admins or remove other required access. Set a policy change for authorized lab only.

```powershell
sshd.exe -t -f $cfg
if ($LASTEXITCODE -ne 0) { throw 'Invalid sshd configuration; do not restart' }
# Approved maintenance window with console available
Restart-Service sshd
Get-Service sshd
```

Syntax check does not prove correct account/key permissions or actual ability to connect. Confirm actual connection after change.

## 5. Host key and user key lab

On FS01 verify server public key fingerprint via console (use algorithm actually offered):

```powershell
ssh-keygen.exe -lf "$env:ProgramData\ssh\ssh_host_ed25519_key.pub"
```

If that file is absent inspect public host keys and select matching supported algorithm. Never read/export private host key. On Ubuntu management workstation:

```bash
# New dedicated file; don't overwrite an existing key
mkdir -p ~/.ssh
chmod 700 ~/.ssh
ssh-keygen -t ed25519 -f ~/.ssh/lab_fs01_ed25519 -C "lab-fs01-management"
ssh-keygen -lf ~/.ssh/lab_fs01_ed25519.pub
```

Check file absence before generation, use passphrase when prompted. Use an approved algorithm per policy. Only the public .pub content is installed on FS01 for the intended nonadmin account. On FS01 sign into that lab user's existing local profile (console) and copy public line through approved method; no private key transfer. Ensure .ssh/authorized_keys exists as text with one valid public key per line. Preserve existing authorized keys—do not replace an existing file.

```powershell
# Run as the intended lab user in their own console/profile.
$dir = Join-Path $env:USERPROFILE '.ssh'
$ak = Join-Path $dir 'authorized_keys'
New-Item -Path $dir -ItemType Directory -Force | Out-Null
if (Test-Path -LiteralPath $ak) { throw 'Existing authorized_keys; review and append only approved new line' }
$pub = Read-Host 'Paste only the approved PUBLIC key line'
if ($pub -notmatch '^ssh-ed25519\s+\S+') { throw 'Expected one Ed25519 public key' }
Set-Content -LiteralPath $ak -Value $pub -Encoding ascii
ssh-keygen.exe -lf $ak
icacls.exe $dir
icacls.exe $ak
```

For existing profiles, inspect owner and ACL; OpenSSH refuses insecure authorized key files. Restrict write access to the intended account and documented trusted principals, protect directory too. For new nonadmin key file in this lab, remove inherited broad entries and allow user and SYSTEM (verify any existing explicit ACEs; do not change whole profile):

```powershell
$sid = [System.Security.Principal.WindowsIdentity]::GetCurrent().User.Value
icacls.exe $ak /inheritance:r /grant:r "*$($sid):(F)" '*S-1-5-18:(F)'
icacls.exe $ak
```

Inspect for unexpected explicit ACEs and owner; if wrong, repair only this file according to supported Windows ACL guidance before testing. Default Windows administrator group handling uses shared administrators_authorized_keys; Microsoft's documented file ACL limits access to SYSTEM and Administrators. This lab deliberately does not use administrator login or that shared key file.

From Ubuntu, prefer UPN form if supported by actual Windows account resolution; -l avoids ambiguity with @ in username:

```bash
ssh -i ~/.ssh/lab_fs01_ed25519 -o IdentitiesOnly=yes -l 'priya@lab.example' fs01.lab.example
```

Compare displayed host fingerprint with the console, only accept exact match. If it changes, investigate authorized key rotation or wrong server; don't globally disable host verification or indiscriminately delete known_hosts. At shell run whoami.exe, hostname.exe, exit. Windows OpenSSH default shell may be cmd.exe, even if interactive Windows Terminal normally opens PowerShell.

## 6. Default shell and PowerShell remoting over SSH

A normal SSH shell and PowerShell remoting subsystem are distinct. Inspect server shell config:

```powershell
Get-ItemProperty -Path 'HKLM:\SOFTWARE\OpenSSH' -Name DefaultShell -ErrorAction SilentlyContinue
Get-Command pwsh.exe,powershell.exe -ErrorAction SilentlyContinue
```

If necessary change DefaultShell using Microsoft's supported registry setting with validated exact executable path, change window and previous-state backup. This affects users of the server; do not change just to run a single command. For example normal SSH can explicitly run an approved powershell.exe command without changing default shell.

For PSRP over SSH install supported PowerShell 7 on both ends; inspect actual path. In sshd_config add correct subsystem before Match. OpenSSH Windows subsystem paths with spaces have known compatibility considerations; Microsoft documents using a supported path without spaces (for example a verified short path or approved symbolic link to pwsh.exe). Do not guess 8.3 short path.

```text
# Example only if installed and path verified:
Subsystem powershell C:/progra~1/powershell/7/pwsh.exe -sshs -NoLogo
```

Validate sshd -t, restart in approved window, test ordinary SSH and subsystem with same trusted hostname:

```powershell
# PowerShell 7 client with SSH executable and verified target host key
$s = New-PSSession -HostName 'fs01.lab.example' -UserName 'priya@lab.example' -KeyFilePath "$HOME/.ssh/lab_fs01_ed25519"
try {
    Invoke-Command -Session $s -ScriptBlock { hostname; whoami; $PSVersionTable.PSVersion }
} finally { Remove-PSSession $s }
```

SSH remoting does not use the WinRM listener or its JEA endpoint configuration model. Supported session features differ; use WS-Man JEA for constrained endpoint exercise in 14.07. Do not claim plain SSH shell grants a JEA role.

## 7. SFTP / scp and authorized data transfer

SFTP is file transfer within an SSH subsystem, not FTPS. Current scp implementations may use SFTP by default; check version and supported behavior. Prefer explicit SFTP and dedicated test directory accessible to user.

```bash
sftp -i ~/.ssh/lab_fs01_ed25519 -o IdentitiesOnly=yes -o User='priya@lab.example' fs01.lab.example
# At sftp> prompt use pwd, lpwd, ls, lls, cd/lcd, get, put, bye
```

Before put/get verify source/destination path, ACL and data approval. Windows server SFTP path syntax differs from local shell; use pwd and ls to confirm. Do not use SSH forwarding as an unapproved path around firewall or network segmentation. Disable unused forwarding with supported directive/policy where required.

## 8. Logging and rollback

Default Windows OpenSSH logs to Windows Event Log via ETW (discover OpenSSH channels). SyslogFacility LOCAL0 switches to files under %ProgramData%\ssh\logs; it does **not** automatically forward remote syslog. Set LogLevel VERBOSE for bounded approved diagnostics, restart, reproduce one request, restore. Configure file collection, size/retention and secure directory according to installed version and Chapter 17; do not assume Linux logrotate is installed.

```powershell
Get-WinEvent -ListLog '*OpenSSH*'
Get-WinEvent -LogName 'OpenSSH/Operational' -MaxEvents 30 |
    Select-Object TimeCreated,Id,ProviderName,RecordId
Get-Service sshd
```

Event message/ID patterns vary by version; verify the installed provider and actual authentication record. Combine source client, SSH server identity, Windows logon/process and command/action evidence. Do not log every command or key material merely to debug an authentication failure.

Undo only the lab public key, local group membership, specific server config and firewall edits; use prior protected backup and console, syntax check before restart. If service/capability was newly installed only for lab, remove/restore after verifying dependencies. Do not delete host keys casually—they are the server identity.

## References

- [OpenSSH for Windows overview](https://learn.microsoft.com/en-us/windows-server/administration/openssh/openssh-overview)
- [Install OpenSSH](https://learn.microsoft.com/en-us/windows-server/administration/openssh/openssh_install_firstuse)
- [Server configuration](https://learn.microsoft.com/en-us/windows-server/administration/openssh/openssh-server-configuration)
- [Key-based authentication](https://learn.microsoft.com/en-us/windows-server/administration/openssh/openssh_keymanagement)
- [OpenSSH verbose logging](https://learn.microsoft.com/en-us/troubleshoot/windows-server/system-management-components/enable-openssh-verbose-logging)
- [PowerShell over SSH](https://learn.microsoft.com/en-us/powershell/scripting/security/remoting/ssh-remoting-in-powershell)

[14.07 Delegated remote automation →](delegated-automation.md)
