# Firewall decisions and changes

**How-to** · Advanced · Server 2022 lab  
[Course home](README.md) · [Lab status](README.md#test-status) · [Glossary](glossary.md)

A firewall file records traffic. Security auditing can also record filtering decisions and changes to rules.

## Prerequisites

Use a member with a known active profile and console access. Record the profile settings and initial audit flags. Full success logging can be expensive.

Record the [starting settings](01-log-types.md) before any change. Use only your own isolated lab. Follow the domain policy owner for managed computers.

## Steps

In the active profile in `wf.msc` → Properties → Logging → Customize, set a bounded path writable by the firewall service. Log dropped packets. Enable successful connections only after measuring volume. Windows Filtering Platform Security auditing is independent of pfirewall.log. Use **Object Access → Filtering Platform Connection** and **Filtering Platform Packet Drop**, plus **Policy Change → MPSSVC Rule-Level Policy Change**.

```powershell
Get-NetConnectionProfile
Get-NetFirewallProfile | Select-Object Name,Enabled,LogFileName,LogMaxSizeKilobytes,LogAllowed,LogBlocked
Set-NetFirewallProfile -Profile Domain -LogBlocked True -LogMaxSizeKilobytes 16384 -WhatIf
auditpol.exe /set /subcategory:"Filtering Platform Connection" /success:enable /failure:enable
auditpol.exe /set /subcategory:"Filtering Platform Packet Drop" /failure:enable
auditpol.exe /set /subcategory:"MPSSVC Rule-Level Policy Change" /success:enable
```

Apply the profile command without WhatIf only on the intended Domain profile with an approved size. Verify effective settings. Compare 5156 allowed, 5157 blocked, 5152 packet dropped and 4946/4947/4948 local rule added/modified/deleted. A GPO refresh can use different records. Match application, direction, addresses, ports, protocol and original time. Read the text file's #Fields header before parsing. Stop high-volume trials and return the profile, audit settings and test channel states to their prior values.

## What you should see

Compare one approved connection with a previous denied attempt. Check direction, profile, addresses, ports, process and decision. A firewall file line and 5156 come from separate settings.

## If it goes wrong

Check the active profile, file write rights and whether a domain policy controls it. A packet drop and a blocked connection may use different IDs.

## Restore and verify

Restore only the logging path, size, profile logging choices and temporary audit flags that you changed. Recheck the active profile and normal connectivity.

## References

[Firewall profile](https://learn.microsoft.com/en-us/powershell/module/netsecurity/set-netfirewallprofile) · [Traffic volume](volume.md)

---

**Next** · [6.14 · Registry value auditing](16-registry-files.md)
