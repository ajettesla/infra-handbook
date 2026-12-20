# Workloads and Controllers

> **Status:** imported + expanded · **Source:** Google Docs — "K8 guide" (Pods, inspection/debugging, deployments, services) + repo ajettesla/k8 · **Last tested:** — · **Applies to:** Kubernetes (minikube)
> **Files:** `04-kubernetes/workloads/config/pod.yaml`, `04-kubernetes/workloads/config/job.yaml`, `04-kubernetes/workloads/config/cronjob.yaml`, `04-kubernetes/workloads/config/daemonset.yaml`, `04-kubernetes/workloads/config/statefulset.yaml`, `04-kubernetes/workloads/config/headless-service.yaml`, `04-kubernetes/workloads/config/init-container-pod.yaml`, `04-kubernetes/workloads/config/sidecar-pod.yaml`, `04-kubernetes/workloads/config/nginx-app/nginx-app.yaml`, `04-kubernetes/workloads/scripts/deploy-lab.sh`

## Goal

Run something in the cluster and inspect it like a professional: list, describe, read
logs, exec into a container, check resource usage. Then choose the right workload
controller for the job — Deployment, StatefulSet, DaemonSet, Job or CronJob — and
understand how each one reconciles desired state into running Pods.

## Why this matters

A bare Pod is the wrong default for almost everything. If you run a single Pod and it
dies, nothing recreates it; you cannot scale it; you cannot roll it out. That single fact
explains most "why did my Pod disappear?" and "why is my app down after a node reboot?"
questions.

Controllers solve this by watching desired state (`spec.replicas: 3`) and continuously
reconciling actual state back to it. But not every workload is a stateless web server:

- A **database** needs stable network identity and its own persistent disk per replica —
  that is a StatefulSet, not a Deployment.
- A **log collector** or **node agent** must run exactly once on every node — that is a
  DaemonSet.
- A **batch task** that runs to completion (backup, migration, report) is a Job.
- A **scheduled task** (nightly cleanup, hourly sync) is a CronJob.

Choosing the wrong controller causes real outages: a Deployment for a database gives
pods interchangeable names and shared-or-lost storage; a Job with the wrong
`restartPolicy` never completes; a DaemonSet without tolerations never lands on
control-plane nodes.

Why not the alternatives?

| Alternative | Problem it creates |
|---|---|
| Bare Pod for production | No self-healing, no scaling, no rollout, no rollback |
| Deployment for a database | Pods are interchangeable; stable identity and per-replica storage are not guaranteed |
| Deployment for a node agent | Cannot guarantee one Pod per node; scheduling is not node-aware |
| Cron running inside a Pod | Not durable, not observable, lost on restart, no history or concurrency control |
| Manual `kubectl run` for everything | No declarative intent, no audit, no reconciliation |

## Prerequisites

- A running cluster and `kubectl` — see [Installation and cluster lifecycle](../../installation/docs/02-installation-and-cluster-lifecycle.md)
- Read [Architecture](../../architecture/docs/01-architecture.md) for the Pod → ReplicaSet → Deployment chain
- The `metrics-server` add-on if you want `kubectl top` to return numbers
- Run commands from the repository root so the `04-kubernetes/<topic>/config/...` paths resolve

## Core concepts (What + How)

### What a Pod is — and is not

- It runs one or more containers.
- It gets its own IP address.
- It is ephemeral (temporary): it can be deleted and replaced with a new name and IP.

If a Pod dies it is **not** automatically recreated — unless it is controlled by a
ReplicaSet, Deployment, StatefulSet, DaemonSet, Job or CronJob. That single sentence
explains most "why did my Pod disappear?" questions.

### Labels and selectors: how controllers find their Pods

Every controller tracks "its" Pods with **label selectors**, not by storing Pod names
(Pods are ephemeral and get new names). The Pod template carries labels; the controller's
`selector.matchLabels` must match them.

```yaml
spec:
  selector:
    matchLabels:
      app: nginx-app        # controller matches Pods with this label
  template:
    metadata:
      labels:
        app: nginx-app      # every Pod it creates carries this label
```

