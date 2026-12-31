# IIS: request pipeline, application pools, recycling, bindings and authentication

**Chapter 15 · Further study 15.02 — Windows Server roles**

[Main lesson](server-roles-complete.md) · [Course map](../../overview/docs/overview-complete.md#reading-order) · [← Previous further study](roles-operations.md) · [Next further study →](hyper-v.md)

**Implementation project** · Windows Server 2022/2025 member server APP01 · isolated loopback test then optional domain client test · live validation pending

Read [server roles](server-roles-complete.md), [networking](../../networking/docs/networking.md) and [AD DS](../../active-directory/docs/active-directory-complete.md).

## 1. Request path and management model

**IIS request plane and worker management.**

```mermaid
flowchart TD
    C["Browser or HTTP client"] --> N["DNS, TCP and TLS"]
    N --> H["HTTP.sys kernel HTTP listener"]
    H --> Q["Registered URL and request queue"]
    Q --> W["w3wp worker for application pool"]
    M["WAS and W3SVC"] -.->|"Activate and manage"| W
    W --> A["IIS authentication and authorization modules"]
    A --> D["Static handler or application runtime"]
    D --> H
    H --> R["HTTP response to client"]
    W --> L["Request and application logs"]
```

HTTP.sys listens in kernel mode and routes registered requests to queues. Windows Process Activation Service (WAS) manages worker lifecycle and configuration; W3SVC manages HTTP-facing service behavior. An IIS website contains bindings and applications. An application is a logical runtime boundary assigned an application pool; virtual directory maps URL to physical path but need not be a separate application. App pool controls worker process identity, pipeline, runtime and lifecycle. One pool may host multiple applications (shared process and failure domain); separate incompatible or sensitive apps. A worker process may not exist until first request. ASP.NET Core deployment may require a supported hosting bundle and handler, not simply enabling .NET Framework. A static site needs no managed CLR.

Configuration hierarchy: machine-level applicationHost.config under %windir%\System32\inetsrv\config, location sections, site/application web.config and locked sections. IIS Manager and WebAdministration cmdlets write supported settings. Do not edit machine-level file manually unless necessary with validated backup and change review. Delegation controls which settings may be overridden, not blanket access to all IIS settings. AppCmd exposes objects and config; configuration backup does not include website content, certificate keys or database data.

## 2. Install and inventory

Use dedicated APP01 member VM with console and administrative Windows PowerShell 5.1. Choose unused 127.0.0.1:8081 and new site/pool. No direct internet exposure.

```powershell
Get-WindowsFeature Web-Server,Web-Mgmt-Tools,Web-Windows-Auth
Install-WindowsFeature Web-Server -IncludeManagementTools
Import-Module WebAdministration
Get-Service W3SVC,WAS
Get-Website | Select Name,State,PhysicalPath,Bindings
Get-ChildItem IIS:\AppPools | Select Name,State
Get-WebBinding
Get-NetTCPConnection -LocalPort 8081 -ErrorAction SilentlyContinue
```

Review whether default site or another site already uses wildcard binding on same port. Use exact IP, not '*', and ensure app pool/site names unique. Make an IIS configuration backup before changing settings (keep safe; may contain sensitive configuration).

```powershell
$appcmd = "$env:windir\System32\inetsrv\appcmd.exe"
$backup = 'HB-IIS-' + (Get-Date -Format yyyyMMddHHmmss)
& $appcmd add backup $backup
& $appcmd list backup
```

Do not restore a global IIS configuration backup on a shared server simply to remove one lab site; restoration would affect other apps.

## 3. Create isolated site and application pool

```powershell
$pool = 'HB-StaticPool'
$site = 'HB-StaticSite'
$root = 'C:\LabIIS\Static'
if (Test-Path "IIS:\AppPools\$pool") { throw 'Existing pool' }
if (Test-Path "IIS:\Sites\$site") { throw 'Existing site' }
if (Test-Path $root) { throw 'Existing content path' }
New-Item -ItemType Directory -Path $root -Force | Out-Null
'<html><body><h1>Handbook IIS proof</h1></body></html>' |
    Set-Content "$root\index.html" -Encoding UTF8
New-WebAppPool -Name $pool
Set-ItemProperty "IIS:\AppPools\$pool" -Name managedRuntimeVersion -Value ''
Set-ItemProperty "IIS:\AppPools\$pool" -Name processModel.identityType -Value ApplicationPoolIdentity
New-Website -Name $site -IPAddress 127.0.0.1 -Port 8081 -PhysicalPath $root -ApplicationPool $pool
Get-Item "IIS:\AppPools\$pool" | Select Name,State,managedRuntimeVersion,processModel
```

IIS Manager equivalent: Application Pools > Add Application Pool, name HB-StaticPool, No Managed Code, Integrated; Sites > Add Website, site name HB-StaticSite, pool, physical path, HTTP IP 127.0.0.1 port 8081. Do not stop or change Default Web Site. In pool Advanced Settings verify identity ApplicationPoolIdentity. The virtual account IIS AppPool\HB-StaticPool is local; it is not an ordinary domain user, outbound network identity depends on configuration (commonly machine account). Give only necessary read/execute to app content, not Modify for executable content. Writable upload/log folders should be separate and scoped.

```powershell
icacls $root /grant "IIS AppPool\${pool}:(OI)(CI)(RX)"
icacls $root
```

Check inherited ACLs before using content for anything sensitive; this lab contains public marker only. For lab Anonymous Authentication select IIS Manager > site > Authentication > Anonymous Authentication > Edit > Application pool identity (IUSR is default configured user in many deployments). Equivalent site-specific command; verify section delegated, no global unlock:

```powershell
Set-WebConfigurationProperty -PSPath 'IIS:\' -Location $site -Filter 'system.webServer/security/authentication/anonymousAuthentication' -Name userName -Value ''
Get-WebConfigurationProperty -PSPath 'IIS:\' -Location $site -Filter 'system.webServer/security/authentication/anonymousAuthentication' -Name userName
Start-Website -Name $site
Invoke-WebRequest -Uri 'http://127.0.0.1:8081/index.html' -UseBasicParsing |
    Select StatusCode,Content
& $appcmd list wp
Get-WebAppPoolState -Name $pool
```

Expected 200 and marker, then worker PID for this pool, subject to idle timeout. Check binding, anonymous identity and file ACL independently. If site already running, Start-Website harmless on lab. Check appcmd list site and Get-WebBinding. Do not grant Everyone Full Control to solve 401.3 or default document errors.


### 3.1 Application versus virtual directory

Under the existing lab website, create a second application with its own runtime and pool, then a virtual directory under the root application. These are distinct IIS configuration objects; a virtual directory is just path mapping and shares the parent application's runtime and pool.

```powershell
$appPool = 'HB-ChildPool'
$appRoot = 'C:\LabIIS\Child'
$docsRoot = 'C:\LabIIS\Docs'
# Check that these names and paths do not exist first, then create only lab objects.
New-WebAppPool -Name $appPool
Set-ItemProperty "IIS:\AppPools\$appPool" -Name managedRuntimeVersion -Value ''
New-Item -ItemType Directory -Path $appRoot,$docsRoot | Out-Null
'Child app' | Set-Content "$appRoot\index.html"
'Mapped docs' | Set-Content "$docsRoot\index.html"
icacls $appRoot /grant "IIS AppPool\${appPool}:(OI)(CI)(RX)"
icacls $docsRoot /grant "IIS AppPool\${pool}:(OI)(CI)(RX)"
New-WebApplication -Site $site -Name child -PhysicalPath $appRoot -ApplicationPool $appPool
New-WebVirtualDirectory -Site $site -Name docs -PhysicalPath $docsRoot
Get-WebApplication -Site $site
Get-WebVirtualDirectory -Site $site
& $appcmd list app
& $appcmd list vdir
Invoke-WebRequest 'http://127.0.0.1:8081/child/index.html' -UseBasicParsing
Invoke-WebRequest 'http://127.0.0.1:8081/docs/index.html' -UseBasicParsing
```

A module participates in pipeline events (e.g. authentication, compression); a handler produces the resource response (static file, CGI, ASP.NET). Read effective config, not just defaults. In IIS Manager → Feature Delegation inspect what site-level web.config may override. A locked setting can produce configuration error 500.19; do not globally unlock sensitive sections. ASP.NET Core uses ASP.NET Core Module (ANCM) in supported hosting bundle; in-process runs application within worker and out-of-process proxies to an application process. Check runtime compatibility, environment, binding and app logs rather than assuming every .NET deployment is identical.

```powershell
& $appcmd list config "$site/" /section:system.webServer/handlers
& $appcmd list config "$site/" /section:system.webServer/modules
Get-WebConfigurationProperty -PSPath 'IIS:\' -Location $site -Filter 'system.webServer/security/requestFiltering/requestLimits' -Name maxAllowedContentLength
```

Use IIS Manager Request Filtering to inspect allowed verbs, extensions and limits. Apply a narrowly scoped lab change only with documented app requirements, then test expected denial and restore. Do not disable restrictions globally. Remove the child application and virtual directory with IIS Manager or Remove-WebApplication -Site $site -Name child / Remove-WebVirtualDirectory -Site $site -Name docs before deleting the dedicated child pool/content.

## 4. Pool lifecycle, recycling and isolation

**Application pool and worker state are distinct.**

```mermaid
stateDiagram-v2
    [*] --> PoolStarted
    PoolStarted --> WorkerActive: first request or configured start
    WorkerActive --> PoolStarted: idle timeout
    WorkerActive --> Recycling: recycle condition or request
    Recycling --> WorkerActive: new worker accepts requests
    WorkerActive --> PoolDisabled: repeated failures
    PoolStarted --> PoolStopped: admin stop
    WorkerActive --> PoolStopped: admin stop
    PoolDisabled --> PoolStarted: approved investigation and start
    PoolStopped --> PoolStarted: admin start
```

| Setting | Meaning |
|---|---|
| startMode OnDemand / AlwaysRunning | When pool worker is started; preload/application initialization separate |
| Idle Timeout | Worker may stop after inactivity; not same as site stopped |
| Regular time interval | Scheduled worker replacement interval |
| Specific schedules | Named times for recycling; choose maintenance schedule |
| Private / virtual memory limit | Recycle when thresholds reached, not a fix for memory leak |
| Overlapped recycling | New worker starts while old drains, subject to settings |
| Rapid-Fail Protection | Disables pool after repeated failures within interval |
| Ping / shutdown limit | Health and shutdown behavior; long in-flight requests can be interrupted |
| Maximum worker processes | Web garden >1; application must support process-local state separation |

Application state stored in worker memory (sessions/caches) may disappear or differ after recycle; design durable/shared state and retry behavior. Avoid overaggressive recycling to mask resource leak. IIS Manager > Application Pools > HB-StaticPool > Recycling or Advanced Settings. Record baseline before changing only lab pool; inspect setting properties with:

```powershell
$pp = Get-Item "IIS:\AppPools\$pool"
$pp.processModel | Format-List *
$pp.recycling | Format-List *
$pp.failure | Format-List *
& $appcmd list wp
Restart-WebAppPool -Name $pool
Invoke-WebRequest 'http://127.0.0.1:8081/index.html' -UseBasicParsing |
    Select StatusCode
& $appcmd list wp
```

Compare worker PID before and after new request; old worker may briefly coexist. Recycle affects only named lab pool but all apps sharing it. For policy exercise set specific daily recycling time via GUI only on lab pool; review regular interval, event logging categories and change behind one app. Stop/Start-WebAppPool intentionally takes pool unavailable, e.g. test 503 with local request, then start and verify 200. Do not use iisreset as first-line troubleshooting; it affects multiple sites and requests.

## 5. Bindings and HTTPS

Binding is protocol + IP + port + optional hostname. Host header selects site; TLS SNI selects certificate/binding for hostname before HTTP request. DNS resolution alone doesn't create binding. TLS requires private key accessible to HTTP service, matching SAN (subject alternative name), trust chain and valid dates. Use proper CA-issued lab certificate, trusted client, approved unique DNS and bindings. Do not use untrusted cert bypass flags; a mismatch should fail.

For optional domain scenario, use a separate site/pool and approved lab hostname iis-auth.lab.example resolving to APP01. IIS Manager > site Bindings > Add HTTPS, select actual server IP, 443 if unused or approved non-conflicting port, hostname, SNI if required, certificate matching hostname. Verify Get-WebBinding and netsh http show sslcert. Firewall scoped to test client network and exact app port; never open management ports indiscriminately. Verify from separate domain client Invoke-WebRequest https://iis-auth.lab.example/ using actual chosen port. Certificate issue? Inspect Cert:\LocalMachine\My, binding thumbprint and client trust; do not disable certificate validation.

### 5.1 PowerShell HTTPS binding

On the separate approved TLS site, verify no conflicting binding exists, then create the intended SNI hostname binding and attach the exact CA-issued certificate (substitute real thumbprint and site):

```powershell
$tlsSite = 'HB-AuthSite'
$dnsName = 'iis-auth.lab.example'
$thumb = 'REPLACE_WITH_VALIDATED_THUMBPRINT'
$cert = Get-Item "Cert:\LocalMachine\My\$thumb" -ErrorAction Stop
$cert | Select-Object Subject,DnsNameList,NotAfter,HasPrivateKey,Thumbprint
# Proceed only if key, hostname, EKU and chain are valid and binding unused.
New-WebBinding -Name $tlsSite -Protocol https -IPAddress '*' -Port 443 -HostHeader $dnsName -SslFlags 1
$binding = Get-WebBinding -Name $tlsSite -Protocol https -Port 443 -HostHeader $dnsName
$binding.AddSslCertificate($thumb,'My')
netsh.exe http show sslcert
```

The example uses wildcard IP with SNI and exact hostname; verify prior bindings and use an approved specific IP if required. Test trust from actual domain client. Remove only newly created binding with matching details when finished; do not remove a shared certificate.

## 6. Authentication modes and authorization

**Windows authentication and authorization are separate.**

```mermaid
sequenceDiagram
    participant C as Domain client
    participant K as KDC
    participant H as IIS authentication
    participant A as Application and resource ACL
    C->>H: Request protected URL
    H-->>C: Negotiate challenge
    opt Kerberos chosen and no valid cached ticket
        C->>K: Request HTTP service ticket
        K-->>C: Service ticket
    end
    C->>H: Negotiate token
    H->>H: Validate Kerberos or configured NTLM
    H->>A: Authenticated identity
    A-->>C: Authorized response or access denied
```

| IIS feature | What it proves |
|---|---|
| Anonymous | No individual user authentication; uses chosen anonymous identity |
| Windows Authentication | Negotiates Kerberos/NTLM; domain integrated |
| Basic Authentication | Credentials encoded, not encrypted by Basic itself; require trusted TLS and explicit approval |
| Client certificate | TLS client identity mapping and authorization configured separately |
| Forms / cookies / application tokens | Application-level identity and session, not IIS Windows Auth |

Authentication decides identity; IIS URL Authorization/app logic and NTFS ACLs decide access. Kerberos authentication uses HTTP service principal name (SPN), DNS, clock, ticket and service identity; IIS kernel-mode authentication often uses machine credentials unless configured otherwise. An SPN for a custom hostname or custom pool/service identity must be assigned to the correct principal with correct kernel-mode/useAppPoolCredentials design. Inspect duplicate SPNs, never add one to random accounts or use unconstrained delegation. If talking to SQL/SMB as client identity, double-hop delegation is a separate approved constrained design, not solved by Windows Auth checkbox alone.

Optional lab: install Windows Authentication role feature on APP01, create a second site's binding/physical path and pool using unique names. Test via domain client, not localhost loopback hostname (loopback protection can alter behavior; don't disable it). Scope configuration to the named second site only.

