# Scheduling, Scaling and Availability

> **Status:** imported · **Source:** Google Docs — "K8 guide" · **Last tested:** — · **Applies to:** Kubernetes (minikube)
> **Files:** `04-kubernetes/scheduling/config/node-selector.yaml`, `node-affinity.yaml`, `node-name.yaml`, `pod-affinity.yaml`, `resources.yaml`, `qos-pods.yaml`, `namespace-demo.yaml`, `limit-range.yaml`, `resource-quota.yaml`, `hpa.yaml`, `pdb.yaml`, `topology-spread.yaml`

## Goal

Understand how the scheduler decides which node a Pod runs on, and how to influence
that decision with taints and tolerations, labels and `nodeSelector`, node affinity,
pod affinity/anti-affinity, `nodeName` and resource requests. Then move from
"placement" to "keeping the workload healthy": requests vs limits and QoS classes,
namespace quotas, Horizontal Pod Autoscaling, disruption budgets, topology spreading
and priority/preemption.

## Why this matters (problem, what breaks without it, alternatives/trade-offs)

The scheduler is the part of Kubernetes that turns "run three replicas" into actual
placement on machines. Most production incidents that look like application bugs are
scheduling or capacity problems:

- A Pod is `Pending` because its request is larger than any free node, and nothing
  tells the requester why.
- A Deployment with no resource requests packs onto one node, or gets evicted first
  under memory pressure.
- Two replicas land on the same node or zone, and a single failure takes the service
  down.
- `kubectl drain` for maintenance hangs because no Pod can be evicted without breaking
  the service — or, worse, it succeeds and takes the last healthy replica with it.
- A memory limit is set too low and the container is OOM-killed in a loop, or a CPU
  limit is set too low and the app is throttled to a crawl without ever crashing.
- An HPA shows `<unknown>` for its metric because nobody set CPU requests.

The trade-offs:

| You want | Mechanism | Cost |
|---|---|---|
| Guaranteed placement on a node type | `nodeSelector`, required node affinity | Rigid; Pod stays Pending if no node matches |
| Soft preference | preferred node affinity, `PreferNoSchedule` | Not guaranteed |
| Dedicated nodes | taints + tolerations | Needs someone to manage taints |
| Replicas apart | pod anti-affinity, topology spread | Multi-node cluster needed; strict rules can block scaling |
| Safe maintenance | PDB | Drain takes longer; a bad PDB blocks it entirely |
| Load-based scaling | HPA + metrics pipeline | Needs metrics-server and requests; reacts with delay |
| Capacity scaling | Cluster Autoscaler (cloud) | Adds/removes nodes; minutes to react; cloud-specific |
| Tenant guard rails | ResourceQuota + LimitRange | Needs every workload to fit the quota |

## Prerequisites

- A cluster with at least two nodes to make placement visible (see
  [Installation and cluster lifecycle](../../installation/docs/02-installation-and-cluster-lifecycle.md); a
  single-node cluster still works for the commands, but you will not see spreading)
- `kubectl` with permission to label and taint nodes
- Read [Architecture](../../architecture/docs/01-architecture.md) for where the scheduler sits and
  [Workloads and controllers](../../workloads/docs/03-workloads-and-controllers.md) for Deployments,
  ReplicaSets and how controllers recreate Pods
- For the autoscaling lab: the `metrics-server` add-on
  (`minikube addons enable metrics-server`) and a few minutes for it to become ready
- For the eviction lab: comfort cordoning and uncordoning your minikube node

## Core concepts (What + How it works; diagrams/tables; define jargon)

### The scheduling pipeline in detail

The **kube-scheduler** is a control-plane component that watches the API server for
Pods with an empty `spec.nodeName`. For each such Pod it runs a scheduling cycle:

```text
                  ┌──────────────────────────────────────────────┐
  new Pod  ──────►│  scheduling queue                            │
                  │  activeQ (priority order) / backoffQ /       │
                  │  unschedulableQ (retried on cluster events)  │
                  └───────────────────┬──────────────────────────┘
                                      ▼
                  ┌──────────────────────────────────────────────┐
                  │  PreFilter  →  Filter (feasible nodes only)  │
                  └───────────────────┬──────────────────────────┘
                         no feasible? │ yes
                                      ▼
                  ┌──────────────────────────────────────────────┐
                  │  PostFilter: try preemption of lower-priority │
                  │  Pods on a node to make room (best effort)   │
                  └───────────────────┬──────────────────────────┘
                                      ▼ if a feasible node exists
                  ┌──────────────────────────────────────────────┐
                  │  Score (0-100 per node) → Normalize → pick   │
                  │  Reserve → Permit → Bind (Pod.spec.nodeName) │
                  └───────────────────┬──────────────────────────┘
                                      ▼
                         kubelet on that node starts the Pod
```

**Filter** plugins eliminate nodes. The common ones:

| Filter | Rejects a node when... |
|---|---|
| `NodeUnschedulable` | The node is cordoned (`spec.unschedulable: true`) |
| `TaintToleration` | The node has a `NoSchedule`/`NoExecute` taint the Pod does not tolerate |
| `NodeAffinity` | Required node affinity or `nodeSelector` does not match |
| `NodeResourcesFit` | Free allocatable CPU/memory/… is less than the Pod's requests |
| `PodTopologySpread` | A `DoNotSchedule` spread constraint would be violated |
| `InterPodAffinity` | Required pod affinity/anti-affinity cannot be satisfied |
| `VolumeBinding` | A PVC does not exist, is bound to an incompatible node, or has no provisionable storage in that topology |
| `NodePorts`, `NodeName`, `NodeVolumeLimits` | Host port conflict, explicit `nodeName` mismatch, per-node volume limit reached |

**Score** plugins rank the feasible nodes. The defaults favour:

- **LeastAllocated** — nodes with a lower ratio of requested resources are preferred;
- **BalancedAllocation** — nodes where CPU and memory usage are balanced are preferred;
- **ImageLocality** — nodes that already have the container image score higher;
- **InterPodAffinity** — preferred affinity and anti-affinity terms;
- **PodTopologySpread** — nodes that reduce skew get higher scores.

If no node passes Filter, the Pod goes back to `unschedulableQ`. It stays `Pending`
with the condition `PodScheduled=False` and a `FailedScheduling` event. The scheduler
does **not** sit in a loop: it retries when something relevant changes (a node is
added, a Pod is deleted, a taint is removed) or after a backoff.

**Preemption and priority.** Each Pod has a priority derived from its `PriorityClass`.
When Filter fails for every node, the PostFilter plugin tries to find a node where
evicting some lower-priority Pods — respecting the victim Pods' graceful termination —
would make the high-priority Pod fit. Preemption is a last resort and is not the same
as `kubectl drain`: it only happens when a node is full and does not require anyone's
approval. Pods without a `PriorityClass` get priority 0; the built-in system classes
(`system-cluster-critical`, `system-node-critical`) are far above any user class.

**Scheduler profiles** (optional). `KubeSchedulerConfiguration` can define several
named profiles, each with its own plugin set and weights. A Pod can select a profile by
setting `spec.schedulerName`; exactly one profile is the default. Most clusters never
touch this, but it exists so the scheduler can be tuned without forking it.

**Once bound, always bound.** The scheduler decides once. The kubelet on the chosen
node runs the Pod; the scheduler does not move running Pods when the cluster changes.
Moving a Pod means deleting it and letting its controller (Deployment, StatefulSet)
create a replacement that is scheduled again. This is why "the scheduler should have
rebalanced my Pods" is a misconception.

