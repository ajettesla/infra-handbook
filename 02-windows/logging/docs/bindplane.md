# Read events and files with Bindplane

**How-to** · Advanced · Bindplane Windows agent  
[Course home](README.md) · [Lab status](README.md#test-status) · [Glossary](glossary.md)

A Windows event source and a rotating text file need separate readers. Check both with known data before routing them further.

## Prerequisites

Use a test collector with an approved destination and permission to read the selected input. Choose a direct or a forwarded channel.

Save the current routing, filters and parser version. Work in a test destination. Keep raw samples and credentials private.

## Steps

On a Windows agent create **Windows Events** in a lab configuration. The UI can differ by agent and source version. Confirm which version was applied on the host.

1. For a first narrow test use **XML** mode and paste a [matching source QueryList](wef.md). Alternatively choose **Channels**, select only intended channels and enter exact names under **Custom Channels**. On WEC01 select `ForwardedEvents`. A source Security selector cannot be reused unchanged against ForwardedEvents.
2. Use streaming and **Start At → end** for fresh tests. Keep **Enable File Offset Storage** on. Start At controls a first read. A saved position controls a resumed read. Avoid resetting production offsets. Look for channel-open warnings when **Ignore Channel Errors** is on.
3. Set **Raw Logs** on to preserve the XML body for an XML-compatible destination. If an integration requires a rendered message, compare **Suppress Rendering Info** on and off in an isolated copy. Changing representation can change parsing. Confirm the expected log type and payload requirements at the destination before rolling out.
4. Apply to one agent. Inspect status, source warnings, dropped records, processor filters, route conditions and destination errors. Compare a fresh event before and after the processing steps. An agent heartbeat confirms connectivity only.
5. For DHCP use a **file** source pointed at the actual `DhcpSrvLog-*.log` files. Keep file path and hostname. Verify header, encoding, date, timezone and rotation before selecting a DHCP parser. Use separate sources for IIS W3C and firewall text. Never label arbitrary text as Windows event XML.

### Verify one event

Record the applied configuration version and the reader account. After activation make a fresh [test change](03-directory-objects.md) on the selected DC. Confirm its 5136 locally. Compare provider, original machine, ID, record number where preserved, object and value in the raw destination. Repeat with a permitted DHCP renewal using the file input. Record the file name and header separately.

## What you should see

The event route preserves the selected XML or rendered record as required by the destination. The DHCP route delivers the matching lease line with its source file and time.

## If it goes wrong

If a fresh record is missing, check the reader identity, start position, channel path, saved offset and processors. Compare source and exported counts. An agent heartbeat alone cannot prove delivery.

## Restore and verify

Reapply the prior lab configuration through its owner. Check the version on the agent and a new record on the normal route. Keep saved positions intact.

## References

- [Windows Events source in Bindplane](https://docs.bindplane.com/integrations/sources/windows-events)
- [Collection quality](../../collection/docs/18-collection-quality.md)

---

**Next** · [5.4 · Configure one Splunk forwarder input](splunk.md)
