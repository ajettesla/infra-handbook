# Health, Lifecycle and Rollouts

> **Status:** new · **Source:** Google Docs — "K8 guide" + repo ajettesla/k8 (`Volumes/initial_deployment.yaml` livenessProbe example) · **Last tested:** — · **Applies to:** Kubernetes (minikube)
> **Files:** `04-kubernetes/lifecycle/config/probes-pod.yaml`, `04-kubernetes/lifecycle/config/probes-mixed-pod.yaml`, `04-kubernetes/lifecycle/config/lifecycle-hooks-pod.yaml`, `04-kubernetes/lifecycle/config/graceful-shutdown-pod.yaml`, `04-kubernetes/lifecycle/config/broken-probe-pod.yaml`, `04-kubernetes/lifecycle/config/rollout-deployment.yaml`

## Goal

Understand how Kubernetes decides whether your application is healthy and how it
safely starts, stops and updates it. By the end you should be able to choose and tune
the three probes (`startupProbe`, `readinessProbe`, `livenessProbe`), explain exactly
what happens during a Pod termination, implement graceful shutdown, and run a zero-
downtime rollout with `kubectl rollout`.

## Why this matters

A running container is not the same as a working application. Without health checking:

- A process that is deadlocked, out of memory, or stuck waiting on a dependency keeps
  running and keeps receiving Service traffic, so users get errors while Kubernetes
  reports `Running`.
- A Pod that is still booting (loading a model, running migrations, warming a cache) is
  sent traffic before it can serve it, producing 502/503s at startup and after every
  rollout.
- A crash-looping container is restarted forever with no backoff signal to the operator
  beyond a rising `RESTARTS` column.
- On shutdown, the process is killed mid-request: in-flight HTTP calls are dropped,
  messages are lost, and clients see connection resets.

Without a rollout strategy, `kubectl apply` of a new image can take everything down at
once, or leave you with no way back when the new version is bad.

Why not the alternatives?

| Alternative | Problem it creates |
|---|---|
| "The app is fine if the process is running" | Processes deadlock, exhaust memory, and lose dependencies while still `Running` |
| Only a liveness probe, no readiness | Traffic is sent to Pods that are not ready to serve |
| Only a readiness probe, no liveness | Deadlocked Pods are never restarted |
| `docker restart` / manual restarts | Not declarative, no backoff, no orchestration, lost on node failure |
| Killing and recreating Pods for every update | Downtime; no gradual rollout, no rollback |
| Blue-green for every change | Doubles capacity cost for changes that could roll incrementally |

Probes and lifecycle hooks are how Kubernetes closes the loop between "the container is
up" and "the application is serving traffic correctly".

## Prerequisites

- A running cluster and `kubectl` — see [Installation and cluster lifecycle](../../installation/docs/02-installation-and-cluster-lifecycle.md)
- Read [Workloads and controllers](../../workloads/docs/03-workloads-and-controllers.md) for Pods and Deployments
- Read [ConfigMaps and Secrets](../../configuration/docs/04-configmaps-and-secrets.md) — config changes often drive rollouts
- Run commands from the repository root so the `04-kubernetes/<topic>/config/...` paths resolve

## Core concepts (What + How)

### Who does the health checking: the kubelet

Probes are executed by the **kubelet** on the node where the Pod runs, not by the API
server and not by the Service. The kubelet calls a handler (HTTP, TCP, exec, gRPC) on a
schedule, observes pass/fail, and reports the result through the Pod's `status` and
Events. Two different consumers act on the result:

- The **endpoint controller** uses readiness to add/remove the Pod from Service
  EndpointSlices (traffic routing).
- The **kubelet** itself uses liveness to restart the container, and startup to delay
  the other probes.

This is why a probe problem can make a Pod `NotReady` (no traffic) without restarting
it, or restart it (liveness) while it never receives traffic.

### The three probes and what each one controls