**What unschedulable looks like.** A Pod that cannot be placed stays `Pending` with
`NODE` `<none>`:

```bash
kubectl describe pod <pending-pod> | sed -n '/Node:/p;/Events:/,$p'
# Events:
#   Warning  FailedScheduling  ... 0/3 nodes are available: 1 node(s) had untolerated taint
#   {dedicated: lab}, 2 Insufficient cpu. preemption: 0/3 nodes are available: ...
kubectl get events --field-selector reason=FailedScheduling
```

The event message lists every filter that rejected every node, with counts. Read it
literally: it names the constraint (taint, affinity, resources, volume, spread).

### Taints and tolerations

A **taint** is applied to a node and repels Pods. A **toleration** is applied to a Pod
and lets it ignore a matching taint. Taints keep unwanted Pods off a node; tolerations
are the Pod's permission slip.

Taints answer "this node is for X only"; node affinity answers "I want to run on
nodes labelled X". They are complementary: a taint alone does not attract Pods, and a
selector alone does not stop other Pods from landing on a dedicated node.

Example: four nodes, each with a colour. Nodes 1, 2 and 3 (red, green, orange) are
tainted with their colour. Because of those taints, a Pod that does *not* tolerate
them can only be scheduled on node 4 ("other").

```bash
# Add a taint
kubectl taint nodes node1 key1=value1:NoSchedule

# Remove it — note the trailing dash
kubectl taint nodes node1 key1=value1:NoSchedule-

# Show the taints on every node
kubectl describe nodes | grep -i taints
```

Give a Pod the matching toleration in its spec:

```yaml
# Matches key and value exactly
tolerations:
- key: "key1"
  operator: "Equal"
  value: "value1"
  effect: "NoSchedule"
```

```yaml
# Matches any taint with this key, whatever the value
tolerations:
- key: "key1"
  operator: "Exists"
  effect: "NoSchedule"
```

#### Taint operators

- **`Exists`** — matches any taint with the same key, regardless of value. It checks
  that a taint with the specified key exists on the node; the value does not matter.
  - Taint: `key1:NoSchedule`
  - Toleration: `key: key1`, `operator: Exists`, `effect: NoSchedule`
  - The Pod may be scheduled on any node carrying a taint with that key, whatever its
    value.
- **`Equal`** — matches only when both the key *and* the value match.
  - Taint: `key1=value1:NoSchedule`
  - Toleration: `key: key1`, `operator: Equal`, `value: value1`, `effect: NoSchedule`
  - The Pod is only allowed on a node whose taint matches both key and value.

#### Taint effects

**`NoExecute`** affects Pods that are *already running* on the node:

- Pods that do not tolerate the taint are evicted immediately.
- Pods that tolerate it without `tolerationSeconds` remain bound forever.
- Pods that tolerate it with `tolerationSeconds` remain bound for that long; after
  that, the node lifecycle controller evicts them.

**`NoSchedule`** affects new Pods only:

- No new Pods are scheduled on the tainted node unless they have a matching
  toleration. Pods already running there are not evicted.

**`PreferNoSchedule`** is the soft version:

- The control plane tries to avoid placing a non-tolerating Pod on the node, but it is
  not guaranteed.

### Labels and nodeSelector

Node affinity works on **labels**, so start with labels. A **label** is a key-value
pair used for selection; it is indexed and queried by selectors.

```bash
# See every node's labels
kubectl get nodes --show-labels

# Attach a label to a node
kubectl label nodes <your-node-name> disktype=ssd
```

`nodeSelector` is the basic, rigid mechanism: it schedules a Pod only onto nodes
matching specific key-value labels.

- It allows only exact matches (`key=value`).
- If no node matches, the Pod stays unscheduled until the situation is fixed — there
  is no fallback or conditional behaviour.

```yaml
apiVersion: v1
kind: Pod
metadata:
  name: nginx
  labels:
    env: test
spec:
  containers:
  - name: nginx
    image: nginx
    imagePullPolicy: IfNotPresent
  nodeSelector:
    disktype: ssd
```

### Node affinity

Node affinity is conceptually similar to `nodeSelector` — it constrains which nodes a
Pod can run on, based on node labels — but the syntax is far more expressive.

Why it is needed: `matchExpressions` supports logical operators.

- **`In`** — match specific values
- **`NotIn`** — exclude specific values
- **`Exists`** — match nodes that have the key, regardless of value
- **`DoesNotExist`** — exclude nodes that have the key
- **`Gt` / `Lt`** — match numerical ranges

There are two kinds of affinity:

1. **affinity** — attract Pods towards nodes/Pods
2. **anti-affinity** — push Pods away from nodes/Pods

And two rule strengths for node affinity:

- **`requiredDuringSchedulingIgnoredDuringExecution`** — the scheduler cannot schedule
  the Pod unless the rule is met. Like `nodeSelector`, but with the richer syntax.
- **`preferredDuringSchedulingIgnoredDuringExecution`** — the scheduler tries to find
  a matching node; if none is available it still schedules the Pod.

Example combining both:

```yaml
apiVersion: v1
kind: Pod
metadata:
  name: with-node-affinity
spec:
  affinity:
    nodeAffinity:
      requiredDuringSchedulingIgnoredDuringExecution:
        nodeSelectorTerms:
        - matchExpressions:
          - key: topology.kubernetes.io/zone
            operator: In
            values:
            - antarctica-east1
            - antarctica-west1
      preferredDuringSchedulingIgnoredDuringExecution:
      - weight: 1
        preference:
          matchExpressions:
          - key: another-node-label-key
            operator: In
            values:
            - another-node-label-value
```

#### Why weight matters

`weight` is what makes `preferred` rules useful when several nodes satisfy the
conditions. Each preferred term carries a weight from 1 to 100; the scheduler adds up
the weights of the terms each node satisfies and prefers the node with the highest
total. It is how you express "this node is a better fit, but not a requirement".

### Assigning a node directly

You can bypass the scheduler entirely with `nodeName`:

```yaml
apiVersion: v1
kind: Pod
metadata:
  name: nginx
spec:
  nodeName: foo-node   # schedule pod to a specific node
  containers:
  - name: nginx
    image: nginx
    imagePullPolicy: IfNotPresent
```

This skips filtering and scoring, so it also ignores taints and resource checks. Use
it for debugging, not for normal workloads.

### Pod affinity and anti-affinity

Node affinity places Pods relative to *nodes*. Pod affinity places Pods relative to
*other Pods*.

| Feature | Pod Affinity | Pod Anti-Affinity |
|---|---|---|
| Purpose | Schedules Pods closer together (same node or zone) | Schedules Pods apart (different nodes or zones) |
| Use case | Locality and lower latency for apps that work closely together | Fault tolerance by avoiding single points of failure |
| Resource proximity | Ensures Pods are near certain other Pods | Ensures Pods are away from certain other Pods |
| Examples | Place a Pod near a specific database or cache | Spread a Service's replicas across zones or nodes |
| Topology key | Defines proximity (e.g. same node, same zone) | Defines separation (e.g. different node, different zone) |
| Type of constraint | Encourages co-location based on rules | Prevents co-location based on rules |
| Failure domain | Reduces communication overhead within a failure domain | Reduces the risk of total downtime by spreading across failure domains |

Using both at once — replicas spread across nodes (anti-affinity) while trying to sit
near the database (affinity):

