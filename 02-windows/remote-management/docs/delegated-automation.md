# 14.07 — Delegated administration, JEA, automation and repeatable inventory

[14.06 OpenSSH](windows-openssh.md) · [Chapter guide](../../14-remote-management/README.md) · [14.08 Auditing and investigation →](remote-management-audit.md)

**Lab:** isolated member server, separate operator and administrator, approved WinRM configuration. Complete [03.02 JEA implementation](../../powershell/docs/jea.md) for the detailed .psrc/.pssc build; this lesson applies it to remote operations. Live validation pending.

## 1. A management program needs a role, not Domain Admin

Suppose the helpdesk needs to check Windows Time on FS01. Giving it Local Administrators allows far more than that. Giving it WMI namespace read access is suitable when the provider returns the required status; giving it full PowerShell endpoint access can be unnecessary. Use JEA (Just Enough Administration) for defined task-oriented command access.

```mermaid
flowchart TD
    U["Helpdesk operator"] --> W["Authenticated WinRM request"]
    W --> E["Named endpoint ACL"]
    E --> R["RoleDefinitions and role capability"]
    R --> C["Approved fixed command and parameters"]
    C --> I["Limited effective run-as identity"]
    I --> O["Target service or resource ACL"]
    O --> A["Return selected properties"]
    C --> L["Protected evidence of caller and action"]
```

| Model | Best fit |
|---|---|
| CIM and narrow namespace permission | Inventory/read-only management data |
| JEA | Approved narrow administrative task with a named endpoint |
| Interactive RDP | Human desktop interaction with explicit logon rights |
| Ordinary PSSession | Operator already authorized for full shell |
| Scheduled task / service identity | Recurring work, lifecycle and logs independent of interactive session |
| Central management gateway | Privileged access from restricted management subnet, named admin identity |
| Desired State Configuration | Declarative inventory/configuration management (03.01 DSC) |

Ansible, Windows Admin Center, MMC, custom PowerShell script and agent all still need individual transport, authentication and resource authorization. A GUI does not waive permissions.

## 2. Apply the existing JEA project in course order

The [03.02 implementation](../../powershell/docs/jea.md) already teaches creation of a restricted endpoint, ACL, role capability and run-as group from scratch. Complete it on JEA01 as written, or substitute your dedicated FS01 lab before setting access. Do not build duplicate conflicting endpoints.

| Object from project | Purpose |
|---|---|
| LAB\GG_JEA_LabOperators | Connecting operator group |
| JEA_LabReadOnly local group | Limited virtual-account run-as membership |
| HandbookJEA module / RoleCapabilities | Admin-owned role discovery |
| HandbookLabClock.psrc | Expose fixed Get-LabClockStatus wrapper only |
| HandbookLab.pssc | RestrictedRemoteServer, role mapping, virtual account and transcript directory |
| HandbookLab endpoint | Registered named PowerShell connection |

Do not use default virtual account administrator rights unnecessarily; never deploy this lab on a DC. A gMSA is suitable only for explicitly designed domain backend rights. Virtual account may appear as machine account on the network; connecting user and effective run-as identity are not interchangeable. Protect role/module and .pssc from operators. Endpoint ACL controls connect permission, role definitions control command visibility and resource rights control final action.

```powershell
# On role host, administrator
Get-PSSessionConfiguration -Name HandbookLab | Select-Object Name,Permission,PSVersion
Get-PSSessionCapability -ConfigurationName HandbookLab -Username 'LAB\jeatest'
Get-Help New-PSRoleCapabilityFile -Full
Get-Help New-PSSessionConfigurationFile -Full
Get-Help Register-PSSessionConfiguration -Full
```

Use actual identity and group from Chapter 03. Verify restricted commands and endpoint permission; multiple roles combine, so test actual group intersections. A restricted role must not expose arbitrary commands, unvalidated script blocks or generic executable launch. See PowerShell Chapter 03 for detailed construction and rollback.

## 3. Test a positive and negative access matrix

On CL01 as the designated nonadministrator fresh logon:

