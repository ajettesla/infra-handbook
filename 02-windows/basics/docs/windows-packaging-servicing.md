# Windows servicing, software installation, MSI, MSIX and automation

**Chapter 01 · Further study 01.02 — Installation and Windows basics**

[Main lesson](01-server-basics.md) · [Course map](../../overview/docs/overview-complete.md#reading-order) · [← Previous further study](windows-deployment.md)

**Implementation project** · Windows Server 2022/2025 and supported Windows client (MSIX feature availability varies) · approved signed lab packages only · live test pending

Read [deployment and Sysprep](windows-deployment.md). An OS update, optional feature, application installer and provisioned app package are different objects with different lifecycle owners. Do not use one command to uninstall all types.

## 1. Component servicing architecture

**OS component servicing pipeline.**

```mermaid
flowchart TD
    A["Approved Windows Update or signed local package"] --> S["Servicing stack and CBS"]
    S --> C["Component store, manifests and catalogs"]
    C --> P["Applicable components and versions"]
    P --> I["Windows files, optional features and roles"]
    S --> R{"Pending reboot?"}
    R -->|Yes| M["Approved maintenance restart"]
    R -->|No| V["Verify installed package state"]
    M --> V
    S --> L["CBS, DISM and update logs"]
```

WinSxS is the component store, not simply redundant junk; apparent folder size may count hard links. Do not delete it manually. Servicing stack coordinates package state, dependencies and rollback. Quality/cumulative updates, servicing stack, feature upgrades, optional features, drivers and language packs have different applicability. Windows Update Agent detects/downloads/installs through defined update policy; WSUS (on premises) can control approval/distribution where supported, with version/deprecation considerations. Windows Server Desktop Experience vs Core, installed edition/build and language matter. An MSU/CAB for another build may be rejected.

```powershell
Get-ComputerInfo | Select WindowsProductName,OsBuildNumber,WindowsVersion
Get-WindowsPackage -Online | Select PackageName,PackageState,ReleaseType
Get-HotFix | Sort-Object InstalledOn -Descending | Select-Object -First 10
Get-WindowsOptionalFeature -Online | Select FeatureName,State
Get-WindowsCapability -Online | Select Name,State
Get-WindowsFeature | Select Name,InstallState
```

Get-HotFix is not exhaustive package inventory. ServerManager role features (Get/Install/Uninstall-WindowsFeature) differ from DISM optional feature/capability commands; use exact discovered name. Run on applicable OS. For approved role offline payload, use matching sources, not random copied DLLs.

## 2. Health and servicing logs

```cmd
DISM /Online /Cleanup-Image /CheckHealth
DISM /Online /Cleanup-Image /ScanHealth
```

CheckHealth detects recorded corruption; ScanHealth scans. For approved repair after backup and source checks:

```cmd
DISM /Online /Cleanup-Image /RestoreHealth
sfc /scannow
```

DISM repairs component store using configured source (may contact Windows Update unless specified); SFC verifies/repairs protected system files using component store. For offline/isolated repair use approved matching image source, index and documented /Source:wim:path:index /LimitAccess; not any ISO. Inspect %windir%\Logs\DISM\dism.log, %windir%\Logs\CBS\CBS.log, WindowsUpdateClient Operational log and setup logs. Pending reboot can be indicated by package state and update workflow; registry heuristics alone not authoritative. Do not reboot productive server without approved maintenance. Avoid ResetBase cleanup because it can remove ability to uninstall existing updates; never delete WinSxS or forcibly clear servicing pending XML as routine repair.

```powershell
Get-WinEvent -LogName 'Microsoft-Windows-WindowsUpdateClient/Operational' -MaxEvents 20 -ErrorAction SilentlyContinue
Get-WinEvent -LogName Setup -MaxEvents 20 -ErrorAction SilentlyContinue
Get-Command Get-WindowsUpdateLog -ErrorAction SilentlyContinue
```

When supported Get-WindowsUpdateLog reconstructs readable logs from ETL; use approved local evidence destination. For update deployment approve specific KB applicable to build, test on canary and monitor install/reboot/application health; do not download packages from untrusted sources.

## 3. Offline servicing lab (copy of WIM)

On technician VM with sufficient disk and compatible DISM/ADK tools, create C:\LabServicing (unused), copy official D:\sources\install.wim to C:\LabServicing\working.wim, ensure writable copy, inspect indexes. Mount one explicitly selected index into empty folder. Preserve baseline WIM and hash. Do not edit install media in place.

```powershell
New-Item -ItemType Directory -Path C:\LabServicing -ErrorAction Stop
Copy-Item D:\sources\install.wim C:\LabServicing\working.wim
attrib -R C:\LabServicing\working.wim
New-Item -ItemType Directory C:\LabServicing\Mount | Out-Null
Get-FileHash C:\LabServicing\working.wim
dism /Get-WimInfo /WimFile:C:\LabServicing\working.wim
```

After selecting approved index, example index 1 only:

```cmd
dism /Mount-Image /ImageFile:C:\LabServicing\working.wim /Index:1 /MountDir:C:\LabServicing\Mount
dism /Image:C:\LabServicing\Mount /Get-Packages
dism /Image:C:\LabServicing\Mount /Get-Features
```

Choose one official signed CAB/MSU known applicable to image, verify package source, architecture, prerequisite and servicing order. Example only after replacing path with actual approved package:

```cmd
dism /Image:C:\LabServicing\Mount /Add-Package /PackagePath:C:\LabServicing\approved.cab
dism /Image:C:\LabServicing\Mount /Get-Packages
```

To inject a specific matching signed driver, dism /Image:C:\LabServicing\Mount /Add-Driver /Driver:C:\LabServicing\approved.inf; don't use /ForceUnsigned or indiscriminate /Recurse. Optional feature enable via discovered feature name and matching source. On success review mounted state and logs, unmount /Commit. On failed/unwanted change unmount /Discard (alternative, not both). Close explorers/shells using mount directory.

```cmd
dism /Unmount-Image /MountDir:C:\LabServicing\Mount /Commit
dism /Get-MountedImageInfo
```

Then hash final WIM, deploy to disposable VM per deployment chapter, verify installed package/build/features and reboot. Pending state may complete at first boot. Do not promise servicing success solely on DISM exit code. For stuck mount inspect existing mounted images and use supported repair/unmount procedure; never delete mounted image directories or cleanup unrelated mounts. PowerShell equivalents Mount-WindowsImage, Get-WindowsPackage -Path, Add-WindowsPackage -Path -PackagePath, Dismount-WindowsImage -Save/-Discard; use Get-Help for actual version.

## 4. Windows Installer (MSI) architecture

**MSI installation and validation workflow.**

```mermaid
flowchart TD
    A["Verified MSI package and supported transform"] --> I["Windows Installer engine"]
    I --> E["Product, feature and component database"]
    E --> C["Installation sequence and approved actions"]
    C --> R{"Exit result?"}
    R -->|0| V["Verify product, version and function"]
    R -->|3010| B["Schedule required reboot"]
    B --> V
    R -->|Error| L["Preserve verbose log and assess rollback"]
    C --> M["Files, registry and service changes"]
```

MSI is structured installer database: ProductCode identifies product, UpgradeCode relates product versions, PackageCode identifies package revision. Features contain components with key paths; component rules enable repair/reference counting. Installation sequences include UI and execute, custom actions may run with varying identity. Windows Installer service (msiserver) participates in privileged install; demand-start is normal. Per-user and per-machine context matter; 32/64-bit registry views and app data differ. MST transform modifies installer database view; MSP patch applies supported patch. Vendor EXE may bundle MSI or be distinct, use its documented switches, not arbitrary /silent.

Do not edit MSI tables or run elevated untrusted custom actions. Use signed vendor package, known license, SHA256, reviewed origin. Check whether current version exists and supported upgrade path. Do not query Win32_Product for routine inventory because it can trigger Windows Installer consistency checks/repair. Instead inspect uninstall registry entries and vendor inventory.

```powershell
$roots = @(
 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*'
 'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*'
 'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*'
)
Get-ItemProperty $roots -ErrorAction SilentlyContinue |
    Where-Object DisplayName |
    Select DisplayName,DisplayVersion,Publisher,PSChildName,WindowsInstaller,UninstallString
Get-Service msiserver
```

HKCU only current user; per-machine views and other profiles need proper inventory scope and permissions. Do not execute arbitrary UninstallString read from registry. Determine exact product code from verified vendor MSI/inventory.

## 5. MSI project: install, observe, uninstall

Use a known harmless organization-approved signed MSI for a training app, no existing product, disposable VM. Copy to C:\LabPackages\approved.msi; verify digest and signature with vendor hash. Create directory C:\LabPackages (unused) and logs. Choose interactive install first if installer unfamiliar; /qn emits no UI, /norestart avoids automatic restart (may return reboot required), logging essential. Command Prompt elevated:

```cmd
msiexec.exe /i "C:\LabPackages\approved.msi" /l*v "C:\LabPackages\install.log"
```

For approved automation, do not install twice just to try switches. Example PowerShell replacement for interactive command:

```powershell
$msi = 'C:\LabPackages\approved.msi'
Get-FileHash -LiteralPath $msi -Algorithm SHA256
Get-AuthenticodeSignature -FilePath $msi | Select Status,SignerCertificate
$arg = '/i "C:\LabPackages\approved.msi" /qn /norestart /l*v "C:\LabPackages\install.log"'
$p = Start-Process msiexec.exe -ArgumentList $arg -Wait -PassThru
switch ($p.ExitCode) {
  0    { 'Installer reported success; verify product' }
  3010 { 'Success; reboot required, schedule maintenance' }
  1641 { 'Installer initiated reboot; inspect policy and resulting state' }
  1618 { throw 'Another MSI operation active; coordinate rather than kill it' }
  default { throw "MSI failed: $($p.ExitCode); review install.log" }
}
```

Do not run if signature/source/approval fails; the display isn't an approval mechanism. Installer logs may expose properties or paths; protect them. Public properties such as ALLUSERS or INSTALLDIR only if vendor supports; custom actions/transform and install context influence behavior. Apply verified MST using msiexec /i package.msi TRANSFORMS=approved.mst /l*v log, documented quoting and precedence; never include passwords as properties. Repair /f and patch /p are supported only with correct product/package and vendor guidance. Verify installed version, service/files/app launch and registry scope. Event Viewer > Application filter MsiInstaller:

```powershell
Get-WinEvent -FilterHashtable @{LogName='Application';ProviderName='MsiInstaller'} -MaxEvents 20 -ErrorAction SilentlyContinue
Select-String -Path C:\LabPackages\install.log -Pattern 'Return value 3' -Context 4,3
```

Return value 3 indicates failure context, read preceding entries, not universal root cause. Exit codes 1603 fatal generic, 1618 ongoing install, 1605 product not installed in applicable context, 3010 reboot needed; handle explicitly. Never blindly retry fatal install. Uninstall only verified lab ProductCode GUID using msiexec /x {actual-product-code} /qn /norestart /l*v C:\LabPackages\uninstall.log; verify exit/registry/app state and data preservation. If vendor uninstall requires different process use that. MSI rollback during failed transaction doesn't guarantee undo of every custom action/data.

## 6. MSIX architecture and scope

**MSIX registration and offline provisioning are different scopes.**

```mermaid
flowchart TD
    P["Signed MSIX plus dependencies"] --> T{"Installation scope"}
    T -->|Current user| A["Add-AppxPackage"]
    A --> R["Registered package for that user"]
    T -->|Image provisioning| O["Add-AppxProvisionedPackage"]
    O --> I["Provisioned package in Windows image"]
    I --> L["Eligible new user logs on"]
    L --> N["New user registration"]
    R --> V["Verify actual app launch"]
    N --> V
```

MSIX is signed declarative package with manifest, identity (Name, Publisher, Version, Architecture, ResourceId), package family/full name and dependencies. Windows handles deployment and registration. Packaged apps may use container/virtualized filesystem/registry behavior depending application model; not every app runs in an AppContainer. It does not automatically make arbitrary Win32 apps portable or compatible. Appx/MSIX cmdlets and sideload support vary server/client edition/build; check before using. App Installer, trusted signing cert, dependency architecture/version/license and OS policy must align. No global weakening of certificate or sideload policy.

| Command family | Scope |
|---|---|
| Add-AppxPackage | Registers/installs for current user |
| Get-AppxPackage | Current user by default; -AllUsers requires rights |
| Remove-AppxPackage | Remove specific registered app in target user scope |
| Add-AppxProvisionedPackage -Online/-Path | Provision image for applicable future users, not equivalent to current-user registration |
| Get-AppxProvisionedPackage | Inventory image provisioning |
| Remove-AppxProvisionedPackage | Removes provisioning for future registrations; existing user installs may remain |

On supported lab Windows client or server app-capable edition:

```powershell
Get-Command Add-AppxPackage,Get-AppxProvisionedPackage -ErrorAction SilentlyContinue
Get-AppxPackage | Select Name,PackageFullName,PackageFamilyName,Version,Publisher
Get-AppxProvisionedPackage -Online | Select DisplayName,PackageName
Get-WinEvent -ListLog '*AppXDeployment*' -ErrorAction SilentlyContinue
```

Install approved signed training MSIX only for test account. Inspect signature and required dependency packages; use vendor-approved dependencies; do not import unknown root CAs or alter organization trust. Confirm actual package Name before test. If support/policy blocks, record and use compatible lab OS.

```powershell
Get-AuthenticodeSignature -FilePath C:\LabPackages\approved.msix |
    Select Status,SignerCertificate
Add-AppxPackage -Path C:\LabPackages\approved.msix
# Replace with exact manifest Name (not wildcard):
$name = 'Vendor.HandbookTraining'
Get-AppxPackage -Name $name | Select Name,PackageFullName,Version,Status
```

If dependency required, documented Add-AppxPackage -DependencyPath paths after verifying exact signed packages. Launch from intended user session; verify package info and actual application. For error with activity ID, Get-AppPackageLog -ActivityID actual-guid if available, inspect AppXDeploymentServer Operational logs. Test optional provisioning only on separate approved fresh image or VM, using Add-AppxProvisionedPackage -Online -PackagePath actual.msix with required DependencyPackagePath and license parameters appropriate to vendor; -SkipLicense is allowed only where explicitly supported by package/license. Confirm new user's registration after logon; current user registration is separate. Remove only exact lab package full-name after confirming user scope; no Get-AppxPackage -AllUsers | Remove-AppxPackage. Provisioning removal only exact lab package if intentionally added, check new and existing user states.

## 7. Enterprise deployment and repeatability

A script should do detect -> validate -> install only if needed -> capture exit -> verify independent functional result -> schedule reboot -> report -> rollback. Detection can be exact MSI product/version, package family/full name, file hash or vendor service plus app health; avoid relying on presence of a directory alone. Use approved write paths, log identity/time/version/hash, structured error handling. In AD environments Group Policy Software Installation can deploy supported MSI from network UNC with computer/user permissions; startup scripts/scheduled tasks run under different identities, network paths and working directory. Do not store plaintext installer secrets. Use package trust and controlled share ACLs; never deploy an arbitrary command across all systems. See [advanced Group Policy](../../active-directory/docs/group-policy-advanced.md) and [DSC](../../powershell/docs/dsc.md).

## 8. Rollback and verify

For servicing, determine whether specific update is uninstallable/supported via settings, DISM or vendor procedure; cumulative updates and servicing stack may not be individually removable; restore known good image/backup if required. For application, preserve data, uninstall exact product in correct context, restore approved previous package using vendor upgrade/downgrade instructions. For MSIX remove only lab registration/provisioning. Do not blanket-delete registry or WindowsApps directory. Keep rollback evidence and original installer hashes; remove dedicated working WIM and log folder only after evidence preserved and no mounts active.

**Acceptance:** health inventory captured; offline copy serviced and booted if applicable; exact approved MSI install/exit/log/version/uninstall verified; MSIX separate user and provisioning behavior tested when supported. All live tests pending.

References: [DISM module](https://learn.microsoft.com/en-us/powershell/module/dism/) · [service a Windows image](https://learn.microsoft.com/en-us/windows-hardware/manufacture/desktop/service-a-windows-image-using-dism) · [msiexec](https://learn.microsoft.com/en-us/windows-server/administration/windows-commands/msiexec) · [Add-AppxPackage](https://learn.microsoft.com/en-us/powershell/module/appx/add-appxpackage).