```yaml
apiVersion: apps/v1
kind: Deployment
metadata:
  name: app-combined-affinity
spec:
  replicas: 3
  selector:
    matchLabels:
      app: my-app
  template:
    metadata:
      labels:
        app: my-app
    spec:
      containers:
      - name: app-container
        image: my-application:2.0   # custom application container
      - name: redis
        image: redis
      affinity:
        # Prefer nodes that already run a Pod labelled app=database
        podAffinity:
          preferredDuringSchedulingIgnoredDuringExecution:
          - weight: 1
            podAffinityTerm:
              labelSelector:
                matchExpressions:
                - key: app
                  operator: In
                  values:
                  - database
              topologyKey: kubernetes.io/hostname
        # Never place two replicas of this app on the same node
        podAntiAffinity:
          requiredDuringSchedulingIgnoredDuringExecution:
          - labelSelector:
              matchExpressions:
              - key: app
                operator: In
                values:
                - my-app
            topologyKey: kubernetes.io/hostname
```

In this example the replicas are spread across nodes by the pod anti-affinity, while
the pod affinity tries to launch them as a group near the `database` Pods.

A caution about `required` anti-affinity on `kubernetes.io/hostname`: it allows at
most one replica per node. With three nodes, scaling to four replicas leaves one Pod
`Pending` forever. It is also evaluated pairwise, which gets expensive at large scale.
For "spread reasonably evenly, not strictly one per node", prefer
`topologySpreadConstraints` (covered below).

### Resource requests and limits

Requests and limits are the other half of scheduling: requests decide whether a node
has room, limits decide what the container may consume once it runs.

```yaml
---
apiVersion: v1
kind: Pod
metadata:
  name: frontend
spec:
  containers:
  - name: app
    image: images.my-company.example/app:v4
    resources:
      requests:
        memory: "64Mi"
        cpu: "250m"
      limits:
        memory: "128Mi"
        cpu: "500m"
  - name: log-aggregator
    image: images.my-company.example/log-aggregator:v6
    resources:
      requests:
        memory: "64Mi"
        cpu: "250m"
      limits:
        memory: "128Mi"
        cpu: "500m"
```

Resources are allocated in two ways:

- **Limit** — the maximum amount of resource the container may use. No more than this.
- **Request** — the minimum amount guaranteed to the container, and the amount the
  scheduler reserves on a node when placing the Pod.

Think of limits as the upper boundary and requests as the lower boundary.

What those boundaries actually do at runtime:

| Resource | Request means | Limit means | When exceeded |
|---|---|---|---|
| CPU | Scheduler reserves it; kernel gives the container proportional CPU weight | CFS quota; the container is **throttled** | Slower execution; no crash. Latency spikes |
| Memory | Scheduler reserves it; influences OOM score | Cgroup memory ceiling | Kernel **OOM-kills** the container (`OOMKilled`, exit 137) |

CPU is *compressible* — you can always take cycles away. Memory is *incompressible* —
you cannot take pages back without killing something. That asymmetry explains why a
too-low CPU limit is a performance bug and a too-low memory limit is an availability
bug. If a limit is set without a request, Kubernetes copies the limit into the request,
so the Pod reserves the full limit on the node.

The scheduler only looks at **requests**. A node can run Pods whose limits sum far
above its capacity; when they all peak at once, CPU is throttled and memory gets
OOM-killed or the node is evicted under pressure. Overcommitting CPU is normal;
overcommitting memory is a decision about what happens under pressure.

### QoS classes

Kubernetes derives a **Quality of Service** class for each Pod from its containers'
requests and limits. You do not set it directly.

| Class | Rule | Eviction order under node pressure | OOM score |
|---|---|---|---|
| `Guaranteed` | Every container sets CPU and memory requests **equal to** limits | Last | Lowest (most protected) |
| `Burstable` | At least one request/limit set, but not Guaranteed | Middle — those exceeding requests go first | Scaled by request |
| `BestEffort` | No requests or limits anywhere | First | Highest |

QoS decides who dies first when the node runs out of memory or disk. It does not make
the Pod faster; it makes it a better-behaved neighbour. A namespace `LimitRange`
injects defaults into Pods, which silently converts a `BestEffort` Pod into `Burstable`
— watch for that when reasoning about eviction.

### LimitRange, ResourceQuota and eviction

**LimitRange** is a namespace-scoped admission policy for individual objects:
defaults for containers that omit resources (`default`, `defaultRequest`) and hard
bounds (`min`, `max`, `maxLimitRequestRatio`). It exists so a namespace is not filled
with unbounded Pods.

**ResourceQuota** is a namespace-scoped admission policy for the *sum* of objects and
resources in the namespace: `requests.cpu`, `limits.memory`, `pods`, `services`,
`persistentvolumeclaims`, `count/deployments.apps`, and more. Once a quota constrains
CPU or memory, every Pod in the namespace **must** declare requests and limits, or it
is rejected. Quotas are enforced at admission; later usage shows in `status.used`.

The two are usually deployed together:

```text
Namespace demo-quota
  LimitRange   → per-container defaults (100m/128Mi request, 500m/256Mi limit, max 1 CPU)
  ResourceQuota→ namespace totals (requests.cpu 1, limits.cpu 2, pods 10, ...)
```

**Eviction and node pressure.** When a node runs low on memory, disk or PIDs, the
kubelet evicts Pods to protect itself, preferring Pods that exceed their requests and
then BestEffort/Burstable before Guaranteed. It also reports conditions
(`MemoryPressure`, `DiskPressure`, `PIDPressure`, `Ready`) and the node controller adds
taints such as `node.kubernetes.io/memory-pressure:NoSchedule`,
`node.kubernetes.io/disk-pressure:NoSchedule` and
`node.kubernetes.io/not-ready:NoExecute`. Pods are not scheduled onto pressured nodes,
and default tolerations give Pods a 300-second grace period on `not-ready` and
`unreachable` before they are evicted and rescheduled.

### Horizontal Pod Autoscaling

The **HorizontalPodAutoscaler** changes `replicas` of a Deployment/ReplicaSet/
StatefulSet based on observed metrics. It is a control loop, not a traffic router.

```text
 Pod metrics                                 HPA controller
┌──────────────┐   /metrics/resource   ┌────────────────┐   reads requests   ┌─────────────┐
│ kubelet      │◄─────────────────────►│ metrics-server │◄──────────────────►│  HPA        │
│ (cAdvisor)   │   Summary API         │ (aggregator)   │   metrics.k8s.io   │ (in kube-   │
└──────────────┘                       └────────────────┘                    │  controller-│
                                                                             │  manager)   │
   HPA writes spec.replicas on the scale target ◄───────────────────────────└─────────────┘
```

1. cAdvisor inside each kubelet collects container CPU/memory usage.
2. **metrics-server** scrapes the kubelets (Summary API) and registers as an API
   aggregation layer serving `metrics.k8s.io`. It is not installed by default in most
   clusters; on minikube it is an add-on.
3. The HPA controller in `kube-controller-manager` polls the metrics API every sync
   period (15 seconds by default) and computes:

   `desiredReplicas = ceil(currentReplicas × currentMetricValue / targetMetricValue)`

   CPU utilisation is a percentage of the container's **request**, so a target of 50%
   with a 100m request means "keep average CPU around 50m". If the ratio is within a
   tolerance band (10% by default) the HPA does nothing, to avoid flapping.
4. The HPA scales up immediately-ish, and scales down with a stabilization window
   (5 minutes by default) so transient dips do not shrink the fleet. The `behavior`
   block in the `autoscaling/v2` API tunes windows and policies.

Failure modes to expect:

- `TARGETS <unknown>/50%` — no metrics available (metrics-server missing/not ready) or
  a container has no CPU request (`missing request for cpu`).
- The HPA does not scale when the app is busy but its CPU use stays below the target
  (I/O-bound or memory-bound apps need custom metrics via an adapter, not built-in CPU).
