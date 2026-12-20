# Helm and Kustomize

**Helm 3 reference.** Begin with [Helm 4](00-start.md) for new releases or [Kustomize](../../kustomize/docs/01-overlays.md) for overlays.

> **Status:** new · **Source:** planned gap (neither Helm nor Kustomize is covered in the imported "K8 guide") plus official Helm and Kustomize documentation · **Last tested:** — · **Applies to:** Kubernetes (minikube), Helm 3, Kustomize (built into kubectl)
> **Files:** `04-kubernetes/helm/config/demo-app/` (example chart), `04-kubernetes/kustomize/config/kustomize-demo/` (base plus dev/prod overlays), `04-kubernetes/helm/scripts/helm-lab.sh` (lab driver)

## Goal

Package a set of Kubernetes manifests so the same definitions can be installed into
several environments without copy-paste, track each install as a versioned release
that can be upgraded and rolled back, and customise plain manifests per environment
without a template language. You will do both with a small nginx chart and a
base/overlay Kustomize tree, and know which tool to reach for.

## Why this matters

**The problem.** A real application is rarely one YAML file. It is a Deployment, a
Service, a ConfigMap, maybe an Ingress, a ServiceAccount, a PodDisruptionBudget and a
migration Job. You need dev, staging and production variants that differ in replica
count, image tag, resource sizes and hostnames. You also need to answer "what exactly
is running in production right now, and how do I get back to last Tuesday's version?"
when something breaks at 02:00.

**The consequence without a packaging tool.** Teams copy the manifest directory once
per environment. A fix lands in `dev/` and not in `prod/`. Objects are applied in
whatever order the shell glob produced, so a Deployment starts before its ConfigMap
exists. There is no record of which values produced the live objects, no one-command
rollback, and no way to tell which objects belong to which install when deleting.
A second anti-pattern is wrapping `kubectl apply` in shell scripts with `sed` and
`envsubst`: it works until a value contains a slash, a newline or a `$`, and it
still has no lifecycle or rollback.

**Why not just `kubectl apply -f`?** Plain manifests remain the right answer for a
single small app that one team owns and changes rarely. They stop scaling when the
same definitions must serve multiple environments, when you consume software someone
else packages, or when you need release history and rollback. `kubectl apply` has
per-object last-applied state, not release state: it cannot tell you "this Deployment,
Service and ConfigMap were version 4 of release X" or undo all of them together.

**Why two tools?** They solve different halves of the problem. **Helm** is a
*packaging* tool: it turns templates plus values into manifests, distributes them as
a versioned chart, resolves dependencies, and records each install as a release.
**Kustomize** is a *customisation* tool: it starts from valid plain YAML and applies
structured patches and transformations, with no template language at all. Many teams
use both: Helm to pull in third-party software, Kustomize to apply small
environment-specific patches on top.

**Why not only one of them?** Helm templates are powerful enough to be abused: a
chart full of `if` branches is hard to read and `helm template` output is the only
place to see what really ships. Kustomize has no conditionals, loops or packaging
format, so it is a poor fit for distributing software to other teams. The comparison
table below makes the trade-off concrete.

## Prerequisites

- Commands are run from the repository root (`infra-handbook/`).
- A running Minikube cluster and a working `kubectl` for the install steps — see
  [Installation with Minikube](../../installation/docs/02-installation-and-cluster-lifecycle.md). The lint,
  template and `kubectl kustomize` steps need no cluster at all.
- Helm 3 on your `PATH` (`helm version --short` should report `v3.x`). Helm 2 is not
  supported here; its cluster-side component Tiller was removed in Helm 3.
- Read [Workloads and controllers](../../workloads/docs/03-workloads-and-controllers.md) for Deployments,
  Services and labels, and [RBAC, Service Accounts and kubeconfig](../../rbac/docs/10-rbac-service-accounts-certificates.md)
  for why Helm's permissions are your permissions.
- `metrics-server` is not needed for this lab.

## Core concepts (What + How)

### Helm: what it is and the mental model

**Helm** is the package manager for Kubernetes. A **chart** is a directory containing
templates and default values. A **release** is one installed instance of a chart with
a specific set of values, living in a namespace under a name. One chart, many
releases: `helm install demo-dev ./demo-app` and `helm install demo-prod ./demo-app`
create two independent releases from the same chart.

Mental model: a chart is a *function*, values are its *arguments*, rendered YAML is
the *return value*, and a release is the *record* of one call — arguments, return
value, revision number and status.

### How Helm works: from chart to release

1. **Load** the chart directory (or unpack the archive, or pull from a registry).
2. **Resolve dependencies** listed in `Chart.yaml`; they must already be present in
   `charts/` or downloaded by `helm dependency build`.
3. **Merge values** in precedence order (chart defaults, then `-f` files left to
   right, then `--set`/`--set-string`/`--set-file` left to right). Last one wins.
4. **Render** every file under `templates/` with Go templates plus the Sprig
   function library. `_helpers.tpl` files define named templates; `NOTES.txt` is
   rendered but not sent to the API server.
5. **Validate and sort** the rendered objects into install order (Namespace,
   ResourceQuota, CRDs, ServiceAccount, Secret, ConfigMap, PVC, Service, Deployment,
   etc.), using the kind ordering built into Helm.
6. **Apply** the objects through the Kubernetes API using the kubeconfig you are
   using — Helm 3 has no in-cluster component. It uses a three-way strategic merge
   patch on upgrade (old manifest, new manifest, live object).
7. **Record** a new revision of the release as a Secret in the release namespace
   (see below), then optionally wait for resources to become ready and run hooks.

### Chart anatomy

