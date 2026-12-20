# ConfigMaps and Secrets

> **Status:** imported · **Source:** Google Docs — "K8 guide" + repo ajettesla/k8 (`configmap/`, `secrets/`) · **Last tested:** — · **Applies to:** Kubernetes (minikube)
> **Files:** `04-kubernetes/configs/config/game.properties`, `04-kubernetes/configs/config/ui.properties`, `04-kubernetes/configs/config/configmap-game.yaml`, `04-kubernetes/configs/config/configmap-literal.yaml`, `04-kubernetes/configs/config/configmap-special.yaml`, `04-kubernetes/configs/config/pod-configmap-volume.yaml`, `04-kubernetes/configs/config/pod-configmap-env.yaml`, `04-kubernetes/configs/config/secret-example.yaml`, `04-kubernetes/configs/config/secret-envfrom-pod.yaml`, `04-kubernetes/configs/config/pod-secret-volume.yaml`

## Goal

Move configuration and credentials out of container images. Create ConfigMaps and
Secrets from literals, files and manifests; consume them as environment variables and
as mounted files; and know exactly what happens when the source object changes. By the
end you should also be able to explain why a Secret is not "encrypted" just because
its values look like base64.

## Why this matters

A container image should be the same artifact in development, staging and production.
The moment you `COPY` an environment-specific config file into the image, that stops
being true: you need one image per environment, every password change requires a
rebuild and a registry push, and nobody can see the running configuration with
`kubectl`.

Without ConfigMaps and Secrets:

- Configuration lives in Dockerfiles, Helm values, or ad-hoc `docker exec` edits.
- Changing a database URL means rebuilding and redeploying the application.
- Credentials end up in image layers, CI logs and Git history, where they cannot be
  rotated cleanly.
- Two environments drift because their images differ in ways nobody tracks.

Why not the alternatives?

| Alternative | Problem it creates |
|---|---|
| Bake config into the image | One image per environment; rebuild for every config change; secrets in layers |
| Pass everything as plain `env:` values in the Pod spec | Values live in Git and `kubectl get pod -o yaml`; no separation, no update path |
| Mount a `hostPath` config file | Ties the Pod to one node; not portable; no API-level control |
| Use only an external config service (Vault, Consul) | Still needs a bootstrap credential and a network path; ConfigMap/Secret is the native injection mechanism |
| Put secrets in a ConfigMap because "RBAC restricts it" | ConfigMaps have no encryption-at-rest treatment, are commonly readable, and `describe` prints values |

ConfigMaps and Secrets are not configuration management systems. They are the
Kubernetes-native way to inject small pieces of data into Pods, with separate API
objects, separate RBAC and different handling for sensitive values.

## Prerequisites

- A running cluster and `kubectl` — see [Installation and kubectl](02-installation-and-cluster-lifecycle.md)
- Read [Workloads](03-workloads-and-controllers.md) for Pods and Deployments
- Read [Storage](09-storage.md) for the volume model; ConfigMap and Secret volumes are
  a kind of ephemeral volume
- Run commands from the repository root, so the `04-kubernetes/configs/...` paths work
- No cloud account is needed; everything here runs on Minikube

## Core concepts (What + How)

### ConfigMap: the mental model

A ConfigMap is a namespaced API object that holds non-confidential key/value data. It
is a lookup table, not a file server:

- Keys are strings. Values in `data` are UTF-8 strings; values in `binaryData` are
  base64-encoded bytes.
- The object is limited to about 1 MiB. It is not a place for large files, certificates
  bundles or database dumps.
- A Pod refers to a ConfigMap by name. The reference is resolved by the kubelet on the
  node where the Pod runs, not by the application.
- The ConfigMap must exist in the same namespace as the Pod.

A ConfigMap does not change the container image and does not restart anything by
itself. It only provides data that the kubelet injects at container start or projects
into a volume.

### How a Pod receives a ConfigMap

There are two delivery paths, and they behave differently:

| Path | What the kubelet does | Update behaviour |
|---|---|---|
| `env` / `envFrom` | Reads the keys once, before starting the container, and writes them into the process environment | Never updates; the container must be restarted |
| Volume mount | Writes each key as a file into a directory and mounts it read-only | Eventually updates; the application must re-read the file |

For a volume, the kubelet does not rewrite files in place. It creates a new timestamped
directory, writes the new content there, then atomically switches a `..data` symlink.
Every visible key is a symlink through `..data`. That is why a running process can see
a consistent set of files instead of a half-written one.

The delay is not instant. It is bounded by the kubelet sync period plus the watch/cache
propagation delay, which in a default cluster is commonly around one minute. The
Kubernetes documentation describes it as "as long as the kubelet sync period + cache
propagation delay".

### Secrets: same shape, different handling

A Secret has the same key/value shape as a ConfigMap, but Kubernetes treats it
differently:

- Values are stored base64-encoded in `data`. `stringData` is a write-only convenience
  field: you supply plain text, the API server converts it to base64 in `data`.
