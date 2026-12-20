# Troubleshooting and Operations

> **Status:** new · **Source:** planned gap + official Kubernetes docs · **Last tested:** — · **Applies to:** Kubernetes (minikube)
> **Files:** `04-kubernetes/operations/config/bad-image-pod.yaml`, `04-kubernetes/operations/config/crashloop-pod.yaml`, `04-kubernetes/operations/config/config-error-pod.yaml`, `04-kubernetes/operations/config/failing-probe-pod.yaml`, `04-kubernetes/operations/config/pending-pod.yaml`, `04-kubernetes/operations/config/mislabel-service.yaml`, `04-kubernetes/operations/scripts/troubleshoot.sh`

## Goal

Diagnose a failing Kubernetes workload methodically instead of guessing, and handle the
day-two operations that keep a cluster healthy: node maintenance, upgrades, backups,
certificate expiry and cleanup. By the end you should be able to read Events and Pod
status to identify the failure layer, use the right diagnostic command for each layer, and
run `cordon`/`drain`, check certificate expiry, and take an etcd snapshot safely.

## Why this matters

Kubernetes failures are layered, and each layer has a different signature. Guessing —
changing random fields, recreating Pods, restarting the cluster — wastes time and often
makes things worse. The reliable approach is to **observe first, form a hypothesis, change
one thing, and verify**:

- A Pod stuck `Pending` is a **scheduling** problem (resources, taints, affinity, PVC).
- A Pod stuck `ContainerCreating` is a **volume/network** problem (CNI, mount).
- `ImagePullBackOff` is an **image/registry** problem (name, tag, credentials, network).
- `CreateContainerConfigError` is a **config** problem (missing ConfigMap/Secret/key).
- `CrashLoopBackOff` is an **application** problem (bad command, missing env, OOM,
  aggressive probe).
- `Running` but `READY 0/1` is a **readiness** problem.
- A Service with no endpoints is a **selector/label** problem.
- DNS or Ingress failures are **networking/L7** problems.

Without a method you thrash. With one, most incidents are a two-command lookup:
`kubectl describe pod` (Events) and `kubectl logs`.

Why not the alternatives?

| Alternative | Problem it creates |
|---|---|
| Recreate the Pod / restart the cluster | Loses evidence (Events, logs), hides the root cause, and the failure returns |
| Change many fields at once | You cannot tell which change fixed it, or which one broke it differently |
| Only read `kubectl get` | The summary column hides the reason; you need `describe` and `logs` |
| Blame Kubernetes first | Most "cluster is broken" reports are app config, images, RBAC or quotas |
| Guess from memory | Probe timings, QoS and eviction rules are subtle; observe the actual object |

## Prerequisites

- A running cluster and `kubectl` with enough rights to `get`, `describe`, `logs` and
  `exec` — see [Installation and cluster lifecycle](../../installation/docs/02-installation-and-cluster-lifecycle.md)
- Read [Workloads and controllers](../../workloads/docs/03-workloads-and-controllers.md),
  [Health, lifecycle and rollouts](../../lifecycle/docs/05-health-lifecycle-and-rollouts.md),
  [Networking](../../networking/docs/06-networking.md) and [Storage](../../storage/docs/09-storage.md) for the layers below
- The deliberate failure manifests in `04-kubernetes/operations/config/` for the
  labs
- `metrics-server` enabled if you want `kubectl top` (`minikube addons enable metrics-server`)

## Core concepts (What + How)

### The troubleshooting layers

Think of a request path as a pipeline. A failure lives in one layer, and each layer has a
distinct observable signature:

```text
1. Object accepted?        -> kubectl apply errors, admission/webhook rejection
2. Scheduled?              -> Pod Pending, FailedScheduling events
3. Image pulled?           -> ImagePullBackOff / ErrImagePull
4. Container started?      -> CreateContainerConfigError, RunContainerError
5. Container staying up?   -> CrashLoopBackOff, OOMKilled, restarts
6. Ready for traffic?      -> READY 0/1, readiness probe failures
7. Service has endpoints?  -> endpoints <none>, selector mismatch
8. DNS resolves?           -> nslookup failures, CoreDNS, ndots
9. Ingress routes?         -> 404/502/503, controller logs
10. Node healthy?          -> Node NotReady, kubelet/CNI/disk pressure
```

