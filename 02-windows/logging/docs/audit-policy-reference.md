# 17.02 Windows advanced audit policy — category, subcategory and event reference

[← 17 Windows logging book](logging.md) · [17.01 Log lifecycle](log-lifecycle.md) · [Course map](../../overview/docs/overview-complete.md#reading-order) · [Next → 17.03 Event Log architecture](event-log-architecture.md) · [17.08 Practical audit exercises](audit-generation-labs.md) · [18 Collect the records →](../../collection/docs/collection-complete.md)

**Scope:** Windows 11 and Windows Server 2022/2025, on-premises. English names follow the learner's supplied `auditpol /list /subcategory:*` output. Source-checked reference; live validation pending on each supported build and role. Includes legacy event definitions so that an investigator can distinguish them from reproducible modern events.

## 1. What audit policy actually controls

Audit policy is not a log file or collector. It is a set of switches that decides which security-sensitive operations the security subsystem should record. Windows Event Log then stores the emitted event in a channel (normally Security). Forwarding is a separate step. An application or driver can also emit operational events independently of audit policy.

For example, Priya opens a shared file. Windows checks credentials, makes a token, checks the SMB share and then the file's security descriptor. These steps can generate different records on different computers. Turning on **Logon** does not turn on file-access auditing; turning on **File System** does not select every file.

```mermaid
flowchart TD
    A["Priya requests a shared file"] --> B["Credential authority: DC or local SAM"]
    B --> C["Target host creates logon token"]
    C --> D["SMB share access check"]
    D --> E["NTFS object access check"]
    B --> F["Account Logon: 4768 / 4769 or 4776"]
    C --> G["Logon: 4624 or 4625"]
    D --> H["File Share / Detailed File Share: 5140 / 5145"]
    E --> I["File System: matching SACL + 4656 / 4663"]
    F --> J["Authority Security log"]
    G --> K["Target Security log"]
    H --> K
    I --> K
    J --> L["Optional WEF or agent collector"]
    K --> L
```

This diagram shows possible evidence, not a fixed sequence of emitted events. Cached credentials or tickets, connection reuse, local access and policy filters can change which records appear.

| Layer | Meaning | How to inspect it |
|---|---|---|
| Category | Broad subject (for example Object Access). | `auditpol /list /category` |
| Subcategory | Independently configurable auditing switch (for example Registry). | `auditpol /list /subcategory:* /v` |
| Effective setting | Success, Failure, both, or No Auditing. | `auditpol /get /category:*` |
| Object SACL | System access control list: which actor, access right and audit outcome to record; not the DACL that allows or denies access. | GUI Advanced Security → Auditing; `Get-Acl -Audit` where supported and authorized |
| Event provider | Component publishing a record; ID belongs to the provider. | `Get-WinEvent -ListProvider Microsoft-Windows-Security-Auditing` |
| Event record | One actual occurrence with time, host, ID, keywords, event data and version. | `Get-WinEvent -LogName Security -MaxEvents 10` |

**Success and Failure** refer to the provider's audit classification, not necessarily the final outcome of a business request. A successful audit can describe an invalid IPsec packet or an account lockout. Some events are forced by Windows, e.g. 4719 (system audit policy modified) and 4616 (time changed). Several mappings deliberately repeat an ID where the same event family is enabled by several subcategories; distinguish by event fields and the host.

### 1.1 Enumerate and configure

Run elevated PowerShell or Command Prompt. The `auditpol.exe` program controls security auditing; `Get-WinEvent` and `wevtutil` read/manage event channels. None of these is a forwarding agent.

```powershell
# Installed categories, subcategory labels and stable GUIDs.
auditpol /list /category /v
auditpol /list /subcategory:* /v

# Effective configuration, independent of which switches exist.
auditpol /get /category:*
auditpol /get /subcategory:"Process Creation"
auditpol /get /category:* /r

# Audit options and per-user policy (if present).
auditpol /get /option:*
auditpol /list /user

# View locally registered events (definitions, not observed events).
(Get-WinEvent -ListProvider Microsoft-Windows-Security-Auditing).Events |
    Where-Object Id -in 4688, 4657, 5136 |
    Select-Object Id, Version, Task, Keywords, Description

# Identify the OS and current build; include the update build revision.
Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion' |
    Select-Object ProductName, DisplayVersion, CurrentBuild, UBR
```

Use quotation marks around a subcategory with spaces. Names differ by display language and build; use the GUID from the local `/list /subcategory:* /v` output as the subcategory selector if needed. `/list` does not tell you which switches are enabled. `/get` does not prove a particular operation emitted an event.

In Group Policy Management, edit an appropriate lab GPO at **Computer Configuration → Policies → Windows Settings → Security Settings → Advanced Audit Policy Configuration → Audit Policies**. Select the category, open the subcategory, configure Success and/or Failure, and link the GPO to the intended computer OU. For a standalone VM, use `secpol.msc` or the command-line settings. On managed machines also verify the security option **Audit: Force audit policy subcategory settings (Windows Vista or later) to override audit policy category settings** under Local Policies → Security Options; avoid mixing basic audit categories and advanced configuration. Use `gpresult /h` to check applied GPOs and `auditpol /get /category:*` to confirm effective settings after a refresh. See [Chapter 10 Group Policy](../../active-directory/docs/group-policy.md).

### 1.2 Read the catalogue

Each table below maps one subcategory to IDs and meanings, including role/build dependencies. These are source-based descriptions, not promised outputs. Default provider is **Microsoft-Windows-Security-Auditing** in the Security channel; a provider exception is explicitly labeled. The CSV uses the same rows and retains the provider and source URL separately: [audit-policy-event-map.csv](../config/audit-policy-event-map.csv).

- **S** = Audit Success; **F** = Audit Failure; **S/F** = either classification depending on operation; **—** = classification not stated in the source used. Verify actual Keywords on the host rather than guessing.
- **Documented** = mapping in the individual policy documentation, not a live test; **Conditional** = feature or additional condition matters, or additional catalogue source needs local confirmation; **Dependency** = this setting enables an event primarily attributed to another subcategory; **Legacy** = older component or event definition; **Defined only** = not expected to be generated; **Unverified** = insufficient trustworthy mapping. Reserved/unverified subcategories retain a blank event ID in CSV.
- The source catalogue includes older Windows definitions. Installed manifests, events added in servicing updates, role-specific providers, and local testing take precedence when deciding current coverage. Different event versions can have different XML fields.

## 2. System

Security subsystem startup, health, security packages and integrity.

### 2.1 Security State Change

**What it means:** Tracks changes in the security state of the operating system. 4616 is recorded regardless of this audit setting; normal clock synchronization can produce it.

**Where and when:** All Windows hosts; startup, time service or privileged time change, audit-failure recovery.

[Microsoft policy reference](https://learn.microsoft.com/en-us/previous-versions/windows/it-pro/windows-10/security/threat-protection/auditing/audit-security-state-change)

| Event ID | Audit keyword | Status | Meaning |
|---|---|---|---|
| 4608 | S | Documented | Windows startup |
| 4609 | S | Defined only | Shutdown message defined but Microsoft says it is not generated |
| 4616 | S | Documented | Clock time changed |
| 4621 | S | Documented | Administrator recovered from CrashOnAuditFail |

### 2.2 Security System Extension

**What it means:** Tracks security packages loaded and introduction of new service definitions. 4697 is different from service start/stop; compare System/Service Control Manager 7045.

**Where and when:** All hosts; monitor LSA and service installation.

[Microsoft policy reference](https://learn.microsoft.com/en-us/previous-versions/windows/it-pro/windows-10/security/threat-protection/auditing/audit-security-system-extension)

| Event ID | Audit keyword | Status | Meaning |
|---|---|---|---|
| 4610 | S | Documented | LSA authentication package load |
| 4611 | S | Documented | Trusted logon process registered with LSA |
| 4614 | S | Documented | SAM notification package load |
| 4622 | S | Documented | LSA security package load |
| 4697 | S | Documented | New service installed |

### 2.3 System Integrity

**What it means:** Tracks operating system security checks and failures; a hash mismatch may also mean corruption, not necessarily tampering.

**Where and when:** All hosts; audit queues, RPC, code integrity and cryptographic components.

[Microsoft policy reference](https://learn.microsoft.com/en-us/previous-versions/windows/it-pro/windows-10/security/threat-protection/auditing/audit-system-integrity)

| Event ID | Audit keyword | Status | Meaning |
|---|---|---|---|
| 4612 | S | Documented | Audit queue exhausted and audits lost |
| 4615 | S | Documented | Invalid LPC port use |
| 4618 | S | Conditional | Configured security event pattern matched |
| 4816 | S | Documented | RPC integrity check violation |
| 5038 | F | Documented | Image hash rejected by code integrity |
| 5056 | S | Documented | Cryptographic self-test |
| 5057 | F | Documented | Cryptographic primitive failure |
| 5060 | F | Documented | Verification failure |
| 5061 | S/F | Documented | Cryptographic operation |
| 5062 | S | Documented | Kernel cryptographic self-test |
| 6281 | F | Documented | Image page hash invalid |
| 6410 | F | Documented | File did not meet process loading security requirements |

### 2.4 IPsec Driver

**What it means:** Tracks protected packet validation and IPsec component health. A Success audit keyword may describe a dropped packet.

**Where and when:** Hosts using IPsec; only relevant traffic and driver/service state.

[Microsoft policy reference](https://learn.microsoft.com/en-us/previous-versions/windows/it-pro/windows-10/security/threat-protection/auditing/audit-ipsec-driver)

| Event ID | Audit keyword | Status | Meaning |
|---|---|---|---|
| 4960 | S | Documented | Integrity check drop |
| 4961 | S | Documented | Replay check drop |
| 4962 | S | Documented | Sequence number too low |
| 4963 | S | Documented | Unprotected inbound packet required protection |
| 4965 | S | Documented | Invalid security parameter index |
| 5478 | S | Documented | IPsec service started |
| 5479 | S | Documented | IPsec service stopped |
| 5480 | F | Documented | Interface enumeration failed |
| 5483 | F | Documented | RPC initialization failed |
| 5484 | F | Documented | Critical IPsec service failure |
| 5485 | F | Documented | Filter processing failed on interface change |

### 2.5 Other System Events

**What it means:** Covers security-relevant subsystem health not covered by the preceding groups. The modern credential/vault events 5379–5382 are listed as Other System Events in the [Windows Security Log Encyclopedia](https://www.ultimatewindowssecurity.com/securitylog/encyclopedia/event.aspx?eventid=5379), but omitted by Microsoft’s individual policy page; some other sources classify 5379 differently. Confirm on your build rather than assuming User Account Management automatically generates them. Look at the provider and component before interpreting an ID.

**Where and when:** All hosts with relevant firewall, key storage or BranchCache features.

[Microsoft policy reference](https://learn.microsoft.com/en-us/previous-versions/windows/it-pro/windows-10/security/threat-protection/auditing/audit-other-system-events)

| Event ID | Audit keyword | Status | Meaning |
|---|---|---|---|
| 5024 | S | Documented | Firewall service start |
| 5025 | S | Documented | Firewall service stop |
| 5027 | F | Documented | Local firewall policy retrieval failed |
| 5028 | F | Documented | Firewall policy parsing failed |
| 5029 | F | Documented | Firewall driver initialization failed |
| 5030 | F | Documented | Firewall service start failure |
| 5032 | F | Documented | Firewall notification failure |
| 5033 | S | Documented | Firewall driver start |
| 5034 | S | Documented | Firewall driver stop |
| 5035 | F | Documented | Firewall driver start failure |
| 5037 | F | Documented | Critical firewall driver error |
| 5058 | S/F | Documented | Key file operation |
| 5059 | S/F | Documented | Key migration |
| 5379 | S | Conditional | Credential Manager credential read (additional modern catalog mapping) |
| 5380 | S | Conditional | Vault credential search |
| 5381 | S | Conditional | Vault credentials enumerated |
| 5382 | S | Conditional | Vault credential read |
| 6400 | — | Documented | BranchCache discovery response malformed |
| 6401 | — | Documented | BranchCache peer data invalid |
| 6402 | — | Documented | BranchCache offer malformed |
| 6403 | — | Documented | BranchCache cache response malformed |
| 6404 | — | Documented | BranchCache certificate authentication failed |
| 6405 | — | Documented | BranchCache event aggregation |
| 6406 | — | Documented | Product registered for firewall filtering |
| 6407 | — | Unverified | Documented identifier has placeholder text only; inspect installed provider metadata |
| 6408 | — | Documented | Registered product failed and firewall took over |
| 6409 | — | Documented | BranchCache service connection point parsing failed |

## 3. Logon/Logoff

Session creation, termination, authentication context and specialized network sign-ins on the relevant host.

### 3.1 Logon

**What it means:** Creates evidence about the local logon session or request. Inspect LogonType, authentication package, target identity, LogonId, source address and failure codes. 4648 records supplied credentials, not proof that the remote login worked.

**Where and when:** Computer accepting the logon: workstation, member server or DC when it is the target.

[Microsoft policy reference](https://learn.microsoft.com/en-us/previous-versions/windows/it-pro/windows-10/security/threat-protection/auditing/audit-logon)

| Event ID | Audit keyword | Status | Meaning |
|---|---|---|---|
| 4624 | S | Documented | Successful logon |
| 4625 | F | Documented | Failed logon |
| 4648 | S | Documented | Explicit credentials used in logon attempt |
| 4675 | S | Documented | SID filtering |

### 3.2 Logoff

**What it means:** Tracks termination of sessions and user-initiated sign-out. A shutdown or crash can prevent normal completion records.

**Where and when:** Machine owning the logon session.

[Microsoft policy reference](https://learn.microsoft.com/en-us/previous-versions/windows/it-pro/windows-10/security/threat-protection/auditing/audit-logoff)

| Event ID | Audit keyword | Status | Meaning |
|---|---|---|---|
| 4634 | S | Documented | Session ended |
| 4647 | S | Documented | User initiated sign-out |

### 3.3 Account Lockout

**What it means:** Records rejected logons due to lockout, not the transition into locked state. Check status 0xC0000234; see User Account Management 4740 for lockout itself.

**Where and when:** Machine rejecting a logon because the account is locked.

[Microsoft policy reference](https://learn.microsoft.com/en-us/previous-versions/windows/it-pro/windows-10/security/threat-protection/auditing/audit-account-lockout)

| Event ID | Audit keyword | Status | Meaning |
|---|---|---|---|
| 4625 | F | Documented | Logon rejected for locked account |

### 3.4 IPsec Main Mode

**What it means:** Tracks peer authentication and establishment or termination of the initial security association.

**Where and when:** IPsec peers; IKE/AuthIP main-mode negotiation.

[Microsoft policy reference](https://learn.microsoft.com/en-us/previous-versions/windows/it-pro/windows-10/security/threat-protection/auditing/audit-ipsec-main-mode)

| Event ID | Audit keyword | Status | Meaning |
|---|---|---|---|
| 4646 | S | Documented | Security identity information |
| 4650 | S | Documented | Main mode association without certificates or extended mode |
| 4651 | S | Documented | Main mode association using certificates |
| 4652 | F | Documented | Main mode negotiation failed |
| 4653 | F | Documented | Main mode negotiation failed (alternate detail) |
| 4655 | S | Documented | Main mode association ended |
| 4976 | S | Documented | Invalid main mode negotiation packet |
| 5049 | S | Documented | Security association removed |
| 5453 | S | Documented | IKE/AuthIP negotiation failed |

### 3.5 IPsec Quick Mode

**What it means:** Tracks traffic-protection associations negotiated after main mode in the applicable protocol.

**Where and when:** IPsec peers negotiating protected traffic.

[Microsoft policy reference](https://learn.microsoft.com/en-us/previous-versions/windows/it-pro/windows-10/security/threat-protection/auditing/audit-ipsec-quick-mode)

| Event ID | Audit keyword | Status | Meaning |
|---|---|---|---|
| 4977 | S | Documented | Invalid quick mode negotiation packet |
| 5451 | S | Documented | Quick mode association established |
| 5452 | S | Documented | Quick mode association ended |

### 3.6 IPsec Extended Mode

**What it means:** Tracks extended authentication associations and negotiation errors, not general Windows logon.

**Where and when:** IPsec/AuthIP peers configured for extended authentication.

[Microsoft policy reference](https://learn.microsoft.com/en-us/previous-versions/windows/it-pro/windows-10/security/threat-protection/auditing/audit-ipsec-extended-mode)

| Event ID | Audit keyword | Status | Meaning |
|---|---|---|---|
| 4978 | S | Documented | Invalid extended mode negotiation packet |
| 4979 | S | Documented | Main and extended mode established (variant) |
| 4980 | S | Documented | Main and extended mode established (variant) |
| 4981 | S | Documented | Main and extended mode established (variant) |
| 4982 | S | Documented | Main and extended mode established (variant) |
| 4983 | S | Documented | Extended mode negotiation failed and main association removed |
| 4984 | S | Documented | Extended mode negotiation failed and main association removed (variant) |

### 3.7 Special Logon

**What it means:** Identifies new sessions assigned sensitive privileges or designated group SIDs. Privilege assignment is not proof of privilege use or malicious activity.

**Where and when:** Machine creating the token; 4964 requires configured Special Groups list.

[Microsoft policy reference](https://learn.microsoft.com/en-us/previous-versions/windows/it-pro/windows-10/security/threat-protection/auditing/audit-special-logon)

| Event ID | Audit keyword | Status | Meaning |
|---|---|---|---|
| 4672 | S | Documented | Sensitive privileges assigned to new logon |
| 4964 | S | Conditional | Configured special groups assigned to new logon |

### 3.8 Other Logon/Logoff Events

**What it means:** Tracks session transitions, lock screen, network authentication requests and selected security conditions. RDP disconnect is not necessarily logoff.

**Where and when:** Endpoint handling session, network authentication request or delegation.

[Microsoft policy reference](https://learn.microsoft.com/en-us/previous-versions/windows/it-pro/windows-10/security/threat-protection/auditing/audit-other-logonlogoff-events)

| Event ID | Audit keyword | Status | Meaning |
|---|---|---|---|
| 4649 | S | Documented | Credential replay detected |
| 4778 | S | Documented | Session reconnected |
| 4779 | S | Documented | Session disconnected |
| 4800 | S | Documented | Workstation locked |
| 4801 | S | Documented | Workstation unlocked |
| 4802 | S | Documented | Screen saver started |
| 4803 | S | Documented | Screen saver dismissed |
| 5378 | F | Documented | Credential delegation denied by policy |
| 5632 | S | Documented | Wireless authentication requested |
| 5633 | S | Documented | Wired network authentication requested |

### 3.9 Network Policy Server

**What it means:** Tracks network access decisions, discarded requests and NPS account lockout. Read the reason code, policy name, authentication type and endpoint from the NPS event.

**Where and when:** Server running NPS/RADIUS; applicable request and policy. Network Access Protection (NAP) health events belong to older deployments.

[Microsoft policy reference](https://learn.microsoft.com/en-us/previous-versions/windows/it-pro/windows-10/security/threat-protection/auditing/audit-network-policy-server)

| Event ID | Audit keyword | Status | Meaning |
|---|---|---|---|
| 6272 | — | Documented | Network access granted |
| 6273 | — | Documented | Network access denied |
| 6274 | — | Documented | Access request discarded |
| 6275 | — | Documented | Accounting request discarded |
| 6276 | — | Legacy | User quarantined by NAP |
| 6277 | — | Legacy | Limited access due to health policy |
| 6278 | — | Legacy | Full access after health validation |
| 6279 | — | Documented | NPS account lockout |
| 6280 | — | Documented | NPS account unlock |

### 3.10 User / Device Claims

**What it means:** Records attributes carried as claims for access decisions, distinct from group SIDs. Correlate 4626 with 4624 by LogonId.

**Where and when:** Logon target; claims-enabled domain and token containing user/device claims, with applicable Logon auditing.

[Microsoft policy reference](https://learn.microsoft.com/en-us/previous-versions/windows/it-pro/windows-10/security/threat-protection/auditing/audit-user-device-claims)

| Event ID | Audit keyword | Status | Meaning |
|---|---|---|---|
| 4626 | S | Conditional | User and device claims recorded |

### 3.11 Group Membership

**What it means:** Records group SIDs in the logon token, not a membership change in the directory. Correlate with 4624 and account-management records.

**Where and when:** Logon target; applicable successful logon and group membership audit.

[Microsoft policy reference](https://learn.microsoft.com/en-us/previous-versions/windows/it-pro/windows-10/security/threat-protection/auditing/audit-group-membership)

| Event ID | Audit keyword | Status | Meaning |
|---|---|---|---|
| 4627 | S | Conditional | Group membership at logon |

### 3.12 Access Rights

**What it means:** Listed by the supplied auditpol output but no reliable public Microsoft event-to-setting reference was found. Do not treat this as a synonym for privilege assignment, group membership or object authorization. See the separate build caveat below.

**Where and when:** Build dependent; examine the installed subcategory GUID and provider manifest before assuming support.

[Microsoft policy reference](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/advanced-security-audit-policy-settings)

**Event IDs:** None verified for this subcategory. See explanation above.

## 4. Object Access

Access checks and operations against Windows resources; select a matching SACL where required.

### 4.1 File System

**What it means:** Tracks requested handles, actual audited rights exercised, deletion and security changes. 4658 additionally needs Handle Manipulation success. Correlate HandleId, ProcessId, ObjectName, AccessMask and LogonId; 4660 alone lacks object name.

**Where and when:** Host containing NTFS object; matching SACL on the file or directory or effective global object SACL.

[Microsoft policy reference](https://learn.microsoft.com/en-us/previous-versions/windows/it-pro/windows-10/security/threat-protection/auditing/audit-file-system)

| Event ID | Audit keyword | Status | Meaning |
|---|---|---|---|
| 4656 | S/F | Documented | Handle access requested |
| 4658 | S | Dependency | Handle closed |
| 4660 | S | Documented | Object deleted |
| 4663 | S | Documented | Audited access right exercised |
| 4664 | S | Documented | Hard-link creation attempt |
| 4670 | S | Documented | Object permissions changed |
| 4985 | S | Documented | Transaction state changed |
| 5051 | — | Documented | File virtualization |

### 4.2 Registry

**What it means:** Tracks audited key operations and value modifications; 4657 needs Set Value auditing on the key. Creation of a key alone does not reliably produce the expected 4656/4663. Value data may be sensitive. 4658 also needs Handle Manipulation.

**Where and when:** Host owning the registry key; matching key SACL or effective global registry SACL.

[Microsoft policy reference](https://learn.microsoft.com/en-us/previous-versions/windows/it-pro/windows-10/security/threat-protection/auditing/audit-registry)

| Event ID | Audit keyword | Status | Meaning |
|---|---|---|---|
| 4656 | S/F | Documented | Handle access requested |
| 4657 | S | Documented | Registry value modified |
| 4658 | S | Dependency | Handle closed |
| 4660 | S | Documented | Object deleted |
| 4663 | S | Documented | Audited access right exercised |
| 4670 | S | Documented | Object permissions changed |
| 5039 | — | Documented | Registry key virtualization |

### 4.3 Kernel Object

**What it means:** Tracks access to securable objects such as processes, events or other kernel objects. It is not an audit of every syscall. 4658 also needs Handle Manipulation; other catalog lists may include shared handle IDs.

**Where and when:** Host with auditable kernel object and applicable SACL on that object.

[Microsoft policy reference](https://learn.microsoft.com/en-us/previous-versions/windows/it-pro/windows-10/security/threat-protection/auditing/audit-kernel-object)

| Event ID | Audit keyword | Status | Meaning |
|---|---|---|---|
| 4656 | S/F | Documented | Handle requested |
| 4658 | S | Dependency | Handle closed |
| 4660 | S | Documented | Object deleted |
| 4663 | S | Documented | Audited access exercised |
| 4659 | — | Conditional | Handle requested with delete intent |
| 4661 | — | Conditional | Object handle requested (additional catalog mapping; validate) |

### 4.4 SAM

**What it means:** Tracks selected access to Security Accounts Manager objects. Account creation and password changes belong to Account Management; this is not a record of every SAM database read.

**Where and when:** Machine hosting target SAM/database operation; local account database or relevant DC context; matching audit conditions.

[Microsoft policy reference](https://learn.microsoft.com/en-us/previous-versions/windows/it-pro/windows-10/security/threat-protection/auditing/audit-sam)

| Event ID | Audit keyword | Status | Meaning |
|---|---|---|---|
| 4661 | S/F | Documented | Handle requested for a SAM object |

### 4.5 Certification Services

**What it means:** Tracks CA request processing, issued/revoked certificates, configuration, keys, backups and template use. CA approval does not prove certificate use; follow certificate authentication separately. Template events 4898–4900 also require the CA Change CA settings audit option and template-load auditing (EDITF_AUDITCERTTEMPLATELOAD); some changes appear on the next enrollment, not immediately. [Microsoft CA template audit guidance](https://learn.microsoft.com/en-us/previous-versions/windows/it-pro/windows-server-2012-R2-and-2012/dn786432(v=ws.11)).

**Where and when:** AD CS certification authority; both this policy and CA-specific auditing filter must select the operation.

[Microsoft policy reference](https://learn.microsoft.com/en-us/previous-versions/windows/it-pro/windows-10/security/threat-protection/auditing/audit-certification-services)

| Event ID | Audit keyword | Status | Meaning |
|---|---|---|---|
| 4868 | — | Documented | Pending request denied |
| 4869 | — | Documented | Request resubmitted |
| 4870 | — | Documented | Certificate revoked |
| 4871 | — | Documented | CRL publication requested |
| 4872 | — | Documented | CRL published |
| 4873 | — | Documented | Request extension changed |
| 4874 | — | Documented | Request attributes changed |
| 4875 | — | Documented | CA shutdown requested |
| 4876 | — | Documented | CA backup began |
| 4877 | — | Documented | CA backup completed |
| 4878 | — | Documented | CA restore began |
| 4879 | — | Documented | CA restore completed |
| 4880 | — | Documented | CA started |
| 4881 | — | Documented | CA stopped |
| 4882 | — | Documented | CA security permissions changed |
| 4883 | — | Documented | Archived key retrieved |
| 4884 | — | Documented | Certificate imported into CA database |
| 4885 | — | Documented | CA audit filter changed |
| 4886 | — | Documented | Certificate request received |
| 4887 | — | Documented | Certificate issued after approval |
| 4888 | — | Documented | Request denied |
| 4889 | — | Documented | Request marked pending |
| 4890 | — | Documented | Certificate manager configuration changed |
| 4891 | — | Documented | CA configuration entry changed |
| 4892 | — | Documented | CA property changed |
| 4893 | — | Documented | Key archived |
| 4894 | — | Documented | Key imported and archived |
| 4895 | — | Documented | CA certificate published to AD DS |
| 4896 | — | Documented | CA database rows removed |
| 4897 | — | Documented | Role separation enabled |
| 4898 | — | Documented | Template loaded |
| 4899 | — | Conditional | Certificate template updated |
| 4900 | — | Conditional | Certificate template security updated |

### 4.6 Application Generated

**What it means:** Application-specific Windows Security log records. Generic 4665–4668 are associated with legacy Authorization Manager rather than arbitrary application logging. AD FS requires Generate security audits (SeAuditPrivilege) for service identity and compatible AD FS audit level.

**Where and when:** Applications that implement Windows security auditing with appropriate rights and audit setup; AD FS has its own provider and auditing level.

[Microsoft policy reference](https://learn.microsoft.com/en-us/previous-versions/windows/it-pro/windows-10/security/threat-protection/auditing/audit-application-generated)

| Event ID | Audit keyword | Status | Meaning |
|---|---|---|---|
| 4665 | — | Legacy | Application client context creation attempt |
| 4666 | — | Legacy | Application operation attempt |
| 4667 | — | Legacy | Application client context deleted |
| 4668 | — | Legacy | Application initialized |
| 1200 (AD FS Auditing) | S | Conditional | AD FS token issuance succeeded |
| 1201 (AD FS Auditing) | F | Conditional | AD FS token issuance failed |
| 1202 (AD FS Auditing) | S | Conditional | AD FS fresh credential validation succeeded |
| 1203 (AD FS Auditing) | F | Conditional | AD FS fresh credential validation failed |
| 1204 (AD FS Auditing) | S | Conditional | AD FS password change succeeded |
| 1205 (AD FS Auditing) | F | Conditional | AD FS password change failed |
| 1206 (AD FS Auditing) | S | Conditional | AD FS sign-out succeeded |
| 1207 (AD FS Auditing) | F | Conditional | AD FS sign-out failed |

### 4.7 Handle Manipulation

**What it means:** Tracks duplication of object handles and enables close events in object subcategories. A handle represents a reference with granted access rights; closing it is not a new access check.

**Where and when:** Host with relevant object auditing and handle operation.

[Microsoft policy reference](https://learn.microsoft.com/en-us/previous-versions/windows/it-pro/windows-10/security/threat-protection/auditing/audit-handle-manipulation)

| Event ID | Audit keyword | Status | Meaning |
|---|---|---|---|
| 4690 | S | Documented | Handle duplication attempt |
| 4658 | S | Dependency | Enables handle-close evidence from related object subcategory |

### 4.8 File Share

**What it means:** Tracks network share access (usually first access per session) and share definition changes. Does not identify every file read.

**Where and when:** SMB file server hosting the share; no share SACL required.

[Microsoft policy reference](https://learn.microsoft.com/en-us/previous-versions/windows/it-pro/windows-10/security/threat-protection/auditing/audit-file-share)

| Event ID | Audit keyword | Status | Meaning |
|---|---|---|---|
| 5140 | S/F | Documented | Share accessed |
| 5142 | S | Documented | Share created |
| 5143 | S | Documented | Share modified |
| 5144 | S | Documented | Share removed |
| 5168 | F | Documented | SMB service principal name validation failed |

### 4.9 Filtering Platform Packet Drop

**What it means:** Tracks packet-level filtering outcomes. Many packets can belong to one connection. Consider 5157 for connection-level investigation instead.

**Where and when:** Host whose Windows Filtering Platform (WFP) drops packets; may be very high volume.

[Microsoft policy reference](https://learn.microsoft.com/en-us/previous-versions/windows/it-pro/windows-10/security/threat-protection/auditing/audit-filtering-platform-packet-drop)

| Event ID | Audit keyword | Status | Meaning |
|---|---|---|---|
| 5152 | F | Documented | Packet blocked |
| 5153 | S | Documented | More restrictive filter blocked packet |

### 4.10 Filtering Platform Connection

**What it means:** Tracks connection, listener and bind decisions, not packet payloads. Inspect application, direction, IPs, ports and filter ID; 5156 does not prove application-level success.

**Where and when:** Host applying WFP filters; network traffic or bind/listen operation.

[Microsoft policy reference](https://learn.microsoft.com/en-us/previous-versions/windows/it-pro/windows-10/security/threat-protection/auditing/audit-filtering-platform-connection)

| Event ID | Audit keyword | Status | Meaning |
|---|---|---|---|
| 5031 | F | Documented | Firewall blocked application from receiving connections |
| 5150 | — | Documented | Packet blocked (older documented mapping) |
| 5151 | — | Documented | Packet blocked by stricter filter (older mapping) |
| 5154 | S | Documented | Listening allowed |
| 5155 | F | Documented | Listening blocked |
| 5156 | S | Documented | Connection allowed |
| 5157 | F | Documented | Connection blocked |
| 5158 | S | Documented | Local port bind allowed |
| 5159 | F | Documented | Local port bind blocked |

### 4.11 Other Object Access Events

**What it means:** Tracks scheduled task registration and changes (not execution), selected COM+ activity and other specialized objects. Compare TaskScheduler/Operational for task runs.

**Where and when:** Host owning scheduled task, COM+ catalog, TPM Base Services or WFP feature.

[Microsoft policy reference](https://learn.microsoft.com/en-us/previous-versions/windows/it-pro/windows-10/security/threat-protection/auditing/audit-other-object-access-events)

| Event ID | Audit keyword | Status | Meaning |
|---|---|---|---|
| 4671 | — | Documented | Blocked TPM Base Services ordinal access attempted |
| 4691 | S | Documented | Indirect object access requested |
| 4698 | S | Documented | Scheduled task created |
| 4699 | S | Documented | Scheduled task deleted |
| 4700 | S | Documented | Scheduled task enabled |
| 4701 | S | Documented | Scheduled task disabled |
| 4702 | S | Documented | Scheduled task updated |
| 5148 | F | Documented | WFP entered protective denial-of-service mode |
| 5149 | F | Documented | WFP resumed normal processing |
| 5888 | S | Documented | COM+ catalog object changed |
| 5889 | S | Documented | COM+ catalog object removed |
| 5890 | S | Documented | COM+ catalog object added |

### 4.12 Detailed File Share

**What it means:** Evaluates client access to relative paths inside shares, including requested access rights and source address. An allowed access check is not proof that bytes were read. Also check NTFS audit evidence.

**Where and when:** SMB server; share access checks without setting a share SACL; potentially high volume.

[Microsoft policy reference](https://learn.microsoft.com/en-us/previous-versions/windows/it-pro/windows-10/security/threat-protection/auditing/audit-detailed-file-share)

| Event ID | Audit keyword | Status | Meaning |
|---|---|---|---|
| 5145 | S/F | Documented | Network share object access check |

### 4.13 Removable Storage

**What it means:** Tracks audited access to removable storage objects. Use PnP 6416 for recognition of a device; 4658 needs Handle Manipulation.

**Where and when:** Endpoint accessing supported removable storage; no per-file SACL required; applicability depends on device/driver.

[Microsoft policy reference](https://learn.microsoft.com/en-us/previous-versions/windows/it-pro/windows-10/security/threat-protection/auditing/audit-removable-storage)

| Event ID | Audit keyword | Status | Meaning |
|---|---|---|---|
| 4656 | S/F | Documented | Handle requested |
| 4658 | S | Dependency | Handle closed |
| 4663 | S | Documented | Audited access right exercised |

### 4.14 Central Policy Staging

**What it means:** Compares candidate access policy with effective policy without enforcing the candidate. Microsoft documentation calls this Central Access Policy Staging.

**Where and when:** File server using AD Dynamic Access Control, current and proposed central access policy with staging configured.

[Microsoft policy reference](https://learn.microsoft.com/en-us/previous-versions/windows/it-pro/windows-10/security/threat-protection/auditing/audit-central-access-policy-staging)

| Event ID | Audit keyword | Status | Meaning |
|---|---|---|---|
| 4818 | S | Conditional | Proposed policy yields a different access result |

## 5. Privilege Use

Use of assigned operating-system privileges, not generic access to files or groups.

### 5.1 Sensitive Privilege Use

**What it means:** Tracks attempts to exercise selected security-sensitive privileges such as backup, restore or debug. Backup/restore privilege auditing has a separate security option. 4672 only assigns privileges.

**Where and when:** Host performing an auditable sensitive privilege operation; examine PrivilegeList and process, not just account name.

[Microsoft policy reference](https://learn.microsoft.com/en-us/previous-versions/windows/it-pro/windows-10/security/threat-protection/auditing/audit-sensitive-privilege-use)

| Event ID | Audit keyword | Status | Meaning |
|---|---|---|---|
| 4673 | S/F | Documented | Privileged service invoked |
| 4674 | S/F | Documented | Privileged object operation attempted |
| 4985 | S | Documented | Transaction state changed |

### 5.2 Non Sensitive Privilege Use

**What it means:** Tracks other privilege checks. Can be noisy and some common rights are not audited; not an exhaustive trace of token checks.

**Where and when:** Host exercising auditable non-sensitive privileges; inspect recorded privilege name.

[Microsoft policy reference](https://learn.microsoft.com/en-us/previous-versions/windows/it-pro/windows-10/security/threat-protection/auditing/audit-non-sensitive-privilege-use)

| Event ID | Audit keyword | Status | Meaning |
|---|---|---|---|
| 4673 | S/F | Documented | Privileged service invoked |
| 4674 | S/F | Documented | Privileged object operation attempted |
| 4985 | S | Documented | Transaction state changed |

### 5.3 Other Privilege Use Events

**What it means:** Microsoft describes the category as intended to have no events but notes that enabling success can generate 4985. Do not use as a general privilege baseline.

**Where and when:** Host with applicable transaction activity; no distinct routine privilege event family.

[Microsoft policy reference](https://learn.microsoft.com/en-us/previous-versions/windows/it-pro/windows-10/security/threat-protection/auditing/audit-other-privilege-use-events)

| Event ID | Audit keyword | Status | Meaning |
|---|---|---|---|
| 4985 | S | Conditional | Transaction state changed (shared exception) |

## 6. Detailed Tracking

Process lifetime, token adjustments, protection APIs, device and RPC activity.

### 6.1 Process Creation

**What it means:** Tracks process creation. Compare executable path, new process ID, creator process ID and account. 4688 confirms creation, not successful command completion.

**Where and when:** Host starting the process; separate Include command line in process creation events policy for arguments.

[Microsoft policy reference](https://learn.microsoft.com/en-us/previous-versions/windows/it-pro/windows-10/security/threat-protection/auditing/audit-process-creation)

| Event ID | Audit keyword | Status | Meaning |
|---|---|---|---|
| 4688 | S | Documented | Process created |
| 4696 | S | Legacy | Primary token assigned (deprecated since Windows 7/Server 2008 R2) |

### 6.2 Process Termination

**What it means:** Tracks lifetime end; pair with creation by host, PID and timing because PIDs are reused. Exit status may help but does not prove business outcome.

**Where and when:** Host where a process exits.

[Microsoft policy reference](https://learn.microsoft.com/en-us/previous-versions/windows/it-pro/windows-10/security/threat-protection/auditing/audit-process-termination)

| Event ID | Audit keyword | Status | Meaning |
|---|---|---|---|
| 4689 | S | Documented | Process exited |

### 6.3 DPAPI Activity

**What it means:** Tracks selected backup/recovery or protect/unprotect operations. Ordinary application secret use need not create these records; never collect secret contents.

**Where and when:** Host with applicable Data Protection API master-key or explicitly auditable protected-data operation.

[Microsoft policy reference](https://learn.microsoft.com/en-us/previous-versions/windows/it-pro/windows-10/security/threat-protection/auditing/audit-dpapi-activity)

| Event ID | Audit keyword | Status | Meaning |
|---|---|---|---|
| 4692 | S/F | Documented | Master key backup attempted |
| 4693 | S/F | Documented | Master key recovery attempted |
| 4694 | S/F | Documented | Auditable data protection attempted |
| 4695 | S/F | Documented | Auditable data unprotection attempted |

### 6.4 RPC Events

**What it means:** Remote Procedure Call audit category; does not trace every RPC transaction. Use operational logs/ETW for full diagnostic tracing when needed.

**Where and when:** RPC endpoint and supported auditing path; validate on build.

[Microsoft policy reference](https://learn.microsoft.com/en-us/previous-versions/windows/it-pro/windows-10/security/threat-protection/auditing/audit-rpc-events)

| Event ID | Audit keyword | Status | Meaning |
|---|---|---|---|
| 5712 | S | Conditional | RPC attempt |

### 6.5 Plug and Play Events

**What it means:** Tracks hardware/device recognition, enable/disable and install policy. Device recognition does not prove files were transferred.

**Where and when:** Endpoint recognizing or changing a device.

[Microsoft policy reference](https://learn.microsoft.com/en-us/previous-versions/windows/it-pro/windows-10/security/threat-protection/auditing/audit-pnp-activity)

| Event ID | Audit keyword | Status | Meaning |
|---|---|---|---|
| 6416 | S | Documented | New external device recognized |
| 6419 | S | Documented | Disable device requested |
| 6420 | S | Documented | Device disabled |
| 6421 | S | Documented | Enable device requested |
| 6422 | S | Documented | Device enabled |
| 6423 | S | Documented | Device install prohibited by policy |
| 6424 | S | Documented | Previously prohibited device install allowed |

### 6.6 Token Right Adjusted Events

**What it means:** Tracks token privilege enable/disable, not a persistent account right assignment. May be noisy when services adjust tokens frequently.

**Where and when:** Host dynamically adjusting process or thread token privileges.

[Microsoft policy reference](https://learn.microsoft.com/en-us/previous-versions/windows/it-pro/windows-10/security/threat-protection/auditing/audit-token-right-adjusted)

| Event ID | Audit keyword | Status | Meaning |
|---|---|---|---|
| 4703 | S | Documented | Token privilege adjusted |

## 7. Policy Change

Changes to audit, authentication, authorization and security/network enforcement settings.

### 7.1 Audit Policy Change

**What it means:** Tracks changes to auditing itself. 4719 is always logged regardless of this setting. Compare effective auditpol settings before/after and check GPO application.

**Where and when:** Host where audit configuration changes; object SACL or audit policy.

[Microsoft policy reference](https://learn.microsoft.com/en-us/previous-versions/windows/it-pro/windows-10/security/threat-protection/auditing/audit-audit-policy-change)

| Event ID | Audit keyword | Status | Meaning |
|---|---|---|---|
| 4715 | S | Documented | Object audit policy changed |
| 4719 | S | Documented | System audit policy modified |
| 4817 | S | Documented | Object audit settings changed |
| 4902 | S | Documented | Per-user audit policy table created |
| 4904 | S | Documented | Security event source registration attempted |
| 4905 | S | Documented | Security event source unregistration attempted |
| 4906 | S | Documented | CrashOnAuditFail value changed |
| 4907 | S | Documented | Object audit settings changed |
| 4908 | S | Documented | Special Groups logon table changed |
| 4912 | S | Documented | Per-user audit policy changed |

### 7.2 Authentication Policy Change

**What it means:** Tracks domain trust, Kerberos policy, account/password/lockout domain policy and logon-right changes. Use a DC for trust/domain changes. 4670 here relates to applicable policy objects, not every file permission change.

**Where and when:** Host or DC applying authentication policy, trust or logon rights.

[Microsoft policy reference](https://learn.microsoft.com/en-us/previous-versions/windows/it-pro/windows-10/security/threat-protection/auditing/audit-authentication-policy-change)

| Event ID | Audit keyword | Status | Meaning |
|---|---|---|---|
| 4670 | S | Documented | Applicable authentication policy object permissions changed |
| 4706 | S | Documented | Domain trust added |
| 4707 | S | Documented | Domain trust removed |
| 4713 | S | Documented | Kerberos policy modified |
| 4716 | S | Documented | Trusted domain information changed |
| 4717 | S | Documented | Logon/system security access granted |
| 4718 | S | Documented | Logon/system security access removed |
| 4739 | S | Documented | Domain policy modified |
| 4864 | S | Documented | Trusted namespace collision |
| 4865 | S | Documented | Trusted forest information entry added |
| 4866 | S | Documented | Trusted forest information entry removed |
| 4867 | S | Documented | Trusted forest information entry modified |

### 7.3 Authorization Policy Change

**What it means:** Tracks assignment/removal of durable user rights, selected token privilege adjustment and central access policy changes. Distinguish 4704/4705 from dynamic 4703.

**Where and when:** Host applying authorization, account privileges or resource policy.

[Microsoft policy reference](https://learn.microsoft.com/en-us/previous-versions/windows/it-pro/windows-10/security/threat-protection/auditing/audit-authorization-policy-change)

| Event ID | Audit keyword | Status | Meaning |
|---|---|---|---|
| 4670 | S | Documented | Applicable authorization object permissions modified |
| 4703 | S | Documented | Token privilege adjusted |
| 4704 | S | Documented | User right assigned |
| 4705 | S | Documented | User right removed |
| 4911 | S | Documented | Resource attributes modified |
| 4913 | S | Documented | Central access policy on object modified |

### 7.4 MPSSVC Rule-Level Policy Change

**What it means:** Tracks firewall rules, settings, active profiles and policy failures. A rule change does not prove traffic was permitted or blocked; correlate WFP and effective rules.

**Where and when:** Host running Windows Defender Firewall (MpsSvc).

[Microsoft policy reference](https://learn.microsoft.com/en-us/previous-versions/windows/it-pro/windows-10/security/threat-protection/auditing/audit-mpssvc-rule-level-policy-change)

| Event ID | Audit keyword | Status | Meaning |
|---|---|---|---|
| 4944 | S | Documented | Firewall startup policy |
| 4945 | S | Documented | Firewall startup rule |
| 4946 | S | Documented | Firewall exception rule added |
| 4947 | S | Documented | Firewall exception rule changed |
| 4948 | S | Documented | Firewall exception rule removed |
| 4949 | S | Documented | Firewall defaults restored |
| 4950 | S | Documented | Firewall setting modified |
| 4951 | F | Documented | Rule major version unrecognized |
| 4952 | F | Documented | Rule minor version partly unsupported |
| 4953 | F | Documented | Rule parsing failed |
| 4954 | S | Documented | Firewall GPO settings applied |
| 4956 | S | Documented | Active firewall profile changed |
| 4957 | F | Documented | Rule not applied |
| 4958 | F | Documented | Rule referenced missing configuration |

### 7.5 Filtering Platform Policy Change

**What it means:** Tracks filter-engine objects and IPsec configuration/policy processing. Some PAStore entries relate to older IPsec mechanisms; do not expect every event on modern builds. 5447 is mapped in Other Policy Change.

**Where and when:** Host running WFP/IPsec and relevant policy store.

[Microsoft policy reference](https://learn.microsoft.com/en-us/previous-versions/windows/it-pro/windows-10/security/threat-protection/auditing/audit-filtering-platform-policy-change)

| Event ID | Audit keyword | Status | Meaning |
|---|---|---|---|
| 4709 | S | Documented | IPsec services started |
| 4710 | S | Documented | IPsec services disabled |
| 4711 | S | Documented | IPsec policy engine state or configuration message |
| 4712 | F | Documented | IPsec service serious failure |
| 5040 | S | Documented | IPsec authentication set added |
| 5041 | S | Documented | Authentication set changed |
| 5042 | S | Documented | Authentication set removed |
| 5043 | S | Documented | Connection security rule added |
| 5044 | S | Documented | Connection security rule changed |
| 5045 | S | Documented | Connection security rule removed |
| 5046 | S | Documented | Crypto set added |
| 5047 | S | Documented | Crypto set changed |
| 5048 | S | Documented | Crypto set removed |
| 5440 | S | Documented | Callout present at filter engine start |
| 5441 | S | Documented | Filter present at engine start |
| 5442 | S | Documented | Provider present at engine start |
| 5443 | S | Documented | Provider context present at engine start |
| 5444 | S | Documented | Sublayer present at engine start |
| 5446 | S | Documented | WFP callout changed |
| 5448 | S | Documented | WFP provider changed |
| 5449 | S | Documented | Provider context changed |
| 5450 | S | Documented | Sublayer changed |
| 5456 | S | Documented | AD-store IPsec policy applied |
| 5457 | F | Documented | AD-store IPsec policy application failed |
| 5458 | S | Documented | Cached IPsec policy applied |
| 5459 | F | Documented | Cached policy application failed |
| 5460 | S | Documented | Registry IPsec policy applied |
| 5461 | F | Documented | Registry policy application failed |
| 5462 | F | Documented | Some active IPsec rules failed |
| 5463 | S | Documented | Policy poll found no changes |
| 5464 | S | Documented | Policy changes detected and applied |
| 5465 | S | Documented | Forced policy reload processed |
| 5466 | F | Documented | AD unreachable, cached policy used |
| 5467 | F | Documented | AD reachable, no changes, cache no longer used |
| 5468 | S | Documented | AD reachable, changes applied |
| 5471 | S | Documented | Local IPsec policy loaded |
| 5472 | F | Documented | Local IPsec policy load failed |
| 5473 | S | Documented | Directory IPsec policy loaded |
| 5474 | F | Documented | Directory policy load failed |
| 5477 | F | Documented | Quick mode filter addition failed |

### 7.6 Other Policy Change Events

**What it means:** Tracks miscellaneous security policy changes and application failures. WFP filter changes can be especially high volume when GPO refreshes.

**Where and when:** Host applying security settings, crypto policy, boot data or WFP filters.

[Microsoft policy reference](https://learn.microsoft.com/en-us/previous-versions/windows/it-pro/windows-10/security/threat-protection/auditing/audit-other-policy-change-events)

| Event ID | Audit keyword | Status | Meaning |
|---|---|---|---|
| 4714 | S | Documented | Encrypted data recovery policy changed |
| 4819 | S | Documented | Machine central access policies changed |
| 4826 | S | Documented | Boot configuration data loaded |
| 4909 | — | Documented | Local TPM Base Services policy changed |
| 4910 | — | Documented | Group TPM Base Services policy changed |
| 5063 | S/F | Documented | Crypto provider operation attempted |
| 5064 | S/F | Documented | Crypto context operation attempted |
| 5065 | S/F | Documented | Crypto context modification attempted |
| 5066 | S/F | Documented | Crypto function operation attempted |
| 5067 | S/F | Documented | Crypto function modification attempted |
| 5068 | S/F | Documented | Crypto function provider operation attempted |
| 5069 | S/F | Documented | Crypto function property operation attempted |
| 5070 | S/F | Documented | Crypto function property modification attempted |
| 5447 | S | Documented | WFP filter changed |
| 6144 | S | Documented | GPO security policy applied |
| 6145 | F | Documented | GPO security policy processing error |

## 8. Account Management

Changes to the accounts and groups stored in the local or domain account authority.

### 8.1 User Account Management

**What it means:** Tracks lifecycle and selected password/credential management operations. 4723 is password change; 4724 reset by another authority; 4740 actual lockout. Failed operation records are not proof of a completed change. Additional 4797 mapping: [Windows Security Log Encyclopedia](https://www.ultimatewindowssecurity.com/securitylog/encyclopedia/event.aspx?eventid=4797).

**Where and when:** Account authority: local SAM on member/workstation for local account, DC handling the domain account modification.

[Microsoft policy reference](https://learn.microsoft.com/en-us/previous-versions/windows/it-pro/windows-10/security/threat-protection/auditing/audit-user-account-management)

| Event ID | Audit keyword | Status | Meaning |
|---|---|---|---|
| 4720 | S | Documented | User created |
| 4722 | S | Documented | User enabled |
| 4723 | S/F | Documented | Password change attempted |
| 4724 | S/F | Documented | Password reset attempted |
| 4725 | S | Documented | User disabled |
| 4726 | S | Documented | User deleted |
| 4738 | S | Documented | User account modified |
| 4740 | S | Documented | Account locked |
| 4765 | S | Documented | SID history added |
| 4766 | F | Documented | SID history addition failed |
| 4767 | S | Documented | Account unlocked |
| 4780 | S | Documented | Administrative account ACL set |
| 4781 | S | Documented | Account renamed |
| 4794 | S/F | Documented | DSRM administrator password setting attempted |
| 4797 | — | Conditional | Query for existence of a blank account password (additional catalogue mapping, verify locally) |
| 4798 | S | Documented | User local group membership enumerated |
| 5376 | S | Documented | Credential Manager backup |
| 5377 | S | Documented | Credential Manager restore |

### 8.2 Computer Account Management

**What it means:** Tracks AD computer objects rather than machine startup or hardware inventory. Machine account password changes may generate 4742.

**Where and when:** DC handling domain computer account creation/deletion/change.

[Microsoft policy reference](https://learn.microsoft.com/en-us/previous-versions/windows/it-pro/windows-10/security/threat-protection/auditing/audit-computer-account-management)

| Event ID | Audit keyword | Status | Meaning |
|---|---|---|---|
| 4741 | S | Documented | Computer account created |
| 4742 | S | Documented | Computer account modified |
| 4743 | S | Documented | Computer account deleted |

### 8.3 Security Group Management

**What it means:** Tracks groups used for permissions and membership additions/removals. Separate local, global and universal event families; 4799 means enumeration, not change.

**Where and when:** DC for domain groups; local SAM host for local security groups.

[Microsoft policy reference](https://learn.microsoft.com/en-us/previous-versions/windows/it-pro/windows-10/security/threat-protection/auditing/audit-security-group-management)

| Event ID | Audit keyword | Status | Meaning |
|---|---|---|---|
| 4727 | S | Documented | Global security group created |
| 4728 | S | Documented | Member added to global security group |
| 4729 | S | Documented | Member removed from global security group |
| 4730 | S | Documented | Global security group deleted |
| 4731 | S | Documented | Local security group created |
| 4732 | S | Documented | Member added to local security group |
| 4733 | S | Documented | Member removed from local security group |
| 4734 | S | Documented | Local security group deleted |
| 4735 | S | Documented | Local security group changed |
| 4737 | S | Documented | Global security group changed |
| 4754 | S | Documented | Universal security group created |
| 4755 | S | Documented | Universal security group changed |
| 4756 | S | Documented | Member added to universal security group |
| 4757 | S | Documented | Member removed from universal security group |
| 4758 | S | Documented | Universal security group deleted |
| 4764 | S | Documented | Group type changed |
| 4799 | S | Documented | Local security group membership enumerated |

### 8.4 Distribution Group Management

**What it means:** Tracks mail/distribution groups not security-enabled by default. Converting a group type is 4764 under Security Group Management.

**Where and when:** DC handling AD distribution group operations.

[Microsoft policy reference](https://learn.microsoft.com/en-us/previous-versions/windows/it-pro/windows-10/security/threat-protection/auditing/audit-distribution-group-management)

| Event ID | Audit keyword | Status | Meaning |
|---|---|---|---|
| 4744 | S | Documented | Local distribution group created |
| 4745 | S | Documented | Local distribution group modified |
| 4746 | S | Documented | Member added to local distribution group |
| 4747 | S | Documented | Member removed from local distribution group |
| 4748 | S | Documented | Local distribution group deleted |
| 4749 | S | Documented | Global distribution group created |
| 4750 | S | Documented | Global distribution group modified |
| 4751 | S | Documented | Member added to global distribution group |
| 4752 | S | Documented | Member removed from global distribution group |
| 4753 | S | Documented | Global distribution group deleted |
| 4759 | S | Documented | Universal distribution group created |
| 4760 | S | Documented | Universal distribution group modified |
| 4761 | S | Documented | Member added to universal distribution group |
| 4762 | S | Documented | Member removed from universal distribution group |
| 4763 | S | Documented | Universal distribution group deleted |

### 8.5 Application Group Management

**What it means:** Tracks basic and LDAP query application groups, not ordinary AD security-group administration. These events are legacy feature-specific.

**Where and when:** Legacy Authorization Manager application group store; applicable supported application.

[Microsoft policy reference](https://learn.microsoft.com/en-us/previous-versions/windows/it-pro/windows-10/security/threat-protection/auditing/audit-application-group-management)

| Event ID | Audit keyword | Status | Meaning |
|---|---|---|---|
| 4783 | S | Legacy | Basic application group created |
| 4784 | S | Legacy | Basic application group modified |
| 4785 | S | Legacy | Member added to application group |
| 4786 | S | Legacy | Member removed from application group |
| 4787 | S | Legacy | Nonmember added |
| 4788 | S | Legacy | Nonmember removed |
| 4789 | S | Legacy | Basic application group deleted |
| 4790 | S | Legacy | LDAP query group created |
| 4791 | S | Legacy | LDAP query group changed |
| 4792 | S | Legacy | LDAP query group deleted |

### 8.6 Other Account Management Events

**What it means:** Tracks specialized operations not covered by normal account changes. 4782 must not be interpreted as evidence of every password hash access.

**Where and when:** DC for applicable password-hash access operation; member server for applicable password-policy checking API.

[Microsoft policy reference](https://learn.microsoft.com/en-us/previous-versions/windows/it-pro/windows-10/security/threat-protection/auditing/audit-other-account-management-events)

| Event ID | Audit keyword | Status | Meaning |
|---|---|---|---|
| 4782 | S | Conditional | Account password hash accessed |
| 4793 | S | Documented | Password policy checking API invoked |

## 9. DS Access

Operations on Active Directory objects and directory replication; typically on domain controllers.

### 9.1 Directory Service Access

**What it means:** Tracks permission checks/operations on directory objects, including reads and control-access rights where configured. 4662 requires careful GUID interpretation; it is not a complete LDAP query log.

**Where and when:** DC serving AD object access; matching AD object SACL and access right or property GUID.

[Microsoft policy reference](https://learn.microsoft.com/en-us/previous-versions/windows/it-pro/windows-10/security/threat-protection/auditing/audit-directory-service-access)

| Event ID | Audit keyword | Status | Meaning |
|---|---|---|---|
| 4661 | S/F | Documented | Handle to directory object requested |
| 4662 | S/F | Documented | Audited directory object operation |

### 9.2 Directory Service Changes

**What it means:** Tracks directory object create/modify/delete/move and restore. 5136 may show value deleted and value added events sharing correlation ID. Not every rejected write or ordinary read generates this family.

**Where and when:** DC processing write; matching SACL on object or parent and supported attribute; success audit.

[Microsoft policy reference](https://learn.microsoft.com/en-us/previous-versions/windows/it-pro/windows-10/security/threat-protection/auditing/audit-directory-service-changes)

| Event ID | Audit keyword | Status | Meaning |
|---|---|---|---|
| 5136 | S | Documented | Directory object modified |
| 5137 | S | Documented | Directory object created |
| 5138 | S | Documented | Directory object undeleted |
| 5139 | S | Documented | Directory object moved |
| 5141 | S | Documented | Directory object deleted |

### 9.3 Directory Service Replication

**What it means:** Tracks beginning and end of replication cycles, not the full list of changed attributes. Use repadmin and Directory Service operational logs for diagnosis.

**Where and when:** DC involved in AD DS naming-context replication.

[Microsoft policy reference](https://learn.microsoft.com/en-us/previous-versions/windows/it-pro/windows-10/security/threat-protection/auditing/audit-directory-service-replication)

| Event ID | Audit keyword | Status | Meaning |
|---|---|---|---|
| 4932 | S | Documented | Replica synchronization began |
| 4933 | S/F | Documented | Replica synchronization ended |

### 9.4 Detailed Directory Service Replication

**What it means:** Tracks replication relationships, copied attributes and failures, not necessarily a complete record of all directory reads. 4937 is removal of a lingering replica object.

**Where and when:** DC replicating AD DS partitions, with relevant operations; potentially high volume.

[Microsoft policy reference](https://learn.microsoft.com/en-us/previous-versions/windows/it-pro/windows-10/security/threat-protection/auditing/audit-detailed-directory-service-replication)

| Event ID | Audit keyword | Status | Meaning |
|---|---|---|---|
| 4928 | S/F | Documented | Replica source naming context established |
| 4929 | S/F | Documented | Replica source naming context removed |
| 4930 | S/F | Documented | Replica source naming context modified |
| 4931 | S/F | Documented | Replica destination naming context modified |
| 4934 | S | Documented | Object attributes replicated |
| 4935 | F | Documented | Replication failure began |
| 4936 | S | Documented | Replication failure ended |
| 4937 | S | Documented | Lingering replica object removed |

## 10. Account Logon

Credential verification and ticket issuance at the authority, rather than the target logon session.

### 10.1 Credential Validation

**What it means:** Tracks credential verification, especially NTLM. 4776 shows result of the check rather than the actual logon session. It may not identify the destination service. Modern event documentation says 4777 is defined but not invoked.

**Where and when:** Authority validating credentials: DC for domain NTLM, local account host for local NTLM.

[Microsoft policy reference](https://learn.microsoft.com/en-us/previous-versions/windows/it-pro/windows-10/security/threat-protection/auditing/audit-credential-validation)

| Event ID | Audit keyword | Status | Meaning |
|---|---|---|---|
| 4774 | S/F | Conditional | Account mapped for logon |
| 4775 | F | Conditional | Account mapping failed |
| 4776 | S/F | Documented | NTLM credential validation |
| 4777 | F | Defined only | Separate DC credential validation failure defined but not invoked |

### 10.2 Kerberos Service Ticket Operations

**What it means:** Tracks Kerberos TGS requests and renewals. Service ticket issuance does not prove the client used it or accessed the service; failed requests use 4769.

**Where and when:** DC acting as KDC issuing or renewing service tickets.

[Microsoft policy reference](https://learn.microsoft.com/en-us/previous-versions/windows/it-pro/windows-10/security/threat-protection/auditing/audit-kerberos-service-ticket-operations)

| Event ID | Audit keyword | Status | Meaning |
|---|---|---|---|
| 4769 | S/F | Documented | Service ticket requested |
| 4770 | S | Documented | Service ticket renewed |
| 4773 | F | Defined only | Service ticket request failure defined but not invoked |

### 10.3 Other Account Logon Events

**What it means:** Reserved category in the individual Microsoft reference, which lists no unique events. Do not copy the Other Logon/Logoff events into this category; the newer server summary inconsistently lists them. Validate installed manifest and actual records for the build.

**Where and when:** No specific supported modern producer identified in the individual Microsoft documentation.

[Microsoft policy reference](https://learn.microsoft.com/en-us/previous-versions/windows/it-pro/windows-10/security/threat-protection/auditing/audit-other-account-logon-events)

**Event IDs:** None verified for this subcategory. See explanation above.

### 10.4 Kerberos Authentication Service

**What it means:** Tracks ticket-granting ticket requests and preauthentication failures. Cached tickets can avoid fresh 4768 events. 4772 is defined but Microsoft says it is not invoked separately.

**Where and when:** DC acting as Key Distribution Center (KDC) for domain Kerberos AS exchange.

[Microsoft policy reference](https://learn.microsoft.com/en-us/previous-versions/windows/it-pro/windows-10/security/threat-protection/auditing/audit-kerberos-authentication-service)

| Event ID | Audit keyword | Status | Meaning |
|---|---|---|---|
| 4768 | S/F | Documented | TGT request and result |
| 4771 | F | Documented | Kerberos preauthentication failed |
| 4772 | F | Defined only | TGT request failure defined but not invoked |


## 11. Access Rights: why the name can exist without a reliable event map

Your supplied list contains this additional item under Logon/Logoff. The established Microsoft advanced audit policy reference lists the other 59 subcategories, but does not give a verified event mapping for this one. A Windows servicing issue in April 2025 also affected audit policy enumeration/UI; Microsoft issued an out-of-band Windows Server 2022 fix. A Microsoft Tech Community discussion reports duplicate registration involving Access Rights, and a later community question reports the GUID `{0CCE924B-69AE-11D9-BED3-505054503030}`. These community observations are not an authoritative event specification. Do not infer the semantic meaning from the label or disable/update policy just to reproduce an old defect.

```powershell
auditpol /list /subcategory:* /v
auditpol /get /category:*
(Get-WinEvent -ListProvider Microsoft-Windows-Security-Auditing).Events |
    Select-Object Id, Version, Task, Keywords
```

Compare the installed OS build and GUID, policy documentation and events after a bounded approved test. Until an authoritative mapping or reproducible evidence exists, the reference and CSV leave Access Rights unmapped. In particular, **do not map it to 4703, 4704, 4705, or 4627 merely because their messages discuss rights or groups**.

Sources: [Microsoft advanced audit policy settings](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/advanced-security-audit-policy-settings), [April 2025 Windows Server 2022 update KB5058920](https://support.microsoft.com/en-gb/servicing/os/windows-server/2025/04/april-11-2025-kb5058920-os-build-20348-3561-out-of-band), [community discussion of duplicate enumeration](https://techcommunity.microsoft.com/discussions/security-baselines/microsoft-policy-analyzer-4-0-crashes-after-apply-april-updates/4402940/replies/4407185), [community report of GUID](https://learn.microsoft.com/en-gb/answers/questions/2287045/can-not-see-access-rights-in-advanced-audit-policy).

## 12. Combine conditions: why an enabled setting can still generate nothing

| Action | Enable on | Extra requirement | Compare |
|---|---|---|---|
| New process | Execution host, Process Creation success | Separate GPO for command line field; beware credentials in arguments | 4688 vs process exit 4689 |
| File read/write | File host, File System | Matching SACL on object and audited access right | 4656 requested vs 4663 exercised |
| Registry value set | Registry host, Registry success | SACL for Set Value on target key | 4657 vs 4670 ACL modification, 4907 SACL change |
| Network file access | SMB server, File Share and Detailed File Share | SMB request, optionally NTFS SACL for actual access evidence | 5140 vs 5145 vs 4663 |
| Domain user created | DC that processes write, User Account Management success | Authorized AD operation | 4720 and possibly 5137 if DS audit SACL applies |
| AD attribute write | DC, Directory Service Changes success | Matching AD SACL; attribute schema allows auditing | 5136, including value-added/value-removed |
| Kerberos request | KDC/DC, appropriate Account Logon switch | Actual new request, not only cached ticket use | 4768 vs 4769 vs target 4624 |
| CA request | Issuing CA, Certification Services | CA audit filter and role setup | 4886 vs 4887/4888 |
| AD FS login | AD FS node, Application Generated | Service audit right and AD FS audit level | AD FS Auditing 1202/1203 vs 1200/1201 |
| Task registration | Task host, Other Object Access Events success | Create/update a task in an authorized test | Security 4698–4702 vs TaskScheduler/Operational |
| Firewall blocked connection | Filtering host, Filtering Platform Connection failure | Actual WFP filtering outcome | 5157 connection vs 5152 packet |

A cleared Security log is event **1102** from provider **Microsoft-Windows-Eventlog**, not a generic Audit Policy Change event. Operational logs (PowerShell, Task Scheduler, WMI, DNS and others) have their own providers, settings and channel retention. See [logging book Part 6](logging.md#part-6-apply).

## 13. Lab: prove policy → operation → raw event → restore

Use a disposable VM with console access, local administrator privileges and no domain GPO overriding the experiment. Do not enable all categories, edit a production policy, clear logs or change audit-failure behavior. This small test touches only Process Creation success; it preserves the existing failure setting. Starting a benign command produces the marker process. The backup includes audit policy options and per-user settings; restore only in an isolated lab where no concurrent legitimate changes can be overwritten. Security records deliberately remain.

```powershell
# Elevated PowerShell, English Windows. Capture state before setting anything.
$folder = Join-Path $env:TEMP ('AuditPolicyLab-' + [guid]::NewGuid())
New-Item -ItemType Directory -Path $folder | Out-Null
$backup = Join-Path $folder 'before.csv'
& auditpol /backup "/file:$backup"
if ($LASTEXITCODE -ne 0 -or -not (Test-Path $backup)) {
    throw 'Cannot back up policy; stop here.'
}
& auditpol /get '/subcategory:Process Creation'
$start = Get-Date

try {
    & auditpol /set '/subcategory:Process Creation' /success:enable
    if ($LASTEXITCODE -ne 0) { throw 'Audit policy change failed.' }
    & auditpol /get '/subcategory:Process Creation'

    # Generate a harmless process; correlate by PID and time.
    $process = Start-Process -FilePath "$env:SystemRoot\System32\cmd.exe" `
        -ArgumentList '/d','/c','exit 0' -PassThru -Wait
    $expectedPid = '0x{0:x}' -f $process.Id

    # Allow a short delay for the record to be committed.
    Start-Sleep -Seconds 2
    $events = Get-WinEvent -FilterHashtable @{
        LogName = 'Security'
        ProviderName = 'Microsoft-Windows-Security-Auditing'
        Id = 4688
        StartTime = $start
    } -ErrorAction SilentlyContinue

    foreach ($event in $events) {
        [xml]$xml = $event.ToXml()
        $data = @{}
        foreach ($field in $xml.Event.EventData.Data) {
            $data[[string]$field.Name] = [string]$field.'#text'
        }
        if ($data.NewProcessId -eq $expectedPid) {
            [pscustomobject]@{
                Time = $event.TimeCreated
                RecordId = $event.RecordId
                Host = $event.MachineName
                Process = $data.NewProcessName
                PID = $data.NewProcessId
                ParentPID = $data.ProcessId
                LogonId = $data.SubjectLogonId
            }
        }
    }
} finally {
    & auditpol /restore "/file:$backup"
    if ($LASTEXITCODE -ne 0) {
        Write-Warning "Restore failed. Keep the backup at $backup and restore manually."
    }
    & auditpol /get '/subcategory:Process Creation'
}
```

**Expected:** a 4688 for cmd.exe with the matching PID and nearby timestamp, and a policy change event if the setting actually changed. If not, check provider, time range, Security log permissions, GPO and retention. Do not silently conclude that no process started. This test does not verify command-line auditing, central collection, or all other policies. Keep the backup until the final settings match the original. Do not publish the backup or raw private events.

Use these additional existing controlled exercises rather than modifying production objects:

- [File SACL, registry audit and process commands — logging book Part 3](logging.md#part-3-choose)
- [Registry permissions and implementation](../../registry/docs/registry-implementation.md)
- [Task Scheduler administration](../../scheduled-tasks/docs/task-scheduler-reference.md)
- [AD accounts and directory access](logging.md#62-ad-accounts-computers-and-groups)
- [AD CS auditing and AD FS](logging.md#66-ad-fs-sign-in-and-token-auditing) and [Certificates](../../certificates/docs/certificates-complete.md)
- [Windows authentication flows](../../authentication/docs/authentication-complete.md) and [Networking](../../networking/docs/networking.md)
- [Firewall and endpoint controls](../../security/docs/security-complete.md), [event collection](../../collection/docs/collection-complete.md), and [detection engineering](../../detections/docs/detections-complete.md)

## 14. Choose a policy by role, not by enabling everything

| Role | Start by evaluating | Add for a specific investigative need |
|---|---|---|
| Workstation | Logon, Process Creation, Audit Policy Change, Special Logon, account/group changes | Registry and File System on selected objects; removable storage; selected firewall events |
| Member server | Logon, service installation, process creation, audit policy changes | File Share / Detailed File Share on SMB server; task events; app-specific policy |
| DC | Account Management, Kerberos Authentication Service, Kerberos Service Ticket Operations, Credential Validation, Audit Policy Change | DS Changes with targeted SACL; carefully scoped DS Access; replication diagnostics |
| CA | Certification Services and CA audit filter | Request issuance and template monitoring; role configuration and key access |
| AD FS | Application Generated and AD FS audit settings | Service Admin channel and DC credential evidence; correlate request identifiers |
| NPS | Network Policy Server | RADIUS accounting configuration and role-specific diagnostics |

This is a learning-oriented selection, not a hardened baseline. Check the current Microsoft baseline and organization requirements; estimate volume first. Failure auditing can create large volumes, while success auditing is essential for many account and policy modifications. Configure scoped SACLs and size retention before broad enablement. See [17.01 Log lifecycle](log-lifecycle.md).

## 15. Use the CSV for investigation and automation

Download the [CSV](../config/audit-policy-event-map.csv) to a local lab path and run:

```powershell
$map = Import-Csv .\audit-policy-event-map.csv
$map | Group-Object Category | Select-Object Name, Count

# Every setting associated with this event; provider is part of the key.
$map | Where-Object {
    $_.Provider -eq 'Microsoft-Windows-Security-Auditing' -and $_.EventID -eq '4663'
} | Format-Table Category, Subcategory, AuditKeyword, Status, Meaning -Wrap

# Reverse lookup: what can the individual subcategory emit?
$map | Where-Object Subcategory -eq 'Registry' |
    Format-Table EventID, AuditKeyword, Status, Meaning -Wrap

# Identify catalogue entries that must not be treated as proven live coverage.
$map | Where-Object Status -in 'unverified','defined-only','reserved','legacy' |
    Select-Object Category, Subcategory, EventID, Status
```

The CSV is an educational lookup, not an `auditpol /restore` file; never import it as audit configuration. One event may appear on multiple rows. A row with no event ID marks a policy with no verified public mapping. The number of CSV rows is not the number of distinct Windows Security events.

For SIEM mapping keep source provider, channel, event ID, version, host, audit keyword, time and raw XML. Confirm local records before investigating WEF/agent forwarding and parser mapping. A SIEM event type is not a substitute for raw Windows ID.

## 16. Self-check

1. Why do 4624 and 4768 usually come from different machines in a domain SMB scenario?
2. What is the difference between 4740 and a 4625 whose status says the account is locked?
3. If Registry is enabled but no 4657 appears, which additional permissions and audit conditions must be checked?
4. Which subcategory controls scheduled task creation, and which channel explains execution?
5. Why is a 4672 record different from 4673 and 4703?
6. Why can 5145 exist without a successful file read?
7. Why is Access Rights not assigned an event ID in this reference?

Answers: 1. Target creates the session; KDC handles ticket requests. 2. Lockout transition vs a rejected attempt. 3. The exact registry key SACL must audit Set Value for the actor and outcome. 4. Other Object Access Events; TaskScheduler/Operational. 5. Privileges assigned vs privilege exercised vs dynamic token privilege adjustment. 6. It describes an access check, not completed I/O. 7. No verified public mapping for the supplied label/build.

## References

- [Microsoft advanced audit policy settings — individual references](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/advanced-security-audit-policy-settings)
- [Windows Server advanced audit policy configuration](https://learn.microsoft.com/en-us/windows-server/identity/ad-ds/plan/security-best-practices/advanced-audit-policy-configuration) (compare individual references where catalogues differ)
- [auditpol command reference](https://learn.microsoft.com/en-us/windows-server/administration/windows-commands/auditpol)
- [auditpol backup](https://learn.microsoft.com/en-us/windows-server/administration/windows-commands/auditpol-backup) / [restore](https://learn.microsoft.com/en-us/windows-server/administration/windows-commands/auditpol-restore)
- [Event 4670 and DACL changes](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/event-4670) / [Event 4907 and SACL changes](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/event-4907)
- [Event 4772](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/event-4772) / [4773](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/event-4773) / [4777](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/event-4777) (defined but not invoked separately)

[← Windows logging book](logging.md) · [18 Log collection →](../../collection/docs/collection-complete.md)
