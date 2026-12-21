# Channels and file locations

**Reference** · Beginner · Server 2022 and Windows 11  
[Course home](README.md) · [Lab status](README.md#test-status) · [Glossary](glossary.md)

Start with the computer that handled the action. A channel name tells you where to look on that computer.

| Source | Typical starting state on a new installation | Manual work or verification | Example |
|---|---|---|---|
| Windows Logs → System | Usually active | Check provider and service state | Service Control Manager 7045, service installed |
| Application | Usually active | The application must actually report to it | Application Error 1000 on an applicable crash |
| Security | Normally active. Audit subcategories vary with role, build and policy | Check effective success and failure choices. Some objects and applications require more | Windows auditing 4624, AD FS Auditing 1200 |
| Setup | Available for setup and servicing activity | Correlate with feature and update history | Role installation or servicing problem |
| Forwarded Events | A destination can exist before a subscription does | Configure collector, permitted sources, filter and delivery | Copy of a DC event |
| Directory Service, DFS Replication, DNS Server | Available with the associated services | Inspect each service's own configuration | NTDS diagnostics and SYSVOL replication health |
| Applications and Services Logs → Admin or Operational | Some active by default, others disabled or absent | Discover the installed internal name and state, then check feature settings | AD FS/Admin, TaskScheduler/Operational |
| Analytic and Debug | Often hidden or disabled | View → Show Analytic and Debug Logs. Enable briefly for one approved reproduction | WMI trace, AD FS debug, DNS analytical |
| Text files and traces | Application-specific | Use a file or trace reader with appropriate access and rotation handling | DHCP audit text, IIS W3C files, ETL traces and PowerShell transcripts |

EVTX stores Windows event records. ETL [Event Trace Log] stores trace data. An XML rendering is a view of a record. It can carry different fields from the displayed message. Do not tail binary EVTX or ETL files as plain text.

## Location and access

Many Windows logs live under `%SystemRoot%\System32\winevt\Logs`. For example, System often uses `System.evtx`. Administrators can move files. The channel properties show the actual location. Use the installed log name in a query.

| Event Viewer area | Typical use |
|---|---|
| Windows Logs → Setup | Setup and servicing operations |
| Windows Logs → Forwarded Events | Selected records received from other computers |
| Applications and Services Logs | Separate application or role channels. Admin highlights problems and Operational tracks activity |
| View → Show Analytic and Debug Logs | Optional investigation channels. Some require stopping capture before reading |

A denied read, an absent role and a disabled channel have different causes. A low severity level can still describe an important audit failure. Outcome fields and the provider's definition carry the meaning.

[Detailed channel and text-file inventory](20-source-inventory.md)

## References

[Microsoft event channels](https://learn.microsoft.com/en-us/windows/win32/wes/defining-channels)

---

**Next** · [1.4 · Read the parts of one event](event-fields.md)
