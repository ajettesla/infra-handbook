# Windows handbook: reverse-order coverage review

**Chapter 00 · Further study 00.01 — Start here and course map**

[Main lesson](overview-complete.md) · [Course map](overview-complete.md#reading-order) · [Next: depth review and implementation queue →](windows-depth-review.md)

> 26 December 2026 · documentation review, live Windows lab pending. Scope: on-premises Windows 11 / Windows Server 2022 and 2025; keep existing optional hybrid/cloud content unchanged (repair obsolete links only). Review followed folders in reverse alphabetical order to avoid losing late topics, then indexed additions by learning order.

## Review inventory and changes

All original Windows topic Markdown books were read from the repository. The Windows-specific automated course and logging checks were updated for the consolidated paths and supplemental references; the generated logging table and CSV were reconciled. This records coverage gaps, what this revision added, and what still needs an independent lab or version-specific test. "Added" means written, not executed or exhaustive. Existing exercises are retained.

| Reverse order | Existing foundation | Missing or too brief | Added in this revision | Remaining depth / validation |
|---|---|---|---|---|
| storage | disk/pool lab, NTFS/ReFS, SMB | device-to-file mapping, DFS/FSRM, health tools | [storage operations](../../storage/docs/storage-complete.md) | multi-node DFS, failed-disk recovery and FSRM live test |
| services | SCM, service identity, first failure | whole command family, drivers/per-user services, service-object vs process | [service command map](../../services/docs/services-complete.md) | custom service lifecycle with supported lab app |
| server-roles | IIS/NPS/other role overview | dedicated role workflows, AD LDS/RMS, Hyper-V/cluster, print, WSUS/WDS | [role operations](../../server-roles/docs/roles-operations.md) | full installation projects on supported lab hosts, compatibility/licensing |
| security | protection, events/firewall | security layer map and effective-state checks | [security verification](../../security/docs/security-complete.md) | approved audit-only App Control and recovery-key procedure |
| scheduled-tasks | one scheduled report and events | all triggers, principal types, XML, COM, lifecycle, recurring and event tasks | [scheduler reference](../../scheduled-tasks/docs/task-scheduler-reference.md), [inventory](https://github.com/ajettesla/infra-handbook/blob/main/02-windows/scheduled-tasks/scripts/Get-TaskInventory.ps1) | live event/recurrence/managed account tests |
| remote-management | WMI, WinRM, RDP, SSH | transport/endpoint boundaries, cmdlets, remote verification | [management architecture](../../remote-management/docs/remote-management.md) | JEA constrained endpoint project and SSH config variants |
| registry | key/value types, auditing, services | hive views, tools, complete isolated value lifecycle | [registry lab](../../registry/docs/registry-complete.md) | supported system-state recovery and preference variants |
| recovery | role backups, performance | RPO/RTO, VSS, archive and backup monitoring | [recovery design](../../recovery/docs/recovery-complete.md) | restore each role under tested SLA |
| powershell | 10-part beginner course | engine/runspace, detailed language, command family catalog and automation | [language](../../powershell/docs/powershell-complete.md#13-powershell-execution-architecture-terminal-host-engine-and-os), [commands](../../powershell/docs/powershell-complete.md#111-find-every-command-available-to-your-windows-installation), [catalog script](https://github.com/ajettesla/infra-handbook/blob/main/02-windows/powershell/scripts/Get-CommandInventory.ps1) | full Windows and PS7 compatibility run; optional modules depend on installed roles |
| overview | 67-module course and lab | subsection navigation | [reference index](overview-complete.md) | maintain worksheet and links as future lessons grow |
| networking | extensive protocol/routing/DNS/DHCP/firewall book | separate operator tool workflow and live connection | [network tools](../../tools/docs/network-diagnostics.md) | role traffic and bounded capture on version-specific hosts |
| logging | extensive providers/IDs, Part 4.1 modes and sizing | automated retention/rotation/export/cleanup, format distinctions and verification | [log lifecycle](../../logging/docs/log-lifecycle.md), [health](https://github.com/ajettesla/infra-handbook/blob/main/02-windows/logging/scripts/Get-EventLogHealth.ps1), [export](https://github.com/ajettesla/infra-handbook/blob/main/02-windows/logging/scripts/Export-EventArchive.ps1) | real full rollover in custom isolated channel, scheduling and receiver recovery |
| labs | investigation workbook and network lab | end-to-end system tools and log automation | [capstone](../../labs/docs/labs-complete.md) | execute and record observed results |
| internals | kernel, memory, processes | structured diagnostics and interrupt/thread boundaries | [internals](../../internals/docs/internals-complete.md), [system tools](../../tools/docs/system-and-performance.md), [advanced tools](../../tools/docs/sysinternals.md) | WPA and approved driver/boot diagnostics |
| hybrid-identity | separate cloud/hybrid material | out of on-premises scope | link maintenance only; optional navigation | future separately authorized cloud course |
| forensics | source preservation and case | provenance, live vs historic and archive restore | [acquisition checklist](../../forensics/docs/forensics-complete.md) | offline image analysis with authorized tools |
| detections | catalogue and sequences | retention, missing/duplicate/out-of-order and join tests | [quality checks](../../detections/docs/detections-complete.md) | run positive/negative controls and parsers |
| collection | Sysmon, WEF, collectors | source/receiver checkpoint and failure gap | [collection lifecycle](../../collection/docs/collection-complete.md) | actual controlled outage/reconnect test |
| certificates | AD CS standalone book and issuance | operator's tool/command map, monitoring expiry vs binding | [certificate operations](../../certificates/docs/certificates-complete.md) | CA backup restore and end-to-end revocation |
| basics | OS and first lab | first-week inventory and tool navigation | [administrator checklist](../../basics/docs/01-server-basics.md) | Server Core/desktop comparison |
| authentication | LSA, Kerberos, NTLM, logon types | operator decision map | [authentication tools](../../authentication/docs/authentication-complete.md) | certificate and RDP/WinRM independent tests |
| ad-fs | federation/token/protocol book | operator inventory and scheduled reading | [federation operations](../../ad-fs/docs/ad-fs-complete.md) | real relying party app, WAP and token rollover |
| active-directory | extensive AD DS book | detailed standalone policy processing/operator workflow | [Group Policy](../../active-directory/docs/group-policy.md) | actual client processing, loopback and filtering project |
| accounts | SID, token, local/domain/service accounts | command/console mapping, identity/runtime checks | [account tools](../../accounts/docs/accounts-complete.md) | gMSA and permission negative controls |
| **New tools** | tools only referenced in other books | dedicated tool selection, architecture, GUI and CLI labs | [built-ins](../../tools/docs/system-and-performance.md), [network](../../tools/docs/network-diagnostics.md), [advanced](../../tools/docs/sysinternals.md) | verify availability across Core/desktop builds |

## Original follow-up backlog (historical review)

The following was the prior review. The implementation-project expansion below records which topics now have dedicated chapters; they still require live testing.

- Windows installer and app deployment: MSI/MSIX/servicing stacks, Windows Installer events and enterprise distribution on-premises; package lifecycle, rollback.
- Full OS lifecycle: setup/unattend, Sysprep, update servicing and offline images, WinRE and boot recovery lab.
- Deep platform internals: kernel objects, scheduler algorithms, drivers/I/O, ETW debugging and memory analysis with approved evidence.
- Enterprise identity: detailed GPO Preferences/loopback/WMI filtering practice; AD LDS application schema, AD RMS and complex multi-domain recovery.
- Full server application projects: IIS (ASP.NET, TLS, pool recycling and request trace), NPS/802.1X, DFSR/FSRM, print and Windows deployment, Hyper-V and clustering.
- Storage recovery: VSS, deduplication, iSCSI and storage migration/multipath, workload-specific backups.
- Advanced PowerShell: test-driven modules, runspace pools, DSC and JEA in version-specific projects. Read installed command help for every parameter set; dynamically generated catalog includes available commands, not every third-party command in existence.
- Retention automation: validate on real Windows, custom EVTX rollover, policy enforcement, privilege/lab archive tests, backup/hold approval and cleanup; production retention requires organization-specific decisions.
- Complete Windows live lab: 67-module worksheet plus these supplemental projects; a syntactically valid example is not an observed successful run.

## Completion standard

**A chapter is documented before it is considered lab-verified.**

```mermaid
flowchart LR
    A["Document architecture"] --> B["Describe configuration and identity"]
    B --> C["Perform isolated lab"]
    C --> D["Capture positive and negative evidence"]
    D --> E["Rollback and verify"]
    E --> F["Mark tested with build and observed result"]
```

For each component, explain purpose, inputs and outputs, owner/process, configuration/data locations, network/identity, GUI, PowerShell and supported native tools, logs and retention, verification with positive/negative controls and rollback. Record version and prerequisites, exact host and rights, source evidence, observed results and known limitations. Do not repair unrelated live systems or publish secrets to the repository. Review official vendor docs for version-specific flags and install requirements; the handbook is a learning reference, not a substitute for installed command help or approved production runbooks.

## Implementation project expansion

These projects extend the existing 67-module course without renumbering it. Use them after the relevant foundation chapters; implement only in the appropriate isolated lab. Every project is documentation-validated separately from live execution.

| Area | Projects |
|---|---|
| Installation and application deployment | [OS installation and Sysprep](../../basics/docs/windows-deployment.md) · [MSI/MSIX and servicing](../../basics/docs/windows-packaging-servicing.md) |
| Platform internals | [Drivers, kernel, memory and tracing](../../internals/docs/kernel-drivers-memory.md) |
| IIS | [Application pools, recycling and authentication](../../server-roles/docs/iis-implementation.md) |
| Virtualization and availability | [Hyper-V](../../server-roles/docs/hyper-v.md) · [Failover Clustering](../../server-roles/docs/failover-clustering.md) |
| PowerShell | [DSC](../../powershell/docs/dsc.md) · [JEA](../../powershell/docs/jea.md) · [Runspaces](../../powershell/docs/runspaces.md) |
| Storage | [iSCSI and dedup](../../storage/docs/iscsi-dedup.md) · [VSS and DFS Replication](../../storage/docs/vss-dfsr.md) |
| Directory roles | [AD LDS](../../active-directory/docs/ad-lds.md) · [AD RMS](../../active-directory/docs/ad-rms.md) |
| Policy | [Advanced Group Policy](../../active-directory/docs/group-policy-advanced.md) |
| Recovery | [Backup, bare metal and AD forest](../../recovery/docs/backup-bare-metal-forest.md) |



### Remaining depth and live verification

- Exercise each project on the exact supported server/client release, record build, command output, event IDs, observed result and rollback evidence. The 67-module worksheet remains unchanged; do not mark any project passed without evidence.
- Deployment: production-grade validated partition recipes, answer files per specific edition, supported PXE stack, deployment at scale, MSIX vendor package signing/testing and WSUS on-premises policy as supported. 
- Internals: scheduler/NUMA details, deeper kernel debugger and pool-tag investigation on authorized dumps; driver development is not equivalent to driver administration.
- IIS: application framework-specific deployments, high availability, custom Windows-auth SPNs and constrained delegation, certificate rotation and log archiving in a deployed site.
- Clustering and storage: test actual qualified shared-storage hardware, CSV and clustered Hyper-V, live migration, replica, multipath, dedup restore, DFSR data recovery.
- PowerShell: test DSC version-specific resources and local modern DSC config schema; role capability security review with actual endpoint identities; performance measurements across editions and cancellation cases.
- Identity: AD LDS replica/TLS and schema extensions, compatible AD RMS client/SQL, advanced GPO security settings and recovery of a multi-domain forest using current official guidance.
- Other areas outside this batch remain candidates, e.g. NPS/802.1X, FSRM quotas/file screening, print, full application and database recovery, broader tool and command coverage. No new cloud chapters included.
