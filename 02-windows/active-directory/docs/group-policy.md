# Group Policy — architecture, configuration, processing and troubleshooting

**Chapter 10 · Further study 10.05 — Active Directory and Group Policy**

[← 10.04 Directory evidence](directory-audit-operations.md) · [Main lesson](active-directory-complete.md) · [Course map](../../overview/docs/overview-complete.md#reading-order) · [Next further study →](group-policy-advanced.md)

> Draft; Windows Server 2022/2025 domain, Windows 11 Pro/Enterprise member CL01, lab.example. Live test pending. Start with [AD DS book](active-directory-complete.md).

## 1. Why Group Policy is not merely a Registry file

Local Group Policy controls one computer; domain GPOs centralize settings and target users/computers through site, domain and OU links. Settings are stored across two components: Group Policy Container (GPC) in AD DS contains metadata, version and security; Group Policy Template (GPT) under SYSVOL\lab.example\Policies\{GUID} contains file-based settings (for example Registry.pol, scripts and Preferences XML). AD replication and DFSR/SYSVOL replication are independent; mismatched versions or inaccessible SYSVOL can prevent processing. Client Group Policy service (gpsvc) and client-side extensions (CSEs) interpret applicable policy and preferences. AD does not push a registry file directly to every computer.

**GPO data, discovery and application.**

```mermaid
flowchart TD
    A["GPMC or GroupPolicy cmdlets"] --> B["Group Policy Container in AD"]
    A --> C["Group Policy Template in SYSVOL"]
    B --> D["AD replication"]
    C --> E["SYSVOL replication"]
    D --> F["Client locates DC by DNS"]
    E --> F
    F --> G["Read metadata and policy files"]
    G --> H["Evaluate scope, filters and precedence"]
    H --> I["Client-side extensions apply settings"]
    I --> J["Resource configuration and actual outcome"]
    I --> K["GroupPolicy Operational evidence"]
```

Domain GPOs can affect Windows settings, software deployment, scripts, security, firewall, audit policies and application templates. Administrative Templates use ADMX language-neutral definitions and ADML language resources. Central Store in SYSVOL optionally supplies templates to management editors; installing a template does not enable its policies. Match versions and language before changing central store; backup and pilot.

## 2. Scope, processing and precedence

**Ordinary local, site, domain and OU processing.**

```mermaid
flowchart LR
    L["Local GPO"] --> S["Site-linked GPOs"]
    S --> D["Domain-linked GPOs"]
    D --> P["Parent OU GPOs"]
    P --> C["Child OU GPOs"]
    C --> R["Resultant settings"]
    X["Enforced links, blocked inheritance, security and WMI filters"] -.-> R
```

| Layer | Function |
|---|---|
| Local policy | first layer, separate local user policy options |
| Site | based on AD site, not OU |
| Domain | linked across domain scope |
| Parent OU to child OU | closer OU settings generally win conflicts |
| Link order | link order 1 highest precedence at same container |
| Block Inheritance | blocks inherited non-enforced links |
| Enforced link | cannot be overridden by lower links and not blocked by block inheritance |
| Security filtering | read and Apply Group Policy (target token); also ensure required computer read permissions for user policy |
| WMI filtering | supported WMI query evaluated on target machine |
| GPO status | disable user/computer section independently |
| Loopback | computer-associated user settings; Merge adds/overrides normal user list, Replace uses computer-associated user list |

LSDOU (Local, Site, Domain, OU) describes normal order, not a complete guarantee for every CSE/policy. Not Configured, Enabled and Disabled differ. Effective policies may combine rather than overwrite depending on extension. Security filtering does not move users into OUs; WMI filters can be slow or fail. Loopback is for shared machines/kiosks/RDS designs, not all clients by default. Targeting and delegation are distinct: a principal who edits a GPO need not be allowed to link one to an OU; broad edit rights can affect many computers.

Computer processing uses machine identity at startup/background; user processing uses user context at sign-in/background. Typical domain refresh interval is 90 minutes plus random offset on members, DCs have different interval; configurable. Some CSEs need foreground synchronous processing, logoff or reboot. gpupdate /force requests reapplication but does not make an unavailable DC reachable. Preferences can persist ("tattoo") unless removal behavior is explicitly configured; policy settings and preference actions Create/Update/Replace/Delete differ.

## 3. Read existing configuration and client result

On authorized management host with GroupPolicy and ActiveDirectory modules:

```powershell
Get-GPO -All | Select DisplayName,Id,GpoStatus,ModificationTime
Get-GPInheritance -Target 'OU=Workstations,OU=Lab,DC=lab,DC=example'
Get-GPOReport -Name 'Default Domain Policy' -ReportType Xml # review privately, don't edit
Get-ADOrganizationalUnit -SearchBase 'OU=Lab,DC=lab,DC=example' -Filter * | Select Name,DistinguishedName
Get-ChildItem '\\DC01.lab.example\SYSVOL\lab.example\Policies' -Directory
```

On CL01: gpresult.exe /r (user plus computer where authorized), gpresult.exe /scope computer /v in elevated shell, rsop.msc for supported resultant settings, gpresult /h to new private file, and GroupPolicy/Operational log. GPMC Group Policy Results obtains actual RSoP; Modeling predicts policy with assumptions; not equivalent to actual endpoint. Inspect GroupPolicy event ActivityID/time/error; check name/UPN and target OU. On Server Core use commands or remote result tooling.

## 4. Lab: one harmless computer setting on a disposable CL01

Use existing Workstations OU and CL01; check whether other machines are there and whether existing policy already controls setting. If other systems would be affected, create separate dedicated test child OU and move only the disposable CL01 after reviewing policy impact. Prefer one learner-specific GPO and scoped target. This isolated example uses a harmless policy-style registry test marker written by GroupPolicy cmdlets; not a built-in administrative template or production policy.

### GUI equivalent for an actual template

GPMC → Forest → Domains → lab.example → Group Policy Objects → New unique GPO → Edit → Computer Configuration → Policies → Administrative Templates → choose one approved harmless test setting applicable to CL01; read Explain and Supported on; do not alter Default Domain Policy. Link to exact test OU. Set security filtering and rights appropriately, verify link enabled and computer settings enabled. On CL01 run gpupdate /target:computer and gpresult /scope computer /r. Inspect expected setting and logs. Undo link/GPO and verify resultant policy and setting; some settings persist and require planned restoration.

### PowerShell lab marker alternative (not both)

On authorized management host, with empty dedicated test OU or verified only CL01 in Workstations; preserve existing policy. Use a unique new GPO, unique Registry key and exact OU. Do not edit any shared GPO.

```powershell
$ou = 'OU=Workstations,OU=Lab,DC=lab,DC=example' # replace with dedicated child OU if needed
Get-ADComputer -SearchBase $ou -Filter * | Select Name,DistinguishedName
$name = 'Handbook-Policy-' + [guid]::NewGuid().ToString('N')
$key = 'HKLM\Software\Policies\Handbook\' + $name
$gpo = New-GPO -Name $name -Comment 'Disposable handbook lab marker'
Set-GPRegistryValue -Guid $gpo.Id -Key $key -ValueName LabMarker -Type String -Value 'Configured'
New-GPLink -Guid $gpo.Id -Target $ou -LinkEnabled Yes
Get-GPRegistryValue -Guid $gpo.Id -Key $key -ValueName LabMarker
Get-GPInheritance -Target $ou
```

Record ID, exact key and OU. On CL01 elevated gpupdate.exe /target:computer; then gpresult.exe /scope computer /r and Get-ItemProperty on the corresponding Registry provider path HKLM:\Software\Policies\Handbook\... exact saved key. Inspect GroupPolicy/Operational and validate client marker. Do not write registry manually to create a false positive; use a different unlinked machine as negative control if available.

If missing: check client OU, DC locator, time, applied vs denied GPO list, security and WMI filter, GPO user/computer status, link order, SYSVOL access and AD/DFSR replication. Do not force replication or clear policies. Restore by removing only exact lab link with Remove-GPLink -Guid $gpo.Id -Target $ou, verify resulting policy refresh and marker cleanup, then remove only the GUID-named GPO with Remove-GPO -Guid $gpo.Id when confirmed no other links/dependencies. If marker remains, remove only unique created value after checking current policy and owner; never delete parent Policies keys. If CL01 was moved, restore original OU and verify application state.

## 5. Preferences, scripts and security settings

Group Policy Preferences can create/update/replace/delete supported items (drive maps, Registry settings, scheduled tasks, services, shortcuts, files, local groups) subject to client-side extension and item-level targeting. Replace can delete/recreate an object; do not use it to manage existing services or tasks without planning identity and side effects. Preference "Remove this item when it is no longer applied" behavior varies by item/configuration; inspect exact configuration. Never distribute passwords via legacy GPP cpassword; use supported managed identity and Windows LAPS. Scripts run under configured machine/user context; absolute paths, network availability, signature policy and output directory rights matter. Assign one owner for scheduled tasks and service config, not competing script and GPO.

Security policy includes account policies, user rights and advanced audit. Domain account policy normally configured at domain scope (fine-grained policies for selected users/groups); OU-linked password policy usually affects local member accounts, not arbitrary domain users. Advanced audit subcategories and legacy category policies interact; confirm effective auditpol. Firewall policy, application control, LAPS and Defender have role/version requirements. Preview, pilot and retain console access for restrictive policy.

## 6. GPO backup, report, drift and change review

Use GPMC Back Up All only if authorized; store backups protected, separately from SYSVOL. A GPO backup includes policy settings; links and environment-specific references/filters require separate design review. Import-GPO imports settings into a target; Restore-GPO restores backed-up version within applicable domain; Copy-GPO can copy to another domain with migration table as appropriate. Never restore blindly over production. GPO changes may generate DC audit events if configured; correlate operation, GPO GUID, SYSVOL and client policy processing.

```powershell
# Read-only report:
Get-GPO -All | Select DisplayName,Id,GpoStatus,CreationTime,ModificationTime
Get-GPPermission -Name 'Default Domain Policy' -All
# For your lab GPO only, approved existing private backup dir:
# Backup-GPO -Guid $gpo.Id -Path 'D:\LabGpoBackups'
```

Compare current GPO data and links against baseline, target machine/resultant policy and actual app configuration. A newer timestamp doesn't mean a particular value changed. Automated report under least privilege can inventory all GPO metadata, links and key settings, alert on drift and stale clients; it must not automatically "repair" policies without human review.

## 7. GPO directory and file structures in depth

A GPO is uniquely identified by its GUID, not DisplayName. It has a directory object (GPC), a filesystem template (GPT) and links stored on separate directory objects (OU, site or domain).

| Store/field | Meaning |
|---|---|
| CN={GUID},CN=Policies,CN=System,DC=lab,DC=example | groupPolicyContainer object |
| displayName | Friendly GPO name; not its unique identity |
| gPCFileSysPath | UNC path to GPT under SYSVOL |
| versionNumber | AD version counter including user and computer components |
| flags | 0 enabled; 1 user disabled; 2 computer disabled; 3 both disabled |
| gPCMachineExtensionNames / gPCUserExtensionNames | GUID lists of needed client-side extensions |
| gPCWQLFilter | WMI filter reference, if configured |
| gPLink / gPOptions | Link/order/options and inheritance on a site/domain/OU |
| GPT.ini | GPT version, not a settings database |
| Machine / User | Separate settings by target scope |
| Machine\Registry.pol / User\Registry.pol | Binary registry policy instructions |
| Machine\Microsoft\Windows NT\SecEdit\GptTmpl.inf | Security template where configured |
| Machine or User\Preferences | XML files used by specific preference extensions |
| Scripts directories | Startup/shutdown/logon/logoff resources where configured |

The 32-bit combined version has user version in the high 16 bits, computer version in the low 16 bits. Versions are counters, not universal timestamps. An admin edit can travel through AD and DFSR at different speeds. Never repair by copying random Registry.pol files or editing version numbers. Use supported GPMC/GroupPolicy operations.

### 7.1 Read both versions on specific DCs

Use an exact existing lab GPO (created in section 4), not a default GPO when making changes. This read-only test assumes two healthy DCs and permission to read both copies.

```powershell
$g = Get-GPO -Name (Read-Host 'Exact lab GPO name')
$domain = Get-ADDomain
$id = '{' + $g.Id.ToString() + '}'
$dn = "CN=$id,CN=Policies,CN=System,$($domain.DistinguishedName)"
foreach ($dc in 'DC01.lab.example','DC02.lab.example') {
    $obj = Get-ADObject -Identity $dn -Server $dc -Properties versionNumber,gPCFileSysPath,flags,gPCMachineExtensionNames,gPCUserExtensionNames
    $gpt = "\\$dc\SYSVOL\$($domain.DNSRoot)\Policies\$id\GPT.ini"
    $line = Get-Content -LiteralPath $gpt | Where-Object { $_ -match '^Version=' } | Select-Object -First 1
    if ($line -notmatch '^Version=(\d+)$') { Write-Warning "Version unavailable on $dc"; continue }
    $adVersion = [int64]$obj.versionNumber -band 4294967295L
    $fileVersion = [int64]$Matches[1] -band 4294967295L
    [pscustomobject]@{
        DC = $dc
        ADUser = $adVersion -shr 16
        ADComputer = $adVersion -band 65535
        GPTUser = $fileVersion -shr 16
        GPTComputer = $fileVersion -band 65535
        Match = ($adVersion -eq $fileVersion)
    }
}
```

If reading a replica fails, it is not a version mismatch proven by numbers. If versions match, that does not establish the client used this DC nor that CSE applied the intended setting. Compare supported reports, GPC metadata, DFSR health and client ActivityID. Use [10.03](replication-topology.md) for partner diagnostics.

## 8. Client policy engine and local versus domain stores

```mermaid
sequenceDiagram
    participant C as Client gpsvc
    participant D as Chosen DC LDAP
    participant S as SYSVOL SMB
    participant X as Client-side extension
    C->>D: Discover links, GPO metadata and permissions
    D-->>C: Applicable policy candidates and versions
    C->>C: Evaluate filters and precedence
    C->>S: Read GPT.ini and extension files
    S-->>C: Configuration payloads
    C->>X: Process applicable user/computer settings
    X-->>C: Result and status
    C->>C: Record processing evidence / RSoP
```

Group Policy service `gpsvc` coordinates processing; client-side extensions (CSEs) implement setting families. Registry CSE handles registry policy instructions, security extension handles security templates, other CSEs handle scripts, folder redirection, software deployment and preferences. Foreground processing occurs at boot/sign-in; background refresh is periodic, but extensions can require foreground processing, network availability, synchronous execution or a new session. Service startup and network location detection can race; not every CSE reapplies unchanged policy. Some security settings and preferences persist after unlink.

| Local state | Purpose |
|---|---|
| `%SystemRoot%\System32\GroupPolicy` | Local GPO file location |
| `%SystemRoot%\System32\GroupPolicyUsers` | Multiple local GPO data where present |
| `HKLM\Software\Microsoft\Windows\CurrentVersion\Group Policy\History` | Client history (implementation dependent) |
| `HKLM\Software\Policies` / `HKCU\Software\Policies` | Typical policy-controlled Registry settings, not all policies |
| `HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Winlogon\GPExtensions` | Registered CSE information |

Inspect local state without changing files. Domain and local GPO are separate; an effective registry value doesn't prove which GPO supplied it.

```powershell
Get-Service gpsvc
Get-ChildItem -LiteralPath "$env:SystemRoot\System32\GroupPolicy" -Force -ErrorAction SilentlyContinue
Get-ChildItem 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Winlogon\GPExtensions' |
    Select PSChildName
```

## 9. Command-line reference and evidence

| Tool/option | Purpose |
|---|---|
| `gpupdate /target:computer` | Refresh computer policy |
| `gpupdate /target:user` | Refresh actual user's policy |
| `gpupdate /force` | Reapply all applicable settings; not default first troubleshooting step |
| `gpupdate /wait:60` | Wait up to 60 seconds; return doesn't prove all effects |
| `gpupdate /logoff` / `/boot` | Allow logoff/restart for requesting extensions; disruptive |
| `gpupdate /sync` | Next foreground processing synchronous |
| `gpresult /r` | Summary of result |
| `gpresult /scope computer /v` | Detailed computer-scope result, elevated as needed |
| `gpresult /scope user /r` | Actual current user scope |
| `gpresult /h path` / `/x path` | HTML/XML result (avoid overwriting an existing report) |
| `rsop.msc` | Supported resultant policy view; not every setting |
| `Get-GPO -All` | Directory-side GPO metadata |
| `Get-GPOReport -Guid ... -ReportType Xml` | Configured settings/report, not applied result |
| `Get-GPResultantSetOfPolicy` | Request actual RSoP report with approved access |
| `Invoke-GPUpdate` | Remote refresh through supported scheduled tasks; explicit target and permissions |

Collect one refresh in the correct target context rather than flooding a shared machine. On CL01:

```powershell
$start = Get-Date
gpupdate.exe /target:computer
gpresult.exe /scope computer /r
$events = @(Get-WinEvent -FilterHashtable @{
    LogName='Microsoft-Windows-GroupPolicy/Operational'
    StartTime=$start
} -MaxEvents 200)
$events | Select TimeCreated,Id,ActivityId,LevelDisplayName
$activity = $events | Where-Object ActivityId | Select-Object -First 1 -ExpandProperty ActivityId
if ($activity) {
    $events | Where-Object ActivityId -eq $activity |
        Sort-Object TimeCreated | Format-Table TimeCreated,Id,Message -Wrap
}
```

ActivityID groups related processing stages; if other refreshes overlap, verify computer/user scope and time before choosing the activity. System event 1129 can indicate failure due to network connectivity; 1058 can indicate inability to read a policy file. Operational events can show applicable/denied GPOs and extension results, but exact events vary with version and processing type. Review original XML/error codes. A GPO on an applied list is not proof its scheduled task, registry value or application setting successfully changed.

**References for deeper mechanics:** [Group Policy protocol configuration](https://learn.microsoft.com/en-us/openspecs/windows_protocols/ms-gpod/d360d288-d7d5-49a9-83be-603805da1379) · [Troubleshooting application of Group Policy](https://learn.microsoft.com/en-us/troubleshoot/windows-server/group-policy/applying-group-policy-troubleshooting-guidance).


References: [Group Policy processing](https://learn.microsoft.com/windows-server/identity/ad-ds/manage/group-policy/group-policy-processing), [GroupPolicy module](https://learn.microsoft.com/powershell/module/grouppolicy/), [Group Policy overview](https://learn.microsoft.com/windows-server/identity/ad-ds/manage/group-policy/group-policy-overview), [gpresult](https://learn.microsoft.com/windows-server/administration/windows-commands/gpresult).

## Advanced configuration projects

Continue with [advanced Group Policy](group-policy-advanced.md) for security and WMI filtering, loopback, Preferences targeting, ADMX and proof of client application. Separate application identity projects: [AD LDS](ad-lds.md) and [AD RMS](ad-rms.md).