If the selector and the template labels mismatch, the controller creates Pods it does not
recognise as its own, or a Service ends up with no endpoints. This is the single most
common workload bug.

**Labels vs annotations:** labels are short key/value pairs used for selection;
annotations are arbitrary non-selectable metadata (controller config, descriptions,
checksums that trigger rollouts).

### The controller pattern

Every controller runs the same reconciliation loop:

1. Watch for objects of its kind (and the Pods they own).
2. Compare `spec` (desired) with `status` (actual).
3. Take action to close the gap (create, delete, update Pods).
4. Report status back to the API server.

This is why a deleted Pod under a Deployment comes back, and why a Deployment with
`replicas: 2` always converges to two ready Pods.

### Deployment

The normal choice for stateless applications. A Deployment manages a ReplicaSet, which
manages Pods. It adds rolling updates, rollback and version history on top of a
ReplicaSet.

```text
Deployment → ReplicaSet → Pods
```

Changing the image creates a new ReplicaSet and rolls it out gradually; the old
ReplicaSet is kept (per `revisionHistoryLimit`) for rollback. Rollout mechanics are
covered in [Health, lifecycle and rollouts](../../lifecycle/docs/05-health-lifecycle-and-rollouts.md).

### StatefulSet

For stateful applications that need a **stable identity**: a predictable name, a stable
DNS record, and ordered deployment/scaling. Each replica gets:

- A stable name: `web-0`, `web-1`, `web-2` (not a random hash).
- A stable DNS record via a **headless Service**: `web-0.web-headless.<ns>.svc.cluster.local`.
- Its own PersistentVolumeClaim from a `volumeClaimTemplates`, which **survives** the Pod
  being rescheduled.

Key fields:

| Field | Meaning |
|---|---|
| `serviceName` | The headless Service that provides stable DNS (`clusterIP: None`) |
| `replicas` | Number of Pods |
| `podManagementPolicy` | `OrderedReady` (default, one at a time) or `Parallel` |
| `volumeClaimTemplates` | PVC template; each replica gets its own bound PVC |
| `updateStrategy` | `RollingUpdate` (default) or `OnDelete` |

**Why not a Deployment for a database?** A Deployment gives Pods interchangeable names
and no per-replica storage guarantee. If a database Pod is rescheduled, a Deployment
would give it a new name and possibly a different (or empty) volume. A StatefulSet keeps
the name and re-attaches the same PVC, which is what a database replica set needs.

**PVC retention:** when you scale down or delete a StatefulSet, its PVCs are **not**
deleted by default (`persistentVolumeClaimRetentionPolicy` defaults to `Retain`). You must
delete them explicitly, or configure the retention policy.

### DaemonSet

Runs exactly one copy of a Pod on every (eligible) node, and adds one automatically when a
new node joins. Used for node-level agents: log shippers, metrics collectors, network
plugins, storage daemons.

Key points:

- No `replicas` field — the count is "one per node".
- Use `nodeSelector` and `tolerations` to control which nodes run it. Control-plane nodes
  are usually tainted, so a DaemonSet that should run everywhere must tolerate that taint.
- Deleting the DaemonSet deletes all its Pods.

### Job

Runs a Pod (or a set of Pods) to **completion**. Unlike other controllers, a Job's
`restartPolicy` is `Never` or `OnFailure` (not `Always`), and it tracks success/failure
rather than maintaining a steady count.

Key fields:

| Field | Meaning |
|---|---|
| `completions` | Total number of Pods that must succeed |
| `parallelism` | How many Pods run at once |
| `backoffLimit` | Retries before the Job is marked Failed (default 6) |
| `activeDeadlineSeconds` | Overall time limit for the Job |
| `ttlSecondsAfterFinished` | Auto-delete the Job (and its Pods) this long after it finishes |
| `restartPolicy` | `Never` (each Pod runs once) or `OnFailure` (retry within a Pod) |

**Why `restartPolicy: Never`?** A Job wants run-to-completion semantics. `Always` would
mean "keep restarting forever", which is a Deployment, not a Job.

### CronJob

Schedules a Job on a cron schedule. Each trigger creates a new Job (and thus new Pods).

Key fields:

