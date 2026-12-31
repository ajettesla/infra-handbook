# Windows Failover Clustering: quorum, shared storage, file-server role and failover

**Chapter 15 · Further study 15.04 — Windows Server roles**

[Main lesson](server-roles-complete.md) · [Course map](../../overview/docs/overview-complete.md#reading-order) · [← Previous further study](hyper-v.md) · [Next further study →](nps-radius.md)

**Implementation project** · two dedicated Windows Server 2022/2025 nodes, domain lab, supported storage · live test pending

Read [Hyper-V](hyper-v.md), [iSCSI](../../storage/docs/iscsi-dedup.md) and [AD DS](../../active-directory/docs/active-directory-complete.md). Failover clustering makes supported workloads restart or move between nodes. It is not load balancing for every application, backup, or a method to make any service highly available.

## 1. Architecture and terminology

**Clustered role ownership, storage and quorum.**

```mermaid
flowchart TD
    C["SMB client"] --> N["Clustered service name and IP"]
    N --> R["Cluster resource group"]
    R -->|"Current owner"| A["CLUS01"]
    R -.->|"Possible owner"| B["CLUS02"]
    A <-->|"Membership and heartbeat"| B
    A --> D["Validated shared storage"]
    B -.-> D
    A --> Q["Quorum calculation"]
    B --> Q
    W["Independent witness vote"] --> Q
    Q -->|"Membership permits role"| R
```

Node is a server participating in cluster membership. Resource is a managed unit (disk, IP, network name, supported service). Group/role is collection of resources that moves together. Dependency controls startup ordering, for example network name depends on IP. Cluster service maintains membership, resource health, cluster database and coordination. Resource monitor/health checks can restart or move roles. Multiple nodes do not make a service active on all of them unless supported role design says so.

Quorum decides which partition is allowed to operate when communication fails, preventing split-brain [two disconnected owners attempting to control shared data]. Cluster votes and dynamic quorum/witness settings matter; in a two-node cluster provide an independent supported witness. A witness is a vote, not workload data backup. Node Majority, Node and File Share Majority, Node and Disk Majority and dynamic adjustments depend on configuration. Never use force quorum as routine response; disaster recovery requires an authoritative-node decision with other partitions fenced.

Cluster Name Object (CNO) is AD computer account for cluster administrative name in AD-integrated designs; Virtual Computer Object (VCO) may represent clustered role names. AD/DNS authorization, secure dynamic DNS, SPNs and object ACLs must be planned. Cluster formation can fail if account lacks create computer rights in target OU; delegate minimal rights or prestage object per approved Microsoft procedure, not domain-wide control. A cluster IP is not an individual node address.

## 2. Lab topology and prereqs

Use CLUS01, CLUS02 (existing lab domain, dedicated member VMs, same supported version/update), static unused management IPs, e.g. 10.10.10.71/72 only if that is your lab subnet and addresses free. Cluster name HBCLUSTER with unique unused 10.10.10.73, clustered file server HBFILES at 10.10.10.74. Adapt to actual network. Independent witness server WIT01 and dedicated SMB share. Optional second isolated storage network and single test iSCSI LUN meeting clustering requirements (not the ordinary single-client lab LUN from storage chapter). Verify vendor/Microsoft support for persistent reservations, multipath, firmware, drivers and filesystem. Both cluster nodes must see same approved shared disk but do not mount/format from both as independent writers.

On each clean node:

```powershell
Get-ComputerInfo | Select WindowsProductName,OsBuildNumber
Get-NetIPConfiguration
Get-Disk | Format-Table Number,FriendlyName,UniqueId,BusType,PartitionStyle,IsOffline
Resolve-DnsName CLUS01
Resolve-DnsName CLUS02
Test-ComputerSecureChannel
Install-WindowsFeature Failover-Clustering -IncludeManagementTools
Get-WindowsFeature Failover-Clustering
```

For file-server role also install FS-FileServer on both nodes, not just active owner. Confirm needed restarts completed. Verify time, patches, networking and domain authentication. Avoid using DCs as cluster nodes in this design. Ensure authorized operator and CNO/VCO placement approved in lab OU. DNS/IP names must be free; do not reuse existing cluster computer accounts.

## 3. Validate and create cluster without storage

Validation can run disruptive storage/network tests. Run full validation only on dedicated unused test nodes and intended lab storage, not a live cluster with workloads. Use GUI Failover Cluster Manager > Validate Configuration, add CLUS01/CLUS02, run all applicable tests, save report. PowerShell from one node:

```powershell
Import-Module FailoverClusters
Test-Cluster -Node CLUS01,CLUS02
```

Review validation report (normally under Windows\Cluster\Reports); resolve failures and applicable warnings; if no shared disk yet, record missing storage tests and repeat relevant validation with intended LUN before using storage. Do not present an unvalidated lab as supported production cluster.

```powershell
New-Cluster -Name HBCLUSTER -Node CLUS01,CLUS02 -StaticAddress 10.10.10.73 -NoStorage
Get-Cluster -Name HBCLUSTER
Get-ClusterNode -Cluster HBCLUSTER
Get-ClusterGroup -Cluster HBCLUSTER
Get-ClusterResource -Cluster HBCLUSTER
Get-ClusterNetwork -Cluster HBCLUSTER
Get-ClusterQuorum -Cluster HBCLUSTER
Resolve-DnsName HBCLUSTER
```

GUI Create Cluster Wizard after validation > names and nodes > uncheck Add all eligible storage to cluster until exact disk reviewed. New-Cluster -NoStorage avoids sweeping unexpected devices into cluster. Confirm cluster administrative access and nodes Up. If CNO creation fails, review AD OU ACLs and computer account collisions; do not repeatedly create partial clusters.

## 4. Configure independent witness

On WIT01 create new dedicated folder and SMB share HBWitness$ (not replicated, not hosted by cluster, not a general file share). Grant cluster computer account LAB\HBCLUSTER$ required share and NTFS access per current guidance and admin managed access; adjust actual domain. Use File Explorer Security and SMB sharing GUI to verify computer object resolved (Object Types > Computers), not Everyone Full Control. Witness share must reside in an independent failure domain in production. No DFS namespace as witness target. From cluster node:

```powershell
Set-ClusterQuorum -Cluster HBCLUSTER -FileShareWitness '\\WIT01\HBWitness$'
Get-ClusterQuorum -Cluster HBCLUSTER
Get-ClusterNode -Cluster HBCLUSTER |
    Select Name,State,NodeWeight,DynamicWeight
Get-ClusterResource -Cluster HBCLUSTER |
    Select Name,ResourceType,State,OwnerGroup
```

Failover Cluster Manager > More Actions > Configure Cluster Quorum Settings > Select quorum witness > Configure file share witness; verify online resource. Admin being able to access share does not prove cluster identity can. For production design evaluate witness location, independent connectivity, failure domains and supported permissions. No forced node shutdown to test witness until approved design verified.

## 5. Add precisely selected shared disk

For optional file-server exercise, configure a new dedicated iSCSI LUN mapped only to two authorized node IQNs. Confirm target supports cluster persistent reservations. Present to both, inventory exact unique ID on both and validate only in unused lab. Initialize/format NTFS from one designated node only (other remains offline) via Disk Management after validating LUN; no independent dual writes. Use clustered disk workflow rather than single-client procedure. Cluster disk must be basic and supported; choose ordinary dedicated NTFS for general-purpose file server lab.

```powershell
Get-ClusterAvailableDisk -Cluster HBCLUSTER | Format-List *
Get-Disk | Format-Table Number,UniqueId,FriendlyName,Size,PartitionStyle,IsOffline
```

GUI Failover Cluster Manager > Storage > Disks > Add Disk; select only the verified lab LUN based on identity/size and cross-check both nodes; no blanket Get-ClusterAvailableDisk | Add-ClusterDisk. Verify cluster disk resource Online and ownership. Cluster Shared Volumes (CSV) allow coordinated shared access under cluster FS design for supported workloads such as Hyper-V; ordinary general-purpose file server lab uses clustered disk, not arbitrary conversion to CSV.

## 6. Deploy clustered general-purpose file server

Failover Cluster Manager > Roles > Configure Role > File Server > File Server for general use. Pick unique HBFILES name and address, select exact lab clustered storage, review and finish. From cluster node (not remote double-hop), equivalent Add-ClusterFileServerRole syntax after identifying resource name:

```powershell
Get-ClusterResource -Cluster HBCLUSTER |
    Where-Object ResourceType -eq 'Physical Disk' |
    Format-Table Name,State,OwnerGroup,OwnerNode
# Substitute actual verified cluster disk resource name.
$diskName = Read-Host 'Verified available lab Physical Disk resource name'
Add-ClusterFileServerRole -Name HBFILES -Storage $diskName -StaticAddress 10.10.10.74
Get-ClusterGroup -Name HBFILES
Get-ClusterResource | Where-Object OwnerGroup -eq 'HBFILES'
```

If the GUI created role already, do not call Add-ClusterFileServerRole again. On current owning node, create a lab SMB share using **Add File Share** in clustered role context; choose dedicated disk path and name Proof, grant specified lab user read/write with minimal share/NTFS permissions. Do not create a standalone SMB share bound to node rather than clustered name. Verify:

```powershell
Resolve-DnsName HBFILES
Test-NetConnection HBFILES -Port 445
Get-ClusterGroup -Name HBFILES | Select Name,OwnerNode,State
```

From separate domain client logged on as authorized user:

```powershell
Set-Content '\\HBFILES\Proof\marker.txt' 'clustered storage marker'
Get-FileHash '\\HBFILES\Proof\marker.txt'
```

Unauthorized user should not be able to write. A successful role Online is not proof SMB or client permissions work.

## 7. Planned failover and maintenance

**Controlled movement of one clustered file-server role.**

```mermaid
sequenceDiagram
    participant C as Test client
    participant A as Owner CLUS01
    participant M as Cluster service
    participant B as CLUS02
    C->>A: Read marker through clustered UNC
    M->>A: Take role resources offline in dependency order
    A-->>M: Ownership released
    M->>B: Bring role resources online
    B-->>M: Role online and owned
    C->>B: Reconnect through same clustered UNC
    B-->>C: Return marker
    Note over C,B: Compare hashes and observed interruption
```

Record owner, timestamp, client hash and current health. Move only named lab role to the other healthy node via Failover Cluster Manager Move > Select Node, or:

```powershell
Get-ClusterGroup -Name HBFILES | Select Name,OwnerNode,State
# Use actual opposite healthy node; example CLUS02.
Move-ClusterGroup -Name HBFILES -Node CLUS02 -Wait 120
Get-ClusterGroup -Name HBFILES | Select Name,OwnerNode,State
Get-ClusterResource | Where-Object OwnerGroup -eq 'HBFILES'
```

From client retest marker hash over same clustered UNC and create a second marker. Record recovery time and error/retry behavior; planned movement does not guarantee no interruption, and file-open behavior depends on role/SMB settings. Do not simulate simultaneous node loss or partition until independent witness and isolation verified. For maintenance, supported Pause/Drain Roles on one node only, verify all intended roles moved and quorum preserved, update and restart as approved, resume and inspect health. Never drain both nodes or set forced quorum just to bring a role online.

For clustered Hyper-V, validate compatible hosts, VM config/storage accessibility (CSV or supported SMB), network/switch configuration and migration authentication, then Add Virtual Machine Role using existing VM or wizard. Verify VM remains reachable across owner movement. Hyper-V live migration differs from unplanned role restart; failover may reboot guest. Replica differs from shared-storage clustering.

### 7.1 Dependency and maintenance inspection

```powershell
Get-ClusterGroup | Select-Object Name,OwnerNode,State
Get-ClusterResource | Select-Object Name,ResourceType,OwnerGroup,State
Get-ClusterSharedVolume
Get-ClusterNetwork | Select-Object Name,Address,Role,State
Get-ClusterOwnerNode
# Replace exact resource name with the lab resource from above.
# Get-ClusterResourceDependency -Resource 'HBFileServer'
# Get-ClusterResource -Name 'HBFileServer' | Get-ClusterParameter
```

A group moves together; individual resource dependencies determine startup order. Possible/ preferred owners and failback policy affect moves. Cluster-network roles distinguish disabled, cluster-only and cluster/client connectivity; validate heartbeat path (typically 3343 TCP/UDP), storage, DNS and workload traffic separately. CSV provides coordinated volume access, not an independent backup copy. Use only cluster-supported storage layouts.

| Situation | What to verify |
|---|---|
| Two healthy nodes plus witness | current quorum configuration; actual dynamic votes |
| One node unavailable | remaining voting members, witness availability and group ownership |
| Witness unavailable | remaining votes and resilience to next failure |
| Network partition | safe surviving side, witness decisions; do not force quorum casually |

Dynamic quorum and witness behavior depend on membership history and vote state; don't calculate a universal fixed number from node count. For planned node maintenance, verify current health and a safe destination, record client hash/time, then drain only the known lab node via Failover Cluster Manager Pause → Drain Roles (or Suspend-ClusterNode -Name CLUS01 -Drain). Confirm group moved and client retry succeeded before maintenance. Resume with Resume-ClusterNode -Name CLUS01 -Failback NoFailback where supported; check intended failback behavior. Never pause both nodes or disconnect witness as an experiment on a real cluster.

## 8. Logs and troubleshooting

```powershell
Get-ClusterGroup | Select Name,OwnerNode,State
Get-ClusterResource | Select Name,State,OwnerGroup,OwnerNode
Get-ClusterQuorum
Get-ClusterNetwork
Get-WinEvent -ListLog '*FailoverClustering*' | Select LogName,RecordCount
Get-ClusterLog -UseLocalTime -TimeSpan 15 -Destination C:\LabClusterLogs
```

Create C:\LabClusterLogs beforehand; protect logs. Cluster log uses time and node context; correlate with System, Application, FailoverClustering, SMB, iSCSI and AD DNS events. Examine resource dependencies and failed resource, not just group. System provider Microsoft-Windows-FailoverClustering commonly records 1069 resource failure, 1205 clustered role failure, 1135 node removed from active membership, 1177 quorum lost. Interpret exact provider/XML and time; not every move produces a failure event. Preserve validation reports. See [role auditing](role-audit-operations.md).

| Symptom | Evidence |
|---|---|
| Nodes can't join | DNS/time, update compatibility, cluster network and auth |
| Name resource fails | CNO/VCO, DNS conflict, IP, permissions |
| Quorum lost | Node and witness votes, link partition; stop to assess safe owner |
| Disk resource failed | Persistent reservations, mapping, storage paths, latency |
| Role online but clients fail | Cluster IP/DNS, SMB share scope/ACL, client cache |
| Failover repeats | Health thresholds, dependency failure, underlying storage/service |

## 9. Undo

Close lab clients and back up test files. Remove dedicated clustered share and role through Failover Cluster Manager; verify storage offline/removed from clustered ownership via approved GUI, then disconnect lab iSCSI sessions and remove mapping only when no owner uses it. Remove cluster through GUI only if exclusive lab and all dependencies removed; Remove-Cluster is destructive and never a troubleshooting shortcut. Cleanup witness share and lab AD objects/DNS only after cluster removed and confirming exact object ownership; preserve unrelated records/roles. Record final node state.

**Acceptance:** validation report reviewed, both nodes Up, witness configured, named lab role online, client hash unchanged after controlled move, logs saved. If shared storage not available, stop after quorum exercise. No live result claimed.

References: [create failover cluster](https://learn.microsoft.com/en-us/windows-server/failover-clustering/create-failover-cluster) · [file server role cmdlet](https://learn.microsoft.com/en-us/powershell/module/failoverclusters/add-clusterfileserverrole) · [FailoverClusters module](https://learn.microsoft.com/en-us/powershell/module/failoverclusters/).
