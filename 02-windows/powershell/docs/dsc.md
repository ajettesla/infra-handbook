# PowerShell Desired State Configuration (DSC): build, apply and verify desired state

**Chapter 03 · Further study 03.03 — PowerShell**

[Main lesson](powershell-complete.md) · [Course map](../../overview/docs/overview-complete.md#reading-order) · [← Previous further study](command-reference.md) · [Next further study →](jea.md)

**Implementation project** · dedicated Windows Server 2022/2025 member VM · Windows PowerShell 5.1 DSC 1.1 + orientation to modern DSC · live validation pending

Read [PowerShell language and engine](language-and-engine.md) and [command reference](command-reference.md). An imperative script says how to perform actions; a declarative configuration describes the required end state. Idempotence [reapplying a correct configuration without unnecessary change] is a goal of properly authored resources, not a guarantee of any script.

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

## 3. Author and compile

Create C:\LabDscSource (must be unused). Save the following file as C:\LabDscSource\LabBaseline.ps1. The source declares a new C:\LabDscManaged directory and marker, not a system security setting. File is an inbox resource.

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

## 6. Resource development and dependencies

Resources implement Get, Test, Set (or class-based equivalents). Get returns actual state, Test compares, Set brings system to desired state. Avoid non-idempotent actions such as blindly appending a line every run. Example logic: read existing registry value; compare exact type/value; set only when different. Distinguish resource exceptions (failure) from Test false (drift). Use Get-DscResource -Syntax to confirm properties for the installed module. Version resource modules and tests; validate both fresh and drifted nodes. Never use a generic Script resource to bypass safe typed resource validation unless justified; its TestScript must return a Boolean and SetScript must be safe.

```powershell
Get-DscResource | Select Name,Module,Version
Get-DscResource -Name Service -Syntax
# On server only, inspect optional WindowsFeature resource:
Get-DscResource -Name WindowsFeature -Syntax -ErrorAction SilentlyContinue
```

WindowsFeature resources can install/absent roles; apply only supported features on a lab, check reboot and dependencies. Service resource controls state/startup of named service, not service security descriptor or application-level health.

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
