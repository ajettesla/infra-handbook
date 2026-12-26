# Windows Overview and Course Map

> **Status:** draft · **Applies to:** Windows Server 2022 and Windows 11

[67-module Windows course map](#windows-course-map) · [KVM and GNS3](../../labs/docs/labs-complete.md) · [Detection cases](../../detections/docs/detections-complete.md) · [Investigation guide](../../forensics/docs/forensics-complete.md)

**[PowerShell book](../../powershell/docs/powershell-complete.md)** · [First command](../../powershell/docs/powershell-complete.md#11-ask-one-question) · [Services](../../services/docs/services-complete.md) · [Scheduled reports](../../scheduled-tasks/docs/scheduled-tasks-complete.md) · [Shell logging](../../powershell/docs/powershell-complete.md#92-find-the-right-powershell-log)

**[Windows networking book](../../networking/docs/networking.md)** · [First connection](../../networking/docs/networking.md#13-make-one-connection-and-watch-it-close) · [Ports](../../networking/docs/networking.md#65-map-requests-to-the-right-destination) · [Network evidence](../../networking/docs/networking.md#part-9-network-evidence)

**[Windows logging book](../../logging/docs/logging.md)** · [Settings by event ID](../../logging/docs/logging.md#72-windows-logging-settings-by-event-id) · [AD DS](../../logging/docs/logging.md#62-ad-accounts-computers-and-groups) · [AD FS](../../logging/docs/logging.md#66-ad-fs-sign-in-and-token-auditing) · [Test delivery](../../logging/docs/logging.md#56-prove-delivery-from-source-to-detection)

Build a Windows Server 2022 and Windows 11 lab in stages. Start with a local sign-in and a process event. Then trace one user's request across a domain controller, a file server and a log collector.

## On-premises identity and system learning path

**Read the Windows handbook as connected layers.**

```mermaid
flowchart TD
    A["Windows installation and internals"] --> B["Accounts, storage, Registry and networking"]
    B --> C["Active Directory, authentication and certificates"]
    C --> D["Group Policy and server roles"]
    D --> E["PowerShell, services and scheduled automation"]
    D --> F["Logging, monitoring and security"]
    E --> F
    F --> G["Diagnostics, detection and investigation"]
    G --> H["Recovery and advanced projects"]
```

Complete these books in order; the cloud/hybrid material already present in the repository is separate and not needed.

1. [Windows internals](../../internals/docs/internals-complete.md) — processes, kernel, memory, system calls and security.
2. [Accounts and permissions](../../accounts/docs/accounts-complete.md) — local SAM, domain accounts, machine/service accounts, groups, SIDs, tokens and rights.
3. [Services](../../services/docs/services-complete.md) and [scheduled tasks](../../scheduled-tasks/docs/scheduled-tasks-complete.md) — background work, SCM, startup and identity.
4. [Networking](../../networking/docs/networking.md) and [AD DS](../../active-directory/docs/active-directory-complete.md) — DNS, domain join, directory storage, replication, Group Policy and recovery.
5. [Authentication](../../authentication/docs/authentication-complete.md) — LSA, sign-in, token creation, Kerberos, NTLM, LDAP, RDP and network access.
6. [AD CS](../../certificates/docs/certificates-complete.md) — certificates, enrollment, TLS, trust, auditing and PKI operation.
7. [AD FS](../../ad-fs/docs/ad-fs-complete.md) — federation, claims, relying parties, SAML/OIDC, farm and proxy operations.
8. [Logging](../../logging/docs/logging.md), [collection](../../collection/docs/collection-complete.md), [security](../../security/docs/security-complete.md) and [recovery](../../recovery/docs/recovery-complete.md) — prove each stage with evidence.

The AD DS, AD CS and AD FS books use the same domain and lab network. Prefer the existing shared topology in the overview, with optional PKI and second farm nodes only when completing those separate exercises. Each book remains a draft pending execution in the Windows lab.

## Windows system reference by subsection

Read the beginner books first; use detailed references for configuration and repeatable administration. Existing 67-module course map remains the exercise sequence; the references add depth without renumbering its lab worksheet.

| Area | Study and practice |
|---|---|
| OS and diagnostics | [Basics](../../basics/docs/01-server-basics.md), [internals](../../internals/docs/internals-complete.md), [built-in tools](../../tools/docs/system-and-performance.md), [network tools](../../tools/docs/network-diagnostics.md), [Sysinternals and traces](../../tools/docs/sysinternals.md) |
| PowerShell | [First command](../../powershell/docs/powershell-complete.md), [engine and language](../../powershell/docs/language-and-engine.md), [command catalog and automation](../../powershell/docs/command-reference.md) |
| Local work and state | [Accounts](../../accounts/docs/accounts-complete.md), [services](../../services/docs/services-complete.md), [Task Scheduler lab](../../scheduled-tasks/docs/scheduled-tasks-complete.md), [scheduler architecture/configuration](../../scheduled-tasks/docs/task-scheduler-reference.md), [registry](../../registry/docs/registry-complete.md), [storage](../../storage/docs/storage-complete.md) |
| Network and identity | [Networking](../../networking/docs/networking.md), [AD DS](../../active-directory/docs/active-directory-complete.md), [Group Policy](../../active-directory/docs/group-policy.md), [authentication](../../authentication/docs/authentication-complete.md), [AD CS](../../certificates/docs/certificates-complete.md), [AD FS](../../ad-fs/docs/ad-fs-complete.md), [remote management](../../remote-management/docs/remote-management.md) |
| Infrastructure roles | [Server roles overview](../../server-roles/docs/server-roles-complete.md), [IIS, NPS, AD LDS, Hyper-V, cluster and more](../../server-roles/docs/roles-operations.md), [security](../../security/docs/security-complete.md), [recovery](../../recovery/docs/recovery-complete.md) |
| Logs and evidence | [Logging](../../logging/docs/logging.md), [rotation, archives and automation](../../logging/docs/log-lifecycle.md), [collection](../../collection/docs/collection-complete.md), [detections](../../detections/docs/detections-complete.md), [forensics](../../forensics/docs/forensics-complete.md), [labs](../../labs/docs/labs-complete.md) |

See the [reverse-order coverage review](windows-coverage-review.md) for missing topics found and the remaining work, with live validation tracked separately. Hybrid/cloud coverage is outside this on-premises path.

## Reading order

- **One computer** — start with [server basics](../../basics/docs/01-server-basics.md), [PowerShell from your first command](../../powershell/docs/powershell-complete.md) and [event logging](../../logging/docs/logging.md#21-find-your-first-windows-event). The first Registry and task exercises also work on one machine.
- **Domain lab** — assign the [server address](../../networking/docs/networking.md#33-set-the-first-server-address), [create the forest](../../active-directory/docs/active-directory-complete.md), then return to DHCP authorization and client enrollment. Add FS01 before testing group permissions on a share.
- **Security monitoring** — choose the [audit settings](../../logging/docs/logging.md#75-audit-settings-by-role) that match your server role. Compare [raw events](../../logging/docs/logging.md#81-read-xml-and-follow-a-session) with their [forwarded copies](../../collection/docs/collection-complete.md).
- **Investigation practice** — use the [workbook](../../labs/docs/labs-complete.md) to distinguish failed authentication, denied access and missing logs.

The examples use an isolated network and disposable identities. Review commands before applying them. These drafts still need a live Windows lab test.

## Guides

### Getting started

| # | Guide | What you will do | Status |
|---|---|---|---|
| 01 | [Server editions and first lab](../../basics/docs/01-server-basics.md) | Select a Windows edition and prepare an isolated Windows Server 2022 lab on KVM. | draft |
| 02 | [Boot and performance](../../internals/docs/internals-complete.md) | Locate a startup problem and connect a running service to its process, CPU, memory and disk activity. | draft |
| 03 | [PowerShell and automation](../../powershell/docs/powershell-complete.md) | Work with PowerShell objects, read named XML fields and verify a two-channel report. | Local report checked |
| 04 | [First Windows event](../../logging/docs/logging.md#21-find-your-first-windows-event) | Read an existing System event in PowerShell and Event Viewer. | draft |

### Local administration

| # | Guide | What you will do | Status |
|---|---|---|---|
| 05 | [Users, groups and permissions](../../accounts/docs/accounts-complete.md) | Create local identities and design group-based access for a file server and a managed service. | draft |
| 06 | [Storage, file systems and SMB](../../storage/docs/storage-complete.md) | Map disks, pools, file systems and blocks locally; publish a read-only domain share only after AD DS. | draft |
| 07 | [Registry, services and scheduled tasks](../../registry/docs/registry-complete.md) | Observe a Registry write and verify a scheduled report under a known identity. | draft |

### Networking and identity

| # | Guide | What you will do | Status |
|---|---|---|---|
| 08 | [Windows networking book](../../networking/docs/networking.md) | Follow a connection through DNS, DHCP, domain access, firewall decisions and packet capture. | Local exercises checked |
| 09 | [Active Directory and Group Policy](../../active-directory/docs/active-directory-complete.md) | Build a forest, join a client, create users and groups, scope policy and verify changes on a DC. | draft |
| 10 | [Kerberos, NTLM and LDAP](../../authentication/docs/authentication-complete.md) | Trace one user from desktop sign-in to a remote service and identify where credentials were checked. | draft |
| 11 | [WMI, WinRM, RDP and SSH](../../remote-management/docs/remote-management.md) | Authorize scoped management access and separate host reachability from authentication and namespace rights. | draft |
| 12 | [Certificates and AD CS](../../certificates/docs/certificates-complete.md) | Configure an isolated certification authority, issue a machine certificate and follow the request into the audit log. | draft |
| 13 | [AD FS and application sign-in](../../ad-fs/docs/ad-fs-complete.md) | Trace federation from an application request through credential validation and token issuance. | draft |

### Auditing and detection

| # | Guide | What you will do | Status |
|---|---|---|---|
| 14 | [Audit settings by role](../../logging/docs/logging.md#75-audit-settings-by-role) | Select a source machine, policy, extra audit requirement and controlled test for each event family. | draft |
| 15 | [Read XML and follow a session](../../logging/docs/logging.md#81-read-xml-and-follow-a-session) | Connect a destination logon with share activity using named fields and a short local timeline. | draft |
| 16 | [Sysmon, forwarding and SIEM](../../collection/docs/collection-complete.md) | Compare source XML with received data in Windows Event Collector, Bindplane, Splunk or Google SecOps. | draft |

### Operations and practice

| # | Guide | What you will do | Status |
|---|---|---|---|
| 17 | [Host protection and recovery](../../security/docs/security-complete.md) | Pilot endpoint controls, preserve investigation evidence and test an independent restore. | draft |
| 18 | [Additional server roles (cloud material optional)](../../server-roles/docs/server-roles-complete.md) | Follow the request and identity across IIS, RADIUS and file services; defer hybrid directory exercises. | draft |
| 19 | [Investigation workbook](../../labs/docs/labs-complete.md) | Test a complete workflow from an authorized action to its local event, collected copy and detection. | draft |

## Related

- [Linux storage and LVM](../../../01-linux/storage/docs/03-storage-and-lvm.md)
- [Scripting](../../../11-scripting/overview/docs/00-index.md)
- [Security](../../../08-security/overview/docs/00-index.md)
- [SIEM and detection engineering](../../../08-security/siem/docs/00-index.md)

---

# Windows Course Map

**67 modules in 18 parts.** Each module links to the relevant lessons and gives a result to check in your own lab. A single exercise can support several modules. Keep the lab results sheet in a private folder. All rows start as untested.

## Pick a starting point

- **Starting from scratch** — prepare two isolated virtual machines for Windows Server 2022 and Windows 11. Follow a process, open Event Viewer and read one logon record. Record the computer, user and time before changing any policy.
- **Missing an event** — open the logging lab and scripts and settings table. For a directory change use the 5136 exercise. For a federation sign-in use the 1200–1203 exercise. Test the node that handled the request.
- **Working on a detection** — choose one investigation idea, follow one event to the collector, then test three related event sequences offline. A SIEM [system that collects and searches security events] can only check the fields it receives.

## Suggested study order

On one machine work through (1) architecture, (2) event XML and basic auditing, (3) users and permissions, (4) Registry, services and tasks, then (5) PowerShell and remote management.

Build the network in stages with (6) DNS and DHCP, (7) the directory, (8) Group Policy and object auditing, (9) sign-in protocols, (10) Sysmon, (11) certificates, (12) federation, (13) other server roles and (14) host protection. Revisit parts 10, 11 and 18 after installing **each** role. Check new log sources before enabling a collector.

Then practice (15) collection, (16) detections, (17) investigations, (19) recovery and performance; (18) hybrid identity is optional follow-up outside this on-premises sequence. A licensing or server requirement can make an exercise a design review. Record that limit in the sheet. Use invented records when the activity would be unsafe or change a real account. Keep real results, tokens, logs and passwords out of the repository.

## What to record for each module

| Stage | Record in the private worksheet |
|---|---|
| Understand | Purpose, components and machine roles. Draw the request path with service names, ports and trust boundaries [where access rules change] |
| Prepare | Build, edition, installed features, required rights and original state. Choose the setting owner, local or domain. Record the command or console path and how to undo it |
| Prove access | Identify who verified the identity, who granted access and which permission applied. Use a disposable account with the minimum rights |
| Observe | Identify channel or file, provider, ID, version, time, relevant fields, default state and extra audit settings. Include any object rule or service switch |
| Protect and test | Choose a risk, protective setting, permitted action and a similar action that should not match. Record the observed difference and how much data it produced |
| Collect and detect | Compare source, forwarded and parsed copies, timing and event counts. Save the query, expected fields, actual positive and negative results and known exceptions |
| Investigate and close | Explain what the data proves, competing explanations and where a missing event first disappears. Restore temporary settings, repeat the health check and record unresolved gaps |

## Part 1 · Operating system

| Module | Topic | Lessons | Evidence to collect |
|---|---|---|---|
| 1 | Windows editions and installation | [Server setup](../../basics/docs/01-server-basics.md) · [KVM and GNS3](../../labs/docs/labs-complete.md) | Record client and server build, edition, management tools and role choices on two isolated guests |
| 2 | Windows internals | [Processes](../../internals/docs/internals-complete.md) · [Boot and resources](../../internals/docs/internals-complete.md) | Follow a file read from a process to the disk and identify the service host by ID |
| 3 | Boot and shutdown | [Boot and resources](../../internals/docs/internals-complete.md) · [Processes](../../internals/docs/internals-complete.md) | Build a startup timeline and separate a planned restart from an unexpected power loss |
| 4 | File systems and storage | [6.15 · NTFS files and network shares](../../logging/docs/logging.md#615-ntfs-files-and-network-shares) · [Storage and SMB](../../storage/docs/storage-complete.md) | Trace a volume to its disk, check its file system and explain a file access result |
| 5 | Registry | [Registry paths](../../registry/docs/registry-complete.md) · [File and Registry audits](../../logging/docs/logging.md#614-registry-value-auditing) | Compare both Registry views and capture a change to a disposable value |

## Part 2 · Administration and access

| Module | Topic | Lessons | Evidence to collect |
|---|---|---|---|
| 6 | Users, groups and identities | [Accounts](../../accounts/docs/accounts-complete.md) · [Tokens and rights](../../accounts/docs/accounts-complete.md) | Identify a local user, domain user and service by SID and show group membership |
| 7 | Access control | [Tokens and rights](../../accounts/docs/accounts-complete.md) · [Storage and SMB](../../storage/docs/storage-complete.md) | Compare the current token, share rules and file rules for the same user |
| 8 | Windows services | [6.19 · Service installation and state](../../logging/docs/logging.md#619-service-installation-and-state) · [Service identity](../../services/docs/services-complete.md) · [Execution context](../../powershell/docs/powershell-complete.md#71-compare-execution-contexts) | Resolve a service to its account, start type, process and state history |
| 9 | Task Scheduler | [6.20 · Scheduled task changes and execution](../../logging/docs/logging.md#620-scheduled-task-changes-and-execution) · [Task history](../../scheduled-tasks/docs/scheduled-tasks-complete.md) · [Execution context](../../powershell/docs/powershell-complete.md#71-compare-execution-contexts) | Compare task registration, actual execution and a fresh output file |
| 10 | PowerShell and scripting | [PowerShell book](../../powershell/docs/powershell-complete.md) · [Execution context](../../powershell/docs/powershell-complete.md#71-compare-execution-contexts) | Create a report from named XML fields and run it in an unattended session |
| 11 | WMI and CIM | [Remote access](../../remote-management/docs/remote-management.md) · [Remote logs](../../logging/docs/logging.md#610-wmi-and-winrm-logging) | Record the transport, namespace permission and result of a read-only query |
| 12 | Remote management | [6.11 · Remote Desktop and gateway sessions](../../logging/docs/logging.md#611-remote-desktop-and-gateway-sessions) · [Remote access](../../remote-management/docs/remote-management.md) · [Remote logs](../../logging/docs/logging.md#610-wmi-and-winrm-logging) | Distinguish a listener failure from an authentication or permission failure |

## Part 3 · Networking

| Module | Topic | Lessons | Evidence to collect |
|---|---|---|---|
| 13 | Networking | [KVM and GNS3](../../labs/docs/labs-complete.md) · [Network setup](../../networking/docs/networking.md#22-choose-an-isolated-lab) | Draw the route from client to server and identify each DNS server and gateway |
| 14 | DNS | [DNS record lab](../../networking/docs/networking.md#44-create-a-forward-and-reverse-test-pair) · [DNS logs](../../logging/docs/logging.md#617-dns-changes-queries-and-debug-files) · [DHCP logs](../../logging/docs/logging.md#618-dhcp-lease-and-configuration-logging) | Resolve a domain service record and distinguish a zone change from a client query |
| 15 | DHCP | [6.18 · DHCP lease and configuration logging](../../logging/docs/logging.md#618-dhcp-lease-and-configuration-logging) · [DHCP scope lab](../../networking/docs/networking.md#53-create-the-first-scope-in-a-stopped-state) | Match one client lease to the intended scope, gateway, DNS options and audit file |
| 16 | Network protocols | [Ports](../../networking/docs/networking.md#65-map-requests-to-the-right-destination) · [Capture](../../networking/docs/networking.md#95-capture-a-single-dns-exchange) | Map a request to endpoints, transport, ports and identity checks |

## Part 4 · Active Directory

| Module | Topic | Lessons | Evidence to collect |
|---|---|---|---|
| 17 | AD Domain Services | [Directory setup](../../active-directory/docs/active-directory-complete.md) · [Account audits](../../logging/docs/logging.md#62-ad-accounts-computers-and-groups) | Build a test forest, check DNS and SYSVOL, join a supported client and verify trust |
| 18 | Directory internals | [Directory operations](../../active-directory/docs/active-directory-complete.md) · [Directory setup](../../active-directory/docs/active-directory-complete.md) | Identify the naming contexts, directory database, global catalog and role holders |
| 19 | Directory objects | [Directory setup](../../active-directory/docs/active-directory-complete.md) · [Account audits](../../logging/docs/logging.md#62-ad-accounts-computers-and-groups) · [Object audit rules](../../logging/docs/logging.md#63-ad-object-changes-and-access) | Create a disabled test account and distinguish its creator, member SID and group SID |
| 20 | Replication and trusts | [Directory operations](../../active-directory/docs/active-directory-complete.md) · [Directory scope](../../logging/docs/logging.md#64-ad-scope-and-replication) | Compare a change on two DCs and explain which domain accepts an identity |
| 21 | Group Policy | [Directory operations](../../active-directory/docs/active-directory-complete.md) · [Diagnostic traces](../../logging/docs/logging.md#68-kerberos-netlogon-and-tls-traces) | Find the winning computer policy and confirm its effect after a refresh |

## Part 5 · Authentication

| Module | Topic | Lessons | Evidence to collect |
|---|---|---|---|
| 22 | Windows authentication | [Sign-in paths](../../authentication/docs/authentication-complete.md) · [Protocol basics](../../authentication/docs/authentication-complete.md) | Name the credential verifier and the computer granting the session |
| 23 | Logon types | [Sign-in paths](../../authentication/docs/authentication-complete.md) · [Read XML](../../logging/docs/logging.md#81-read-xml-and-follow-a-session) | Explain the type number, target SID, local logon ID and limits of source attribution |
| 24 | NTLM | [Sign-in paths](../../authentication/docs/authentication-complete.md) · [Sign-in evidence](../../logging/docs/logging.md#67-ntlm-kerberos-and-logon-results) | Compare the validating system with the receiving host before proposing an NTLM restriction |
| 25 | Kerberos | [Sign-in evidence](../../logging/docs/logging.md#67-ntlm-kerberos-and-logon-results) · [Sign-in paths](../../authentication/docs/authentication-complete.md) | Trace a ticket request and a service visit while accounting for cached tickets |
| 26 | LDAP | [LDAP diagnostics](../../logging/docs/logging.md#65-ldap-and-directory-diagnostics) · [Protocol basics](../../authentication/docs/authentication-complete.md) | Separate a bind, a search and an object update. Record protection and diagnostic settings |

## Part 6 · Certificates and public key infrastructure

| Module | Topic | Lessons | Evidence to collect |
|---|---|---|---|
| 27 | Certificates and trust | [Certificates](../../certificates/docs/certificates-complete.md) · [Issuance and mapping](../../certificates/docs/certificates-complete.md) | Check a certificate chain, purpose, host name, private key location and expiry |
| 28 | AD Certificate Services | [Issuance and mapping](../../certificates/docs/certificates-complete.md) · [CA audit filter](../../logging/docs/logging.md#69-ad-cs-issuance-and-template-auditing) | Identify certificate authority, template and request ID from request through issue |

## Part 7 · Federation and AD FS

| Module | Topic | Lessons | Evidence to collect |
|---|---|---|---|
| 29 | AD FS fundamentals | [AD FS setup](../../ad-fs/docs/ad-fs-complete.md) · [Federation](../../ad-fs/docs/ad-fs-complete.md) | Draw the identity provider, application, trust and audience for one sign-in |
| 30 | Federation protocols | [Federation](../../ad-fs/docs/ad-fs-complete.md) | Compare SAML assertions, ID tokens and access tokens and identify the intended consumer |
| 31 | AD FS settings and protection | [AD FS setup](../../ad-fs/docs/ad-fs-complete.md) · [Federation](../../ad-fs/docs/ad-fs-complete.md) | Check trust endpoints, proxy path, certificate use and rollover ownership |
| 32 | AD FS logging | [AD FS audit controls](../../logging/docs/logging.md#66-ad-fs-sign-in-and-token-auditing) · [Delivery tests](../../logging/docs/logging.md#56-prove-delivery-from-source-to-detection) | Explain the difference between a failed credential check and failed token issuance on the serving node |

## Part 8 · Server roles

| Module | Topic | Lessons | Evidence to collect |
|---|---|---|---|
| 33 | Other directory services | [Service roles](../../server-roles/docs/server-roles-complete.md) · [Server roles](../../server-roles/docs/server-roles-complete.md) | Choose a directory or rights service and identify its account store and evidence |
| 34 | IIS | [6.22 · IIS access logs and request tracing](../../logging/docs/logging.md#622-iis-access-logs-and-request-tracing) · [Service roles](../../server-roles/docs/server-roles-complete.md) | Connect a site binding, worker identity, HTTP result and access log |
| 35 | File servers and DFS | [6.15 · NTFS files and network shares](../../logging/docs/logging.md#615-ntfs-files-and-network-shares) · [Storage and SMB](../../storage/docs/storage-complete.md) · [Service roles](../../server-roles/docs/server-roles-complete.md) | Resolve a namespace to its target and compare share access with actual file use |
| 36 | Network Policy Server | [6.12 · NPS, RADIUS and VPN accounting](../../logging/docs/logging.md#612-nps-radius-and-vpn-accounting) · [Service roles](../../server-roles/docs/server-roles-complete.md) | Explain a RADIUS decision using its policy, client and reason code |
| 37 | Other Windows roles | [Server roles](../../server-roles/docs/server-roles-complete.md) · [Service roles](../../server-roles/docs/server-roles-complete.md) · [Service logs](../../logging/docs/logging.md#61-choose-a-service-and-check-its-channels) | Choose one role and record its dependencies, health check, log and recovery owner |

## Part 9 · Security and hardening

| Module | Topic | Lessons | Evidence to collect |
|---|---|---|---|
| 38 | Defender Antivirus | [6.23 · Defender Antivirus activity](../../logging/docs/logging.md#623-defender-antivirus-activity) · [Security controls](../../security/docs/security-complete.md) | Compare protection state, update age and recent detection or configuration history |
| 39 | Windows Firewall | [6.13 · Firewall decisions and changes](../../logging/docs/logging.md#613-firewall-decisions-and-changes) · [Security controls](../../security/docs/security-complete.md) | Match an active profile and rule to a connection decision and its log |
| 40 | Device and credential protection | [Security controls](../../security/docs/security-complete.md) · [Protection](../../security/docs/security-complete.md) | Distinguish configured, running and unsupported controls on a guest |
| 41 | Security baselines | [Security controls](../../security/docs/security-complete.md) | Document an approved exception, a pilot test and a way to undo the change |

## Part 10 · Logging and auditing

| Module | Topic | Lessons | Evidence to collect |
|---|---|---|---|
| 42 | Event Log service | [1.1 · What a log records](../../logging/docs/logging.md#11-what-a-log-records) · [Policy and channels](../../logging/docs/logging.md#32-save-settings-before-a-change) · [Source inventory](../../logging/docs/logging.md#73-source-inventory-and-field-reference) | Find an enabled channel, publisher, storage path, oldest event and overwrite policy |
| 43 | Event XML | [1.4 · Read the parts of one event](../../logging/docs/logging.md#14-read-the-parts-of-one-event) · [Read XML](../../logging/docs/logging.md#81-read-xml-and-follow-a-session) · [Source inventory](../../logging/docs/logging.md#73-source-inventory-and-field-reference) | Extract a header, user and session from one 4624 without relying on field positions |
| 44 | Advanced Audit Policy | [3.1 · Decide which actions to audit](../../logging/docs/logging.md#31-decide-which-actions-to-audit) · [Audit settings](../../logging/docs/logging.md#75-audit-settings-by-role) · [Policy and channels](../../logging/docs/logging.md#32-save-settings-before-a-change) | Compare intended Group Policy with effective success and failure settings |
| 45 | Security and System event IDs | [One row per ID](../../logging/docs/logging.md#71-read-75-windows-security-and-system-event-ids) · [Settings by event ID](../../logging/docs/logging.md#72-windows-logging-settings-by-event-id) · [Sign-in evidence](../../logging/docs/logging.md#67-ntlm-kerberos-and-logon-results) | Locate an event by channel and ID and explain the two unused Kerberos event definitions |

## Part 11 · Log sources

| Module | Topic | Lessons | Evidence to collect |
|---|---|---|---|
| 46 | Applications and Services Logs | [Source inventory](../../logging/docs/logging.md#73-source-inventory-and-field-reference) · [Service logs](../../logging/docs/logging.md#61-choose-a-service-and-check-its-channels) | Inventory installed channels and distinguish missing, disabled and unreadable logs |
| 47 | Text and other evidence | [Source inventory](../../logging/docs/logging.md#73-source-inventory-and-field-reference) · [DNS logs](../../logging/docs/logging.md#617-dns-changes-queries-and-debug-files) · [DHCP logs](../../logging/docs/logging.md#618-dhcp-lease-and-configuration-logging) | Locate a file record, preserve its header and verify time zone and file rotation |

## Part 12 · Endpoint monitoring

| Module | Topic | Lessons | Evidence to collect |
|---|---|---|---|
| 48 | Sysmon | [3.8 · Choose a Sysmon test configuration](../../logging/docs/logging.md#38-choose-a-sysmon-test-configuration) · [Sysmon and WEF](../../collection/docs/collection-complete.md) · [Sysmon IDs and Defender](../../collection/docs/collection-complete.md) | Review the active filter, prove an included event and identify an intentionally excluded source |
| 49 | Defender for Endpoint | [Sysmon IDs and Defender](../../collection/docs/collection-complete.md) | Check device onboarding, data freshness and the matching process event where licensed |

## Part 13 · Collection and SIEM

| Module | Topic | Lessons | Evidence to collect |
|---|---|---|---|
| 50 | Windows Event Forwarding | [5.2 · Forward Windows events to a collector](../../logging/docs/logging.md#52-forward-windows-events-to-a-collector) · [Sysmon and WEF](../../collection/docs/collection-complete.md) · [Collection checks](../../collection/docs/collection-complete.md) | Confirm source access and subscription health, then compare local and forwarded fields |
| 51 | Bindplane and Splunk | [5.3 · Read events and files with Bindplane](../../logging/docs/logging.md#53-read-events-and-files-with-bindplane) · [Splunk](../../logging/docs/logging.md#54-configure-one-splunk-forwarder-input) · [Delivery tests](../../logging/docs/logging.md#56-prove-delivery-from-source-to-detection) · [Collection checks](../../collection/docs/collection-complete.md) | Use one selected route per copy and measure delay, duplicates and field loss |
| 52 | Google SecOps | [5.5 · Check the Google SecOps parser](../../logging/docs/logging.md#55-check-the-google-secops-parser) · [Delivery tests](../../logging/docs/logging.md#56-prove-delivery-from-source-to-detection) · [Collection checks](../../collection/docs/collection-complete.md) | Compare raw XML and the parsed actor, target, product event type and event timestamp |

## Part 14 · Detection engineering

| Module | Topic | Lessons | Evidence to collect |
|---|---|---|---|
| 53 | Identity detections | [Detection cases](../../detections/docs/detections-complete.md#53-accounts-and-authentication) · [Sign-in evidence](../../logging/docs/logging.md#67-ntlm-kerberos-and-logon-results) | Compare repeated failures for a user with failures across distinct users from one address |
| 54 | Active Directory detections | [Detection cases](../../detections/docs/detections-complete.md#54-directory-and-trust-changes) · [Directory scope](../../logging/docs/logging.md#64-ad-scope-and-replication) | Resolve a changed object and its actor, then compare with an approved change |
| 55 | Endpoint detections | [Detection cases](../../detections/docs/detections-complete.md#55-endpoint-changes) · [Sysmon IDs and Defender](../../collection/docs/collection-complete.md) | Link a process to its parent and check a legitimate software installation |
| 56 | Network and remote access detections | [Detection cases](../../detections/docs/detections-complete.md#56-remote-activity) · [Sequence tests](../../detections/docs/detections-complete.md) | Show which records support the same remote session and which give only timing clues |
| 57 | Data access detections | [Detection cases](../../detections/docs/detections-complete.md#57-data-access-and-movement) · [File and Registry audits](../../logging/docs/logging.md#614-registry-value-auditing) | Separate a share check, a file read and evidence of actual data transfer |
| 58 | Multi-event detections | [Sequence tests](../../detections/docs/detections-complete.md) | Run three offline examples and explain one rejected match for each chain |

## Part 15 · Investigations

| Module | Topic | Lessons | Evidence to collect |
|---|---|---|---|
| 59 | Digital evidence | [Investigation guide](../../forensics/docs/forensics-complete.md) | Build a timeline retaining original time, host, source and confidence |
| 60 | Investigation tools | [Investigation guide](../../forensics/docs/forensics-complete.md) · [Workbook](../../labs/docs/labs-complete.md) | Document collection scope, tool version, file integrity, analysis copy and unanswered questions |

## Part 16 · Optional hybrid identity and cloud services (outside the on-premises course)

| Module | Topic | Lessons | Evidence to collect |
|---|---|---|---|
| 61 | Microsoft Entra ID | [Hybrid identity](../../hybrid-identity/docs/hybrid-identity-complete.md) | Compare user and application sign-ins and classify the policy result |
| 62 | Hybrid identity | [Hybrid identity](../../hybrid-identity/docs/hybrid-identity-complete.md) · [Federation](../../ad-fs/docs/ad-fs-complete.md) | Identify the authentication path and separate a sync problem from a sign-in failure |
| 63 | Microsoft cloud logs | [Hybrid identity](../../hybrid-identity/docs/hybrid-identity-complete.md) · [Collection checks](../../collection/docs/collection-complete.md) | Identify which service owns each record and compare its export and source time |

## Part 17 · Recovery and performance

| Module | Topic | Lessons | Evidence to collect |
|---|---|---|---|
| 64 | Backup and recovery | [Restore exercises](../../recovery/docs/recovery-complete.md) · [Protection](../../security/docs/security-complete.md) | Plan an isolated restore and define role-specific checks before reconnecting |
| 65 | Performance monitoring | [Performance tests](../../recovery/docs/recovery-complete.md) · [Boot and resources](../../internals/docs/internals-complete.md) | Compare CPU, memory, disk delay and collection rate under the same load |

## Part 18 · Logging configuration and proof

| Module | Topic | Lessons | Evidence to collect |
|---|---|---|---|
| 66 | Methods for enabling logs | [3.4 · Preview, apply and undo a local change](../../logging/docs/logging.md#34-preview-apply-and-undo-a-local-change) · [Policy and channels](../../logging/docs/logging.md#32-save-settings-before-a-change) · [Settings by event ID](../../logging/docs/logging.md#72-windows-logging-settings-by-event-id) · [Audit settings](../../logging/docs/logging.md#75-audit-settings-by-role) | Choose policy, channel, object rule, service setting or a short trace and record how to revert it |
| 67 | From configuration to alert | [8.2 · Find the first missing event](../../logging/docs/logging.md#82-find-the-first-missing-event) · [Logging lab](../../logging/docs/logging.md) · [Object audit rules](../../logging/docs/logging.md#63-ad-object-changes-and-access) · [AD FS audit controls](../../logging/docs/logging.md#66-ad-fs-sign-in-and-token-auditing) · [Delivery tests](../../logging/docs/logging.md#56-prove-delivery-from-source-to-detection) | Prove one AD or AD FS record locally, through delivery, in parsed fields and with a negative test |

## Choose a certification direction

Use the role names to search the official catalogs. Check the current exam, retirement dates, prerequisites [requirements before enrollment] and skill outline before booking. The modules are practice areas. They do not establish exam readiness.

| Direction | Practice | Credentials to compare |
|---|---|---|
| Server and endpoint operations | Parts 1–4, 8, 9 and 17 | [Microsoft](https://learn.microsoft.com/en-us/credentials/browse/) Windows Server Hybrid Administrator and Endpoint Administrator, [GIAC](https://www.giac.org/certifications/) Windows Security Administrator |
| Identity and architecture | Parts 4–7, 9 and 16 | Microsoft Identity and Access Administrator and Cybersecurity Architect |
| Security operations | Parts 10–14 and 18 | Microsoft Security Operations Analyst, GIAC Certified Detection Analyst and [CompTIA](https://www.comptia.org/en-us/certifications/) Security+ or CySA+ |
| Investigation | Parts 11–15 and 17 | GIAC Certified Forensic Examiner for host evidence and Certified Forensic Analyst for incident investigation |

Return to the [Windows overview](#windows-overview-and-course-map) for the original short route through the handbook.

---

*This chapter consolidates Windows overview, reading order, guide references and the 67-module course map into one complete guide for planning and navigating the Windows handbook.*

## Advanced on-premises implementation path (15 projects)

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

Use the [coverage review](windows-coverage-review.md#implementation-project-expansion) for remaining deep exercises and cross-check status.
