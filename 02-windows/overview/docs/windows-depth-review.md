# Windows handbook — depth review and implementation queue

**Chapter 00 · Further study 00.02 — Start here and course map**

[Main lesson](overview-complete.md) · [Course map](overview-complete.md#reading-order) · [← Previous review](windows-coverage-review.md)

> 28 December 2026 · on-premises Windows only. The previous review covered breadth and missing projects; this review addresses the depth within each subject. The inventory uses the existing lesson content, headings and command examples across the numbered chapters, with targeted examination of networking, native tools and PowerShell. It is a working backlog, not a claim of a complete line-by-line technical revalidation. Existing material is not discarded. No Windows live labs were run for this revision.

## 1. Why listing commands is not enough

A command name is only the entrance to a subject. For example, saying that `netsh wlan show interfaces` shows wireless information leaves unanswered: What is netsh? What is its context? Which Windows service and API handle that command? What do a profile, SSID and BSSID mean? Which parameters are supported? Where are settings stored? How do we change just one setting, verify the result, reverse it, and find related evidence?

A long chapter with many short command tables is useful as a reference, but it does not replace a learning sequence. Expand one subsystem or utility at a time and link it to the surrounding architecture, avoiding unnecessary duplication. Keep original source folders and numbered reading guides stable.

```mermaid
flowchart TD
    A["Select one existing subsection"] --> B["Inventory its concepts and commands"]
    B --> C["Explain mechanism, component owners and data"]
    C --> D["Discover and teach parameters and output"]
    D --> E["Read baseline, run isolated lab, verify"]
    E --> F["Explain logging, failures and rollback"]
    F --> G["Link prerequisites and further reading"]
    G --> H["Validate docs, then run live lab"]
    H --> I["Choose next subsection"]
```

## 2. Required lesson depth

Every new or expanded subsection follows this acceptance checklist. Not every entry requires a separate heading, but the answers must be present when applicable.

| Requirement | What the reader should be able to explain or demonstrate |
|---|---|
| Definition and purpose | What problem does the component solve? What is it not? |
| Architecture | Which executable, process, service, driver, API or protocol owns the operation? Draw the actual flow. |
| Data and configuration | What are the objects, fields, properties, files, registry/API stores, policy layers, runtime values, persistence and permissions? |
| Command language | How do verb, object, parameter, parameter set, position, types, switches, options and local help work? |
| Options | Teach principal options by practical categories: list/filter/detail, create/change/delete, format/output, scope, validation and errors. Discover installed additional options rather than inventing unsupported ones. |
| Output interpretation | Include representative outputs with field explanations; label sample outputs as illustrative unless measured. Explain what proves the expected state and what does not. |
| Configuration | Show exact destination (file/path/store), syntax, permission and supported GUI/API/command methods; show initial state and resulting state. |
| Automation | Prefer structured objects and reliable checks; explain exit codes, error handling, idempotence [safe repeatability] and rollback. |
| Lab | Prerequisites, isolated setup, action, expected observations, verification, negative case, cleanup and restoration. |
| Security and visibility | What permissions are involved? Where do relevant records originate? Which logging or audit settings are prerequisites? What cannot be concluded from an event? |
| Troubleshooting | Work from observed symptoms, identify the first failing layer, and test rather than applying broad resets. |
| Navigation | Link directly to the preceding concept and related deeper lesson, and add the lesson to the numbered folder and course map. |
| Verification | Official references, supported build/edition, link/diagram checks, and honest live-test status. |

A complete command study is bounded by actual installed versions and modules. It cannot mean a timeless list of every command ever shipped on Windows. The goal is detailed coverage of the core command families, a way to discover every command and option on the reader's own machine, and role-specific lessons that teach additional commands in context.

## 3. Chapter-by-chapter depth backlog

The items below are specific **next expansion targets**. Some appear already in the existing lessons, but their breadth does not establish parameter-level or lab-verified depth. Read the linked existing lesson before expanding it; factor shared concepts into their owning chapter and link to them. Status **Queued** means deeper review and writing are pending, not necessarily that the subject is absent.

| Chapter and starting point | Expand next — one subsection at a time | Link to related material | Status |
|---|---|---|---|
| [00 Course map](overview-complete.md) | Define lesson completion, prerequisites, and evidence record; use numbered lessons plus independent lab worksheet. | [23 Workbook](../../labs/docs/labs-complete.md) | Depth method written |
| [01 Installation](../../basics/docs/01-server-basics.md) | UEFI/GPT partition creation, answer-file passes, WinPE, DISM image mount/apply/capture with parameters, MSI transforms and verbose installer logs, servicing stack/component store recovery. | [Deployment](../../basics/docs/windows-deployment.md) · [Packaging](../../basics/docs/windows-packaging-servicing.md) · [08 Storage](../../storage/docs/storage-complete.md) | Expanded first pass, live test pending |
| [02 Internals](../../internals/docs/internals-complete.md) | Follow process creation, thread scheduling, system calls, handle tables, object manager, virtual-to-physical address translation, paging faults, memory pools, IRPs, driver stacks and crash-dump debugging; explain counters and structures. | [Drivers and kernel](../../internals/docs/kernel-drivers-memory.md) · [16 Tools](../../tools/docs/system-and-performance.md) | Expanded first pass, live test pending |
| [03 PowerShell](../../powershell/docs/powershell-complete.md) | Start with command discovery/help, command precedence, parameter sets and binding, types and providers; next pipeline commands individually; then collections, functions, modules, error streams, APIs, remoting, scheduled automation, DSC/JEA/runspaces. | [Engine](../../powershell/docs/powershell-complete.md#13-powershell-execution-architecture-terminal-host-engine-and-os) · [Command reference](../../powershell/docs/powershell-complete.md#111-find-every-command-available-to-your-windows-installation) · [Terminal administration](../../powershell/docs/powershell-complete.md#14-linux-to-windows-command-map) | Expanded first pass, live test pending |
| [04 Accounts](../../accounts/docs/accounts-complete.md) | Compare SAM accounts, service identities, domain accounts, groups, SID history, token privileges/integrity and access checks. Teach `whoami /all` fields, local account cmdlets, `icacls` inheritance and effective permissions step by step. | [02 Internals](../../internals/docs/internals-complete.md) · [11 Authentication](../../authentication/docs/authentication-complete.md) | Expanded writing pass; live lab pending |
| [05 Services](../../services/docs/services-complete.md) | Service Control Manager RPC, service process vs shared svchost, entry points, start modes, delayed start/triggers, dependencies, recovery actions, service SID and managed accounts; compare `sc.exe qc/query/qfailure/qtriggerinfo` and CIM/PowerShell, preserve original settings. | [04 Accounts](../../accounts/docs/accounts-complete.md) · [07 Registry](../../registry/docs/registry-complete.md) · [17 Logging](../../logging/docs/logging.md) | Expanded writing pass; live lab pending |
| [06 Task Scheduler](../../scheduled-tasks/docs/scheduled-tasks-complete.md) | XML schema, principal/logon type, triggers/calendar/repetition/conditions, actions/arguments/working dir, instance policy, retry/missed tasks, exit vs scheduler result, event trace and history; all main `schtasks` and ScheduledTasks cmdlet parameters. | [Task reference](../../scheduled-tasks/docs/task-scheduler-reference.md) · [03 PowerShell](../../powershell/docs/powershell-complete.md) | Expanded first pass, live test pending |
| [07 Registry](../../registry/docs/registry-complete.md) | Hive load/unload, transaction logs and last-write metadata, API/view/redirection, value types and encoding, ACLs, `reg query/add/export/import/compare`, PowerShell Registry provider and safe persistence investigation. | [02 Internals](../../internals/docs/internals-complete.md) · [05 Services](../../services/docs/services-complete.md) · [21 Forensics](../../forensics/docs/forensics-complete.md) | Expanded first pass, live test pending |
| [08 Storage](../../storage/docs/storage-complete.md) | Disk sectors, partition tables, volume manager, NTFS MFT and allocation, USN journal, ACL and share access, `diskpart`, `fsutil`, `chkdsk` modes, Storage module, SMB dialect/signing/encryption, multipath/iSCSI, VSS writers; distinguish destructive commands. | [Disks and pools](../../storage/docs/disks-volumes-and-spaces.md) · [NTFS](../../storage/docs/ntfs-and-file-tools.md) · [SMB/FSRM](../../storage/docs/smb-file-services.md) · [iSCSI/dedup](../../storage/docs/iscsi-dedup.md) · [VSS/DFSR](../../storage/docs/vss-dfsr.md) | Expanded first pass, live test pending |
| [09 Networking](../../networking/docs/networking.md) | Address/route and neighbor diagnostics, TCP states and retransmission, IPv6, DHCP and DNS client/server configuration and options, Wi-Fi profile lifecycle, NAT/VPN/NPS, firewall and capture; separate command deep dives from protocol story. | [Netsh](../../tools/docs/netsh.md) · [Network diagnostics](../../tools/docs/network-diagnostics.md) · [15 Roles](../../server-roles/docs/roles-operations.md) | Four networking companion lessons written; Netsh and diagnostics linked |
| [10 AD DS / GPO](../../active-directory/docs/active-directory-complete.md) | LDAP naming and filters, schema/classes/attributes, partitions, DC locator, Global Catalog, replication metadata/topology, FSMO, trusts, OU delegation, GPO client-side extensions and precedence; `repadmin`, `dcdiag`, `nltest` and AD/GPO cmdlets with options and outputs. AD LDS and RMS retain separate labs. | [Group Policy](../../active-directory/docs/group-policy.md) · [Advanced GPO](../../active-directory/docs/group-policy-advanced.md) · [11 Authentication](../../authentication/docs/authentication-complete.md) | Expanded ten linked lessons; live validation pending |
| [11 Authentication](../../authentication/docs/authentication-complete.md) | Follow local sign-in first (Winlogon/LSASS/SAM), interactive and network logon, cached domain sign-in, Kerberos AS/TGS/AP exchange, ticket cache, PAC, SPN, delegation, NTLM challenge-response and restriction, LDAP bind vs SASL, defensive pass-the-hash/Kerberoasting evidence and mitigations without credential extraction. | [04 Accounts](../../accounts/docs/accounts-complete.md) · [10 AD](../../active-directory/docs/active-directory-complete.md) · [17 Logging](../../logging/docs/logging.md) | Seven linked lessons expanded; live validation pending |
| [12 AD CS](../../certificates/docs/certificates-complete.md) | Certificate fields and ASN.1 concepts, CSR, CA database, standalone vs enterprise CAs, templates and issuance policy, permissions, revocation/CRL/AIA/OCSP, cert stores, `certutil`/`certreq` inspection/request flows, renewal and protected keys. | [11 Authentication](../../authentication/docs/authentication-complete.md) · [13 AD FS](../../ad-fs/docs/ad-fs-complete.md) | Nine linked lessons; live validation pending |
| [13 AD FS](../../ad-fs/docs/ad-fs-complete.md) | Federation service and farm config, WID/SQL, endpoints, relying parties and claims provider trusts, SAML/WS-Fed/OIDC on-premises flows, claims rules, signing/decrypting/service certificates, metadata, token validation and auditing; PowerShell and safe rollover. | [12 Certificates](../../certificates/docs/certificates-complete.md) · [15 IIS](../../server-roles/docs/iis-implementation.md) | Nine linked lessons; live validation pending |
| [14 Remote management](../../remote-management/docs/remote-management.md) | WMI architecture, namespace/classes/providers/repository, WQL and CIM sessions, DCOM vs WS-Man, WinRM listeners/auth/TLS and endpoints, RDP NLA/security/connection lifecycle, SSH config, remote evidence; defensive investigation of unexpected WMI subscriptions. | [03 PowerShell](../../powershell/docs/powershell-complete.md) · [04 Accounts](../../accounts/docs/accounts-complete.md) · [09 Networking](../../networking/docs/networking.md) | Nine linked lessons; live validation pending |
| [15 Server roles](../../server-roles/docs/server-roles-complete.md) | Server Manager role and feature dependencies, DNS/DHCP/NPS/RRAS services, IIS HTTP.sys/request queues/app pool identities/configuration, Hyper-V switches/disks/VM lifecycle, clustering quorum/witness/resources/failover; command families by owner. | [Roles operations](../../server-roles/docs/roles-operations.md) · [IIS](../../server-roles/docs/iis-implementation.md) · [Hyper-V](../../server-roles/docs/hyper-v.md) · [Clustering](../../server-roles/docs/failover-clustering.md) · [Numbered role projects](../../15-server-roles/README.md) | Thirteen linked lessons; live validation pending |
| [16 Diagnostic tools](../../tools/docs/system-and-performance.md) | Teach each built-in utility individually, not as a catalog: netsh contexts, Resource Monitor tabs and TCP views, Task Manager, PerfMon counter types/instances/data collector sets (logman), Procmon filters, Process Explorer handles, Autoruns categories, pktmon and ETW. | [Netsh](../../tools/docs/netsh.md) · [Sysinternals](../../tools/docs/sysinternals.md) · [Network diagnostics](../../tools/docs/network-diagnostics.md) | Fourteen linked lessons; live validation pending |
| [17 Logging](../../logging/docs/logging.md) | Trace provider registration/manifests to channel/Event Log service/EVTX and ETW separately, event schema XML/rendered message, bookmarks, `wevtutil` and Get-WinEvent queries/XPath, auditpol and SACLs, retention/archive settings, missing-event troubleshooting with reproducible labs. | [Log lifecycle](../../logging/docs/log-lifecycle.md) · [Audit policy reference](../../logging/docs/audit-policy-reference.md) · [18 Collection](../../collection/docs/collection-complete.md) | Eleven linked lessons; depth pass written; live validation pending |
| [18 Collection](../../collection/docs/collection-complete.md) | WEF subscriptions source/collector initiation, WinRM and authentication/permissions, XML filters and delivery modes, bookmarks, collector sizing, buffering/rotation, restart/offline behavior, Sysmon configuration/event generation, structured pipeline vs transport and timestamps, SIEM arrival validation. | [17 Logging](../../logging/docs/logging.md) · [09 Networking](../../networking/docs/networking.md) | Ten linked lessons; depth pass written; live validation pending |
| [19 Security](../../security/docs/security-complete.md) | Policy stores and effective controls, firewall/WFP, Defender Antivirus and ASR, AppLocker/WDAC, Credential Guard/LSA protection, BitLocker key/recovery, LAPS, secure administrative access and policy verification; demonstrate authorized benign test evidence, avoid protective-control weakening. | [04 Accounts](../../accounts/docs/accounts-complete.md) · [10 GPO](../../active-directory/docs/group-policy.md) · [12 PKI](../../certificates/docs/certificates-complete.md) | Thirteen linked lessons; depth pass written; live validation pending |
| [20 Detections](../../detections/docs/detections-complete.md) | Event provenance and preconditions by technique, field-level XML interpretation, correlation keys, parent/child process and network context, false positives, baseline and detection tests, rules independent of SIEM vendor, missing telemetry and rule validation. | [17 Logging](../../logging/docs/logging.md) · [18 Collection](../../collection/docs/collection-complete.md) · [21 Forensics](../../forensics/docs/forensics-complete.md) | Queued |
| [21 Forensics](../../forensics/docs/forensics-complete.md) | Evidence preservation, EVTX and registry artifacts, Prefetch/Amcache/Shimcache limitations, USN/MFT, scheduled tasks/services, WMI, timestamps and process/identity/network correlation; distinguish artifact from proof and live response from offline acquisition. | [02 Internals](../../internals/docs/internals-complete.md) · [07 Registry](../../registry/docs/registry-complete.md) · [08 Storage](../../storage/docs/storage-complete.md) | Queued |
| [22 Recovery](../../recovery/docs/recovery-complete.md) | Backup types and retention, VSS and application consistency, Windows Server Backup/wbadmin options, file/volume/system state/bare-metal restoration, AD authoritative vs nonauthoritative restore and forest recovery, protected recovery credentials, measured RTO/RPO. | [Backup and forest recovery](../../recovery/docs/backup-bare-metal-forest.md) · [08 VSS](../../storage/docs/vss-dfsr.md) · [10 AD](../../active-directory/docs/active-directory-complete.md) | Queued |
| [23 Integrated labs](../../labs/docs/labs-complete.md) | Make each worksheet result repeatable using exact build, topology, baseline, commands, expected vs actual output, rollback test and evidence location; connect end-to-end DNS, identity, file, service, logs, collection and detection. | [Course map](overview-complete.md#reading-order) | Queued |
| [99 Optional hybrid identity](../../hybrid-identity/docs/hybrid-identity-complete.md) | Existing optional content outside the on-premises course; no cloud expansion. | — | Out of scope |

## 4. PowerShell expansion plan — writing pass completed

The [single main book](../../powershell/docs/powershell-complete.md) now integrates the earlier main book, language and engine, command reference and terminal administration. The original command reference identified many families but did not teach the principal parameters and outputs individually. The writing pass uses this expansion sequence within the consolidated book. Live examples remain to be validated and role-specific implementation continues in the owning chapters.

| Proposed sequence | Subsection to develop | Concrete completion criterion |
|---|---|---|
| 1 | Command discovery and help | Explain host vs engine, command types, precedence, module autoload, command syntax, `Get-Command -All/-Module/-Verb/-Noun/-CommandType`, `Get-Help -Full/-Detailed/-Examples/-Parameter`, parameter sets and binding, version-specific help and approved offline help. |
| 2 | Objects and the pipeline | Explain .NET types, properties, methods, `Get-Member`, enumeration, pipeline binding by value/property name, output/error streams; follow one object through a pipeline with expected intermediate objects. |
| 3 | Select, filter, sort and aggregate | Teach `Where-Object`, `Select-Object`, `Sort-Object`, `Group-Object`, `Measure-Object`, `ForEach-Object` individually, their major parameter sets and examples, duplicates, calculated properties and errors. |
| 4 | Providers and files | Explain drives/providers, paths, wildcard vs literal, hidden items, recursive depth, filtering, `Get-ChildItem` and item/content writers, ACLs, encodings and safe test directory; compare filesystem and registry providers. |
| 5 | Language | Variables, scope, operators, arrays, dictionaries, script blocks, control flow, functions, advanced parameters, validation, splatting, error handling, debugging and tests. |
| 6 | Modules and command families | Module discovery/import/versioning; core management, CIM, NetTCPIP, NetAdapter, firewall, storage, services, tasks, registry, Event Log, AD/GPO, DNS/DHCP with role-specific deep links. |
| 7 | Automation and remote execution | Native calls/exit codes, remoting and sessions, jobs, runspaces, throttling, logging, secure identity, script testing and scheduled tasks. |
| 8 | Advanced constrained administration | Build on current DSC/JEA/runspaces docs with version-specific projects, endpoint security, controlled state changes and recovery. |

The first subsection uses small commands and walks through installed help and parameter sets; the isolated experiments specify expected outcomes. Mark no lab as live-verified until it has been run. This procedure gives the reader the ability to learn commands beyond a memorized list. It also distinguishes Windows PowerShell 5.1 from PowerShell 7, avoiding false promises about compatibility.

## 5. Chapter 01 depth review, completed writing pass

The first main folder has been reviewed in reading order as requested. Its three existing lessons remain canonical; the new content is inserted next to the concepts it explains rather than appended as a second disconnected chapter.

| Lesson | Earlier gap | Added in this revision |
|---|---|---|
| [01 Server basics](../../basics/docs/01-server-basics.md) | Several native tools and inventory commands were only named; the relationship between OS, hardware, identity, role state and evidence was too brief | OS namespaces/process flow, systeminfo/MSInfo, CIM, virtualization inventory, boot layout, shell/identity/hostname, W32Time, local accounts, ServerManager feature parameters, SConfig, activation, eventcreate and MMC |
| [01.01 Deployment](../../basics/docs/windows-deployment.md) | Basic image/partition procedure without detailed command grammar, object/phase or boot-source explanations | Image formats/indexes, DiskPart/GPT, WinPE, DISM switches and read-only mount, answer-file precedence, Sysprep modes, capture/apply, BCDBoot/BCD/WinRE, PXE flow |
| [01.02 Servicing](../../basics/docs/windows-packaging-servicing.md) | Package and installer state introduced but parameter families and internal data/diagnostic models abbreviated | CBS/WinSxS, DISM and SFC options, WUSA/update/WSUS flow, offline state comparison, MSI tables/keys/context/options, MSIX manifest and registration/provisioning, logs/rollback |

Still to validate in an actual Windows lab: command output on supported builds, exact media/index selections, UEFI boot and recovery after apply, approved package compatibility and restoration. This pass covers the principal commands and operations for Chapter 01; it does not certify every historic switch or hardware/edition/installer scenario. Role-specific command families remain in their own chapters. No cloud chapter is added.

**Follow-on:** Chapters 01–19 have received their writing-depth passes (below); 20 Detection engineering is next. For each chapter, review all existing pages, teach one concept or tool at a time and complete navigation/validation before advancing.

## 6. Chapter 02 depth review, completed writing pass

Both existing lessons were expanded at the point where the reader encounters the mechanism, rather than adding a separate duplicate chapter.

| Lesson | Earlier gap | Added in this revision |
|---|---|---|
| [02 Boot, processes and performance](../../internals/docs/internals-complete.md) | Boot and diagnostics named components/counters without tracing their relationships, input/options and output | NT executive, system-call and mode transitions, firmware-to-session flow, BCD, object and handle lifecycle, sharing, cached/asynchronous I/O, process and thread creation/waits, native tasklist and process cmdlets, performance counter paths and data, BLG/CSV, typeperf/logman/relog, power and restart events |
| [02.01 Drivers, kernel and memory](../../internals/docs/kernel-drivers-memory.md) | Driver and memory mechanisms introduced without describing actual device/package state, request structure, address translation or trace workflow | IRQL/interrupts, PnP matching, driver service start types and IRPs, minifilters, PnPUtil/SetupAPI correlation, MMU/TLB/page tables, reserve/commit/touch/release, pagefile/pool counters, VMMap/RAMMap, ETW producer/session/consumer, bounded WPR recording, WPA analysis, dump policy and WinDbg commands |

Both lessons link directly to the numbered guide, related topics and Chapter 03. The live VM tests remain pending: actual boot evidence, handle-sharing result, process output, counter capture, PnP inventory, reserve/commit experiment, WPR trace, and approved-dump analysis. No production configuration or security policy is changed in these diagnostic labs. Further driver development and Windows API programming are separate advanced disciplines, not a claim of every internal Windows implementation detail.

## 7. Chapter 03 depth review, completed writing pass

The four foundational PowerShell files have been consolidated into a single 16-part book. The beginner report exercises, engine detail, command options and terminal labs are organized by subject in one reading path. Only DSC, JEA and runspaces remain as separate advanced implementation projects. Role-specific configuration remains in the corresponding Windows chapter.

| Lesson | Earlier gap | Added in this revision |
|---|---|---|
| [03 Main book](../../powershell/docs/powershell-complete.md) | Commands and objects introduced but little context for discovery, options and typed report boundaries | Help/grammar, engine startup, predictable synthetic pipeline, type conversion, provider paths, function contracts, scheduling and remoting architecture |
| [Main book — language/engine](../../powershell/docs/powershell-complete.md#13-powershell-execution-architecture-terminal-host-engine-and-os) | Binding, parsing, scoping and data boundaries were abbreviated | Host/process/runspace/AST, command precedence, binding order/metadata, parameter sets and common parameters, quoting, collections and operators, streaming and ETS, scope/closures, advanced functions, manifest lab, error records/streams, provider/CIM/serialization, jobs and debugging |
| [Main book — command reference](../../powershell/docs/powershell-complete.md#111-find-every-command-available-to-your-windows-installation) | Tables listed utility names without detailed options or concrete transformations | Individual Get-Member, Where, ForEach, Sort, Select, Group, Measure, Compare, Tee; output/formatting, dates/text/variables, item/content/provider commands, file and registry labs, CSV/JSON/CLIXML/XML/archive round-trip, module/script operations, CIM/services/tasks/storage/network and role links |
| [Main book — terminal administration](../../powershell/docs/powershell-complete.md#14-linux-to-windows-command-map) | Missing a coherent Linux-to-Windows daily administration guide | CMD and PowerShell comparison; grep and regex in Part 4; chmod/chown equivalents and local accounts; DiskPart and Storage; processes, zombies, CPU sampling, jobs, services; sockets/PIDs, network configuration, packet capture; EVTX/text logs and background writers; WinGet, Chocolatey and PowerShell modules; labs, diagrams and role chapter links |
| [03.01 DSC](../../powershell/docs/dsc.md) | Resource state and version distinctions only introductory | Resource schema/cmdlet options, compilation/node identity/dependency graph, LCM timing and modes, status and drift evidence, direct resource read/test, modern schema and CLI inspection |
| [03.02 JEA](../../powershell/docs/jea.md) | Endpoint roles and transcript ownership lacked detail | Four authorization boundaries, role files/options, actual identity/permissions, protected transcript directory and SYSTEM writer, positive/negative test matrix, secure deployment and rollback |
| [03.03 Runspaces](../../powershell/docs/runspaces.md) | Pool example without extensive parameter and lifecycle explanation | Execution boundaries, AddCommand/AddParameter API, async lifecycle and queues, result verification by path, job parameters, concurrency measurements and hosting |

The local command-inventory script now supports optional declared syntax and metadata status. The book test script recognizes the four lesson files and includes command-inventory and synthetic pipeline checks; classic DSC parser coverage requires explicit opt-in in its supported 5.1 environment. Neither PowerShell nor a Windows VM is available in the static editing environment, so the parser/runtime tests remain pending. No claim is made that every historical cmdlet and optional module is covered; role-specific families are expanded in their owning chapters, while the inventory discovers commands on the actual installed host. No cloud content was added.

**Next in order:** [04 Accounts and permissions](../../accounts/docs/accounts-complete.md).

## 8. Chapter 04 depth review, completed writing pass

One integrated twelve-part book now starts with local accounts instead of assuming a domain or audit policy. No separate duplicate account chapter is required.

| Earlier gap | Added |
|---|---|
| Identity and authority | SAM/LSA/LSASS, SID/RID/GUID, profile versus account, local user/group lifecycle, credential boundaries |
| Token and authorization | Logon sessions, process/thread tokens, UAC, mandatory integrity, privilege state, actual policy export |
| File permissions | Security descriptor and SDDL, access masks, ordered ACE evaluation, inheritance, icacls save/grant/restore, PowerShell ACL API |
| Hands-on results | Two standard test users and a role group, real positive/negative access operations, existing handle and token-refresh boundaries, exact cleanup |
| Workload and domain identities | Built-in and virtual service identities, task principal, local/network checks, AD scopes/AGDLP, gMSA/KDS and protected-account behavior (domain labs deferred) |
| Evidence and operations | Audit prerequisites, actor/target SID distinctions, read-only account and privileged-group reviews, troubleshooting and linked next chapter |

All changes are in [Chapter 04](../../accounts/docs/accounts-complete.md); its [numbered guide](../../04-accounts/README.md) links specific parts. The controlled local lab, native commands and later domain exercises need actual Windows validation; the chapter does not claim exhaustive coverage of all Windows APIs or live test results.

**Next in order:** [05 Windows services](../../services/docs/services-complete.md).

## 9. Chapter 05 depth review, completed writing pass

The repeated sections on identity, dependency and recovery were reorganized into twelve parts in [one main service book](../../services/docs/services-complete.md).

| Earlier gap | Added |
|---|---|
| Background work and architecture | SCM database, RPC and Win32 function families, ServiceMain/dispatcher/control handler, status and session 0 |
| Command discovery and configuration | Get-Service, CIM/WQL fields, native sc.exe options, query pagination, startup masks/flags, registry representation |
| Process and resource boundaries | Own/shared host, Svchost DLLs, per-user and driver services, PID/token/socket mapping; service-object SDDL versus resource ACLs |
| Implementation | Complete C# ServiceBase synthetic workload, protected binary and separate data ACL, LocalService plus service SID, bounded start/stop and independent heartbeat probe |
| Lifecycle | Controlled start-type restore, dependency direction and syntax, trigger metadata lab, recovery/flag semantics and optional single bounded restart test |
| Evidence | SCM and Security audit prerequisites, custom Application source, text log rotation test, XML field filtering, collection boundary |
| Operations | Inventory, health automation, remote protocols, package lifecycle, troubleshooting first failure and exact scoped cleanup |

The [numbered service guide](../../05-services/README.md) links specific parts. Real OS services are inspection-only; mutation demonstrations use the new disposable service. Compilation, live native/PowerShell commands and the optional recovery/audit experiments remain to be validated on Windows. No cloud topic was added.

**Next in order:** [06 Task Scheduler](../../scheduled-tasks/docs/scheduled-tasks-complete.md).

## 10. Chapter 06 depth review, completed writing pass

The [core book](../../scheduled-tasks/docs/scheduled-tasks-complete.md) has twelve parts; the existing [06.01 implementation guide](../../scheduled-tasks/docs/task-scheduler-reference.md) is now a separate XML, COM and event-triggered project instead of a repeated introduction.

| Earlier gap | Added |
|---|---|
| Architecture | Schedule service, API boundary, definition, occurrence, instance and process; registered task files and TaskCache inspection |
| Command line | ScheduledTasks cmdlet parameters, CIM objects, native schtasks.exe operations and options, folder-aware COM queries |
| Configuration | Trigger families, time and repetition, identity/logon types, ACLs, actions, working directories, concurrency, retry and power conditions |
| Timed implementation | Standalone report and stale-file rejection, unique limited task, independent timed/manual output checks, exact state restoration and cleanup |
| Event-driven implementation | XML examples, COM constants and methods, validation-only registration, narrow event subscription, positive and negative records, separate output proof |
| Evidence and operations | Operational and Security channel mapping, instance correlation, last result codes, inventory, troubleshooting and scoped rollback |

The [numbered reading guide](../../06-scheduled-tasks/README.md) joins the main book and advanced project. Live Windows validation remains pending; examples and diagrams are documentation, not claimed lab results.

**Next in order:** [07 Registry](../../registry/docs/registry-complete.md).

## 11. Chapter 07 depth review, completed writing pass

The [main Registry book](../../registry/docs/registry-complete.md) replaces repeated introductions and combines the configuration story into twelve parts. The new [07.01 implementation project](../../registry/docs/registry-implementation.md) isolates advanced experiments.

| Earlier gap | Added |
|---|---|
| Architecture and persistence | Configuration Manager, handle access, hive storage and recovery logs, disk flush versus logical visibility, namespace and control sets |
| Types and views | All registry type constants and encoding, raw versus expanded data, absent vs unnamed vs zero, WOW64 redirector vs legacy virtualization |
| Terminal administration | reg.exe verbs/options, text filtering, native status codes, PowerShell provider operations, typed objects and exact value state |
| Security | Key ACL and API rights, inherited descriptors, actual permitted/denied/restored write on an owned child key |
| Consumer contract | Typed reader, cache and reload, missing and invalid-type negative controls, service/task identity and policy ownership |
| Change evidence | Scoped Registry audit policy and SACL, exact 4657 XML filters, Procmon and Sysmon limitations, read-only startup investigation |
| Recovery and APIs | Text merge versus exact typed rollback; Win32 FILETIME and change notifications, explicit 32-/64-bit .NET views, binary save/load/unload/restore |

The [numbered reading guide](../../07-registry/README.md) links both files in learning order. Labs use only unique disposable keys and never modify production components. Native API compilation, registry accesses, audit records and hive restoration require live Windows validation.

**Next in order:** [08 Storage](../../storage/docs/storage-complete.md) — writing pass completed (see progress below).

### Storage depth pass

| Gap | Improvement |
|---|---|
| Disk-to-file architecture | [08.03](../../storage/docs/disks-volumes-and-spaces.md) covers device geometry, driver path, GPT, volume/mount mapping |
| Terminal administration | DiskPart focus and options, Storage module, guarded local disk growth and mirror labs, cache/reliability and repair modes |
| Filesystem behavior | [08.04](../../storage/docs/ntfs-and-file-tools.md) covers MFT/metadata/data runs, streams, hard links, sparse data, USN vs Security logs, Robocopy, scoped file audit |
| Network file service | [08.05](../../storage/docs/smb-file-services.md) covers SMB handshake/authentication, session/tree/handle, share and NTFS tests, server/client commands, signing/encryption, FSRM quota/screen |
| Advanced projects | Existing iSCSI/dedup and VSS/DFSR lessons retained, with command parameters, role health and diagnostic paths |
| Evidence | Read-only health snapshot script, bounded System event candidate query, Security audit settings linked to Chapter 17.02 |

Core lessons are read locally before domain-dependent projects. All command examples and scripts remain subject to live Windows validation.

### Networking depth pass

| Gap | Improvement |
|---|---|
| Driver/route architecture | [09.01](../../networking/docs/interfaces-routing.md): binding and adapter identity, offloads, route selection/stores, IPv6 and guarded alias |
| Transport | [09.02](../../networking/docs/transport-capture.md): TCP state/sequence/window, dynamic ports, native socket commands, bounded capture |
| Name and address services | [09.03](../../networking/docs/dns-dhcp-implementation.md): zone types, resolver and dynamic updates, DNS test zone, DHCP lease/options/relay and log fields |
| Traffic and identity | [09.04](../../networking/docs/firewall-vpn-routing.md): WFP, effective local/GPO firewall, audit event mappings, NAT/forwarding, NPS and VPN |
| Automation and navigation | [Numbered read order](../../09-networking/README.md), read-only snapshot and syntax checker across all five lessons |

The original ten-part networking story remains intact. Labs require live Windows validation.

### Active Directory and Group Policy depth pass

| Gap | Improvement |
|---|---|
| Engine and query semantics | [10.01](../../active-directory/docs/directory-engine-ldap.md): ESE/NC/schema, RootDSE, LDAP filter operators, direct signed queries, LDP, LDIFDE |
| Domain administration | [10.02](../../active-directory/docs/identity-lifecycle.md): scoped provisioning, attribute operations, group scope/identity, disabled-user PSO lab, delegation |
| Replication and trusts | [10.03](../../active-directory/docs/replication-topology.md): locator, change metadata, repadmin/dcdiag, two-DC marker, site topology, trust and RODC |
| Audit/operations | [10.04](../../active-directory/docs/directory-audit-operations.md): per-producer evidence, scoped 5136, XML, LDAP signing/diagnostics, read-only inventory |
| GPO | [10.05](../../active-directory/docs/group-policy.md) and [10.06](../../active-directory/docs/group-policy-advanced.md): GPC/GPT versions, CSEs, command options, pilot audit policy, safe filtering before linking |
| Role projects | [10.07 AD LDS](../../active-directory/docs/ad-lds.md) and [10.08 AD RMS](../../active-directory/docs/ad-rms.md): storage/protocol, instance/service and application-level evidence |
| Course flow | [Numbered chapter guide](../../10-active-directory/README.md), [10.09 checklist](../../active-directory/docs/ad-lab-checklist.md) replacing duplicated walkthroughs with linked verification |

The original main sections 1–25 are retained. Older repeated walkthroughs are consolidated into the linked checklist and new in-depth lessons. Certificate-dependent labs require later prerequisites. Live Windows validation remains pending.

### Windows authentication depth pass

| Gap | Improvement |
|---|---|
| Local sign-in and logon sessions | [11.01](../../authentication/docs/local-logon-sessions.md): Winlogon, LSA, SAM, credential providers, tokens, logon types and cached domain logon. |
| Kerberos and ticket lifecycle | [11.02](../../authentication/docs/kerberos-ticket-lifecycle.md): AS/TGS/AP, keys, SPNs, ticket cache, policy, errors and klist/setspn. |
| NTLM, Negotiate and trust | [11.03](../../authentication/docs/ntlm-negotiate.md): Challenge/response, SSPI negotiation, Netlogon, signing and staged NTLM reduction. |
| Service authentication and delegation | [11.04](../../authentication/docs/service-authentication-delegation.md): SMB, LDAP, IIS, RDP, WinRM, SSH, NPS, SPN configuration and double-hop. |
| Credential protection | [11.05](../../authentication/docs/credential-protection.md): Saved credentials, DPAPI, smart cards, Windows Hello, LSA protection and Credential Guard. |
| Authentication auditing and investigation | [11.06](../../authentication/docs/authentication-evidence.md): Audit policy, event IDs, XML fields, correlation, missing events and defensive investigation. |

The [numbered guide](../../11-authentication/README.md) links the six companion lessons and the read-only evidence script. Repeated NTLM explanations have been consolidated into the guide and dedicated NTLM lesson. Live Windows validation remains pending.

### Active Directory Certificate Services depth pass

| Gap | Improvement |
|---|---|
| Cryptography, X.509 and stores | [12.01](../../certificates/docs/crypto-trust-stores.md): Hash/signature/key exchange/TLS, ASN.1, OIDs, file formats, CNG/CSP/KSP and certificate stores. |
| CA architecture and deployment | [12.02](../../certificates/docs/ca-architecture-deployment.md): CertSvc, database, CAPolicy.inf, standalone and enterprise CAs, one-tier and offline-root two-tier implementation. |
| Templates and enrollment | [12.03](../../certificates/docs/templates-enrollment.md): Template tabs and AD attributes, permissions, INF request, approval, autoenrollment and renewal. |
| Publication and revocation | [12.04](../../certificates/docs/publication-revocation.md): AIA/CDP, CRLs, HTTP distribution, delta/OCSP, client validation and URL transitions. |
| Certificate-consuming services | [12.05](../../certificates/docs/certificate-service-bindings.md): IIS, LDAPS, RDP, WinRM, smart cards, NPS/EAP-TLS, AD FS, CEP/CES, NDES and Web Enrollment. |
| Terminal command reference | [12.06](../../certificates/docs/certificate-command-reference.md): certutil, certreq, PKI provider and cmdlets, CA database, registry and administration commands. |
| Audit and security | [12.07](../../certificates/docs/certificate-audit-security.md): All 33 CA event IDs 4868–4900, two audit layers, mask, SACLs, SIEM joins and configuration risks. |
| Operations and recovery | [12.08](../../certificates/docs/pki-operations-recovery.md): Renewal, inventory, backup, migration, recovery, key archival, decommission and capstone. |

The original foundation retains the lab topology while repeated appendices are consolidated into eight implementation lessons. The [numbered guide](../../12-certificates/README.md) and read-only expiry/audit metadata script link the chapter to authentication, AD, services, logging and recovery. Live Windows validation remains pending.

### Active Directory Federation Services depth pass

| Lesson | Learning goal |
|---|---|
| [13.01 Federation fundamentals](../../ad-fs/docs/federation-fundamentals.md) | AD DS vs AD FS, IdP, STS, authentication, authorization, sessions, trust and tokens. |
| [13.02 Farm architecture and deployment](../../ad-fs/docs/farm-architecture-deployment.md) | HTTP.sys, WID/SQL, gMSA, KDS, SPN, DNS, TLS and first farm. |
| [13.03 SAML and WS-Federation trusts](../../ad-fs/docs/saml-wsfed-trusts.md) | Bindings, metadata, identifiers, ACS, trust setup, claims providers and token validation. |
| [13.04 OAuth/OIDC and application groups](../../ad-fs/docs/oauth-oidc-appgroups.md) | Authorization code/PKCE, discovery/JWKS, client/API setup, grants and callback validation. |
| [13.05 Claims and authentication policy](../../ad-fs/docs/claims-authentication-policy.md) | Acceptance/issuance rules, LDAP claims, access control, roles, MFA, WIA and sessions. |
| [13.06 WAP and farm availability](../../ad-fs/docs/wap-scale-network.md) | Split DNS, ports, proxy trust and app publication, secondary nodes and load balancing. |
| [13.07 Federation auditing and security](../../ad-fs/docs/federation-audit-security.md) | Audit rights, policy, 1200–1207, request evidence, SIEM correlation and defense. |
| [13.08 Operations and recovery](../../ad-fs/docs/federation-operations-recovery.md) | TLS/signing rollover, cmdlet inventory, health script, backup, restore and capstone. |

The [numbered guide](../../13-ad-fs/README.md) links the eight in-depth companion lessons and local read-only health script. Repeated walkthroughs were consolidated. The scope is on-premises AD FS and WAP; actual applications, farm operations and recovery remain live lab validation tasks.

### Remote management depth pass

| Lesson | Learning goal |
|---|---|
| [14.01 RPC, DCOM, SMB and MMC](../../remote-management/docs/rpc-dcom-smb.md) | Endpoint mapper, dynamic ports, COM access, named pipes, native administrative interfaces and firewall scope. |
| [14.02 WMI, CIM and WQL](../../remote-management/docs/wmi-cim-wql.md) | Providers, namespaces, class/method discovery, WQL filters, CIM sessions, permissions and event subscriptions. |
| [14.03 WinRM and WS-Management](../../remote-management/docs/winrm-wsman.md) | Listener, HTTP.sys, auth, HTTPS, WSMan provider and role/transport permission. |
| [14.04 PowerShell remoting](../../remote-management/docs/powershell-remoting.md) | PSRP, runspaces, serialized objects, jobs, file transfers, session options and second hop. |
| [14.05 RDP and RDS](../../remote-management/docs/rdp-rds.md) | NLA, logon rights, certificate binding, session states, gateway and server roles. |
| [14.06 Windows OpenSSH](../../remote-management/docs/windows-openssh.md) | Capabilities, sshd config, host/user keys, ACLs, SFTP and PSRP subsystem. |
| [14.07 Delegated automation](../../remote-management/docs/delegated-automation.md) | JEA role exercise, PowerShell orchestration, Ansible, scheduled inventory and protected evidence. |
| [14.08 Remote management auditing](../../remote-management/docs/remote-management-audit.md) | Audit policy, event ID and channel map, logging, field correlation, firewall retention and SIEM. |

The original repeated walkthrough was consolidated into the foundation and eight focused lessons. The [numbered guide](../../14-remote-management/README.md) links the read-only local health script and the existing JEA/PowerShell, logging and networking projects. Actual Windows, SSH, RDP and Ansible operation tests remain pending.

### Server roles depth pass

| Lesson | Learning goal |
|---|---|
| [15.01 Role operations](../../server-roles/docs/roles-operations.md) | Feature dependencies, Server Manager, DISM, lifecycle and verification. |
| [15.02 IIS](../../server-roles/docs/iis-implementation.md) | HTTP.sys, pool lifecycle, apps versus virtual directories, configuration, HTTPS and authentication. |
| [15.03 Hyper-V](../../server-roles/docs/hyper-v.md) | VM and network architecture, VHDX chains, metering, migration, replica and backup. |
| [15.04 Failover Clustering](../../server-roles/docs/failover-clustering.md) | Quorum, witness, storage, dependency inspection, failover and maintenance. |
| [15.05 NPS and RADIUS](../../server-roles/docs/nps-radius.md) | Network access protocol, policy evaluation, EAP-TLS, accounting and audit decisions. |
| [15.06 RRAS VPN and routing](../../server-roles/docs/rras-vpn.md) | IKEv2/SSTP tunnels, address pools, NPS authorization, return routes and client evidence. |
| [15.07 Print Services](../../server-roles/docs/print-services.md) | Queue, drivers, spool data, ports, remote printing and event evidence. |
| [15.08 WSUS update management](../../server-roles/docs/wsus-update-management.md) | Metadata, content, approval, pilot policy, update installation, TLS and servicing logs. |
| [15.09 WDS and PXE deployment](../../server-roles/docs/wds-pxe-deployment.md) | Firmware network boot, DHCP, custom WinPE and version-dependent support. |
| [15.10 RDS deployment](../../server-roles/docs/rds-deployment.md) | Broker, Web Access, Session Host, collections, Gateway, CALs and client sessions. |
| [15.11 Network Load Balancing](../../server-roles/docs/network-load-balancing.md) | Shared VIP/MAC, port rules, affinity, convergence, client test and drain. |
| [15.12 Role audit and operations](../../server-roles/docs/role-audit-operations.md) | Local logs, audit policy, retention, event IDs, SIEM correlation and snapshot. |


The main role book was consolidated; eight new focused lessons, three expanded implementation projects and a read-only local snapshot are linked in the [numbered guide](../../15-server-roles/README.md). Cloud content remains in the separate optional appendix. WSUS and WDS version support is explicitly bounded; actual licensing, role operation and recovery tests remain pending.

### Diagnostic tools depth pass

| Lesson | Learning goal |
|---|---|
| [16.01 Network diagnostics](../../tools/docs/network-diagnostics.md) | Native CLI and GUI connection workflow, separate socket and packet evidence. |
| [16.02 Sysinternals overview](../../tools/docs/sysinternals.md) | Select appropriate tool and understand evidence boundaries. |
| [16.03 Netsh](../../tools/docs/netsh.md) | Context and parameter grammar, Wi-Fi, IP, filtering, proxy and tracing. |
| [16.04 Processes, Task Manager, Process Explorer and Handle](../../tools/docs/process-and-handles.md) | Process/thread lifetime, native CLI flags, tokens, PID reuse, open file handle lab. |
| [16.05 Resource Monitor, RAMMap and VMMap](../../tools/docs/resource-memory.md) | Memory accounting, all Resource Monitor tabs, physical versus virtual memory, bounded allocation lab. |
| [16.06 PerfMon, PDH and background counter collection](../../tools/docs/performance-counters.md) | Counter types, instances, sampling, logman, typeperf, BLG, rotation, relog and collector diagnosis. |
| [16.07 Process Monitor file and registry tracing](../../tools/docs/procmon-file-registry.md) | Capture components, filter logic, operation status, PML, CLI and audit correlation. |
| [16.08 Socket and packet capture tools](../../tools/docs/socket-packet-tools.md) | TCP state, netstat flags, TCPView, Pktmon, filters, ETL/PCAPNG, Wireshark and tshark. |
| [16.09 ETW, WPR and WPA](../../tools/docs/etw-wpr-wpa.md) | Providers, sessions, buffers, keywords, event loss, recording profile and timeline analysis. |
| [16.10 Autoruns, Sigcheck and inventory tools](../../tools/docs/autoruns-integrity.md) | Autostart categories, launch versus configuration, hashes/signatures and Sysinternals inventory. |
| [16.11 System, device and driver diagnostics](../../tools/docs/system-device-diagnostics.md) | PnP, Driver Store, device status, SetupAPI, Reliability Monitor and repair boundaries. |
| [16.12 Crash dumps, ProcDump and WinDbg](../../tools/docs/crash-dump-debugging.md) | Mini dump, WER, debugger symbols, stacks and evidence handling. |
| [16.13 Diagnostic operations and automation](../../tools/docs/diagnostic-operations.md) | End-to-end troubleshooting, bounded read-only script, SIEM gaps, artifacts and rollback. |

The [numbered guide](../../16-tools/README.md) includes ten focused new lessons linked to the earlier four. The read-only snapshot, packet and performance examples are bounded; crash dumps require explicit authorization. All live Windows tests remain pending.

## Chapter 17: logging and auditing depth expansion

The existing eight-part book, 60-subcategory / 425-row audit reference and lifecycle guide remain the core. Read the [numbered Chapter 17 guide](../../17-logging/README.md) in sequence.

| Lesson | Added depth |
|---|---|
| [17.03 Event Log architecture: providers, ETW, channels and EVTX](../../logging/docs/event-log-architecture.md) | Producer APIs, provider metadata, channel types, EVTX and ETL boundaries, private test source. |
| [17.04 Event Viewer, wevtutil, PowerShell and XPath](../../logging/docs/event-query-tools.md) | Native command families, structured XML, named field queries, subscriptions and bookmarks. |
| [17.05 Effective audit policy, GPO, per-user settings and rollback](../../logging/docs/audit-policy-implementation.md) | Effective and authored policy, S/F conditions, GPO precedence, scoped test and exact restoration. |
| [17.06 Object access auditing, SACLs, access masks and handles](../../logging/docs/object-access-auditing.md) | DACL versus SACL, access masks and rights, NTFS and Registry tests, AD and SMB evidence. |
| [17.07 Event fields, logon types, status codes and correlation](../../logging/docs/event-field-correlation.md) | Actor versus target, record identity, logon types, NTSTATUS, process and account joins. |
| [17.08 All 60 audit subcategories: practical generation and observation](../../logging/docs/audit-generation-labs.md) | Every listed subcategory has a safe exercise or conditional observation with host and selected IDs; the full catalogue remains authoritative. |
| [17.09 Channel retention, rollover, exports and capacity planning](../../logging/docs/channel-retention-lab.md) | Bounded private-channel overwrite experiment, export hashes, capacity and backlog estimates. |
| [17.10 Missing-event investigation and read-only automation](../../logging/docs/logging-investigation.md) | Source-to-parser diagnosis, precise status and bounded metadata/audit-policy snapshot script. |

All Windows examples remain draft/live-validation pending. The static checks protect navigation and existing catalogue coverage; they do not establish that every event is generated on every Windows build.

## Chapter 18: Windows log collection depth expansion

The [numbered guide](../../18-collection/README.md) retains the original collection book and 30 Sysmon definitions. Nine implementation lessons teach on-premises collection from the local source to a validated receipt.

| Lesson | Added depth |
|---|---|
| [18.01 Collection architecture: source, reader, transport and receiver](../../collection/docs/collection-architecture.md) | Event Log versus application file path, selection, permissions, transport, receiver and source identity. |
| [18.02 WinRM, WS-Man, Kerberos and HTTPS identity](../../collection/docs/wef-transport-security.md) | WS-Man/WinRM, actual machine account authorization, Kerberos and HTTPS certificate boundaries. |
| [18.03 WEF implementation: source and collector initiated subscriptions](../../collection/docs/wef-subscriptions.md) | Domain three-machine lab, scoped group/GPO, full subscription XML template, positive and negative markers, collector-initiated alternative. |
| [18.04 WEF subscription XML, filters, delivery and runtime](../../collection/docs/wef-subscription-operations.md) | QueryList, wecutil lifecycle, active source runtime, delivery settings and distinct heartbeat, refresh and batch intervals. |
| [18.05 Sysmon internals, configuration and event generation](../../collection/docs/sysmon-implementation.md) | Sensor driver/service, version and schema, include/exclude, targeted lab rules and all event families. |
| [18.06 Agent and gateway pipelines: OpenTelemetry, Bindplane and Splunk](../../collection/docs/agent-pipeline.md) | Separate endpoint and gateway configs, receiver/processors/exporter/storage, secure transport and managed agent context. |
| [18.07 Windows file input, rotation, parsers and syslog relay](../../collection/docs/file-log-collection.md) | Role files, byte offsets, file rotation, multiline and encoding, JSON-lines lab and explicitly framed syslog. |
| [18.08 Collection reliability, queues, capacity and high availability](../../collection/docs/collection-reliability.md) | Source versus queue durability, throughput/catch-up, sizing, duplicates, outage and HA test boundaries. |
| [18.09 End-to-end validation, parser fields and troubleshooting automation](../../collection/docs/collection-validation.md) | Bounded read-only marker evidence script, field mapping and latency, source-to-receiver acceptance. |

Existing cloud-product references remain boundary links; the new implementation lessons stay on-premises. YAML/XML examples and script guards have static checks; executable Windows and collector-version validation still pending.

## Chapter 19: Host and domain protection depth expansion

The [numbered guide](../../19-security/README.md) links the original book, twelve implementation lessons, a machine-readable ASR catalogue and a read-only local posture snapshot. Scope remains on-premises.

| Lesson | Added depth |
|---|---|
| [19.01 Protection architecture and effective policy](../../security/docs/protection-architecture.md) | Follow boot, identity, code, file and network decisions; establish policy ownership and runtime checks. |
| [19.02 Defender Antivirus: engine, command line, scans and logs](../../security/docs/defender-antivirus.md) | Service, drivers, AMSI, intelligence updates, MpCmdRun and safe scan evidence. |
| [19.03 ASR, Controlled Folder Access and Exploit Protection](../../security/docs/attack-surface-protection.md) | 19-rule GUID catalogue, configuration modes, benign audit pilot and mitigation events. |
| [19.04 Windows Firewall, WFP and IPsec](../../security/docs/firewall-wfp.md) | Filtering layers, profile and rule stores, PowerShell conditions, named connection test and event IDs. |
| [19.05 AppLocker application policy](../../security/docs/applocker.md) | Rule collections, publisher/path/hash, audit-only policy and test results. |
| [19.06 App Control for Business and Code Integrity](../../security/docs/app-control-code-integrity.md) | Base and supplemental policies, ConfigCI, CiTool, audit policy compilation and Code Integrity evidence. |
| [19.07 Credential Guard, LSA protection, VBS and HVCI](../../security/docs/credential-kernel-protection.md) | Runtime CIM, protected processes, hardware requirements and safe policy pilot. |
| [19.08 Secure Boot, TPM, BitLocker and EFS](../../security/docs/boot-disk-encryption.md) | Trust and measurement, key hierarchy, volume lab and recovery custody. |
| [19.09 Windows LAPS and delegated password recovery](../../security/docs/windows-laps.md) | Schema, OU rights, backup, encryption, policy and rotation evidence without password export. |
| [19.10 Active Directory and domain hardening](../../security/docs/domain-hardening.md) | Admin roles, protocols, scoped GPO, SMB signing lab and directory evidence. |
| [19.11 Servicing, updates and patch verification](../../security/docs/patch-management.md) | WUA and CBS internals, WSUS scope, package and history commands, validation after reboot. |
| [19.12 Security baseline and verification automation](../../security/docs/baseline-validation.md) | Policy stores, read-only inventory and local-to-SIEM evidence acceptance. |

Live Windows functionality, role compatibility and event generation remain pending lab validation.

## 12. Current progress

- **16.03 — [Netsh from first principles](../../tools/docs/netsh.md):** documented; live Windows lab pending. Includes command hierarchy, architecture diagrams, configuration stores, interface settings, authorized single-profile Wi-Fi key inspection, firewall, proxy, HTTP.sys, Winsock, bounded tracing and automation. The chapter includes Microsoft references. It is a principle-based guide to major installed contexts rather than an exhaustive historical syntax index.
- **01 — Installation and Windows basics:** first depth expansion written across all three existing lessons; live Windows tests pending.
- **02 — Windows internals:** first depth expansion written across both existing lessons, including navigation and experiments; live Windows tests pending.
- **03 — PowerShell:** consolidated core book plus three advanced projects; live Windows validation pending.
- **04 — Accounts and permissions:** integrated local-first book expanded; live Windows validation pending.
- **05 — Services:** integrated implementation book expanded; live Windows validation pending.
- **06 — Task Scheduler:** core and XML/COM implementation project expanded; live Windows validation pending.
- **07 — Registry:** main book and native API/hive implementation project expanded; live Windows validation pending.
- **08 — Storage:** six linked lessons; storage and NTFS/SMB depth pass, expanded role projects and read-only health script; live Windows validation pending.
- **09 — Networking:** five linked lessons, read-only inventory and evidence; live Windows validation pending.
- **10 — Active Directory and Group Policy:** ten linked lessons; expanded internals, administration, replication, evidence, GPO and application roles; live Windows validation pending.
- **11 — Windows authentication:** seven linked lessons and bounded local event evidence script; live Windows validation pending.
- **12 — AD Certificate Services:** nine linked lessons; template and audit references, CA and application labs, read-only snapshot; live Windows validation pending.
- **13 — AD FS:** nine linked lessons; architecture, protocols, policies, proxy, audit and operations, read-only snapshot; live Windows validation pending.
- **14 — Remote management:** nine linked lessons; RPC, WMI/CIM, WinRM, sessions, RDP, SSH, JEA, audit and local snapshot; live Windows validation pending.
- **15 — Windows Server roles:** thirteen linked lessons, implementation and role audit snapshot; live Windows validation pending.
- **16 — Diagnostic tools:** fourteen linked lessons; native CLI, resource and network evidence, ETW, Sysinternals, debugger and local snapshot; live validation pending.
- **17 — Windows logging and auditing:** eleven linked lessons; architecture, queries, policy, SACL, field analysis, full audit exercise map, retention and missing-event snapshot; live validation pending.
- **18 — Log collection:** ten linked lessons; WEF and Sysmon implementation, agents/gateway, file readers, reliability and acceptance; live validation pending.
- **19 — Host and domain protection:** thirteen linked lessons; prevention architecture, Defender/ASR, firewall/IPsec, code and credential protection, encryption, LAPS, directory and servicing, and baseline verification; live validation pending.
- **20 — Detection engineering:** next in reading order.
- The prior [coverage review](windows-coverage-review.md) remains a record of earlier breadth improvements. This document tracks depth and should be updated after each additional subsection.
- All lab-validation claims must be supported by actual captured results. The 67-module workbook remains separate from this expansion queue.

[Course map](overview-complete.md#reading-order) · [Start the implemented lesson](../../tools/docs/netsh.md)
