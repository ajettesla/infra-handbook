# Ingress, TLS and Gateway API

> **Status:** imported + split/expanded · **Source:** Google Docs — "K8 guide" (Ingress, controller Deployment/Service, ServiceAccount/RBAC, Ingress rules) + repo ajettesla/k8 (`Network/Ingress/*`) · **Last tested:** — · **Applies to:** Kubernetes (minikube), ingress-nginx
> **Files:** `04-kubernetes/ingress/config/ingress-nginx/00-namespace.yaml`, `01-rbac.yaml`, `02-controller.yaml`, `03-app.yaml`, `04-ingress.yaml`; `04-kubernetes/ingress/config/ingress-tls.yaml`; `04-kubernetes/workloads/config/nginx-app/nginx-app.yaml`

## Goal

Understand why Ingress exists next to Services, how an Ingress controller works inside
the cluster, how to deploy a minimal ingress-nginx controller with correct RBAC, route
HTTP traffic by host/path, terminate TLS, and know when Gateway API or a plain
LoadBalancer Service is a better fit.

## Why this matters

Services are L4 (TCP/UDP) and one Service usually maps to one external L4 load
balancer. Real applications need:

- many hostnames and paths sharing one external IP,
- HTTP-aware routing, redirects and rewrites,
- TLS termination with certificates per host,
- one entry point in front of dozens of microservices,
- controller-level features: rate limits, auth, canary, retries, access logs.

**Ingress** is the Kubernetes object that declares these L7 rules. It does nothing by
itself: an **Ingress controller** (NGINX, HAProxy, Traefik, cloud gateway) watches
Ingress objects and configures a reverse proxy. Without a controller, Ingress objects
are accepted and ignored, leading to 404s or no external address.

**Why not a LoadBalancer Service per app?** One external IP per Service is costly on
clouds, only L4, and cannot route by host/path or terminate TLS in the cluster. Ingress
(or Gateway API) shares one LB/proxy across many Services and keeps app Services
ClusterIP-only.

**Why not use an external NGINX/HAProxy manually?** It can work, but Kubernetes-native
controllers reconcile with Services/EndpointSlices automatically, handle Pod churn and
reload configuration without manual steps.

## Prerequisites

- A running cluster with `kubectl` — see [Installation and cluster lifecycle](../../installation/docs/02-installation-and-cluster-lifecycle.md)
- Read [Networking core](../../networking/docs/06-networking.md) and [Services and load balancing](../../services/docs/07-services-and-load-balancing.md)
- For Minikube: ability to run `minikube tunnel` (uses sudo) or use `kubectl port-forward`
- For TLS: `openssl` to make a self-signed test cert (never commit real private keys)

## Core concepts: What and How

### Ingress vs Service vs Gateway API

| Layer | Object | Scope | What it does |
|---|---|---|---|
| L4 | Service (ClusterIP/NodePort/LoadBalancer) | One set of Pods | Stable VIP/port, per-connection load balancing |
| L7 | Ingress | HTTP/HTTPS only | Host/path/header→Service rules, TLS termination, rewrite |
| L4+L7 | Gateway API | Extensible HTTP/TCP/TLS/gRPC | Modern successor design: GatewayClass, Gateway, HTTPRoute, separate roles |
| App proxy | Ingress controller Deployment | Cluster | Implements Ingress/Gateway rules (NGINX/HAProxy/Traefik/Cilium) |

An Ingress object has no `spec.selector` for Pods. It references **Services** as
backends. The controller watches Services/EndpointSlices to know Pod IPs and watches
Secrets for TLS certs.

### How ingress-nginx handles a request

```text
client → external LB/NodePort Service → ingress-nginx controller Pod
       → reads Host header + path → matches Ingress rule
       → checks TLS cert (Secret) and terminates HTTPS
       → picks ready Pods of the backend Service (via EndpointSlices)
       → proxies HTTP request to Pod IP:targetPort
```

