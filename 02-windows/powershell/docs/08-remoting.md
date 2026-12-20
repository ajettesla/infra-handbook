# 08 · Remote work, sessions and the second hop

> **Draft lab** · Windows 11 or Server 2022 · Run from the checkout root · Live test pending

On an authorized domain lab member prepare a scoped endpoint using the [WinRM lab](../../remote-management/docs/11-remote-management.md). Use a DNS name and the current domain identity. A persistent PowerShell session retains remote state. CIM [Common Information Model] sessions query managed objects. SSH remoting needs PowerShell 7 and its configured SSH subsystem.

## Lab

```powershell
$node = Read-Host 'Approved lab server FQDN'
Test-WSMan $node
$s = New-PSSession -ComputerName $node -Authentication Kerberos -ErrorAction Stop
try {
    Invoke-Command -Session $s -ScriptBlock { hostname.exe; whoami.exe }
    $job = Invoke-Command -Session $s -AsJob -ScriptBlock { Get-Service W32Time }
    $job | Wait-Job -Timeout 30 | Receive-Job
    $job | Select-Object State
} finally { Remove-PSSession $s }
$c = New-CimSession -ComputerName $node
try { Get-CimInstance Win32_OperatingSystem -CimSession $c | Select-Object Caption,LastBootUpTime }
finally { Remove-CimSession $c }
```

## Read the result and recover

A successful WSMan response establishes transport only. Compare remote identity, endpoint permissions and returned serialized objects. A job still Running after the timeout needs inspection before cleanup. Limit concurrent multi-host jobs using -ThrottleLimit.

A remote process may be unable to access a third server because the original credentials were not delegated. Prefer collecting locally and transferring through the authorized caller. Avoid wildcard TrustedHosts, embedded credentials and unrestricted delegation. If SSH is approved, compare `New-PSSession -HostName $node -UserName $account` and verify its host key.

## Reference

[Technical documentation](https://learn.microsoft.com/en-us/powershell/scripting/learn/remoting/ps-remoting-second-hop)

[Course index](00-index.md) · [07 · Inventory local access and resources](07-local.md) · [09 · Parse Windows events by field name](09-events.md)