```powershell
Install-WindowsFeature Web-Windows-Auth
# Replace with the second site created and bound using IIS Manager.
$authSite = 'HB-AuthSite'
Get-Website -Name $authSite
# Use GUI Authentication: disable Anonymous, enable Windows Authentication.
Set-WebConfigurationProperty -PSPath 'IIS:\' -Location $authSite -Filter 'system.webServer/security/authentication/anonymousAuthentication' -Name enabled -Value $false
Set-WebConfigurationProperty -PSPath 'IIS:\' -Location $authSite -Filter 'system.webServer/security/authentication/windowsAuthentication' -Name enabled -Value $true
Get-WebConfigurationProperty -PSPath 'IIS:\' -Location $authSite -Filter 'system.webServer/security/authentication/windowsAuthentication' -Name enabled
setspn -Q HTTP/iis-auth.lab.example
```

In IIS Manager inspect provider order (Negotiate then NTLM typically), advanced settings, identity and authorization rules. Configure dedicated authorized lab group for this site through URL Authorization feature/rules if installed, or approved app-level rules. For URL Authorization feature, install Web-Url-Auth if offered, add Allow rule for approved domain group and remove inherited Allow All Users only from intended site if permitted; inspect effective rules, not global config. NTFS grants content read for app pool/actual authorized identity as required by configured pipeline. A success with Windows Auth is not necessarily Kerberos: from test client klist, inspect HTTP service ticket and server security log for auth package; don't clear production tickets. Run from authorized and unauthorized lab identities:

```powershell
Invoke-WebRequest -Uri 'https://iis-auth.lab.example/index.html' -UseDefaultCredentials -UseBasicParsing
klist
```

Expected authorized user 200, unauthorized user denied by authz rule even if successfully authenticated; anonymous/no credentials challenge where appropriate. Log relevant user and status without capturing credentials. A challenge/401 can be normal intermediate Windows Auth response; final status matters. Do not advertise a live result without client evidence.

## 7. Logs and troubleshooting from bottom to top

```powershell
Get-Website | Select Name,Id,State,PhysicalPath
Get-WebBinding
Get-WebAppPoolState -Name $pool
& $appcmd list wp
netsh http show servicestate
Get-WinEvent -ListLog '*IIS*' -ErrorAction SilentlyContinue
Get-WinEvent -FilterHashtable @{LogName='System';StartTime=(Get-Date).AddHours(-1)} -ErrorAction SilentlyContinue |
    Where-Object ProviderName -match 'WAS|W3SVC|HTTP'
```

W3C per-site logs typically under C:\inetpub\logs\LogFiles\W3SVC<site-id>; verify configured path, format and fields via site Logging feature. W3C time typically UTC; capture sc-status, sc-substatus, sc-win32-status, time-taken, cs-uri-stem, c-ip and cs-username when applicable. HTTP.sys errors may appear in HTTPERR under system LogFiles\HTTPERR before IIS receives request. Failed Request Tracing (FREB) requires tracing feature and site rule (IIS Manager > Failed Request Tracing > enable on lab + add selected status rule); output can contain sensitive headers, limit trace scope/count and disable after evidence. Application logs depend on framework. Log file rollover (daily/hourly/max size/other configured mode) is separate from deletion: review per-site logging rollover, archive/copy protected logs, remove only archived files older than approved retention with path, age and exclusion checks, never clear active logs. See [Windows logging](../../logging/docs/logging.md) and [log lifecycle](../../logging/docs/log-lifecycle.md).

