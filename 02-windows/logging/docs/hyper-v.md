# Hyper-V host and guest events

**How-to** · Advanced · Server 2022 lab  
[Course home](README.md) · [Lab status](README.md#test-status) · [Glossary](glossary.md)

A virtual machine can stop because the host changed. A guest log alone cannot explain a host move.

## Prerequisites

Use an existing Hyper-V host with read access. For clustered guests also inspect [cluster membership](clustering.md).

Start with read access. Keep the service settings and any exports private. Only run optional changes in an isolated practice environment.

## Steps

On a Hyper-V host inspect VMMS [Virtual Machine Management Service], Worker and virtual switch log names with `Get-WinEvent -ListLog '*Hyper-V*' -Force`. Inspect Admin first. Enable only the relevant installed Operational log for a short investigation.

```powershell
Get-VM | Select-Object Name,Id,State,ComputerName
$channels = Get-WinEvent -ListLog '*Hyper-V*' -Force
$channels | Select-Object LogName,IsEnabled,RecordCount
foreach ($log in $channels | Where-Object { $_.IsEnabled -and $_.LogName -match 'VMMS|Worker' -and $_.RecordCount -gt 0 }) {
    Get-WinEvent -LogName $log.LogName -MaxEvents 3 |
        Select-Object TimeCreated,LogName,Id,RecordId,Message
}
```

## What you should see

Follow an already planned VM start by VM ID, host and time. Compare with the guest System log.

## If it goes wrong

Inspect the actual host at the time, including the previous host after migration. A display name is insufficient across hosts.

## Restore and verify

Restore any temporary Operational channel. Keep VM power and placement unchanged for this check.

## References

- [Hyper-V troubleshooting](https://learn.microsoft.com/en-us/troubleshoot/windows-server/virtualization/troubleshoot-hyper-v-virtual-machine-performance), [cluster event 1135](https://learn.microsoft.com/en-us/windows-server/troubleshoot/troubleshooting-cluster-event-id-1135), [Get-ClusterLog](https://learn.microsoft.com/en-us/powershell/module/failoverclusters/get-clusterlog)

---

**Next** · [6.31 · Cluster membership and health](clustering.md)