The controller itself needs a Service to receive traffic (LoadBalancer/NodePort) and
RBAC to watch cluster-wide Ingresses, Services, EndpointSlices, Secrets and
IngressClasses. It also needs a Deployment running the controller with
`--ingress-class`/`--controller-class` matching `IngressClass` and Ingress
`ingressClassName`.

### The usual setup

1. A namespace for the controller (e.g. `ingress-nginx`).
2. A Deployment running the controller inside the cluster.
3. A Service (`NodePort` or `LoadBalancer`) exposing that Deployment outside.
4. A ServiceAccount plus ClusterRole/ClusterRoleBinding so the controller can watch
   cluster resources.
5. Your application Deployment and ClusterIP Service.
6. IngressClass (or controller default) and Ingress rules mapping hosts/paths to
   Services.
7. TLS Secrets + optional cert-manager for automatic certificates.

### RBAC: why ClusterRole and not Role?

An Ingress controller watches Ingresses, Services, EndpointSlices and Secrets across
**all namespaces**, because users create Ingress objects in any namespace. A
namespace-scoped `Role` only permits watching objects in that one namespace and would
break routing for other namespaces. The controller also updates Ingress
`status` and configmaps/events — hence the extra rules in the repo-derived
ClusterRole. Least privilege still applies: only the resources it needs, no wildcards
like `*`.

### Ingress rules details

- `spec.ingressClassName` selects which controller should handle the object. Run
  multiple controllers by giving each a distinct IngressClass.
- `host` matches the HTTP `Host` header (SNI for TLS). Omitted host matches any host.
- `pathType`:
  - `Prefix` — matches path segment prefixes (`/app` matches `/app`, `/app/x`, not
    `/apple` when path elements align)
  - `Exact` — only the exact path
  - `ImplementationSpecific` — controller-dependent semantics
- `rewrite-target` (nginx annotation) strips/replaces the matched path before
  forwarding; use with care and test trailing slashes.
- `defaultBackend` handles unmatched hosts/paths (otherwise controller 404).
- Multiple paths can point to multiple Services in one Ingress.

### TLS in Ingress

TLS is a `spec.tls` list of hosts + `secretName` referencing a `kubernetes.io/tls`
Secret with `tls.crt` and `tls.key`. The controller terminates TLS and forwards HTTP
to the backend Service (unless backend protocol/ssl annotations are configured). For
production, cert-manager can obtain/rotate Let's Encrypt certificates via ACME and
update the Secret automatically. **Never commit a real private key**; generate test
certs locally and delete Secrets when done.

### Gateway API (modern alternative)

Ingress is stable but historically annotation-heavy and NGINX-specific for advanced
features. Gateway API defines portable, role-oriented resources:

- **GatewayClass** — infrastructure provider (e.g. NGINX/Envoy/Cilium).
- **Gateway** — a load balancer/listener configuration owned by platform team.
- **HTTPRoute / GRPCRoute / TLSRoute / TCPRoute** — traffic routing rules owned by app
  teams, attachable to Gateways.

It separates infra owners from app teams, supports header matching, traffic splitting
(weights), mirrors, retries, and multi-protocol routing. Trade-off: more objects and
controllers; Ingress remains simpler and widely supported. Many clusters now install
both or use an Ingress controller that also implements Gateway API.

## Steps

### 1. Deploy the controller namespace, RBAC and controller

The repo-derived manifests live in `04-kubernetes/ingress/config/ingress-nginx/`:

```bash
kubectl apply -f 04-kubernetes/ingress/config/ingress-nginx/00-namespace.yaml
kubectl apply -f 04-kubernetes/ingress/config/ingress-nginx/01-rbac.yaml
kubectl apply -f 04-kubernetes/ingress/config/ingress-nginx/02-controller.yaml
kubectl -n ingress-nginx get deploy,svc,pods
```

The controller Deployment uses `serviceAccountName: ingress-nginx` and the ClusterRole
grants access to `ingresses`, `endpointslices`, `services`, `pods` and `secrets`.
Wait for Pods to become Ready:

```bash
kubectl -n ingress-nginx rollout status deployment/ingress-nginx-controller
```

