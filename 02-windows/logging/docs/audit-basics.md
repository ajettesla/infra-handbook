# Decide which actions to audit

**Tutorial** · Beginner · Server 2022 and Windows 11  
[Course home](README.md) · [Lab status](README.md#test-status) · [Glossary](glossary.md)

An audit records a selected action or decision. Windows can accept a request without recording every step.

## The decisions behind a Security record

Imagine a building with a door lock and a visitor book. A key opens the door. A separate rule tells someone to write down a visit. Windows also separates permission to act from the decision to record that action.

A **process** [running copy of a program] can try to write a file. The **account** [identity under which it runs] has permissions. The result might be allowed or denied.

A **category** groups related actions. A **subcategory** selects a narrower action within it. For example, Object Access contains File System. A setting can select successful actions, failures, both or neither. Each event definition still determines the outcomes that ID supports.

| Decision | Meaning | Example |
|---|---|---|
| Access | Is this account allowed to act? | Permission to write the file |
| Policy | Does Windows audit that class of action and outcome? | File System, Success |
| Object rule | When required, does this specific target match? | Successful writes by this test account on this folder |
| Activity | Did a matching operation occur after the change? | A line was appended |
| Visibility | Can this reader find the saved record? | Read permission on Security and a matching search |

A **DACL** [list of permission entries] helps decide access. A **SACL** [list that can contain audit entries] helps choose which operations to record. Many object audits need both the correct policy and an applicable audit entry. Process creation uses a different rule. It needs no audit entry on the program file.

## Follow a file write

```mermaid
flowchart TD
    A["Write request"] --> B{"Access allowed?"}
    B -->|Yes| C["Success outcome"]
    B -->|No| D["Failure outcome"]
    C --> E{"Outcome selected by policy?"}
    D --> E
    E -->|No| F["No event from this audit rule"]
    E -->|Yes| G{"Matching object audit rule?"}
    G -->|No| F
    G -->|Yes| H["Relevant Security record"]
```

This example applies to file object auditing. A denied request can produce a failed 4656. An audited right actually used can produce 4663. A failure selection cannot make 4663 represent failed access.

## Basic and advanced policy

Basic audit settings choose whole categories. Advanced policy can select success and failure for each subcategory.

A **local policy** belongs to one computer. A **domain policy** can control many computers together. The **effective policy** is the choice Windows is using now. A refresh [reapplying managed settings] can replace a local choice.

Basic and advanced audit settings can conflict. The advanced design uses an override [a rule giving detailed settings priority]. An unchecked choice and a setting left unconfigured can produce different results when another policy applies.

## The account, the computer and the directory

A **directory** stores information about users, groups and computers. A **group** lets several accounts share permissions. **Active Directory Domain Services (AD DS)** is the Windows service providing this directory for a domain.

- A **domain controller (DC)** runs AD DS. A **member** is a computer joined to the domain. A standalone computer can use its own local accounts.
- A directory **object** is one entry, such as a user. An **attribute** is a detail of that entry, such as its description.
- An **OU** [organisational unit] groups directory objects for management. A **GPO** [Group Policy Object] holds settings an administrator can apply to selected computers or users.
- A **credential** [proof offered during sign-in] can be checked on a different machine from the one granting the session.
- **AD FS** [Active Directory Federation Services] can check identity and issue a **token** [proof an application accepts from a trusted issuer]. Each server running it is a **node**.
- The **Registry** is Windows' store of named settings. A key groups values much like a folder groups files.

## Nine families of advanced security audits

| Category | Question | One example |
|---|---|---|
| Account Logon | Who checked the credentials? | Credential Validation, 4776 |
| Account Management | Did someone change an account or group? | User Account Management, 4720 |
| Detailed Tracking | Which program started? | Process Creation, 4688 |
| DS Access | Did a directory attribute change? | Directory Service Changes, 5136 |
| Logon/Logoff | Which computer accepted or rejected a session? | Logon, 4624 or 4625 |
| Object Access | Which protected resource was used? | File System, 4663 |
| Policy Change | Did an audit setting change? | Audit Policy Change, 4719 |
| Privilege Use | Was a special system right exercised? | Sensitive Privilege Use, 4673 where applicable |
| System | Did a security-related system event occur? | Security State Change, 4616 for a time change |

**Global Object Access Auditing** adds computer-wide audit rules for files or Registry keys. These can combine with individual rules. Check both before assuming an object has no coverage.

An **event category** in a viewer can describe a provider's task. The categories above select Windows security auditing. Choosing a task in a search has no effect on future recording.

## A read-only check on your own machine

Use Windows PowerShell as an authorised administrator. `auditpol.exe` is the command-line tool for Windows audit policy. `/list` shows possible choices. `/get` shows the current settings.

```powershell
auditpol.exe /list /category
auditpol.exe /list /subcategory:* /v
auditpol.exe /get /category:*
```

The list includes a **GUID** [unique identifier] for each subcategory when you request details. Display names depend on the Windows language. An example on an English system might show these rows.

```text
Detailed Tracking
  Process Creation                  Success
Object Access
  File System                       No Auditing
```

In this example Windows can report a new process. A file audit entry alone cannot make the File System subcategory report a write. Do not assume your computer starts with these choices.

## Match the question to a machine

| Desired evidence | Machine making the decision | Required conditions |
|---|---|---|
| A process starts | Computer running it | Process Creation success. Arguments have a separate switch |
| A specific file changes | File host | File System success and matching audit entries on the object |
| A directory value changes | DC accepting the update | Directory Service Changes success and a matching attribute rule |
| A federation credential check fails | AD FS node handling the request | Service right, Application Generated policy, service event selections and audit detail |
| A scheduled task runs | Computer running the task | Task history channel. Registration has a separate audit event |

Defaults vary with release, role and existing policy. A collector does not enable a missing audit rule. A new policy cannot generate historical records.

## References

[Microsoft auditpol list](https://learn.microsoft.com/en-us/windows-server/administration/windows-commands/auditpol-list) · [Microsoft auditpol get](https://learn.microsoft.com/en-us/windows-server/administration/windows-commands/auditpol-get) · [4656](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/event-4656) · [4663](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/event-4663)


[Advanced audit policy settings](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/advanced-security-audit-policy-settings)

---

**Next** · [3.2 · Save settings before a change](01-log-types.md)
