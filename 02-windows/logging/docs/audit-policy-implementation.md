# Effective audit policy: auditpol, Group Policy, per-user rules and rollback

**Chapter 17 · Further study 17.05 — Windows logging and auditing**

[Main book](logging.md) · [Course map](../../overview/docs/overview-complete.md#reading-order) · [← Previous](event-query-tools.md) · [Next →](object-access-auditing.md)

> Draft · isolated Windows 11 or Server member/DC labs. [17.02](audit-policy-reference.md) is the complete 60-subcategory event map. Do not enable everything or alter production audit policy for practice.

## 1. How an effective setting reaches the security subsystem

```mermaid
flowchart TD
    G["Domain and local GPO: desired advanced audit policy"] --> C["Group Policy client-side extension"]
    C --> L["System audit policy in security subsystem"]
    A["auditpol /set: direct local change"] --> L
    U["Per-user inclusion/exclusion where applicable"] --> D["Effective decision for actor"]
    L --> D
    O["Operation outcome, object SACL / provider conditions"] --> D
    D -->|qualifies| E["Security event"]
    D -->|not qualifying| N["No event from this rule"]
```

Basic audit categories are broad; advanced subcategories independently control outcomes. Configure Advanced Audit Policy via computer policy, and enable security option **Audit: Force audit policy subcategory settings (Windows Vista or later) to override audit policy category settings** to avoid basic-category conflicts. Local Security Policy UI represents authored local policy, not necessarily active policy. GPO extension applies policy at refresh; auditpol /get displays currently effective system setting. A GPO linked to users instead of computers doesn't apply computer settings just because user logs on.

Audit Success/Failure: independent bits. No Auditing means both off; Success means success on failure off; Failure vice versa; Success and Failure both. Success describes provider's audit classification, not necessarily a desirable outcome. A successful audit of a group membership change can be unwanted. A logon failure may have Info level. Some forced events (4719, 4616) and provider-specific events can occur outside the chosen subcategory. See reference conditions.

## 2. Command options and exact inspection

```powershell
auditpol.exe /?
auditpol.exe /list /category /v
auditpol.exe /list /subcategory:* /v
auditpol.exe /get /category:*
auditpol.exe /get /subcategory:"Process Creation"
auditpol.exe /get /subcategory:"Registry"
auditpol.exe /get /category:* /r
auditpol.exe /get /option:*
auditpol.exe /list /user /v
auditpol.exe /get /sd
```

| Command | Meaning |
|---|---|
| /list /category or /subcategory:* /v | installed names and GUIDs; not enablement |
| /get /category:* | current system policy |
| /get /subcategory:"Name" | one setting |
| /get /category:* /r | comma-delimited report; inspect localized headers |
| /get /user:ACCOUNT /subcategory:* | per-user settings, if configured |
| /set /subcategory:NAME /success:enable /failure:disable | change one local policy; explicit flags; omit flag to preserve it |
| /backup /file:PATH | save system/per-user policy and audit options in supported CSV |
| /restore /file:PATH | restore policy from trusted prior backup; broad replacement |
| /get /option:* | audit options, not subcategories |
| /get /sd | policy object's security descriptor; not file/registry SACL |
| /resourceSACL | global auditing; build-dependent help and policy, see next lesson |
| /clear /remove | broad destructive policy reset/removal; not a diagnostic command |

Use actual local display names or subcategory GUID from /list /v; quote names with spaces, don't translate GUIDs. Capture output and $LASTEXITCODE; failure may leave partial changes if executing several commands. /set can operate with success only or both; do not inadvertently disable existing failure. Audit options like CrashOnAuditFail can affect availability if auditing fails, and other options can change volume/privilege behavior; inspect, don't change as a lab. SeSecurityPrivilege (Manage auditing and security log) is sensitive and broader than policy read permission. Do not grant merely to collect normal logs.

## 3. GPO configuration and verification

1. In Group Policy Management on authorized domain lab, create a uniquely named GPO and link to test computer OU (not domain root or whole DC OU); check Security Filtering / delegation, WMI filter and scope. DC audit GPO should apply only to approved DC lab OU/hosts; default system policies may override or be required.
2. Edit Computer Configuration → Policies → Windows Settings → Security Settings → Advanced Audit Policy Configuration → Audit Policies → Detailed Tracking → Audit Process Creation. Check Configure following audit events and Success (Failure support depends on event). For command line payload separately configure Administrative Templates → System → Audit Process Creation → Include command line in process creation events. It can expose secrets; only approved, never enter secrets in command args.
3. Set force-subcategory security option in appropriate baseline. Do not also use legacy category settings. Preserve GPO backup and previous applied policy. On target gpupdate /target:computer in lab, gpresult /scope computer /r or /h report, auditpol /get. Policy files such as local %SystemRoot%\System32\GroupPolicy\Machine\Microsoft\Windows NT\Audit\Audit.csv hold authored settings; do not edit them manually.
4. Test actual process event and XML; rerun gpresult and auditpol after normal refresh. A GPO setting shown in editor does not prove effective configuration if filtering, precedence, refresh or policy conflict occurs.

```powershell
gpresult.exe /scope computer /r
auditpol.exe /get /subcategory:"Process Creation"
Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System\Audit' -ErrorAction SilentlyContinue |
    Select ProcessCreationIncludeCmdLine_Enabled
```

Local GPO uses secpol.msc for audit policies, gpedit.msc for Administrative Templates where available. Server Core use GPMC remote administrative host or controlled configuration. Never edit registry to defeat GPO. See [10 advanced GPO](../../active-directory/docs/group-policy-advanced.md).

## 4. Controlled local write and restore

Use standalone disposable VM where policy owner authorizes temporary change. Save exact S/F first; restricted existing folder. Read auditpol result and backup (not CSV event map). Do not perform broad restore when other changes occurred. Prefer restoring only selected flags to exact previous values. Full restore is for exclusive disposable VM from same host and time; verify no unrelated edits. GPO-managed host uses GPO rollback with owner, not arbitrary local restore.

```powershell
$dir = 'C:\LabAudit' # existing private directory
$backup = Join-Path $dir ('audit-'+[guid]::NewGuid().ToString('N')+'.csv')
auditpol.exe /get /subcategory:"Process Creation"
auditpol.exe /backup "/file:$backup"
if ($LASTEXITCODE -ne 0 -or !(Test-Path -LiteralPath $backup -PathType Leaf)) { throw 'Backup failed' }
# Record exact original S/F before applying:
auditpol.exe /set /subcategory:"Process Creation" /success:enable
if ($LASTEXITCODE -ne 0) { throw 'Change failed' }
auditpol.exe /get /subcategory:"Process Creation"
$start = Get-Date
$p = Start-Process "$env:SystemRoot\System32\cmd.exe" -ArgumentList '/c','exit 0' -PassThru -Wait
Get-WinEvent -FilterHashtable @{LogName='Security';Id=4688;StartTime=$start} -MaxEvents 30 |
    Select TimeCreated,RecordId,ProviderName,Id
```

Match NewProcessId from XML to hex child PID (and actual new process path/time); don't rely on newest event alone. Restore exact prior setting: e.g. if Success was OFF, Failure stayed unchanged, approved lab only auditpol /set /subcategory:"Process Creation" /success:disable. Verify original policy and check 4719 where emitted. If policy drifted, investigate before restore. Use existing [Set-LabAuditPolicy.ps1](../scripts/Set-LabAuditPolicy.ps1) -Plan, -Apply -BackupDirectory and -WhatIf; plan does not guarantee complete event generation.

## 5. Per-user and global audit policy

Per-user inclusion can add auditing for a selected account; exclusion can suppress system-policy events for that account subject to documented limits (administrator exclusion is ineffective for members of local Administrators). System policy still applies to unspecified users. Per-user policy is not a DACL; do not use exclusion to bypass monitoring. Query only authorized test identity by SID to avoid name ambiguity:
```powershell
auditpol.exe /list /user /v
# Substitute existing approved lab identity:
# auditpol.exe /get /user:LAB\priya /subcategory:*
```

Global Object Access Auditing policy defines computer-wide file or registry SACL and combines with object's SACL, so a match against either can produce qualifying audit when corresponding File System or Registry subcategory enabled. Volume can explode. Inspect Global Object Access Auditing in Advanced Audit Policy (not confusable with Object Access settings), and read local auditpol /resourceSACL /? if supported. Avoid global wildcard SACLs. See [17.06 targeted SACL](object-access-auditing.md).

References: [auditpol](https://learn.microsoft.com/en-us/windows-server/administration/windows-commands/auditpol) · [auditpol set](https://learn.microsoft.com/en-us/windows-server/administration/windows-commands/auditpol-set) · [AuditPol and Local Security Policy may differ](https://learn.microsoft.com/en-us/troubleshoot/windows-server/active-directory/auditpol-local-security-policy-results-differ) · [Plan advanced auditing](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/planning-and-deploying-advanced-security-audit-policies).
