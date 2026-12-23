# Windows Overview

**Status:** draft · **Applies to:** Windows Server 2022 and Windows 11

## Goal

Provide a high-level map of the 67-module Windows handbook, enabling readers to plan their study order and understand the scope of each part. Serve as the entry point for the Windows documentation.

## Course Map Summary

**67 modules in 18 parts.** Each module links to the relevant lessons and gives a result to check in your own lab. A single exercise can support several modules. Keep the [lab results sheet](https://github.com/ajettesla/infra-handbook/blob/main/02-windows/labs/config/windows-lab-results.csv) in a private folder. All rows start as untested.

## Pick a Starting Point

- **Starting from scratch** — prepare [two isolated virtual machines](../../labs/docs/20-enterprise-network.md) for Windows Server 2022 and Windows 11. Follow a [process](../../internals/docs/03-processes-and-startup.md), open [Event Viewer](../../logging/docs/README.md#21-find-your-first-windows-event) and read [one logon record](../../logging/docs/README.md#81-read-xml-and-follow-a-session). Record the computer, user and time before changing any policy.

- **Missing an event** — open the [logging lab and scripts](../../logging/docs/README.md) and [settings table](../../logging/docs/README.md#72-windows-logging-settings-by-event-id). For a directory change use the [5136 exercise](../../logging/docs/README.md#63-ad-object-changes-and-access). For a federation sign-in use the [1200–1203 exercise](../../logging/docs/README.md#66-ad-fs-sign-in-and-token-auditing). Test the node that handled the request.

- **Working on a detection** — choose one [investigation idea](../../detections/docs/01-catalogue.md), follow [one event to the collector](../../logging/docs/README.md#56-prove-delivery-from-source-to-detection), then test [three related event sequences](../../detections/docs/02-event-sequences.md) offline. A SIEM [system that collects and searches security events] can only check the fields it receives.

## Suggested Study Order

> On one machine work through (1) architecture, (2) event XML and basic auditing, (3) users and permissions, (4) Registry, services and tasks, then (5) PowerShell and remote management.
>
> Build the network in stages with (6) DNS and DHCP, (7) the directory, (8) Group Policy and object auditing, (9) sign-in protocols, (10) Sysmon, (11) certificates, (12) federation, (13) other server roles and (14) host protection. Check new log sources before enabling a collector.
>
> Then practice (15) collection, (16) detections, (17) investigations, (18) hybrid identity and (19) recovery and performance. A licensing or server requirement can make an exercise a design review. Record that limit in the sheet. Use invented records when the activity would be unsafe or change a real account. Keep real results, tokens, logs and passwords out of the repository.

## What to Record for Each Module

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
| 1 | Windows editions and installation | [Server setup](../../basics/docs/01-server-basics.md) · [KVM and GNS3](../../labs/docs/20-enterprise-network.md) | Record client and server build, edition, management tools and role choices on two isolated guests |
| 2 | Windows internals | [Processes](../../internals/docs/03-processes-and-startup.md) · [Boot and resources](../../internals/docs/02-boot-and-performance.md) | Follow a file read from a process to the disk and identify the service host by ID |
| 3 | Boot and shutdown | [Boot and resources](../../internals/docs/02-boot-and-performance.md) · [Processes](../../internals/docs/03-processes-and-startup.md) | Build a startup timeline and separate a planned restart from an unexpected power loss |
| 4 | File systems and storage | [6.15 · NTFS files and network shares](../../logging/docs/README.md#615-ntfs-files-and-network-shares) · [Storage and SMB](../../storage/docs/06-storage-and-shares.md) | Trace a volume to its disk, check its file system and explain a file access result |
| 5 | Registry | [Registry paths](../../registry/docs/08-security-reference.md) · [File and Registry audits](../../logging/docs/README.md#614-registry-value-auditing) | Compare both Registry views and capture a change to a disposable value |

## Part 2 · Administration and access

| Module | Topic | Lessons | Evidence to collect |
|---|---|---|---|
| 6 | Users, groups and identities | [Accounts](../../accounts/docs/05-accounts-and-permissions.md) · [Tokens and rights](../../accounts/docs/06-tokens-and-rights.md) | Identify a local user, domain user and service by SID and show group membership |
| 7 | Access control | [Tokens and rights](../../accounts/docs/06-tokens-and-rights.md) · [Storage and SMB](../../storage/docs/06-storage-and-shares.md) | Compare the current token, share rules and file rules for the same user |
| 8 | Windows services | [6.19 · Service installation and state](../../logging/docs/README.md#619-service-installation-and-state) · [Service identity](../../services/docs/01-service-identity.md) · [Execution context](../../powershell/docs/README.md#71-compare-execution-contexts) | Resolve a service to its account, start type, process and state history |
| 9 | Task Scheduler | [6.20 · Scheduled task changes and execution](../../logging/docs/README.md#620-scheduled-task-changes-and-execution) · [Task history](../../scheduled-tasks/docs/01-task-history.md) · [Execution context](../../powershell/docs/README.md#71-compare-execution-contexts) | Compare task registration, actual execution and a fresh output file |
| 10 | PowerShell and scripting | [PowerShell book](../../powershell/docs/README.md) · [Execution context](../../powershell/docs/README.md#71-compare-execution-contexts) | Create a report from named XML fields and run it in an unattended session |
| 11 | WMI and CIM | [Remote access](../../remote-management/docs/11-remote-management.md) · [Remote logs](../../logging/docs/README.md#610-wmi-and-winrm-logging) | Record the transport, namespace permission and result of a read-only query |
| 12 | Remote management | [6.11 · Remote Desktop and gateway sessions](../../logging/docs/README.md#611-remote-desktop-and-gateway-sessions) · [Remote access](../../remote-management/docs/11-remote-management.md) · [Remote logs](../../logging/docs/README.md#610-wmi-and-winrm-logging) | Distinguish a listener failure from an authentication or permission failure |

## Part 3 · Networking

| Module | Topic | Lessons | Evidence to collect |
|---|---|---|---|
| 13 | Networking | [KVM and GNS3](../../labs/docs/20-enterprise-network.md) · [Network setup](../../networking/docs/README.md#22-choose-an-isolated-lab) | Draw the route from client to server and identify each DNS server and gateway |
| 14 | DNS | [DNS record lab](../../networking/docs/README.md#44-create-a-forward-and-reverse-test-pair) · [DNS logs](../../logging/docs/README.md#617-dns-changes-queries-and-debug-files) · [DHCP logs](../../logging/docs/README.md#618-dhcp-lease-and-configuration-logging) | Resolve a domain service record and distinguish a zone change from a client query |
| 15 | DHCP | [6.18 · DHCP lease and configuration logging](../../logging/docs/README.md#618-dhcp-lease-and-configuration-logging) · [DHCP scope lab](../../networking/docs/README.md#53-create-the-first-scope-in-a-stopped-state) | Match one client lease to the intended scope, gateway, DNS options and audit file |
| 16 | Network protocols | [Ports](../../networking/docs/README.md#65-map-requests-to-the-right-destination) · [Capture](../../networking/docs/README.md#95-capture-a-single-dns-exchange) | Map a request to endpoints, transport, ports and identity checks |

## Part 4 · Active Directory

| Module | Topic | Lessons | Evidence to collect |
|---|---|---|---|
| 17 | AD Domain Services | [Directory setup](../../active-directory/docs/09-active-directory.md) · [Account audits](../../logging/docs/README.md#62-ad-accounts-computers-and-groups] | Build a test forest, check DNS and SYSVOL, join a supported client and verify trust |
| 18 | Directory internals | [Directory operations](../../active-directory/docs/10-directory-operations.md) · [Directory setup](../../active-directory/docs/09-active-directory.md) | Identify the naming contexts, directory database, global catalog and role holders |
| 19 | Directory objects | [Directory setup](../../active-directory/docs/09-active-directory.md) · [Account audits](../../logging/docs/README.md#62-ad-accounts-computers-and-groups] · [Object audit rules](../../logging/docs/README.md#63-ad-object-changes-and-access) | Create a disabled test account and distinguish its creator, member SID and group SID |
| 20 | Replication and trusts | [Directory operations](../../active-directory/docs/10-directory-operations.md) · [Directory scope](../../logging/docs/README.md#64-ad-scope-and-replication] | Compare a change on two DCs and explain which domain accepts an identity |
| 21 | Group Policy | [Directory operations](../../active-directory/docs/10-directory-operations.md) · [Diagnostic traces](../../logging/docs/README.md#68-kerberos-netlogon-and-tls-traces] | Find the winning computer policy and confirm its effect after a refresh |

## Part 5 · Authentication

| Module | Topic | Lessons | Evidence to collect |
|---|---|---|---|
| 22 | Windows authentication | [Sign-in paths](../../authentication/docs/11-logon-paths.md] · [Protocol basics](../../authentication/docs/10-windows-authentication.md] | Name the credential verifier and the computer granting the session |
| 23 | Logon types | [Sign-in paths](../../authentication/docs/11-logon-paths.md] · [Read XML](../../logging/docs/README.md#81-read-xml-and-follow-a-session] | Explain the type number, target SID, local logon ID and limits of source attribution |
| 24 | NTLM | [Sign-in paths](../../authentication/docs/11-logon-paths.md] · [Sign-in evidence](../../logging/docs/README.md#67-ntlm-kerberos-and-logon-results] | Compare the validating system with the receiving host before proposing an NTLM restriction |
| 25 | Kerberos | [Sign-in evidence](../../logging/docs/README.md#67-ntlm-kerberos-and-logon-results] · [Sign-in paths](../../authentication/docs/11-logon-paths.md] | Trace a ticket request and a service visit while accounting for cached tickets |
| 26 | LDAP | [LDAP diagnostics](../../logging/docs/README.md#65-ldap-and-directory-diagnostics] · [Protocol basics](../../authentication/docs/10-windows-authentication.md] | Separate a bind, a search and an object update. Record protection and diagnostic settings |

## Part 6 · Certificates and public key infrastructure

| Module | Topic | Lessons | Evidence to collect |
|---|---|---|---|
| 27 | Certificates and trust | [Certificates](../../certificates/docs/12-certificate-services.md] · [Issuance and mapping](../../certificates/docs/13-issuance-and-mapping.md] | Check a certificate chain, purpose, host name, private key location and expiry |
| 28 | AD Certificate Services | [Issuance and mapping](../../certificates/docs/13-issuance-and-mapping.md] · [CA audit filter](../../logging/docs/README.md#69-ad-cs-issuance-and-template-auditing] | Identify certificate authority, template and request ID from request through issue |

## Part 7 · Federation and AD FS

| Module | Topic | Lessons | Evidence to collect |
|---|---|---|---|
| 29 | AD FS fundamentals | [AD FS setup](../../ad-fs/docs/13-ad-fs.md] · [Federation](../../ad-fs/docs/14-protocols-and-operations.md] | Draw the identity provider, application, trust and audience for one sign-in |
| 30 | Federation protocols | [Federation](../../ad-fs/docs/14-protocols-and-operations.md] | Compare SAML assertions, ID tokens and access tokens and identify the intended consumer |
| 31 | AD FS settings and protection | [AD FS setup](../../ad-fs/docs/13-ad-fs.md] · [Federation](../../ad-fs/docs/14-protocols-and-operations.md] | Check trust endpoints, proxy path, certificate use and rollover ownership |
| 32 | AD FS logging | [AD FS audit controls](../../logging/docs/README.md#66-ad-fs-sign-in-and-token-auditing] · [Delivery tests](../../logging/docs/README.md#56-prove-delivery-from-source-to-detection] | Explain the difference between a failed credential check and failed token issuance on the serving node |

## Part 8 · Server roles

| Module | Topic | Lessons | Evidence to collect |
|---|---|---|---|
| 33 | Other directory services | [Service roles](../../server-roles/docs/19-service-boundaries.md] · [Server roles](../../server-roles/docs/18-server-roles.md] | Choose a directory or rights service and identify its account store and evidence |
| 34 | IIS | [6.22 · IIS access logs and request tracing](../../logging/docs/README.md#622-iis-access-logs-and-request-tracing] · [Service roles](../../server-roles/docs/19-service-boundaries.md] | Connect a site binding, worker identity, HTTP result and access log |
| 35 | File servers and DFS | [6.15 · NTFS files and network shares](../../logging/docs/README.md#615-ntfs-files-and-network-shares] · [Storage and SMB](../../storage/docs/06-storage-and-shares.md] · [Service roles](../../server-roles/docs/19-service-boundaries.md] | Resolve a namespace to its target and compare share access with actual file use |
| 36 | Network Policy Server | [6.12 · NPS, RADIUS and VPN accounting](../../logging/docs/README.md#612-nps-radius-and-vpn-accounting] · [Service roles](../../server-roles/docs/19-service-boundaries.md] | Explain a RADIUS decision using its policy, client and reason code |
| 37 | Other Windows roles | [Server roles](../../server-roles/docs/18-server-roles.md] · [Service roles](../../server-roles/docs/19-service-boundaries.md] · [Service logs](../../logging/docs/README.md#61-choose-a-service-and-check-its-channels] | Choose one role and record its dependencies, health check, log and recovery owner |

## Part 9 · Security and hardening

| Module | Topic | Lessons | Evidence to collect |
|---|---|---|---|
| 38 | Defender Antivirus | [6.23 · Defender Antivirus activity](../../logging/docs/README.md#623-defender-antivirus-activity] · [Security controls](../../security/docs/18-baseline-and-controls.md] | Compare protection state, update age and recent detection or configuration history |
| 39 | Windows Firewall | [6.13 · Firewall decisions and changes](../../logging/docs/README.md#613-firewall-decisions-and-changes] · [Security controls](../../security/docs/18-baseline-and-controls.md] | Match an active profile and rule to a connection decision and its log |
| 40 | Device and credential protection | [Security controls](../../security/docs/17-protection-and-recovery.md] · [Protection](../../security/docs/17-protection-and-recovery.md] | Distinguish configured, running and unsupported controls on a guest |
| 41 | Security baselines | [Security controls](../../security/docs/18-baseline-and-controls.md] | Document an approved exception, a pilot test and a way to undo the change |

## Part 10 · Logging and auditing

| Module | Topic | Lessons | Evidence to collect |
|---|---|---|---|
| 42 | Event Log service | [1.1 · What a log records](../../logging/docs/README.md#11-what-a-log-records] · [Policy and channels](../../logging/docs/README.md#32-save-settings-before-a-change] · [Source inventory](../../logging/docs/README.md#73-source-inventory-and-field-reference] | Find an enabled channel, publisher, storage path, oldest event and overwrite policy |
| 43 | Event XML | [1.4 · Read the parts of one event](../../logging/docs/README.md#14-read-the-parts-of-one-event] · [Read XML](../../logging/docs/README.md#81-read-xml-and-follow-a-session] · [Source inventory](../../logging/docs/README.md#73-source-inventory-and-field-reference] | Extract a header, user and session from one 4624 without relying on field positions |
| 44 | Advanced Audit Policy | [3.1 · Decide which actions to audit](../../logging/docs/README.md#31-decide-which-actions-to-audit] · [Audit settings](../../logging/docs/README.md#75-audit-settings-by-role] · [Policy and channels](../../logging/docs/README.md#32-save-settings-before-a-change] | Compare intended Group Policy with effective success and failure settings |
| 45 | Security and System event IDs | [One row per ID](../../logging/docs/README.md#71-read-74-windows-security-and-system-event-ids] · [Settings by event ID](../../logging/docs/README.md#72-windows-logging-settings-by-event-id] · [Sign-in evidence](../../logging/docs/README.md#67-ntlm-kerberos-and-logon-results] | Locate an event by channel and ID and explain the two unused Kerberos event definitions |

## Part 11 · Log sources

| Module | Topic | Lessons | Evidence to collect |
|---|---|---|---|
| 46 | Applications and Services Logs | [Source inventory](../../logging/docs/README.md#73-source-inventory-and-field-reference] · [Service logs](../../logging/docs/README.md#61-choose-a-service-and-check-its-channels] | Inventory installed channels and distinguish missing, disabled and unreadable logs |
| 47 | Text and other evidence | [Source inventory](../../logging/docs/README.md#73-source-inventory-and-field-reference] · [DNS logs](../../logging/docs/README.md#617-dns-changes-queries-and-debug-files] · [DHCP logs](../../logging/docs/README.md#618-dhcp-lease-and-configuration-logging] | Locate a file record, preserve its header and verify time zone and file rotation |

## Part 12 · Endpoint monitoring

| Module | Topic | Lessons | Evidence to collect |
|---|---|---|---|
| 48 | Sysmon | [3.8 · Choose a Sysmon test configuration](../../logging/docs/README.md#38-choose-a-sysmon-test-configuration] · [Sysmon and WEF](../../collection/docs/16-sysmon-and-forwarding.md] · [Sysmon IDs and Defender](../../collection/docs/17-sysmon-and-defender.md] | Review the active filter, prove an included event and identify an intentionally excluded source |
| 49 | Defender for Endpoint | [Sysmon IDs and Defender](../../collection/docs/17-sysmon-and-defender.md] | Check device onboarding, data freshness and the matching process event where licensed |

## Part 13 · Collection and SIEM

| Module | Topic | Lessons | Evidence to collect |
|---|---|---|---|
| 50 | Windows Event Forwarding | [5.2 · Forward Windows events to a collector](../../logging/docs/README.md#52-forward-windows-events-to-a-collector] · [Sysmon and WEF](../../collection/docs/16-sysmon-and-forwarding.md] · [Collection checks](../../collection/docs/18-collection-quality.md] | Confirm source access and subscription health, then compare local and forwarded fields |
| 51 | Bindplane and Splunk | [5.3 · Read events and files with Bindplane](../../logging/docs/README.md#53-read-events-and-files-with-bindplane] · [Splunk](../../logging/docs/README.md#54-configure-one-splunk-forwarder-input] · [Delivery tests](../../logging/docs/README.md#56-prove-delivery-from-source-to-detection] · [Collection checks](../../collection/docs/18-collection-quality.md] | Use one selected route per copy and measure delay, duplicates and field loss |
| 52 | Google SecOps | [5.5 · Check the Google SecOps parser](../../logging/docs/README.md#55-check-the-google-secops-parser] · [Delivery tests](../../logging/docs/README.md#56-prove-delivery-from-source-to-detection] · [Collection checks](../../collection/docs/18-collection-quality.md] | Compare raw XML and the parsed actor, target, product event type and event timestamp |

## Part 14 · Detection engineering

| Module | Topic | Lessons | Evidence to collect |
|---|---|---|---|
| 53 | Identity detections | [Detection cases](../../detections/docs/01-catalogue.md#53-accounts-and-authentication] · [Sign-in evidence](../../logging/docs/README.md#67-ntlm-kerberos-and-logon-results] | Compare repeated failures for a user with failures across distinct users from one address |
| 54 | Active Directory detections | [Detection cases](../../detections/docs/01-catalogue.md#54-directory-and-trust-changes] · [Directory scope](../../logging/docs/README.md#64-ad-scope-and-replication] | Resolve a changed object and its actor, then compare with an approved change |
| 55 | Endpoint detections | [Detection cases](../../detections/docs/01-catalogue.md#55-endpoint-changes] · [Sysmon IDs and Defender](../../collection/docs/17-sysmon-and-defender.md] | Link a process to its parent and check a legitimate software installation |
| 56 | Network and remote access detections | [Detection cases](../../detections/docs/01-catalogue.md#56-remote-activity] · [Sequence tests](../../detections/docs/02-event-sequences.md] | Show which records support the same remote session and which give only timing clues |
| 57 | Data access detections | [Detection cases](../../detections/docs/01-catalogue.md#57-data-access-and-movement] · [File and Registry audits](../../logging/docs/README.md#614-registry-value-auditing] | Separate a share check, a file read and evidence of actual data transfer |
| 58 | Multi-event detections | [Sequence tests](../../detections/docs/02-event-sequences.md] | Run three offline examples and explain one rejected match for each chain |

## Part 15 · Investigations

| Module | Topic | Lessons | Evidence to collect |
|---|---|---|---|
| 59 | Digital evidence | [Investigation guide](../../forensics/docs/01-evidence.md] | Build a timeline retaining original time, host, source and confidence |
| 60 | Investigation tools | [Investigation guide](../../forensics/docs/01-evidence.md] · [Workbook](../../labs/docs/19-investigation-workbook.md] | Document collection scope, tool version, file integrity, analysis copy and unanswered questions |

## Part 16 · Hybrid identity and cloud services

| Module | Topic | Lessons | Evidence to collect |
|---|---|---|---|
| 61 | Microsoft Entra ID | [Hybrid identity](../../hybrid-identity/docs/01-signin-and-cloud-logs.md] | Compare user and application sign-ins and classify the policy result |
| 62 | Hybrid identity | [Hybrid identity](../../hybrid-identity/docs/01-signin-and-cloud-logs.md] · [Federation](../../ad-fs/docs/14-protocols-and-operations.md] | Identify the authentication path and separate a sync problem from a sign-in failure |
| 63 | Microsoft cloud logs | [Hybrid identity](../../hybrid-identity/docs/01-signin-and-cloud-logs.md] · [Collection checks](../../collection/docs/18-collection-quality.md] | Identify which service owns each record and compare its export and source time |

## Part 17 · Recovery and performance

| Module | Topic | Lessons | Evidence to collect |
|---|---|---|---|
| 64 | Backup and recovery | [Restore exercises](../../recovery/docs/01-restore-drills.md] · [Protection](../../security/docs/17-protection-and-recovery.md] | Plan an isolated restore and define role-specific checks before reconnecting |
| 65 | Performance monitoring | [Performance tests](../../recovery/docs/02-performance.md] · [Boot and resources](../../internals/docs/02-boot-and-performance.md] | Compare CPU, memory, disk delay and collection rate under the same load |

## Part 18 · Logging configuration and proof

| Module | Topic | Lessons | Evidence to collect |
|---|---|---|---|
| 66 | Methods for enabling logs | [3.4 · Preview, apply and undo a local change](../../logging/docs/README.md#34-preview-apply-and-undo-a-local-change] · [Policy and channels](../../logging/docs/README.md#32-save-settings-before-a-change] · [Settings by event ID](../../logging/docs/README.md#72-windows-logging-settings-by-event-id] · [Audit settings](../../logging/docs/README.md#75-audit-settings-by-role] | Choose policy, channel, object rule, service setting or a short trace and record how to revert it |
| 67 | From configuration to alert | [8.2 · Find the first missing event](../../logging/docs/README.md#82-find-the-first-missing-event] · [Logging lab](../../logging/docs/README.md] · [Object audit rules](../../logging/docs/README.md#63-ad-object-changes-and-access] · [AD FS audit controls](../../logging/docs/README.md#66-ad-fs-sign-in-and-token-auditing] · [Delivery tests](../../logging/docs/README.md#56-prove-delivery-from-source-to-detection] | Prove one AD or AD FS record locally, through delivery, in parsed fields and with a negative test |

## Choose a certification direction

Use the role names to search the official catalogs. Check the current exam, retirement dates, prerequisites [requirements before enrollment] and skill outline before booking. The modules are practice areas. They do not establish exam readiness.

| Direction | Practice | Credentials to compare |
|---|---|---|
| Server and endpoint operations | Parts 1–4, 8, 9 and 17 | [Microsoft](https://learn.microsoft.com/en-us/credentials/browse/) Windows Server Hybrid Administrator and Endpoint Administrator, [GIAC](https://www.giac.org/certifications/) Windows Security Administrator |
| Identity and architecture | Parts 4–7, 9 and 16 | Microsoft Identity and Access Administrator and Cybersecurity Architect |
| Security operations | Parts 10–14 and 18 | Microsoft Security Operations Analyst, GIAC Certified Detection Analyst and [CompTIA](https://www.comptia.org/en-us/certifications/) Security+ or CySA+ |
| Investigation | Parts 11–15 and 17 | GIAC Certified Forensic Examiner for host evidence and Certified Forensic Analyst for incident investigation |

Return to the [Windows course map](../../01-course-map.md) for the original short route through the handbook.