| Field | Meaning |
|---|---|
| `schedule` | Cron expression (with time zone in recent Kubernetes) |
| `concurrencyPolicy` | `Allow`, `Forbid` (default skip if previous runs), or `Replace` |
| `suspend` | Pause triggering without deleting the CronJob |
| `startingDeadlineSeconds` | How late a missed start can still run |
| `successfulJobsHistoryLimit` / `failedJobsHistoryLimit` | How many finished Jobs to keep |
| `jobTemplate` | The Job spec to create on each trigger |

**Why not a `cron` inside a container?** An in-container cron is not durable (lost on
restart), not observable (no status/history), has no concurrency control, and cannot be
rescheduled by Kubernetes. A CronJob is a first-class API object with history, suspension
and failure tracking.

### Init containers and sidecars

- **Init containers** run **before** the app containers, one at a time, and must all
  succeed before the app starts. Used to wait for a dependency, populate a shared volume,
  or run migrations. If an init container fails, the Pod is restarted and the init retries.
- **Sidecar containers** are extra containers that run **alongside** the app in the same
  Pod, sharing its network namespace and volumes. Used for log shippers, proxies, or
  content refreshers. Recent Kubernetes has native sidecar support (init containers with
  `restartPolicy: Always`), but the classic pattern is a second long-running container.

Both are defined in the Pod spec: `initContainers` and `containers`.

## Steps

### 1. Create a Pod imperatively

```bash
kubectl run mypod --image=nginx
```

This creates a single Pod named `mypod` running the `nginx` image. It is the fastest way
to get a container running, and it is also how you generate a Pod manifest with
`--dry-run=client -o yaml` (see [Installation](../../installation/docs/02-installation-and-cluster-lifecycle.md)).

### 2. Debug and inspect

These commands cover almost every day-one question.

#### Get resources

```bash
kubectl get pods
kubectl get pods -o wide    # adds node and Pod IP
```

#### Describe (deep inspection)

```bash
kubectl describe pod <pod-name>
```

Shows the full object plus events, errors and scheduling information. Read the `Events:`
block at the bottom first when a Pod is not behaving.

#### Logs

```bash
kubectl logs <pod-name>
kubectl logs <pod-name> --previous    # the previous (crashed) instance
kubectl logs <pod-name> -c <container-name>   # a specific container
kubectl logs -f <pod-name>            # follow
```

#### Execute inside the container

```bash
kubectl exec -it <pod-name> -- /bin/bash
kubectl exec -it <pod-name> -- sh      # if there is no bash
```

#### Resource usage

```bash
kubectl top pod
kubectl top node
```

`top` reads from the Metrics API, so it only works when `metrics-server` is running.

### 3. Describe vs explain

They answer different questions and are easy to confuse.

| Command | Question it answers | Example |
|---|---|---|
| `kubectl describe` | *What is this thing right now?* — its properties, state, events | `kubectl describe pods test` |
| `kubectl get` | *What exists?* — a short summary; `-o wide` adds a little more | `kubectl get pods` / `kubectl get pods -o wide` |
| `kubectl explain` | *Why / how does this field work?* — the schema and documentation | `kubectl explain pod.spec` |

So: `describe` and `get` look at **instances**, `explain` looks at the **API schema**.

### 4. Move to a declarative workload

A bare Pod cannot be scaled, updated or rolled back. Use a Deployment, and put a Service
in front of it. The manifest is in `04-kubernetes/workloads/config/nginx-app/nginx-app.yaml`:

```yaml
apiVersion: apps/v1
kind: Deployment
metadata:
  name: nginx-app
spec:
  replicas: 2
  selector:
    matchLabels:
      app: nginx-app
  template:
    metadata:
      labels:
        app: nginx-app
    spec:
      containers:
      - name: nginx
        image: nginx:latest
        ports:
        - containerPort: 80
---
apiVersion: v1
kind: Service
metadata:
  name: nginx-app-service
spec:
  selector:
    app: nginx-app
  ports:
    - protocol: TCP
      port: 80
      targetPort: 80
  type: ClusterIP   # only reachable from inside the cluster
```

```bash
kubectl apply -f 04-kubernetes/workloads/config/nginx-app/nginx-app.yaml
kubectl get deployments,pods
kubectl get service nginx-app-service
```