Work top-down. The first layer that fails is almost always the root cause; later layers
fail as a consequence.

### The observe-first principle

Before changing anything, collect evidence:

```bash
# 1. What does the cluster think is wrong? Events are the first place to look.
kubectl get events --sort-by=.lastTimestamp | tail -n 30

# 2. What is the object's real state and its Events?
kubectl describe pod <pod>

# 3. What did the application log? Include the crashed previous instance.
kubectl logs <pod> --previous

# 4. What is the raw object? (status, conditions, container states)
kubectl get pod <pod> -o yaml
```

`kubectl describe` ends with an `Events:` block that usually names the problem directly
(`FailedScheduling`, `Failed to pull image`, `Liveness probe failed`, `MountVolume.SetUp
failed`). Read it before guessing.

### Core diagnostic commands

| Command | What it tells you |
|---|---|
| `kubectl get pods -o wide` | Status, node, Pod IP, restarts |
| `kubectl describe pod <pod>` | Full object + Events (the #1 debugging tool) |
| `kubectl logs <pod>` / `--previous` / `-c <container>` / `-f` | Application output; `--previous` for the crashed instance |
| `kubectl get events --sort-by=.lastTimestamp` | Cluster-wide recent warnings |
| `kubectl exec -it <pod> -- sh` | Inspect inside a running container |
| `kubectl get endpoints <svc>` | Whether a Service has ready backends |
| `kubectl get endpointslices` | The modern backing object for Service endpoints |
| `kubectl top pod` / `top node` | Resource usage (needs metrics-server) |
| `kubectl auth can-i <verb> <resource>` | Whether your identity can do an action |
| `kubectl api-resources` / `explain` | API discovery and field schemas |
| `kubectl apply --dry-run=server` | Validate a manifest against the real API |
| `kubectl diff -f <file>` | Preview changes before applying |
| `kubectl wait --for=condition=Ready pod/<pod>` | Block until a condition is met |
| `kubectl debug -it <pod> --image=busybox` | Attach an ephemeral debug container |
| `kubectl port-forward svc/<svc> 8080:80` | Reach a Service from your machine |

### Minikube-specific debugging

Minikube runs the cluster in a container/VM, so some commands go through it:

```bash
minikube status                 # is the cluster running?
minikube logs                   # kubelet/kube-apiserver/container logs
minikube ssh                    # shell into the node
minikube ssh -- sudo journalctl -u kubelet -n 100
minikube service <svc> --url    # get the URL for a NodePort/LoadBalancer Service
minikube tunnel                 # give LoadBalancer Services a reachable IP
minikube addons list            # which add-ons are enabled
```

`minikube logs` is the equivalent of reading control-plane logs on a real cluster; it is
the first place to look when the API server or kubelet itself seems wrong.

### Pod phases and container states (quick reference)

| `kubectl get` STATUS | Layer | Meaning |
|---|---|---|
| `Pending` | Scheduling | Pod accepted but not scheduled, or image/volume not ready |
| `ContainerCreating` | Volume/network | Sandbox created, containers not started yet |
| `ImagePullBackOff` / `ErrImagePull` | Image | Image cannot be pulled |
| `CreateContainerConfigError` | Config | A referenced ConfigMap/Secret/key is missing |
| `RunContainerError` | Runtime | Container failed to start (bad command, etc.) |
| `CrashLoopBackOff` | App | Container starts then exits, repeatedly, with backoff |
| `OOMKilled` | Resources | Container exceeded its memory limit |
| `Running` + `READY 0/1` | Readiness | Container up but not ready for traffic |
| `Completed` / `Succeeded` | Job | Run-to-completion container exited 0 |
| `Evicted` | Node pressure | kubelet evicted the Pod (memory/disk/PID pressure) |
| `Terminating` (stuck) | Finalizers/node | Deletion blocked by a finalizer or an unresponsive node |

### Day-two operations

- **`cordon`** marks a node unschedulable (no new Pods); existing Pods stay.
- **`drain`** cordons and then evicts existing Pods (respecting `--ignore-daemonsets`,
  `--delete-emptydir-data`, and PodDisruptionBudgets) so you can maintenance the node.
- **`uncordon`** reverses `cordon`.
- **Rollout restart** re-creates Pods to pick up config changes.
- **Node upgrades** move a cluster to a new Kubernetes version, respecting version skew.
- **etcd backup/restore** is the cluster's disaster-recovery mechanism.
- **Certificate expiry** is a common cause of a "sudden" cluster outage on kubeadm
  clusters.

## Steps

### 0. Triage with the read-only script

Before touching anything, get a cluster-wide picture. The script is read-only and never
changes state.

```bash
chmod +x 04-kubernetes/operations/scripts/troubleshoot.sh
./04-kubernetes/operations/scripts/troubleshoot.sh            # all namespaces
./04-kubernetes/operations/scripts/troubleshoot.sh default    # one namespace
```

**What:** prints context, nodes, non-Running Pods, high-restart Pods and recent Warning
events.
**Why:** a fast, repeatable first look that does not risk the cluster.
**How:** it runs `kubectl get`/`events` queries and summarises the output.

### 1. ImagePullBackOff (bad image)

Apply `bad-image-pod.yaml`, which references a tag that does not exist.

```bash
kubectl apply -f 04-kubernetes/operations/config/bad-image-pod.yaml
kubectl get pod bad-image -w
# Ctrl+C once it shows ImagePullBackOff.

kubectl describe pod bad-image | grep -A3 -i "failed\|pull"
```

**What:** an image tag that does not exist in the registry.
**Why:** `ImagePullBackOff`/`ErrImagePull` is the most common "my Pod won't start" and is
almost always a name/tag/credential/network problem.
**How:** the kubelet fails to pull and reports the registry error in Events.

Diagnose the exact cause from the event message:

```bash
kubectl get pod bad-image -o jsonpath='{.status.containerStatuses[0].state.waiting.message}'; echo
```

Fix by correcting the image, then observe recovery:

```bash
kubectl set image pod/bad-image app=nginx:1.27   # bare Pod: patch the image
# If the Pod is managed by a Deployment, update the Deployment image instead.
kubectl get pod bad-image
```

Clean up:

```bash
kubectl delete pod bad-image
```

### 2. CrashLoopBackOff (application error)

Apply `crashloop-pod.yaml`, whose command prints an error and exits non-zero.

```bash
kubectl apply -f 04-kubernetes/operations/config/crashloop-pod.yaml
kubectl get pod crashloop -w
# Ctrl+C once RESTARTS climbs and STATUS is CrashLoopBackOff.

# The crashed instance's logs are the key evidence:
kubectl logs crashloop --previous
```

**What:** a container that starts then exits 1.
**Why:** `CrashLoopBackOff` means "the app itself is failing", not Kubernetes. The
previous instance's logs usually contain the real error.
**How:** the kubelet restarts with exponential backoff (10s, 20s, 40s, ... up to 5 min).

Because `command` is immutable on a running Pod, the fix is to delete and recreate with a
corrected command:

```bash
kubectl delete pod crashloop
kubectl apply -f - <<'EOF'
apiVersion: v1
kind: Pod
metadata:
  name: crashloop
spec:
  containers:
  - name: app
    image: busybox:1.36
    command: ["sh", "-c", "echo 'starting'; exec sleep 3600"]
  restartPolicy: Always
EOF
kubectl get pod crashloop
```

### 3. CreateContainerConfigError (missing ConfigMap/Secret)

Apply `config-error-pod.yaml`, which references a ConfigMap and a Secret that do not
exist.

```bash
kubectl apply -f 04-kubernetes/operations/config/config-error-pod.yaml
kubectl get pod config-error
# STATUS: CreateContainerConfigError

kubectl describe pod config-error | grep -i "missing\|configmap\|secret"
```

**What:** a Pod referencing a ConfigMap/Secret (or key) that does not exist.
**Why:** this is distinct from CrashLoopBackOff — the container never starts because the
kubelet cannot resolve its config.
**How:** the kubelet reports the missing object/key in Events and keeps the container in
`CreateContainerConfigError`.

Create the missing objects and watch it start (this time they exist):

```bash
kubectl create configmap missing-config --from-literal=greeting=hello
kubectl create secret generic missing-secret --from-literal=token=abc123
kubectl delete pod config-error   # force re-resolution
kubectl apply -f 04-kubernetes/operations/config/config-error-pod.yaml
kubectl get pod config-error
```

Clean up:

```bash
kubectl delete pod config-error
kubectl delete configmap missing-config
kubectl delete secret missing-secret
```

### 4. Failing probes (liveness/readiness)

Apply `failing-probe-pod.yaml`. nginx serves `/` but returns `404` for `/healthz`, so both
probes fail.

```bash
kubectl apply -f 04-kubernetes/operations/config/failing-probe-pod.yaml
kubectl get pod failing-probe -w
# Ctrl+C once RESTARTS climbs.

kubectl describe pod failing-probe | grep -i "probe\|unhealthy"
```

**What:** probes pointed at a path that returns 404.
**Why:** a probe failure that is unrelated to real health causes restart storms or
permanent `NotReady`. This is the top cause of "healthy app, broken Pod".
**How:** the kubelet marks the probe failed and (for liveness) restarts the container.

Probes are mutable, so you can fix them in place with `kubectl patch` (or recreate the
Pod):

```bash
kubectl patch pod failing-probe --type=json -p='[
  {"op":"replace","path":"/spec/containers/0/livenessProbe/httpGet/path","value":"/"},
  {"op":"replace","path":"/spec/containers/0/readinessProbe/httpGet/path","value":"/"}
]'
kubectl get pod failing-probe
```

Clean up:

```bash
kubectl delete pod failing-probe
```

### 5. Pending / unschedulable

Apply `pending-pod.yaml`, which requests 100 CPUs — more than any node has.

```bash
kubectl apply -f 04-kubernetes/operations/config/pending-pod.yaml
kubectl get pod pending
# STATUS: Pending, NODE: <none>

kubectl describe pod pending | grep -i "failedscheduling\|insufficient\|warning"
```

**What:** a resource request no node can satisfy.
**Why:** `Pending` with `NODE <none>` is a scheduling failure; the Events name the reason
(insufficient cpu/memory, taints, affinity, unbound PVC).
**How:** the scheduler cannot find a node and emits `FailedScheduling`.

Lower the request so it fits, and watch it schedule:

```bash
kubectl delete pod pending
kubectl apply -f - <<'EOF'
apiVersion: v1
kind: Pod
metadata:
  name: pending
spec:
  containers:
  - name: app
    image: nginx:1.27
    resources:
      requests:
        cpu: 100m
        memory: 128Mi
EOF
kubectl get pod pending -o wide
```

Clean up:

```bash
kubectl delete pod pending
```

### 6. Service with no endpoints (selector mismatch)

Apply `mislabel-service.yaml`. The Deployment Pods are labelled `app=demo-web` but the
Service selects `app=demo-web-v2`.

```bash
kubectl apply -f 04-kubernetes/operations/config/mislabel-service.yaml
kubectl get pods -l app=demo-web          # Pods are Running and Ready
kubectl get endpoints mislabel-web
# ENDPOINTS: <none>  -- the Service selects the wrong label.

kubectl get svc mislabel-web -o jsonpath='{.spec.selector}'; echo
kubectl get pods -l app=demo-web --show-labels
```

**What:** a Service selector that does not match any Pod labels.
**Why:** a Service with no endpoints returns connection refused/timeout even though the
Pods are healthy. Label mismatch is the most common cause.
**How:** the endpoint controller finds no matching Ready Pods, so EndpointSlices are empty.

Fix the selector to match the real labels:

```bash
kubectl patch svc mislabel-web --type=merge -p '{"spec":{"selector":{"app":"demo-web"}}}'
kubectl get endpoints mislabel-web
# ENDPOINTS now lists the two Pod IPs.
```

Verify traffic flows through the Service:

```bash
kubectl run curl --image=curlimages/curl:8.10.1 --rm -it --restart=Never -- \
  curl -sS -o /dev/null -w '%{http_code}\n' http://mislabel-web
```

Clean up:

```bash
kubectl delete -f 04-kubernetes/operations/config/mislabel-service.yaml
kubectl delete pod curl --ignore-not-found
```

### 7. DNS resolution failure

DNS problems usually show as name-resolution errors inside a Pod. Test from a debug Pod:

```bash
kubectl run dnstest --image=busybox:1.28 --rm -it --restart=Never -- \
  nslookup kubernetes.default.svc.cluster.local

# If it fails, check CoreDNS:
kubectl get pods -n kube-system -l k8s-app=kube-dns
kubectl logs -n kube-system -l k8s-app=kube-dns --tail=30
kubectl get configmap coredns -n kube-system -o yaml
```

**What:** a Pod cannot resolve a Service name.
**Why:** DNS failures look like "the service is down" but are usually CoreDNS, search
domain/`ndots`, or an egress NetworkPolicy blocking port 53.
**How:** the Pod's resolver queries the `kube-dns` Service; if that path is broken,
lookups time out.

Common fixes: use the FQDN (`svc.namespace.svc.cluster.local`) or a trailing dot for
external names; ensure CoreDNS Pods are Ready; allow DNS egress if a default-deny
NetworkPolicy is active (see [Networking](../../networking/docs/06-networking.md)).

### 8. Ingress 404 / 502 / 503

Ingress failures map to specific causes. Use the status code to narrow the layer:

| Status | Meaning | Where to look |
|---|---|---|
| 404 | No matching host/path rule, or wrong `ingressClassName` | `kubectl describe ingress`, controller logs |
| 502 | Controller reached the backend but the backend errored/refused | backend Pod logs, `targetPort` |
| 503 | No ready endpoints behind the backend Service | `kubectl get endpoints <svc>` |

```bash
kubectl get ingress
kubectl describe ingress <name>
kubectl -n ingress-nginx logs deploy/ingress-nginx-controller --tail=30
kubectl get endpoints <backend-svc>
```

See [Ingress, TLS and Gateway API](../../ingress/docs/08-ingress-tls-gateway.md) for the full setup and
fixes.

### 9. Node NotReady

If a node is `NotReady`, Pods on it may be evicted or stuck.

```bash
kubectl get nodes -o wide
kubectl describe node <node> | grep -A10 -i "conditions\|pressure"
minikube logs | tail -50
```

**What:** the node stopped reporting healthy to the control plane.
**Why:** `NotReady` causes evictions and scheduling failures cluster-wide; the cause is
usually kubelet, CNI, disk/memory/PID pressure, or the runtime.
**How:** the node controller marks the node `NotReady` after a heartbeat timeout.

Check pressure conditions and, on Minikube, the node logs:

```bash
kubectl describe node <node> | grep -i "MemoryPressure\|DiskPressure\|PIDPressure"
minikube ssh -- df -h
```

### 10. Node maintenance: cordon and drain

Practice the safe maintenance workflow on the Minikube node (it is single-node, so
`drain` will evict workloads — use `--ignore-daemonsets` and expect Pods to reschedule or
go Pending).

```bash
# Mark the node unschedulable (existing Pods stay):
kubectl cordon <node>
kubectl get nodes

# Evict workloads so you can maintain the node (dry run first):
kubectl drain <node> --ignore-daemonsets --delete-emptydir-data --dry-run=client
# Then for real (on a multi-node cluster; on single-node Minikube this evicts everything):
# kubectl drain <node> --ignore-daemonsets --delete-emptydir-data

# Reverse:
kubectl uncordon <node>
```

**What:** `cordon`/`drain`/`uncordon` control whether new/existing Pods land on a node.
**Why:** this is how you take a node out for maintenance without losing workloads
unexpectedly. `drain` respects PodDisruptionBudgets so you do not violate availability
guarantees.
**How:** `cordon` sets the node unschedulable; `drain` cordons then evicts Pods (except
DaemonSets and, with the flag, emptyDir-backed Pods).

> **Caution:** on a single-node Minikube cluster, `drain` evicts every non-DaemonSet Pod
> and they have nowhere else to go, so they stay `Pending`. Use `--dry-run=client` to
> preview, and avoid a real `drain` on single-node labs unless you intend to empty it.

### 11. Certificate expiry (kubeadm clusters)

A common "sudden" outage on kubeadm clusters is expired client certificates. Check before
it happens:

```bash
# On a control-plane node:
kubeadm certs check-expiration
sudo openssl x509 -in /etc/kubernetes/pki/ca.crt -noout -enddate
```

**What:** kubeadm issues certificates with a one-year lifetime by default.
**Why:** when they expire, `kubectl` and control-plane components stop trusting each
other and the cluster appears broken.
**How:** renew with `kubeadm certs renew all`, then restart the control-plane pods
(static Pods restart automatically) and regenerate kubeconfig.

Managed clusters (EKS/GKE/AKS) handle control-plane certificates for you, but worker-node
and workload certificates (e.g. ServiceAccount signing keys, Ingress TLS) still need
attention. See [RBAC, Service Accounts and certificates](../../rbac/docs/10-rbac-service-accounts-certificates.md).

### 12. etcd backup and restore (concept + safe commands)

etcd holds all cluster state. Back it up before upgrades and on a schedule.

```bash
# Snapshot (run on a control-plane node, with etcd auth/peer TLS configured):
ETCDCTL_API=3 etcdctl snapshot save /backup/etcd-$(date +%F).db \
  --endpoints=https://127.0.0.1:2379 \
  --cacert=/etc/kubernetes/pki/etcd/ca.crt \
  --cert=/etc/kubernetes/pki/etcd/peer.crt \
  --key=/etc/kubernetes/pki/etcd/peer.key

# Verify the snapshot:
ETCDCTL_API=3 etcdctl snapshot status /backup/etcd-<date>.db --write-table
```

**What:** a point-in-time copy of the cluster's desired state.
**Why:** worker nodes are disposable; etcd is not. Losing etcd without a backup means
recreating the cluster's objects.
**How:** `etcdctl snapshot save` produces a consistent snapshot.

> **Caution:** restoring is disruptive. A restore requires stopping the API server (and
> often etcd) and replacing the data directory; it is not a live operation. Test restores
> in a lab, keep multiple snapshots, and prefer a tool like Velero for application-level
> backup/restore across namespaces and persistent volumes.

For cluster-wide backup including persistent volumes and namespace objects, Velero is the
common choice; it snapshots to object storage and can restore into the same or a new
cluster.

### 13. Cleanup

```bash
kubectl delete pod bad-image crashloop config-error failing-probe pending --ignore-not-found
kubectl delete configmap missing-config --ignore-not-found
kubectl delete secret missing-secret --ignore-not-found
kubectl delete deployment mislabel-web --ignore-not-found
kubectl delete service mislabel-web --ignore-not-found
kubectl get pods,deployments,services
```

## Skeptical Q&A

**Q1. Why should I read Events before changing anything?**
Events are the cluster's own diagnosis: they name the failing layer (`FailedScheduling`,
`Failed to pull image`, `Liveness probe failed`, `MountVolume.SetUp failed`). Changing
fields before reading them is guessing, and guessing destroys the evidence you need if
the guess is wrong.

