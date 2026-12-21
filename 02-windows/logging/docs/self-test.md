# Check your work and test yourself

**Tutorial** · Intermediate · Server 2022 and Windows 11  
[Course home](README.md) · [Lab status](README.md#test-status) · [Glossary](glossary.md)

Use one permitted action to show what the records prove. A rule that matches everything cannot distinguish a test from normal activity.

## Prerequisites

Start with your [first System event](04-event-logs.md) or a redacted sample. For directory and federation questions you can reason from the examples without a live server.

## Steps

1. Select an [investigation idea](../../detections/docs/01-catalogue.md). Write down the exact operation, expected computer and source conditions.
2. Keep a private copy of the [lab sheet](https://github.com/ajettesla/infra-handbook/blob/main/02-windows/labs/config/windows-lab-results.csv). Give every stage a result of observed, missing, untested or not applicable.
3. Try a matching action and a near miss. Compare timestamps, provider, identity, result and the raw copy. Mark any field you cannot establish.
4. Use the [three offline examples](../../detections/docs/02-event-sequences.md) to practice matching accounts, hosts and certificate requests.

## Questions

1. Two machines show the same Security record number. Does it identify one operation?
2. A custom view shows 12 events. Does saving the view preserve those 12 records?
3. A shell ran and Security contains 4688 with an empty command line. Which control should you check?
4. A directory user changed. The DC logged 4738 but no 5136. Which two extra controls matter?
5. AD FS produced 1200 without 1202. What might explain it?
6. Is Sysmon 1 the same as Security 1?
7. A host sends 20 events per second averaging 1,200 bytes. Can 512 MiB cover a seven-hour outage?
8. The original event exists, the receiver has its XML, and a field is missing in the search. Where do you look first?
9. A 7045 follows a remote login on the same computer. Is that person the installer?

## What you should see

??? success "Open the answer key after recording your answers"
    1. No. Record numbers are local to a particular log history. Compare computer, channel, provider, time and operation.
    2. No. Save the filtered results as EVTX, reopen them and match a known record.
    3. Check the separate command-line setting. Respect privacy restrictions and inspect a fresh process.
    4. Check Directory Service Changes success on the writing DC and the audit rule for the operator and attribute.
    5. The application may have reused a session. Verify node and audit controls before drawing conclusions.
    6. No. Event numbers require a provider and source.
    7. No. The ideal estimate is 6.21 hours before overhead.
    8. Compare raw XML, expected schema and parser version before changing source policy.
    9. Timing alone is insufficient. Check 4697, the subject session and an approved service deployment record.

## If it goes wrong

Use [the missing event guide](troubleshooting.md) for your first unproven stage. Save the actual result and question that remains. End temporary traces and verify the original state before closing the lab.

## Finish the investigation

Write one sentence describing what the records establish and one describing what remains unknown. Keep raw files private. Continue with the [investigation guide](../../forensics/docs/01-evidence.md).

---

**Next** · [Start here](README.md)