The Service selects Pods by label (`app: nginx-app`) and load-balances across whichever
Pods currently match. Its `clusterIP` is stable even as Pod IPs change.

### 5. Update, scale and roll back

```bash
# Change the image in the file, then apply — a new ReplicaSet is created
kubectl apply -f 04-kubernetes/workloads/config/nginx-app/nginx-app.yaml

# Watch the rollout
kubectl rollout status deployment/nginx-app

# Scale without editing the file (apply will revert it later)
kubectl scale deployment/nginx-app --replicas=4

# History and rollback
kubectl rollout history deployment/nginx-app
kubectl rollout undo deployment/nginx-app
```

### 6. Reach the application

The Service is `ClusterIP`, so it is not exposed outside the cluster. Forward a local port
to it:

```bash
kubectl port-forward service/nginx-app-service 8080:80
# then, in another terminal
curl http://localhost:8080
```

On Minikube you can also let it open a tunnel to a Service:

```bash
minikube service nginx-app-service --url
```

### 7. A bare Pod for inspection

Apply `workloads/pod.yaml` to see a labelled bare Pod and its metadata:

```bash
kubectl apply -f 04-kubernetes/workloads/config/pod.yaml
kubectl get pod nginx-demo --show-labels
kubectl describe pod nginx-demo
```

**What:** a single Pod with labels `app=nginx-demo, tier=frontend`.
**Why:** bare Pods are useful for one-off debugging and inspection, but not for
production — nothing recreates them.
**How:** `kubectl apply` stores the object; the kubelet runs it. Delete it and it is gone.

Clean up:

```bash
kubectl delete pod nginx-demo
```

### 8. Job: run to completion

Apply `workloads/job.yaml`: three successful completions, one at a time, with a backoff
limit and TTL.

```bash
kubectl apply -f 04-kubernetes/workloads/config/job.yaml
kubectl get job hello-job -w
# Ctrl+C once COMPLETIONS shows 3/1 and STATUS Complete.

kubectl get pods -l app=hello-job   # the Job's Pods, each Completed
```

**What:** a Job that runs three Pods to successful completion.
**Why:** batch work (migrations, backups, reports) needs run-to-completion semantics, not
a steady replica count.
**How:** the Job controller creates Pods, tracks success, and stops once `completions`
succeed. `ttlSecondsAfterFinished` cleans it up automatically.

Inspect and clean up:

```bash
kubectl describe job hello-job
kubectl delete job hello-job
```

### 9. CronJob: scheduled runs

Apply `workloads/cronjob.yaml`, which triggers every minute with `concurrencyPolicy:
Forbid`.

```bash
kubectl apply -f 04-kubernetes/workloads/config/cronjob.yaml
kubectl get cronjob hello-cron
# Wait for a trigger, then:
kubectl get jobs -l app=hello-cron --sort-by=.metadata.creationTimestamp
kubectl get cronjob hello-cron -o jsonpath='{.status.lastScheduleTime}'; echo
```

**What:** a CronJob that creates a Job every minute.
**Why:** scheduled tasks need durability, history and concurrency control that an
in-container cron cannot provide.
**How:** the CronJob controller watches the schedule and creates a Job per trigger;
`concurrencyPolicy: Forbid` skips a trigger if the previous Job has not finished.

Suspend and clean up:

```bash
kubectl patch cronjob hello-cron -p '{"spec":{"suspend":true}}'
kubectl get cronjob hello-cron
kubectl delete cronjob hello-cron
```

### 10. DaemonSet: one Pod per node

Apply `workloads/daemonset.yaml`. On a single-node Minikube cluster it runs one Pod; on a
multi-node cluster it would run one per node.

```bash
kubectl apply -f 04-kubernetes/workloads/config/daemonset.yaml
kubectl get daemonset node-agent
kubectl get pods -l app=node-agent -o wide
kubectl logs -l app=node-agent --tail=5
```

**What:** a DaemonSet that runs one agent Pod per node.
**Why:** node-level agents (logs, metrics, network) must run everywhere, including nodes
added later.
**How:** the DaemonSet controller ensures one matching Pod per eligible node; the
`tolerations` let it run on tainted control-plane nodes.

