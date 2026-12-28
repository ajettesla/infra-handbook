# PowerShell Desired State Configuration (DSC): build, apply and verify desired state

**Chapter 03 · Further study 03.01 — PowerShell**

[Main lesson](powershell-complete.md) · [Course map](../../overview/docs/overview-complete.md#reading-order) · [← Complete PowerShell book](powershell-complete.md) · [Next further study →](jea.md)

**Implementation project** · dedicated Windows Server 2022/2025 member VM · Windows PowerShell 5.1 DSC 1.1 + orientation to modern DSC · live validation pending

Read [PowerShell language and engine](powershell-complete.md#13-powershell-execution-architecture-terminal-host-engine-and-os) and [command reference](powershell-complete.md#111-find-every-command-available-to-your-windows-installation). An imperative script says how to perform actions; a declarative configuration describes the required end state. Idempotence [reapplying a correct configuration without unnecessary change] is a goal of properly authored resources, not a guarantee of any script.

## 1. Version and components

| Technology | Execution model |
|---|---|
| Windows PowerShell 5.1 DSC v1.1 | Configuration language compiles MOF; Local Configuration Manager (LCM) enforces resources |
| PowerShell DSC resource modules | Versioned resources implement state operations; dependencies must exist on node |
| DSC v2 module | Invoke-DscResource-oriented use, differs from v1 LCM model |
| Modern DSC v3 CLI | dsc executable reads JSON/YAML configuration, invokes registered resources; no built-in v1 LCM or automatic scheduled repair |

Do not mix syntax or install arbitrary module versions over inbox system modules. This project uses Windows PowerShell 5.1, not pwsh, for the classic LCM. Modern DSC is a separate optional local tool; no cloud service is required.

**Classic DSC configuration delivery.**

```mermaid
flowchart TD
    S["Configuration source and node data"] --> C["Windows PowerShell DSC compiler"]
    M["Versioned resource modules"] --> C
    C --> O["Node-specific MOF"]
    O -->|"Push or configured pull"| L["Local Configuration Manager"]
    L --> G["Get resource state"]
    L --> T{"Test desired state"}
    T -->|Drift| X["Set resource state"]
    X --> T
    T -->|Matches| R["Status and independent verification"]
```

MOF (Managed Object Format) is compiled configuration data, not a portable backup of the OS. LCM owns current/pending/previous state files, refresh mode, consistency schedule and reboot policy. Resource identity and order matter; DependsOn creates a dependency, not an arbitrary time delay. Credentials can appear in configuration files; do not put plaintext credentials in MOF or source. Use approved encrypted credential/certificate design where supported or avoid secrets entirely.

### 1.1 Declarative desired state versus imperative scripts

An imperative script says "create this directory, then create a file." A declarative configuration says "this directory and this file must exist with these properties." A DSC resource encapsulates reading, comparison and application. The LCM still executes code; merely writing a configuration does not automatically enforce state. Changes take place only when a supported resource executes its Set operation under the relevant execution identity. A configuration compiled on an administrator's workstation does not necessarily run under that administrator on the target.

| Component | Stored/executes where | Meaning |
|---|---|---|
| Configuration .ps1 | Author/compiler host | Source declaring resource instances and node data |
| Resource module | Compiler and target as required | Schema and trusted implementation; version and dependency matter |
| Node-specific .mof | Compiler output and target LCM | Managed Object Format document representing declarations |
| Meta-configuration .meta.mof | Compiler output / LCM | Management settings, not resource state document |
| LCM | Windows classic target | Controls applied configuration and consistency work |
| DSC Operational log / status | Target | Resource and job evidence, not full independent functional proof |

An idempotent resource returns true from Test when state already matches. Its Set can still fail because of locks, permissions, dependency failures or an unexpected environment. Even if all resources match, an application can be unhealthy outside the declared properties. A false Test means drift, not necessarily attack or fault. A command exception means the check could not be completed; do not label it benign drift.

### 1.2 DSC engine versions and authorization

Windows PowerShell DSC 1.1 has a node LCM that applies MOF and persists management state. PSDesiredStateConfiguration 2.x is oriented toward direct resource invocation and doesn't provide the same LCM/MOF deployment path. Modern DSC v3 is an independent executable with JSON/YAML configuration documents and adapters/resources. Installing PowerShell 7 alone does not deliver all three models. Check actual version, resources, supported OS and identity; preserve the user's on-premises architecture. Nothing in this project requires cloud management.

The node LCM normally uses local system context for classic resources, unless a supported alternate run-as configuration is explicitly specified. Network resources see a different identity from the interactive commander. The compiler needs resource schema; target needs resource implementation and dependencies. Keep resource/module locations protected, because a trusted configuration invokes that code with the target's actual privileges. Do not invent account passwords or embed secrets in the MOF.

## 2. Inventory and preconditions

On a disposable unmanaged member VM with console, use elevated Windows PowerShell 5.1 (powershell.exe). Check that no existing desired-state configuration manages this machine. Do not remove somebody else's configuration.

```powershell
$PSVersionTable
Get-Module -ListAvailable PSDesiredStateConfiguration | Select Name,Version,Path
Get-DscLocalConfigurationManager | Format-List *
Get-DscConfigurationStatus -All -ErrorAction SilentlyContinue
Get-DscResource -Name File
Get-DscResource -Name File -Syntax
Test-WSMan localhost
```

If DSC uses local WSMan and the test fails, enable only the supported remoting prerequisites on the disposable VM after checking firewall and network profile; Set-WSManQuickConfig -Force can change listeners and firewall. Never blindly enable broad remoting on production. If configuration status or LCM indicates another management system, stop.

### 2.1 What a resource exposes

```powershell
$r = Get-DscResource -Name File
$r | Format-List Name,ResourceType,Module,Version,Path,ImplementedAs
$r.Properties | Select-Object Name,PropertyType,IsMandatory,Values
Get-DscResource -Name File -Syntax
Get-Command Start-DscConfiguration,Test-DscConfiguration,Get-DscConfigurationStatus -Syntax
```

Schema determines which inputs are required and allowed. File resources on Windows may expose DestinationPath, SourcePath, Contents, Ensure, Type, Recurse, MatchSource, Force, Checksum and other fields. Availability and combinations depend on installed version; source-path, directory copy and contents scenarios differ. Do not use Force/Recurse on existing data blindly. For this project choose one file with fixed literal contents and a unique lab directory.

| Cmdlet | Main parameter families |
|---|---|
| Get-DscResource | `-Name`, `-Module`, `-Syntax`; discover schema/version |
| Start-DscConfiguration | `-Path` for compiled documents or `-UseExisting`; `-Wait`, `-Verbose`, `-CimSession` / `-ComputerName` where supported; `-Force` changes handling of existing work, avoid blindly |
| Get-DscConfiguration | Read current resource state through target LCM |
| Test-DscConfiguration | `-Detailed`, exact installed options for existing/reference configuration; read/test result |
| Get-DscConfigurationStatus | Latest run or `-All`; inspect per-resource outcome |
| Get-DscLocalConfigurationManager | Read LCM metadata and status |
| Set-DscLocalConfigurationManager | `-Path` for compiled meta-configuration; changes management behavior |
| Stop-DscConfiguration | Stop applicable job(s); confirm target and ownership |
| Remove-DscConfigurationDocument | `-Stage` Current/Pending/Previous; not resource rollback |
| Invoke-DscResource | `-Name`, `-ModuleName`, `-Method Get/Test/Set`, `-Property`; directly invoke supported resource |

The exact parameter set and remote inputs vary with installed DSC release. Use `Get-Command <name> -Syntax` and matching Microsoft help. The following labs apply classic configuration only on an unmanaged disposable member VM; never invoke arbitrary resources discovered on a production host.

## 3. Author and compile

Create C:\LabDscSource (must be unused) with New-Item -ItemType Directory -Path C:\LabDscSource -ErrorAction Stop after checking Test-Path. Save the following file as C:\LabDscSource\LabBaseline.ps1. The source declares a new C:\LabDscManaged directory and marker, not a system security setting. File is an inbox resource.

```powershell
Configuration LabBaseline {
    Import-DscResource -ModuleName PSDesiredStateConfiguration
    Node 'localhost' {
        File LabDirectory {
            DestinationPath = 'C:\LabDscManaged'
            Type = 'Directory'
            Ensure = 'Present'
        }
        File LabMarker {
            DestinationPath = 'C:\LabDscManaged\marker.txt'
            Type = 'File'
            Contents = 'DSC expected marker'
            Ensure = 'Present'
            DependsOn = '[File]LabDirectory'
        }
    }
}
```

Config name becomes a callable function after loading source. Resource names LabDirectory and LabMarker identify instances within node configuration. Ensure expresses presence; DependsOn ensures the directory before file. Compile once per intended version:

```powershell
if (Test-Path C:\LabDscManaged) { throw 'Existing managed folder: stop' }
. C:\LabDscSource\LabBaseline.ps1
LabBaseline -OutputPath C:\LabDscSource\MOF
Get-ChildItem C:\LabDscSource\MOF
Get-Content C:\LabDscSource\MOF\localhost.mof
```

Reading the MOF is useful for understanding compiled dependencies, but avoid displaying confidential resource fields. Store source and nonsecret data in version control; pin and verify resource versions; archive compiled hash and release approval.

### 3.1 Source structure, node selection and compiled instances

The Configuration block creates a callable configuration function; Import-DscResource enables the schema for a module's resources; Node selects the compiled target; each File block declares a distinct resource instance. Resource identity is represented by the type/instance name (e.g. [File]LabMarker). DependsOn forms a graph, not a text-order guarantee.

```mermaid
flowchart LR
    S["Configuration source"] --> C["Compiler + resource schema"]
    N["Node configuration data"] --> C
    C --> M["localhost.mof"]
    M --> L["LCM"]
    L --> D["File: LabDirectory"]
    D -->|"DependsOn"| F["File: LabMarker"]
    F --> V["Read/test/verify actual state"]
```

A MOF normally contains resource instances with identifiers, module information, property values and dependencies plus document metadata. Illustrative abbreviated field model, not a complete valid deployable MOF:

```text
ResourceID = "[File]LabMarker"
DestinationPath = "C:\\LabDscManaged\\marker.txt"
Ensure = "Present"
Contents = "DSC expected marker"
DependsOn = "[File]LabDirectory"
```

Before applying, verify the node-specific filename, resource module/version, intended DestinationPath, and that the path did not exist before lab. Do not blindly edit generated MOF; change reviewed source and recompile. When configuring several machines, `ConfigurationData` can supply AllNodes entries with NodeName and data properties, while resource module versions must remain compatible. Compile per node, store hashes in the release record and check the actual target. Do not put passwords in PSD1 or compiled configuration data. Inventory target resources beforehand; make the first rollout one test node.

## 4. Apply, observe, deliberately create drift

**Resource convergence [bringing state to the desired value].**

```mermaid
flowchart TD
    A["Apply desired state"] --> B["Resource Test"]
    B --> C{"State matches?"}
    C -->|Yes| D["Report in desired state"]
    C -->|No| E["Resource Set"]
    E --> F{"Set succeeded?"}
    F -->|No| G["Record error and diagnose"]
    F -->|Yes| B
    D --> H["Later consistency check or manual test"]
    H --> B
```

```powershell
Start-DscConfiguration -Path C:\LabDscSource\MOF -Wait -Verbose
Get-DscConfiguration
Get-DscConfigurationStatus | Format-List *
Test-DscConfiguration -Detailed
Get-Content C:\LabDscManaged\marker.txt
Get-WinEvent -LogName 'Microsoft-Windows-DSC/Operational' -MaxEvents 20
```

Start-DscConfiguration sends/pushes a configuration and LCM applies resources. Wait returns after operation; verify status as well as file state. If Test-DscConfiguration -Detailed reports not in desired state immediately, compare output, resource implementation and actual file. Rerun same configuration; expected successful state with no unnecessary change.

```powershell
Set-Content C:\LabDscManaged\marker.txt 'manual drift'
Test-DscConfiguration -Detailed
Get-Content C:\LabDscManaged\marker.txt
Start-DscConfiguration -Path C:\LabDscSource\MOF -Wait -Verbose
Test-DscConfiguration -Detailed
```

On an unmanaged fresh node in ApplyAndMonitor or ApplyOnly mode, the change should be visible before manual reapply. If existing LCM auto-corrects drift, do not fight it; record actual mode and behavior. Expected final content is original marker. DSC is not a continuous subsecond change watcher.

### 4.1 Status, resource state and failure records

```powershell
$status = Get-DscConfigurationStatus -ErrorAction Stop
$status | Select-Object Status,StartDate,Type,Mode,NumberOfResources,RebootRequested
$status.ResourcesInDesiredState | Format-List *
$status.ResourcesNotInDesiredState | Format-List *
$test = Test-DscConfiguration -Detailed -ErrorAction Stop
$test | Select-Object InDesiredState
$test.ResourcesNotInDesiredState | Select-Object ResourceId,ModuleName
Get-WinEvent -ListLog '*DSC*' -ErrorAction SilentlyContinue |
    Select-Object LogName,IsEnabled,RecordCount
```

Exact status properties and output vary by installed release; use Get-Member and actual XML instead of assuming a fixed schema. Interpret status in relationship to the run's start time and desired document version. Job status success isn't proof that the file matches now. Test false is genuine state difference if the check was successful. Use actual file read and hash as independent evidence. Event channel availability, permissions and retention must be checked separately. Capture the first successful run, a deliberate drift, reapply and repeated no-change run; label expected outcomes rather than claiming they have been observed until tested.

## 5. LCM metadata, timing and pull

```powershell
Get-DscLocalConfigurationManager |
    Select RefreshMode,ConfigurationMode,ConfigurationModeFrequencyMins,RefreshFrequencyMins,RebootNodeIfNeeded,ActionAfterReboot
```

| LCM setting | Meaning |
|---|---|
| ApplyOnly | Apply configuration, generally no recurring correction |
| ApplyAndMonitor | Report drift in consistency operations |
| ApplyAndAutoCorrect | Reapply resource state when drift detected |
| Push | Operator or automation delivers compiled MOF |
| Pull | Node fetches registered configuration/resources from provisioned pull infrastructure |

LCM metadata is independent of normal configuration. Do not change it on a managed machine. Example of a lab-only metadata source to study; compile and apply only after archiving existing settings and confirming no current configuration policy:

```powershell
[DSCLocalConfigurationManager()]
Configuration LabLCM {
    Node localhost {
        Settings {
            RefreshMode = 'Push'
            ConfigurationMode = 'ApplyAndMonitor'
            ConfigurationModeFrequencyMins = 30
            RebootNodeIfNeeded = $false
        }
    }
}
LabLCM -OutputPath C:\LabDscSource\LCM
# Review the meta.mof before applying on an unmanaged lab node.
# Set-DscLocalConfigurationManager -Path C:\LabDscSource\LCM -Verbose
```

The lab does not apply metadata by default; if you do, document exact prior values and restore via a separate approved meta-configuration. A pull deployment additionally needs supported pull service, TLS, node registration/identity, signed and versioned resource distribution, checksum, reporting and firewall decisions. Never assume a random MOF fetched from a file server is trusted. For many machines, build per-node configurations from reviewed data, canary a small test group, inspect reports, then widen scope. Do not set automatic reboots without workload maintenance.

### 5.1 How consistency work is triggered

```mermaid
sequenceDiagram
    participant M as Administrator or approved scheduler
    participant L as Local Configuration Manager
    participant R as DSC resource
    participant S as Status and event log
    M->>L: Deliver compiled configuration
    L->>R: Test desired state
    alt Drift
        R-->>L: False
        L->>R: Set state
    else Match
        R-->>L: True
    end
    L->>S: Run status
    Note over L: Later consistency cycle according to LCM configuration
    L->>R: Test state again
    L->>S: Record actual match or drift
```

| Setting | Decision |
|---|---|
| ConfigurationMode | When future consistency work reports or corrects drift |
| ConfigurationModeFrequencyMins | Consistency interval, subject to supported minimum/granularity |
| RefreshMode | Push versus configured pull (or supported disabled mode) |
| RefreshFrequencyMins | Pull refresh frequency, subject to supported constraints |
| RebootNodeIfNeeded | Whether LCM may initiate requested reboot |
| ActionAfterReboot | Resume configuration or stop according to mode |
| AllowModuleOverwrite | Whether supplied resources may overwrite existing modules; trust/version decision |
| CertificateID | Identity of certificate for supported credential encryption; not a password field |
| LCMState / LCMStateDetail | Current activity/status; inspect before initiating another run |

Refresh and consistency frequencies are separate. Pull mode is not a server contacting every machine on a timer: target nodes use configured pull infrastructure to obtain assigned configuration and resources, report where configured, and apply through LCM. An HTTPS connection and configuration checksum do not substitute for approved identity, resource integrity, and authorization.

For on-premises fleet rollout use the approved configuration distribution system, immutable versioned source/artifacts, node mapping, protected delivery, explicit reboot/rollback and reporting. Avoid configuring legacy pull infrastructure as a generic requirement; it is version-specific and needs independent security/operations design.

## 6. Resource development and dependencies

Resources implement Get, Test, Set (or class-based equivalents). Get returns actual state, Test compares, Set brings system to desired state. Avoid non-idempotent actions such as blindly appending a line every run. Example logic: read existing registry value; compare exact type/value; set only when different. Distinguish resource exceptions (failure) from Test false (drift). Use Get-DscResource -Syntax to confirm properties for the installed module. Version resource modules and tests; validate both fresh and drifted nodes. Never use a generic Script resource to bypass safe typed resource validation unless justified; its TestScript must return a Boolean and SetScript must be safe.

```powershell
Get-DscResource | Select Name,Module,Version
Get-DscResource -Name Service -Syntax
# On server only, inspect optional WindowsFeature resource:
Get-DscResource -Name WindowsFeature -Syntax -ErrorAction SilentlyContinue
```

WindowsFeature resources can install/absent roles; apply only supported features on a lab, check reboot and dependencies. Service resource controls state/startup of named service, not service security descriptor or application-level health.

### 6.1 Understand resource implementation contracts

A classic MOF-based resource defines properties in schema.mof and implements Get-TargetResource, Test-TargetResource and Set-TargetResource functions. A class-based resource uses [DscResource()] and [DscProperty()] annotations with Get(), Test() and Set() methods. A resource module manifest identifies exports and dependencies. A key property identifies the managed instance and may be mandatory. Test must be reliable and avoid change side effects.

```mermaid
flowchart TD
    I["Desired properties and identity"] --> T["Test: compare actual state"]
    G["Get: read actual properties"] --> T
    T -->|True| N["No change"]
    T -->|False| S["Set: bounded state update"]
    T -->|Exception| E["Report failure, do not guess"]
    S --> V["Independent verification of changed state"]
```

For a marker file resource, Get should distinguish absent versus present, Test checks exact approved expected content/location, and Set creates or corrects only that path. If Test returns false every time (e.g. comparing with accidental trailing newline), LCM can keep rewriting it. If Test incorrectly returns true for unreadable content, the system reports a false desired state. Test fresh, drifted, already-correct and access-denied scenarios. Review resource code, protect module directory and verify dependency versions; do not use generic Script resources to execute unchecked inputs.

### 6.2 Direct invocation in a read-only observation

On the same classic 5.1 disposable host after the file lab is applied, inspect `Invoke-DscResource` syntax and module version. Only if the File resource and method are supported by this installed engine:

```powershell
$props = @{
    DestinationPath = 'C:\LabDscManaged\marker.txt'
    Type = 'File'
    Ensure = 'Present'
    Contents = 'DSC expected marker'
}
Get-Command Invoke-DscResource -Syntax
Invoke-DscResource -Name File -ModuleName PSDesiredStateConfiguration -Method Get -Property $props
Invoke-DscResource -Name File -ModuleName PSDesiredStateConfiguration -Method Test -Property $props
```

These calls directly invoke the selected resource and do not create a classic persistent LCM configuration just by being invoked. Not every resource is appropriate for standalone invocation; compare the exact documented support and actual output. Set would mutate the target and is not used here. This is a resource-contract lesson, not a substitute for LCM deployment. Classic resource execution support and direct DSC v2 invocation differ. Verify the resource's returned state against the file.

## 7. Modern DSC without classic LCM

If modern DSC v3 is approved and installed separately from a trusted source, inspect its exact schema and supported local resources:

```powershell
Get-Command dsc -ErrorAction Stop
dsc --version
dsc resource list
dsc config --help
dsc config get --help
dsc config test --help
dsc config set --help
```

A modern config document has a versioned schema and resources with name/type/properties. A local test example using the built-in Microsoft.DSC/Assertion resource is shown in its own documentation; do not copy v1 MOF or guess a resource's properties. Use dsc resource schema for the chosen resource and installed version, create a JSON/YAML file with the exact advertised schema, and run dsc config get --file .\lab.dsc.yaml, then dsc config test --file .\lab.dsc.yaml. Review actual vs desired result before dsc config set --file .\lab.dsc.yaml. Modern CLI does not create v1 scheduled auto-correction; an approved local scheduler or management solution must invoke checks if necessary. Capture exit code and structured results, independent of stdout. Do not equate PowerShell 7 installation with installation of either DSC engine.

### 7.1 Modern DSC document anatomy

An installed modern CLI discovers resources using their advertised types and schemas. A configuration document declares a schema reference, resource array, unique instance names and property objects. It can use version-specific expressions, parameters and dependencies; validate using the exact installed schema. Illustrative shape, not a complete runnable configuration:

```text
$schema: "<official matching configuration schema URI>"
resources:
  - name: "<unique instance name>"
    type: "<discovered resource type>"
    properties:
      "<required schema property>": "<approved desired value>"
```

```powershell
dsc --version
dsc resource list
dsc resource schema --help
dsc config test --help
dsc config get --help
```

For a selected installed resource, obtain its schema with the version's documented `dsc resource schema` options. Use configuration get before test; test returns comparison with actual state where implemented. Set invokes resource implementation; a JSON output field and process exit code must both be interpreted using the installed version's documented contract. Do not assume modern resources are same as classic PowerShell modules; adapters may expose them with their own schema and limitations. As this chapter has no approved modern resource installed for live testing, the actual modern Set operation is deliberately not executed.

## 8. Troubleshoot and cleanup

| Symptom | Evidence |
|---|---|
| Configuration keyword fails | Running pwsh vs Windows PowerShell 5.1; module and parser |
| Resource not found | Explicit module, version, PSModulePath on compiler and node |
| Push fails | LCM status, WSMan, event log, target identity |
| Test true but app broken | Resource state vs functional behavior; add independent health test |
| MOF contains sensitive material | Protect artifact, remove plaintext, rotate affected secret |
| Repeated changes | Resource Test logic, conflicting GPO/app/manual policy |

Classic DSC removal of a configuration document does not revert all resources. On the dedicated unmanaged lab node, confirm no job active and current config is exclusively LabBaseline, then Remove-DscConfigurationDocument -Stage Current -Verbose. Remove pending/previous only if positively identified as belonging to your lab and documented; never clear another policy. Remove only C:\LabDscManaged and C:\LabDscSource after preserving evidence. Restore any explicitly altered metadata and remoting config through recorded baseline. Verify Get-DscConfigurationStatus and that no ongoing policy recreates the marker.

**Acceptance:** compile MOF, apply, detect drift, correct it, rerun safely, document status. Modern CLI version discovery separate. Live test pending.

References: [DSC v1.1 cmdlets](https://learn.microsoft.com/en-us/powershell/module/psdesiredstateconfiguration/?view=dsc-1.1) · [Windows DSC getting started](https://learn.microsoft.com/en-us/powershell/dsc/getting-started/wingettingstarted) · [modern DSC config CLI](https://learn.microsoft.com/en-us/powershell/dsc/reference/cli/config/command?view=dsc-3.0).

Further read: [classic LCM settings](https://learn.microsoft.com/en-us/powershell/dsc/managing-nodes/metaConfig) · [resource development](https://learn.microsoft.com/powershell/dsc/resources/authoringResourceClass) · [modern resource schema](https://learn.microsoft.com/en-us/powershell/dsc/reference/cli/resource/schema?view=dsc-3.0).
