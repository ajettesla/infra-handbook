# Check the Google SecOps parser

**How-to** · Advanced · Google SecOps test workspace  
[Course home](README.md) · [Lab status](README.md#test-status) · [Glossary](glossary.md)

A received record can still have an empty or misplaced user field. Test the parser before enabling an alert.

## Prerequisites

Use authorized read access to a Google SecOps lab feed and a private raw sample. For the rule test use an approved test workspace and one existing AD FS failure.

Save the current routing, filters and parser version. Work in a test destination. Keep raw samples and credentials private.

## Steps

UDM [Unified Data Model] is Google's shared event format. Start from the original event in the ingestion view. Match the actual source, log type, parser version, provider, computer and UTC time. Compare the same event in UDM. `WINEVTLOG` and `WINEVTLOG_XML` have different documentation. Confirm the **installed** parser and version. An XML body alone cannot tell you the right feed type.

| Source evidence | Documented WINEVTLOG behavior to check | Consequence for a rule |
|---|---|---|
| AD FS Auditing 1203 | `metadata.event_type = USER_LOGIN`, `security_result.action = FAIL`. Computer → `target.hostname`. Nested UserId can produce `target.user.userid` plus domain or email. RelyingParty can populate `target.application` | Do not assume a populated client IP or use the federation server as attacker IP. Confirm username format and proxy path |
| Security 5136 | SubjectUserName → `principal.user.userid`, subject SID → `principal.user.windows_sid`. For groups check `GROUP_MODIFICATION` and `target.group.group_display_name`. Other classes can produce `USER_RESOURCE_UPDATE_CONTENT` | A group-only filter misses the description exercise. Check `about.labels` for attribute and operation identifiers. Compare the actual XML parser mapping separately |
| 5136 value | For membership changes check `target.user.user_display_name`. Other values can map to `target.resource.name` | A restored value is another change. Compare operation, target and marker before counting |
| Other event IDs or files | Start with source-specific documentation. Verify `metadata.log_type`, `metadata.product_event_type`, `metadata.event_timestamp` and populated principal, target and outcome fields | Mark unavailable fields explicitly. Raw-only fields need a parser change or another source before writing a rule against them |

Use a time-bounded UDM search. Adjust the log type and confirmed product event code to match the inspected record.

```text
metadata.log_type = "WINEVTLOG"
metadata.product_event_type = "1203"
```

After validating the mapping, test this **single-event lab rule** in a non-alerting test. It counts no attempts and makes no claim of an attack. Use the actual host value and keep the rule out of production paging.

```yaral
rule Lab_ADFS_Credential_Failure {
  meta:
    author = "Infra handbook"
    description = "Validate a mapped credential failure on the lab federation server"
    severity = "LOW"
  events:
    $e.metadata.log_type = "WINEVTLOG"
    $e.metadata.product_event_type = "1203"
    $e.metadata.event_type = "USER_LOGIN"
    $e.security_result.action = "FAIL"
    $e.target.hostname = "ADFS01.lab.example" nocase
  condition:
    $e
}
```

Test against an existing permitted failure, a 1202 success and a 364 service error. Only the first should match. If the raw failure is present but no match occurs, add one field at a time to the search until you find the difference. Verify the host format and whether the user is on the target or principal side. For a repeated-failure detection count distinct requests in a chosen window, compare normal retries and proxy addresses, and add grouping only after confirming the relevant fields. A single 1203 does not establish password spraying.

## What you should see

Compare the raw 1203 and its mapped failure, time, host and target user. With the documented sample mapping, only the matching 1203 on the selected lab host should satisfy the test rule.

## If it goes wrong

If an expected field is missing, compare raw event format, log type and parser version. Check case and host naming. Preserve the difference for the parser owner.

## Restore and verify

End the test without enabling automatic response. Remove temporary test routing if added. Retain a sanitized example, rule version and count.

## References

- [Google WINEVTLOG field mappings](https://docs.cloud.google.com/chronicle/docs/ingestion/default-parsers/winevtlog) and [WINEVTLOG XML mappings](https://docs.cloud.google.com/chronicle/docs/ingestion/default-parsers/winevtlog-xml)
- [YARA-L practice](../../../08-security/siem/yara-l/docs/02-yara-l.md) · [Back to the logging lab](README.md)

---

**Next** · [5.6 · Prove delivery from source to detection](08-delivery.md)
