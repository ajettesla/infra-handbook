# Service and application logging by role

Use one installed role at a time. The host running a client, the web server, the directory server and the database engine can each record a different part of a request. A product can keep its own file, database or management history. Configure that product first and choose a compatible [collection path](08-delivery.md).

For core services see [processes, services, tasks and Sysmon](07-more-sources.md), [SMB and USB](16-registry-files.md), [Group Policy, Netlogon and TLS](11-auth-traces.md), [CAPI2](12-certificates.md) and [WinRM, NPS, VPN and firewall](13-remote-access.md).

## Check channel names once per host

Use Windows PowerShell with read access to the relevant logs. Start with a [private output folder and baseline](01-log-types.md). Some names are absent on a clean server. Verify the installed component and its actual internal log name. A disabled channel must be enabled by an authorized administrator. The example below makes no changes.

```powershell
$since = Get-Date
$patterns = '*Defender*','*AppLocker*','*CodeIntegrity*','*BitLocker*','*LAPS*',
    '*PrintService*','*Bits-Client*','*WindowsUpdateClient*','*Hyper-V*','*FailoverClustering*'
Get-WinEvent -ListLog $patterns -Force -ErrorAction Continue |
    Sort-Object LogName | Select-Object LogName,IsEnabled,LogType,RecordCount,MaximumSizeInBytes
```

In Event Viewer → Applications and Services Logs → Microsoft → Windows, open the required installed channel → Properties. Record its enabled state and maximum size. For a disabled **Operational** log use Enable Log or the command below after selecting the actual name. Use the same pattern for each standard channel below. For an active channel, skip the change and use the query after a new action.

```powershell
$name = 'Microsoft-Windows-PrintService/Operational'
$initial = Get-WinEvent -ListLog $name -ErrorAction Stop
wevtutil.exe gl $name
# Optional for a disabled lab channel
if (!$initial.IsEnabled) {
    wevtutil.exe sl $name /e:true
    if ($LASTEXITCODE -ne 0) { throw 'Enable failed' }
}
Get-WinEvent -ListLog $name | Select-Object LogName,IsEnabled,RecordCount
# Perform the chosen action on the matching host before querying
Get-WinEvent -FilterHashtable @{LogName=$name;StartTime=$since} -MaxEvents 20 |
    Select-Object TimeCreated,ProviderName,Id,RecordId,Message
```

New events are required after activation. Channel changes generally apply without restarting the application. After testing, restore only the settings you changed. Keep required operational monitoring active. For a temporary, originally disabled channel, first save the evidence, check there is no other owner and then use `wevtutil.exe sl $name /e:false`.

## IIS web access and failed request tracing

W3C [a standard web log format] provides one line per logged request. Failed Request Tracing (FREB) records detailed processing stages for requests matching a rule. Both can contain personal information. Use a harmless lab URL with no tokens in its query or headers.

1. On WEB01 inspect `Get-WindowsFeature Web-Http-Logging,Web-Http-Tracing`. If absent, use Server Manager → Web Server (IIS) → Health and Diagnostics → **HTTP Logging** and **Tracing** on the practice server. Honor pending restart notices. With IIS administration rights export or record existing site options.
2. In IIS Manager select the practice site → **Logging** → enable if needed, format **W3C**, **Select Fields**. Include date, time, site, server address, client IP, username when authenticated, method, URI stem, server port, status, substatus, Win32 status, time taken and user agent. Leave sensitive query strings, cookies and authorization headers out. Set daily rollover and protect the directory. Click Apply.
3. If the site is behind a trusted proxy, add a custom W3C request header field for the approved forwarded address only after the proxy team confirms it overwrites incoming values. Preserve the immediate peer as well. A user-supplied header alone cannot identify the client.
4. Under the site Actions pane → **Failed Request Tracing** enable tracing with a private directory and small file count. In **Failed Request Tracing Rules** add the test path, status 404 and the WWW Server provider. Limit the time window. Request an existing page once and a deliberately absent lab URL once. No need to restart the site to test ordinary logging settings.