- Secret volumes are backed by `tmpfs` (RAM) on the node, not written to the node's
  disk by the kubelet.
- Secrets have their own RBAC resource (`secrets`), their own audit trail, and can be
  encrypted at rest in etcd if the cluster is configured for it.
- Secret objects carry a `type` that describes their expected keys, such as
  `kubernetes.io/tls` or `kubernetes.io/dockerconfigjson`.

None of this makes a Secret safe by default. It gives you the hooks to make it safe:
RBAC, encryption at rest, short-lived tokens and external secret stores.

### base64 is encoding, not encryption

Base64 is a reversible text encoding. It exists so binary data can travel in JSON and
YAML. It has no key and no secrecy:

```bash
printf '%s' 'change-me-example-only' | base64
# Y2hhbmdlLW1lLWV4YW1wbGUtb25seQ==

kubectl get secret app-secret -o jsonpath='{.data.password}' | base64 -d; echo
# change-me-example-only
```

Anyone who can run the second command has the password. Treat `get`, `list` and
`watch` on Secrets as equivalent to reading the credentials themselves.

There is a second, less obvious path: **anyone who can create a Pod in a namespace can
mount any Secret in that namespace**. Creating a Pod is therefore a privilege
escalation vector. Restrict Pod creation as carefully as Secret reads.

### What actually protects a Secret

| Control | What it does | What it does not do |
|---|---|---|
| RBAC on `secrets` | Stops users from reading Secret objects directly | Does not stop Pod creation in the namespace |
| Encryption at rest | Encrypts Secret data in etcd (`EncryptionConfiguration`, KMS provider) | Does not protect data in memory, in a mounted volume, or in logs |
| `tmpfs` Secret volumes | Keeps mounted files off the node disk | Does not stop a process in the container from reading them |
| Short-lived projected tokens | Limits the value of a stolen ServiceAccount token | Does not help with static passwords |
| External secret stores | Keeps the source of truth outside Git and etcd | Adds a dependency and a bootstrap credential |

On a managed cluster, check whether encryption at rest is enabled; many providers
enable it by default, but it is not a Kubernetes default. On a self-managed cluster it
is an API server configuration choice.

### ConfigMap vs Secret

| Question | ConfigMap | Secret |
|---|---|---|
| Sensitive data? | No | Yes |
| Stored encoded? | Plain strings in `data` | Base64 in `data` |
| Encrypted at rest by default? | No | No (must be configured) |
| Mounted from RAM? | No, node filesystem | Yes, `tmpfs` |
| Typical RBAC audience | Application developers | Application developers, with tighter scope |
| `kubectl describe` shows values? | Yes | No, but `get -o yaml` does |
| Use for a TLS key or password? | Never | Yes |

Use a ConfigMap for log levels, feature flags, endpoint URLs and non-sensitive
properties files. Use a Secret for passwords, API tokens, TLS private keys, registry
credentials and anything whose disclosure would be an incident.

### Update semantics at a glance

| Change | Env var in a running Pod | Mounted file in a running Pod | New Pod |
|---|---|---|---|
| ConfigMap `data` edited | No change | Updated after kubelet sync | New value |
| ConfigMap deleted | No change | Last content remains; updates stop | Pod fails to start |
| Key removed from ConfigMap | No change | File removed on next sync | Pod fails if the key is required |
| ConfigMap marked `immutable` | N/A | No updates | New value only after recreate |
| Secret `data` edited | No change | Updated after kubelet sync | New value |
| Secret deleted | No change | Last content remains; updates stop | Pod fails to start |

The practical consequence: **changing a ConfigMap or Secret does not restart your
application**. For env-based configuration, trigger a rollout yourself
(`kubectl rollout restart deployment/<name>`). For file-based configuration, make the
application watch or re-read the file, and do not use `subPath` if you expect updates.

### Immutable ConfigMaps and Secrets

Setting `immutable: true` tells the API server that the data can never change. After
that:

- Any update to `data` is rejected; you must delete and recreate the object.
- The kubelet stops watching the object for changes, which reduces API server and node
  load in clusters with many ConfigMaps.
- A typo cannot be "fixed in place", so the object is protected from accidental edits.

Immutability pairs well with versioned names. Instead of editing `app-config`, create
`app-config-v2`, point the Deployment at it, and roll out. The old object stays for
rollback, and every Pod revision has an unambiguous configuration. This is the same
idea as putting a config hash in a Pod template annotation to force a rollout.

### Secret types

| Type | Required keys | Typical use |
|---|---|---|
| `Opaque` | Any | Default; passwords, API keys, arbitrary key/value |
| `kubernetes.io/service-account-token` | `token`, `ca.crt`, `namespace` | Legacy long-lived ServiceAccount token |
| `kubernetes.io/dockerconfigjson` | `.dockerconfigjson` | Private registry credentials for `imagePullSecrets` |
| `kubernetes.io/dockercfg` | `.dockercfg` | Legacy registry credentials format |
| `kubernetes.io/basic-auth` | `username`, `password` | Username/password pair |
| `kubernetes.io/ssh-auth` | `ssh-privatekey` | SSH private key |
| `kubernetes.io/tls` | `tls.crt`, `tls.key` | TLS certificate and key for an Ingress |
| `bootstrap.kubernetes.io/token` | `token-id`, `token-secret` | Cluster bootstrap tokens |

