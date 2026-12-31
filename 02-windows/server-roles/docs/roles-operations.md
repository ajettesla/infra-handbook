# Role operations: discover, install, configure, verify and remove

**Chapter 15 · Further study 15.01 — Windows Server roles**

[Main lesson](server-roles-complete.md) · [Course map](../../overview/docs/overview-complete.md#reading-order) · [Next further study →](iis-implementation.md)

> Draft · Server 2022/2025 member VM · elevated Windows PowerShell 5.1 · console access. Check installed versions, permissions and build-specific help before changes.

## 1. Server Manager, role dependencies and remote tools

Role metadata lists dependencies and installation state. Windows component servicing installs the payload [actual binaries and related files] and registers services and providers. Configuration (site, policy, certificate, database) is a separate operation. Installing RSAT gives a management client, not necessarily the managed role or authority to change it.

```mermaid
flowchart LR
    A["Server Manager / Install-WindowsFeature"] --> B["Role metadata and dependency plan"]
    B --> C["Component-Based Servicing"]
    C --> D["Feature payload and service registration"]
    D --> E["Role-specific management"]
    E --> F["Listener, policy, data"]
    F --> G["Client request and evidence"]
```

```powershell
Import-Module ServerManager
Get-WindowsFeature | Select-Object DisplayName,Name,InstallState,FeatureType
Get-WindowsFeature | Where-Object Installed
Get-WindowsFeature | Where-Object {$_.InstallState -eq 'Removed'}
Get-WindowsFeature Web-Server,NPAS,RemoteAccess,Print-Services,UpdateServices,WDS,Hyper-V,Failover-Clustering,NLB
Get-Help Install-WindowsFeature -Full
Get-Command -Module ServerManager
```

Name is the stable command identifier, DisplayName is the human-readable label, InstallState distinguishes installed, available and removed payload. Inspect children and dependencies with the GUI confirmation page; Get-WindowsFeature output is a tree, not a service inventory. Server Core supports many roles but not every graphical tool or application. Check edition and role documentation.

| Mechanism | Intended scope |
|---|---|
| Get/Install/Uninstall-WindowsFeature | Server roles, role services and features |
| Get/Enable/Disable-WindowsOptionalFeature; DISM | Current/offline OS component capabilities |
| Get/Add/Remove-WindowsCapability | Features on Demand such as supported client RSAT packages |
| Get-Service, sc.exe | Service registration and current service state |
| Get-Module, Get-Command | PowerShell tooling available in the session |

```powershell
Get-WindowsOptionalFeature -Online | Select-Object FeatureName,State
DISM.exe /Online /Get-Features /Format:Table
Get-WindowsCapability -Online | Where-Object Name -like 'Rsat*'
Get-Service | Sort-Object Status,Name
```

For local administration start Server Manager → Manage → Add Roles and Features → Role-based or feature-based installation → select correct server → choose role and explicitly required role services → review confirmation/dependencies. The RDS deployment workflow is different (15.10). For remote selection use a trusted managed server, verified WinRM access and delegated authority. Do not expose administration to the internet.

### 1.1 Controlled role installation

Example on an otherwise unused APP01; choose a unique lab VM with no site dependencies. Capture installed feature names and services first. The real command is conditional on your approved changes.

```powershell
$before = @(Get-WindowsFeature | Where-Object Installed | Select-Object -ExpandProperty Name)
Get-WindowsFeature -Name Web-Server,Web-Static-Content,Web-Http-Logging
Install-WindowsFeature -Name Web-Server,Web-Static-Content,Web-Http-Logging -IncludeManagementTools -WhatIf
# If approved on the designated VM:
$result = Install-WindowsFeature -Name Web-Server,Web-Static-Content,Web-Http-Logging -IncludeManagementTools
$result | Format-List Success,RestartNeeded,ExitCode,FeatureResult
$after = @(Get-WindowsFeature | Where-Object Installed | Select-Object -ExpandProperty Name)
Compare-Object $before $after
Get-Service WAS,W3SVC
```

WhatIf previews actions, not a full dependency, license or compatibility test. If RestartNeeded indicates a reboot, schedule it with console access; do not use -Restart casually. If source files are missing, match the exact Windows Server release/build, language and edition. Inspect a mounted installation image before using its index:

```powershell
Get-WindowsImage -ImagePath D:\sources\install.wim
# Example only: replace index 4 with the actual matching image.
# Install-WindowsFeature -Name Web-Server -Source 'WIM:D:\sources\install.wim:4'
```

If an installation fails inspect the result and servicing logs before retrying. Avoid downloading random DLLs or manually modifying WinSxS. See [packaging and servicing](../../basics/docs/windows-packaging-servicing.md).

### 1.2 Configuration, backup and removal

Before uninstalling, identify application data, certificates/private keys, bindings, firewall rules, service accounts, role-dependent features and remote users. Use the role-specific backup tool, validate recovery, take the workload offline and remove only intended components. A general VM checkpoint is not a supported backup for every role.

```powershell
Uninstall-WindowsFeature -Name Web-Server -WhatIf
# Execute without -WhatIf only after the dedicated lab site is removed
# and the server has no other IIS dependencies.
```

Removing a role may remove dependent functionality; -Remove additionally discards feature payload. Do not use -Remove in normal rollback. Record the exact feature selection before and after. The install command does not automatically restore role configuration.

## 2. IIS — web request, application process and authentication

[15.02 IIS](iis-implementation.md) explains HTTP.sys, application pools, configuration, requests, logs and authentication.

### Dedicated static-site lab

Use the isolated site exercise in [15.02 IIS](iis-implementation.md#3-create-isolated-site-and-application-pool) rather than creating duplicate bindings.

## 3. NPS / RADIUS — network access decisions

### Lab preparation

Reserve a dedicated NPS member and authorized network access device, with AD group and trusted certificates. [15.05 NPS](nps-radius.md) teaches packet and policy flow; [15.06 RRAS](rras-vpn.md) teaches tunnel routing.

## 4. AD LDS, AD RMS and other directory/application roles

Use [AD LDS](../../active-directory/docs/ad-lds.md) and [AD RMS](../../active-directory/docs/ad-rms.md). Keep separate from DC and CA unless supported and specifically required.

## 5. Hyper-V — virtualization architecture

### Disposable VM lab on compatible dedicated host

[15.03 Hyper-V](hyper-v.md) covers host prerequisites, virtual switches, VHDX, checkpoint, replication and migration.

## 6. Failover Clustering — high availability

[15.04 Clustering](failover-clustering.md) covers cluster validation, quorum, storage, witness and controlled failover. [15.11 NLB](network-load-balancing.md) is a different architecture.

## 7. Print, update and deployment infrastructure

[Print Services](print-services.md), [WSUS](wsus-update-management.md), [WDS](wds-pxe-deployment.md) and [RDS](rds-deployment.md) have their own topology and identity requirements. Install only what is needed.

## 8. Role-by-role operations checklist

| Layer | Inspect |
|---|---|
| OS servicing | Get-WindowsFeature, CBS.log, DISM.log |
| Management | Get-Command -Module role-module; exact help; Server Manager |
| Runtime | Get-Service; Get-CimInstance Win32_Service; Get-Process |
| Network | Get-NetTCPConnection, Get-NetUDPEndpoint, DNS, firewall and client probe |
| Access | role policy, authentication, permissions and certificate validation |
| Evidence | provider/channel, text log, expected event/fields, retention, collector |

```powershell
Get-WinEvent -ListLog '*ServerManager*' -ErrorAction SilentlyContinue |
    Select-Object LogName,IsEnabled,RecordCount
Get-Content "$env:windir\Logs\CBS\CBS.log" -Tail 30
Get-Content "$env:windir\Logs\DISM\dism.log" -Tail 30
```

Do not mistake a successful feature install for successful workload operation. Record UTC time, role-specific client tests, expected failures and rollback. See [15.12 role audit operations](role-audit-operations.md).

## Dedicated implementation projects

All are listed in the [numbered chapter index](../../15-server-roles/README.md). References: [Install-WindowsFeature](https://learn.microsoft.com/en-us/powershell/module/servermanager/install-windowsfeature) · [Server Manager](https://learn.microsoft.com/en-us/windows-server/administration/server-manager/server-manager).
