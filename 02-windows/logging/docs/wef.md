# Forward Windows events to a collector

**How-to** · Advanced · Server 2022 lab  
[Course home](README.md) · [Lab status](README.md#test-status) · [Glossary](glossary.md)

Windows Event Forwarding (WEF) delivers selected records. Windows Event Collector (WEC) receives them without changing the source audit policy.

## Prerequisites

Use a trusted lab domain with source permission, WEC01, an authorized subscription administrator and working name resolution. Begin with one intended computer.

Record the [starting settings](01-log-types.md) before any change. Use only your own isolated lab. Follow the domain policy owner for managed computers.

## Steps

1. Use [the domain setup](../../collection/docs/16-sysmon-and-forwarding.md) for WinRM, domain trust and limited reader permissions. On WEC01 run `wecutil.exe qc` for initial setup. Create **source computer initiated** subscriptions LabDC and LabADFS in Event Viewer → Subscriptions. Give each only the appropriate computer group and set Forwarded Events as destination.
2. Under Select Events → XML → Edit query manually paste the [DC QueryList](https://github.com/ajettesla/infra-handbook/blob/main/02-windows/logging/config/wef-dc.xml) or [AD FS QueryList](https://github.com/ajettesla/infra-handbook/blob/main/02-windows/logging/config/wef-adfs.xml). These files contain selectors only. The DC list intentionally omits broad 4662 reads. The federation list selects 1200–1207 in Security and critical, error and warning records from AD FS/Admin. Add 1210 explicitly to the Security clause if needed.
3. Set **Computer Configuration → Policies → Administrative Templates → Windows Components → Event Forwarding → Configure target Subscription Manager** on the source computer group. For a trusted Kerberos lab use `Server=http://WEC01.lab.example:5985/wsman/SubscriptionManager/WEC,Refresh=60`. Limit the listener and firewall to intended hosts. Follow the separate certificate and HTTPS configuration for other trust boundaries.
4. On each source check NETWORK SERVICE's effective read access to the selected log, leaving existing rights in place. On a DC consider the domain-wide scope of built-in groups. Use a scoped change authorized for the source, never broad administrative rights. A successful administrative query does not establish agent access.
5. Refresh computer policy, check activation and then repeat the lab change. Inspect forwarding and collector channels discovered below. The refresh interval controls subscription checks. Delivery can take longer.

```powershell
# On a source
gpupdate.exe /target:computer
Get-WinEvent -ListLog '*Forward*' -Force | Select-Object LogName,IsEnabled,RecordCount
$xml = Get-Content '.\02-windows\logging\config\wef-dc.xml' -Raw
Get-WinEvent -FilterXml ([xml]$xml) -MaxEvents 5
# On WEC01
wecutil.exe es
wecutil.exe gs LabDC
wecutil.exe gr LabDC
wecutil.exe gr LabADFS
Get-WinEvent -ListLog '*EventCollector*' -Force
Get-WinEvent -FilterHashtable @{
    LogName='ForwardedEvents'
    Id=5136,1203
    StartTime=(Get-Date).AddMinutes(-20)
} | Select-Object TimeCreated,MachineName,ProviderName,Id,RecordId
```

Run the local filter with the matching role's filename. On the collector compare `.ToXml()` for the same marker and original computer. A local hit outside the subscription is expected to stay local. A source absent from runtime status needs enrollment or transport checks before downstream work.

## What you should see

The subscription appears in `wecutil.exe es`. Runtime status identifies the expected source. A selected fresh event appears in ForwardedEvents with its original computer.

## If it goes wrong

Separate enrollment, read permission and event selection. For example, the DC sample deliberately omits 4662. Confirm the event locally before widening a subscription.

## Restore and verify

Remove only the temporary subscription assignment and lab subscription. Verify the normal source and collector status and remove trial rights through their owner.

## References

[Microsoft Windows Event Forwarding](https://learn.microsoft.com/en-us/windows/security/operating-system-security/device-management/use-windows-event-forwarding-to-assist-in-intrusion-detection) · [Delivery checks](../../collection/docs/18-collection-quality.md)

---

**Next** · [5.3 · Read events and files with Bindplane](bindplane.md)