The type is mostly a contract: Kubernetes validates that the expected keys exist and
some consumers (Ingress controllers, kubelet image pulls) know how to read them.

### External secret stores

Committing a Secret manifest to Git defeats the purpose. The common patterns are:

- **Sealed Secrets** — encrypt the Secret with the controller's public key; the
  encrypted manifest is safe to commit and only the in-cluster controller can decrypt
  it.
- **External Secrets Operator** — defines an `ExternalSecret` that syncs from AWS
  Secrets Manager, GCP Secret Manager, Azure Key Vault or Vault into a normal Secret,
  with rotation.
- **Vault Agent Injector / Secrets Store CSI driver** — injects or mounts secrets from
  Vault or a cloud provider at Pod start, so they never live in etcd.
- **SOPS with age or a cloud KMS** — encrypts selected YAML values in the repository;
  decrypted by the deployment pipeline.

All of them still end up as an environment variable or a file inside the container.
They improve where the source of truth lives, not what the application can see.

## Steps

### 1. See why configuration should not live in the image

**What:** Compare a config-baked image with a config-injected Pod.

**Why:** This is the problem ConfigMaps and Secrets exist to solve. If the config is in
the image, every environment needs a different build, and a password change becomes a
release.

**How:** Look at the anti-pattern:

```dockerfile
FROM nginx:1.27
COPY prod-nginx.conf /etc/nginx/conf.d/default.conf
COPY prod.env /app/.env
```

The image now contains production settings and possibly credentials. Building a
staging variant means another image tag, another scan, another push, and two artifacts
that can drift.

The alternative is one image plus an injected ConfigMap or Secret. The image stays
identical; only the referenced object changes per namespace.

**Expected result:** You can state the rule: *the image contains the application, the
ConfigMap/Secret contains the environment.*

### 2. Create ConfigMaps imperatively

**What:** Use `kubectl create configmap` with `--from-literal` and `--from-file`.

**Why:** Imperative creation is the fastest way to test a key/value pair, and
`--dry-run=client -o yaml` shows the manifest you would otherwise write by hand.

**How:**

```bash
# One key per --from-literal
kubectl create configmap special-config \
  --from-literal=SPECIAL_LEVEL=very \
  --from-literal=SPECIAL_TYPE=charm \
  --dry-run=client -o yaml

# One key per file; the key defaults to the file's basename
kubectl create configmap game-config-files \
  --from-file=04-kubernetes/configs/config/game.properties \
  --from-file=04-kubernetes/configs/config/ui.properties

kubectl describe configmap game-config-files
kubectl get configmap game-config-files -o yaml
```

To choose the key name explicitly, use `--from-file=<key>=<path>`:

```bash
kubectl create configmap game-config-files \
  --from-file=game=04-kubernetes/configs/config/game.properties \
  --from-file=ui=04-kubernetes/configs/config/ui.properties \
  --dry-run=client -o yaml
```

**Expected result:** `game-config-files` has two keys, `game.properties` and
`ui.properties`, and `describe` prints their contents. The dry-run output shows the
same structure as `configmap-game.yaml`.

Clean up the imperative object before the next step:

```bash
kubectl delete configmap game-config-files
```

### 3. Keep ConfigMaps in manifests

**What:** Apply the cleaned manifests from the repository.

**Why:** Manifests are reviewable, versioned and reproducible. The imperative commands
are for experiments, not for anything that must survive a cluster rebuild.

**How:** `configmap-game.yaml` stores the two properties files as block scalars:

```yaml
apiVersion: v1
kind: ConfigMap
metadata:
  name: game-config
data:
  game.properties: |-
    enemies=aliens
    lives=3
  ui.properties: |-
    color.good=purple
```

Apply all three ConfigMaps:

```bash
kubectl apply -f 04-kubernetes/configs/config/configmap-game.yaml
kubectl apply -f 04-kubernetes/configs/config/configmap-literal.yaml
kubectl apply -f 04-kubernetes/configs/config/configmap-special.yaml

kubectl get configmap
kubectl get configmap game-config -o go-template='{{index .data "game.properties"}}'
```

**Expected result:** `game-config`, `literalconfigmap` and `special-config` exist. The
`go-template` command prints the contents of the `game.properties` key, not a base64
blob.

### 4. Consume a ConfigMap as environment variables

**What:** Use `valueFrom.configMapKeyRef` for one key and `envFrom.configMapRef` for
all keys.

**Why:** Environment variables are the simplest integration for applications that
already read `os.environ` or `process.env`. They are also the least flexible: the value
is frozen for the lifetime of the container.

