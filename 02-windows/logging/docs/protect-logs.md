# Protect evidence and investigate gaps

**How-to** · Intermediate · Server 2022 and Windows 11  
[Course home](README.md) · [Lab status](README.md#test-status) · [Glossary](glossary.md)

An investigation needs readable records, reliable time and evidence that a saved copy has stayed unchanged.

## Prerequisites

Use authorized Security read access and a restricted directory from [the starting state exercise](01-log-types.md). Use a dedicated test machine. Follow your organization's privacy rules, permitted purpose and retention period.

!!! warning "Review sensitive fields before enabling collection"
    Command lines, script blocks and transcripts can capture passwords, tokens and personal data. DHCP and web logs can identify users or devices. Limit who can read and export them. Keep original evidence private and share only a redacted copy [sensitive values removed]. Record the deletion date and any legal hold.

## Steps

1. Review `wevtutil.exe gl Security`. Inspect channelAccess [the channel's access rules]. Check the collector using its intended account. Avoid giving it broad administrative rights.
2. Record host, operator, time window and offset. Compare `Get-Date -Format o` and `w32tm.exe /query /status`. A clock adjustment can create apparent negative delivery delays.
3. Export the last 15 minutes into the private directory. This reads existing records. It never clears them.

```powershell
$export = Join-Path $out ('security-' + (Get-Date -Format yyyyMMdd-HHmmss) + '.evtx')
wevtutil.exe epl Security $export '/q:*[System[TimeCreated[timediff(@SystemTime) <= 900000]]]'
if ($LASTEXITCODE -ne 0) { throw 'Event export failed' }
Get-FileHash -LiteralPath $export -Algorithm SHA256
Get-WinEvent -Path $export -MaxEvents 3 | Select-Object TimeCreated, Id, RecordId
```

### Verify the private copy

1. Save the SHA256 result [file fingerprint] with the source, query, record range and collection time in a separately protected record. Store a restricted copy away from the source.
2. Calculate `Get-FileHash -LiteralPath $export -Algorithm SHA256` after setting `$export` to the full path of the analysis copy. Compare the complete value. Matching hashes show unchanged bytes since the recorded calculation. They cannot prove the source was complete.

## What you should see

An EVTX file, a hash and up to three sample records. A quiet window can contain no records. Confirm an expected event and its original computer before relying on the export.

## If it goes wrong

| Evidence | Check first |
|---|---|
| Security 1102 or System 104 from the log service | Which log was cleared, actor if available, maintenance record and earlier forwarded copy |
| Security 1101 or 1104 | Dropped audit records or a full Security log. Inspect capacity and activity at the time |
| Security 4719 | Which audit choices changed and whether the effective policy still matches the approved baseline |
| Security 4616 | Previous and new times, account, process and clock synchronization |
| Hash differs | Preserve both versions. Check exact file, transfer history and original trusted record before analysis |

Inspect historical records only. Do not clear logs or change system time to manufacture these events. A missing event by itself does not prove deliberate interference.

## Finish

Keep the original read-only for analysts. Apply the agreed access and disposal process to temporary copies. Confirm forwarding still works.

## References

[Microsoft wevtutil commands](https://learn.microsoft.com/en-us/windows-server/administration/windows-commands/wevtutil) · [Microsoft 1102](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/event-1102) · [Investigation procedure](../../forensics/docs/01-evidence.md)

---

**Next** · [4.3 · Measure volume, noise and cost](volume.md)