| Probe | Question it answers | On failure | Affects traffic? | Restarts container? |
|---|---|---|---|---|
| `startupProbe` | "Has the app finished booting?" | Keeps retrying; while it fails, liveness/readiness are **disabled** | Indirectly (gates the others) | No |
| `readinessProbe` | "Can this Pod serve requests right now?" | Pod is marked `NotReady`, removed from Service endpoints | **Yes** | No |
| `livenessProbe` | "Is this container alive or deadlocked?" | kubelet restarts the container | No (restart implies a brief gap) | **Yes** |

The order of evaluation matters:

1. If a `startupProbe` is defined, `readinessProbe` and `livenessProbe` do not run until
   the startup probe succeeds once.
2. After startup succeeds, `readinessProbe` controls Service membership.
3. `livenessProbe` runs continuously and restarts the container on repeated failure.

**Why a separate startup probe?** Before `startupProbe` existed, slow-starting apps had
to use a large `initialDelaySeconds` on the liveness probe (guessing the worst-case boot
time) or a very high `failureThreshold`. A startup probe lets you say "give me up to N
attempts of P seconds to boot" precisely, and once it passes, normal liveness takes over
with tight settings.

### Probe handlers

Every probe uses one handler to decide pass/fail:

| Handler | How it checks | Pass condition | Typical use |
|---|---|---|---|
| `httpGet` | Sends an HTTP request to `path:port` | Response code `2xx` or `3xx` | HTTP services with a `/healthz` endpoint |
| `tcpSocket` | Opens a TCP connection to `port` | Connection succeeds | Anything listening on a port (DB, Redis) |
| `exec` | Runs a command inside the container | Exit code `0` | Custom checks (file exists, CLI responds) |
| `grpc` | Sends a gRPC health-check | `SERVING` | gRPC services |

`httpGet` is the most common. A dedicated `/healthz` (or `/readyz`, `/livez`) endpoint
should be cheap and must not depend on slow downstream calls for a liveness check — see
the Q&A below.

### Probe timing parameters

| Field | Default | Meaning |
|---|---|---|
| `initialDelaySeconds` | `0` | Wait this long after container start before the first probe |
| `periodSeconds` | `10` | How often to run the probe |
| `timeoutSeconds` | `1` | Kill the probe if it has not returned in this time (counts as failure) |
| `successThreshold` | `1` (must be `1` for liveness/startup) | Consecutive successes needed to flip to healthy |
| `failureThreshold` | `3` | Consecutive failures before the probe is considered failed |

Two derived numbers you should be able to compute:

- **Time to restart after a liveness failure** ≈ `initialDelaySeconds +
  (failureThreshold × periodSeconds)`. With defaults that is `0 + 3×10 = 30s` after the
  container starts, plus the CrashLoop backoff between restarts.
- **Time to remove from traffic after a readiness failure** ≈
  `failureThreshold × periodSeconds`. With defaults that is up to 30s.

### Container lifecycle hooks

Hooks let you run code at two points in a container's life:

| Hook | When it runs | Common use |
|---|---|---|
| `postStart` | Immediately after the container is created (runs in parallel with the entrypoint) | Warm-up, registration, writing a startup marker |
| `preStop` | Before the container is terminated, before `SIGTERM` | Drain, deregister, sleep to let endpoint removal propagate |

Like probes, hooks use `exec`, and (as of recent Kubernetes) can also use `sleep` and
`httpGet`. A `postStart` hook that fails causes the container to be restarted. A
`preStop` hook that fails does **not** block termination — the container is killed
anyway.

### The termination sequence

When a Pod is deleted, evicted, or scaled down by a rollout, Kubernetes runs this
sequence. Getting it right is the difference between a clean shutdown and dropped
requests:

```text
1. Termination requested (kubectl delete, eviction, rollout scale-down)
        |
2. API server sets deletionTimestamp; Pod phase becomes "Terminating"
        |
3. Endpoint controller removes the Pod IP from Service EndpointSlices
   (asynchronous — can lag behind by a moment)
        |
4. kubelet runs the preStop hook (if defined)
        |
5. kubelet sends SIGTERM to the container's main process (PID 1)
        |
6. Application handles SIGTERM: stop accepting, drain in-flight work, flush, exit
        |
7a. Process exits before terminationGracePeriodSeconds -> clean stop
7b. terminationGracePeriodSeconds elapses and the process is still running
        -> kubelet sends SIGKILL (force kill)
```