**How:** `pod-configmap-env.yaml` uses both forms:

```yaml
    env:
    - name: SPECIAL_LEVEL
      valueFrom:
        configMapKeyRef:
          name: special-config
          key: SPECIAL_LEVEL
    envFrom:
    - configMapRef:
        name: literalconfigmap
```

```bash
kubectl apply -f 04-kubernetes/configs/config/pod-configmap-env.yaml
kubectl get pod cm-env-pod
kubectl exec cm-env-pod -- printenv SPECIAL_LEVEL SPECIAL_TYPE test
```

**Expected result:** The Pod is `Running` and `1/1`, and the command prints `very`,
`charm` and `ajettesla`. `envFrom` created an environment variable named after the key
`test` in `literalconfigmap`.

### 5. Consume a ConfigMap as files in a volume

**What:** Mount a ConfigMap as a read-only directory.

**Why:** Many applications expect a config file, not environment variables. A volume
also gives you the only update path that works without restarting the container.

**How:** `pod-configmap-volume.yaml` mounts `game-config` at `/opt/game-config` and
selects both keys with `items`:

```bash
kubectl apply -f 04-kubernetes/configs/config/pod-configmap-volume.yaml
kubectl get pod cm-volume-pod
kubectl exec cm-volume-pod -- ls -la /opt/game-config
kubectl exec cm-volume-pod -- cat /opt/game-config/game.properties
kubectl exec cm-volume-pod -- cat /opt/game-config/ui.properties
```

Look closely at the directory listing. You will see `game.properties` and
`ui.properties` as symlinks, a `..data` symlink and a timestamped directory. That
structure is how the kubelet swaps content atomically.

Without `items`, every key in the ConfigMap becomes a file with the key as its name.
Keys may contain dots and dashes, so `game.properties` becomes a file called
`game.properties` in the mount directory.

**Expected result:** Both files are readable and contain the properties text. The mount
is read-only; writing to it from the container fails.

### 6. Select, rename and make keys optional

**What:** Use `items` to choose keys and set `path`; use `optional: true` when a missing
key should not block the Pod.

**Why:** Applications often want a specific file name (`application.properties`)
regardless of the key name, and a Pod should not enter `CreateContainerConfigError`
because an optional feature flag was removed.

**How:** Rename a key on mount:

```yaml
  volumes:
  - name: config-volume
    configMap:
      name: game-config
      items:
      - key: game.properties
        path: application.properties
```

Mark an environment reference optional:

```bash
kubectl apply -f - <<'EOF'
apiVersion: v1
kind: Pod
metadata:
  name: optional-key-pod
spec:
  containers:
  - name: app
    image: nginx:1.27
    env:
    - name: MAYBE
      valueFrom:
        configMapKeyRef:
          name: special-config
          key: DOES_NOT_EXIST
          optional: true
EOF

kubectl get pod optional-key-pod
kubectl exec optional-key-pod -- printenv MAYBE || echo "MAYBE is not set"
```

Remove `optional: true` and recreate the Pod to see the opposite behaviour: the
container stays in `CreateContainerConfigError` and the event names the missing key.

**Expected result:** With `optional: true` the Pod runs and `MAYBE` is unset. Without
it, the Pod does not start and `kubectl describe pod` reports the missing ConfigMap key.

### 7. Prove the update rules

**What:** Change a ConfigMap and observe the env-var and volume paths separately.

**Why:** "ConfigMaps update automatically" is only half true. The env path never
updates; the volume path updates eventually; `subPath` mounts do not update at all.

**How:** The env Pod reads `special-config`, and the volume Pod reads `game-config`.

```bash
# 1. Change a value used as an environment variable
kubectl patch configmap special-config --type merge \
  -p '{"data":{"SPECIAL_LEVEL":"extremely"}}'

# Still the old value: env vars are fixed at container start
kubectl exec cm-env-pod -- printenv SPECIAL_LEVEL

# 2. Change a value that is mounted as a file
kubectl patch configmap game-config --type merge \
  -p '{"data":{"ui.properties":"color.good=green\ncolor.bad=red\n"}}'

# Watch the mounted file converge; the kubelet sync can take about a minute
for i in $(seq 1 12); do
  kubectl exec cm-volume-pod -- cat /opt/game-config/ui.properties
  sleep 10
done
```

Then recreate the env Pod so it picks up the new environment:

```bash
kubectl delete pod cm-env-pod
kubectl apply -f 04-kubernetes/configs/config/pod-configmap-env.yaml
kubectl exec cm-env-pod -- printenv SPECIAL_LEVEL
```

**Expected result:** The env value stays `very` until the Pod is recreated, then becomes
`extremely`. The mounted `ui.properties` changes to the new content within roughly a
minute without restarting the container.

Two caveats worth remembering:

- A volume mounted with `subPath` is a snapshot. It never receives updates.
- Updating a file does not make the application re-read it. A process that parsed the
  file at startup keeps the old values in memory.

