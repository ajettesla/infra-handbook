# Windows servicing, software installation, MSI, MSIX and automation

**Chapter 01 · Further study 01.02 — Installation and Windows basics**

[Main lesson](01-server-basics.md) · [Course map](../../overview/docs/overview-complete.md#reading-order) · [← Previous further study](windows-deployment.md) · [02 Windows internals →](../../internals/docs/internals-complete.md)

For hands-on command practice, see [Chapter 03 — terminal package management](../../powershell/docs/powershell-complete.md#111-manage-software-and-powershell-packages).

**Implementation project** · Windows Server 2022/2025 and supported Windows client (MSIX feature availability varies) · approved signed lab packages only · expanded depth review 28 December 2026 · live test pending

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
# Server only (ServerManager module):
# Get-WindowsFeature | Select Name,InstallState
```

Get-HotFix is not exhaustive package inventory. ServerManager role features (Get/Install/Uninstall-WindowsFeature) differ from DISM optional feature/capability commands; use exact discovered name. Run on applicable OS. For approved role offline payload, use matching sources, not random copied DLLs.

### 1.1 Components, packages, features, capabilities and applications

One update may contain multiple packages, and each package may describe many components. A component is a servicing unit of Windows files, Registry data and manifests. A package groups and describes applicable components/dependencies for the servicing system. A feature enables an OS function; a capability is a higher-level on-demand package family with dependencies and possible language variants. A role is a workload grouping presented by Server Manager. An MSI or MSIX application belongs to a different installer engine.

| Object | Identity / state | Inspection |
|---|---|---|
| Component | Component identity, architecture, version and manifest | CBS diagnostics / DISM store analysis |
| Servicing package | Complete package identity, release type and state | `Get-WindowsPackage -Online` |
| Optional feature | Exact feature name and enabled/disabled/payload state | `Get-WindowsOptionalFeature -Online` |
| Capability | Capability name/version and Installed/NotPresent | `Get-WindowsCapability -Online` |
| Server role/feature | ServerManager identifier and InstallState | `Get-WindowsFeature` (Server) |
| Driver package | INF name, publisher, class, version | `pnputil /enum-drivers` and driver module |
| MSI product | ProductCode, context, version and component state | Installer APIs / approved inventory |
| MSIX package | PackageFullName and user registration | `Get-AppxPackage` |

A KB article number is not necessarily a full package identity. An update may supersede an older update, apply only to a narrow build or require restart to reach its final state. A package listed as staged is not necessarily active in the running OS.

### 1.2 The Windows component store

The servicing stack includes component-based servicing (CBS) and runs protected operations through Windows servicing infrastructure, including the Windows Modules Installer service (TrustedInstaller) and relevant worker processes. WinSxS maintains component versions, manifests and payloads used for installation, optional features, updates, repair and supported rollback. `%SystemRoot%\servicing\Packages` contains package metadata such as MUM and catalog files. Catalogs help verify signatures/integrity. These paths are not user-editable configuration directories.

```mermaid
flowchart TD
    A["Update client or administrator"] --> B["Approved applicable package"]
    B --> C["Servicing stack / CBS"]
    C --> D["Verify metadata, dependencies and signatures"]
    D --> E["Stage component versions in WinSxS"]
    E --> F["Install / enable / mark pending"]
    F --> G["Running OS files and configuration"]
    F --> H["Restart operations if required"]
    H --> G
    C --> I["CBS and DISM diagnostic logs"]
```

NTFS hard links let multiple directory entries refer to the same underlying file data. Some Windows files appear both in the active directory tree and WinSxS. A naive directory size can double-count shared data; use DISM component-store analysis. A large store is not proof of corruption or reclaimable space. Do not change ownership, ACLs or files under WinSxS.

The servicing system may report package states such as Staged, Installed, Install Pending, Uninstall Pending or Superseded, depending on version/package. Pending states describe an incomplete operation, not a service to kill. Query actual state before deciding whether restart, source or repair is needed.

### 1.3 DISM command grammar for servicing

```text
dism.exe /Online [global options] /Get-Packages [/Format:Table]
dism.exe /Image:<offline Windows root> [global options] /Get-Packages
```

`/Online` means the **running Windows installation**, not internet connectivity. `/Image:path` means the root of an offline installation or mounted image, not the WIM filename. A running WinPE is different from Windows installed on a disk it can access. Choose the target explicitly.

```powershell
dism.exe /Online /?
dism.exe /Online /Get-Packages /?
dism.exe /Online /Get-Packages /Format:Table
dism.exe /Online /Get-Features /Format:Table
dism.exe /Online /Get-Capabilities
Get-WindowsPackage -Online | Group-Object PackageState | Select-Object Name, Count
```

Example object (illustrative, not a real package identity):

```text
PackageName  : Package_for_ExampleUpdate~...~amd64~~...
PackageState : Installed
ReleaseType  : SecurityUpdate
```

| Operation | Typical native syntax | Cmdlet |
|---|---|---|
| Package inventory | `/Get-Packages /Format:List` | `Get-WindowsPackage` |
| Package detail | `/Get-PackageInfo /PackageName:<exact identity>` or `/PackagePath:<approved file>` | `Get-WindowsPackage` |
| Package add | `/Add-Package /PackagePath:<approved CAB/MSU where supported>` | `Add-WindowsPackage` |
| Package removal | `/Remove-Package /PackageName:<identity>` where removable | `Remove-WindowsPackage` |
| Feature list/detail | `/Get-Features`, `/Get-FeatureInfo /FeatureName:<name>` | `Get-WindowsOptionalFeature` |
| Feature enable | `/Enable-Feature /FeatureName:<name> /All` when parents required | `Enable-WindowsOptionalFeature` |
| Feature disable | `/Disable-Feature /FeatureName:<name>`; `/Remove` has payload consequences | `Disable-WindowsOptionalFeature` |
| Capability list/detail | `/Get-Capabilities`, `/Get-CapabilityInfo /CapabilityName:<name>` | `Get-WindowsCapability` |
| Capability add/remove | `/Add-Capability` / `/Remove-Capability` with exact name | `Add-WindowsCapability` / `Remove-WindowsCapability` |
| Driver inventory/add | `/Get-Drivers` / `/Add-Driver` for supported offline target | `Get-WindowsDriver` / `Add-WindowsDriver` |

Discover global parameters (`/LogPath`, `/LogLevel`, `/ScratchDir`, `/NoRestart`) using help. A scratch directory is temporary working space; log path is evidence. Specify a new private scratch directory with adequate capacity when WinPE's RAM disk is insufficient. `/NoRestart` prevents DISM-driven restart where applicable; it does not make a required restart unnecessary.

Do not add/remove packages based on placeholder names. Query exact applicability, target and update order. On Server, start with [role management](01-server-basics.md#41-understand-the-software-state) for ServerManager roles; DISM is not a universal role configuration tool.

## 2. Health and servicing logs

```cmd
DISM /Online /Cleanup-Image /CheckHealth
DISM /Online /Cleanup-Image /ScanHealth
```

CheckHealth detects recorded corruption; ScanHealth scans. For approved repair after the diagnostic-only checks in section 2.1 establish need, and after backup and source checks:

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

### 2.1 Component repair versus system-file repair

DISM `/Cleanup-Image` checks/repairs the component store. System File Checker (SFC) validates Windows Resource Protection files and can repair them using expected resources. If component store damage is the cause, SFC may lack a reliable repair source.

| Option | Behavior | Risk |
|---|---|---|
| `DISM /Online /Cleanup-Image /CheckHealth` | Reads existing corruption flag/state; no complete scan | Fast status only |
| `/ScanHealth` | Scans component store | Time, disk I/O, diagnostic state |
| `/RestoreHealth` | Scans and repairs | Changes system; uses configured source |
| `/AnalyzeComponentStore` | Reports actual store measurements and cleanup recommendation | Diagnostic analysis |
| `/StartComponentCleanup` | Removes superseded components under servicing rules | Write; changes component retention |
| `/ResetBase` with cleanup | Makes existing installed updates non-uninstallable in documented scope | Do not use in this lab |
| `/RevertPendingActions` | Offline recovery of a Windows image that failed to boot | Emergency only; not online maintenance |
| `sfc /verifyonly` | Verify protected files without repair | Diagnostic |
| `sfc /scannow` | Scan and repair protected files | Write |
| `sfc /verifyfile=<full path>` / `/scanfile=<full path>` | Verify or scan/repair a specific protected file | Scope one verified file |
| `sfc /offbootdir=... /offwindir=...` | Select offline boot and Windows directories | Identify actual offline OS first |

Do not run repair simply because a machine is slow. Begin with diagnostic checks, capture exit and evidence, then decide. See [internals](../../internals/docs/internals-complete.md) for performance diagnostics.

```powershell
dism.exe /Online /Cleanup-Image /AnalyzeComponentStore
dism.exe /Online /Cleanup-Image /CheckHealth
sfc.exe /verifyonly
```

If corruption is reported, capture actual errors and verify backup. For approved repair using a matching image, native syntax can specify `/Source:wim:D:\sources\install.wim:2 /LimitAccess`. Replace path/index with a verified source from [deployment section 3](windows-deployment.md#3-image-discovery-adk-and-winpe); version/language/components must match repair needs. `/LimitAccess` prevents contacting Windows Update as a repair source for online images. It is not sufficient if the local source is unsuitable.

### 2.2 Windows Update, WSUS, WUSA and package state

Windows Update is a service/API-driven workflow. The update client detects applicability and policy, obtains content through supported transfer infrastructure (BITS or other mechanisms depending on build), verifies it, submits installation and records result. On-premises WSUS can provide approved metadata and content for supported clients; approval does not prove a target installed the update.

```mermaid
sequenceDiagram
    participant C as Windows update client
    participant U as Approved update service or WSUS
    participant S as Servicing engine CBS
    participant L as Logs and status
    C->>U: Detect applicable updates under policy
    U-->>C: Available metadata and content source
    C->>U: Obtain approved content
    C->>S: Request installation
    S->>S: Check applicability, stage, install
    S-->>C: Result and restart requirement
    S->>L: Package and CBS evidence
    C->>L: Client operational evidence
```

`wusa.exe` is Windows Update Standalone Installer, an interface for supported .msu packages on a running OS. It is not DISM. Some newer package formats/workflows have separate requirements. Read `wusa /?` and actual update documentation.

| Command or surface | Purpose |
|---|---|
| Settings / SConfig / approved update management | Discover/approve/install under policy |
| `Get-HotFix` | Some installed hotfix/QFE records; not all CBS packages |
| `Get-WindowsPackage -Online` | CBS package state |
| `wusa <file.msu>` | Supported standalone update installation |
| `wusa <file.msu> /quiet /norestart` | Supported unattended install without automatic restart |
| `wusa /uninstall /kb:<number>` | Supported specific update removal only when applicable/removable |
| `Get-WindowsUpdateLog` | Reconstruct readable update log from ETL on supported versions |

WUSA examples are syntax references, not commands to run against an unspecified KB. Some updates cannot be uninstalled individually. No arbitrary internet packages or service reset scripts. Inspect target build, exact KB/vendor documentation, package states and required restart before starting. Avoid undocumented `UsoClient` command lines as stable automation.

### 2.3 Read servicing logs and match time, owner and result

```powershell
$start = (Get-Date).AddMinutes(-30)
$paths = @(
    (Join-Path $env:SystemRoot 'Logs\DISM\dism.log')
    (Join-Path $env:SystemRoot 'Logs\CBS\CBS.log')
)
foreach ($path in $paths) {
    if (Test-Path -LiteralPath $path) {
        Get-Item -LiteralPath $path | Select-Object Name, LastWriteTime, Length
        Get-Content -LiteralPath $path -Tail 30
    }
}
Get-WinEvent -FilterHashtable @{
    LogName = 'Microsoft-Windows-WindowsUpdateClient/Operational'
    StartTime = $start
} -MaxEvents 20 -ErrorAction SilentlyContinue |
    Select-Object TimeCreated, Id, LevelDisplayName, Message
```

DISM log reports its invocation and servicing-provider operations; CBS log reports package/component actions; WindowsUpdateClient channel records update client evidence. Setup and Panther logs are relevant to installation/upgrade phases. Text and event logs do not have identical timestamps, event IDs or retention. Read relevant earlier and later entries. Start with exact package/KB, action, result code, target build and operation time; correlate across owners. For SFC details, `Select-String -LiteralPath (Join-Path $env:SystemRoot 'Logs\CBS\CBS.log') -SimpleMatch '[SR]'` filters SFC-related entries; restrict by actual time. Protect evidence.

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

### 3.1 Verify an offline servicing result, not just an exit code

While the isolated WIM is mounted, compare package lists before and after adding the approved update. Run in the same elevated technician session, substituting the verified mount and package. This is an alternative to the earlier DISM add, not a second update.

```powershell
$mount = 'C:\LabServicing\Mount'
$package = 'C:\LabServicing\approved.cab'
$before = Get-WindowsPackage -Path $mount |
    Select-Object PackageName, PackageState
Get-FileHash -LiteralPath $package -Algorithm SHA256
# Only after source, applicability and approval checks:
# Add-WindowsPackage -Path $mount -PackagePath $package -NoRestart -ErrorAction Stop
$after = Get-WindowsPackage -Path $mount |
    Select-Object PackageName, PackageState
Compare-Object -ReferenceObject $before -DifferenceObject $after -Property PackageName,PackageState
```

The addition is commented so a placeholder cannot immediately change an image. Enable it only when intentionally doing the lab. `Compare-Object` indicates which records are present only in baseline (`<=`) or result (`=>`); an update can replace/supersede entries, not just add one line. Record expected package identity and actual state. A staged or pending state may resolve on first boot, so independently deploy and check the target. If result or source is unexpected, discard the working mount and preserve original WIM. If valid, commit, check mounted-image inventory and hash the new WIM. Deployment verifies boot and workload, not just servicing.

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

### 4.1 Inside the MSI database

An MSI is a relational installation database [information organized into connected tables]. It may include embedded/external cabinet archives with payload files and metadata. It is not an ordinary archive plus a universal copy command. The installer engine reads tables, evaluates conditions, resolves requested features and executes an installation sequence.

```mermaid
flowchart TD
    A["MSI database and optional MST"] --> B["Property and LaunchCondition"]
    A --> C["Feature table"]
    C --> D["FeatureComponents mapping"]
    D --> E["Component table"]
    E --> F["File / Directory / Registry / Service tables"]
    A --> G["InstallUISequence / InstallExecuteSequence"]
    G --> H["Standard and approved custom actions"]
    F --> H
    H --> I["Registered product and installed resources"]
```

| MSI table / object | What it represents |
|---|---|
| Property | Named installer settings such as ProductName, ProductVersion, ProductCode, UpgradeCode |
| Feature | Installable logical part of product |
| FeatureComponents | Links features to components |
| Component | Installation unit with component GUID and key path when defined |
| File / Directory / Media | Payload names/versions, destination tree and cabinet/media relationships |
| Registry | Registry entries the installer manages |
| ServiceInstall / ServiceControl | Services the package defines or controls |
| LaunchCondition | Checks required before installation |
| InstallUISequence / InstallExecuteSequence | Ordered actions and conditions |
| CustomAction | Package-defined action/code, potentially with significant privileges |
| Upgrade | Rules for detecting related products and supported upgrade handling |

A component key path helps the installer determine whether a component is present/healthy. A feature shares components through mappings; removing a feature is not simply deleting a directory. Installer uses product/component registration and reference-counting rules. Custom actions can operate outside normal declarative tables and may not be fully reversible.

| Identity | Purpose |
|---|---|
| ProductCode | GUID representing a particular product installation identity |
| UpgradeCode | GUID grouping related product versions for upgrade logic |
| PackageCode | GUID identifying a particular MSI package revision; in summary information, not interchangeable with ProductCode |
| ProductVersion | Version used by installer rules; compare documented product/version/context |
| Component GUID | Identifier of an installable component governed by component rules |

Inspect an approved MSI **without installing** using Orca (Windows SDK MSI database editor) if available: open a private copy, read Property, Feature, Component and CustomAction tables, close without saving. A visible custom-action row does not by itself indicate malicious behavior, and reading tables cannot prove code is safe. Never edit a signed vendor MSI or run unknown custom actions. Vendor-supported MST files modify database interpretation; MSP files patch compatible products.

### 4.2 From msiexec invocation to installed product

A client process can launch `msiexec.exe`; Windows Installer service (`msiserver`) participates for privileged work. Standard UI and execute sequences can run at different times and under different security contexts. An interactive or silent install is not necessarily a SYSTEM install. A user-context install can populate HKCU/AppData; per-machine installation can manage shared files, registry and services. Package authoring, policy and privilege determine actual behavior.

```powershell
Get-Command msiexec.exe
Get-Service msiserver
Get-CimInstance Win32_Service -Filter "Name='msiserver'" |
    Select-Object Name, State, StartMode, StartName, PathName
msiexec.exe /?
```

The demand-start service may be stopped when no installation is active. Do not change it to Automatic or kill installer processes because an install is waiting. Installer registration may cache installation files under protected Windows Installer storage; deleting that cache can break repair, patching and uninstall. Do not use `Win32_Product` for routine inventory.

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

### 5.1 Msiexec option families

| Option | Meaning |
|---|---|
| `/i package.msi` or `/package` | Install/configure product |
| `/x product-code` or `/uninstall` | Uninstall exact product/package in correct context |
| `/a package.msi` | Administrative installation image, not ordinary local installation |
| `/p patch.msp` or `/update` | Install supported patch |
| `/f[flags] product-code` | Repair/reinstall existing product; not a universal reset |
| `/qn` or `/quiet` | No UI; log/check failure details |
| `/qb` / `/qr` / `/qf` | Basic / reduced / full UI where supported |
| `/passive` | Progress display without user interaction |
| `/norestart` | Suppress installer-triggered restart; 3010 may still report required restart |
| `/forcerestart` / `/promptrestart` | Restart behavior; inappropriate without approved downtime |
| `/l*v "path"` | Standard categories plus verbose log; directory must exist |
| `/log path` | Standard installer logging option |
| `TRANSFORMS=...` | Approved transform(s), passed as property |
| `PROPERTY=value` | Public installer property as documented for package |

Some apps distribute setup.exe wrapping MSI and prerequisites. Do not assume EXE accepts msiexec switches. Review vendor documentation, signature, hash and scope.

Repair flags after `/f` include `p` (missing file), `o` (missing or older), `e` (missing or same/older), `d` (missing or different version), `c` (missing/incorrect checksum where applicable), `a` (force files), `u` and `m` (user/machine registry), `s` (shortcuts), `v` (run from source and recache). Repair can change files and Registry; it is not read-only. Use only vendor-supported repair of the exact authorized product.

Logging flags include `i` status, `w` warnings, `e` errors, `a` action start, `r` action-specific records, `p` properties and `v` verbose. `*` includes standard categories but not verbose/extra-debug; `/l*v` requests a common comprehensive log. Logs can expose properties and paths: store in a private approved folder. Never put secrets in installer command properties.

### 5.2 Interpret success, failure and rollback

| Result | Meaning | Next check |
|---|---|---|
| 0 | Reported success | Inventory/version, installed features, service/app function |
| 1603 | Generic fatal installation error | Verbose log action/condition preceding failure |
| 1605 | Product not installed in applicable context | Exact ProductCode, user/machine context |
| 1618 | Another install in progress | Coordinate; wait for existing operation |
| 1619 | Package could not be opened | Path, access and file validity |
| 1625 | Installation prohibited by policy | Review policy/approval, do not bypass |
| 1638 | Another version already installed | Supported upgrade/uninstall route |
| 1641 | Installer initiated restart | Check resulting state after restart |
| 3010 | Succeeded; restart required | Arrange restart and recheck |

A product in uninstall registry is not a running service. MSI can roll back standard operations after an error, but custom actions, external state and retained app data differ. After uninstall, check product state, preserved data where expected, services and relevant paths. Don't delete shared components.

```powershell
$log = 'C:\LabPackages\install.log'
Get-Item -LiteralPath $log | Select-Object Name, Length, LastWriteTime
Get-Content -LiteralPath $log -Tail 25
Select-String -LiteralPath $log -Pattern 'Return value 3' -Context 6,2
```

A line like `Action ended ... Return value 3` indicates failure context, not an error number equal to process exit status. Search preceding action/condition, compare installer exit, product inventory and Application/MsiInstaller records. Read actual provider data and version; avoid assuming one ID for every installation.

### 5.3 Safer automation checks

Use the approved local package and compare intended ProductCode/version against authorized inventory. Separate read-only detection from change. Before the earlier automated install block, validate file identity and publisher. Example with a trusted expected hash supplied out of band:

```powershell
$msi = 'C:\LabPackages\approved.msi'
$expectedHash = Read-Host 'Enter the approved SHA256 digest (not a secret)'
$actualHash = (Get-FileHash -LiteralPath $msi -Algorithm SHA256).Hash
if ($actualHash -ne $expectedHash) { throw 'Package hash mismatch' }
$signature = Get-AuthenticodeSignature -LiteralPath $msi
if ($signature.Status -ne 'Valid') { throw 'Package signature not valid' }
$signature.SignerCertificate | Select-Object Subject, Thumbprint
```

Valid signature does not establish organizational approval: compare publisher/key and trusted source. The earlier installation uses one invocation and waits for exit; verify actual app. `Start-Process -Wait -PassThru` returns a process with ExitCode; direct native invocation uses `$LASTEXITCODE` immediately after it. Avoid blind retries or reinstalling a correct product. Use [PowerShell command reference](../../powershell/docs/powershell-complete.md#111-find-every-command-available-to-your-windows-installation) and [Task Scheduler](../../scheduled-tasks/docs/task-scheduler-reference.md) to control execution identity and record outcomes.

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

### 6.1 Package layout, identity and execution scope

An MSIX package is an archive with manifest, payload, block map and signature metadata, not a generic zip to extract and run for deployment. The manifest describes identity, device families, applications, dependencies, extensions and capabilities. Block map describes content blocks for integrity/differential operations; signature establishes publisher/content integrity according to policy. OS deployment infrastructure checks signature, architecture, dependencies and registration.

```mermaid
flowchart TD
    A["Approved signed package"] --> B["Verify identity, signature and dependencies"]
    B --> C["Deployment service infrastructure"]
    C --> D["Stage files in protected package location"]
    D --> E["Register package for selected user"]
    E --> F["Activation and application launch"]
    C --> G["Deployment operational logs and activity ID"]
    H["Provisioned package in OS image"] --> I["Registration for eligible new user"]
    I --> F
```

Package payload typically lives on protected WindowsApps package volumes; registration and application data scope differ. User-scoped packaged app data can live beneath a user profile (e.g. `%LOCALAPPDATA%\Packages` for applicable models). Do not take ownership of WindowsApps or delete files manually to troubleshoot registration. Some packaged desktop apps run full trust; package identity does not guarantee sandbox isolation. Inspect the actual manifest/runtime model. A package may be main, framework, resource or bundle containing alternatives for architecture/language.

| Identity field | Example (fictional) |
|---|---|
| Name | `Contoso.HandbookPractice` |
| Version | `1.0.0.0` |
| Architecture | `x64` |
| ResourceId | Empty or resource identifier |
| Publisher | Certificate subject used in identity |
| PackageFullName | Name + version + architecture + resource ID + publisher ID |
| PackageFamilyName | Name + publisher ID; stable across many versions |
| Application ID | Manifest application entry; not same as package identity |

Do not construct full names by guessing publisher IDs. Query actual package. New versions can have different full names while retaining the family name.

### 6.2 Read manifest and discover parameters

On eligible Windows client, choose a harmless installed app belonging to your current test user. Inspect without installing or launching it.

```powershell
Get-AppxPackage |
    Select-Object Name, PackageFullName, PackageFamilyName, Version, Architecture
Get-Help Get-AppxPackage -Full
Get-Help Add-AppxPackage -Full
Get-Help Get-AppxPackageManifest -Full
```

After selecting an exact name with one current-user package (substitute your approved actual app):

```powershell
$name = 'Contoso.HandbookPractice'
$pkg = @(Get-AppxPackage -Name $name)
if ($pkg.Count -ne 1) { throw 'Select one exact installed current-user package' }
$manifest = Get-AppxPackageManifest -Package $pkg[0].PackageFullName
$manifest.Package.Identity
$manifest.Package.Applications.Application | Select-Object Id, Executable, EntryPoint
$manifest.Package.Capabilities
```

Manifest fields vary by schema/model. A requested capability is a declaration, not proof it has been used. The executable path does not prove a running process. SDK `MakeAppx` supports packing/unpacking private copies for inspection/authoring; extracted folder does not equal registered signed app. Use target SDK documentation and organizational certificate process for approved signing/verification.

| Parameter | Purpose |
|---|---|
| `Get-AppxPackage -Name` | Filter by package name |
| `-PackageTypeFilter` | Select supported package types |
| `-AllUsers` / `-User` | Inspect other user scopes only with rights/need |
| `Add-AppxPackage -Path` | Signed package/bundle for target context |
| `-DependencyPath` | Explicit approved compatible dependencies |
| `-Register` | Register supported existing manifest; different from installing arbitrary extracted data |
| `-ForceApplicationShutdown` | Close active related apps where supported; avoid routine use |
| `Remove-AppxPackage -Package` | Remove exact full name for intended user scope |
| `Get-AppxProvisionedPackage -Online` / `-Path` | Provisioned inventory for running/offline image |
| `Add-AppxProvisionedPackage -PackagePath` | Image provisioning with supported dependencies/license |
| `Remove-AppxProvisionedPackage -PackageName` | Remove exact image provisioning; existing registrations can persist |

Cmdlets/parameter sets vary by app deployment support, engine and OS version. Use local help. Provisioning and registration are separate; do not use all-users removal as a workaround for one user.

### 6.3 Compare registration with provisioning and verify activity logs

For the earlier approved package install, record a baseline of both scopes. Current-user registration does not prove the package was provisioned for future users, and a provisioned package can be absent from a particular existing user. Compare two test users only with authorization; use a separate disposable image/VM for provisioning.

```powershell
$name = 'Vendor.HandbookTraining' # substitute exact lab Name
Get-AppxPackage -Name $name |
    Select-Object Name, PackageFullName, Version, Status
Get-AppxProvisionedPackage -Online |
    Where-Object DisplayName -eq $name |
    Select-Object DisplayName, PackageName, Version
Get-WinEvent -ListLog '*AppXDeployment*' |
    Select-Object LogName, IsEnabled, RecordCount
```

When deployment fails with an Activity ID, inspect supported `Get-AppPackageLog -ActivityID <actual GUID>` or `Get-AppxLog` (check installed tool) and the deployment operational channel. Use reported HRESULT, dependency names, actual package and context; do not weaken publisher trust or change package folder permissions. Failure can stem from mismatched dependency, missing trust, incompatible OS/device family, policy, conflicting registration or running app. Address the specific condition.

For rollback of current-user-only experiment, record exact newly registered PackageFullName and verify it belongs to unique lab package. Use `Remove-AppxPackage -Package <exact full name>` in that test-user context, check registration and appropriate app/data outcome; restore snapshot if needed. Do not remove an existing production app or framework dependency.

## 7. Enterprise deployment and repeatability

A script should do detect -> validate -> install only if needed -> capture exit -> verify independent functional result -> schedule reboot -> report -> rollback. Detection can be exact MSI product/version, package family/full name, file hash or vendor service plus app health; avoid relying on presence of a directory alone. Use approved write paths, log identity/time/version/hash, structured error handling. In AD environments Group Policy Software Installation can deploy supported MSI from network UNC with computer/user permissions; startup scripts/scheduled tasks run under different identities, network paths and working directory. Do not store plaintext installer secrets. Use package trust and controlled share ACLs; never deploy an arbitrary command across all systems. See [advanced Group Policy](../../active-directory/docs/group-policy-advanced.md) and [DSC](../../powershell/docs/dsc.md).

### 7.1 Choose the distribution method before automating

| Method | Owner | Good for | Verification |
|---|---|---|---|
| ServerManager / DISM | OS roles and servicing | Role/feature/capability deployment | State, dependencies, configured role and client test |
| Windows Update / WSUS | Update infrastructure and target OS | Approved OS updates | State, build, reboot/workload |
| MSI / vendor setup | Windows Installer or vendor engine | Traditional desktop/server apps | Product identity/context and function |
| MSIX | Package deployment service | Signed compatible packaged apps | Exact registration, provisioning, launch |
| Group Policy Software Installation | Domain policy plus Windows Installer | Supported MSI assignments | Effective GPO, install context, actual product |
| Configuration script / DSC | Approved automation owner | Repeatable role/app configuration | Baseline comparison and resulting state |

Automation must run with the intended identity (interactive user, administrator, service account or computer context). A package read from UNC can fail because scheduled task identity cannot access share even if administrator can. Store validated packages on controlled shares with ACLs, sign/version scripts, preserve exit codes and use a canary [small initial test group]. Do not assume a signed package is suitable for every target. See [accounts](../../accounts/docs/accounts-complete.md), [services](../../services/docs/services-complete.md), [scheduled tasks](../../scheduled-tasks/docs/scheduled-tasks-complete.md) and [group policy](../../active-directory/docs/group-policy.md).

## 8. Rollback and verify

For servicing, determine whether specific update is uninstallable/supported via settings, DISM or vendor procedure; cumulative updates and servicing stack may not be individually removable; restore known good image/backup if required. For application, preserve data, uninstall exact product in correct context, restore approved previous package using vendor upgrade/downgrade instructions. For MSIX remove only lab registration/provisioning. Do not blanket-delete registry or WindowsApps directory. Keep rollback evidence and original installer hashes; remove dedicated working WIM and log folder only after evidence preserved and no mounts active.

**Acceptance:** health inventory captured; offline copy serviced and booted if applicable; exact approved MSI install/exit/log/version/uninstall verified; MSIX separate user and provisioning behavior tested when supported. All live tests pending.

References: [DISM module](https://learn.microsoft.com/en-us/powershell/module/dism/) · [service a Windows image](https://learn.microsoft.com/en-us/windows-hardware/manufacture/desktop/service-a-windows-image-using-dism) · [msiexec](https://learn.microsoft.com/en-us/windows-server/administration/windows-commands/msiexec) · [Add-AppxPackage](https://learn.microsoft.com/en-us/powershell/module/appx/add-appxpackage) · [DISM package servicing options](https://learn.microsoft.com/en-us/windows-hardware/manufacture/desktop/dism-operating-system-package-servicing-command-line-options) · [SFC options](https://learn.microsoft.com/en-us/windows-server/administration/windows-commands/sfc) · [Windows Installer command-line options](https://learn.microsoft.com/en-us/windows/win32/msi/command-line-options) · [Standard Installer options](https://learn.microsoft.com/en-us/windows/win32/msi/standard-installer-command-line-options) · [MSIX package identity](https://learn.microsoft.com/en-us/windows/apps/desktop/modernize/package-identity-overview) · [Get-AppxPackageManifest](https://learn.microsoft.com/en-us/powershell/module/appx/get-appxpackagemanifest).
