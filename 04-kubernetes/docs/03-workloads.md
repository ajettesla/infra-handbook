# Workloads: Pods, Deployments and Services

> **Status:** imported · **Source:** Google Docs — "K8 guide" · **Last tested:** — · **Applies to:** Kubernetes (minikube)
> **Files:** `04-kubernetes/configs/nginx-app/nginx-app.yaml`, `04-kubernetes/scripts/deploy-lab.sh`

## Goal

Run something in the cluster, then inspect it like a professional: list, describe,
read logs, exec into a container, check resource usage. Then move from a bare Pod to
a Deployment plus Service and reach the app over the network.

## Prerequisites

- A running cluster and `kubectl` — see [Installation with Minikube](02-installation-minikube.md)
- Read [Architecture](01-architecture.md) for the Pod → ReplicaSet → Deployment chain
- The `metrics-server` add-on if you want `kubectl top` to return numbers

## Steps

### 1. Create a Pod imperatively

```bash
kubectl run mypod --image=nginx
```

This creates a single Pod named `mypod` running the `nginx` image. It is the fastest
way to get a container running, and it is also how you generate a Pod manifest with
`--dry-run=client -o yaml` (see [Installation](02-installation-minikube.md)).

### 2. Know what a Pod is — and is not

- It runs containers.
- It gets its own IP address.
- It is ephemeral (temporary).

If a Pod dies it is **not** automatically recreated — unless it is controlled by a
ReplicaSet or a Deployment. That single sentence explains most "why did my Pod
disappear?" questions.

### 3. Debug and inspect

These five commands cover almost every day-one question.

#### Get resources

```bash
kubectl get pods
```

`get` is the summary view. Add `-o wide` for node and Pod IP, which is still much
less output than `describe`:

```bash
kubectl get pods -o wide
```

#### Describe (deep inspection)

```bash
kubectl describe pod <pod-name>
```

Shows the full object plus, most importantly:

- events
- errors
- scheduling information

Read the `Events:` block at the bottom first when a Pod is not behaving.

#### Logs

```bash
kubectl logs <pod-name>

# Logs from the previous (crashed) instance of the container
kubectl logs <pod-name> --previous

# A specific container in a multi-container Pod
kubectl logs <pod-name> -c <container-name>

# Follow
kubectl logs -f <pod-name>
```

#### Execute inside the container

```bash
kubectl exec -it <pod-name> -- /bin/bash
```

If the image has no bash (Alpine, distroless), use `sh`:

```bash
kubectl exec -it <pod-name> -- sh
```

#### Resource usage

```bash
kubectl top pod
kubectl top node
```

`top` reads from the Metrics API, so it only works when `metrics-server` is running.

### 4. Describe vs explain

They answer different questions and are easy to confuse.

| Command | Question it answers | Example |
|---|---|---|
| `kubectl describe` | *What is this thing right now?* — its properties, state, events | `kubectl describe pods test` |
| `kubectl get` | *What exists?* — a short summary; `-o wide` adds a little more | `kubectl get pods` / `kubectl get pods -o wide` |
| `kubectl explain` | *Why / how does this field work?* — the schema and documentation | `kubectl explain pod.spec` |

So: `describe` and `get` look at **instances**, `explain` looks at the **API schema**.

### 5. Move to a declarative workload

A bare Pod cannot be scaled, updated or rolled back. Use a Deployment, and put a
Service in front of it.

Save this as `nginx-app.yaml`:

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
kubectl apply -f nginx-app.yaml
kubectl get deployments,pods
kubectl get service nginx-app-service
```

The Service selects Pods by label (`app: nginx-app`) and load-balances across
whichever Pods currently match. Its `clusterIP` is stable even as Pod IPs change.

### 6. Update, scale and roll back

```bash
# Change the image in the file, then apply — a new ReplicaSet is created
kubectl apply -f nginx-app.yaml

# Watch the rollout
kubectl rollout status deployment/nginx-app

# Scale without editing the file (apply will revert it later)
kubectl scale deployment/nginx-app --replicas=4

# History and rollback
kubectl rollout history deployment/nginx-app
kubectl rollout undo deployment/nginx-app
```

### 7. Reach the application

The Service is `ClusterIP`, so it is not exposed outside the cluster. Forward a local
port to it:

```bash
kubectl port-forward service/nginx-app-service 8080:80
# then, in another terminal
curl http://localhost:8080
```

On Minikube you can also let it open a tunnel to a Service:

```bash
minikube service nginx-app-service --url
```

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
```

Expected result: both `nginx-app` Pods are `Running` and `READY 1/1`, the Deployment
shows `2/2` available, and `kubectl get endpoints` lists the two Pod IPs behind the
Service. `curl` through the port-forward returns the nginx welcome page.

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

## References

- Official docs: [Pods](https://kubernetes.io/docs/concepts/workloads/pods/)
- Official docs: [Deployments](https://kubernetes.io/docs/concepts/workloads/controllers/deployment/)
- Official docs: [Services](https://kubernetes.io/docs/concepts/services-networking/service/)
- Official docs: [kubectl command reference](https://kubernetes.io/docs/reference/kubectl/)
- Official docs: [Resource metrics pipeline (`kubectl top`)](https://kubernetes.io/docs/tasks/debug/debug-cluster/resource-metrics-pipeline/)
- Related guide: [Architecture](01-architecture.md) · [Networking and ingress](04-networking-ingress.md)
