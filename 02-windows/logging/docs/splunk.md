# Configure one Splunk forwarder input

**How-to** · Advanced · Splunk Universal Forwarder  
[Course home](README.md) · [Lab status](README.md#test-status) · [Glossary](glossary.md)

Two sample files define Security with different starting states. Assign one owner to avoid unexpected changes when Splunk combines settings.

## Prerequisites

Use a Universal Forwarder on a lab machine. Arrange index access and a working receiver. Read the merged settings before copying any example.

Save the current routing, filters and parser version. Work in a test destination. Keep raw samples and credentials private.

## Steps

| Sample | Security | Other inputs | Use |
|---|---|---|---|
| [Logging examples](https://github.com/ajettesla/infra-handbook/blob/main/02-windows/logging/config/inputs.conf) | Disabled | AD FS/Admin and DHCP file disabled | Selectively enable a role on a test computer |
| [Collection exercise](https://github.com/ajettesla/infra-handbook/blob/main/02-windows/collection/config/inputs.conf) | Enabled | Windows PowerShell enabled | Existing two-channel collection lab |

Do not install both Security definitions. Two files in this repository do not imply two active readings. Splunk combines settings according to configuration priority.

Review the [disabled input samples](https://github.com/ajettesla/infra-handbook/blob/main/02-windows/logging/config/inputs.conf). Prepare the receiving index `winlab` and approved forwarding route first. Copy only required sections into a managed lab app under `etc\apps\lab_windows\local\inputs.conf`. Set `disabled = 0` there. The existing [forwarding guide](../../collection/docs/16-sysmon-and-forwarding.md) already has a Security input. Keep one owner and check its effective settings. Restrict initial collection to a lab host. The sample Security stanza reads the full channel.

```powershell
$uf = "$env:ProgramFiles\SplunkUniversalForwarder\bin\splunk.exe"
& $uf btool inputs list --debug
& $uf list forward-server
```

Use the installed version's controlled configuration reload or restart procedure. Check `splunkd.log`, index routing and `renderXml = true`. Search across sourcetypes first. Use [a directory change](03-directory-objects.md). Replace the marker with the exact value printed in your exercise. The regular expressions below only help inspect this XML format when the expected event fields are absent.

```spl
index=winlab earliest=-30m "LAB-AUDIT-0123456789abcdef0123456789abcdef"
| rex field=_raw "<EventID[^>]*>(?<eid>\d+)</EventID>"
| rex field=_raw "<Computer>(?<source_computer>[^<]+)</Computer>"
| eval event_id=coalesce(EventCode,eid)
| where event_id=5136
| table _time _indextime host source sourcetype source_computer event_id _raw
```

Open one raw record. Compare the closing Event tag, named values and record number. A missing tail suggests checking message size limits or line breaking at the parsing component. Check indexed time and event time separately. For DHCP confirm `index=winlab sourcetype="lab:dhcp:ipv4"` shows the known lease record. The example uses a custom sourcetype and supplies no automatic field extractions.

## What you should see

The effective input identifies its origin file, the intended index and an enabled state. The search should locate the known 5136. Compare the actual raw event with the source.

## If it goes wrong

`btool` shows combined files on disk. A running service may still need an approved reload. Check read permissions, connection, time range, receiver index and how the raw message was split.

## Restore and verify

Remove the test input only through the app that owns it. Follow the approved reload procedure. Reread settings and prove an ordinary event still arrives.

## References

- [Splunk inputs.conf reference](https://help.splunk.com/en/splunk-enterprise/administer/admin-manual/10.0/configuration-file-reference/10.0.11-configuration-file-reference/inputs.conf)
- [Inspect merged settings](https://help.splunk.com/en/splunk-enterprise/administer/troubleshoot/10.4/first-steps/use-btool-to-troubleshoot-configurations)

---

**Next** · [5.5 · Check the Google SecOps parser](google-secops.md)
