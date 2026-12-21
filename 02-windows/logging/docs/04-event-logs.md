# Find your first Windows event

<span id="event-logs-and-audit-policy"></span>

**Tutorial** · Beginner · Server 2022 and Windows 11  
[Course home](README.md) · [Lab status](README.md#test-status) · [Glossary](glossary.md)

See what your computer already recorded before choosing anything new to log.

## Understand the command before running it

A **query** [request for matching records] leaves the stored events unchanged. A **filter** [rule for including results] narrows what you see. Here the first filter chooses System. The second finds one specific record by its number.

| PowerShell notation | How to read it |
|---|---|
| `Get-WinEvent` | Ask Windows for event records |
| `-LogName System` | Choose the local System channel |
| `-MaxEvents 1` | Return at most one record. This channel is read newest first by default |
| `-ErrorAction Stop` | Stop on an error so the example cannot silently continue with a bad result |
| `$event =` | Keep the result under a name for the current PowerShell window |
| `$event.RecordId` | Read one property [named value] of that result |
| `\|` | Pass the result to the next command |
| `Format-List` | Display selected properties one per line |
| `-FilterXPath` | Match a path through the XML. Here the condition is inside System |
| `-eq` and `-and` | Compare for equality and require both tests to pass |

**Server Core** is a Windows Server installation without the usual desktop tools. A **shell** is the program interpreting your commands. Start one PowerShell window and keep it open. Variables such as `$event` disappear when that session closes.

## Goal

Match one existing System event in PowerShell and Event Viewer without creating new activity or changing auditing.

## Prerequisites

Use a Windows desktop with permission to read System. Start as an ordinary user. On Server Core use the PowerShell portion. The graphical exercise needs a desktop with authorized access. Use Windows PowerShell (`powershell.exe`) or PowerShell 7 (`pwsh.exe`).

## Steps

1. Open Windows PowerShell. Keep this window open throughout the exercise.
2. Run this block. It reads the newest available record and saves its number.

```powershell
$event = Get-WinEvent -LogName System -MaxEvents 1 -ErrorAction Stop
$record = $event.RecordId
$event | Format-List MachineName,LogName,ProviderName,Id,RecordId,TimeCreated,Message
```

3. Press Windows+R and run `eventvwr.msc`. Select **Windows Logs → System**.
4. Find the same time, source and ID. Open **Details → XML View**. Compare EventRecordID with `$record`.
5. Run this query in the same PowerShell session. Newer events can arrive while you work.

```powershell
$again = Get-WinEvent -LogName System -FilterXPath "*[System[EventRecordID=$record]]" -MaxEvents 1 -ErrorAction Stop
$again.RecordId -eq $record -and $again.ProviderName -eq $event.ProviderName -and $again.Id -eq $event.Id
```

## What you should see

An illustrative first result is shown below. Your machine, provider, number and time will differ.

```text
MachineName  PC01
LogName      System
ProviderName Service Control Manager
Id           7036
RecordId     812
```

The second query should print `True` while the original record is still available. You do not need ID 7036 specifically.

## Verify

Explain the difference between 7036 and 812. The first identifies a type of event for this provider. The second locates this occurrence in the current System log history.

## Troubleshooting

| Symptom | Check |
|---|---|
| Access denied | Confirm the local reader permission with the owner. Keep the log permissions unchanged |
| No matching events | Check whether System has records and whether the saved number is still present |
| Different first row | Refresh Event Viewer and look up the saved number, since the newest row can change |
| No local Event Viewer | Use the shell check on Server Core |

## Related lessons

- <span id="1-an-events-path"></span> [1.2 · How Windows writes logs](event-path.md).
- <span id="2-inspect-before-changing-anything"></span> [2.3 · Query events in PowerShell and wevtutil](query-events.md).
- <span id="3-put-the-policy-on-the-correct-machine"></span> [3.3 · Apply one domain audit policy](group-policy.md) · [3.6 · Record process creation and arguments](process-creation.md).
- <span id="4-object-access-has-a-second-gate"></span><span id="reproducible-file-exercise-on-a-member"></span> [3.5 · File and Registry audit rules](object-auditing.md).
- <span id="directory-example-on-a-dc"></span> [6.3 · AD object changes and access](03-directory-objects.md).
- <span id="5-read-a-raw-4624-as-evidence"></span> [8.1 · Read XML and follow a session](15-event-xml.md).
- <span id="6-preserve-a-window-and-size-the-channel"></span> [4.1 · Size a channel and choose how it fills](retention.md) · [4.2 · Protect evidence and investigate gaps](protect-logs.md).

## References

[Microsoft Get-WinEvent](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.diagnostics/get-winevent?view=powershell-7.5) · [Microsoft wevtutil commands](https://learn.microsoft.com/en-us/windows-server/administration/windows-commands/wevtutil)

---

**Next** · [2.2 · Filter, save and reopen events](event-viewer.md)