Clean up:

```bash
kubectl delete daemonset node-agent
```

### 11. StatefulSet: stable identity and storage

Apply `workloads/headless-service.yaml` first (the StatefulSet needs it for DNS), then
`workloads/statefulset.yaml`.

```bash
kubectl apply -f 04-kubernetes/workloads/config/headless-service.yaml
kubectl apply -f 04-kubernetes/workloads/config/statefulset.yaml
kubectl get statefulset web -w
# Ctrl+C once 2/2 Ready.

kubectl get pods -l app=stateful-web -o wide
# Names are web-0 and web-1 -- stable, ordered identities.

# Each Pod has its own PVC:
kubectl get pvc -l app=stateful-web
```

**What:** a StatefulSet with two replicas, each with a stable name and its own PVC.
**Why:** databases and similar stateful apps need predictable identity and per-replica
storage that survives rescheduling.
**How:** the StatefulSet controller creates Pods in order (`OrderedReady`), gives each a
stable name and DNS record via the headless Service, and binds a PVC from
`volumeClaimTemplates`.

Verify stable DNS (from a debug Pod):

```bash
kubectl run dnstest --image=busybox:1.28 --rm -it --restart=Never -- \
  nslookup web-0.web-headless
```

Clean up (note: PVCs are retained by default):

```bash
kubectl delete statefulset web
kubectl get pvc -l app=stateful-web   # still present -- delete explicitly if needed
kubectl delete pvc -l app=stateful-web
kubectl delete service web-headless
```

### 12. Init containers

Apply `workloads/init-container-pod.yaml`. Two init containers run in order (wait for DNS,
then write content) before nginx starts.

```bash
kubectl apply -f 04-kubernetes/workloads/config/init-container-pod.yaml
kubectl get pod init-demo -w
# Ctrl+C once Running.

# The init container's output is visible:
kubectl logs init-demo -c write-content
kubectl logs init-demo -c check-dns
```

**What:** two init containers that must succeed before the app container starts.
**Why:** init containers enforce ordering and prerequisites (dependency ready, data
prepared) that the app itself should not have to handle.
**How:** the kubelet runs init containers sequentially; the app starts only after all
succeed. A failing init restarts the Pod and retries.

Clean up:

```bash
kubectl delete pod init-demo
```

### 13. Sidecar containers

Apply `workloads/sidecar-pod.yaml`. A `content-refresher` sidecar shares the Pod's volume
with nginx and updates `index.html` every 10 seconds.

```bash
kubectl apply -f 04-kubernetes/workloads/config/sidecar-pod.yaml
kubectl get pod sidecar-demo
kubectl logs sidecar-demo -c content-refresher --tail=3
kubectl exec sidecar-demo -c web -- cat /usr/share/nginx/html/index.html
```

**What:** two containers in one Pod sharing a network namespace and an `emptyDir` volume.
**Why:** sidecars augment the main container (logging, proxying, refreshing) without
merging them into one image.
**How:** both containers run in the same Pod; the volume is shared, so the sidecar's
writes are visible to nginx.

Clean up:

```bash
kubectl delete pod sidecar-demo
```

### 14. Clean up everything

```bash
kubectl delete deployment nginx-app
kubectl delete service nginx-app-service
kubectl get deployments,pods,services,jobs,cronjobs,daemonsets,statefulsets
```

## Skeptical Q&A

**Q1. Why not just use a bare Pod for everything?**
A bare Pod has no controller, so it is not recreated when it dies, cannot be scaled, and
cannot be rolled out. Controllers (Deployment, StatefulSet, DaemonSet, Job, CronJob)
provide reconciliation, which is the core value of Kubernetes.

**Q2. When do I use a StatefulSet instead of a Deployment?**
When Pods need a stable identity (predictable names/DNS) and stable per-replica storage —
databases, message brokers, cluster-aware apps. A Deployment gives interchangeable Pods
and no per-replica storage guarantee, which breaks stateful workloads.

**Q3. Why does my StatefulSet need a headless Service?**
The headless Service (`clusterIP: None`) provides the stable DNS records
(`web-0.web-headless.<ns>.svc.cluster.local`) that give each replica a predictable
address. Without it, Pods would only have the StatefulSet's ephemeral IPs.