> **Production note:** the upstream ingress-nginx project publishes a complete
> manifest/Helm chart with an IngressClass, admission webhook, metrics and PDB. The
> minimal manifests here are for learning and small labs; use the official install
> for production. Check the current controller version before exposing it publicly.

### 2. Verify controller RBAC and events

```bash
kubectl get clusterrole ingress-nginx -o yaml | head -40
kubectl get clusterrolebinding ingress-nginx
kubectl -n ingress-nginx logs deploy/ingress-nginx-controller | tail -20
```

Expected: controller logs show it synced/started, with no repeated `forbidden`
(authorization) errors.

### 3. Deploy a test application and Service

```bash
kubectl apply -f 04-kubernetes/ingress/config/ingress-nginx/03-app.yaml
kubectl get deployment my-app
kubectl get endpoints my-app
```

This creates the `my-app` Deployment (2 replicas) and a ClusterIP Service on port 80.
Confirm endpoints exist before adding Ingress.

### 4. Check the IngressClass / controller class

The lab controller runs with `--ingress-class=nginx` and
`--controller-class=k8s.io/ingress-nginx`. Create the IngressClass if it does not
exist (the official install normally creates it):

```yaml
apiVersion: networking.k8s.io/v1
kind: IngressClass
metadata:
  name: nginx
spec:
  controller: k8s.io/ingress-nginx
```

```bash
kubectl get ingressclass
# If missing, apply the YAML above (e.g. save as ingressclass.yaml)
kubectl describe ingressclass nginx
```

Without a matching IngressClass/controller class, the controller ignores the Ingress
and you get 404s.

### 5. Apply Ingress rules

`04-kubernetes/ingress/config/ingress-nginx/04-ingress.yaml`:

```yaml
apiVersion: networking.k8s.io/v1
kind: Ingress
metadata:
  name: my-ingress
  namespace: default
  annotations:
    nginx.ingress.kubernetes.io/rewrite-target: /
spec:
  ingressClassName: nginx
  rules:
    - host: example.com
      http:
        paths:
          - path: /
            pathType: Prefix
            backend:
              service:
                name: my-app
                port:
                  number: 80
```

```bash
kubectl apply -f 04-kubernetes/ingress/config/ingress-nginx/04-ingress.yaml
kubectl get ingress
kubectl describe ingress my-ingress
```

Expected: `describe` shows `example.com` → `my-app:80`; backend endpoints are non-empty.

### 6. Reach the Ingress from your machine

With a LoadBalancer Service and `minikube tunnel` running:

```bash
# terminal 1:
minikube tunnel
# terminal 2:
kubectl -n ingress-nginx get svc ingress-nginx-controller
# Use the EXTERNAL-IP (or 127.0.0.1) with Host header:
curl -sS -H 'Host: example.com' http://<EXTERNAL-IP>/
```

Without tunnel, use port-forward or NodePort for a quick test:

```bash
kubectl -n ingress-nginx port-forward svc/ingress-nginx-controller 8080:80
curl -sS -H 'Host: example.com' http://127.0.0.1:8080/
```

Expected: nginx welcome page for `my-app`. A request with a wrong Host returns 404
(no matching rule) — that proves host matching works.

### 7. Path rewrite example

Deploy a second Ingress or edit the rule to path `/app` with
`nginx.ingress.kubernetes.io/rewrite-target: /` as in the original notes:

```yaml
apiVersion: networking.k8s.io/v1
kind: Ingress
metadata:
  name: my-ingress-rewrite
  annotations:
    nginx.ingress.kubernetes.io/rewrite-target: /
spec:
  ingressClassName: nginx
  rules:
  - host: myapp.example.com
    http:
      paths:
      - path: /app
        pathType: Prefix
        backend:
          service:
            name: my-app
            port:
              number: 80
```

```bash
curl -sS -H 'Host: myapp.example.com' http://127.0.0.1:8080/app/
```

`rewrite-target: /` turns `/app/...` into `/...` before sending to the Service.
Without the annotation, the backend receives `/app/...`.

### 8. Add TLS with a self-signed test certificate

