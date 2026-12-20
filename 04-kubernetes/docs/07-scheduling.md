# Scheduling

> **Status:** imported · **Source:** Google Docs — "K8 guide" · **Last tested:** — · **Applies to:** Kubernetes (minikube)
> **Files:** `04-kubernetes/configs/scheduling/` (nodeSelector, affinity, resources)

## Goal

Understand how the scheduler decides which node a Pod runs on, and how to influence
that decision with taints and tolerations, labels and `nodeSelector`, node affinity,
pod affinity/anti-affinity, `nodeName` and resource requests.

## Prerequisites

- A cluster with at least two nodes to make placement visible (see
  [Installation with Minikube](02-installation-minikube.md); a single-node cluster
  still works for the commands, but you will not see spreading)
- `kubectl` with permission to label and taint nodes
- Read [Architecture](01-architecture.md) for where the scheduler sits

## Steps

### 1. What the scheduler does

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

1. **Node filtering** — eliminate nodes that cannot meet the Pod's requirements
   (insufficient resources, taints the Pod does not tolerate).
2. **Node scoring** — score each remaining node on criteria such as resource usage
   and affinity rules.
3. **Node selection** — pick the highest score. If scores tie, a random eligible node
   is chosen.
4. **Pod binding** — update the Pod spec with the chosen node, so the kubelet on that
   node can start the Pod.

### 3. Scheduling factors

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

A **taint** is applied to a node and repels Pods. A **toleration** is applied to a Pod
and lets it ignore a matching taint. Taints keep unwanted Pods off a node; tolerations
are the Pod's permission slip.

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

### 5. Labels and nodeSelector

Node affinity works on **labels**, so start with labels.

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

### 6. Node affinity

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

### 7. Assigning a node directly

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

### 8. Pod affinity and anti-affinity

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

### 9. Resource requests and limits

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

## Troubleshooting

| Symptom | Likely cause | Fix |
|---|---|---|
| Pod `Pending`, event `node(s) had untolerated taint` | Node is tainted and the Pod has no toleration | Add the toleration, or remove the taint with `...:NoSchedule-` |
| Pod `Pending`, event `node(s) didn't match Pod's node affinity/selector` | `nodeSelector`/affinity label does not exist on any node | `kubectl get nodes --show-labels`, then label a node or fix the selector |
| Pod `Pending`, event `Insufficient cpu/memory` | Requests exceed what any node can allocate | Lower `requests`, or add capacity |
| Pod `Pending`, event `didn't match pod anti-affinity rules` | `required` anti-affinity cannot be satisfied with the current node count | Reduce replicas, or relax to `preferred` |
| Pod runs on the "wrong" node despite `preferred` rules | Preferred rules are a hint, not a constraint | Use `requiredDuringScheduling...` if it must hold |
| Pod ignores taints entirely | `nodeName` was set, bypassing the scheduler | Remove `nodeName` and let the scheduler decide |
| Evicted Pods after tainting a node | `NoExecute` effect | Use `NoSchedule`, or add a toleration with `tolerationSeconds` |

## References

- Official docs: [Kubernetes Scheduler](https://kubernetes.io/docs/concepts/scheduling-eviction/kube-scheduler/)
- Official docs: [Assigning Pods to Nodes](https://kubernetes.io/docs/concepts/scheduling-eviction/assign-pod-node/)
- Official docs: [Taints and Tolerations](https://kubernetes.io/docs/concepts/scheduling-eviction/taint-and-toleration/)
- Official docs: [Pod Topology Spread Constraints](https://kubernetes.io/docs/concepts/scheduling-eviction/topology-spread-constraints/)
- Official docs: [Resource Management for Pods and Containers](https://kubernetes.io/docs/concepts/configuration/manage-resources-containers/)
- Official docs: [Node-pressure eviction](https://kubernetes.io/docs/concepts/scheduling-eviction/node-pressure-eviction/)
- Related guide: [Architecture](01-architecture.md) · [Workloads](03-workloads.md)
