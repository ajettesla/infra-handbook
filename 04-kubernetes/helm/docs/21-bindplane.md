# 21 · Deploy and verify a single Bindplane server

> **Draft lab** · Helm 4 · Bash · Run from the checkout root with the [course variables](00-start.md) · Live test pending

Use the package inspected in lesson 03. Confirm the current [vendor instructions](https://docs.bindplane.com/deployment/kubernetes/server/installation/single-instance), supported cluster, licensing, storage class, available CPU and memory. Minikube is a practice target. A single StatefulSet uses persistent local database storage. An HA deployment needs its own supported database and event bus design.

Open `$LAB/bp-defaults.yaml` and the extracted chart. Prepare `$LAB/private.yaml` with mode 0600 outside Git. For a chart following the documented single-instance layout set backend.type to bbolt, size backend.bbolt.volumeSize against the available disk and set the required resources. Supply the administrator identity and unique private session settings through the supported secret mechanism for that version. If inline values are required, restrict access to Helm history too. Never publish the private file.

## Lab

```bash
pkg="$LAB/bindplane-${BPV:?}.tgz"
helm show chart "$pkg"
kubectl --context "$CTX" get storageclass
kubectl --context "$CTX" describe nodes | grep -A7 Allocatable
# Stop before install if any required input or capacity is missing.
test -s "$LAB/private.yaml" && helm lint "$LAB/src/bindplane" -f "$LAB/private.yaml"
helm template bp "$pkg" -n bp-lab -f "$LAB/private.yaml" > "$LAB/bp-rendered.yaml"
grep -E '^kind:|^[[:space:]]*image:' "$LAB/bp-rendered.yaml"
# Only after manual review, on an unused lab namespace
helm upgrade --install bp "$pkg" --kube-context "$CTX" -n bp-lab \
  --create-namespace -f "$LAB/private.yaml" --wait --timeout 10m
kubectl --context "$CTX" -n bp-lab get pods,svc,pvc
kubectl --context "$CTX" -n bp-lab get events --sort-by=.metadata.creationTimestamp
```

## Read the result and recover

Check PVC Bound, Pod Ready and the actual Service port. Use `kubectl --context handbook -n bp-lab port-forward svc/NAME 18080:PORT` with the observed name and port. Sign in locally using the configured scheme. Inspect the server Pod logs and test an authorized collector sending a synthetic event. Follow it to the destination. A working UI alone does not prove ingestion.

Record image versions and verify an application-consistent backup before upgrading. Rehearse a supported upgrade with explicit values and compare collector status, history and received timestamps. Use Helm rollback only when the previous application supports the stored data format. Stop the forward, uninstall bp in bp-lab after approval and check any retained PVCs. Preserve data until recovery is proven. See the [Bindplane operations guide](../../../08-security/siem/bindplane/docs/01-bindplane-field-guide.md).

## Reference

[Technical documentation](https://docs.bindplane.com/deployment/kubernetes/server/installation/single-instance)

[Course index](00-start.md) · [20 · Trace a release from CLI to container logs](20-diagnostics.md)