**Q4. What happens to a StatefulSet's PVCs when I delete or scale down the StatefulSet?**
By default they are **retained** (`persistentVolumeClaimRetentionPolicy` defaults to
`Retain`). The data survives, but you must delete the PVCs explicitly if you want them
gone. This prevents accidental data loss but can leave orphaned PVCs.

**Q5. When do I use a DaemonSet instead of a Deployment with one Pod per node?**
A DaemonSet guarantees exactly one Pod per eligible node and automatically adds one when a
node joins. A Deployment cannot express "one per node"; you would have to manage node
placement manually with affinity, and new nodes would not get the agent.

**Q6. Why does my DaemonSet not run on control-plane nodes?**
Control-plane nodes are usually tainted (`node-role.kubernetes.io/control-plane`), and a
DaemonSet only runs there if it tolerates the taint. Add the matching `tolerations` (as in
`daemonset.yaml`) to run everywhere.

**Q7. What is the difference between a Job and a Deployment?**
A Job runs Pods to **completion** (`restartPolicy: Never`/`OnFailure`, tracks
`completions`) and then stops. A Deployment maintains a steady count of long-running Pods
(`restartPolicy: Always`). Use a Job for batch work, a Deployment for services.

**Q8. Why did my Job never complete?**
Common causes: the container exits non-zero and `backoffLimit` is reached (Job marked
Failed), `activeDeadlineSeconds` expired, or the Pods are stuck (image pull, config). Check
`kubectl describe job` and the Pod logs.

**Q9. Why use a CronJob instead of a cron inside a container?**
An in-container cron is not durable (lost on restart), not observable (no status/history),
has no concurrency control, and cannot be rescheduled by Kubernetes. A CronJob is a
first-class object with history, suspension (`suspend: true`), and `concurrencyPolicy`.

**Q10. What does `concurrencyPolicy: Forbid` do?**
If a scheduled trigger fires while the previous Job is still running, the new trigger is
skipped. `Allow` lets them overlap; `Replace` deletes the running Job and starts a new
one. `Forbid` is the safe default for tasks that should not run concurrently.

**Q11. What is the difference between an init container and a sidecar?**
An init container runs **before** the app containers and must succeed before the app
starts (ordering/prerequisites). A sidecar runs **alongside** the app for the Pod's
lifetime (logging, proxying, refreshing). Init containers terminate; sidecars are
long-running.

**Q12. Why do init containers run one at a time?**
So that prerequisites are satisfied in a defined order before the app starts. If an init
container fails, the Pod is restarted and the init retries, which keeps the app from
starting against an unmet dependency.

**Q13. How do controllers find their Pods if Pods are ephemeral?**
Through label selectors, not stored names. The Pod template carries labels and the
controller's `selector.matchLabels` matches them, so the controller recognises "its" Pods
even as names and IPs change. A selector/template mismatch is the most common workload
bug.

## Verify

```bash
kubectl get pods
kubectl get pods -o wide
kubectl describe pod <pod-name>
kubectl logs <pod-name>
kubectl exec -it <pod-name> -- sh -c 'hostname; wget -qO- localhost'
kubectl top pod

kubectl get deployment nginx-app
kubectl get endpoints nginx-app-service

# Workload controllers
kubectl get jobs,cronjobs,daemonsets,statefulsets
kubectl get pvc -l app=stateful-web
```

Expected result: both `nginx-app` Pods are `Running` and `READY 1/1`, the Deployment shows
`2/2` available, `kubectl get endpoints` lists the two Pod IPs behind the Service, and
`curl` through the port-forward returns the nginx welcome page. The Job reaches
`3/1 Complete`, the CronJob triggers, the DaemonSet runs one Pod per node, and the
StatefulSet shows `web-0`/`web-1` with bound PVCs.

## Troubleshooting