- Scaling up does not help if Pods are `Pending`: the bottleneck is cluster capacity,
  which is the Cluster Autoscaler's job, not the HPA's.

### VPA, Cluster Autoscaler, and what each one scales

| Mechanism | What changes | Needs | Use when |
|---|---|---|---|
| HPA | Number of Pod replicas | metrics-server (+ requests), or a custom-metrics adapter | Load varies and replicas can be added horizontally |
| VPA | CPU/memory requests of a workload (recommendation or in-place/restart update) | VPA CRDs + a metrics source; not built into Kubernetes | You do not know the right requests, or a workload is too vertical to scale out |
| Cluster Autoscaler | Number of nodes in the cluster | A cloud/node group that supports it (or Karpenter on AWS) | Pods are Pending because no node has capacity |
| Manual `kubectl scale` | Replicas | Nothing | Labs, predictable bursts |

- **VPA** (Vertical Pod Autoscaler) has a recommender that watches usage and suggests
  or applies better requests. In `Auto` mode it updates Pods by evicting and recreating
  them (or in-place in newer versions). Do not point VPA and HPA at the same CPU/memory
  metric at the same time — they will fight. VPA is an add-on with CRDs, not part of
  core Kubernetes, so expect to install it.
- **Cluster Autoscaler** watches for Pods that cannot be scheduled due to insufficient
  resources and asks the cloud provider to add a node, and removes underutilised nodes
  whose Pods can be rescheduled elsewhere. It is cloud-specific and does nothing in
  minikube. Karpenter is an alternative that provisions nodes directly.
- Node-level automatic scaling on a single machine is not a thing: minikube is one
  node, so the capacity lab ends at "Pending due to Insufficient cpu".

### Disruption budgets and draining

A **PodDisruptionBudget (PDB)** limits how many Pods matched by a selector may be
unavailable *simultaneously* during **voluntary disruptions** — operations initiated
by people or controllers: `kubectl drain`, node upgrades, cluster autoscaler removing
a node, eviction API calls.

```yaml
apiVersion: policy/v1
kind: PodDisruptionBudget
metadata:
  name: pdb-demo
spec:
  minAvailable: 2            # or maxUnavailable: 1, or a percentage like "50%"
  selector:
    matchLabels:
      app: pdb-demo
```

How it works:

- The disruption controller computes `status.currentHealthy`,
  `desiredHealthy` and `disruptionsAllowed` (`currentHealthy - desiredHealthy`).
- `kubectl drain` does not delete Pods directly; it calls the Eviction API for each
  Pod. The API server checks the PDB: if `disruptionsAllowed` is 0, it returns 429 and
  the drain stops with "Cannot evict pod as it would violate the pod's disruption
  budget".
- PDBs do **not** apply to involuntary disruptions (node crash, OOM kill), to direct
  `kubectl delete pod`, or to scheduler preemption. They only guard the drain/eviction
  path.
- A PDB over a Deployment that has never been Ready, or `minAvailable` equal to
  `replicas`, leaves `disruptionsAllowed: 0` and blocks every drain. That is a common
  way to wedge a maintenance window.

The practical rule: a PDB is only useful for multi-replica workloads; with one replica
a `minAvailable: 1` PDB blocks all drains, and with `minAvailable: 0` it does nothing.

### Topology spread constraints

**topologySpreadConstraints** make a workload's Pods evenly distributed across a
topology domain — nodes, zones, racks — without the pairwise rigidity of pod
anti-affinity.

```yaml
topologySpreadConstraints:
- maxSkew: 1
  topologyKey: kubernetes.io/hostname   # or topology.kubernetes.io/zone
  whenUnsatisfiable: DoNotSchedule      # or ScheduleAnyway
  labelSelector:
    matchLabels:
      app: spread-demo
```

- `maxSkew` — the maximum allowed difference in Pod count between any two domains.
- `topologyKey` — the node label that defines a domain. `kubernetes.io/hostname` is
  per node; `topology.kubernetes.io/zone` exists on cloud nodes and some on-prem
  clusters, not on a default minikube.
- `whenUnsatisfiable` — `DoNotSchedule` makes the constraint hard (the Pod stays
  `Pending` if it cannot be satisfied); `ScheduleAnyway` biases scoring and always
  schedules.
- `labelSelector` — which Pods count toward the skew. Usually the workload's own Pods.

Why not just pod anti-affinity? Anti-affinity is "never on the same node/zone" and is
evaluated between pairs of Pods; it says nothing about *balance* across five zones, it
gets expensive with large replica counts, and required anti-affinity across zones caps
the number of replicas at the number of zones. Topology spread says "keep counts
within the same ballpark", handles scale-up and scale-down, and is the recommended way
to spread across zones. Several constraints can be combined: the scheduler requires
all `DoNotSchedule` constraints to be satisfied simultaneously, and only counts nodes
whose labels and taints match the Pod (controlled by `nodeAffinityPolicy` and
`nodeTaintsPolicy`).

### Priority and preemption

A **PriorityClass** is a cluster-scoped object with an integer `value` (higher = more
important, user classes up to 1,000,000,000), an optional `globalDefault: true` for
Pods that name none, and an optional `preemptionPolicy: Never` to get queue priority
without evicting others. Pods reference it with `spec.priorityClassName`; the admission
plugin writes `spec.priority`. Two system classes exist:
`system-cluster-critical` (2,000,000,000) and `system-node-critical` (2,000,000,100).

Preemption matters when a high-priority Pod cannot fit. The scheduler tries to evict
lower-priority Pods on a node so the new Pod fits, picks the victim set with the least
disruption (preferring victims with the lowest priority and honouring termination
grace periods and, where possible, PDBs), and puts the evicted Pods back in the queue
for their controllers to recreate. Because most user Pods have priority 0, adding a
priority class to an important workload is a simple way to protect it from being
starved, and adding one to a batch job keeps it from displacing services.

### Namespaces, labels and annotations

A **Namespace** is a cluster-scoped partitioning boundary: names are unique within a
namespace, and RBAC roles, ResourceQuotas, LimitRanges and NetworkPolicies are scoped
to one. `default` holds lab objects; `kube-system` holds cluster add-ons. Namespaces
cannot be nested, and deleting a namespace deletes every namespaced object in it.

```bash
kubectl get namespaces
kubectl create namespace demo
kubectl config set-context --current --namespace=demo   # make kubectl default there
```

**Labels** are key-value pairs for selection: `kubectl get pods -l app=web`,
Service selectors, Deployment selectors, node affinity, PDBs and topology rules all
rely on them. Keys and values have syntax limits, and selectors cannot match on
annotations. **Annotations** are arbitrary metadata for humans and tools (owner,
cost centre, change ticket, last-applied configuration): not selectable, not indexed,
larger limit. Put anything you need to query in a label, and anything you need to
record in an annotation.

Governance in practice: give each team a namespace, attach a ResourceQuota and
LimitRange, expose it through RBAC, and use labels for cost allocation
(`team=...`, `env=...`, `cost-center=...`). `04-kubernetes/scheduling/config/namespace-demo.yaml`
creates the lab namespace with both a label and annotations to show the difference.

## Steps

Each step states what you do, why it matters, and how to tell it worked. Commands
assume you are in the repository root; adjust the `-f` paths if you are elsewhere.

### 1. What the scheduler does

**What:** understand the scheduler's job before poking at it.
**Why:** every placement rule below is implemented as a scheduler filter, score or
bind step, so the vocabulary matters.

