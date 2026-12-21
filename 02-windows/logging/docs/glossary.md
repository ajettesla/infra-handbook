# Glossary

**Reference** · Beginner · Server 2022 and Windows 11  
[Course home](README.md) · [Lab status](README.md#test-status)

Use these terms when reading an event. The examples refer to the same computer unless stated otherwise.

## Records

| Term | Meaning |
|---|---|
| Event | One record of activity, such as a service starting |
| Log | A collection of records kept over time |
| Provider or publisher | Component that describes and writes events, such as Service Control Manager |
| Channel | Named destination such as System. Many providers may share one |
| Event ID and version | The kind of event and the layout of its fields for a given provider |
| Record ID | Number for one occurrence in that log history. Another computer can use the same number |
| XML | Text format with named elements. It preserves fields the display message can hide |
| EVTX | A Windows event log file, either active or exported |
| ETW and ETL | Event Tracing for Windows records selected activity. A trace session can save an ETL data file |
| UTC | Common time standard. Record the local offset when comparing clocks |
| PID | Number assigned to a running process. It can be reused later |

## Identity and policy

| Term | Meaning |
|---|---|
| AD DS and DC | Active Directory Domain Services stores identities. A domain controller runs that service |
| AD FS | Active Directory Federation Services checks identities and issues tokens [proof for a trusting application] |
| AD CS and CA | Active Directory Certificate Services includes a certificate authority that handles certificate requests |
| OU | Organizational unit, a container for directory objects |
| GPO | Group Policy Object, a collection of settings applied to selected computers or users |
| Audit | Record of a selected action or decision. A policy chooses which outcomes Windows reports |
| Category and subcategory | Broad family and narrower control. Detailed Tracking includes Process Creation |
| SID | Security identifier for an account or group. Names can change |
| DACL | Discretionary access control list. Its entries grant or deny access |
| SACL | System access control list. Its audit entries select operations, users and outcomes to report |
| Inheritance | Passing applicable rules from a container to objects inside it |
| Effective policy | Settings actually applied after local and domain rules take effect |
| Marker | Unique, harmless test text used to locate a specific operation |

## Services and tools

| Term | Meaning |
|---|---|
| DNS and DHCP | DNS resolves a name to a record. DHCP lends an address and network settings to a client |
| Kerberos and NTLM | Kerberos uses tickets for service access. NTLM is an older challenge and response method |
| LDAP | Protocol for looking up or changing directory objects |
| WMI and WinRM | WMI exposes management data. WinRM can carry management requests between machines |
| RDP and NPS | RDP provides remote desktops. Network Policy Server evaluates network access requests |
| IIS and SMB | IIS hosts websites. SMB carries file and printer sharing requests |
| Sysmon | An additional Windows monitoring source with independent event numbers and filters |
| TLS | Protocol protecting network traffic while it travels |
| Forwarder | Program that sends a selected copy of data to a receiver |
| Group Policy refresh | Reapplying the policies that currently cover a computer or user |
| Administrative rights | Permission to manage a machine or specific service. Separate rights can govern log access |

## Collection and evidence

| Term | Meaning |
|---|---|
| Retention | How long evidence remains available |
| Rotation | Moving to a new file or reusing old space as a log fills |
| EPS | Number of events per second |
| WEF and WEC | Windows Event Forwarding sends selected records. Windows Event Collector receives them |
| Subscription | Collector configuration selecting machines, events and delivery settings |
| Agent | Program that reads and sends selected local data |
| SIEM | Security information and event management platform for searching records and evaluating detection rules |
| Parser | Software that converts raw text or XML into fields used by a search tool |
| UDM | Unified Data Model, the common field layout used by Google SecOps |
| Hash | File fingerprint used to compare two copies. Its value needs separate protection |
| Negative control | Similar test action expected to produce no match for the chosen condition |
| Rollback | Returning only the settings changed during your test to their prior values |

## References

[Microsoft event channels](https://learn.microsoft.com/en-us/windows/win32/wes/defining-channels)

---

**Next** · [1.1 · What a log records](what-is-a-log.md)