```powershell
Import-Module WebAdministration
Get-Website | Select-Object Name,Id,State,PhysicalPath
Get-WebConfigurationProperty -PSPath 'MACHINE/WEBROOT/APPHOST' -Filter 'system.applicationHost/sites/site' -Name logFile
Get-ChildItem "$env:SystemDrive\inetpub\logs\LogFiles\W3SVC*\*.log" |
    Sort-Object LastWriteTime -Descending | Select-Object -First 3 FullName,LastWriteTime
```

Follow the actual configured folder and site ID. Read the `#Fields` line before parsing. Compare the 200 and 404 by site, time (W3C typically UTC), URI and client. Allow for buffering. Inspect the corresponding trace XML under the configured FailedReqLogFiles location for the module that set the response. A proxy-generated 404 may never reach IIS. Stream W3C with a file reader. Preserve individual traces as restricted investigation material. Remove the temporary rule and return tracing to its prior state.

## Defender, AppLocker and App Control for Business

| Component | Enable or inspect | Exercise and interpretation |
|---|---|---|
| Microsoft Defender Antivirus | Check `Get-MpComputerStatus` and **Microsoft-Windows-Windows Defender/Operational**. Verify the active antivirus provider and managed policy | Run a permitted quick scan with `Start-MpScan -ScanType QuickScan`. Look for scan start/completion 1000/1001. Review an existing 1116 detection and 1117 action together. Read action and result. 5007 reports changed configuration, including normal managed changes |
| AppLocker | In a dedicated lab computer GPO → Windows Settings → Security Settings → Application Control Policies → AppLocker → Properties → **Configure rule enforcement**. Select **Audit only** for the intended collection. Verify Application Identity service and a real rule set for that collection | On an isolated machine with approved test rules, compare an allowed binary and a harmless lab file outside the allow list. Check AppLocker/EXE and DLL 8003 or MSI and Script 8006 for would-be blocks. 8004/8007 indicate enforced decisions. A rule collection with no applicable rule cannot prove coverage |
| App Control for Business (WDAC) | Have the policy owner deploy a separate reviewed policy with **Enabled:Audit Mode** (option 3) to a test device. Confirm the expected policy ID is active. Check **Microsoft-Windows-CodeIntegrity/Operational** | Look for 3099 policy loading, 3076 would-be block, 3077 enforced block and associated 3089 signature detail where present. Correlate by activity, policy and file. Some script events appear under AppLocker/MSI and Script. Multiple policies can apply |

```powershell
Get-Service AppIDSvc,WinDefend -ErrorAction Continue
Get-AppLockerPolicy -Effective -Xml | Out-File "$out\effective-applocker.xml" -NoClobber
Get-CimInstance -Namespace root\Microsoft\Windows\DeviceGuard -ClassName Win32_DeviceGuard |
    Select-Object CodeIntegrityPolicyEnforcementStatus,UsermodeCodeIntegrityPolicyEnforcementStatus
Get-WinEvent -FilterHashtable @{
    LogName='Microsoft-Windows-CodeIntegrity/Operational'
    Id=3076,3077,3089,3099
    StartTime=(Get-Date).AddDays(-1)
} -MaxEvents 30
```

Confirm policy application and any required reboot with the management tool. Keep existing enforcement intact. Avoid changing antivirus protection or enforcing untested rules to manufacture an event. Restore the pilot assignment through the policy owner and verify the effective policy again.

## BitLocker and Windows LAPS

BitLocker encrypts volumes. Inspect `Get-BitLockerVolume | Select-Object MountPoint,VolumeStatus,ProtectionStatus,EncryptionPercentage` and compare with the installed BitLocker-API Management and Operational channels. Match volume, boot time and message to an authorized maintenance record. On supported hosts use `Get-WinEvent -ListLog '*BitLocker*' -Force` before selecting a channel. Use history to investigate unexpected suspension or recovery. Do not suspend protection or collect recovery passwords for a logging exercise.