The Kubernetes Scheduler assigns Pods to nodes, aiming for good resource utilisation
and workload distribution.

Key responsibilities:

- **Identify unschedulable Pods** — it continuously watches for new Pods that have no
  `nodeName` assigned.
- **Determine node suitability** — it evaluates available nodes against the Pod's
  requirements: resource needs, affinities, tolerations.
- **Assign Pods to nodes** — it picks the most suitable node and writes it into the
  Pod's `nodeName` field.
- **Optimise resource usage** — it balances workloads so no node becomes a bottleneck.

### 2. Core scheduling steps

**What:** the four-stage loop you will see named in events and logs.
**Why:** it tells you where to look when a Pod does not land: Filter is "cannot go
anywhere", Score is "could go everywhere, chose this one".

1. **Node filtering** — eliminate nodes that cannot meet the Pod's requirements
   (insufficient resources, taints the Pod does not tolerate).
2. **Node scoring** — score each remaining node on criteria such as resource usage
   and affinity rules.
3. **Node selection** — pick the highest score. If scores tie, a random eligible node
   is chosen.
4. **Pod binding** — update the Pod spec with the chosen node, so the kubelet on that
   node can start the Pod.

### 3. Scheduling factors

**What:** the inputs the scheduler reads.
**Why:** it maps directly onto the labs: everything here is something you can set on a
node or a Pod.

- **Pod requirements**
  - CPU/memory requests and limits
  - Node affinity / anti-affinity rules
  - Taints and tolerations
- **Node conditions**
  - Resource availability
  - Readiness and health status
  - Labels and annotations
- **Cluster-level constraints**
  - Spreading Pods across zones/nodes
  - Balancing workloads evenly

### 4. Taints and tolerations

**What:** mark a node as reserved and give selected Pods permission to use it.
**Why:** it is how dedicated nodes (GPU, control plane, special hardware) are kept
free of random workloads.

Start by looking at what is tainted already — control-plane nodes carry a taint so
user Pods do not land there:

```bash
kubectl describe nodes | grep -i taints
```

Expected result: the output lists taints per node; a control-plane node on a
multi-node cluster usually has
`node-role.kubernetes.io/control-plane:NoSchedule`.

Create the taint, watch a Pod without a toleration fail to schedule, then remove it —
use one terminal for the taint and another for the Pod, or do it in this order:

```bash
kubectl taint nodes <your-node-name> dedicated=lab:NoSchedule

kubectl apply -f - <<'EOF'
apiVersion: v1
kind: Pod
metadata:
  name: no-toleration
spec:
  containers:
  - name: app
    image: nginx:1.27
EOF

kubectl get pod no-toleration
kubectl describe pod no-toleration | sed -n '/Events:/,$p'
```

Expected result: on a single-node minikube the Pod stays `Pending` and the event
mentions `untolerated taint {dedicated: lab}`. Delete the Pod and the taint:

```bash
kubectl delete pod no-toleration
kubectl taint nodes <your-node-name> dedicated=lab:NoSchedule-
```

To make a Pod tolerate it, add the `tolerations:` block from the concept section to
its spec. The toleration lets the Pod *schedule* there; it does not force it onto
that node — combine it with a label and `nodeSelector` if the node should be used
exclusively.

### 5. Labels and nodeSelector

**What:** label a node and pin a Pod to it with the simplest selector.
**Why:** `nodeSelector` is the baseline every other placement rule extends.

```bash
kubectl get nodes
kubectl label nodes <your-node-name> disktype=ssd
kubectl apply -f 04-kubernetes/scheduling/config/node-selector.yaml
kubectl get pod nginx -o wide
```

Expected result: the Pod is `Running` on the labelled node. Now remove the label to
see what happens when nothing matches:

```bash
kubectl label nodes <your-node-name> disktype-
kubectl delete pod nginx
kubectl apply -f 04-kubernetes/scheduling/config/node-selector.yaml
kubectl get pod nginx
kubectl describe pod nginx | sed -n '/Events:/,$p'
```

Expected result: the Pod stays `Pending` with an event like `node(s) didn't match Pod's
node affinity/selector`. Restore the label and delete the Pod:

```bash
kubectl label nodes <your-node-name> disktype=ssd
kubectl delete pod nginx
```

### 6. Node affinity

**What:** use `matchExpressions` for richer node selection than `key=value`.
**Why:** it supports `In`/`NotIn`/`Exists`/`DoesNotExist`/`Gt`/`Lt` and two rule
strengths, which real clusters need for zones and instance types.

```bash
kubectl apply -f 04-kubernetes/scheduling/config/node-affinity.yaml
kubectl get pod with-node-affinity
kubectl describe pod with-node-affinity | sed -n '/Events:/,$p'
```

Expected result on a stock minikube: `Pending`, because no node carries the
`topology.kubernetes.io/zone` label the required rule asks for. Make the lab succeed
by labelling the node:

```bash
kubectl label nodes <your-node-name> topology.kubernetes.io/zone=antarctica-east1
kubectl delete pod with-node-affinity
kubectl apply -f 04-kubernetes/scheduling/config/node-affinity.yaml
kubectl get pod with-node-affinity -o wide
```

Expected result: `Running`. Remove the label afterwards with
`kubectl label nodes <your-node-name> topology.kubernetes.io/zone-`.

### 7. Assigning a node directly

**What:** skip the scheduler with `spec.nodeName`.
**Why:** useful for debugging and for understanding that the scheduler is a control
loop, not a mandatory gate — the kubelet will try to run any Pod that names its node.

```bash
kubectl get nodes
kubectl apply -f 04-kubernetes/scheduling/config/node-name.yaml
kubectl get pod nginx
```

Expected result: `Pending`, because the manifest hardcodes `nodeName: foo-node` and
no such node exists. Edit the manifest's `nodeName` to your real node name and apply
it again: the Pod runs even if the node is cordoned or tainted, because none of the
scheduler's checks run. Delete it and never use `nodeName` for real workloads.

### 8. Pod affinity and anti-affinity

**What:** place replicas relative to other Pods.
**Why:** co-location for latency, separation for availability.

```bash
kubectl apply -f 04-kubernetes/scheduling/config/pod-affinity.yaml
kubectl get pods -l app=my-app -o wide
```

Expected result: the three Pods are scheduled (on a multi-node cluster, each on a
different node because of the required anti-affinity on
`kubernetes.io/hostname`). The manifest references a custom image
`my-application:2.0`, so the containers may later show `ImagePullBackOff` — that is
an image problem, not a scheduling one; placement already happened. Delete the
Deployment when done:

```bash
kubectl delete deployment app-combined-affinity
```

### 9. Resource requests and limits, and QoS classes

**What:** give containers requests and limits, then read back the QoS class
Kubernetes assigned.
**Why:** requests drive scheduling and QoS; limits drive throttling and OOM kills.
Seeing the three classes side by side makes the rules concrete.

```bash
kubectl apply -f 04-kubernetes/scheduling/config/qos-pods.yaml
kubectl get pods -l demo=qos \
  -o custom-columns=NAME:.metadata.name,QOS:.status.qosClass
```

Expected result:

| Pod | QOS |
|---|---|
| `qos-guaranteed` | `Guaranteed` |
| `qos-burstable` | `Burstable` |
| `qos-besteffort` | `BestEffort` |

Look at what the scheduler reserved and what the kubelet allows:

```bash
kubectl describe node <your-node-name> | sed -n '/Non-terminating pods/,/Events:/p'
```

Expected result: the listed Pods show `Requests` equal to their requests, not their
limits. Clean up:

```bash
kubectl delete pod -l demo=qos
```

