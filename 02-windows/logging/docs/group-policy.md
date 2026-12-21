# Apply one domain audit policy

**How-to** · Intermediate · Domain lab  
[Course home](README.md) · [Lab status](README.md#test-status) · [Glossary](glossary.md)

A domain policy sets the same choice on a defined group of computers. Start with one lab computer and one observable result.

## Prerequisites

Use an account allowed to create, edit and link the test policy. Prepare [the existing settings report](01-log-types.md) and a separate lab computer OU [directory container]. Avoid changing default domain policies.

## Link a test policy to one computer group

1. Open Group Policy Management (`gpmc.msc`) on the machine used for domain administration.
2. Locate the lab OU containing the test computer account. Check which computers would receive a new policy.
3. Right-click that OU. Choose **Create a GPO in this domain, and Link it here**. Name it `Lab-Process-Audit`.
4. Confirm the link and its security filtering [which computers can apply the policy]. Keep the required read permissions. Stop if any production computer could receive the change.
5. Right-click the new GPO and select **Edit**. Use the computer settings below.

Do this once in a test domain. **Replication** means that domain controllers share changes. It may take time for a computer to see the latest policy.

## Steps

Keep DCs in their normal OU. Use a separate policy for AD FS servers. Leave the default domain policies unchanged. Save the link, filtering and previous settings for comparison.

1. Open **Computer Configuration → Policies → Windows Settings → Security Settings**.
2. Under **Local Policies → Security Options**, enable **Audit: Force audit policy subcategory settings (Windows Vista or later) to override audit policy category settings** for this advanced-policy design. Resolve any legacy category policies first.
3. Go to **Advanced Audit Policy Configuration → Audit Policies**. For this first test choose **Detailed Tracking → Audit Process Creation**. Select **Configure the following audit events** and Success. Preserve any existing approved coverage.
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
