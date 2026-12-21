# AppLocker and App Control decisions

**How-to** · Advanced · Server 2022 lab  
[Course home](README.md) · [Lab status](README.md#test-status) · [Glossary](glossary.md)

A program can run even when an audit-only rule says it would be blocked. Compare the configured mode with the actual action.

## Prerequisites

Use an application-control lab host with existing approved policies. Do not replace production enforcement.

Prepare the private `$out` folder and [save the original settings](01-log-types.md) in the same session. Use an isolated test environment.

## Steps

| Component | Enable or inspect | Exercise and interpretation |
|---|---|---|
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

## What you should see

For a permitted test, compare the policy, file, user and signing data. Code Integrity 3076 indicates an audit decision and 3077 an enforced block.

## If it goes wrong

Verify the actual policy version, event family and file type. Confirm whether the host received policy and any required restart occurred.

## Restore and verify

Return the pilot policy through the same management tool. Verify the original enforcement state. Preserve the policy export under restricted access.

## References

- [Defender Antivirus events](https://learn.microsoft.com/en-us/defender-endpoint/troubleshoot-microsoft-defender-antivirus), [AppLocker logs](https://learn.microsoft.com/en-us/windows/security/application-security/application-control/app-control-for-business/applocker/using-event-viewer-with-applocker), [App Control event IDs](https://learn.microsoft.com/en-us/windows/security/application-security/application-control/windows-defender-application-control/operations/event-id-explanations)

---

**Next** · [6.25 · BitLocker protection history](bitlocker.md)