### 10. LimitRange and ResourceQuota

**What:** create a governed namespace, then watch defaults apply and a quota reject a
Pod.
**Why:** this is the practical side of multi-tenant clusters: per-container defaults
plus a namespace-wide budget.

```bash
kubectl apply -f 04-kubernetes/scheduling/config/namespace-demo.yaml
kubectl apply -f 04-kubernetes/scheduling/config/limit-range.yaml
kubectl apply -f 04-kubernetes/scheduling/config/resource-quota.yaml
kubectl get limitrange,resourcequota -n demo-quota
```

Expected result: one LimitRange and one ResourceQuota in `demo-quota`. The quota
starts at zero usage.

A Pod with no resources declared gets the LimitRange defaults:

```bash
kubectl run quota-default --image=nginx:1.27 -n demo-quota
kubectl get pod quota-default -n demo-quota \
  -o jsonpath='{.spec.containers[0].resources}{"\n"}'
```

Expected result: the Pod is admitted and its resources show requests
`cpu 100m, memory 128Mi` and limits `cpu 500m, memory 256Mi` — injected, not written
by you.

Now exceed the quota. Each Pod below requests 900m CPU, and the quota allows 1 CPU of
requests in total, so the second one is rejected:

```bash
kubectl run quota-big --image=nginx:1.27 -n demo-quota \
  --overrides='{"spec":{"containers":[{"name":"quota-big","image":"nginx:1.27","resources":{"requests":{"cpu":"900m","memory":"400Mi"},"limits":{"cpu":"1","memory":"512Mi"}}}]}}'

kubectl run quota-big-2 --image=nginx:1.27 -n demo-quota \
  --overrides='{"spec":{"containers":[{"name":"quota-big-2","image":"nginx:1.27","resources":{"requests":{"cpu":"900m","memory":"400Mi"},"limits":{"cpu":"1","memory":"512Mi"}}}]}}'
```

Expected result: the first command creates the Pod; the second fails with
`Error from server (Forbidden): error when creating ... exceeded quota: demo-quota,
requested: requests.cpu=900m, used: requests.cpu=900m, limited: requests.cpu=1`.
Inspect the accounting and events:

```bash
kubectl describe resourcequota demo-quota -n demo-quota
kubectl get events -n demo-quota --sort-by=.lastTimestamp | tail -n 10
```

A container above the LimitRange `max` is rejected even within quota — try
`--overrides` with `limits.cpu: "2"` and expect an error naming the maximum CPU per
Container. Clean up the namespace contents when you are done:

```bash
kubectl delete namespace demo-quota
```

### 11. Horizontal Pod Autoscaling

**What:** scale a Deployment on CPU utilisation and watch the HPA react to load.
**Why:** it is the standard autoscaler, and most first attempts fail on the metrics
pipeline or a missing CPU request.

First make sure metrics exist:

```bash
minikube addons enable metrics-server
kubectl get pods -n kube-system -l k8s-app=metrics-server
kubectl top nodes
```

Expected result: the metrics-server Pod is `Running` and `kubectl top nodes` prints
CPU/memory numbers. If `kubectl top` errors with "Metrics API not available", wait a
minute and retry — the add-on needs time to scrape the kubelet.

If you deleted the `demo-quota` namespace in the previous step, the default namespace
still has no quota or LimitRange (they are namespace-scoped to `demo-quota`), so the
HPA objects can be created normally.

```bash
kubectl apply -f 04-kubernetes/scheduling/config/hpa.yaml
kubectl get pods -l app=hpa-demo
kubectl get hpa hpa-demo
```

Expected result: one `hpa-demo` Pod is `Running`; the HPA shows `MINPODS 1`,
`MAXPODS 5`, and `TARGETS` either `<unknown>/50%` for the first few seconds or a
percentage like `0%/50%` once metrics arrive.

Generate CPU load against the Service:

```bash
kubectl run load --image=busybox:1.36 --restart=Never -- \
  sh -c 'while true; do wget -q -O- http://hpa-demo > /dev/null; done'

kubectl get hpa hpa-demo -w
```

Expected result: after a minute or two, `TARGETS` climbs above `50%` and `REPLICAS`
increases from 1 toward 5; `kubectl get pods -l app=hpa-demo -w` shows new Pods being
created. `kubectl describe hpa hpa-demo` lists `SuccessfulRescale` events with the
old and new replica counts.

Stop the load and watch scale-down:

```bash
kubectl delete pod load
kubectl delete hpa hpa-demo
kubectl get pods -l app=hpa-demo
```

Expected result: after deleting the HPA, the Deployment keeps its current replica
count (the HPA is gone, the Deployment is not). Scale it back to zero and clean up:

```bash
kubectl delete deployment hpa-demo
kubectl delete service hpa-demo
```

### 12. PodDisruptionBudget and drain

**What:** protect a three-replica Deployment with a PDB and then try to drain its
node.
**Why:** it shows exactly how `kubectl drain` and PDBs interact, including the failure
everyone hits during maintenance.

```bash
kubectl apply -f 04-kubernetes/scheduling/config/pdb.yaml
kubectl wait --for=condition=Ready pod -l app=pdb-demo --timeout=120s
kubectl get pods -l app=pdb-demo -o wide
kubectl get pdb pdb-demo
```

Expected result: three `Running` Pods (all on the single minikube node) and a PDB
showing `MIN AVAILABLE 2`, `ALLOWED DISRUPTIONS 1`.

Now drain the node. On minikube this will evict one Pod and then block:

```bash
kubectl drain <your-node-name> --ignore-daemonsets --delete-emptydir-data --timeout=60s
```

Expected result: the first eviction succeeds; the second is refused with an error
mentioning `Cannot evict pod as it would violate the pod's disruption budget`. The
node is left cordoned (`SchedulingDisabled`). On a single-node cluster the replacement
Pod cannot schedule anywhere, so healthy replicas never return to 3 and the drain
cannot finish — this is the expected single-node behaviour. If you interrupted the
command, the node stays cordoned; restore it:

```bash
kubectl uncordon <your-node-name>
kubectl get nodes
```

Expected result: the node is `Ready` again and the Deployment returns to three Ready
replicas. Remove the lab objects:

```bash
kubectl delete pdb pdb-demo
kubectl delete deployment pdb-demo
```

On a multi-node cluster the lab behaves more nicely: the evicted Pod's replacement
schedules on another node, becomes Ready, and the next eviction is allowed.

### 13. Topology spread constraints

**What:** spread replicas across topology domains.
**Why:** it is the modern replacement for hard pod anti-affinity when you want
balance rather than "one per node".

```bash
kubectl apply -f 04-kubernetes/scheduling/config/topology-spread.yaml
kubectl get pods -l app=spread-demo -o wide
kubectl get nodes --show-labels | grep -E 'zone|hostname' | head
```

Expected result: all six Pods run. On single-node minikube they all sit on the one
node — there is only one domain, so skew is zero by definition. On a multi-node
cluster, `-o wide` shows the replicas split roughly evenly across nodes. To see the
constraint evaluated, look at a scheduler event after cordoning a node or check
`kubectl get pod <pod> -o jsonpath='{.spec.topologySpreadConstraints}'`. If your
cluster has labelled zones (`topology.kubernetes.io/zone`), change `topologyKey` to
spread across zones instead.

Clean up:

```bash
kubectl delete deployment spread-demo
```

### 14. Priority classes

**What:** create a PriorityClass and give it to a Pod.
**Why:** priority affects scheduling order and preemption, and it is the knob that
protects critical workloads when the cluster is full.