```powershell
$server = 'jea01.lab.example' # or documented replacement FS01
$s = New-PSSession -ComputerName $server -ConfigurationName HandbookLab -Authentication Kerberos -ErrorAction Stop
try {
    Invoke-Command -Session $s -ScriptBlock { Get-LabClockStatus } -ErrorAction Stop
    # Read-only negative test: must not be exposed by role
    try {
        Invoke-Command -Session $s -ScriptBlock { Get-ChildItem C:\ } -ErrorAction Stop
        Write-Warning 'Unexpected access: stop use and review endpoint'
    } catch {
        [pscustomobject]@{ Test='Directory enumeration'; Outcome='Rejected'; ErrorId=$_.FullyQualifiedErrorId }
    }
} finally { Remove-PSSession $s }
```

| Test | Expected |
|---|---|
| Operator connects to HandbookLab | Allowed |
| Operator invokes fixed clock status | Allowed |
| Operator lists filesystem or arbitrary service | Rejected/unavailable |
| Unauthorized group member excluded | Connection rejected |
| Operator accesses default full endpoint | Denied unless independently authorized |
| Operator edits role file | Denied |
| Operator reads protected transcripts | Denied, unless separately approved evidence role |

Capture actual results; if unexpected access succeeds, stop endpoint use and have administrator review command exposure, role unions, endpoint ACL and virtual identity. Do not try exploitation. When finished, unregister only the named lab endpoint and remove only associated lab objects according to Chapter 03. Registration/unregistration can restart WinRM; plan with console.

## 4. Automate approved operations in PowerShell

For operations with an approved fixed role, prefer small typed outputs and explicitly named sessions. The operator should not execute arbitrary code in a trusted wrapper. A full PowerShell endpoint must be independently approved.

```powershell
$targets = @('jea01.lab.example')
$results = foreach ($t in $targets) {
    $s = $null
    try {
        $s = New-PSSession -ComputerName $t -ConfigurationName HandbookLab -Authentication Kerberos -ErrorAction Stop
        $r = @(Invoke-Command -Session $s -ScriptBlock { Get-LabClockStatus } -ErrorAction Stop)
        [pscustomobject]@{ Target=$t; UTC=(Get-Date).ToUniversalTime(); State='OK'; Data=$r; ErrorId=$null }
    } catch {
        [pscustomobject]@{ Target=$t; UTC=(Get-Date).ToUniversalTime(); State='QueryFailed'; Data=@(); ErrorId=$_.FullyQualifiedErrorId }
    } finally {
        if ($s) { Remove-PSSession $s }
    }
}
$results | ConvertTo-Json -Depth 5
```

Don't create directories on targets or save logs containing credentials. Write result to an authorized local directory with access controls and retention. Only authenticated approved targets appear in list; do not sweep unapproved hosts. Keep retries bounded and separate access failures from application state. For scheduled automation use designated least-privileged task principal; an interactive Kerberos ticket need not be available in background session.

## 5. Ansible from Ubuntu (optional on-premises)

Ansible is an orchestration tool: control node executes tasks over an approved connection plugin. Windows modules run against Windows target; agentless does not mean no service is needed. This example targets one existing lab host with the authorized full management endpoint, not JEA (many Ansible Windows modules need PowerShell functionality unavailable in restricted endpoints).

On Ubuntu install approved Ansible package or isolated virtual environment and pinned compatible ansible-core, ansible.windows collection, pywinrm Kerberos dependencies and OS Kerberos tooling. Review distro-specific dependencies and repository policy. Example commands for a disposable Ubuntu environment after selecting supported versions from official package source:

```bash
python3 -m venv ~/ansible-lab
source ~/ansible-lab/bin/activate
python -m pip install ansible-core 'pywinrm[kerberos]'
ansible-galaxy collection install ansible.windows
ansible --version
ansible-galaxy collection list
```

For production pin reviewed versions and hashes; installation may require system Kerberos development libraries and network access. Configure /etc/krb5.conf for real lab realm/DNS, verify time, get explicit ticket interactively (do not embed password), and trust lab CA chain in the Python client trust store.

```bash
kinit priya@LAB.EXAMPLE
klist
```

Use actual authorized inventory user. In inventory.yml (replace sample hostname, user and approved transport; this assumes HTTPS listener already verified in 14.03):

```yaml
all:
  children:
    windows_lab:
      hosts:
        fs01.lab.example:
      vars:
        ansible_connection: winrm
        ansible_port: 5986
        ansible_winrm_scheme: https
        ansible_winrm_transport: kerberos
        ansible_winrm_kinit_mode: manual
        ansible_user: priya@LAB.EXAMPLE
        ansible_winrm_server_cert_validation: validate
        # If needed set ansible_winrm_ca_trust_path to approved CA PEM bundle
```