**Q2. What is the difference between `kubectl get` and `kubectl describe`?**
`get` is a summary (status, node, IP, restarts). `describe` shows the full object plus
the Events block, which is where the actual error messages live. Use `get` to triage,
`describe` to diagnose.

**Q3. My Pod is `CrashLoopBackOff`. Is that a Kubernetes problem?**
Almost never. `CrashLoopBackOff` means the container starts and exits non-zero. The fix
is in the application: bad command, missing environment variable, a dependency that is
down, an OOM, or an overly aggressive liveness probe. `kubectl logs <pod> --previous`
usually shows the real error.

**Q4. Why does `kubectl logs` show nothing for a crashing container?**
The current instance may not have produced output yet, or the log rotated. Use
`--previous` to read the last (crashed) instance, `-c <container>` for a specific
container in a multi-container Pod, and `-f` to follow. If even `--previous` is empty, the
container is failing before it logs (e.g. a bad command or image entrypoint).

**Q5. What is the difference between `ImagePullBackOff` and `ErrImagePull`?**
Both mean the image could not be pulled. `ErrImagePull` is the first attempt failing;
`ImagePullBackOff` is the kubelet waiting (backing off) before retrying. The cause is the
same: wrong name/tag, no registry access, missing pull secret, or no network route.

**Q6. A Service has healthy Pods but no endpoints. Why?**
The Service selector does not match the Pod labels, the Pods are not Ready (readiness
probe failing), or they are in another namespace. `kubectl get endpoints <svc>` showing
`<none>` with Running Pods is the classic selector mismatch.