```bash
kubectl create priorityclass high-priority --value=100000 \
  --description="lab: important workload"
kubectl get priorityclass

kubectl run priority-demo --image=nginx:1.27 --dry-run=client -o yaml \
  --overrides='{"spec":{"priorityClassName":"high-priority"}}' | kubectl apply -f -
kubectl get pod priority-demo -o jsonpath='{.spec.priorityClassName}{" "}{.spec.priority}{"\n"}'
```

Expected result: `high-priority 100000`. The built-in classes
`system-cluster-critical` and `system-node-critical` are listed with billions.
Real preemption only happens when a node has no room: if a high-priority Pod is
`Pending` with `Insufficient cpu` while lower-priority Pods are running, the scheduler
will evict the lower-priority Pods to make room — you can see it in the high-priority
Pod's events (`Preempted` / `preemption:` lines) and in the evicted Pods' events.

Clean up:

```bash
kubectl delete pod priority-demo
kubectl delete priorityclass high-priority
```

## Skeptical Q&A

**1. The scheduler placed my Pod on the "wrong" node even though I used a preferred rule. Why?**
Preferred rules are hints that only affect scoring; if every node is feasible, the
weighted score decides and other plugins (resource balance, image locality) also
contribute. Use `requiredDuringScheduling...` if the placement must hold.

**2. Why does a Pod stay Pending instead of being rescheduled when a node gets busy?**
The scheduler binds a Pod once and never moves it. Only deleting the Pod (or letting
its controller replace it) causes a new scheduling decision. For automatic
rescheduling on node failure, rely on a Deployment/ReplicaSet and tolerations such as
`not-ready`/`unreachable`.