Key facts:

- **`terminationGracePeriodSeconds`** (default `30`) is the total budget for steps 4-7.
  The `preStop` hook time counts against it. A 45-second `preStop` sleep with a 30-second
  grace period means the container is `SIGKILL`ed before it ever sees `SIGTERM`.
- **The default signal is `SIGTERM`**, not `SIGKILL`. `SIGKILL` is only the fallback
  after the grace period. A process that ignores `SIGTERM` is force-killed.
- **PID 1 must handle signals.** Many shell wrappers and init systems do not forward
  signals, so `SIGTERM` never reaches the app. Use an `ENTRYPOINT` in exec form, or a
  proper init (e.g. `tini`), so signals reach the application.
- **Endpoint removal is not instantaneous.** There is a window where the Pod is
  terminating but kube-proxy on some nodes has not yet stopped sending it traffic. This
  is the canonical reason for a short `preStop` sleep.

### Why a `preStop` sleep helps

Without a sleep, the app can start shutting down (step 5) before every node's kube-proxy
has observed the endpoint removal (step 3). Requests routed during that gap are dropped.
A `preStop` hook that sleeps a few seconds keeps the Pod alive long enough for the
removal to propagate, then exits cleanly. It is a race-condition fix, not a delay for its
own sake.

### Pod status: phase, conditions and container states

`kubectl get pods` shows a single `STATUS` column that is really a summary. The
underlying objects are richer:

- **`status.phase`** — one of `Pending`, `Running`, `Succeeded`, `Failed`, `Unknown`.
  This is coarse. A `Running` Pod can still have a non-ready container.
- **`status.conditions`** — `PodScheduled`, `Initialized`, `ContainersReady`,
  `Ready`. `Ready` is what gates Service endpoints.
- **Container states** — each container is `Waiting`, `Running`, or `Terminated`, with a
  `reason` such as `ImagePullBackOff`, `CrashLoopBackOff`, `CreateContainerConfigError`,
  `OOMKilled`, `Completed`, or `Error`.

The `STATUS` string in `kubectl get` is derived from these (e.g. a `Waiting` container
with reason `CrashLoopBackOff` shows as `CrashLoopBackOff`). Read `kubectl describe pod`
to see the real state and the Events.

### Rollout strategies

A Deployment's `spec.strategy` decides how a new version replaces the old one.

| Strategy | Behaviour | Downtime | When to use |
|---|---|---|---|
| `RollingUpdate` (default) | Gradually scales up new ReplicaSet and scales down old | None, if tuned | Most stateless services |
| `Recreate` | Kills all old Pods, then creates new ones | Yes | Workloads that cannot run two versions (e.g. a `ReadWriteOnce` volume, single-writer apps) |

`RollingUpdate` is controlled by two fields (each a number or percentage, default `25%`):

- **`maxUnavailable`** — how many Pods can be unavailable during the rollout. Higher =
  faster rollout, less capacity safety.
- **`maxSurge`** — how many extra Pods can be created above the desired count. Higher =
  faster rollout, more resource headroom needed.

Example: `replicas: 4`, `maxUnavailable: 0`, `maxSurge: 1` means the rollout never drops
below 4 ready Pods and creates at most 1 extra at a time (5 at peak). It is the safest
setting and the one used in `rollout-deployment.yaml`.

Supporting fields:

- **`minReadySeconds`** — wait this long after a Pod is Ready before counting it as
  available (avoids counting a Pod that is Ready but about to crash).
- **`progressDeadlineSeconds`** — if no progress in this window (default `600`), the
  rollout is marked `Progressing=False` with reason `ProgressDeadlineExceeded`.
- **`revisionHistoryLimit`** — how many old ReplicaSets to keep for rollback (default
  `10`). Set to `0` to disable rollback history.

### Rollout commands

```bash
kubectl rollout status deployment/<name>   # block until the rollout completes
kubectl rollout history deployment/<name>  # list revisions
kubectl rollout undo deployment/<name>     # roll back to the previous revision
kubectl rollout undo deployment/<name> --to-revision=<n>
kubectl rollout restart deployment/<name>  # trigger a new rollout without changing the spec
```