### 8. Make a ConfigMap immutable

**What:** Set `immutable: true` and try to change the data.

**Why:** Immutability protects a known-good configuration from accidental edits and
lets the kubelet stop watching the object. The trade-off is that every change becomes a
new object plus a rollout.

**How:**

```bash
kubectl apply -f - <<'EOF'
apiVersion: v1
kind: ConfigMap
metadata:
  name: frozen-config
immutable: true
data:
  release: "1"
EOF

# This is rejected: the data field of an immutable ConfigMap cannot change
kubectl patch configmap frozen-config --type merge -p '{"data":{"release":"2"}}'

# The supported path is delete and recreate, ideally under a new name
kubectl delete configmap frozen-config
```

In a Deployment, point the Pod template at `frozen-config-v2` and let the normal
rolling update replace the Pods. Recreating the same name is possible, but existing
Pods may not see the new data predictably, so prefer a new name plus a rollout.

**Expected result:** The patch fails with an error stating that the ConfigMap is
immutable. Deleting it succeeds.

### 9. Create a Secret without leaking it into shell history

**What:** Create an `Opaque` Secret with `kubectl create secret generic`.

**Why:** A manifest with a plain-text password is easy to commit by accident. The
imperative command keeps the value out of the YAML, though it can still land in shell
history or process listings.

**How:**

```bash
# With HISTCONTROL=ignorespace, a leading space keeps a command out of history
export HISTCONTROL=ignorespace
kubectl create secret generic app-secret-cli \
  --from-literal=username=example-user \
  --from-literal=password='change-me-example-only'

kubectl get secret app-secret-cli
kubectl describe secret app-secret-cli
kubectl get secret app-secret-cli -o jsonpath='{.data.password}' | base64 -d; echo
```

`describe` shows key names and sizes, not values. `get -o yaml` shows the base64
values, which is all the "protection" base64 provides.

For file-based input, use `--from-file=password=./password.txt` and delete the file
afterwards. For a TLS certificate:

```bash
kubectl create secret tls demo-tls --cert=tls.crt --key=tls.key
```

**Expected result:** The Secret exists with type `Opaque` and two keys. The decoded
value matches the literal you supplied.

Delete the imperative copy before the next step:

```bash
kubectl delete secret app-secret-cli
```

### 10. Consume a Secret as env and as a volume

**What:** Apply the sanitized Secret manifest, then inject it with `envFrom` and with a
volume.

**Why:** This is the same two-path model as ConfigMaps, but the mounted path keeps
values out of the process environment and off the node disk.

**How:** `secret-example.yaml` uses `stringData` so the file is readable, with example
values only:

```yaml
apiVersion: v1
kind: Secret
metadata:
  name: app-secret
type: Opaque
stringData:
  username: example-user
  password: change-me-example-only
```

```bash
kubectl apply -f 04-kubernetes/configs/config/secret-example.yaml
kubectl apply -f 04-kubernetes/configs/config/secret-envfrom-pod.yaml

kubectl get secret app-secret
kubectl get pod envfrom-secret
kubectl exec envfrom-secret -- printenv username password
```

The env Pod is modelled on the repository's `secrets/test-secret.yaml`, which uses
`envFrom.secretRef`. The manifest keeps that shape and makes the Secret name explicit.

**Expected result:** The Pod runs and prints `example-user` and
`change-me-example-only`. `kubectl describe secret app-secret` lists the keys without
printing the values.

### 11. Mount a Secret and check file permissions

**What:** Mount the Secret as files with `defaultMode: 0400`.

**Why:** File permissions decide whether the application can read the secret at all.
The default mode for Secret volumes is `0644`; `0400` is stricter but interacts badly
with non-root containers unless you plan for it.

**How:**

```bash
kubectl apply -f 04-kubernetes/configs/config/pod-secret-volume.yaml
kubectl get pod secret-volume-pod
kubectl exec secret-volume-pod -- ls -l /etc/app-secret
kubectl exec secret-volume-pod -- cat /etc/app-secret/password; echo
```

The nginx image runs as root by default, so `0400` is readable. Now try a non-root
container:

```bash
kubectl apply -f - <<'EOF'
apiVersion: v1
kind: Pod
metadata:
  name: secret-nonroot
spec:
  securityContext:
    runAsUser: 1000
    runAsGroup: 1000
  containers:
  - name: app
    image: busybox:1.36
    command: ["sh", "-c", "sleep 3600"]
    volumeMounts:
    - name: app-secret
      mountPath: /etc/app-secret
      readOnly: true
  volumes:
  - name: app-secret
    secret:
      secretName: app-secret
      defaultMode: 0400
EOF

kubectl exec secret-nonroot -- cat /etc/app-secret/password
```

**Expected result:** The first listing shows `-r--------` for each file and the value is
readable by root. The non-root `cat` fails with `Permission denied`, because the files
are owned by root with no group or other bits.

