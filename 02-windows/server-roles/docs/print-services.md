# Print Services: spooler, queues, drivers, ports and access

**Chapter 15 · Further study 15.07 — Windows Server roles**

[Main lesson](server-roles-complete.md) · [Course map](../../overview/docs/overview-complete.md#reading-order) · [← Previous](rras-vpn.md) · [Next →](wsus-update-management.md)

> Draft · PRINT01 member; authorized isolated test printer, vendor-approved signed driver; no production documents.

## 1. Follow a print job

```mermaid
flowchart LR
    A["Client application"] --> D["Driver or class driver / rendering"]
    D --> Q["Client or server print queue"]
    Q --> S["Spooler service (spoolsv.exe)"]
    S --> P["Print processor and port monitor"]
    P --> I["Printer device"]
    S --> L["PrintService logs"]
```

Queue is a logical printer; driver renders or converts the document; print processor handles the spool data format; port monitor sends output. Depending on print path, rendering may occur on client or server. Spooling [holding jobs for later processing] uses files such as .SPL (data) and .SHD (metadata), normally under %SystemRoot%\System32\spool\PRINTERS or configured directory. Never manually edit or delete spool files while jobs are active. Spool files and document names can contain confidential data.

| Path | Typical port/transport |
|---|---|
| Windows remote shared queue | RPC and SMB as configured, including TCP 135/dynamic RPC and/or 445 |
| Standard TCP/IP RAW | TCP 9100 |
| LPR | TCP 515 |
| IPP | TCP 631 or HTTPS endpoint as supported |

A port listener is not proof of correct rendering. Distinguish printer driver from device firmware. Restrict Point and Print driver installation to authorized admins, approved signed drivers and trusted print servers; never weaken RPC or driver restrictions to fix a connection. Disable spooler where unnecessary through approved host policy (especially sensitive roles), not on a required print server.

## 2. Build and share a queue

```powershell
Get-WindowsFeature Print-Services,Print-Server
Install-WindowsFeature Print-Server -IncludeManagementTools -WhatIf
# On approved PRINT01:
Install-WindowsFeature Print-Server -IncludeManagementTools
Get-Service Spooler
Get-Printer | Select-Object Name,DriverName,PortName,Shared,ShareName
Get-PrinterDriver | Select-Object Name,Manufacturer,MajorVersion
Get-PrinterPort | Select-Object Name,PrinterHostAddress,PortNumber
Get-Command -Module PrintManagement
```

In Print Management (printmanagement.msc) add the approved printer driver first, verify signature and exact model. On isolated test printer confirm actual address and protocol, e.g. RAW TCP 9100. Substitute that IP and installed driver, check names not already used. A local FILE: queue can instead demonstrate a spool path without a device (prompt for output; not proof of network printing).

```powershell
$ip = '192.0.2.30' # replace with authorized lab printer
$driver = 'REPLACE with exact installed driver name'
Get-PrinterDriver -Name $driver -ErrorAction Stop
Add-PrinterPort -Name 'HBProofPort' -PrinterHostAddress $ip
Add-Printer -Name 'HBProof' -DriverName $driver -PortName 'HBProofPort'
Set-Printer -Name 'HBProof' -Shared $true -ShareName 'HBProof'
Get-Printer -Name HBProof | Format-List Name,DriverName,PortName,Shared,ShareName,PrinterStatus
```

In Print Management → Printers → HBProof → Properties → Security, grant Print to the lab users group, reserve Manage Printer / Manage Documents for the appropriate delegated administrators. Check inherited/default permissions before editing; record original ACL. Sharing uses Windows authentication and queue permissions; neither a file share ACL nor user admin membership substitutes for queue permissions. Scope inbound remote printing and device network access. On the authenticated client, authorized administrators install drivers as needed:

```powershell
Add-Printer -ConnectionName '\\PRINT01\HBProof'
Get-Printer
```

Print a harmless test page from printer properties; optionally pause and resume your own lab job to observe job state. On PRINT01:
```powershell
Get-PrintJob -PrinterName HBProof | Select-Object ID,DocumentName,UserName,JobStatus,SubmittedTime,Size
# Substitute actual lab-owned job ID if still queued:
# Suspend-PrintJob -PrinterName HBProof -ID 1
# Resume-PrintJob -PrinterName HBProof -ID 1
# Remove-PrintJob -PrinterName HBProof -ID 1
```

## 3. Observe print outcome and retention

```powershell
$log = 'Microsoft-Windows-PrintService/Operational'
wevtutil.exe gl $log
# Capture previous enabled state; on approved test server:
wevtutil.exe sl $log /e:true
Get-WinEvent -FilterHashtable @{LogName=$log;Id=307;StartTime=(Get-Date).AddMinutes(-15)} -MaxEvents 30 |
    Select-Object TimeCreated,Id,RecordId,Message
Get-WinEvent -ListLog '*PrintService*' | Select-Object LogName,IsEnabled,MaximumSizeInBytes,LogMode
```

307 reports printed document processing from the queue perspective, not proof of physical paper delivery. PrintService/Admin may include failure 372; use XML and provider text. Compare client submission, server job owner, port and actual output; failures before submission may only appear on client. Size and retention are in Event Log channel settings, not queue job retention. Queue properties can retain printed documents; enable only for a specific approved requirement and protect spool storage.

| Failure | Inspect |
|---|---|
| Driver installation denied | signed driver and Point and Print policy; use approved admin |
| Job stuck offline | queue pause, port address/protocol, network device state |
| Prints garbage | driver/processor and device language |
| No 307 | correct queue-owning host, Operational enabled before test, actual completion, retention |

Undo: disconnect client lab queue, remove only HBProof and HBProofPort after jobs complete; leave shared driver if used elsewhere, restore log enabled state (do not clear logs), remove lab ACL/group only if exclusive. Reference: [PrintManagement](https://learn.microsoft.com/en-us/powershell/module/printmanagement/) · [Point and Print restrictions](https://support.microsoft.com/help/5005652).