Each change to the Pod template (image, env, ConfigMap checksum annotation, labels)
creates a **new ReplicaSet** and a new revision. `rollout restart` works by adding a
`kubectl.kubernetes.io/restartedAt` annotation to the template, which is a template
change, so it produces a new ReplicaSet. This is the standard way to make Pods pick up a
changed ConfigMap or Secret that is consumed as environment variables.

### Blue-green and canary (concepts)

- **Blue-green** — run two complete environments (old "blue" and new "green"), then
  switch the Service selector (or Ingress/Gateway route) from one to the other
  instantaneously. Instant cutover and instant rollback, but you pay for 2x capacity and
  both versions must be able to share stateful resources.
- **Canary** — send a small fraction of traffic to the new version, watch error rates and
  latency, then gradually increase. Implemented with multiple Deployments behind one
  Service weighted by an Ingress/Gateway `weight`, or a service mesh. Catches bad
  releases with limited blast radius, but needs observability and traffic-splitting
  tooling.

Kubernetes alone does not include weighted traffic splitting; you get it from an Ingress
controller annotation (e.g. NGINX `canary-weight`), Gateway API `HTTPRoute` weights, or a
mesh. See [Ingress, TLS and Gateway API](../../ingress/docs/08-ingress-tls-gateway.md).

## Steps

### 1. See why health checking matters

Deploy a Pod with **no** probe and watch Kubernetes keep sending it traffic even when the
application inside is broken.

```bash
kubectl apply -f - <<'EOF'
apiVersion: v1
kind: Pod
metadata:
  name: no-probe
spec:
  containers:
  - name: web
    image: nginx:1.27
    ports:
    - containerPort: 80
EOF

kubectl get pod no-probe
# STATUS is Running even though nothing checks whether nginx actually serves.
```

**What:** a bare Pod with no probes.
**Why:** this is the default behaviour — `Running` only means the process started.
**How:** Kubernetes has no way to know the app is unhealthy unless you tell it. Add a
probe and compare.

Clean up:

```bash
kubectl delete pod no-probe
```

### 2. Add all three probes to one container

Apply `probes-pod.yaml`, which uses a `startupProbe` to allow up to 30s to boot, a
`readinessProbe` to gate traffic, and a `livenessProbe` to restart a stuck container.

```bash
kubectl apply -f 04-kubernetes/lifecycle/config/probes-pod.yaml
kubectl get pod probes-pod -w
# Ctrl+C once READY shows 1/1
```

**What:** one container with startup, readiness and liveness probes all on `/`.
**Why:** startup protects a slow boot, readiness controls traffic, liveness restarts
deadlocks. Together they cover the three failure modes.
**How:** the kubelet runs each probe on its own schedule and reports into Pod status.

Inspect what the kubelet recorded:

```bash
kubectl describe pod probes-pod
# Look at the Events: "Started", "Readiness probe succeeded", etc.
kubectl get pod probes-pod -o jsonpath='{.status.containerStatuses[0].ready}'; echo
```

### 3. Watch readiness control traffic

Apply `probes-mixed-pod.yaml`. Its **liveness** probe uses `tcpSocket` (only checks the
port accepts connections) and its **readiness** probe uses `exec` (checks that
`index.html` exists).

```bash
kubectl apply -f 04-kubernetes/lifecycle/config/probes-mixed-pod.yaml
kubectl get pod probes-mixed -w
# Ctrl+C once READY is 1/1

# Break readiness by removing the file the exec probe checks:
kubectl exec probes-mixed -- rm /usr/share/nginx/html/index.html

kubectl get pod probes-mixed
# STATUS becomes Running but READY is 0/1 -- the container is NOT restarted.
kubectl describe pod probes-mixed | grep -A2 Readiness
```

**What:** readiness fails, liveness keeps passing.
**Why:** the app is still alive (TCP port open) but not serving correct content, so it is
removed from traffic but not restarted.
**How:** `tcpSocket` and `exec` are different handlers with different pass conditions.

Put the file back and watch it recover:

```bash
kubectl exec probes-mixed -- sh -c 'echo ok > /usr/share/nginx/html/index.html'
kubectl get pod probes-mixed
# READY returns to 1/1 within a few probe periods.
```

### 4. Observe a liveness restart (the broken-probe lab)

Apply `broken-probe-pod.yaml`. nginx serves `/` but returns `404` for `/healthz`, so both
probes fail. The liveness probe kills the container repeatedly.

```bash
kubectl apply -f 04-kubernetes/lifecycle/config/broken-probe-pod.yaml
kubectl get pod broken-probe-pod -w
# Watch RESTARTS climb: 1, 2, 3 ... then CrashLoopBackOff.
kubectl describe pod broken-probe-pod | grep -i "liveness\|back-off"
```

**What:** a liveness probe pointed at a path that does not exist.
**Why:** this is the most common probe mistake — a probe that fails for reasons unrelated
to liveness turns a healthy app into a crash loop.
**How:** after `failureThreshold` consecutive failures the kubelet restarts the container;
repeated restarts trigger exponential backoff (`CrashLoopBackOff`).

Fix it in place (probes are mutable) by pointing the probe at `/`:

```bash
kubectl patch pod broken-probe-pod --type=json -p='[
  {"op":"replace","path":"/spec/containers/0/livenessProbe/httpGet/path","value":"/"},
  {"op":"replace","path":"/spec/containers/0/readinessProbe/httpGet/path","value":"/"}
]'
# Bare Pods cannot be patched for probes in all cases; if this errors, delete and
# re-create the Pod with a corrected manifest.
kubectl get pod broken-probe-pod
```

### 5. Lifecycle hooks: postStart and preStop

Apply `lifecycle-hooks-pod.yaml`. Its `postStart` writes a timestamp into the web root;
its `preStop` sleeps 8 seconds.

```bash
kubectl apply -f 04-kubernetes/lifecycle/config/lifecycle-hooks-pod.yaml
kubectl get pod hooks-pod -w
# Ctrl+C once Ready

# postStart ran: a marker file exists.
kubectl exec hooks-pod -- cat /usr/share/nginx/html/started.txt

# Time a deletion: preStop sleeps 8s, so termination takes at least that long.
time kubectl delete pod hooks-pod
```

**What:** a `postStart` marker and an 8-second `preStop` sleep.
**Why:** `postStart` proves hooks run at container start; the `preStop` sleep demonstrates
that hook time counts against `terminationGracePeriodSeconds` and delays termination.
**How:** the kubelet runs `postStart` right after the container is created and `preStop`
before sending `SIGTERM`.

### 6. Graceful shutdown with SIGTERM

Apply `graceful-shutdown-pod.yaml`. Its shell process traps `SIGTERM`, prints a message,
sleeps 5 seconds to drain, then exits.

```bash
kubectl apply -f 04-kubernetes/lifecycle/config/graceful-shutdown-pod.yaml
kubectl get pod graceful-pod -w
# Ctrl+C once Running

# Watch the graceful shutdown in the logs:
kubectl logs -f graceful-pod &
time kubectl delete graceful-pod
# You should see "SIGTERM received", then "drained, exiting".
```

**What:** a PID 1 process that handles `SIGTERM`.
**Why:** this is what graceful shutdown looks like when the app cooperates — it stops
accepting work, finishes, and exits before the grace period expires.
**How:** `kubectl delete` triggers the termination sequence; the trap catches `SIGTERM`.

Compare with a process that does **not** trap `SIGTERM`: it is killed when the grace
period expires (`SIGKILL`), and in-flight work is lost.

Clean up all lifecycle Pods:

```bash
kubectl delete pod probes-pod probes-mixed broken-probe-pod hooks-pod graceful-pod --ignore-not-found
```

### 7. Rolling update with maxUnavailable and maxSurge

Apply `rollout-deployment.yaml` (4 replicas, `maxUnavailable: 0`, `maxSurge: 1`).

```bash
kubectl apply -f 04-kubernetes/lifecycle/config/rollout-deployment.yaml
kubectl rollout status deployment/rollout-demo
kubectl get pods -l app=rollout-demo
```

