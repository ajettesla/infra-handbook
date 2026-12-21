# Apply one domain audit policy

**How-to** · Intermediate · Domain lab  
[Course home](README.md) · [Lab status](README.md#test-status) · [Glossary](glossary.md)

A domain policy sets the same choice on a defined group of computers. Start with one lab computer and one observable result.

## Prerequisites

Use a delegated policy editor. Prepare [the existing settings report](01-log-types.md) and a separate lab computer OU [directory container]. Avoid changing default domain policies.

## Steps

**Domain-managed servers.** Use `gpmc.msc` from an authorized management station. Create a separate lab GPO [Group Policy Object] for the target computers. Use a lab domain or filter the link to a test computer with Read and Apply Group Policy. Keep the permissions required for computer policy processing. Confirm that an unrelated machine stays unchanged. Keep DCs in their normal OU [organizational unit]. Give AD FS member servers a different policy. Record Link, Security Filtering and a before report. Do not edit the default domain policies for these exercises.

1. Open **Computer Configuration → Policies → Windows Settings → Security Settings**.
2. Under **Local Policies → Security Options**, enable **Audit: Force audit policy subcategory settings (Windows Vista or later) to override audit policy category settings** for this advanced-policy design. Resolve any legacy category policies first.
3. Go to **Advanced Audit Policy Configuration → Audit Policies**. Choose the category and subcategory from the role lesson. Select **Configure the following audit events**, then Success, Failure or both. Preserve any existing approved coverage.
4. On the target run the checks below. Inspect the applied GPOs and the winning value. If excluded, check filtering, replication, link scope and **Microsoft-Windows-GroupPolicy/Operational** before changing anything locally.

```powershell
gpupdate.exe /target:computer /force
gpresult.exe /scope computer /r
auditpol.exe /get /category:*
auditpol.exe /list /subcategory:* /v
```

### Test one change

Under **Detailed Tracking → Audit Process Creation** select Success for the pilot. Keep any required failure setting already in place. Record the earlier GPO [Group Policy Object] state and target scope. Refresh after applying the change.

```powershell
gpupdate.exe /target:computer /force
gpresult.exe /scope computer /r
auditpol.exe /get /subcategory:"Process Creation"
```

## What you should see

The test policy appears in the applied computer policies. The Process Creation row should include Success. Then [start one harmless process](process-creation.md). Check the source before the collector.

## If it goes wrong

| Symptom | Check |
|---|---|
| Policy absent | Computer OU, link state, security filtering and replication between DCs |
| Policy applied but wrong flag | Another policy won, or a legacy category conflicts. Inspect the computer report and GroupPolicy/Operational |
| No command line | Argument capture is independent of the process audit |

## Restore and verify

Return the setting to its saved value in the test GPO. If the link was temporary, remove only that link after checking its scope. Refresh again. Compare the effective flags with the original report. Local edits can disappear at the next domain refresh.

## References

[Advanced audit policy settings](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/advanced-security-audit-policy-settings)

---

**Next** · [3.4 · Preview, apply and undo a local change](local-policy.md)