No password in inventory. Check actual connection-plugin options with ansible-doc -t connection winrm. Validate one target before any playbook change:

```bash
ansible-inventory -i inventory.yml --graph
ansible windows_lab -i inventory.yml --limit fs01.lab.example -m ansible.windows.win_ping
ansible windows_lab -i inventory.yml --limit fs01.lab.example -m ansible.windows.setup
```

win_ping verifies Ansible Windows management, not ICMP. setup returns facts; restrict facts and output according to sensitivity. For task that requires mutation, document intended state, module's check-mode support, backup, diff and rollback. Windows PowerShell module and OS dependencies vary; no unrestricted win_shell command is needed to test connectivity. Use approved vault/secret store for any required service credential, not cleartext file or verbose command line. Protect ticket cache; after finishing, use kdestroy for dedicated lab ticket cache only.

## 6. A standard operator workflow and scheduled snapshot

```mermaid
flowchart TD
    P["Plan: target, role, command and timeout"] --> A["Authenticate approved identity"]
    A --> V["Verify target and read state"]
    V --> D{"Change required and approved?"}
    D -->|No| R["Record read-only result"]
    D -->|Yes| C["Capture baseline, make bounded intended change"]
    C --> T["Test result and negative access"]
    T --> R
    R --> L["Protected structured logs and retention"]
```

Use [Get-RemoteManagementSnapshot.ps1](../scripts/Get-RemoteManagementSnapshot.ps1) on the local role host; does not connect to other hosts or alter settings. It inspects service metadata, candidate listener/management firewall rules, relevant channel state and bounded event headers with explicit error states.

```powershell
# From the repo root; local role host, appropriate read permission
.\02-windows\remote-management\scripts\Get-RemoteManagementSnapshot.ps1 -Minutes 30 -MaxRows 50
# Additional high-volume WFP records only if needed
.\02-windows\remote-management\scripts\Get-RemoteManagementSnapshot.ps1 -Minutes 15 -MaxRows 50 -IncludeWfp
```

Each section can be NoRows, NoEvents, QueryFailed, ChannelDisabled, NotPresent, OK or PossiblyTruncated. Inspect status; a cap is not a complete inventory. The script has no remote execution, private key or raw message output. Only event headers are exported; protected investigation of actual EventData is separate in 14.08. A disabled or absent source may be expected depending on role. Candidate firewall rules are not a proof of packet decisions. Verify actual allowed and disallowed source.

To automate periodically, follow [06 Task Scheduler](../../scheduled-tasks/docs/scheduled-tasks-complete.md) for a named task, approved low-privilege identity, executable path (Windows PowerShell or pwsh), script file permission, bounded output directory and retention. Use -NoProfile -NonInteractive -File with reviewed script. Do not schedule unrestricted administrator execution or use ExecutionPolicy Bypass as default. Separate read-only snapshot gathering from actual configuration changes.

## 7. Security, inventory and response responsibilities

| Control | How to check |
|---|---|
| Which interfaces are exposed? | service, listener, effective firewall plus external test |
| Which identities may connect? | group membership, endpoint/namespace ACL, logon rights |
| Which command is permitted? | JEA actual capability and negative test |
| Who did what? | WinRM, Security, JEA transcripts, protected PS and specific resource events |
| What software changed? | role/module hash and ACL baseline, OS changes, reviewed deployment |
| How to recover? | documented backup/restore, separate console, safe rollback |

Use configuration management and change approvals; do not grant a new management channel for each script unnecessarily. Logs can contain serialized arguments, command lines and secrets. A read-only snapshot is deliberately limited and not a SIEM agent. For proof of delivery use 14.08 and 17/18.

## References

- [JEA design](https://learn.microsoft.com/en-us/powershell/scripting/security/remoting/jea/overview)
- [Register JEA configuration](https://learn.microsoft.com/en-us/powershell/scripting/security/remoting/jea/register-jea)
- [Audit and report JEA](https://learn.microsoft.com/en-us/powershell/scripting/security/remoting/jea/audit-and-report)
- [Ansible Windows Kerberos](https://docs.ansible.com/projects/ansible/latest/os_guide/windows_winrm_kerberos.html)
- [Ansible WinRM connection options](https://docs.ansible.com/ansible/latest/collections/ansible/builtin/winrm_connection.html)

[14.08 Remote management auditing →](remote-management-audit.md)
