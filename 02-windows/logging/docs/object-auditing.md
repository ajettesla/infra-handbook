# File and Registry audit rules

**How-to** · Intermediate · Server 2022 lab  
[Course home](README.md) · [Lab status](README.md#test-status) · [Glossary](glossary.md)

A user can have permission to write a file while Windows records no file-access event. The permission and the audit rule have separate jobs.

## Prerequisites

Use a spare member server with a disposable file and a separate ordinary test identity.

Record the [starting settings](01-log-types.md) before any change. Use only your own isolated lab. Follow the domain policy owner for managed computers.

## Steps

A DACL [list of permission rules] decides whether access is allowed. A SACL [list of audit rules] selects the identities, operations and outcomes to record. Changing the auditing page does not grant access. An audit of successful writes will remain quiet during reads or denied writes. Some global object audit settings can add coverage. Check them before concluding there is no rule.

### Reproducible file exercise on a member

1. Create `C:\LabAudit` with a disposable `note.txt`. Give the test user Modify on this folder only. Enable Object Access → Audit File System → Success and Failure on the file server.
2. In folder Properties → Security → Advanced → Auditing → Add, select that user. Choose Success, This folder, subfolders and files, and advanced rights for Create files/write data and Append data. Check the file actually received the inherited entry. To test denials separately add a Failure entry for a right the test user lacks on a second read-only file.
3. As the ordinary user append a line using `Add-Content -LiteralPath C:\LabAudit\note.txt -Value 'LAB-FILE-042'`. Read it once. Compare the records for the write and the read.
4. As the investigator find Security 4656 [handle requested] and 4663 [an audited right used]. Match object path, subject SID, logon ID, process and handle within the same machine and short time. A denied request can appear in 4656 failure. 4663 is a success event. For deletion, 4660 may need a related handle event to recover the path.
5. Remove just the test audit entry and test folder after preserving results. Avoid a recursive “Everyone, every operation” audit on a busy volume.

### Compare with a Registry value

The same two decisions apply to a key. Enable the Registry subcategory and add a rule for Set Value on the lab key. Use [the Registry exercise](16-registry-files.md) for a controlled write. For a directory attribute, use [the DC procedure](03-directory-objects.md).

| Operation | Required subcategory | Rule on the target | Evidence |
|---|---|---|---|
| Append text | File System | Successful Write Data or Append Data | 4663 with the file and right |
| Update a value | Registry | Successful Set Value | 4657 with key and value name |
| Change a description | Directory Service Changes | Successful Write description | 5136 with the changed attribute |

## What you should see

A write by the selected account should match. A read alone should not match the write condition. Other auditing may still record a read.

## If it goes wrong

Inspect the actual identity, selected success or failure, object inheritance and global audit rules. Check the host storing the file.

## Restore and verify

Keep a private copy of results. Remove only the entry and files created for this lab. Restore the test subcategory and verify any existing audit entries remain.

## References

- Continue with [Users, groups and permissions](../../accounts/docs/05-accounts-and-permissions.md).
- [System Audit Policy recommendations](https://learn.microsoft.com/en-us/windows-server/identity/ad-ds/plan/security-best-practices/Audit-Policy-Recommendations) · Microsoft
- [5136(S) A directory service object was modified. - Windows 10](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/event-5136) · Microsoft
- [Audit Directory Service Access - Windows 10](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/audit-directory-service-access) · Microsoft
- [Command line process auditing](https://learn.microsoft.com/en-us/windows-server/identity/ad-ds/manage/component-updates/command-line-process-auditing) · Microsoft
- [Audit File System - Windows 10](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/audit-file-system) · Microsoft
- [SystemPropertiesType Complex Type - Win32 apps](https://learn.microsoft.com/en-us/windows/win32/wes/eventschema-systempropertiestype-complextype) · Microsoft

---

**Next** · [3.6 · Record process creation and arguments](process-creation.md)
