# Cluster membership and health

**How-to** · Advanced · Server 2022 lab  
[Course home](README.md) · [Lab status](README.md#test-status) · [Glossary](glossary.md)

A role moving to another server and a node leaving membership require different investigations.

## Prerequisites

Use an existing Failover Clustering lab with read access and a protected `$out` folder. Use the server’s local time offset when reading the cluster log.

Use the same session as [the private output folder setup](01-log-types.md) for `$out`. Start with read access. Keep the service settings and any exports private. Only run optional changes in an isolated practice environment.

## Steps

On a cluster check System and FailoverClustering channels on each involved node.

```powershell
Get-ClusterNode | Select-Object Name,State
Get-ClusterGroup | Select-Object Name,OwnerNode,State
Get-WinEvent -FilterHashtable @{
    LogName='System'
    ProviderName='Microsoft-Windows-FailoverClustering'
    Id=1135
    StartTime=(Get-Date).AddDays(-7)
}
Get-ClusterLog -TimeSpan 15 -UseLocalTime -Destination $out
```

Follow one already scheduled VM start or move by VM ID, old and new hosts, owner node and time. Guest Security records identify guest actions separately. Event 1135 indicates a node was removed from active membership. It cannot distinguish network loss from a service or host interruption by itself. Generate the last 15 minutes of cluster logs locally with authorized cluster rights. Note local time versus UTC, compare the other node and check network and storage events. Avoid forcing failover to generate evidence.

## What you should see

A past System 1135 can indicate a membership loss. Match the event, node, cluster log and role owner at that time.

## If it goes wrong

Read the other nodes and network history. Do not disconnect a node to force a record. A healthy cluster may have no recent 1135.

## Restore and verify

The commands do not move roles. Protect the generated files and verify the current owners with Get-ClusterGroup.

## References

- [Hyper-V troubleshooting](https://learn.microsoft.com/en-us/troubleshoot/windows-server/virtualization/troubleshoot-hyper-v-virtual-machine-performance), [cluster event 1135](https://learn.microsoft.com/en-us/windows-server/troubleshoot/troubleshooting-cluster-event-id-1135), [Get-ClusterLog](https://learn.microsoft.com/en-us/powershell/module/failoverclusters/get-clusterlog)

---

**Next** · [6.32 · Entra Connect Sync operations](entra-connect.md)