The fix is to match the mode to the runtime: use `0440` with `fsGroup`, or `0444` when
world-readable is acceptable inside the Pod, or set `runAsUser` to the file owner. Do
not reach for `0777`.

Clean up the non-root Pod:

```bash
kubectl delete pod secret-nonroot
```

### 12. Pull a private image with `imagePullSecrets`

**What:** Create a `kubernetes.io/dockerconfigjson` Secret and reference it from a Pod
or a ServiceAccount.

**Why:** The kubelet needs registry credentials to pull a private image. Those
credentials should not be baked into the image or written into every Pod spec.

**How:**

```bash
kubectl create secret docker-registry regcred \
  --docker-server=registry.example.com \
  --docker-username=example-user \
  --docker-password='example-password' \
  --docker-email=ops@example.com

kubectl get secret regcred
kubectl describe secret regcred
```

Reference it explicitly:

```yaml
spec:
  imagePullSecrets:
  - name: regcred
```

Or attach it to the namespace's default ServiceAccount so every Pod inherits it:

```bash
kubectl patch serviceaccount default \
  -p '{"imagePullSecrets":[{"name":"regcred"}]}'
```

**Expected result:** The Secret exists with type `kubernetes.io/dockerconfigjson` and a
single `.dockerconfigjson` key. A Pod that references it can pull from the registry;
without it, the Pod reports `ErrImagePull` or `401 Unauthorized` in its events.

The values above are placeholders. Do not run this against a real registry with
example credentials and expect a successful pull.

### 13. Know what a ServiceAccount token is

**What:** Inspect the token that Kubernetes mounts into every Pod by default.

**Why:** The token is a Secret-like credential with API access. It is the most commonly
over-privileged credential in a cluster, and it is mounted even when the application
never calls the API.

**How:**

```bash
kubectl exec cm-env-pod -- ls -l /var/run/secrets/kubernetes.io/serviceaccount/
kubectl exec cm-env-pod -- cat /var/run/secrets/kubernetes.io/serviceaccount/namespace
```

Since Kubernetes 1.24, the kubelet projects a time-limited, audience-bound token rather
than storing a long-lived token in a Secret. You can request your own projection:

```yaml
  volumes:
  - name: token
    projected:
      sources:
      - serviceAccountToken:
          path: token
          expirationSeconds: 3600
          audience: my-api
```

If the application does not need the API, turn the mount off:

```yaml
spec:
  automountServiceAccountToken: false
```

**Expected result:** The directory contains `token`, `ca.crt` and `namespace`. The
`namespace` file contains the Pod's namespace. With
`automountServiceAccountToken: false`, the directory is absent.

For the full token and RBAC model, see
[RBAC, Service Accounts and kubeconfig](10-rbac-service-accounts-certificates.md).

### 14. Keep secrets out of Git and rotate them

**What:** Treat the repository, CI logs and image layers as hostile environments.

**Why:** A secret that has been committed is compromised even if you delete the commit.
Git history, forks, caches and CI artifacts may retain it.

**How:** Practical rules:

- Never commit a Secret with real values. The manifest in this guide is an example.
- Scan before pushing: `gitleaks detect --source .` or a pre-commit hook.
- Keep the source of truth in Vault, a cloud secret manager or Sealed Secrets.
- Use short-lived workload identity instead of static cloud keys where possible.
- Grant `get`/`list`/`watch` on `secrets` only to the workloads and operators that
  need it.
- Rotate on a schedule and after any suspected exposure. Prefer versioned Secret names
  (`app-secret-v2`) plus a rollout so the switch is atomic and reversible.
- For databases, support two valid credentials at once so rotation does not require
  downtime.

Check who can read Secrets in your namespace:

```bash
kubectl auth can-i get secrets
kubectl auth can-i get secrets --as=system:serviceaccount:default:default
kubectl get secrets
```

**Expected result:** You can name every subject that can read Secrets and every subject
that can create Pods in the namespace. If those lists are the same and include
application teams, the boundary is weaker than it looks.

### 15. Clean up

```bash
kubectl delete pod cm-env-pod cm-volume-pod envfrom-secret secret-volume-pod optional-key-pod --ignore-not-found
kubectl delete configmap game-config literalconfigmap special-config frozen-config --ignore-not-found
kubectl delete secret app-secret regcred --ignore-not-found
```

## Skeptical Q&A

**Q1. If a Secret is base64-encoded, isn't that encryption?**

No. Base64 is reversible with no key. `kubectl get secret -o jsonpath='{.data.password}'
| base64 -d` returns the plaintext. Encryption at rest is a separate API server
configuration that protects the etcd copy; it does not change what `kubectl get`
returns to an authorised reader.

**Q2. We restrict `get secrets` with RBAC, so are Secrets safe?**

Only against direct reads. Anyone who can create a Pod in the namespace can mount any
Secret in that namespace, and anyone who can create a ServiceAccount token can
impersonate it. Pod creation, `create pods/exec`, and ServiceAccount token creation are
all equivalent to broad secret access. Audit those permissions too.