**3. Requests are 100m, usage is 2 CPUs, and the node is not overcommitted. How?**
The scheduler only reserves requests. Limits (and other Pods' actual usage) determine
runtime. If you did not set a CPU limit, the container can burst into idle capacity on
the node. Set a limit if you need a hard ceiling; expect throttling if it is too low.

**4. Which is worse: a CPU limit that is too low or a memory limit that is too low?**
A memory limit that is too low causes OOM kills and restarts. A CPU limit that is too
low causes throttling and latency, which is visible in `cpu.stat` (`nr_throttled`) and
in latency, but rarely crashes anything. For latency-sensitive services, many teams
set CPU requests without CPU limits and rely on requests for fairness.

**5. If I omit resources entirely, is that fine?**
The Pod becomes `BestEffort`, gets scheduled anywhere with free capacity, and is the
first to be evicted under node pressure. In a namespace with a ResourceQuota on CPU or
memory it is rejected outright. It also breaks the HPA, which needs a CPU request to
compute utilisation.

**6. My HPA shows `<unknown>/50%`. What do I check?**
`kubectl top pods` (is metrics-server working?), then the HPA events and
`kubectl describe hpa`: a missing CPU request or an unavailable metrics API are the
usual causes. Custom metrics need an adapter exposing `custom.metrics.k8s.io`.

**7. Why didn't my HPA scale up even though the app is overloaded?**
The default HPA scales on CPU utilisation. An I/O-bound or memory-bound service can
be saturated at 10% CPU. Use memory targets or custom metrics; also check that Pods
are not `Pending` (that is a capacity problem, not an HPA problem).

**8. Do I need both VPA and HPA?**
Not on the same metric. VPA adjusts requests; HPA adjusts replica count. Combining
VPA with HPA on CPU/memory makes them chase each other. A common split is HPA for
replica scaling and VPA in recommendation-only mode to tune requests, or HPA on
custom metrics with VPA on memory.

**9. Why does `kubectl drain` fail with "Cannot evict pod as it would violate the pod's disruption budget"?**
The PDB's `disruptionsAllowed` is 0: too few healthy replicas, `minAvailable` equals
the replica count, or the replacement Pod cannot become Ready (on single-node minikube
it cannot be scheduled while the node is cordoned). Fix the workload's health or
replica count, or adjust the PDB; do not bypass it with `--disable-eviction` unless
you accept the outage.

**10. Does a PDB protect my Pods from node crashes or from `kubectl delete pod`?**
No. PDBs only gate the Eviction API used by drain and cluster-initiated evictions.
Direct deletion, kubelet eviction under resource pressure and node failure ignore
PDBs.

**11. Pod anti-affinity vs topology spread: which should I use?**
Use topology spread for balancing across nodes or zones. Use anti-affinity when the
requirement is strict separation (for example, never co-locate two replicas of a
database). Anti-affinity is pairwise and does not limit skew across many domains, and
required anti-affinity on `kubernetes.io/hostname` caps replicas at node count.

**12. Is it true that anyone can see my labels but not my annotations?**
No — anyone with read access to the object sees both. Labels are selectable and
indexed, annotations are not; neither is a place for secrets. Put sensitive data in a
Secret.

**13. If I put a Pod in a namespace with a ResourceQuota, why was my Pod rejected before it even reached the scheduler?**
Quota and LimitRange are admission-time checks in the API server. A Pod that violates
them never becomes an object; the error is `Forbidden ... exceeded quota` or a
LimitRange maximum error, not `FailedScheduling`.

## Verify

```bash
# Labels and taints that drive placement
kubectl get nodes --show-labels
kubectl describe node <node-name> | grep -iE 'taints|allocatable|cpu|memory'

# Where did the Pods actually land?
kubectl get pods -o wide

# Why did a Pod land (or not land) where it did?
kubectl describe pod <pod-name> | sed -n '/Node:/p;/Events:/,$p'

# Scheduling failures across the namespace
kubectl get events --field-selector reason=FailedScheduling
```

Expected result: `kubectl get pods -o wide` shows the `NODE` column, and with the
anti-affinity example each of the three replicas sits on a different node. A Pod whose
`nodeSelector` matches nothing shows `Pending` with a `FailedScheduling` event naming
the unmatched label.

The full checklist for the scaling and availability labs:

```bash
# QoS classes assigned to the demo Pods (after applying qos-pods.yaml)
kubectl get pods -l demo=qos -o custom-columns=NAME:.metadata.name,QOS:.status.qosClass

# Quota usage and limits in the governed namespace
kubectl get resourcequota,limitrange -n demo-quota
kubectl describe resourcequota demo-quota -n demo-quota

# Autoscaling state and the metrics pipeline it depends on
kubectl top pods
kubectl get hpa
kubectl describe hpa hpa-demo

# Disruption budget
kubectl get pdb pdb-demo
kubectl get pdb pdb-demo -o jsonpath='{.status.disruptionsAllowed}{"\n"}'

# Spread distribution
kubectl get pods -l app=spread-demo -o wide --sort-by=.spec.nodeName

# Priority classes
kubectl get priorityclass
```

Expected result: three QoS classes are listed (`Guaranteed`, `Burstable`,
`BestEffort`); the quota shows numeric `used` against `hard`; `kubectl top` returns
numbers and the HPA reports a target percentage once metrics-server has scraped;
`disruptionsAllowed` is `1` for the three-replica PDB; spread Pods are balanced across
available nodes; and the priority classes include the two system classes plus your
lab class while it exists.

## Troubleshooting

| Symptom | Likely cause | Diagnose | Fix |
|---|---|---|---|
| Pod `Pending`, event `node(s) had untolerated taint` | Node is tainted and the Pod has no toleration | `kubectl describe pod` events | Add the toleration, or remove the taint with `...:NoSchedule-` |
| Pod `Pending`, event `node(s) didn't match Pod's node affinity/selector` | `nodeSelector`/affinity label does not exist on any node | `kubectl get nodes --show-labels`, then label a node or fix the selector | Label a node or fix the selector |
| Pod `Pending`, event `Insufficient cpu/memory` | Requests exceed what any node can allocate | `kubectl describe node` → allocated vs allocatable | Lower `requests`, or add capacity (Cluster Autoscaler in cloud) |
| Pod `Pending`, event `didn't match pod anti-affinity rules` | `required` anti-affinity cannot be satisfied with the current node count | `kubectl get pods -o wide` | Reduce replicas, relax to `preferred`, or use topology spread |
| Pod runs on the "wrong" node despite `preferred` rules | Preferred rules are a hint, not a constraint | `kubectl describe pod` / scheduler scoring not visible in events | Use `requiredDuringScheduling...` if it must hold |
| Pod ignores taints entirely | `nodeName` was set, bypassing the scheduler | `kubectl get pod -o yaml` → `spec.nodeName` | Remove `nodeName` and let the scheduler decide |
| Evicted Pods after tainting a node | `NoExecute` effect | `kubectl get events` | Use `NoSchedule`, or add a toleration with `tolerationSeconds` |
| Container restarts with `OOMKilled` | Memory limit too low, or a leak | `kubectl describe pod` → Last State, exit code 137 | Raise the memory limit or fix the leak; memory is not throttled, it is killed |
| App slow, no errors, CPU pinned at limit | CPU limit throttling | Check `kubectl top pod`, cgroup `cpu.stat` `nr_throttled` | Raise the CPU limit or remove it and rely on requests |
| `kubectl top` returns "Metrics API not available" | metrics-server not installed or not ready | `kubectl get pods -n kube-system -l k8s-app=metrics-server` | Enable/install metrics-server and wait for it to become Ready |
| HPA `TARGETS <unknown>/50%` | No metrics, or a container without a CPU request | `kubectl describe hpa`, check container `resources.requests.cpu` | Add CPU requests; fix metrics-server |
| HPA does not scale up under load | App is not CPU-bound on the target metric, or Pods are `Pending` | `kubectl get hpa`, `kubectl get pods` | Use appropriate metrics; fix capacity for Pending Pods |
| `kubectl drain` refuses to evict a Pod | PDB has `disruptionsAllowed: 0` | `kubectl get pdb -o wide`, `kubectl describe pdb` | Restore healthy replicas, or adjust `minAvailable`/`maxUnavailable` |
| Node left `SchedulingDisabled` after a failed drain | `drain` cordons first and failed partway | `kubectl get nodes` | `kubectl uncordon <node>` once maintenance is done or aborted |
| Pod rejected with `exceeded quota` | ResourceQuota in the namespace is full or missing resource fields | `kubectl describe resourcequota -n <ns>` | Raise quota, delete unused objects, or size requests to fit |
| Pod rejected with `maximum cpu usage per Container` | LimitRange `max` exceeded | `kubectl describe limitrange -n <ns>` | Lower the request/limit or change the range |
| `BestEffort` Pod unexpectedly becomes `Burstable` | A LimitRange injected default requests/limits | `kubectl get limitrange -n <ns> -o yaml` | Remove the LimitRange or accept the defaults |
| Pods `Pending` with `pod topology spread constraint` event | `whenUnsatisfiable: DoNotSchedule` cannot be met | `kubectl describe pod` events | Add nodes/domains, raise `maxSkew`, or use `ScheduleAnyway` |
| Pod evicted with reason `Evicted`, message `MemoryPressure`/`DiskPressure` | Node is under resource pressure | `kubectl describe node` conditions and taints | Reduce node load, set requests/limits, add ephemeral-storage limits |
| High-priority Pod still `Pending` after preemption | Preemption could not free enough resources, or `preemptionPolicy: Never` | Events on the Pod | Check requested resources; preemption cannot make an oversized request fit |

## Check yourself

1. **Name the four stages of a scheduling cycle and what each does.**
   Filter (eliminate infeasible nodes), Score (rank feasible nodes), Select (highest
   score, random tie-break), Bind (write `spec.nodeName`).

2. **What is the difference between a taint and a node label?**
   A taint repels Pods unless tolerated; a label attracts Pods through selectors or
   affinity. Dedicated nodes usually need both.

3. **When does a `nodeSelector` Pod get scheduled after the label is added back?**
   The scheduler retries queued unschedulable Pods when cluster events occur, so the
   Pending Pod is scheduled once a matching node exists (a controller is not required).

4. **A Pod has CPU request 100m and limit 500m. What QoS class is it, and what happens at 600m usage?**
   Burstable (request and limit differ). CPU is throttled near the 500m limit; the
   container is not killed.

5. **A container has a memory limit of 128Mi and uses 150Mi. What happens?**
   The kernel OOM-kills it; the Pod shows `OOMKilled` (exit code 137) and restarts
   according to its restart policy.

6. **What does `disruptionsAllowed: 0` on a PDB mean, and which operations are blocked?**
   No voluntary eviction of a matched Pod is allowed; `kubectl drain` and eviction API
   calls fail. Direct Pod deletion, node failure and preemption are not blocked.

7. **Why is topology spread usually better than hard pod anti-affinity for zones?**
   It limits skew across all domains instead of pairwise "never together", scales to
   more replicas than zones, and is cheaper to evaluate.

8. **What three things must exist for an HPA on CPU utilisation to work?**
   A metrics pipeline (metrics-server or equivalent), a CPU request on the containers,
   and a scalable target (Deployment/StatefulSet/ReplicaSet) with min/max replicas set
   on the HPA.

## References

- Official docs: [Kubernetes Scheduler](https://kubernetes.io/docs/concepts/scheduling-eviction/kube-scheduler/)
- Official docs: [Assigning Pods to Nodes](https://kubernetes.io/docs/concepts/scheduling-eviction/assign-pod-node/)
- Official docs: [Taints and Tolerations](https://kubernetes.io/docs/concepts/scheduling-eviction/taint-and-toleration/)
- Official docs: [Pod Topology Spread Constraints](https://kubernetes.io/docs/concepts/scheduling-eviction/topology-spread-constraints/)
- Official docs: [Resource Management for Pods and Containers](https://kubernetes.io/docs/concepts/configuration/manage-resources-containers/)
- Official docs: [Pod Quality of Service Classes](https://kubernetes.io/docs/concepts/workloads/pods/pod-qos/)
- Official docs: [Node-pressure eviction](https://kubernetes.io/docs/concepts/scheduling-eviction/node-pressure-eviction/)
- Official docs: [Limit Ranges](https://kubernetes.io/docs/concepts/policy/limit-range/)
- Official docs: [Resource Quotas](https://kubernetes.io/docs/concepts/policy/resource-quotas/)
- Official docs: [Horizontal Pod Autoscaling](https://kubernetes.io/docs/tasks/run-application/horizontal-pod-autoscale/)
- Official docs: [Pod Disruption Budgets](https://kubernetes.io/docs/concepts/workloads/pods/disruptions/)
- Official docs: [Pod Priority and Preemption](https://kubernetes.io/docs/concepts/scheduling-eviction/pod-priority-preemption/)
- Official docs: [Namespaces](https://kubernetes.io/docs/concepts/overview/working-with-objects/namespaces/)
- Official docs: [Labels and Selectors](https://kubernetes.io/docs/concepts/overview/working-with-objects/labels/)
- Official docs: [Annotations](https://kubernetes.io/docs/concepts/overview/working-with-objects/annotations/)
- Related guide: [Architecture](../../architecture/docs/01-architecture.md) · [Workloads and controllers](../../workloads/docs/03-workloads-and-controllers.md) · [Storage](../../storage/docs/09-storage.md)