**Q7. Why did adding a liveness probe make my healthy app crash-loop?**
Because the probe fails for a reason unrelated to liveness — a 404 on a health path that
does not exist, a dependency that is briefly down, or a port the app is not listening on
yet. Liveness failures restart the container, so a bad probe turns a working app into a
CrashLoopBackOff. Point liveness at a cheap endpoint that reflects true liveness, and use
readiness (not liveness) for dependency awareness.

**Q8. When should I use `kubectl debug` instead of `kubectl exec`?**
When the container has no shell (distroless, scratch), is crashing too fast to exec into,
or you need a different toolset. `kubectl debug -it <pod> --image=busybox --target=<container>`
attaches an ephemeral container sharing the Pod's namespaces, so you can inspect the
filesystem and network without modifying the Pod.

**Q9. What does `drain` actually do, and why does it respect PodDisruptionBudgets?**
`drain` cordons the node and evicts its Pods so you can maintain it. It skips DaemonSet
Pods (they cannot be "evicted" meaningfully) and refuses to evict Pods that would violate
a PodDisruptionBudget, so automated maintenance does not take your service below its
availability guarantee. Use `--dry-run=client` to preview before a real drain.

**Q10. Why do I need to back up etcd if Kubernetes is self-healing?**
Self-healing recreates Pods and ReplicaSets, but it does not restore your *intent*. If
etcd is lost, all Deployments, Services, Secrets, RBAC and ConfigMaps are gone; the
controllers have nothing to reconcile toward. etcd is the source of truth, so snapshot it
before upgrades and on a schedule.