| Symptom | Evidence |
|---|---|
| TCP refused | Listener/binding/port and network firewall |
| TLS failure | Certificate name/trust/private key/SNI and binding |
| 401.1/401.2/401.3 | Authentication failure/configuration or resource ACL, refer to exact substatus |
| 403 | Authorization, directory browse, SSL requirements and substatus |
| 404 | URL handler, physical path, app/virtual dir, request filtering |
| 500 | App logs, detailed substatus/FREB (do not expose errors to remote clients) |
| 503 | Pool stopped, rapid-fail, queue/service state |
| Slow requests | W3C time-taken, worker CPU/memory, app/db dependencies and tracing |

### 7.1 Inspect a queued or slow request

```powershell
& $appcmd list requests "/apppool.name:$pool"
Get-Counter -ListSet '*Web Service*','*W3SVC*','*Process*' | Select-Object CounterSetName
Get-WebConfigurationProperty -PSPath 'IIS:\' -Location $site -Filter 'system.applicationHost/sites/siteDefaults/logFile' -Name period
```

AppCmd requests are transient and may reveal URLs: inspect only approved lab traffic. Use site Logging UI to confirm effective log directory, selected fields and rollover, since site-specific settings can override defaults. Observe 200 marker, 404 missing file, and 503 only while the isolated pool is intentionally stopped; restart and prove 200. Failed Request Tracing can show which module set a failure. Measure request latency and worker CPU separately; check HTTP.sys queue, app pool, database/DNS/SMB downstream before changing recycle thresholds.

## 8. Undo and acceptance

Preserve IIS configs, site logs and hashes of static content. Remove only HB-StaticSite and HB-StaticPool via IIS Manager or Stop-Website, Remove-Website -Name HB-StaticSite, Remove-WebAppPool -Name HB-StaticPool after confirming no other application uses pool. Remove unique content directory only after checking no site uses it. Remove second test site, pool, specific DNS/firewall rules and certificate binding if created, not unrelated certs. Do not uninstall role if used elsewhere. Do not restore global backup unless tested, approved and appropriate to entire host.

**Acceptance:** loopback HTTP 200; specific worker identity and content ACL confirmed; controlled recycle; HTTPS trust and authorized/denied domain accounts if optional feature implemented; logs correlate request. Live test pending.

References: [application pool identities](https://learn.microsoft.com/en-us/iis/manage/configuring-security/application-pool-identities) · [recycling settings](https://learn.microsoft.com/en-us/iis/configuration/system.applicationhost/applicationpools/add/recycling/) · [WebAdministration cmdlets](https://learn.microsoft.com/en-us/powershell/module/webadministration/).