| Path | What it is | Notes |
|---|---|---|
| `Chart.yaml` | Chart metadata | `apiVersion: v2` (Helm 3), `name`, `version` (chart SemVer), `appVersion` (the app's version, informational), `type`, `dependencies` |
| `values.yaml` | Default values | Lowest precedence; documents every knob the chart supports |
| `templates/` | Manifest templates | Rendered to YAML; files starting with `_` are helpers, not manifests |
| `templates/_helpers.tpl` | Named templates | `define`/`include` for names, labels, selectors |
| `templates/NOTES.txt` | Post-install message | Rendered and printed after install/upgrade; not applied |
| `templates/tests/` | Test hook Pods | Annotated `helm.sh/hook: test`, run by `helm test` |
| `crds/` | CustomResourceDefinitions | Installed once before templates, never upgraded or deleted by Helm |
| `charts/` | Vendored subcharts | Added by `helm dependency update` alongside `Chart.lock` |
| `Chart.lock` | Locked dependency versions | Commit it; makes dependency builds reproducible |
| `.helmignore` | Packaging exclusions | Keeps editor and VCS files out of the `.tgz` |
| `values.schema.json` | Optional JSON Schema for values | Validated on install, upgrade, template and lint |

### Values and precedence

Lowest to highest precedence:

1. `values.yaml` inside the chart.
2. Values from a parent chart (for subcharts).
3. `-f my-values.yaml` files, **in the order given on the command line**.
4. `--set key=value`, `--set-string key=value`, `--set-file key=path`, in order.

`helm show values ./demo-app` prints the defaults. `helm get values <release>` shows
what a live release overrides. `helm upgrade --reuse-values` carries the previous
release's overrides forward; prefer an explicit `-f` file or the flag set every time,
otherwise the effective values depend on history and drift between environments.

**Type coercion caveat.** `--set` parses values as YAML-ish scalars, so `--set
image.tag=1.27` may become a number in some contexts and `--set count=01` loses the
leading zero. Use `--set-string` for anything that must stay a string, and put
structured or secret-free configuration in a values file. Commas inside `--set`
values must be escaped (`\,`) or the value moved to a file.

### Releases, revisions and rollback

Every `helm install` creates revision 1; every successful `helm upgrade` and
`helm rollback` creates a new revision. By default each revision is stored as a
Secret named `sh.helm.release.v1.<release>.v<revision>` in the release namespace,
labelled `owner=helm`, containing the rendered manifest, the values and metadata
(gzipped and base64-encoded). The release history is therefore bounded only by the
secrets you keep; `helm history` lists revisions and their status.

Key commands:

| Task | Command |
|---|---|
| Static check of a chart | `helm lint <chart> --strict` |
| Render locally (no cluster) | `helm template <release> <chart> -f values.yaml` |
| Render one file only | `helm template ... --show-only templates/deployment.yaml` |
| Install or idempotently converge | `helm upgrade --install <release> <chart> -n <ns> --create-namespace` |
| Preview against the cluster | `helm install --dry-run <release> <chart>` (add `=server` on Helm 3.13+ for server-side validation) |
| Wait for readiness | add `--wait --timeout 5m` |
| Wait and auto-rollback on failure | add `--atomic` (implies `--wait`) |
| Inspect | `helm status`, `helm history`, `helm get values`, `helm get manifest`, `helm list -n <ns>` |
| Roll back | `helm rollback <release> [revision] -n <ns>` (no revision = previous) |
| Remove | `helm uninstall <release> -n <ns>` |
| Repositories and OCI | `helm repo add`, `helm repo update`, `helm search repo`, `helm pull`, `helm registry login`, `helm push` |
| Dependencies | `helm dependency update <chart>`, `helm dependency build <chart>` |
| Chart metadata | `helm show chart|values|readme <chart>` |
| Package and test | `helm package <chart>`, `helm test <release> -n <ns>` |

What `helm upgrade` does **not** do: it will not upgrade CRDs placed in `crds/` (they
are applied on first install only), it will not delete resources that were removed
from the chart on a normal upgrade (use `helm uninstall`, or a GitOps controller that
prunes), and it cannot patch immutable fields.

### Hooks and tests

A hook is a manifest annotated with `helm.sh/hook`, for example `pre-upgrade` or
`post-install`. Helm renders hooks alongside normal templates but applies them at a
specific point in the release lifecycle instead of with the main manifests. Common
hooks: `pre-install`, `post-install`, `pre-upgrade`, `post-upgrade`, `pre-delete`,
`post-delete`, `pre-rollback`, `post-rollback`, `test`. Useful annotations:
`helm.sh/hook-weight` (ordering, lower first) and `helm.sh/hook-delete-policy`
(`before-hook-creation`, `hook-succeeded`, `hook-failed`).

- **When to use:** schema migrations as Jobs, cache warm-up, smoke tests, certificate
  or secret bootstrapping that must happen before Pods start.
- **Caveats:** hook resources are not part of the release manifest, so Helm does not
  track or garbage-collect them after they run; without a delete policy they pile up.
  A failed pre-install/pre-upgrade hook fails the whole release. Hook Pods must be
  idempotent because retries and rollbacks can run them again on the same cluster.
- **Tests:** `helm test <release>` runs Pods annotated `helm.sh/hook: test` in the
  release namespace and reports them as test suites. It proves connectivity from the
  cluster's point of view, not from a user's browser.

### Dependencies and OCI registries

Subcharts (for example a bundled Redis) are declared under `dependencies:` in
`Chart.yaml` with a version constraint and optional repository. `helm dependency
update` resolves them into `Chart.lock` and downloads `.tgz` files into `charts/`.
`helm dependency build` recreates `charts/` strictly from the lock file, which is
what CI should run.

Charts can be distributed through traditional HTTP repositories (`helm repo add`)
or as OCI artifacts in any container registry: `helm package`, `helm registry login`,
`helm push demo-app-0.1.0.tgz oci://registry.example.com/charts`, then `helm install
demo oci://registry.example.com/charts/demo-app --version 0.1.0`. OCI gives you the
registry's access control, retention and signing story instead of a bespoke chart
server.

### Helm security model

- **No Tiller.** Helm 2 ran a privileged cluster-side server called Tiller. Helm 3
  removed it; the client talks to the API server with your kubeconfig and RBAC.
  Consequence: `helm install` can create exactly what your identity can create, and
  a CI job needs a scoped ServiceAccount, not cluster-admin.
- **Release Secrets are readable data.** Anyone who can `get secrets` in the release
  namespace can decode the rendered manifest and values. Values containing passwords
  are stored in those Secrets (and in etcd) in plain text inside base64. Use an
  external secret store (External Secrets Operator, Vault, Sealed Secrets, SOPS) and
  never commit real secrets to `values.yaml` or pass them with `--set` (they also
  leak into shell history, process listings and CI logs).
- **`lookup` reads live objects at render time.** It is useful for reusing existing
  Secrets or cluster data, but it returns nothing under `helm template` and breaks
  GitOps dry runs; a chart whose output depends on cluster state is not deterministic.
- **Random and time-based functions** (`randAlphaNum`, `uuidv4`, `now`, `genCA`,
  `derivePassword`) produce different output on every render. That is occasionally
  intended (generate a password once and keep it), but it makes diffs noisy and
  upgrades non-reproducible unless the value is sticky.
- **Values schema** (`values.schema.json`) catches typos and wrong types before
  anything reaches the cluster.
- **Chart provenance** exists (`helm package --sign`, `helm verify`, `--verify` on
  install) and OCI registries add their own signing/scanning; either way, treat a
  chart from an untrusted registry as arbitrary YAML that will run in your cluster.

### When not to use Helm

- A single small app with one environment: plain manifests applied with `kubectl
  apply -f` or `kubectl apply -k` are simpler and show exactly what runs.
- Configuration differences only (replicas, tags, env patches) between environments:
  Kustomize is the better fit; adding a chart adds a rendering layer for no benefit.
- Operators and CRD-heavy projects often ship plain release manifests or OLM bundles;
  wrapping them in a chart can hide the CRD upgrade step Helm will not perform.
- If nobody will maintain the chart, an unmaintained chart is worse than copied YAML:
  it silently drifts from upstream. Prefer consuming a maintained community chart
  over writing a new one for common software.

### Kustomize: what it is and why it exists

**Kustomize** customises plain YAML without templates. A **base** directory holds the
shared manifests plus a `kustomization.yaml` listing them. An **overlay** directory
points at the base and adds environment-specific changes: a namespace, name prefix,
image tag, replica count, strategic-merge or JSON patches, generated ConfigMaps and
Secrets. `kustomize` is built into `kubectl`: `kubectl apply -k <dir>` builds and
applies, and `kubectl kustomize <dir>` builds and prints without touching a cluster.

Why it exists: templating (Helm, `envsubst`) makes manifests harder to read and
invalid YAML is easy to produce because the file is not YAML until rendered.
Kustomize starts from valid Kubernetes YAML and expresses differences declaratively,
so the base stays apply-able on its own and an overlay reads as "the base, plus
these changes".

### How Kustomize works

1. Read `resources` from the overlay's `kustomization.yaml`.
2. Load each referenced base (recursively); a base can itself have generators and
   transformers.
3. Apply generators: `configMapGenerator` creates a ConfigMap and appends a hash of
   its content to the name (`demo-config-<hash>`) unless `disableNameSuffixHash` is
   set. `secretGenerator` does the same for Secrets. A `nameReference` transformer
   rewrites references such as `envFrom.configMapRef.name` to the hashed name.
4. Apply patches to the resources **before** name and namespace transformations, so
   patch targets use base names. Patches can be strategic-merge or JSON 6902.
5. Apply transformers: `namespace`, `namePrefix`/`nameSuffix`, `labels`/
   `commonLabels`, `commonAnnotations`, `images`, `replicas`, `replacements`.
6. Emit the complete YAML stream. Nothing is stored in the cluster except the
   resulting objects; there is no release record.

The hash suffix is the Kustomize equivalent of Helm's checksum annotation: changing
the generated ConfigMap data changes its name, which changes the Pod template, which
triggers a Deployment rollout. The old ConfigMap is not deleted automatically.

| Field in `kustomization.yaml` | Effect |
|---|---|
| `resources` | Files or directories to include |
| `namespace` | Sets `metadata.namespace` on namespaced objects (the namespace must already exist when applying) |
| `namePrefix` / `nameSuffix` | Prefix or suffix every object name |
| `images` | Rewrites image name, tag or digest (`newName`, `newTag`, `digest`) |
| `replicas` | Overrides `spec.replicas` for a named Deployment/StatefulSet |
| `patches` | Inline or file patches against named objects (strategic merge or JSON 6902) |
| `configMapGenerator` / `secretGenerator` | Generate objects from literals, files or env files; `behavior` is `create`, `merge` or `replace` |
| `labels` / `commonAnnotations` | Add labels or annotations; `includeSelectors` controls selectors |
| `components` | Optional reusable groups of patches/transformers |
| `helmCharts` | Renders a Helm chart as a generator; requires standalone `kustomize build --enable-helm` (not `kubectl kustomize`) |

**When to use Kustomize:** environment differences over a shared base, GitOps
repositories where the rendered diff should be reviewable, patching a vendor's plain
manifests or a Helm chart's rendered output, keeping manifests valid YAML at rest.

**When not to use Kustomize:** distributing software to other teams (no packaging
format or dependency resolution), anything needing conditionals or loops (it has no
template logic; `replacements` covers only simple value copying), and cases where
non-trivial rendering must happen outside Kubernetes.

**Production caveats:** `kubectl apply -k` does not prune objects removed from the
overlay (use `kubectl apply -k --prune -l app.kubernetes.io/part-of=<label>` with a
consistent label, or a GitOps controller); changing a generator's data leaves the
old hashed object behind; `secretGenerator` is base64, not encryption; overlays that
patch by `name` silently stop working when the base is renamed; and a large overlay
chain becomes as hard to follow as a deeply nested chart.

### Helm vs Kustomize

| Dimension | Helm | Kustomize |
|---|---|---|
| Core idea | Templates plus values, packaged as a chart | Plain YAML plus patches, structured as base and overlays |
| Output validity | Templates are not valid YAML until rendered | Manifests are valid YAML at every layer |
| Conditionals and loops | Yes (Go templates, Sprig) | No |
| Distribution and versioning | Charts, SemVer, dependencies, OCI registries | No packaging or dependency manager |
| Release state and rollback | Yes — revisions stored as Secrets, `helm rollback` | No release state; rollback is re-applying an older commit |
| Change detection | `helm diff` plugin, `--dry-run` | Compare `kustomize build` output between commits |
| Config change rollout | Manual checksum annotation or reloader | Generated-name hash suffix by default |
| Hooks / tests | Yes (`helm.sh/hook`, `helm test`) | No lifecycle hooks |
| CRDs | `crds/` installed once, not upgraded | Just resources; you manage upgrades |
| Learning curve | Higher: templating, values model, release model | Lower: a few transformers and patch formats |
| Typical use | Installing third-party software; parameter-rich apps | Environment overlays for your own manifests |
| Secrets handling | Neither encrypts; use SOPS, Sealed Secrets, External Secrets | Same |

### Using Helm and Kustomize together

Three common patterns:

1. **Kustomize patches Helm-rendered YAML.** Run `helm template <release> <chart>
   -f values.yaml > rendered.yaml`, place it in a Kustomize base, and add overlays
   for per-environment patches (for example a nodeSelector or an annotation). You
   keep Kustomize's readable diffs and lose Helm's release tracking; manage the
   renders in Git and apply with `kubectl apply -k`.
2. **Kustomize's `helmCharts` generator.** `kustomize build --enable-helm` renders a
   chart declared in `kustomization.yaml` and passes it through transformers. Works
   with standalone Kustomize and with ArgoCD; `kubectl kustomize` does not support
   this inflator.
3. **GitOps controller.** ArgoCD understands both Helm charts (with values files or
   inline values) and Kustomize overlays, and applies its own pruning, health checks
   and sync waves. Flux splits the same concerns into `HelmRelease` and
   `Kustomization` resources. With a controller, the release history question moves
   from Helm to Git; hooks need attention because ArgoCD runs Helm hooks as sync
   hooks and `lookup` is unreliable during offline rendering.

Rule of thumb: use a maintained Helm chart for software you did not write; use
Kustomize for the small differences between your environments; if you already run a
GitOps controller, pick one mechanism per workload and avoid layering both unless
the upstream chart truly needs a patch.

### Common pitfalls

| Pitfall | What happens | Habit |
|---|---|---|
| Expecting `helm upgrade` to upgrade CRDs | CRDs under `crds/` are installed once and never upgraded | Install and upgrade CRDs as a separate step; mind conversion webhooks |
| Immutable fields | `spec.selector`, Service `clusterIP`, pod template volume modes and PVC size/access changes fail | Design stable selectors; delete and recreate only with a plan; `--force` does delete/recreate and is risky |
| Bad template indentation or quoting | Rendered YAML is invalid or a numeric tag loses its string type | Use `nindent` after `include`, `| quote` for tags and strings, always run `helm template` |
| Random or time functions | `helm upgrade` changes the manifest without any input change, causing endless rollouts | Use them only for sticky generated values; never for pass-through config |
| `lookup` in templates | `helm template` and offline GitOps renders return empty | Avoid `lookup` or guard it with a dry-run check |
| `--set` type coercion | Leading zeros vanish, booleans and numbers arrive with the wrong type | Prefer values files and `--set-string` |
| Values schema failure | Install/upgrade aborts with a validation error | Read the message; keep values aligned with `values.schema.json` |
| Kustomize patch target mismatch | Patch is ignored or errors "no matches for" | Target the base name before prefix; check `kubectl kustomize` output |
| Leftover generated objects | Old hashed ConfigMap stays after data changes | Prune with a GitOps controller or delete by hand |
| `--reuse-values` drift | Values from an old revision silently carry over | Pass the intended values explicitly on every upgrade |

## Steps

### Step 1 — Read the example chart

**What:** Inspect the chart used in this lab, `04-kubernetes/helm/config/demo-app/`.

**Why:** You cannot debug a chart you have not read. Knowing which values feed which
template is what turns "helm upgrade failed" into a specific fix.

**How:** The chart has `Chart.yaml`, `values.yaml`, `values-prod.yaml`, a
`templates/` directory with `_helpers.tpl`, `deployment.yaml`, `service.yaml`,
`configmap.yaml`, `NOTES.txt` and a test hook under `templates/tests/`.

```bash
find 04-kubernetes/helm/config/demo-app -type f | sort

# Metadata and default values
helm show chart 04-kubernetes/helm/config/demo-app
helm show values 04-kubernetes/helm/config/demo-app
```

Expected result: 9 files, including `.helmignore`; the chart shows `name: demo-app`,
`version: 0.1.0`, `appVersion: "1.27"`, and the values list `replicaCount`, `image`,
`service`, `config.greeting` and `resources`.

### Step 2 — Lint and render without a cluster

**What:** Run `helm lint --strict` and `helm template` on the chart.

**Why:** Linting catches malformed templates, missing values and schema violations
without a cluster. Rendering shows the exact YAML that install would send to the API
server — this is the first thing to check whenever a chart misbehaves.

**How:** `lint` parses every template and checks the chart structure; `template`
performs the full value merge and render but stops before the API server.

```bash
helm lint 04-kubernetes/helm/config/demo-app --strict

helm template demo-app 04-kubernetes/helm/config/demo-app --namespace helm-lab

# Only the Deployment, which shows the checksum annotation
helm template demo-app 04-kubernetes/helm/config/demo-app \
  --show-only templates/deployment.yaml
```

Expected result: lint reports `1 chart(s) linted, 0 chart(s) failed` (an `INFO` about
a missing icon is harmless). The rendered stream contains one ConfigMap, one Service,
one Deployment and the test hook Pod; names are `demo-app`, replicas are `2`, the
image is `nginx:1.27`, and the Deployment carries a `checksum/config` annotation.

### Step 3 — See values precedence

**What:** Render the same chart with defaults, with `values-prod.yaml`, and with an
extra `--set`.

**Why:** Most "why is this value not what I set?" questions are precedence questions.
Seeing the override order on a five-second render is faster than debugging it in a
cluster.

**How:** Each source overrides the previous one. `values.yaml` has `replicaCount: 2`;
`values-prod.yaml` sets 3; `--set` set 1.

```bash
CHART=04-kubernetes/helm/config/demo-app

helm template demo-app "$CHART" -s templates/deployment.yaml | grep 'replicas:'

helm template demo-app "$CHART" -f "$CHART/values-prod.yaml" \
  -s templates/deployment.yaml | grep 'replicas:'

helm template demo-app "$CHART" -f "$CHART/values-prod.yaml" --set replicaCount=1 \
  -s templates/deployment.yaml | grep 'replicas:'

# The greeting also changes between the two value sources
helm template demo-app "$CHART" -s templates/configmap.yaml | grep greeting
helm template demo-app "$CHART" -f "$CHART/values-prod.yaml" \
  -s templates/configmap.yaml | grep greeting
```

Expected result: `replicas:` is `2`, then `3`, then `1`; the greeting is `"hello
from the demo-app chart"` with defaults and `"hello from the production values
file"` with the prod file.

### Step 4 — Install the chart and inspect the release

**What:** Install the chart with `helm upgrade --install`, then inspect status,
history and the stored release Secret.

**Why:** `helm upgrade --install` is idempotent: it installs if the release is absent
and upgrades if it exists, which is what CI and GitOps wrappers should use.
Inspecting the release Secret shows where the "release state" actually lives and why
reading Secrets in a namespace is a privileged action.

**How:** `--create-namespace` creates `helm-lab` if missing; `--wait` blocks until
Deployments are available and Pods ready, then Helm writes revision 1.

```bash
./04-kubernetes/helm/scripts/helm-lab.sh install

helm status demo-app -n helm-lab
helm history demo-app -n helm-lab
helm list -n helm-lab

kubectl -n helm-lab get pods,svc,configmap
kubectl -n helm-lab get secrets -l owner=helm

# Decode one release Secret: the payload is base64(gzip(JSON)) and the Secret
# layer base64-encodes it once more.
kubectl -n helm-lab get secret sh.helm.release.v1.demo-app.v1 \
  -o jsonpath='{.data.release}' | base64 -d | base64 -d | gunzip | head -c 400
```

Expected result: `helm status` reports `STATUS: deployed` and revision 1; history has
one row; `kubectl` shows two Running/Ready Pods, the Service, the ConfigMap and a
Secret named `sh.helm.release.v1.demo-app.v1`; the decoded payload begins with JSON
describing the release (`"name":"demo-app"`, `"version":1`, chart metadata, values
and manifest).

### Step 5 — Upgrade, inspect history, roll back

**What:** Upgrade to the prod values file, verify the change, then roll back.

**Why:** This is the loop Helm exists for: change declared values, converge the
cluster, keep every revision, undo with one command. Rollback itself creates a new
revision rather than erasing history, so the audit trail survives.

**How:** `helm-lab.sh upgrade` runs `helm upgrade -f values-prod.yaml --wait` and
prints history. `helm-lab.sh rollback` runs `helm rollback` with no revision (the
previous revision). Because the prod values change the ConfigMap data, the checksum
annotation changes and the Deployment performs a rolling update.

```bash
./04-kubernetes/helm/scripts/helm-lab.sh upgrade

helm get values demo-app -n helm-lab
kubectl -n helm-lab get deploy demo-app -o jsonpath='{.spec.replicas}{"\n"}'
kubectl -n helm-lab rollout status deployment/demo-app

./04-kubernetes/helm/scripts/helm-lab.sh rollback

helm history demo-app -n helm-lab
kubectl -n helm-lab get deploy demo-app -o jsonpath='{.spec.replicas}{"\n"}'
```

Expected result: after the upgrade, history shows revision 2 `deployed`, the
replicas are `3`, and `rollout status` reports `successfully rolled out`. After the
rollback, history shows revision 3 described as a rollback of revision 1, the
replicas are back to `2`, and the Pods roll again because the Pod template returned
to its earlier checksum.

### Step 6 — Dry-run, wait and atomic upgrades

**What:** Preview changes without applying them and see what `--atomic` guards
against.

**Why:** `--dry-run` answers "what would change?" before it is too late. `--atomic`
turns a failed upgrade into an automatic rollback instead of leaving a half-updated
release in `failed` state.

**How:** `--dry-run` renders and shows the release manifest without creating objects
(use `--dry-run=server` on Helm 3.13+ to run through the API server's validation).
`--wait` makes Helm watch resources until they are ready; `--atomic` adds rollback on
failure or timeout.

```bash
helm upgrade demo-app 04-kubernetes/helm/config/demo-app \
  --namespace helm-lab -f 04-kubernetes/helm/config/demo-app/values-prod.yaml \
  --dry-run | head -n 40

# A deliberately bad upgrade: an image tag that does not exist. With --atomic,
# Helm times out waiting for the Pods and rolls back to the previous revision.
helm upgrade demo-app 04-kubernetes/helm/config/demo-app \
  --namespace helm-lab --set image.tag=does-not-exist \
  --wait --atomic --timeout 60s || true

helm history demo-app -n helm-lab
kubectl -n helm-lab get deploy demo-app -o jsonpath='{.spec.replicas}{"\n"}'
```

Expected result: the dry-run prints a rendered manifest with `# Source:
demo-app/templates/...` sections and makes no changes. The bad upgrade reports a
timeout or failure, and history shows the failed revision followed by a rollback
revision; the Deployment still runs the working image and the replica count is
unchanged. `helm history` may show the failed revision's status as `failed` (or
`superseded` after the rollback); either way the current revision is `deployed`.
Note that the rolled-back cleanup is why `--atomic` is worth the extra wait time in
production.

### Step 7 — Run the chart's test hook

**What:** Execute `helm test`.

**Why:** The test hook verifies in-cluster reachability of the Service, which is a
different path from `kubectl port-forward` on your laptop. It is also the simplest
place to see how hooks are annotated and cleaned up.

**How:** Helm creates the Pod from `templates/tests/test-connection.yaml` (annotated
`helm.sh/hook: test`) in the release namespace, waits for it to finish and prints
its logs. The `hook-delete-policy` removes the Pod after success.

```bash
helm test demo-app -n helm-lab
kubectl -n helm-lab get pods
```

Expected result: `helm test` reports a test suite with `STATUS: succeeded` and the
hook Pod is gone afterwards (or shows `Completed` briefly before deletion). The
two application Pods remain Running.

### Step 8 — Render Kustomize base and overlays

**What:** Build `04-kubernetes/kustomize/config/kustomize-demo/` without a cluster.

**Why:** `kubectl kustomize` is the ground truth for what `kubectl apply -k` sends.
Reading the rendered output first is how you catch wrong namespaces, prefixes and
patch targets before they reach a cluster.

**How:** `base/` holds the Deployment, Service and `kustomization.yaml` with a
generated ConfigMap. `overlays/dev/` and `overlays/prod/` reference `../../base` and
add namespace, prefix, replicas, image tag, a resource patch and a ConfigMap merge.

```bash
K=04-kubernetes/kustomize/config/kustomize-demo

kubectl kustomize "$K/base"

kubectl kustomize "$K/overlays/dev"

kubectl kustomize "$K/overlays/prod"

# The two environments differ only where they should
diff <(kubectl kustomize "$K/overlays/dev") \
     <(kubectl kustomize "$K/overlays/prod") || true
```

Expected result: base output has `demo-app` objects and a ConfigMap named
`demo-config-<hash>`. The dev output has namespace `dev`, names `dev-demo-app` and
`dev-demo-config-<hash>`, 1 replica, image `nginx:1.27-alpine`, a 25m/32Mi request
and the greeting from the dev overlay. The prod output uses namespace `prod`, prefix
`prod-`, 3 replicas, image `nginx:1.27`, 200m/256Mi requests and the prod greeting.
`kubectl kustomize` needs no cluster.

### Step 9 — Apply a Kustomize overlay and watch the hash change

**What:** Apply the dev overlay, check it, change a generated value, and apply again.

**Why:** This proves two production-relevant behaviours: overlays are self-contained
manifests, and generated ConfigMaps trigger rollouts when their content changes —
plus the caveat that the old hashed ConfigMap is left behind.

**How:** `kubectl apply -k` builds the overlay and applies it. The namespace named in
the overlay must exist first. `kubectl -n dev get configmap` shows the hash; edit the
greeting literal in `overlays/dev/kustomization.yaml` to a new value and re-apply.

```bash
kubectl create namespace dev

kubectl apply -k 04-kubernetes/kustomize/config/kustomize-demo/overlays/dev

kubectl -n dev get deploy,svc,pods,configmap
kubectl -n dev get deploy dev-demo-app -o jsonpath='{.spec.template.spec.containers[0].envFrom[0].configMapRef.name}{"\n"}'

# Check the app through a local port-forward (stop it with Ctrl-C)
kubectl -n dev port-forward svc/dev-demo-app 8080:80
# in a second terminal:
curl -s http://localhost:8080 | head -n 5
```

Then change one line in `04-kubernetes/kustomize/config/kustomize-demo/overlays/dev/kustomization.yaml`:

```yaml
      - greeting=hello from the dev overlay (v2)
```

Re-apply and inspect:

```bash
kubectl apply -k 04-kubernetes/kustomize/config/kustomize-demo/overlays/dev

kubectl -n dev get configmap
kubectl -n dev get deploy dev-demo-app -o jsonpath='{.spec.template.spec.containers[0].envFrom[0].configMapRef.name}{"\n"}'
kubectl -n dev rollout status deployment/dev-demo-app
```

Expected result: the first apply creates `dev-demo-app` (1/1 ready), the Service and
one hashed ConfigMap; the Deployment's `configMapRef.name` matches the hashed name.
After the edit and re-apply there are two ConfigMaps — the old hash and a new one —
the Deployment references the new hash and rolls out new Pods. The old ConfigMap is
not removed by `kubectl apply -k`; delete it manually or let a GitOps controller
prune it. Revert the greeting edit afterwards if you keep the repo clean.

### Step 10 — Clean up

**What:** Remove the lab release and the dev overlay objects.

**Why:** Helm releases and namespaces left behind hide future lab failures (a
leftover `demo-app` release makes a later `helm install` fail with "already exists").
Cleaning up also shows what `helm uninstall` does and does not delete.

**How:** `helm uninstall` deletes the release's objects and (by default) its history
Secrets; `--keep-history` would retain the Secrets. `kubectl delete -k` deletes the
objects rendered from the current overlay — which includes only the current hashed
ConfigMap.

```bash
./04-kubernetes/helm/scripts/helm-lab.sh uninstall

# helm uninstall removes the release history unless --keep-history was used
helm list -n helm-lab
kubectl -n helm-lab get secrets -l owner=helm

kubectl delete -k 04-kubernetes/kustomize/config/kustomize-demo/overlays/dev
kubectl -n dev get configmap

# Delete any leftover old-hash ConfigMap by name, then the lab namespace
kubectl -n dev delete configmap <old-hash-name>
kubectl delete namespace dev
```

Expected result: `helm list -n helm-lab` is empty (the namespace itself stays), no
`owner=helm` Secrets remain, the dev Deployment and Service are gone, and the old
hashed ConfigMap disappears only when you delete it explicitly or remove the
namespace.

## Skeptical Q&A

**1. Helm only renders YAML — why not run `helm template` and `kubectl apply` the output?**
You can, and some GitOps setups do exactly that. You lose release history, `helm
rollback`, hooks and `helm test`, and you own pruning and ordering. That trade is
reasonable when Git is your source of truth and a controller applies rendered output;
it is a bad trade if you wanted Helm's lifecycle features, because you have replaced
them with nothing.

**2. The release state is "just Secrets" — can I edit or delete them to fix a broken release?**
Do not edit them. Helm compares the previous revision, the new manifest and the live
object during upgrades; a hand-edited Secret desyncs history from reality. A release
stuck in `pending-upgrade` after a crashed client is usually fixed by inspecting
`helm history`, then `helm rollback` (or, if truly wedged, deleting the pending
release Secret after confirming nothing is still changing the cluster). Deleting
release Secrets with `helm uninstall` semantics in mind also deletes your rollback
history.

**3. Where do secrets passed with `--set` or stored in `values.yaml` end up?**
In the values and rendered manifest recorded in the release Secret in the release
namespace, in etcd, in `helm get values` output for anyone who can read it, in shell
history or CI logs, and possibly in the process table while the command runs. Base64
is encoding, not encryption. Use an external secret store and reference existing
Secrets from the chart instead of templating credentials.

**4. Does `helm upgrade` upgrade CRDs?**
No. Files in `crds/` are installed before templates on first install and are never
upgraded, templated or deleted by Helm. New fields or schema versions require a
separate CRD upgrade step (apply the new CRD manifests yourself or through a
dedicated process), then upgrade the chart. Plan for conversion webhooks before
changing a stored version.

**5. Why does `helm upgrade` fail with "field is immutable"?**
Some fields cannot be patched in place — a Deployment's `spec.selector`, a Service's
`clusterIP`, persistent volume claim size/access changes depending on the storage
driver, and more. Helm uses patch, not replace, on upgrade. Fix the chart or values so
the field never needs changing; if you must recreate, do it deliberately (delete and
reinstall, or `helm upgrade --force`, which deletes and recreates affected resources
and causes downtime).

**6. Why did my Pods restart on an upgrade where no value changed?**
Likely a non-deterministic template: `now`, `randAlphaNum`, `uuidv4`, `genCA`, or a
`lookup` that returned a different live value. Another possibility is the chart's
checksum annotation picking up a generated ConfigMap/Secret whose content changes
each render. Render twice (`helm template ... | sha256sum` both times) and diff; if
the hashes differ, the template is not idempotent and GitOps will show drift forever.

**7. Is Kustomize a Helm replacement?**
It replaces Helm for *configuration customisation* and for teams that prefer plain
YAML. It does not replace chart packaging, dependency management, release history or
hooks. A vendor shipping software as a Helm chart is not something Kustomize can
consume without rendering the chart first.

**8. Why was my Kustomize patch silently ignored?**
Most often the patch's `metadata.name` uses the final prefixed name instead of the
base name, or the `kind`/`apiVersion` does not match. Patches run before `namePrefix`,
`nameSuffix` and `namespace`. For JSON 6902 patches, a wrong path fails loudly; for
strategic-merge patches that match no object, Kustomize may error with "no matches
for" or, in some fields, simply merge nothing useful. Render with `kubectl kustomize`
and check the target object.

**9. Why are there multiple ConfigMaps after I changed a value?**
`configMapGenerator` (and `secretGenerator`) adds a content hash to the name, and
Kustomize never prunes. Each content change creates a new object and leaves the old
one. That is the intended rollout mechanism. Clean up with a GitOps controller that
prunes, or delete old hashes; alternatively set `generatorOptions.disableNameSuffixHash:
true` and manage rollouts yourself with a checksum annotation.

**10. How do I keep secrets out of Git with Helm or Kustomize?**
Neither tool encrypts anything. Options: encrypt the file with SOPS (age or KMS) and
decrypt in the cluster/controller, use Sealed Secrets or the External Secrets
Operator, or have the chart reference a pre-existing Secret and let a separate
process create it. `secretGenerator` is only base64 and belongs nowhere near a public
repository.

**11. Can I use these with ArgoCD or Flux?**
Yes. ArgoCD natively renders Helm (values from files or the Application spec) and
Kustomize, and adds pruning, sync waves and health assessment. Flux uses `HelmRelease`
for charts and `Kustomization` for overlays. Caveats: templating that depends on live
cluster state (`lookup`) breaks offline rendering, Helm hooks map onto the
controller's hook/phase model and can behave differently, and CRDs in `crds/` still
need a deliberate upgrade story.

**12. What changed from Helm 2 to Helm 3, and why does it matter?**
Helm 2 ran Tiller, a cluster-wide privileged component that held all release state in
ConfigMaps. Helm 3 removed Tiller, uses the caller's kubeconfig and RBAC, stores
release state in Secrets in the release's own namespace, and uses three-way merge
patches on upgrade. The practical rule: scope the identity that runs Helm to the
namespaces it deploys, and remember that identity can read those release Secrets.

## Verify

```bash
# Static validation — no cluster required
helm lint 04-kubernetes/helm/config/demo-app --strict
helm template demo-app 04-kubernetes/helm/config/demo-app -f 04-kubernetes/helm/config/demo-app/values-prod.yaml >/dev/null
kubectl kustomize 04-kubernetes/kustomize/config/kustomize-demo/base >/dev/null
kubectl kustomize 04-kubernetes/kustomize/config/kustomize-demo/overlays/dev >/dev/null
kubectl kustomize 04-kubernetes/kustomize/config/kustomize-demo/overlays/prod >/dev/null

# Cluster state while the Helm lab release is installed (before Step 10)
helm list -n helm-lab
helm history demo-app -n helm-lab
kubectl -n helm-lab get pods,svc,configmap
kubectl -n helm-lab get secret sh.helm.release.v1.demo-app.v1 -o jsonpath='{.type}{"\n"}'
```

Expected result: lint passes with zero failures; all renders succeed and produce
valid YAML; the installed release shows `deployed` history entries, two or three
Ready Pods depending on revision, and a Secret of type `helm.sh/release.v1`.
For the Kustomize lab, `kubectl -n dev get deploy dev-demo-app -o jsonpath='{.spec.replicas}'`
returns `1` and the Deployment's `configMapRef.name` equals a ConfigMap displayed by
`kubectl -n dev get configmap`.

## Troubleshooting

| Symptom | Likely cause | Diagnose | Fix |
|---|---|---|---|
| `helm lint` fails with `function "..." not defined` or `unexpected EOF` | Template syntax error, helper name typo, missing `end` | Read the file and line from the lint output; render just that file with `helm template -s templates/<file>.yaml` | Fix the template or helper name; remember `include` returns a string that needs `nindent`/`indent` |
| Rendered YAML has a field at the wrong level or `error converting YAML to JSON` | Bad indentation after `toYaml` or `include` | `helm template` and read the rendered block; compare with `kubectl explain` | Use `nindent N` with the correct indentation column; `toYaml .Values.x \| nindent 12` |
| `values don't meet the specifications of the schema` | A value has the wrong type or a missing required key | Print the schema with `helm show values` / read `values.schema.json` and the error path | Fix the values file; quote strings, check types |
| `Error: release: already exists` on `helm install` | The release name is already used in that namespace | `helm list -n <ns> -a` | Use `helm upgrade --install`, or choose another name, or `helm uninstall` first |
| `another operation (install/upgrade/rollback) is in progress` | A previous Helm run was interrupted, leaving a `pending-*` revision | `helm history <release> -n <ns>`; check whether resources are still changing | Run `helm rollback` to a good revision, or delete the pending release Secret when no operation is running |
| `UPGRADE FAILED: cannot patch "..." ... field is immutable` | The chart or values changed an immutable field (selector, clusterIP, etc.) | `helm get manifest` and compare with `helm template`; `kubectl diff` | Restore the immutable field to its original value; recreate the object if a change is unavoidable |
| `no matches for kind "..." in version "..."` | CRD not installed, wrong `apiVersion`, or CRD lives only in `crds/` of a chart never installed | `kubectl api-resources \| grep <kind>`; `kubectl get crd` | Install or upgrade the CRD separately before the chart |
| `helm upgrade` times out with `--wait` / `--atomic` | Pods are not becoming Ready (image, probe, resources, ConfigMap) | `kubectl -n <ns> get pods`, `describe`, logs | Fix the underlying Pod problem; `--atomic` has already rolled back; check the failed revision with `helm get manifest --revision N` (Helm stores failed revisions for `--atomic` upgrades only when status is recorded) |
| `lookup` returns nothing during `helm template` | `lookup` is disabled without a live cluster connection | Search templates for `lookup` | Guard it or remove cluster-state dependencies from the chart |
| `kubectl kustomize` says `no such file or directory` | Wrong relative path in `resources`, `patches` or `-k` | Check paths relative to the `kustomization.yaml` that names them | Fix the path; overlay paths start `../../base` from `overlays/<env>/` |
| `kubectl kustomize` reports a patch matches no resource | Patch target name/kind/apiVersion does not match the base, or uses the prefixed name | Render the base and compare names; look at the patch `metadata.name` | Target the base name and kind; patches run before `namePrefix` |
| `resource ... appears 2 times` or duplicate IDs | Two resources with the same group/version/kind/namespace/name in one build | Read the two IDs in the error | Rename one resource or remove a duplicate from `resources` |
| Kustomize generated ConfigMap name changes, Pods not rolling out | Deployment references a hard-coded name or uses `env` values not rewritten | Compare rendered Deployment with the new ConfigMap name | Reference the generator by its base name (`demo-config`) and let nameReference rewrite it |
| `helm push` returns 401/403 on an OCI registry | Not logged in, or token lacks push scope | `helm registry login` and check registry permissions | Log in again; use a robot account scoped to the repository |
| `helm repo` chart not found after adding the repo | Local index is stale | `helm repo list`, `helm search repo <name>` | `helm repo update`, then retry |

## Check yourself

**Q1. What is the difference between a chart and a release?**
A chart is the reusable package (templates plus default values). A release is one
installed instance of that chart, in a namespace, with specific values and a history
of revisions stored as Secrets.

**Q2. List the values precedence from lowest to highest.**
Chart `values.yaml`, then parent-chart values for subcharts, then `-f` files in
command-line order, then `--set`/`--set-string`/`--set-file` in command-line order.

**Q3. Where does Helm 3 store release state, and what is the security consequence?**
In Secrets named `sh.helm.release.v1.<release>.v<revision>` in the release namespace.
Anyone with `get secrets` there can read the rendered manifests and values, so those
Secrets and anything passed via values must not contain unprotected credentials.

**Q4. What does `--atomic` do that `--wait` does not?**
`--wait` only blocks until resources are ready or the timeout expires. `--atomic`
also rolls back (and on install, cleans up) when the wait fails.

**Q5. Why does `helm upgrade` not install a new CRD version, and what should you do?**
Helm applies `crds/` only during install and never upgrades or deletes them. Upgrade
CRDs with a separate, deliberate step (apply the new CRD manifests, handle storage
version conversion) before upgrading the chart.

**Q6. How does Kustomize trigger a Pod rollout when ConfigMap data changes?**
`configMapGenerator` appends a content hash to the generated object's name, and
nameReference rewrites the Deployment's reference to that new name, changing the Pod
template. The old hashed ConfigMap is not removed automatically.

**Q7. When would you choose Kustomize over Helm, and vice versa?**
Kustomize for environment-specific overlays over plain manifests you own, with
reviewable diffs and no packaging needs. Helm for distributing or consuming packaged
software, dependency management, release history/rollback, hooks and tests.

**Q8. Name two template behaviours that make a chart non-idempotent.**
Any of: `now`, `randAlphaNum`/`uuidv4`/`genCA`, or `lookup` returning live cluster
data. Rendering the same inputs twice produces different manifests, causing spurious
rollouts and GitOps drift.

## References

- Official docs: [Helm documentation](https://helm.sh/docs/)
- Official docs: [Helm charts](https://helm.sh/docs/topics/charts/)
- Official docs: [Chart template guide](https://helm.sh/docs/chart_template_guide/)
- Official docs: [Best practices for charts](https://helm.sh/docs/chart_best_practices/)
- Official docs: [Helm hooks](https://helm.sh/docs/topics/charts_hooks/)
- Official docs: [Chart tests](https://helm.sh/docs/topics/chart_tests/)
- Official docs: [Helm dependencies](https://helm.sh/docs/topics/charts/#chart-dependencies)
- Official docs: [Helm registries (OCI)](https://helm.sh/docs/topics/registries/)
- Official docs: [Helm security](https://helm.sh/docs/topics/security/)
- Official docs: [Helm values schema](https://helm.sh/docs/topics/charts/#schema-files)
- Official docs: [Kustomize documentation](https://kubectl.docs.kubernetes.io/guides/introduction/kustomize/)
- Official docs: [Kustomize bases and overlays](https://kubernetes.io/docs/tasks/manage-kubernetes-objects/kustomization/)
- Official docs: [Declarative object configuration](https://kubernetes.io/docs/tasks/manage-kubernetes-objects/declarative-config/)
- Official docs: [Argo CD Helm support](https://argo-cd.readthedocs.io/en/stable/user-guide/helm/) · [Argo CD Kustomize support](https://argo-cd.readthedocs.io/en/stable/user-guide/kustomize/)
- Official docs: [Flux HelmRelease](https://fluxcd.io/flux/components/helm/helmreleases/) · [Flux Kustomization](https://fluxcd.io/flux/components/kustomize/kustomizations/)
- Related guide: [Workloads and controllers](../../workloads/docs/03-workloads-and-controllers.md) · [Networking](../../networking/docs/06-networking.md) · [RBAC, service accounts and certificates](../../rbac/docs/10-rbac-service-accounts-certificates.md) · [Troubleshooting and operations](../../operations/docs/13-troubleshooting-and-operations.md)