**What:** a Deployment tuned for a safe rollout.
**Why:** `maxUnavailable: 0` guarantees capacity never drops below 4 during the update.
**How:** the Deployment controller scales up a new ReplicaSet one Pod at a time
(`maxSurge: 1`) and scales down the old one only as new Pods become Ready.

### 8. Update the image and roll back

Change the image and watch the rollout, then roll back.

```bash
# Trigger a new revision by bumping the image (imperative, for the lab):
kubectl set image deployment/rollout-demo web=nginx:1.26
kubectl rollout status deployment/rollout-demo

# Inspect history and roll back:
kubectl rollout history deployment/rollout-demo
kubectl rollout undo deployment/rollout-demo
kubectl rollout status deployment/rollout-demo
kubectl get replicasets -l app=rollout-demo
# Two ReplicaSets: the current one and the one it rolled back to.
```

**What:** an image update creates a new revision; `rollout undo` returns to the previous
one.
**Why:** rollbacks are a core safety net for bad releases.
**How:** each template change creates a new ReplicaSet; `revisionHistoryLimit` keeps old
ReplicaSets around so `undo` has something to return to.

### 9. Force a restart to pick up config changes

Environment variables do not update when a ConfigMap changes. Force a rollout without
changing the spec:

```bash
kubectl rollout restart deployment/rollout-demo
kubectl rollout status deployment/rollout-demo
```

**What:** `rollout restart` adds a `restartedAt` annotation, creating a new revision.
**Why:** it is the standard way to make Pods re-read a changed ConfigMap/Secret consumed
as env vars. See [ConfigMaps and Secrets](../../configuration/docs/04-configmaps-and-secrets.md).
**How:** the annotation is a Pod-template change, so the Deployment rolls out a new
ReplicaSet.

### 10. Clean up

```bash
kubectl delete deployment rollout-demo
kubectl delete service rollout-demo
kubectl get deployments,pods,replicasets
```

## Skeptical Q&A

**Q1. Why does my app restart forever if I point the liveness probe at the wrong path?**
Because a liveness failure is interpreted as "the container is dead", so the kubelet
restarts it. A probe that fails for a reason unrelated to liveness (404 on a health path
that does not exist, a dependency that is briefly down) turns a healthy app into a
CrashLoopBackOff. This is the single most common probe mistake.

**Q2. Should the liveness probe check the database or other dependencies?**
No. Liveness should answer only "is this container stuck?". If the liveness probe checks
a downstream dependency, then when that dependency is down, Kubernetes restarts every
Pod in a loop, making the outage worse and never fixing the dependency. Use a readiness
probe (or no probe) for dependency awareness: when a dependency is down you usually want
to stop sending traffic (readiness), not restart the whole fleet.

**Q3. What is the difference between readiness and liveness, concretely?**
Readiness controls **traffic**: a failing readiness probe removes the Pod from Service
endpoints but does not restart it. Liveness controls **the process**: a failing liveness
probe restarts the container but does not by itself change traffic. A Pod can be Ready
but not Live (unlikely), or Live but not Ready (common: still warming up).

**Q4. When do I actually need a startupProbe?**
When the app takes a long or variable time to start (loading a large model, running
migrations, JIT warm-up). Without it you must either guess a large `initialDelaySeconds`
on liveness (slow to detect real failures) or a high `failureThreshold` (same problem).
With a startupProbe you set a generous boot budget and tight liveness afterwards. For an
app that starts in under a second, you can skip it.

**Q5. My Pod is `Running` but `READY 0/1`. Is it broken?**
Not necessarily. `READY 0/1` means the readiness probe is failing, so the Pod is out of
Service rotation. It may be starting up, out of memory on a dependency, or deliberately
signalling "don't send me traffic". Check `kubectl describe pod` Events and the app logs.
The container is **not** being restarted, so it is safe to investigate live.

**Q6. Why did my Pod get `SIGKILL`ed instead of shutting down gracefully?**
Either the app did not exit within `terminationGracePeriodSeconds` (default 30s), or a
`preStop` hook plus slow shutdown exceeded the budget, or PID 1 does not handle `SIGTERM`
(so the default handler does nothing and the grace period expires). Raise
`terminationGracePeriodSeconds`, fix signal handling (exec-form ENTRYPOINT or an init
like `tini`), and keep `preStop` short enough to fit in the budget.

