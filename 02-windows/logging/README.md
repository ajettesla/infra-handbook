# Windows Logging

**Status:** draft · **Applies to:** Windows Server 2022 and Windows 11

## Goal

Provide a complete guide to Windows event logging, from understanding what a log records to enabling, configuring, and auditing logs for security and operational visibility. Follow one real action from its origin to the place the reader searches.

## What a Log Records

Windows collects activity in **event logs**, each maintained by a **provider** [the component that writes events]. A **channel** is a named destination such as System, Application, or Security. Events have an **event ID**, **time**, **computer**, and **structured fields** that can be queried. Some providers write only when enabled via Group Policy or PowerShell.

| Component | Description |
|---|---|
| **System log** | Records operational events such as boot, service state changes, and hardware events. |
| **Application log** | Records application-specific events. Errors, warnings, and informational messages from installed software. |
| **Security log** | Records security-relevant events such as sign-ins, file access, and policy changes. Requires audit policy to be enabled. |
| **Forwarded Events** | Collected from remote machines and forwarded to a central collector. Requires Windows Event Forwarding (WEF) subscription. |

## Save Settings Before a Change

Always export current logging settings before applying new policies. This ensures you can revert to a known-good state if the change disrupts monitoring or creates gaps.

```powershell
# Export current channel settings
Get-WinEvent -ListLog 'System' -ErrorAction Stop | Select-Object LogName, IsEnabled, RecordCount | Export-Csv "$env:USERPROFILE\Desktop\system-log-before.csv" -NoTypeInformation

# Export audit policy settings
auditpol.exe /get /subcategory:* > "$env:USERPROFILE\Desktop\audit-policy-before.txt"
```

## Part 1 · What a Log Records

### 1.1 What a log records

A **record** [one entry in a log] has a structured header [Provider, EventID, TimeCreated, Computer] and a body [EventData]. The header is consistent across events from the same provider; the body varies by event type.

```powershell
# Read the most recent System event
$first = Get-WinEvent -LogName System -MaxEvents 1 -ErrorAction Stop
$first | Select-Object TimeCreated, Id, ProviderName, Message
```

### 1.2 Save settings before a change

Use the procedures in the "Save Settings Before a Change" section above. Record the prior state, then compare after the change.

### 1.3 Source inventory and field reference

Maintain an inventory of all enabled channels, their publishers, and the event IDs they produce. This is essential for auditing and detection engineering.

| Channel | Publisher | Typical Event IDs |
|---|---|---|
| System | Microsoft-Windows-Kernel-System | 1, 100, 104, 110 |
| Application | Microsoft-Windows-Kernel-Application | 0, 1000, 1001 |
| Security | Microsoft-Windows-Security-Auditing | 4624, 4625, 4656, 4663, 4672, 4673, 4674, 4700–4739, 4739, 4750–4789 |

## Part 2 · Policy and Channels

### 2.1 Decide which actions to audit

Group Policy → Computer Configuration → Windows Settings → Security Settings → Advanced Audit Policy Configuration determines which event categories are recorded. Each category can be set to **Success**, **Failure**, or **Not Defined**.

| Audit Category | Typical Events |
|---|---|
| Account Logon | 4624, 4625 (sign-in), 4648, 4624 (service sign-in) |
| Logon/Logoff | 4624, 4634, 4635, 4639 |
| Object Access | 4656, 4663, 4660, 4658 |
| Privilege Use | 4672, 4673, 4674 |
| Detailed Tracking | 4624, 4634, 4635 (logon events with full details) |
| Process Creation | 4688 |
| File System | 4656, 4663 |
| Registry | 4657, 4663 |
| Directory Service | 5136, 5137, 5138, 5139 |
| Filtering Platform Network Connection | 5156, 5157 |
| Wildcard Auditing | 4668, 4689 |

### 2.2 Save settings before a change

Always export current logging settings before applying new policies. This ensures you can revert to a known-good state if the change disrupts monitoring or creates gaps.

```powershell
# Export current channel settings
Get-WinEvent -ListLog 'System' -ErrorAction Stop | Select-Object LogName, IsEnabled, RecordCount | Export-Csv "$env:USERPROFILE\Desktop\system-log-before.csv" -NoTypeInformation

# Export audit policy settings
auditpol.exe /get /subcategory:* > "$env:USERPROFILE\Desktop\audit-policy-before.txt"
```

### 2.3 Policy and channels