**Q11. My cluster suddenly stopped accepting `kubectl` connections. What should I check
first?**
On a kubeadm cluster, check certificate expiry (`kubeadm certs check-expiration`) — expired
client certs are a common cause. Then check the API server and etcd health, disk space on
the control plane, and `minikube logs`/control-plane logs. "Sudden" auth failures are
often expiry, not a config change.

**Q12. When is it right to recreate a Pod instead of debugging it?**
When the Pod is stateless and disposable and you only need it running again (e.g. after a
known config fix), recreating is fine. But if you do not know the cause, recreating
destroys the Events and logs that explain it. Debug first (`describe`, `logs`), then
recreate if the fix is "start over".

## Verify

```bash
# No leftover lab workloads
kubectl get pods,deployments,services,configmaps,secrets

# The triage script runs clean
./04-kubernetes/operations/scripts/troubleshoot.sh

# Core diagnostics work
kubectl get events --sort-by=.lastTimestamp | tail -n 10
kubectl auth can-i get pods
kubectl api-resources | head -5

# On a kubeadm cluster, certificates are not expired
# kubeadm certs check-expiration
```

Expected result: lab Pods and objects are gone, `troubleshoot.sh` reports no unexpected
non-Running Pods or Warning events, and the diagnostic commands return without errors. On
a kubeadm cluster, `kubeadm certs check-expiration` shows certificates with remaining
validity.