**Q7. Why do I need a `preStop` sleep if endpoint removal already stops traffic?**
Because endpoint removal (done by the endpoint controller) and container termination (done
by the kubelet) are independent and race. There is a window where the Pod is terminating
but some nodes' kube-proxy still routes traffic to it. A short `preStop` sleep keeps the
Pod alive until the removal propagates, so in-flight requests are not dropped. It is a
race fix, not a delay for its own sake.

**Q8. What happens to in-flight requests during a rollout?**
With a properly configured rollout (`maxUnavailable: 0`, readiness probes, graceful
shutdown), new Pods become Ready before old ones are removed, and old Pods drain before
exiting, so requests are not dropped. Without these, you can drop requests: old Pods are
killed while still serving, or new Pods receive traffic before they are ready.

**Q9. Why does `kubectl rollout restart` work if nothing in the spec changed?**
It does change the spec: it adds a `kubectl.kubernetes.io/restartedAt` timestamp
annotation to the Pod template. That is a template change, so the Deployment controller
creates a new ReplicaSet and rolls out. This is why it is the canonical way to pick up a
changed ConfigMap consumed as environment variables.

**Q10. When should I use `Recreate` instead of `RollingUpdate`?**
When two versions of the Pod cannot run at the same time: a `ReadWriteOnce` volume that a
single node must own, an application that holds a global lock or a unique external
resource, or a single-writer service. `Recreate` accepts downtime to guarantee only one
version exists. For stateless HTTP services, `RollingUpdate` is almost always better.

**Q11. Is blue-green or canary better?**
They solve different problems. Blue-green gives an instant, fully-reversible cutover but
doubles capacity and requires both versions to coexist safely. Canary limits the blast
radius of a bad release by shifting a small fraction of traffic first, but needs
observability and traffic-splitting tooling. Many teams use canary for routine releases
and blue-green for major versions or database migrations.

**Q12. How many probe types should one container have?**
As many as the failure modes require. A typical stateless HTTP service uses at least a
readiness probe (to gate traffic) and a liveness probe (to restart deadlocks), plus a
startup probe if boot is slow. Adding all three without understanding what each controls
is worse than adding none, because a misconfigured liveness probe causes restart storms.

## Verify

```bash
# Pods exist and their readiness is reported
kubectl get pods -l 'app in (probes-demo, probes-mixed)'
kubectl get pod probes-pod -o jsonpath='{.status.containerStatuses[0].ready}'; echo

# The rollout completed and history is retained
kubectl rollout status deployment/rollout-demo
kubectl rollout history deployment/rollout-demo

# ReplicaSets show the revision chain
kubectl get replicasets -l app=rollout-demo

# A graceful shutdown Pod logs its SIGTERM handling
kubectl logs deployment/graceful-pod 2>/dev/null || kubectl logs graceful-pod
```

Expected result: `probes-pod` reports `ready: true`; the mixed Pod flips to `READY 0/1`
when the readiness file is removed but is **not** restarted; `broken-probe-pod` shows
rising `RESTARTS` and `CrashLoopBackOff` until the probe path is fixed; `rollout-demo`
shows two ReplicaSets after an update and rollback; the graceful Pod logs
`SIGTERM received` and `drained, exiting` on deletion.

## Troubleshooting

