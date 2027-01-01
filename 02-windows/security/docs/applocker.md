# AppLocker: executable, script, installer and packaged app policy

**Chapter 19 · Further study 19.05**

[Main book](security-complete.md) · [Previous → Firewall](firewall-wfp.md) · [Next → App Control](app-control-code-integrity.md)

> Isolated Windows client or server. Verify edition, build and servicing support. Live validation pending. Read [accounts](../../accounts/docs/accounts-complete.md), [Group Policy](../../active-directory/docs/group-policy.md) and [PowerShell](../../powershell/docs/powershell-complete.md).

## 1. Where the decision takes place

AppLocker defines allowed or denied code for selected users and groups. Application Identity (AppIDSvc) participates in determining application identity and enforcement. Rule collections cover executable, Windows Installer, script, packaged apps and optional DLL rules. It is not antivirus and is not a complete system-wide code integrity boundary. App Control for Business is a separate technology (next lesson).

```mermaid
flowchart TD
    A["Application launch request + user SID"] --> I["Application identity"]
    I --> C["Applicable collection: EXE / Script / MSI / DLL / Packaged"]
    C --> R["Publisher, path, or hash + exceptions"]
    R --> D{"Allow or deny?"}
    D --> M{"Audit-only or enforced?"}
    M --> E["Allow with audit evidence"]
    M --> B["Enforce decision + event"]
```

| Rule type | Appropriate use | Limitation |
|---|---|---|
| Publisher | Signed software; publisher/product/file/version conditions | Need trustworthy signing and bounded identity |
| Path | Administrator-controlled directories | Unsafe if an unprivileged user can write there |
| File hash | Specific reviewed file bytes | Every update changes hash |
| Exceptions | Narrow a rule's match | Must check resulting effective set |

When a collection has rules, files that match no allow generally fail under enforcement; explicit deny overrides allow. An empty collection is not a blanket block. Audit mode reports what would be blocked without intentionally blocking. A default rule allowing all files below a Windows directory is not a substitute for reviewing directory ACLs. DLL rules can add evaluation overhead.

## 2. Inspect before designing

```powershell
Get-Service AppIDSvc
Get-Command -Module AppLocker
Get-AppLockerPolicy -Local -Xml
Get-AppLockerPolicy -Effective -Xml
Get-AppLockerFileInformation -Path "$env:windir\System32\notepad.exe"
gpresult /h "$env:TEMP\HB19-gpresult.html"
```

The effective AppLocker policy queried by these cmdlets is not a report of App Control policies or all MDM/CSP policies. Treat the XML and policy report as sensitive inventory [list of system configuration]. Compare local vs effective and the source GPO. The engine needs supported host/service configuration; do not infer enforcement from the existence of XML.

## 3. Build and test a policy before enforcement

1. Snapshot disposable lab VM and use a console plus second administrator session.
2. Open secpol.msc > Application Control Policies > AppLocker, or GPMC > Computer Configuration > Policies > Windows Settings > Security Settings > Application Control Policies > AppLocker for a test OU.
3. In AppLocker Properties configure the executable collection to **Audit only**. Leave unrelated collections unchanged. Use the Application Identity service configuration in your dedicated pilot GPO if needed.
4. In Executable Rules create default rules as an initial lab starting point; review all paths and administrator rules. Add a narrow publisher allow for a reviewed signed application or a hash rule for a known lab file. Do not import unexplained third-party allow lists.
5. Export the reviewed policy XML using Export Policy, preferably to an approved lab folder. Test against a normal lab account. Use audit mode and observe regular workloads, including updates, installers, scheduled tasks and services. Compare the effective policy after GP update/restart as appropriate.

```powershell
# Replace with your reviewed exported policy and real test user.
$xml = 'C:\HB19\AppLocker-Audit.xml'
$paths = @("$env:windir\System32\notepad.exe", 'C:\HB19\Review\sample.exe')
$paths = $paths | Where-Object { Test-Path -LiteralPath $_ }
Test-AppLockerPolicy -XmlPolicy $xml -Path $paths -User 'LAB\Priya'
```

New-AppLockerPolicy can generate a proposed rule set from reviewed file information; Get-AppLockerFileInformation -Directory PATH -Recurse -FileType Exe can inventory a controlled directory. Set-AppLockerPolicy -XmlPolicy PATH applies a policy to the local machine unless a supported GPO target is specified; -Merge changes how rule sets are combined. Do not use it on an existing production policy without export, approved change, review and rollback. Offline Test-AppLockerPolicy is not live execution and doesn't reproduce every nested runtime decision.

Only after approval and a successful audit pilot, decide on enforcement per collection. This lab stops at audit. Restore the isolated snapshot or remove only the newly created lab GPO after verifying the second admin session.

## 4. Investigate application decisions

```powershell
Get-WinEvent -ListLog '*AppLocker*' | Select-Object LogName,IsEnabled
Get-WinEvent -FilterHashtable @{
    LogName='Microsoft-Windows-AppLocker/EXE and DLL'
    Id=8002,8003,8004
    StartTime=(Get-Date).AddHours(-1)
} -MaxEvents 30
```

| Event | Collection and result |
|---|---|
| 8002 | EXE/DLL allowed |
| 8003 | EXE/DLL would have been blocked (audit) |
| 8004 | EXE/DLL prevented |
| 8005 | MSI/script allowed |
| 8006 | MSI/script would have been prevented (audit) |
| 8007 | MSI/script prevented |

Read event XML for file path, user and rule details when available. Packaged apps have separate execution/deployment channels. Application-control events 8028/8029 can also appear in MSI and Script for App Control; identify provider and policy type rather than treating everything in AppLocker channels as AppLocker.

A block proves a policy decision, not malicious content. An allow proves this specific policy decision, not absence of a later antivirus or access-control block. No event? Check collection, audit/enforcement mode, policy application, channel, service, account scope and whether the code actually launched.

**References:** [AppLocker overview](https://learn.microsoft.com/en-us/windows/security/application-security/application-control/app-control-for-business/applocker/applocker-overview) · [Test policy](https://learn.microsoft.com/en-us/windows/security/application-security/application-control/app-control-for-business/applocker/test-an-applocker-policy-by-using-test-applockerpolicy) · [Events](https://learn.microsoft.com/en-us/windows/security/application-security/application-control/app-control-for-business/applocker/using-event-viewer-with-applocker).