```bash
openssl req -x509 -nodes -newkey rsa:2048 -days 1 \
  -keyout /tmp/tls.key -out /tmp/tls.crt \
  -subj "/CN=app.example.com" \
  -addext "subjectAltName=DNS:app.example.com"
kubectl create secret tls my-app-tls --cert=/tmp/tls.crt --key=/tmp/tls.key
kubectl apply -f 04-kubernetes/ingress/config/ingress-tls.yaml
kubectl describe ingress my-app-tls
# with port-forward on 443 or via LB IP:
curl -k --resolve app.example.com:443:<LB-IP> https://app.example.com/
```

Expected: `describe` shows TLS host and secret; `curl -k` returns the app (self-signed
warning is expected). Delete `/tmp/tls.key` and the Secret after testing. For
automated production certificates, install cert-manager and use `ClusterIssuer` +
`cert-manager.io/cluster-issuer` annotation instead.

### 9. Deploy the sample app from Workloads (optional)

The earlier notes used `nginx-app` from
[Workloads and controllers — Deployment lab](../../workloads/docs/03-workloads-and-controllers.md) and
`kubectl apply -f 04-kubernetes/workloads/config/nginx-app/nginx-app.yaml`; adapt the Ingress
backend Service name to `nginx-app-service` to test the same flow with that app.

### 10. Clean up

```bash
kubectl delete ingress my-ingress my-ingress-rewrite my-app-tls 2>/dev/null || true
kubectl delete secret my-app-tls 2>/dev/null || true
kubectl delete -f 04-kubernetes/ingress/config/ingress-nginx/03-app.yaml
# keep controller for later labs or remove:
# kubectl delete namespace ingress-nginx
# kubectl delete clusterrole ingress-nginx
# kubectl delete clusterrolebinding ingress-nginx
```

## Skeptical Q&A

**Why doesn't creating an Ingress object expose my app?**
Ingress is a declaration; an Ingress controller must be running and watching it, with
a matching `ingressClassName`. Then the controller itself must be reachable through a
LoadBalancer/NodePort Service.

**Why is my Ingress returning 404?**
Host header doesn't match any rule, pathType/path doesn't match, `ingressClassName`
mismatch, or controller isn't seeing the Ingress. Check `kubectl describe ingress` and
controller logs.

**Why 503 Service Temporarily Unavailable?**
Ingress matched, but the backend Service has no ready endpoints or `targetPort`/port is
wrong. Check `kubectl get endpoints <svc>` and pod readiness.

**Why use a ClusterRole for the controller instead of namespace Role?**
The controller watches objects across all namespaces where users create Ingresses and
Services. Namespace-scoped RBAC would only watch one namespace and silently miss
routes elsewhere.

**Why not put TLS keys in an Ingress YAML or ConfigMap?**
Private keys belong in a Secret with RBAC limited to the controller/admin; Ingress
references the Secret by name. Never commit keys to Git; use cert-manager or an
external secret manager.

**Why is `ingressClassName` preferred over the old `kubernetes.io/ingress.class`
annotation?**
It is a real field, supports multiple controllers and cleaner validation; the
annotation is legacy/deprecated. Some controllers still read both.

**Why do rewrite annotations make my app fail?**
Paths get stripped/changed differently than the app expects (static assets, redirects,
trailing slash). Test with `curl -v` and check controller access logs; prefer backend
apps that handle base paths or configure `rewrite-target` carefully.

**Why choose Gateway API over Ingress?**
Gateway API is role-separated, portable across controllers, supports traffic splitting,
header matching, GRPC/TCP/TLS routes and better status; Ingress is simpler and more
widely deployed. For basic host/path HTTP, Ingress is still fine; for multi-team or
advanced L7, evaluate Gateway API.

**Should I install a controller in every cluster?**
Managed clouds often provide one; otherwise install one ingress-nginx/Traefik/Cilium
controller per cluster. Multiple controllers are fine if each has a unique
IngressClass.