| Symptom | Likely cause | Diagnose | Fix |
|---|---|---|---|
| `CrashLoopBackOff` right after adding a probe | Liveness/readiness probe points at a bad path/port or the app is not listening yet | `kubectl describe pod <pod>` → probe failure events | Point the probe at a real endpoint; add a `startupProbe` or `initialDelaySeconds` |
| Pod `Running` but `READY 0/1` forever | Readiness probe failing (dependency down, file missing, app not serving) | `kubectl describe pod`, app logs, `kubectl exec` the probe command | Fix the readiness condition; do not restart — investigate live |
| Container restarts every ~30s | Liveness `failureThreshold × periodSeconds` reached repeatedly | `kubectl get pod` RESTARTS; `kubectl describe pod` events | Fix the liveness check; remove dependency checks from liveness |
| Pod killed with `SIGKILL` / exit code 137 | Shutdown exceeded `terminationGracePeriodSeconds`, or `preStop` too long, or PID 1 ignores `SIGTERM` | `kubectl describe pod` (last state, reason `OOMKilled` or exit code); app logs | Raise the grace period; handle `SIGTERM`; shorten `preStop` |
| Requests dropped during a rollout | Old Pods killed before endpoint removal propagated, or new Pods not ready | Check `maxUnavailable`, readiness probes, `preStop` | Set `maxUnavailable: 0`, add readiness probe and a short `preStop` sleep |
| `rollout undo` says "no rollout history" | `revisionHistoryLimit: 0` or the old ReplicaSet was deleted | `kubectl rollout history deployment/<name>` | Keep `revisionHistoryLimit` > 0 |
| Rollout stuck `ProgressDeadlineExceeded` | New Pods never become Ready (bad image, failing probe, unschedulable) | `kubectl describe rs`/`pod`, events | Fix the underlying Pod problem; the rollout will resume |
| ConfigMap change not picked up | Consumed as env var; no restart triggered | `kubectl exec <pod> -- printenv <VAR>` | `kubectl rollout restart deployment/<name>` or use a checksum annotation |
| `postStart` hook seems to not run | It runs in parallel with the entrypoint and may be overwritten | `kubectl describe pod`; check the marker file | Ensure the hook writes somewhere the app does not clobber |

## Check yourself

1. **Which probe removes a Pod from Service traffic without restarting it?**
   `readinessProbe`.

2. **Which probe restarts the container?**
   `livenessProbe`.

3. **What do startup, readiness and liveness probes have in common in evaluation order?**
   While a `startupProbe` is failing, the readiness and liveness probes do not run.

4. **What signal does Kubernetes send first on termination, and what is the fallback?**
   `SIGTERM` first; `SIGKILL` after `terminationGracePeriodSeconds` elapses.

5. **Why does a `preStop` sleep help during shutdown?**
   It keeps the Pod alive long enough for endpoint removal to propagate to all nodes, so
   in-flight requests are not dropped during the race between termination and routing.

6. **What do `maxUnavailable: 0` and `maxSurge: 1` guarantee during a rollout?**
   Capacity never drops below the desired count, and at most one extra Pod is created at a
   time.

7. **How does `kubectl rollout restart` trigger a new rollout without a spec change?**
   It adds a `restartedAt` annotation to the Pod template, which is a template change that
   creates a new ReplicaSet.

8. **When is `Recreate` the right strategy?**
   When two versions cannot run simultaneously, e.g. a `ReadWriteOnce` volume or a
   single-writer application.

## References

- Official docs: [Configure Liveness, Readiness and Startup Probes](https://kubernetes.io/docs/tasks/configure-pod-container/configure-liveness-readiness-startup-probes/)
- Official docs: [Container Lifecycle Hooks](https://kubernetes.io/docs/concepts/containers/container-lifecycle-hooks/)
- Official docs: [Pod Termination](https://kubernetes.io/docs/concepts/workloads/pods/pod-termination/)
- Official docs: [Deployments](https://kubernetes.io/docs/concepts/workloads/controllers/deployment/)
- Official docs: [Recycle / Rolling update strategies](https://kubernetes.io/docs/concepts/workloads/controllers/deployment/#strategy)
- Official docs: [kubectl rollout](https://kubernetes.io/docs/reference/generated/kubectl/kubectl-commands#rollout)
- Official docs: [Pod Status](https://kubernetes.io/docs/concepts/workloads/pods/pod-lifecycle/#pod-conditions)
- Source repo: [ajettesla/k8 — Volumes/initial_deployment.yaml (livenessProbe)](https://github.com/ajettesla/k8/tree/master/Volumes)
- Related guide: [Workloads and controllers](../../workloads/docs/03-workloads-and-controllers.md) · [ConfigMaps and Secrets](../../configuration/docs/04-configmaps-and-secrets.md) · [Ingress, TLS and Gateway API](../../ingress/docs/08-ingress-tls-gateway.md)