Windows LAPS [Local Administrator Password Solution] manages a local account password. Use an updated Windows build with Windows LAPS installed. Separate successful password **backup** on the endpoint from audited **read access** to AD.

1. On the endpoint check **Computer Configuration → Administrative Templates → System → LAPS → Configure password backup directory** and the actual managed policy. A directory backup requires the correct platform setup and permissions. Avoid changing the destination for testing.
2. Open **Microsoft-Windows-LAPS/Operational**. Run `Invoke-LapsPolicyProcessing` on an approved lab endpoint. Check 10003 processing start, 10004 success or 10005 failure. A successful cycle can leave the password unchanged. On a real update, 10018 reports AD backup and 10029 reports Entra ID backup.
3. For AD only, check [Directory Service Access and object scope](03-directory-objects.md) on the DC. Record the previous OU audit entries. Preview the following with delegated directory audit rights. Select only the lab OU and the group whose access is in scope.

```powershell
$ou = 'OU=LabComputers,DC=lab,DC=example'
(Get-Acl -Path "AD:\$ou" -Audit).Audit | Format-List *
Set-LapsADAuditing -Identity $ou -AuditedPrincipals 'LAB\LabLapsReaders' -AuditType Success -WhatIf
```

After review, remove `-WhatIf` once. Confirm the relevant inherited entries on the lab computer object. Review 4662 during an already authorized password retrieval, checking actor, property or control right, scope and object. Avoid storing any secret in transcripts or exporting a password. A directory access check does not prove that a secret was decrypted or used for logon. Remove only lab audit entries after comparison. For cloud retrieval inspect the tenant audit trail separately.

## Print, downloads and updates

| Source | Configure and generate | Look for |
|---|---|---|
| Print server | Enable PrintService/Operational as above. Send a one-page test to a permitted queue on the selected print server | 307 for a completed print job on applicable builds. Compare queue, owner, time and size. Review PrintService/Admin for faults. A local PDF printer can bypass the server. Treat document names as sensitive |
| BITS [Background Intelligent Transfer Service] | Enable installed Bits-Client/Operational. On a lab client use `Start-BitsTransfer -Source 'https://web01.lab.example/health.txt' -Destination "$out\health.txt" -DisplayName 'HandbookTest'` with an existing trusted internal file | Compare job ID, owner, remote and local names, completion and error messages. `Get-BitsTransfer` shows current jobs for the user. A finished job can disappear. A browser download may use a different service |
| Windows Update | Check WindowsUpdateClient/Operational and the WindowsUpdateClient provider in System. Observe a scheduled scan or update. Use `Get-WindowsUpdateLog -LogPath "$out\WindowsUpdate.log"` for a point-in-time conversion of existing ETL traces | Compare update title, error code, KB and reboot state. System 19/20 commonly represent installation success/failure. A scan alone will not produce an installation result. Regenerate the text log for later activity |

Use a normal job or change record as a control. Avoid installing updates to force log traffic. Preserve the server time and configuration, remove only the disposable file and return temporary channels to their previous state.

## Virtualization and high availability

On a Hyper-V host inspect VMMS [Virtual Machine Management Service], Worker and virtual switch log names with `Get-WinEvent -ListLog '*Hyper-V*' -Force`. Inspect Admin first. Enable only the relevant installed Operational log for a short investigation. On a cluster check System and FailoverClustering channels on each involved node.

```powershell
# Run the matching commands on the host with that role
Get-VM | Select-Object Name,Id,State,ComputerName
Get-ClusterNode | Select-Object Name,State
Get-ClusterGroup | Select-Object Name,OwnerNode,State
Get-WinEvent -FilterHashtable @{
    LogName='System'
    ProviderName='Microsoft-Windows-FailoverClustering'
    Id=1135
    StartTime=(Get-Date).AddDays(-7)
}
Get-ClusterLog -TimeSpan 15 -UseLocalTime -Destination $out
```

