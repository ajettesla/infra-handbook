# Use an analytic or debug trace briefly

**How-to** · Intermediate · Server 2022 lab  
[Course home](README.md) · [Lab status](README.md#test-status) · [Glossary](glossary.md)

A trace records detailed operations that routine channels may omit. Limit its duration and who can read it.

## Prerequisites

Use an approved test host. Choose one issue, a stop time and a private destination. Record the prior channel state.

Record the [starting settings](01-log-types.md) before any change. Use only your own isolated lab. Follow the domain policy owner for managed computers.

## Steps

### Trace one component with ETW

ETW [Event Tracing for Windows] lets a provider publish activity to an active trace session. A controller selects the provider, event level, filters and destination. A reader decodes the resulting events using the provider's definitions. An enabled trace can write a short-lived ETL file even when no related event appears in Security.

```powershell
logman.exe query -ets
logman.exe query providers | Select-String 'WMI-Activity|DNS|ADFS'
Get-WinEvent -ListProvider '*WMI-Activity*' | Select-Object Name,LogLinks
Get-WinEvent -ListLog '*WMI-Activity*' -Force | Select-Object LogName,IsEnabled,LogFilePath
```

The first command lists current trace sessions. The second lists matching installed providers. A registered provider is not evidence of a running session. For an end-to-end example use the [WMI Trace exercise](13-remote-access.md) or the [DNS analytical ETL exercise](17-dns-dhcp.md). Note the session owner and current state, agree on a time limit, reproduce once and stop only your own capture. Read a closed ETL using `Get-WinEvent -Path $trace -Oldest` with the saved path. Check the time range, any lost-event indicators and resulting size. Empty output can mean missing provider metadata, an over-selective filter or a different machine.

#### A controlled capture

1. In Event Viewer choose **View → Show Analytic and Debug Logs**. Locate the exact installed channel and inspect Properties. Stop if enabling it could discard existing evidence.
2. Follow [WMI Trace](13-remote-access.md) or [DNS Analytical](17-dns-dhcp.md) for the specific service. Record start time and reproduce one approved operation.
3. End only your own collection. Some analytic files must close before reading. Compare the event time to the original operation. Record duration and file size.

## What you should see

A time-bounded file or channel contains records from the chosen provider. A matching Security ID is not required.

## If it goes wrong

Confirm the provider ran on this machine. Check selection, disk space, lost events and whether the session was active at the time.

## Restore and verify

Restore the original channel state. Check that your trace ended and ordinary collection still works. Protect the trace like an account report.

## References

[Microsoft event channels](https://learn.microsoft.com/en-us/windows/win32/wes/defining-channels) · [Microsoft Get-WinEvent](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.diagnostics/get-winevent?view=powershell-7.5)

---

**Next** · [4.1 · Size a channel and choose how it fills](retention.md)