**Q3. Why did my environment variable not change after I edited the ConfigMap?**

The kubelet resolves `valueFrom` and `envFrom` once, before the container starts, and
the process environment is fixed for the container's lifetime. Edit the ConfigMap, then
restart the workload (`kubectl rollout restart deployment/<name>`) or recreate the Pod.

**Q4. Why did my mounted file not update at all?**

Three common reasons: the volume uses `subPath` (a snapshot that never updates), the
ConfigMap or Secret is `immutable`, or the application read the file once at startup
and cached the values. Check `ls -la` for the `..data` symlink and compare the object's
`resourceVersion` with the last update time.

**Q5. How long does a mounted update take?**

It is eventually consistent, not immediate. The delay is the kubelet sync period plus
the watch/cache propagation delay, commonly around a minute in a default cluster. Do
not build a control loop that assumes sub-second propagation.

**Q6. What happens to running Pods if I delete the ConfigMap or Secret?**

Running containers keep their environment and their last mounted content; the kubelet
stops refreshing the volume. New Pods that require the object fail to start with
`CreateContainerConfigError`. Deleting the object is not a clean way to roll out a
change.

**Q7. Why not put non-sensitive config in a Secret too, for consistency?**

It adds overhead and hides the distinction. Use a ConfigMap for non-sensitive data and
a Secret for sensitive data. The API object, RBAC and audit trail should reflect the
actual sensitivity, otherwise everything becomes "secret" and nothing is.

**Q8. Is `immutable: true` always better?**

It is better when the data must not drift and when you have many ConfigMaps, because
the kubelet stops watching them. It is worse when operators expect to patch a value in
place, because every change becomes a delete/recreate plus a rollout. Versioned names
plus immutability is the cleanest combination.

**Q9. Can I use a ConfigMap for a TLS certificate if the key is not sensitive?**

A public certificate is not sensitive, but the matching private key is. Keep the pair
in a `kubernetes.io/tls` Secret so consumers find the expected `tls.crt` and `tls.key`
keys, and so RBAC and encryption apply to the private key.

**Q10. Are Secret environment variables safer than mounted files?**

Usually not. Environment variables are inherited by child processes and visible in
`/proc/<pid>/environ` to processes with the same UID; they also tend to appear in crash
dumps and debug output. Mounted files can be permission-controlled and are backed by
`tmpfs`. Prefer files when the application supports them.

**Q11. How do I rotate a password without downtime?**

Support two valid credentials at the dependency (two database users, or a key with an
overlap window), write the new value to a new Secret name, roll out the workload, verify,
then revoke the old credential. Updating a Secret in place works for mounted files but
not for env vars, and the application may cache the value anyway.

**Q12. What is the size limit, and what should I do for large configuration?**

A ConfigMap or Secret is limited to about 1 MiB. For larger data, use a PersistentVolume,
an object store, or a dedicated configuration service. Splitting a huge file into many
keys makes the problem worse, not better.

**Q13. Do I need to restart after changing a mounted Secret?**

The file changes eventually, but the application may not notice. If it does not watch
the file, restart it. If it does, make sure the reload is atomic and does not leave the
process half-configured.

## Verify

```bash
# Objects exist
kubectl get configmap
kubectl get secret

# ConfigMap as env
kubectl exec cm-env-pod -- printenv SPECIAL_LEVEL SPECIAL_TYPE test

# ConfigMap as files
kubectl exec cm-volume-pod -- ls -la /opt/game-config
kubectl exec cm-volume-pod -- cat /opt/game-config/game.properties

# Secret as env
kubectl exec envfrom-secret -- printenv username password

# Secret as files and their permissions
kubectl exec secret-volume-pod -- ls -l /etc/app-secret
kubectl exec secret-volume-pod -- cat /etc/app-secret/username; echo

# The stored value is only base64
kubectl get secret app-secret -o jsonpath='{.data.username}' | base64 -d; echo
```

Expected result: the env Pod prints `very`, `charm` and `ajettesla`; the volume Pod
lists two files plus the `..data` symlink; the Secret Pods print the example username
and password; and the Secret files show `-r--------` under `defaultMode: 0400`. The
decoded Secret value matches `example-user`.

## Troubleshooting