Follow one already scheduled VM start or move by VM ID, old and new hosts, owner node and time. Guest Security records identify guest actions separately. Event 1135 indicates a node was removed from active membership. It cannot distinguish network loss from a service or host interruption by itself. Generate the last 15 minutes of cluster logs locally with authorized cluster rights. Note local time versus UTC, compare the other node and check network and storage events. Avoid forcing failover to generate evidence.

## Entra Connect Sync

On the active sync server inspect `Get-Service ADSync` and, in the installed ADSync module, `Get-ADSyncScheduler | Format-List SyncCycleEnabled,StagingModeEnabled,NextSyncCycleStartTimeInUTC`. Confirm the active server and configured interval. A staging server normally skips exports. This lab concerns Entra Connect Sync, not the separate Cloud Sync agent.

1. Open **Synchronization Service Manager → Operations** with authorized sync access. Pick a scheduled run. Record the connector [link to a directory], partition, start and end times, run profile and result.
2. Follow import → synchronization → export. Inspect changed counts and open the relevant error list for a known test object. Use a permitted, in-scope lab description change only if that attribute is part of the configured flow. Verify the target independently. A successful import proves only the first stage.
3. Look in Application on this host. Discover actual provider names with `(Get-WinEvent -ListLog Application).ProviderNames | Where-Object { $_ -match 'ADSync|Directory Synchronization|Azure AD Connect' }`. Use the returned names in a provider/time filter. Correlate sync engine failures with the Operations record and separate tenant audit history.
4. Preserve run evidence before history cleanup. Investigate stale cycles, repeated export failures or a sudden unexpected change in counts. Avoid forcing full syncs or changing staging mode for a test.

## Exchange Server on premises

Use Exchange Management Shell on a supported on-premises installation with the appropriate management role. Microsoft 365 uses different audit controls. Administrator commands, mailbox actions and SMTP conversations have different stores. Check the installed cmdlets and saved state before applying anything.

```powershell
$mb = 'audit-test@lab.example'
$rc = 'EX01\LabReceive'
Get-AdminAuditLogConfig | Format-List AdminAuditLogEnabled,AdminAuditLogCmdlets,AdminAuditLogParameters,AdminAuditLogAgeLimit
Get-Mailbox $mb | Format-List AuditEnabled,AuditOwner,AuditAdmin,AuditDelegate,AuditLogAgeLimit
Get-ReceiveConnector -Identity $rc | Format-List Identity,ProtocolLoggingLevel
Get-TransportService EX01 | Format-List *ProtocolLog*
Get-FrontEndTransportService EX01 | Format-List *ProtocolLog*
```

| Source | Explicit lab setting when approved | Validation |
|---|---|---|
| Organization admin audit | `Set-AdminAuditLogConfig -AdminAuditLogEnabled $true`. Check cmdlet and parameter filters first. This is organization-wide | Allow settings to propagate. Search `Search-AdminAuditLog -StartDate (Get-Date).AddDays(-1) -EndDate (Get-Date)` after an approved matching change. Ordinary Get commands generally do not appear |
| Test mailbox | `Set-Mailbox -Identity $mb -AuditEnabled $true`. Examine logged actions for owner, delegate and admin separately | Perform one permitted action included for that logon type. Review `Search-MailboxAuditLog -Identity $mb -LogonTypes Admin,Delegate -ShowDetails -StartDate (Get-Date).AddDays(-1) -EndDate (Get-Date)`. Owner actions require the corresponding search and configuration |
| SMTP protocol | `Set-ReceiveConnector -Identity $rc -ProtocolLoggingLevel Verbose` only on an isolated named connector. Inspect `Get-SendConnector` and the equivalent `Set-SendConnector` for outgoing traffic | Send one approved internal test message through the selected connector. Find its receive or send file under the actual front-end or transport path. Compare session, endpoint, SMTP reply and time against message tracking |

Check retention and file sizes per transport service. Use restricted file inputs for protocol logs and the product's audit search/export for mailbox and admin actions. Do not infer mailbox access from a successful SMTP transaction. Restore connector verbosity and any approved lab changes from the saved configuration, preserving required organization settings.

