# WSUS: update metadata, approvals, content, clients and servicing evidence

**Chapter 15 · Further study 15.08 — Windows Server roles**

[Main lesson](server-roles-complete.md) · [Course map](../../overview/docs/overview-complete.md#reading-order) · [← Previous](print-services.md) · [Next →](wds-pxe-deployment.md)

> Draft · WSUS01 Windows Server 2022/2025, separate data disk, pilot Windows client. WSUS is deprecated (no new feature development), but supported on these releases for their applicable lifecycle. Evaluate supported replacement before new long-term deployments.

## 1. Update pipeline and state

```mermaid
flowchart LR
    M["Microsoft Update / approved upstream WSUS"] -->|"Metadata and content"| W["WSUS IIS web services"]
    W --> D["SUSDB (WID or SQL)"]
    W --> F["Content store"]
    A["Administrator approval"] --> D
    C["Pilot client Windows Update agent"] -->|"Scan and report"| W
    F -->|"Update download"| C
    C --> S["Servicing stack / CBS"]
    S --> L["Client update logs"]
```

Metadata describes classification, product, applicability, supersedence [newer update replacing an older update] and package identity. WSUS maintains metadata/approvals/client reporting in SUSDB; content may be stored locally or downloaded from the configured source, depending on policy. WID (Windows Internal Database) or supported SQL hosts the database. The Windows Update agent scans, determines applicability, downloads, verifies and installs via the servicing stack; some updates need reboot. Synchronization success, approval, client scan, download, installation and reporting are distinct states. WSUS does not replace backups or automatically approve all patches.

## 2. Install and initialize

```powershell
Get-WindowsFeature UpdateServices*
Install-WindowsFeature UpdateServices -IncludeManagementTools -WhatIf
# Approved new WSUS member; default role services use WID.
Install-WindowsFeature UpdateServices -IncludeManagementTools
Get-WindowsFeature UpdateServices*
Get-Volume
```

Use an approved NTFS data disk with capacity (example D:\WSUS), not the system partition if avoidable. Server Manager → WSUS → post-installation tasks; for a fresh WID deployment equivalent:

```powershell
New-Item -ItemType Directory -Path D:\WSUS -Force
& "$env:ProgramFiles\Update Services\Tools\wsusutil.exe" postinstall CONTENT_DIR=D:\WSUS
Get-Service WsusService,W3SVC
```

Check result and post-install log location shown by the tool. Do not re-run postinstall over an established database casually. In Update Services console → Options → WSUS Server Configuration Wizard:
1. Select Microsoft Update or explicitly authorized upstream (an internal downstream replica inherits approvals; autonomous server manages its own approvals).
2. Configure approved proxy/egress; choose required languages, products and classifications. Do not select every product: metadata and content can overwhelm disk/database.
3. Set synchronization schedule, start initial synchronization and inspect last result. Synchronization fetches updates; does not install clients.
4. Set up computer groups HB-Pilot and later production group. Use server-side assignment or client-side targeting with matching GPO; do not mix assumptions. Approve only a reviewed applicable update for HB-Pilot.
5. Configure HTTPS with a CA-trusted certificate matching WSUS01 DNS name. Bind HTTPS 8531 on the WSUS Administration IIS site. Follow the Microsoft TLS procedure: require SSL only for SimpleAuthWebService, DSSAuthWebService, ServerSyncWebService, ApiRemoting30 and ClientWebService, not the entire website. Content uses HTTP 8530 in the documented default TLS deployment, with signed update verification. Verify both required ports scoped to clients/upstream needs; no unauthenticated public exposure.

```powershell
& "$env:ProgramFiles\Update Services\Tools\wsusutil.exe" configuressl WSUS01.lab.example
Import-Module UpdateServices
$wsus = Get-WsusServer -Name WSUS01.lab.example -PortNumber 8531 -UseSsl
$wsus | Select-Object Name,Version
Get-WsusClassification -UpdateServer $wsus | Select-Object Classification
Get-WsusProduct -UpdateServer $wsus | Select-Object Product
Get-WsusComputer -UpdateServer $wsus | Select-Object -First 20
Get-Help Get-WsusUpdate -Full
Get-Help Invoke-WsusServerCleanup -Full
```

Run configuressl only once IIS and trusted cert are configured. It does not create or bind a certificate for you. Restrict WSUS administration. A local or upstream package signature must never be bypassed to get a scan working.

## 3. Client configuration and pilot test

In a GPO linked ONLY to pilot OU use Computer Configuration → Administrative Templates → Windows Components → Windows Update → Manage updates offered from Windows Server Update Service (location can differ by ADMX version). Set Specify intranet Microsoft update service location, intranet detection and statistics server URLs to https://WSUS01.lab.example:8531. Configure Automatic Updates to appropriate maintenance window; use client-side targeting only if selected in WSUS. With modern Windows select the intended scan source per update class (feature, quality, driver, other) to avoid accidental mixed Internet/WSUS scans. Confirm domain policy and supported versions; no blanket disabling servicing or certificate checks.

```powershell
gpupdate.exe /target:computer
gpresult.exe /scope computer /r
Get-ItemProperty 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate' -ErrorAction SilentlyContinue
Get-ItemProperty 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate\AU' -ErrorAction SilentlyContinue
Resolve-DnsName WSUS01.lab.example
Test-NetConnection WSUS01.lab.example -Port 8531
Test-NetConnection WSUS01.lab.example -Port 8530
Get-Service wuauserv,bits
```

Use Settings → Windows Update → Check for updates on the authorized pilot (not a separate Internet check); observe WSUS computer report and individual update status. Legacy wuauclt detection flags are not dependable on modern Windows; avoid undocumented UsoClient commands as a test oracle. Reboot only in approved window if required. Record before/after build with Get-ComputerInfo and verify actual installed update status in Settings or applicable servicing inventory; Get-HotFix is not complete for every package.

```powershell
Get-WinEvent -FilterHashtable @{LogName='Microsoft-Windows-WindowsUpdateClient/Operational';Id=19,20;StartTime=(Get-Date).AddDays(-1)} -MaxEvents 40 |
  Select-Object TimeCreated,Id,Message
Get-WindowsUpdateLog -LogPath C:\WindowsUpdate-Lab.log
Get-Content "$env:windir\Logs\CBS\CBS.log" -Tail 50
```

19 commonly records successful installation, 20 installation failure; check provider, update identifiers/title and result. Get-WindowsUpdateLog converts Windows Update ETL traces to a readable file; regenerate for current data. CBS.log covers component servicing, not all scan steps. Inspect WSUS IIS logs and %ProgramFiles%\Update Services\LogFiles\SoftwareDistribution.log, database/volume health and synchronization result. Restrict report contents.

## 4. Maintenance and recovery

Review synchronization, stale client reports, superseded update policy and storage. Use WSUS Server Cleanup Wizard or the supported cleanup cmdlet only after backup, carefully selected options and maintenance window; cleanup removes data and can run for a long time. Back up SUSDB, content, IIS setup, certificates and configuration; test restore. For disconnected networks, Microsoft documents wsusutil export/import metadata and separate content copy, not downloading arbitrary unsigned updates. Keep import media and logs controlled.

| Symptom | Check |
|---|---|
| WSUS sync successful, client absent | GPO, certificate, DNS, HTTPS reachability |
| Client reports no needed updates | product/classification, applicability, approvals, scan source |
| Download stuck | 8530/content, BITS, proxy, disk |
| Install fails | Windows Update event, HRESULT, CBS and restart status |
| WSUS status outdated | client report time, policy and reporting endpoint |

Acceptance: one pilot reports, receives a specific approved applicable update, proves install or recorded failure, completes restart if necessary; rollback pilot GPO and test group/approval with review (declining an update does not uninstall it). References: [Configure WSUS](https://learn.microsoft.com/en-us/windows-server/administration/windows-server-update-services/deploy/2-configure-wsus) · [Manage updates with WSUS](https://learn.microsoft.com/en-us/windows/deployment/update/waas-manage-updates-wsus) · [UpdateServices module](https://learn.microsoft.com/en-us/powershell/module/updateservices/).
