# Filter, save and reopen events

**Tutorial** · Beginner · Windows desktop  
[Course home](README.md) · [Lab status](README.md#test-status) · [Glossary](glossary.md)

A custom view remembers a search. An export keeps a copy of the records found at a particular time.

## Goal

Keep a search you can reuse and a separate copy you can verify offline.

## Prerequisites

Complete [the first event exercise](04-event-logs.md) on a Windows desktop. Use a private local folder. A filtered export can still include sensitive fields.

## Steps

1. In **Event Viewer → Windows Logs → System**, select **Filter Current Log**. Choose the last hour or a period covering your known record. Enter its event ID and select OK.
2. Open one result. Write down Computer, Provider, EventRecordID and TimeCreated from **Details → XML View**. A single ID may appear under several sources.
3. Choose **Save Filter to Custom View** from the Actions pane. Name it `Lab system events`. Alternatively choose **Create Custom View**, select **By log → Windows Logs → System** and repeat the filter. Keep it private where that option is available.
4. Return to the filtered System log and choose **Save Filtered Log File As**. Save a new `System-lab.evtx` in the private folder. If prompted about display information, include the needed language for offline reading on another computer.
5. Choose **Clear Filter** on the live view. This resets your search. Leave **Clear Log** untouched.
6. Choose **Action → Open Saved Log**, open the EVTX file and compare the saved record with your notes.

## What you should see

The saved view under Custom Views runs its criteria against current records. The EVTX under Saved Logs contains the exported records. An XML file exported from the custom view definition contains a query, not the evidence.

## Verify

Open the saved record and match the original computer, provider, time and record number. A newly arriving event can change the live view without changing the exported file.

## Troubleshooting

| Symptom | Fix |
|---|---|
| No rows | Widen the time range. Remove the level filter and check the selected log |
| XML but no readable description | Inspect provider and version. Keep the original EVTX and any exported display resources together |
| File has only a query | Return to the filtered channel and save the filtered log as EVTX |

Remove the lab view from Custom Views when finished. Keep the export under your agreed retention policy [how long a file may be kept].

## References

[Saving events to a log file](https://learn.microsoft.com/en-us/windows/win32/wes/saving-events-to-a-log-file) · [Microsoft wevtutil commands](https://learn.microsoft.com/en-us/windows-server/administration/windows-commands/wevtutil)

---

**Next** · [2.3 · Query events in PowerShell and wevtutil](query-events.md)