## Troubleshooting

| Symptom | Likely cause | Diagnose | Fix |
|---|---|---|---|
| Pod `Pending`, `NODE <none>` | Unschedulable: insufficient resources, taints, affinity, unbound PVC | `kubectl describe pod` → `FailedScheduling` | Lower requests, add tolerations/affinity, or bind the PVC |
| `ImagePullBackOff` | Wrong name/tag, no registry access, missing pull secret | `kubectl describe pod` pull event; `jsonpath` waiting message | Correct the image; add `imagePullSecrets`; check network |
| `CreateContainerConfigError` | Missing ConfigMap/Secret/key | `kubectl describe pod` names the missing object | Create the object/key in the same namespace, or mark optional |
| `CrashLoopBackOff` | App exits non-zero (bad command, missing env, OOM, probe) | `kubectl logs <pod> --previous` | Fix the app; raise memory limit; fix the probe |
| `Running` but `READY 0/1` | Readiness probe failing | `kubectl describe pod` readiness events; app logs | Fix the readiness condition; investigate live (no restart) |
| `OOMKilled` | Container exceeded its memory limit | `kubectl describe pod` last state; `kubectl top pod` | Raise the memory limit/requests; fix the leak |
| Service `<none>` endpoints | Selector/label mismatch or Pods not Ready | `kubectl get endpoints <svc>`; compare labels | Fix the selector or readiness |
| DNS resolution fails | CoreDNS down, wrong search domain/`ndots`, egress blocked | `nslookup` from a Pod; CoreDNS logs/configmap | Use FQDN; fix CoreDNS; allow port 53 egress |
| Ingress 404/502/503 | No matching rule / backend error / no endpoints | `kubectl describe ingress`; controller logs; endpoints | Fix host/path, `targetPort`, or backend readiness |
| Node `NotReady` | kubelet/CNI down, disk/memory/PID pressure | `kubectl describe node`; `minikube logs` | Free resources; fix CNI/kubelet; restart the node |
| `kubectl` auth suddenly fails | Expired certificates (kubeadm) | `kubeadm certs check-expiration` | `kubeadm certs renew all`; restart control plane |
| `drain` leaves Pods `Pending` | Single-node cluster, nowhere to reschedule | `kubectl get pods -o wide` | Use `--dry-run=client`; avoid real drain on single-node labs |
| Stuck `Terminating` Pod | Finalizer or unresponsive node | `kubectl describe pod`; check finalizers | Remove the finalizer (carefully) or fix the node |

