# IIS access logs and request tracing

**How-to** · Advanced · Server 2022 lab  
[Course home](README.md) · [Lab status](README.md#test-status) · [Glossary](glossary.md)

A web request can fail without generating a useful Security event. Compare the site access file and a targeted failure trace.

## Prerequisites

Use WEB01 with a permitted test site, IIS Manager and local web administration rights.

Record the [starting settings](01-log-types.md) before any change. Use only your own isolated lab. Follow the domain policy owner for managed computers.

## Steps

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

## What you should see

A successful request and a missing test path should produce the corresponding status, site, URI and time when selected. The narrow failure rule should capture only the matching request.

## If it goes wrong

If a record is absent, check the site ID, log flush delay, selected fields, proxy and real log folder. A reverse proxy may have answered without contacting IIS.

## Restore and verify

Stop the test failure rule. Restore earlier fields and site logging choices. Confirm normal requests still reach the intended file.

## References

- [IIS logging](https://learn.microsoft.com/en-us/iis/manage/provisioning-and-managing-iis/configure-logging-in-iis) and [failed request tracing](https://learn.microsoft.com/en-us/troubleshoot/developer/webapps/iis/health-diagnostic-performance/troubleshoot-failed-requests-using-tracing-in-iis-85)

---

**Next** · [6.23 · Defender Antivirus activity](defender.md)