**Where does the external IP come from in Minikube?**
`minikube tunnel` (or NodePort + `minikube ip`) simulates an external LB. On cloud, the
cloud controller assigns it; on bare metal, MetalLB/kube-vip does.

## Verify

```bash
kubectl -n ingress-nginx get deploy,pods,svc
kubectl get ingressclass
kubectl get ingress
kubectl describe ingress my-ingress
kubectl get endpoints my-app
kubectl -n ingress-nginx logs deploy/ingress-nginx-controller | tail -20
```

Expected: controller Pods Ready; Ingress lists host and backend Service; endpoints
non-empty; `curl -H 'Host: example.com'` reaches `my-app` with HTTP 200.

## Troubleshooting

| Symptom | Likely cause | Diagnose | Fix |
|---|---|---|---|
| Ingress ignored / 404 everywhere | no controller, wrong ingressClassName, missing IngressClass | `kubectl -n ingress-nginx get pods`, `kubectl describe ingress`, controller logs | Install controller, create IngressClass, fix `ingressClassName` |
| 503 Service Temporarily Unavailable | backend Service has no ready endpoints / wrong port | `kubectl get endpoints my-app`, `kubectl describe svc my-app` | Fix Service selector/port or Pod readiness |
| 502 Bad Gateway | controller cannot connect to backend (Pod IP/port down) | controller logs, test Pod IP from a debug Pod | Fix targetPort/app bind/network policy |
| Controller logs `forbidden` | missing RBAC rules/ClusterRoleBinding | `kubectl auth can-i list ingresses --as=system:serviceaccount:ingress-nginx:ingress-nginx -A` | Apply corrected ClusterRole/Binding |
| `LoadBalancer` EXTERNAL-IP pending | no LB controller / tunnel not running | `kubectl -n ingress-nginx get svc` | Run `minikube tunnel` or install MetalLB |
| TLS handshake fails | wrong Secret name, cert SAN mismatch, missing tls block | `kubectl describe ingress`, `kubectl get secret <name> -o yaml`, `curl -vk` | Fix Secret/host SAN |
| Rewrite breaks assets/redirects | rewrite-target changes path app expects | `curl -v`, controller logs | Adjust annotation/path/app base URL |
| 404 only for some hosts | DNS resolves wrong IP or Host header mismatch | `curl -v -H 'Host: ...' http://...` | Fix host rule / DNS / SNI |

## Check yourself

1. Does an Ingress object expose ports on its own? — **No**; an Ingress controller must run and implement it.
2. Which RBAC object does an Ingress controller normally need? — **ClusterRole + ClusterRoleBinding**.
3. What field links an Ingress to a controller? — `spec.ingressClassName` (and IngressClass controller).
4. What does `pathType: Prefix` mean? — matches path element prefixes, e.g. `/app` and `/app/x`.
5. What Kubernetes object stores TLS cert/key for Ingress? — a `kubernetes.io/tls` **Secret** referenced in `spec.tls`.
6. What are the Gateway API route resources? — GatewayClass, Gateway, HTTPRoute (and GRPCRoute/TLSRoute/TCPRoute).
7. Why is an Ingress 503 usually a backend problem? — routing matched, but the controller found no usable Service endpoints.

## References

- Official docs: [Ingress](https://kubernetes.io/docs/concepts/services-networking/ingress/)
- Official docs: [Ingress controllers](https://kubernetes.io/docs/concepts/services-networking/ingress-controllers/)
- Official docs: [Ingress TLS](https://kubernetes.io/docs/concepts/services-networking/ingress/#tls)
- ingress-nginx docs: [Installation](https://kubernetes.github.io/ingress-nginx/deploy/)
- Gateway API: [Introduction](https://gateway-api.sigs.k8s.io/concepts/api-overview/)
- cert-manager: [Ingress usage](https://cert-manager.io/docs/usage/ingress/)
- Related guide: [Networking core](../../networking/docs/06-networking.md) · [Services and load balancing](../../services/docs/07-services-and-load-balancing.md) · [RBAC and service accounts](../../rbac/docs/10-rbac-service-accounts-certificates.md)
