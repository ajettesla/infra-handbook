# Trace a service from configuration to events

[Execution context](../../powershell/docs/13-execution-context.md)

> **Draft lab** · Windows Server 2022 · Live test pending

A service has a configuration, a logon identity and possibly a running process. LocalSystem has broad local rights. NetworkService has limited local rights and presents the computer account to remote services. LocalService normally presents anonymous credentials remotely. A gMSA [managed domain service account with an automatically maintained password] is useful when an application needs its own domain identity.

Use a disposable installed service for changes. This example only reads Windows Time. Check service management rights, the executable's file permissions and access to dependent resources separately.

## Lab

```powershell
$s = Get-CimInstance Win32_Service -Filter "Name='W32Time'"
$s | Select-Object Name,State,StartMode,StartName,ProcessId
if ($s.ProcessId) { Get-Process -Id $s.ProcessId }
sc.exe qc W32Time
sc.exe qfailure W32Time
Get-WinEvent -FilterHashtable @{LogName='System';ProviderName='Service Control Manager';StartTime=(Get-Date).AddDays(-1)} -MaxEvents 30 |
    Select-Object TimeCreated,Id,LevelDisplayName
```

## Read the result and recover

Compare the configured binary with the actual process. Shared hosts can run several services. On a lab application, record startup mode, dependencies and recovery settings, then restart only that application through services.msc. Confirm the dependent endpoint works. Check 7036 state changes where emitted, 7040 startup changes and 7045 installations. Security 4697 requires the applicable audit policy. A missing logon right or dependency can stop startup even when the binary exists. Restore the previous settings and confirm the original state.

## Reference

[Technical documentation](https://learn.microsoft.com/en-us/windows/win32/services/service-user-accounts)

[Category index](../../overview/docs/00-index.md)
