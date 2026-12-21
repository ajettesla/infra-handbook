# Windows logging lab

[Learn from the beginning](what-is-a-log.md) · [AD auditing](02-domain-controller.md) · [AD FS auditing](05-adfs-auditing.md) · [Troubleshooting](troubleshooting.md) · [Self-test](self-test.md)

A Windows event is one record of something a computer noticed. Start by reading one that already exists. You can complete the first two parts without Active Directory, a collector or a policy change.

**[Read your first event](04-event-logs.md)** · [Find a missing event](#find-a-missing-event) · [Settings by ID](19-logging-matrix.md) · [74 event IDs](21-event-catalogue.md) · [Scripts and previews](scripts.md) · [Glossary](glossary.md)

## Choose your path

| Your goal | Start | Then prove |
|---|---|---|
| Beginner learning on one PC | [What a log records](what-is-a-log.md) → [First event](04-event-logs.md) → [Event Viewer](event-viewer.md) | Find the same record in PowerShell and a saved file |
| Administrator enabling an audit | [Policy choices](audit-basics.md) → [Save current settings](01-log-types.md) → [Choose your service](18-server-sources.md) | Show the applied setting, one matching action and one that should stay quiet |
| Analyst investigating an alert | [Read the fields](event-fields.md) → [Event meanings](21-event-catalogue.md) → [Trace delivery](08-delivery.md) | Explain where a record was lost or what the evidence supports |

## Learn in eight parts

| Part | Start here | Result |
|---|---|---|
| 1 | [Understand](what-is-a-log.md) | Identify the writer, destination and event |
| 2 | [Look](04-event-logs.md) | Filter, save and reopen a real event |
| 3 | [Choose what to record](audit-basics.md) | Separate policy, object rules and extra fields |
| 4 | [Protect and size logs](retention.md) | Estimate coverage and preserve a private copy |
| 5 | [Collect centrally](central-collection.md) | Find one record at each step |
| 6 | [Choose a service](18-server-sources.md) | Enable and verify only the source needed |
| 7 | [Look up an ID](21-event-catalogue.md) | Match provider, host, controls and fields |
| 8 | [Investigate and fix](15-event-xml.md) | Rebuild a session, resolve a gap and test yourself |

Use the numbered menu or the Next link at the end of each lesson. Start with parts 1 and 2. Choose only the later labs for the services you have installed.

## Find a missing event

| I want evidence of | Where to look first | What must be configured | Next exercise |
|---|---|---|---|
| A domain user is created, disabled or locked | Writing domain controller (DC) → Security → 4720, 4725, 4740 | User Account Management, success | [Create a disabled test account](02-domain-controller.md) |
| A user joins or leaves a security group | DC → Security → 4728/4729 global, 4732/4733 domain local, 4756/4757 universal | Security Group Management, success | [Test one membership change](02-domain-controller.md) |
| An AD attribute changes | Writing DC → Security → 5136 | Directory Service Changes, success **and** a matching audit rule on the object | [Change one description](03-directory-objects.md) |
| An account exercises a right on an AD object | DC → Security → 4662 | Directory Service Access **and** an audit rule matching the operation and outcome | [Inspect the right and object](03-directory-objects.md) |
| AD FS checks fresh credentials | Federation node → Security → 1202/1203 | Service right, Application Generated, AD FS event selections and audit level | [Enable all four controls](05-adfs-auditing.md) |
| AD FS issues a token or fails to issue one | Federation node → Security → 1200/1201 | Same controls, then a request reaching token issuance | [Compare with AD FS/Admin](05-adfs-auditing.md) |
| Kerberos issues a ticket, NTLM validates credentials, a server accepts a logon | DC 4768/4769, account authority 4776, receiving machine 4624/4625 | Different Account Logon and Logon/Logoff policies | [Trace the same request](06-authentication.md) |
| An application uses NTLM or an insecure LDAP bind | DC NTLM/Operational 8004 or Directory Service 2889 | Additional NTLM audit options or temporary LDAP diagnostics | [NTLM](06-authentication.md) and [LDAP](10-ntds-ldap.md) |
| A process runs, a key changes, a script executes or a WMI call fails | Executing host → Security 4688/4657, PowerShell 4104 or WMI Activity 5858 | Each has a separate control. Command-line capture is an extra setting | [Processes](process-creation.md), [PowerShell](07-more-sources.md), [Registry](16-registry-files.md), [WMI](13-remote-access.md) |
| A CA issues a certificate, DNS changes or DHCP leases an address | CA Security 4887, DNS Audit 515 or DHCP audit text | Role-specific settings, filters and file readers | [AD CS](12-certificates.md), [DNS](17-dns-dhcp.md) and [DHCP](dhcp.md) |
| The source has an event but the monitoring system does not | Source → Windows Event Collector → monitoring platform | Channel permissions, subscription query, transport and field mapping | [Validate delivery](08-delivery.md) |

## First five minutes

Read one existing [System record](04-event-logs.md). For a domain controller or AD FS server, start with the [read-only checks](scripts.md#first-five-minutes).

## Scripts and configuration

[Choose a preview, a query or a controlled change](scripts.md). The settings list is a reference. Do not run every command on one machine.

## Test status

| Check | Coverage |
|---|---|
| Automated on each build | Lesson links and numbers, PowerShell syntax, sample XML, audit policy previews, simulated AD FS settings and event filters |
| Windows test machine | Reading a System event, exact record lookup, local export and readback, plus selected Security queries |
| Live service testing pending | Domain changes, AD FS requests, certificates, installed products, collection routes and policies on your own Windows build |

Check the [latest workflow results](https://github.com/ajettesla/infra-handbook/actions/workflows/docs.yml). Examples with invented values show the expected shape. They are not captured from your machines.

<span id="course-map-for-part-18"></span>

## Continue learning

[Windows course map](../../overview/docs/01-course-map.md) · [Investigation workbook](../../labs/docs/19-investigation-workbook.md) · [Windows overview](../../overview/docs/00-index.md)

---

**Next** · [1.1 · What a log records](what-is-a-log.md)