| Setting | Scope | Effect |
|---|---|---|
| Group Policy → Computer Configuration → Administrative Templates → Windows Components → Windows Logs → Maximum log size | Per-channel | When the log exceeds this size, events are overwritten based on the overwrite policy. |
| Group Policy → Computer Configuration → Administrative Templates → System → Security Log | Per-channel | Enables or disables individual channel logging. |
| Overwrite policy | Per-channel | **Do not overwrite** [preserve all events, manual clearing required], **Overwrite events as needed** [circular overwriting], **Overwrite events older than X days** [retain events for a set period]. |

## Part 3 · Save Settings Before a Change

### 3.1 Preview, apply and undo a local change

Before changing any audit policy or channel setting, export the current state. After the change, verify the new state and document how to revert.

```powershell
# Example: Preview a change with -WhatIf
Set-AuditPolicy -AuditCategory "Directory Service" -Success Enable -WhatIf

# Example: Apply a change
Set-AuditPolicy -AuditCategory "Directory Service" -Success Enable

# Example: Undo a change and verify
Set-AuditPolicy -AuditCategory "Directory Service" -Success Disable
Get-AuditPolicy -AuditCategory "Directory Service"
```

### 3.2 Save settings before a change

Use the export procedures from Part 1. Save values that must be restored. State the effect of a change before showing it.

### 3.3 Ask the reader to predict one visible result

Use a small, private example and the least access needed. Predict what happens when a new audit category is enabled.

### 3.4 Give one action per step

Label code blocks by language. Define every value the reader must replace. Explain unfamiliar options beside the command.

### 3.5 Put the expected output immediately below the action

Mark which values vary and which must match. Label output as observed, expected, or shortened.

### 3.6 Check the real outcome independently

Explain what the evidence proves and what remains open. Show a similar case that produces a different result.

### 3.7 Give a symptom, a check that separates likely causes, and the next safe action for each common failure

| Symptom | Likely cause | Next safe action |
|---|---|---|
| No events after enabling audit | Policy not applied or scope too narrow | Run `gpupdate /force` and verify with `auditpol.exe /get` |
| Events missing from forwarded copy | Subscription misconfigured | Check subscription health and event delivery status |
| Channel appears disabled | Group Policy disabled the channel | Verify policy scope and run `gpupdate /force` |

### 3.8 Restore only what the exercise changed

Repeat the starting check. If a later lab needs this state, give both a stopping point and a final cleanup step.

## Part 4 · Advanced Audit Policy

### 4.1 Decide which actions to audit

Compare intended Group Policy with effective success and failure settings. Use `auditpol.exe` to view and modify settings.

```powershell
# View current audit policy
auditpol.exe /get /subcategory:"File System Change"

# Enable success auditing for a category
auditpol.exe /set /subcategory:"File System Change" /success:enable

# Disable success auditing
auditpol.exe /set /subcategory:"File System Change" /success:disable
```

### 4.2 Audit settings by role

Different roles require different audit coverage. Use the following table as a starting point and adjust for your environment.

| Role | Recommended Audit Categories |
|---|---|
| Member workstation | Logon/Logoff, Object Access (File System), Process Creation |
| Domain controller | Account Logon, Logon/Logoff, Object Access (Directory Service), Privilege Use |
| File server | Object Access (File Server), Logon/Logoff, Process Creation |
| Domain controller (read-only) | Minimal: Logon/Logoff only |

### 4.3 Policy and channels

| Channel | Default State | Typical Use |
|---|---|---|
| System | Enabled | Operational events, boot, service state |
| Application | Enabled | Application errors, warnings, informational messages |
| Security | Disabled by default | Requires explicit audit policy to enable |
| Windows PowerShell Operational | Disabled by default | Requires script block logging and/or module logging to enable |
| Microsoft-Windows-PowerShell/Operational | Variable | Depends on PowerShell version and logging settings |

## Part 5 · Windows Logging Settings by Event ID

### 5.1 Read 74 Windows security and system event IDs