## SQL Server

Use the [SQL Server Audit lab](../../../12-databases/sql-server/docs/02-audit.md) to create a bounded file target, enable both the audit and database specification, perform a permitted table read and query the resulting audit record. Verify the instance and service account's file access. Files ending in `.sqlaudit` require an audit reader. For a Windows Security target separately verify Application Generated, service rights and the target configuration.

For short performance investigations use **SSMS → Management → Extended Events → Sessions → New Session**. Choose a new lab name, leave start at server startup off, add `sql_batch_completed` and filter on the dedicated lab database ID. Add the database name and client application actions. Use a protected `event_file` target with a small size and rollover count. Even a short trace can capture query text.

Start the session, execute `SELECT 1 AS HandbookCheck` in a new batch connected to that database and open **Watch Live Data** or **View Target Data**. Verify the database, time and completion record. A query against another database is the negative control. Stop and remove only the lab session. A stopped session can leave files. Apply the agreed retention policy. Use an Extended Events reader for `.xel`. Keep the independent security audit enabled.

## References by product

- [IIS logging](https://learn.microsoft.com/en-us/iis/manage/provisioning-and-managing-iis/configure-logging-in-iis) and [failed request tracing](https://learn.microsoft.com/en-us/troubleshoot/developer/webapps/iis/health-diagnostic-performance/troubleshoot-failed-requests-using-tracing-in-iis-85)
- [Defender Antivirus events](https://learn.microsoft.com/en-us/defender-endpoint/troubleshoot-microsoft-defender-antivirus), [AppLocker logs](https://learn.microsoft.com/en-us/windows/security/application-security/application-control/app-control-for-business/applocker/using-event-viewer-with-applocker), [App Control event IDs](https://learn.microsoft.com/en-us/windows/security/application-security/application-control/windows-defender-application-control/operations/event-id-explanations)
- [BitLocker troubleshooting](https://learn.microsoft.com/en-us/troubleshoot/windows-client/windows-security/bitlocker-issues-troubleshooting), [Windows LAPS events](https://learn.microsoft.com/en-us/windows-server/identity/laps/laps-management-event-log), [Set-LapsADAuditing](https://learn.microsoft.com/en-us/powershell/module/laps/set-lapsadauditing)
- [Printing events](https://learn.microsoft.com/en-us/answers/questions/4249740/how-to-get-print-start-and-end-time) (community example), [BITS](https://learn.microsoft.com/en-us/windows/win32/bits/about-bits), [Get-WindowsUpdateLog](https://learn.microsoft.com/en-us/powershell/module/windowsupdate/get-windowsupdatelog)
- [Hyper-V troubleshooting](https://learn.microsoft.com/en-us/troubleshoot/windows-server/virtualization/troubleshoot-hyper-v-virtual-machine-performance), [cluster event 1135](https://learn.microsoft.com/en-us/windows-server/troubleshoot/troubleshooting-cluster-event-id-1135), [Get-ClusterLog](https://learn.microsoft.com/en-us/powershell/module/failoverclusters/get-clusterlog)
- [Connect Sync operations](https://learn.microsoft.com/en-us/entra/identity/hybrid/connect/how-to-connect-sync-service-manager-ui-operations), [Exchange mailbox auditing](https://learn.microsoft.com/en-us/exchange/policy-and-compliance/mailbox-audit-logging/enable-or-disable), [admin auditing](https://learn.microsoft.com/en-us/exchange/policy-and-compliance/admin-audit-logging/admin-audit-logging), [SMTP protocol logging](https://learn.microsoft.com/en-us/exchange/mail-flow/connectors/configure-protocol-logging)
- [SQL Server Audit](https://learn.microsoft.com/en-us/sql/relational-databases/security/auditing/sql-server-audit-database-engine), [Extended Events](https://learn.microsoft.com/en-us/sql/relational-databases/extended-events/quick-start-extended-events-in-sql-server)

