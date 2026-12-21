# AD FS sign-in and token auditing

<span id="enable-ad-fs-security-audits-and-trace-a-sign-in"></span>

**How-to** · Advanced · Server 2022 lab  
[Course home](README.md) · [Lab status](README.md#test-status) · [Glossary](glossary.md)

One sign-in can include a credential check, a token decision and an application decision. Each can fail independently.

## Prerequisites

On Windows Server 2022 an AD FS [Active Directory Federation Services] farm can answer sign-ins while an investigator sees no 1203. First identify the node that served the request. An AD FS farm is a group of servers sharing federation settings. The Windows audit policy, running service identity, channel size and forwarding permissions are local to each node.

## Steps

### Follow one application request

```mermaid
flowchart TD
    A["Request reaches AD FS"] --> B{"Fresh sign-in needed?"}
    B -->|Yes| C{"Credentials accepted?"}
    C -->|No| D["1203 validation failed"]
    C -->|Yes| E["1202 validation passed"]
    E --> F{"Token issued?"}
    B -->|Session reused| F
    F -->|Yes| G["1200 issued"]
    F -->|No| H["1201 issuance failed"]
    G --> I["Application checks token"]
```

This is a simplified path when auditing is active. One request can produce several records, and some errors occur before these stages. A token does not prove that the application allowed access.

### Choose the log before changing a setting

| View | Usual state | Useful evidence |
|---|---|---|
| Windows Logs → Security, provider **AD FS Auditing** | Requires the controls below. A default Basic level alone cannot confirm delivery | Credential checks, token issuance and related requests |
| Applications and Services Logs → **AD FS → Admin** | Normally active with the role | Service, trust, certificate and request processing problems such as 364 |
| **AD FS Tracing → Debug** | Normally hidden and disabled | Short, detailed diagnostic traces. Potentially sensitive and expensive |
| Web Application Proxy on the edge server | Role-dependent | Proxy trust, backend connection and external request errors |
| DC Security | Separate [authentication policies](06-authentication.md) | Kerberos or NTLM decisions if that request reached a DC |
| Application audit trail | Controlled by the application | Whether it accepted the token and opened an application session |

Start from a working [test relying party](../../ad-fs/docs/13-ad-fs.md) [application trusting AD FS]. Metadata retrieval alone is an HTTPS check. Use Windows PowerShell 5.1 as an authorized operator on ADFS01. Save the [initial state](01-log-types.md), including a private `$out` directory. Repeat local checks on every node in scope.

### 1. Check the identity and the right to generate audits

```powershell
Import-Module ADFS
$before = Get-AdfsProperties
$before | Select-Object HostName,LogLevel,AuditLevel | Export-Clixml -Path "$out\adfs-before.xml" -NoClobber
Get-CimInstance Win32_Service -Filter "Name='adfssrv'" |
    Select-Object Name,State,StartName
Get-AdfsProperties | Format-List HostName,LogLevel,AuditLevel
Get-WinEvent -ListLog '*AD*FS*' -Force | Select-Object LogName,IsEnabled,LogType,RecordCount
Get-WinEvent -ListProvider 'AD FS Auditing' | Select-Object Name,LogLinks
secedit.exe /export /mergedpolicy /cfg "$out\rights.inf" /areas USER_RIGHTS
if ($LASTEXITCODE -ne 0) { throw 'Could not export effective rights' }
Select-String -Path "$out\rights.inf" -Pattern '^SeAuditPrivilege\s*=','^SeServiceLogonRight\s*='
```

Compare StartName with the assigned principal [account or group], including group membership and service identities. The export can contain SIDs. A service SID and a managed service account can have different names. `whoami /priv` in the operator's terminal describes the operator, not the AD FS service.

On the server use `secpol.msc` → **Local Policies → User Rights Assignment → Generate security audits**. For a domain policy use **Computer Configuration → Policies → Windows Settings → Security Settings → Local Policies → User Rights Assignment** in the dedicated AD FS GPO. Check the actual service account has **Generate security audits** (SeAuditPrivilege). Add the required identity there only if missing. Preserve every existing required service and built-in account. A domain policy can replace the whole list. **Log on as a service** and **Manage auditing and security log** are different rights.

Refresh computer policy and export again. A changed user right takes effect in a new service logon. If required, arrange a controlled service restart one node at a time after draining requests. A single-node restart interrupts authentication. Do not restart a farm simply to query a log.

### 2. Enable the Windows application audit policy on each node

In the AD FS server computer GPO go to **Advanced Audit Policy Configuration → Audit Policies → Object Access → Audit Application Generated**. Configure both Success and Failure, refresh and verify. Use the local set command only on a lab node where Group Policy does not own the setting.

```powershell
auditpol.exe /get /subcategory:"Application Generated"
# Local test alternative only
auditpol.exe /set /subcategory:"Application Generated" /success:enable /failure:enable
auditpol.exe /get /subcategory:"Application Generated"
```

Expect Success and Failure. For the scripted equivalent use `Set-LabAuditPolicy.ps1 -Area Federation` as explained in [policy controls](local-policy.md). Neither method changes federation properties.

### 3. Select success and failure in the federation service

Use **AD FS Management → Federation Service → Edit Federation Service Properties → Events**. Capture the previous selections. Select **Success audits** and **Failure audits**. Keep other event choices. Apply and reopen the tab. These correspond to SuccessAudits and FailureAudits in the LogLevel list. Setting a new list without copying existing flags can remove unrelated diagnostic choices.

### 4. Choose the audit detail for the farm

On a Windows Internal Database (WID) farm use `Get-AdfsSyncProperties` to find the primary computer. Make farm changes there. For SQL-backed farms use the appropriate authorized management node. Allow configuration to reach other nodes. Do not run a farm-setting change independently on every member.

| AuditLevel | Effect | Use |
|---|---|---|
| None | Turns off AD FS audit detail | Investigate an existing None value before relying on these events |
| Basic | Documented 2016-and-later baseline, at most five events for a request | Start here for a small general lab and verify actual records |
| Verbose | All available audit events for a request | Measure capacity. Microsoft Defender for Identity requires this setting on AD FS servers for its relevant events |

#### Manual option

Use with the Events tab above. Capture the original level **before** making changes. Only run the Verbose command for a planned test or an approved ongoing requirement.

```powershell
Set-AdfsProperties -AuditLevel Verbose
Get-AdfsProperties | Format-List HostName,LogLevel,AuditLevel
```

The level controls detail. It does not activate a disabled Windows audit policy or turn on Debug. To configure Basic instead, use `Set-AdfsProperties -AuditLevel Basic` only if this is the intended level on a new test farm.

#### Scripted option for steps 3 and 4

Use this **instead of** the Events tab edits and manual level change. Confirm the earlier rights and Windows policy independently. The [farm helper](https://github.com/ajettesla/infra-handbook/blob/main/02-windows/logging/scripts/Set-LabAdfsAudit.ps1) reads the existing list, keeps current options and adds both audit types via `Set-AdfsProperties -LogLevel`. With no requested level it preserves Verbose and otherwise proposes Basic. It refuses a reduction from Verbose.

```powershell
$tools = '.\02-windows\logging\scripts'
& "$tools\Set-LabAdfsAudit.ps1" -Level Verbose
& "$tools\Set-LabAdfsAudit.ps1" -Level Verbose -Apply -BackupDirectory $out -WhatIf
```

Check the displayed farm and all proposed flags. For an approved isolated farm only, run the next block once. Save the printed JSON backup path. If nothing needs changing there is no write or new backup.

```powershell
& "$tools\Set-LabAdfsAudit.ps1" -Level Verbose -Apply -BackupDirectory $out
Get-AdfsProperties | Format-List HostName,LogLevel,AuditLevel
```

### 5. Produce a new request and compare the event families

On each possible handling node record `$since = Get-Date` before testing. Use a new browser session on CL01, open the application and complete a permitted sign-in. Record UTC, application, test identity and outcome. A private browser can still use integrated Windows authentication. Reopen the application and compare single sign-on (SSO) with fresh authentication. Where an isolated forms-based test is permitted and safely below lockout limits, one incorrect entry on a disposable user can test the failure path. Otherwise use an existing failure record. Avoid deliberate lockout.

| Security ID | Outcome and stage | What to check |
|---|---|---|
| 1202 / 1203 | Fresh credential validation succeeded / failed | Authentication method, endpoint, user and reason. A cached SSO session can skip this step |
| 1200 / 1201 | Application token issuance succeeded / failed | Relying party, protocol and issuance error. An issued token can still be rejected by the application |
| 1204 / 1205 | Password change request succeeded / failed | Only on an applicable AD FS password change path. A DC reset uses different events |
| 1206 / 1207 | Sign-out request succeeded / failed | Check application and browser session separately |
| 1210 | Applicable extranet lockout activity | Compare the configured mode, location and recorded reason. Check 4740 separately for actual AD account lockout |
| 364 in **Admin** | Error processing a federation request | Read the exception and Activity ID. This can be a protocol, application or trust failure |

```powershell
$events = Get-WinEvent -FilterHashtable @{
    LogName='Security'
    ProviderName='AD FS Auditing'
    Id=1200,1201,1202,1203,1204,1205,1206,1207,1210
    StartTime=$since
} -Oldest
$events | Select-Object TimeCreated,MachineName,ProviderName,Id,RecordId,ActivityId
Get-WinEvent -FilterHashtable @{LogName='AD FS/Admin'; StartTime=$since} -MaxEvents 30 |
    Select-Object TimeCreated,Id,ActivityId,RecordId
& "$tools\Get-IdentityAuditEvidence.ps1" -Role ADFS -Since $since
```

Use the first query to examine all attempts and 1210. The summary helper samples one record per ID for 1200–1207 and Admin 364. If the provider cannot be resolved, query Security by ID and time on that node first, then confirm ProviderName in XML. Preserve the exact name in the [forwarding query](wef.md).

A success might produce 1202 and then 1200. Reusing SSO might yield 1200 alone. A failed credential check can stop processing before token issuance. Do not require a 1201 alongside each 1203. A 364 alone is insufficient evidence of password guessing. Count distinct requests using reliable activity identifiers and context. Keep a proxy address distinct from an original client address.

### 6. Diagnose failures beyond Security

**Activity ID.** On an authorized test record use `$events[0].ToXml()` when the result is nonempty. Compare System/Correlation, rendered message and any nested XML. Some builds embed additional data in an unnamed EventData value. Protect personal data. Search the same time window on all nodes using the observed Activity ID, application and request details. A missing ID cannot serve as a shared join key.

**Extranet and certificates.** Event 1210 requires Extranet Smart Lockout in Log-Only or Enforce mode and security auditing on the handling AD FS server. Use an existing event. Review `Get-AdfsAccountActivity -Identity user@lab.example` for an approved lab identity if supported. The sample forwarding file omits 1210. Add it to the Security selector when testing this feature. Read these settings on the federation server. Check a known account's activity using the installed command syntax. Do not change thresholds for a logging test. Compare the externally presented TLS certificate, AD FS signing certificate, partner trust and rollover dates individually.

```powershell
Get-AdfsProperties | Format-List Extranet*,AutoCertificateRollover,Certificate*
Get-Command Get-AdfsAccountActivity -Syntax -ErrorAction SilentlyContinue
Get-AdfsCertificate | Select-Object CertificateType,IsPrimary,
    @{n='Thumbprint';e={$_.Certificate.Thumbprint}},@{n='Expires';e={$_.Certificate.NotAfter}}
Get-AdfsSslCertificate
Get-AdfsRelyingPartyTrust | Select-Object Name,Enabled,Identifier
Get-WinEvent -FilterHashtable @{LogName='AD FS/Admin';StartTime=(Get-Date).AddDays(-1)} |
    Where-Object { $_.Message -match 'certificate|trust|configuration' } |
    Select-Object TimeCreated,Id,RecordId,ActivityId
```

The message filter is an English triage aid. Compare before and after properties, approved changes and native provider messages. Look for expiry, unexpected thumbprints, trust metadata refresh failures and changes to relying party identifiers. A directory rule on **Program Data → Microsoft → ADFS** can audit access to directory objects on a DC. It cannot report every WID or SQL configuration change. See [sensitive directory objects](09-directory-scope.md).

**Web Application Proxy (WAP).** On the edge host discover the actual channel, then query its recent warnings or errors during one external sign-in. Compare its server name, time and request identifier with AD FS/Admin. Check edge DNS, backend certificate chain, trust and reachability if the farm never saw the request.

```powershell
Get-WinEvent -ListLog '*WebApplicationProxy*' -Force | Select-Object LogName,IsEnabled,RecordCount
Get-WinEvent -FilterHashtable @{
    LogName='Microsoft-Windows-WebApplicationProxy/Admin'
    StartTime=(Get-Date).AddMinutes(-15)
    Level=1,2,3
} | Select-Object TimeCreated,Id,RecordId,ActivityId
```

**Debug tracing.** In Event Viewer choose View → Show Analytic and Debug Logs → AD FS Tracing → Debug. Check its prior state. If disabled, enable it briefly, reproduce one request and stop the new trace before reading or exporting. With the installed name confirmed, a temporary PowerShell alternative is below. Review existing records first because starting certain trace channels resets their data.

```powershell
$name = 'AD FS Tracing/Debug'
$trace = Get-WinEvent -ListLog $name -Force -ErrorAction Stop
if ($trace.IsEnabled) { throw 'An existing trace is active. Coordinate with its owner.' }
wevtutil.exe sl $name /e:true
if ($LASTEXITCODE -ne 0) { throw 'Trace could not start' }
try { Read-Host 'Reproduce one lab request and press Enter' | Out-Null }
finally {
    wevtutil.exe sl $name /e:false
    if ($LASTEXITCODE -ne 0) { Write-Warning 'Verify that the temporary trace stopped.' }
}
Get-WinEvent -LogName $name -Oldest -MaxEvents 20 | Select-Object TimeCreated,Id,ActivityId
```

**WCF and WIF** [Windows Communication Foundation and Windows Identity Foundation] diagnostics are a last resort. Follow Microsoft's linked tracing procedure for the installed version. Back up `%windir%\ADFS\Microsoft.IdentityServer.ServiceHost.exe.config` with its permissions on one drained lab node. In its existing system.diagnostics section inspect the System.ServiceModel and Microsoft.IdentityModel sources and their listeners. After saving the old value, set the affected source’s `switchValue` to `Warning` for an initial warning-level trace. Other supported choices include Critical, Error, Information and Verbose. Keep the existing listeners and the unrelated source unchanged. Avoid message body tracing. Verify the XML, restart the isolated service in a planned window, reproduce once with fictional data and collect the configured trace. Restore the original file and service state, then check service health. Tokens, headers and claims can be exposed. Do not route unrestricted trace text to a routine SIEM feed.

## What you should see

| Stage | Success | Failure | Interpretation |
|---|---|---|---|
| Fresh credential check | 1202 | 1203 | An existing session can skip the check |
| Token issuance | 1200 | 1201 | Application acceptance is a separate decision |

Use the Security log on the serving node. Keep the Activity ID when supplied.

### Example to interpret

A permitted lab request shows 1202 at 10:15:01 UTC and 1200 at 10:15:02 UTC on ADFS01. The application then denies access. These are invented times. The two Windows events support credential validation and token issuance. Investigate the application’s authorization decision using its own audit records. Confirm the request identifier before joining records by time.

## If it goes wrong

If Admin has a 364 but Security is empty, check the service right, Application Generated policy, audit selections and detail level. Inspect the node that served the request. Do not count one request as several failures.

<span id="return-to-the-original-settings"></span>

## Restore and verify

For a manual level-only trial, restore the captured level with `Set-AdfsProperties -AuditLevel $before.AuditLevel` after confirming nobody else changed it. Restore any Events tab changes using its separate before record. For a scripted test review the saved JSON first. Verify farm, original values and that current settings still match RequestedLogLevel and RequestedAuditLevel before applying the prior values. Stop on drift [a change made since the test]. Review per-node policy and user rights separately. Verify with a fresh test after the farm has synchronized.

## References



[Microsoft AD FS audit setup and WCF tracing](https://learn.microsoft.com/en-us/windows-server/identity/ad-fs/troubleshooting/ad-fs-tshoot-logging) · [Audit event definitions](https://learn.microsoft.com/en-us/windows-server/identity/ad-fs/technical-reference/auditing-enhancements-to-ad-fs-in-windows-server) · [Set-AdfsProperties](https://learn.microsoft.com/en-us/powershell/module/adfs/set-adfsproperties?view=windowsserver2022-ps) · [Farm configuration database](https://learn.microsoft.com/en-us/windows-server/identity/ad-fs/technical-reference/the-role-of-the-ad-fs-configuration-database) · [Extranet Smart Lockout](https://learn.microsoft.com/en-us/windows-server/identity/ad-fs/operations/configure-ad-fs-extranet-smart-lockout-protection) · [Defender for Identity prerequisites](https://learn.microsoft.com/en-us/defender-for-identity/configure-windows-event-collection) · [Logging index](README.md)

---

**Next** · [6.7 · NTLM, Kerberos and logon results](06-authentication.md)