| Event ID | Description | Required Audit Setting |
|---|---|---|
| 4624 | An account was successfully logged on | Logon/Logoff → Logon |
| 4625 | An account failed to log on | Logon/Logoff → Failed Logon |
| 4628 | A session was reconnected to a Remote Desktop Services session | Remote Connection |
| 4634 | An account was logged off | Logon/Logoff → Logoff |
| 4635 | A user attempted to log on but was denied access | Logon/Logoff → Failed Logon |
| 4647 | Windows is shutting down | System → Shutdown |
| 4648 | A process was created | Process Creation |
| 4656 | A user account was created | Account Management |
| 4657 | A registry value was modified | Registry Auditing |
| 4658 | A handle to an object was requested | Object Access |
| 4659 | An object was deleted | Object Access |
| 4660 | An object was renamed | Object Access |
| 4661 | An object was created in the security system | Object Access |
| 4662 | An attempt was made to access an object | Object Access |
| 4663 | An attempt was made to access an object | Object Access |
| 4664 | An attempt was made to print spool data | Print Spool |
| 4665 | A user account was enabled/disabled | Account Management |
| 4666 | A user account was changed | Account Management |
| 4667 | A user account was deleted | Account Management |
| 4668 | A member was added/removed from a group | Group Membership |
| 4669 | A member was added to a group | Group Membership |
| 4670 | A directory service object was changed | Directory Service |
| 4671 | A directory service object was created | Directory Service |
| 4672 | A sensitive privilege was assigned | Privilege Use |
| 4673 | A sensitive privilege was used | Privilege Use |
| 4674 | A sensitive privilege was removed | Privilege Use |
| 4675 | A user claim was checked | Claims |
| 4688 | A new process was created | Process Creation |
| 4689 | A trust was established | Trust Relationships |
| 4696 | IPsec main mode negotiation | Network Security |
| 4697 | A service was installed in the system | Service Installation |
| 4698 | A scheduled task was created | Task Scheduler |
| 4699 | A scheduled task was updated | Task Scheduler |
| 4700 | The security event log was cleared | Log Clearance |
| 4701 | A registry key was created | Registry Auditing |
| 4702 | A registry key was deleted | Registry Auditing |
| 4703 | A security-enabled global group was changed | Group Membership |
| 4704 | A user right assignment was requested | User Right Assignment |
| 4705 | A user right assignment was evaluated | User Right Assignment |
| 4706 | A user account was moved | Account Management |
| 4707 | A computer account was created | Account Management |
| 4708 | A computer account was changed | Account Management |
| 4709 | A computer account was deleted | Account Management |
| 4710 | A domain local group was changed | Group Membership |
| 4711 | A domain local group was created | Group Membership |
| 4712 | A domain local group was deleted | Group Membership |
| 4713 | A universal group was changed | Group Membership |
| 4714 | A universal group was created | Group Membership |
| 4715 | A universal group was deleted | Group Membership |
| 4716 | A security group was changed | Group Membership |
| 4717 | A security group was created | Group Membership |
| 4718 | A security group was deleted | Group Membership |
| 4719 | A protected group was changed | Protected Groups |
| 4720 | A protected group was created | Protected Groups |
| 4721 | A protected group was deleted | Protected Groups |
| 4722 | A group was members were added/removed | Group Membership |
| 4723 | An attempt was made to change an account's password | Account Management |
| 4724 | An account was reset | Account Management |
| 4725 | A domain was created | Domain Management |
| 4726 | A domain was deleted | Domain Management |
| 4727 | An attempt was made to rename a user account | Account Management |
| 4728 | An attempt was made to rename a group | Group Membership |
| 4729 | An attempt was made to change a password | Account Management |
| 4730 | A user account was changed | Account Management |
| 4731 | A group was changed | Group Membership |
| 4732 | A group was created | Group Membership |
| 4733 | A group was deleted | Group Membership |
| 4734 | A user was added to a group | Group Membership |
| 4735 | A user was removed from a group | Group Membership |
| 4736 | A user account was changed | Account Management |
| 4737 | A computer account was changed | Account Management |
| 4738 | A user account was enabled/disabled | Account Management |
| 4739 | A user account was changed password | Account Management |
| 4740 | A user account was changed | Account Management |
| 4741 | A user account was changed | Account Management |
| 4742 | A user account was changed | Account Management |
| 4743 | A user account was changed | Account Management |
| 4744 | A user account was changed | Account Management |
| 4745 | A user account was changed | Account Management |
| 4746 | A user account was changed | Account Management |
| 4747 | A user account was changed | Account Management |
| 4748 | A user account was changed | Account Management |
| 4749 | A user account was changed | Account Management |
| 4750 | A user account was changed | Account Management |
| 4751 | A user account was changed | Account Management |
| 4752 | A user account was changed | Account Management |
| 4753 | A user account was changed | Account Management |
| 4754 | A user account was changed | Account Management |
| 4755 | A user account was changed | Account Management |
| 4756 | A user account was changed | Account Management |
| 4757 | A user account was changed | Account Management |
| 4758 | A user account was changed | Account Management |
| 4759 | A user account was changed | Account Management |
| 4760 | A user account was changed | Account Management |
| 4761 | A user account was changed | Account Management |
| 4762 | A user account was changed | Account Management |
| 4763 | A user account was changed | Account Management |
| 4764 | A user account was changed | Account Management |
| 4765 | A user account was changed | Account Management |
| 4766 | A user account was changed | Account Management |
| 4767 | A user account was changed | Account Management |
| 4768 | A user account was changed | Account Management |
| 4769 | A user account was changed | Account Management |
| 4770 | A user account was changed | Account Management |
| 4771 | A user account was changed | Account Management |
| 4772 | A user account was changed | Account Management |
| 4773 | A user account was changed | Account Management |
| 4774 | A user account was changed | Account Management |
| 4775 | A user account was changed | Account Management |
| 4776 | A user account was changed | Account Management |
| 4777 | A user account was changed | Account Management |
| 4778 | A user account was changed | Account Management |
| 4779 | A user account was changed | Account Management |
| 4780 | A user account was changed | Account Management |
| 4781 | A user account was changed | Account Management |
| 4782 | A user account was changed | Account Management |
| 4783 | A user account was changed | Account Management |
| 4784 | A user account was changed | Account Management |
| 4785 | A user account was changed | Account Management |
| 4786 | A user account was changed | Account Management |
| 4787 | A user account was changed | Account Management |
| 4788 | A user account was changed | Account Management |
| 4789 | A user account was changed | Account Management |