## Check yourself

1. **What is the first command you run when a Pod is failing?**
   `kubectl describe pod <pod>` — read the Events block, which names the failing layer.

2. **What is the difference between `ImagePullBackOff` and `CrashLoopBackOff`?**
   `ImagePullBackOff` means the image could not be pulled (the container never started);
   `CrashLoopBackOff` means the container started and exited repeatedly.

3. **A Service has Ready Pods but `<none>` endpoints. What is wrong?**
   The Service selector does not match the Pod labels (or the Pods are in another
   namespace).

4. **Which command shows the logs of a container that already crashed?**
   `kubectl logs <pod> --previous`.

5. **Why should a liveness probe not check a downstream dependency?**
   Because when the dependency is down, every Pod restarts in a loop, worsening the
   outage. Use readiness for dependency awareness.

6. **What does `kubectl drain` do that `cordon` does not?**
   `drain` also evicts existing Pods (respecting PodDisruptionBudgets and skipping
   DaemonSets), so you can maintain the node; `cordon` only blocks new scheduling.

7. **Why back up etcd?**
   etcd holds all cluster state (the source of truth). Self-healing recreates Pods but
   cannot restore your intent if etcd is lost.

8. **What is a common cause of a sudden `kubectl` auth failure on a kubeadm cluster?**
   Expired client certificates; check with `kubeadm certs check-expiration`.