| Symptom | Likely cause | Fix |
|---|---|---|
| `ImagePullBackOff` / `ErrImagePull` | Wrong image name/tag, or no registry access | `kubectl describe pod <pod>` → check the event message; verify the tag |
| `CrashLoopBackOff` | Container starts then exits non-zero | `kubectl logs <pod> --previous` |
| Pod `Pending` | No node can satisfy requests, or taints | `kubectl describe pod <pod>` → `FailedScheduling` message |
| `kubectl exec` says `container not found` | Pod has multiple containers | Add `-c <container-name>` |
| `error: unable to upgrade connection` on `exec` | Container is not running yet, or has no shell | Check `kubectl get pod`; try `sh` instead of `bash` |
| `kubectl top` returns `Metrics API not available` | `metrics-server` is not installed | `minikube addons enable metrics-server` |
| `curl` to the Service hangs | No ready endpoints behind the selector | `kubectl get endpoints <service>`, check the Pod labels match `spec.selector` |
| `kubectl apply` keeps reverting my scale | The file still says `replicas: 2` | Update the manifest, or scale via the file |
| StatefulSet Pod stuck `Pending` | No default StorageClass, so the PVC cannot bind | `kubectl get sc`; create a default StorageClass or set `storageClassName` |
| Job marked `Failed` | Container exited non-zero and `backoffLimit` reached | `kubectl describe job`; fix the app or raise `backoffLimit` |
| CronJob never triggers | `suspend: true`, bad `schedule`, or controller issues | `kubectl get cronjob`; `kubectl describe cronjob`; check the schedule and time zone |
| DaemonSet Pod not on control-plane node | Control-plane taint not tolerated | Add the `node-role.kubernetes.io/control-plane` toleration |
| Init container loops forever | Dependency it waits for never becomes ready | `kubectl logs <pod> -c <init-container>`; fix the dependency |

## Check yourself

1. **Why is a bare Pod the wrong default for production?**
   Nothing recreates it, and it cannot be scaled, updated or rolled back.

2. **How does a controller find the Pods it owns?**
   Through label selectors matching the Pod template labels, not stored Pod names.

3. **When do you use a StatefulSet instead of a Deployment?**
   When Pods need stable identity (names/DNS) and per-replica persistent storage.

4. **What does a headless Service provide to a StatefulSet?**
   Stable DNS records (`pod-0.service.namespace.svc.cluster.local`) for each replica.

5. **What is the difference between a Job and a Deployment?**
   A Job runs Pods to completion and stops; a Deployment maintains a steady count of
   long-running Pods.

6. **What does a CronJob's `concurrencyPolicy: Forbid` do?**
   It skips a scheduled trigger if the previous Job is still running.

7. **When do you use a DaemonSet?**
   When a Pod must run exactly once on every (eligible) node, including nodes added later.

8. **What is the difference between an init container and a sidecar?**
   An init container runs before the app and must succeed first; a sidecar runs alongside
   the app for the Pod's lifetime.

## References

- Official docs: [Pods](https://kubernetes.io/docs/concepts/workloads/pods/)
- Official docs: [Deployments](https://kubernetes.io/docs/concepts/workloads/controllers/deployment/)
- Official docs: [StatefulSets](https://kubernetes.io/docs/concepts/workloads/controllers/statefulset/)
- Official docs: [DaemonSets](https://kubernetes.io/docs/concepts/workloads/controllers/daemonset/)
- Official docs: [Jobs](https://kubernetes.io/docs/concepts/workloads/controllers/job/)
- Official docs: [CronJobs](https://kubernetes.io/docs/concepts/workloads/controllers/cron-jobs/)
- Official docs: [Init Containers](https://kubernetes.io/docs/concepts/workloads/pods/init-containers/)
- Official docs: [Services](https://kubernetes.io/docs/concepts/services-networking/service/)
- Official docs: [kubectl command reference](https://kubernetes.io/docs/reference/kubectl/)
- Official docs: [Resource metrics pipeline (`kubectl top`)](https://kubernetes.io/docs/tasks/debug/debug-cluster/resource-metrics-pipeline/)
- Related guide: [Architecture](../../architecture/docs/01-architecture.md) · [Health, lifecycle and rollouts](../../lifecycle/docs/05-health-lifecycle-and-rollouts.md) · [Networking](../../networking/docs/06-networking.md) · [Storage](../../storage/docs/09-storage.md)