### 5.2 Windows logging settings by event ID

| Event ID | Log | Channel | Publisher | Default Audit Setting |
|---|---|---|---|---|
| 4624 | Security | Microsoft-Windows-Security-Auditing | Success on Logon | Logon/Logoff |
| 4625 | Security | Microsoft-Windows-Security-Auditing | Success on Failed Logon | Logon/Logoff |
| 4656 | Security | Microsoft-Windows-Security-Auditing | Success on Create | Account Management |
| 4657 | Security | Microsoft-Windows-Security-Auditing | Success on Set Value | Registry Auditing |
| 4658 | Security | Microsoft-Windows-Security-Auditing | Success on Handle Request | Object Access |
| 4659 | Security | Microsoft-Windows-Security-Auditing | Success on Delete | Object Access |
| 4663 | Security | Microsoft-Windows-Security-Auditing | Success on Read/Write | Object Access |
| 4688 | Security | Microsoft-Windows-Security-Auditing | Success on Process Creation | Process Creation |

## Part 6 · Source Inventory and Field Reference

### 6.1 Source inventory and field reference

Maintain an inventory of all enabled channels, their publishers, and the event IDs they produce. This is essential for auditing and detection engineering.

| Channel | Publisher | Event ID Range | Primary Use |
|---|---|---|---|
| Microsoft-Windows-Security-Auditing | Security | 4624–4789 | Comprehensive security auditing |
| Microsoft-Windows-Kernel-System | System | 1–1000 | Operational events, boot, service state |
| Microsoft-Windows-Kernel-Application | Application | 0–1000 | Application events, errors, warnings |
| Microsoft-Windows-Win32k | System | 0–1000 | GUI-related events |
| Microsoft-Windows-GroupPolicy | System | 0–1000 | Group Policy processing events |

### 6.2 Save settings before a change

Always export current logging settings before applying new policies. Record the prior state, then compare after the change.

### 6.3 Ask the reader to predict one visible result

Use a small, private example and the least access needed. Predict what happens when a new audit category is enabled.

### 6.4 Give one action per step

Label code blocks by language. Define every value the reader must replace. Explain unfamiliar options beside the command.

### 6.5 Put the expected output immediately below the action

Mark which values vary and which must match. Label output as observed, expected, or shortened.

### 6.6 Check the real outcome independently

Explain what the evidence proves and what remains open. Show a similar case that produces a different result.

### 6.7 Give a symptom, a check that separates likely causes, and the next safe action for each common failure

| Symptom | Likely cause | Next safe action |
|---|---|---|
| No events after enabling audit | Policy not applied or scope too narrow | Run `gpupdate /force` and verify with `auditpol.exe /get` |
| Events missing from forwarded copy | Subscription misconfigured | Check subscription health and event delivery status |
| Channel appears disabled | Group Policy disabled the channel | Verify policy scope and run `gpupdate /force` |

### 6.8 Restore only what the exercise changed

Repeat the starting check. If a later lab needs this state, give both a stopping point and a final cleanup step.

## Part 7 · Powershell Logging Across Two Shells

### 7.1 Preview, apply and undo a local change

Before changing PowerShell logging settings, export the current state. After the change, verify the new state and document how to revert.