## References

- Official docs: [Troubleshooting](https://kubernetes.io/docs/tasks/debug/)
- Official docs: [Debug a running Pod](https://kubernetes.io/docs/tasks/debug/debug-application/)
- Official docs: [Debug Services, Endpoints and Ingress](https://kubernetes.io/docs/tasks/debug/debug-cluster/)
- Official docs: [kubectl command reference](https://kubernetes.io/docs/reference/kubectl/)
- Official docs: [Node maintenance (cordon/drain)](https://kubernetes.io/docs/tasks/administer-cluster/safely-drain-node/)
- Official docs: [Managing certificates (kubeadm)](https://kubernetes.io/docs/tasks/administer-cluster/kubeadm/kubeadm-certs/)
- Official docs: [Backing up etcd](https://kubernetes.io/docs/tasks/administer-cluster/configure-upgrade-cluster/#backing-up-etcd-data)
- Official docs: [Configuring kubelet behavior / eviction](https://kubernetes.io/docs/tasks/administer-cluster/node-resource-pressure/)
- Velero: [Documentation](https://velero.io/docs/)
- Related guide: [Workloads and controllers](../../workloads/docs/03-workloads-and-controllers.md) · [Health, lifecycle and rollouts](../../lifecycle/docs/05-health-lifecycle-and-rollouts.md) · [Networking](../../networking/docs/06-networking.md) · [Storage](../../storage/docs/09-storage.md) · [Helm and Kustomize](../../helm/docs/12-helm-and-kustomize.md)