| Symptom | Likely cause | Diagnose | Fix |
|---|---|---|---|
| Pod stuck in `CreateContainerConfigError` | Referenced ConfigMap/Secret or key does not exist | `kubectl describe pod <pod>` → event names the missing object or key | Create the object/key in the same namespace, or set `optional: true` |
| Env var is empty inside the container | Key name typo, wrong object name, or wrong namespace | `kubectl exec <pod> -- printenv <VAR>`; `kubectl get cm <name> -o yaml` | Correct `key`/`name`; remember the Pod and object must share a namespace |
| Mounted file never changes | `subPath` mount, immutable object, or app caches the file | `kubectl exec <pod> -- ls -la <mount>`; check `immutable` and `subPath` | Remove `subPath`, recreate immutable objects under a new name, or reload the app |
| File disappears after a key is removed | The kubelet removed the key from the projected directory | `kubectl get cm <name> -o yaml`; `ls` the mount | Restore the key, or make the reference optional |
| `Permission denied` reading a mounted Secret | `defaultMode: 0400` and the container runs as non-root | `kubectl exec <pod> -- id`; `ls -l` the mount | Use `0440` with `fsGroup`, `0444` if acceptable, or match `runAsUser` to the owner |
| Secret value looks wrong after decoding | Double base64, or `stringData` mixed with `data` | `kubectl get secret <name> -o yaml`; decode once with `base64 -d` | Store plain text under `stringData`, or base64 once under `data`, never both for the same key |
| `ErrImagePull` / `401 Unauthorized` from a private registry | Missing or wrong `imagePullSecrets` | `kubectl describe pod <pod>` → pull event | Create/repair the `docker-registry` Secret and reference it in the Pod or ServiceAccount |
| ConfigMap update rejected with "immutable" | `immutable: true` | `kubectl get cm <name> -o yaml` | Create a new name and roll out, or delete and recreate the object |
| `kubectl apply` warns about a missing last-applied annotation | Object was created imperatively, then applied from a file | `kubectl get cm <name> -o yaml` | Delete the imperative object and apply the manifest, or adopt it deliberately |
| Secret appears in Git history | A manifest with real values was committed | `git log -p -- <file>`; run a secret scanner | Rotate the credential first, then purge history and switch to an external store |
| ConfigMap too large to apply | Exceeds the ~1 MiB object limit | `kubectl describe cm <name>`; API error mentions size | Split the data or move it to a volume/object store |
| Pod cannot start after deleting a ConfigMap | New Pod requires an object that no longer exists | `kubectl describe pod <pod>`; `kubectl get cm` | Recreate the ConfigMap, or roll back the Deployment |

## Check yourself

1. **Why not put configuration in the image?**
   One image per environment, rebuilds for every change, and secrets in image layers.
   Injecting config keeps one artifact and makes the environment visible to Kubernetes.

2. **What is the difference between `data` and `stringData` in a Secret?**
   `data` holds base64-encoded values. `stringData` accepts plain text and is converted
   to `data` by the API server; it is write-only and not returned by `kubectl get`.

3. **Which consumption path updates without restarting the container?**
   A volume mount (eventually, via the kubelet). Env vars do not update, and `subPath`
   mounts never update.

4. **What does `immutable: true` change?**
   The data cannot be updated in place; you must delete and recreate. The kubelet stops
   watching the object, and rollouts should use a new name or a template checksum.

5. **Is base64 encryption?**
   No. It is reversible encoding with no key. Encryption at rest is a separate etcd
   configuration, and RBAC controls who can read the object.

6. **Who can read a Secret in a namespace?**
   Anyone with `get`/`list`/`watch` on `secrets`, and anyone who can create a Pod or a
   ServiceAccount token in that namespace.

7. **When would you use a Secret instead of a ConfigMap for non-sensitive data?**
   Almost never. Use a ConfigMap for non-sensitive data; reserve Secrets for values
   whose disclosure would matter, so RBAC and auditing stay meaningful.

8. **How do you roll out a ConfigMap change to env-var consumers?**
   Update the object, then `kubectl rollout restart deployment/<name>` (or change a
   checksum annotation in the Pod template) so new Pods read the new values.

## References

- Official docs: [ConfigMaps](https://kubernetes.io/docs/concepts/configuration/configmap/)
- Official docs: [Secrets](https://kubernetes.io/docs/concepts/configuration/secret/)
- Official docs: [Configure a Pod to Use a ConfigMap](https://kubernetes.io/docs/tasks/configure-pod-container/configure-pod-configmap/)
- Official docs: [Managing Secrets using kubectl](https://kubernetes.io/docs/tasks/configmap-secret/managing-secret-using-kubectl/)
- Official docs: [Good practices for Kubernetes Secrets](https://kubernetes.io/docs/concepts/security/secrets-good-practices/)
- Official docs: [Encrypting data at rest](https://kubernetes.io/docs/tasks/administer-cluster/encrypt-data/)
- Official docs: [Distribute credentials securely using Secrets](https://kubernetes.io/docs/tasks/inject-data-application/distribute-credentials-secure/)
- Official docs: [Projected volumes](https://kubernetes.io/docs/concepts/storage/projected-volumes/)
- Official docs: [Pull an image from a private registry](https://kubernetes.io/docs/tasks/configure-pod-container/pull-image-private-registry/)
- Source repo: [ajettesla/k8 — configmap](https://github.com/ajettesla/k8/tree/master/configmap) · [secrets](https://github.com/ajettesla/k8/tree/master/secrets)
- Related guide: [Workloads](03-workloads-and-controllers.md) · [Storage](09-storage.md) · [RBAC](10-rbac-service-accounts-certificates.md)