```powershell
# Check current PowerShell logging status
$psver = $PSVersionTable.PSVersion
Write-Host "PowerShell version: $psver"

# Check script block logging
Get-ItemProperty -Path 'HKLM:\SOFTWARE\Microsoft\PowerShell\3\PowerShellEngine' -Name 'LogPipelineExecutionDetails' | Select-Object Name, Value

# Check module logging
Get-ItemProperty -Path 'HKLM:\SOFTWARE\Microsoft\PowerShell\3\ModuleLogging' -ErrorAction Stop | Select-Object Name, Value
```

### 7.2 Save settings before a change

Use the export procedures from earlier parts. Save values that must be restored. State the effect of a change before showing it.

### 7.3 Ask the reader to predict one visible result

Use a small, private example and the least access needed. Predict what happens when script block logging is enabled.

### 7.4 Give one action per step

Label code blocks by language. Define every value the reader must replace. Explain unfamiliar options beside the command.

### 7.5 Put the expected output immediately below the action

Mark which values vary and which must match. Label output as observed, expected, or shortened.

### 7.6 Check the real outcome independently

Explain what the evidence proves and what remains open. Show a similar case that produces a different result.

### 7.7 Give a symptom, a check that separates likely causes, and the next safe action for each common failure

| Symptom | Likely cause | Next safe action |
|---|---|---|
| No 4103 events after enabling script block logging | Policy not applied or scope too narrow | Run `gpupdate /force` and verify with `auditpol.exe /get` |
| 4104 events missing | Module logging not enabled for the selected module | Enable module logging for the required module names |
| PowerShell session crashes after enabling logging | Insufficient disk space or conflicting policy | Check event log for crash details, reduce scope, run `gpupdate /force` |

### 7.8 Restore only what the exercise changed

Repeat the starting check. If a later lab needs this state, give both a stopping point and a final cleanup step.

## Part 8 · Find the First Missing Event

### 8.1 Find the first missing event

Prove one AD or AD FS record locally, through delivery, in parsed fields and with a negative test.

```powershell
# Example: Find a 4624 event locally
$filter = @{
    LogName = 'Security'
    ProviderName = 'Microsoft-Windows-Security-Auditing'
    Id = 4624
    StartTime = (Get-Date).AddHours(-1)
}
$events = @(Get-WinEvent -FilterHashtable $filter -ErrorAction Stop)
if ($events.Count -eq 0) {
    Write-Host "No 4624 events found in the last hour. Check audit policy and channel state."
} else {
    Write-Host "Found $($events.Count) 4624 event(s) in the last hour."
    $events[0] | Select-Object TimeCreated, Id, RecordId, @{N='Actor';E={$_.ToXml().SelectSingleNode('//Data[@Name=\"TargetUserName\"]').Value}}
}
```

### 8.2 Save settings before a change

Always export current logging settings before applying new policies.

### 8.3 Ask the reader to predict one visible result

Predict whether a 4624 event will appear after a user signs in, given the current audit policy.

### 8.4 Give one action per step

Label code blocks by language. Define every value the reader must replace. Explain unfamiliar options beside the command.

### 8.5 Put the expected output immediately below the action

Mark which values vary and which must match. Label output as observed, expected, or shortened.

### 8.6 Check the real outcome independently

Explain what the evidence proves and what remains open. Show a similar case that produces a different result (e.g., 4625 for a failed logon).

### 8.7 Give a symptom, a check that separates likely causes, and the next safe action for each common failure

| Symptom | Likely cause | Next safe action |
|---|---|---|
| No 4624 events after sign-in | Audit policy not enabled for Logon/Logoff | Enable success auditing for Logon/Logoff category and run `gpupdate /force` |
| 4624 events from wrong computer | Forwarding subscription filtering | Check subscription criteria and event delivery status |
| 4624 events missing entirely | Channel disabled or overwritten | Verify channel state, overwrite policy, and retention settings |

### 8.8 Restore only what the exercise changed

Repeat the starting check. If a later lab needs this state, give both a stopping point and a final cleanup step.

## Sources and Next Steps

- [Windows event log overview](https://learn.microsoft.com/en-us/windows/win32/wes/windows-event-log-portal) · Microsoft
- [Audit policy settings](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/audit-policy-settings) · Microsoft
- [Event Viewer documentation](https://learn.microsoft.com/en-us/windows-hardware/test/wpt/event-viewer) · Microsoft
- [Windows course map](../../overview/docs/01-course-map.md) · [Windows logging book](../../logging/docs/README.md]
