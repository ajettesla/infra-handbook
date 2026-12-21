# Decide which actions to audit

**Concept** · Beginner · Server 2022 and Windows 11  
[Course home](README.md) · [Lab status](README.md#test-status) · [Glossary](glossary.md)

An audit records a selected action or decision. Windows can accept a request without recording every step.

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

A category is a broad family such as Object Access. A subcategory is a narrower decision, such as File System or Registry. Basic audit settings choose whole categories. Advanced policy can select success and failure for each subcategory.

Broad settings and detailed settings can conflict. The advanced design uses the subcategory override policy. A domain refresh can replace local choices. The applied settings on the host are stronger evidence than a screenshot of the intended policy.

| Desired evidence | Machine making the decision | Required conditions |
|---|---|---|
| A process starts | Computer running it | Process Creation success. Arguments have a separate switch |
| A specific file changes | File host | File System success and matching audit entries on the object |
| A directory value changes | DC accepting the update | Directory Service Changes success and a matching attribute rule |
| A federation credential check fails | AD FS node handling the request | Service right, Application Generated policy, service event selections and audit detail |
| A scheduled task runs | Computer running the task | Task history channel. Registration has a separate audit event |

Defaults vary with release, role and existing policy. A collector does not enable a missing audit rule. A new policy cannot generate historical records.

## References

[Advanced audit policy settings](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/advanced-security-audit-policy-settings)

---

**Next** · [3.2 · Save settings before a change](01-log-types.md)
