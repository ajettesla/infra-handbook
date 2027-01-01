# Microsoft Defender Antivirus: architecture, scans, security intelligence and logs

**Chapter 19 · Further study 19.02**

[Main book](security-complete.md) · [← Architecture](protection-architecture.md) · [Next → ASR and exploit protection](attack-surface-protection.md)

> Windows 11 / Server 2022/2025, installed Defender features, lab with no centrally managed protection changes. Live test pending. Microsoft Defender Antivirus is local malware protection; Microsoft Defender for Endpoint (EDR) is separate licensed management/sensor capability.

## 1. How a file and behavior are evaluated

```mermaid
flowchart TD
    A["File open / execute / script / process activity"] --> F["File-system minifilter and runtime sensors"]
    S["Script host calls AMSI"] --> M["AMSI provider"]
    F --> E["Defender service and antimalware engine"]
    M --> E
    I["Security intelligence + platform + engine"] --> E
    E -.->|If configured and connected| C["Cloud-delivered reputation / analysis"]
    E --> D{"Policy and engine verdict"}
    D -->|Clean or allowed| R["Operation proceeds"]
    D -->|Threat / policy decision| Q["Block / quarantine / remediation as applicable"]
    E --> L["Windows Defender Operational"]
    Q --> L
```

WinDefend service hosts protection (MsMpEng is the familiar antimalware service executable). WdFilter and other build-dependent drivers integrate with file and network protection. WdNisSvc/NisSrv is network inspection where applicable. AMSI [Antimalware Scan Interface] allows participating script/application hosts to submit content to an antimalware provider; it does not audit every script or automatically give plaintext of every protocol. Security intelligence contains detection knowledge; engine executes detection logic; platform provides product services and integrations. These versions are separately maintained. Cloud connectivity may improve certain decisions but is not covered as a deployment subject here; offline availability and feature requirements must be assessed.

```powershell
Get-Service WinDefend,WdNisSvc -ErrorAction Continue
Get-CimInstance Win32_SystemDriver | Where-Object Name -match '^Wd' | Select Name,State,StartMode
Get-MpComputerStatus | Select AMRunningMode,AMServiceEnabled,AntivirusEnabled,AntispywareEnabled,
    RealTimeProtectionEnabled,BehaviorMonitorEnabled,IoavProtectionEnabled,NISEnabled,
    AMProductVersion,AMEngineVersion,AntivirusSignatureVersion,AntivirusSignatureLastUpdated,
    IsTamperProtected,QuickScanEndTime,FullScanEndTime
Get-MpPreference | Select ScanScheduleDay,ScanScheduleTime,PUAProtection,DisableRealtimeMonitoring,
    EnableNetworkProtection,EnableControlledFolderAccess
```

AMRunningMode Normal usually means active AV; passive, EDR block mode or other values depend on installed products, licensing and supported OS. Not every passive mode supplies equivalent real-time protection. Defender provider on client can be checked through Windows Security → Virus & threat protection → Manage providers. On servers check role/feature and owner. Do not toggle mode to test; current runtime evidence and installed capability are distinct. Tamper Protection helps prevent unauthorized changes, not a replacement for management access controls. Avoid dumping full Get-MpPreference output; exclusions and policy can reveal private paths.

## 2. Native administration

| Command | Purpose / boundary |
|---|---|
| Get-MpComputerStatus | Runtime health, engine/signature/platform, scan status |
| Get-MpPreference | Current preferences; compare with owning GPO; limit selected fields |
| Start-MpScan -ScanType QuickScan | Scan common locations, suitable approved lab health check |
| Start-MpScan -ScanType CustomScan -ScanPath PATH | Scan authorized specific folder |
| Start-MpScan -ScanType FullScan | Broad scan; schedule under capacity approval |
| Update-MpSignature | Request intelligence update using configured sources |
| Get-MpThreat / Get-MpThreatDetection | Threat history; sensitive paths/user details, keep private |
| Set-MpPreference | Set supported preference; can replace arrays; use owning policy |
| Add-MpPreference | Add supported list entries; verify existing state and merge |
| Remove-MpPreference | Remove exact specified list entries; avoid weakening baseline |
| Start-MpWDOScan | Offline scan and reboot where supported; planned maintenance only |
| MpCmdRun.exe | Native CLI for scans, update, diagnostic support |

Executable is typically under latest installed Defender Platform directory; don't assume it is on PATH. Confirm signer and use correct installed version:

```powershell
$platform = Join-Path $env:ProgramData 'Microsoft\Windows Defender\Platform'
$mp = Get-ChildItem -LiteralPath $platform -Directory -ErrorAction Continue |
    Sort-Object LastWriteTime -Descending |
    ForEach-Object { Join-Path $_.FullName 'MpCmdRun.exe' } |
    Where-Object { Test-Path -LiteralPath $_ } | Select-Object -First 1
if (-not $mp) { $mp = Join-Path $env:ProgramFiles 'Windows Defender\MpCmdRun.exe' }
if (-not (Test-Path -LiteralPath $mp)) { throw 'Defender CLI unavailable' }
Get-AuthenticodeSignature -FilePath $mp | Select Status,SignerCertificate
# Confirm a valid Microsoft signature before invoking:
# & $mp -?
# & $mp -Scan -ScanType 1
```

Use local -? for arguments. ScanType 1 quick, 2 full, 3 custom (requires -File for custom CLI). Choose supported installed tools. Don't use commands that remove definitions, restore quarantined items or weaken protection for a demo. A command returning successfully does not establish detection or scan completion.

## 3. Policy configuration and update source

In test GPO Computer Configuration → Administrative Templates → Windows Components → Microsoft Defender Antivirus. Categories include Real-time Protection, Scan, Security Intelligence Updates, Exclusions and MAPS where applicable. Use version-matched ADMX, one test OU and resulting policy. Set only the selected scan schedule/approved PUA policy through owner, preserve original GPO and review Microsoft baseline. Security intelligence update channels differ (WSUS, Microsoft update, approved file shares etc. depending policy/support); offline corporate labs must arrange authorized package delivery and check signature age. No internet download required just to inspect status. Product update managed separately. Never disable AV for compatibility; investigate failed installation with owner, use only reviewed narrow exception if required, document expiry, scope and risk.

## 4. Lab: scan a benign folder, not actual malware

On dedicated VM with real-time active, record start UTC, create harmless data and scan. Verify actual event IDs and Scan ID if present. If no completion, wait or inspect error. For a positive threat test only use an approved standard antimalware test artifact (e.g. official EICAR test file under organization policy); do not use malicious code, bypass detection, or restore quarantine. The executable below does not fetch any test file.

```powershell
$dir=Join-Path $env:TEMP ('HB-Defender-'+[guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $dir -ErrorAction Stop | Out-Null
Set-Content -LiteralPath (Join-Path $dir 'benign.txt') -Value 'Defender scan control'
$start=Get-Date
Start-MpScan -ScanType CustomScan -ScanPath $dir -ErrorAction Stop
$log='Microsoft-Windows-Windows Defender/Operational'
Get-WinEvent -FilterHashtable @{LogName=$log;Id=1000,1001,1002,1116,1117;StartTime=$start} -MaxEvents 40 |
    Select TimeCreated,Id,RecordId,ProviderName
```

Clean scan should not be expected to produce threat activity. 1000/1001 start and completion, not proof every file inspected; path, timing and policy determine scope. Retrieve selected XML only in protected evidence. If scan queued/asynchronous, poll again after completion. Delete only your test file/folder after capture. No protection settings changed.

## 5. Event map and investigation

| ID (Defender Operational) | Meaning / action |
|---|---|
| 1000 / 1001 / 1002 | scan started / finished / stopped before completion |
| 1116 | malware or unwanted software detected |
| 1117 | protective action taken; inspect result/action and resource, not assume deletion |
| 1118 / 1119 | noncritical / critical error when taking action; review errors |
| 2000 / 2001 | intelligence update success/failure as documented; verify actual provider version |
| 5001 | real-time protection disabled; investigate authorized change vs unexpected |
| 5007 | configuration changed; previous/new value, actor not necessarily present |
| 5013 | Tamper Protection blocked configuration change (where supported) |
| 1121 / 1122 | ASR block / audit |
| 1123 / 1124 | controlled folder access block / audit |
| 1125 / 1126 | network protection audit / block |

A detection and remediation can have distinct records, repeat across scans or occur from updates. Correlate Threat ID, detection time, resource path, user and action status where present; 1117 does not establish all threat copies gone. 5007 may be normal update or policy processing, so compare with approved changes. Query actual XML with [17.04](../../logging/docs/event-query-tools.md). Validate channel enabled/retained, forward via [18](../../collection/docs/collection-complete.md), not solely product UI. Check installed definition list and Microsoft event catalogue; event IDs and fields can change by version.

References: [Defender AV overview](https://learn.microsoft.com/en-us/defender-endpoint/microsoft-defender-antivirus-windows) · [MpCmdRun](https://learn.microsoft.com/en-us/defender-endpoint/command-line-arguments-microsoft-defender-antivirus) · [AV event catalogue](https://learn.microsoft.com/en-us/defender-endpoint/troubleshoot-microsoft-defender-antivirus).
