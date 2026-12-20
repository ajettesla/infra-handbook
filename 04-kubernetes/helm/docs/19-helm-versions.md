# 19 · Move a Helm 3 workflow to Helm 4

> **Draft lab** · Helm 4 · Bash · Run from the checkout root with the [course variables](00-start.md) · Live test pending

Inventory installed plugins, SDK users, subprocess calls, release storage, kubeconfig and the list of managed resources. Use separate executables and config directories for the comparison. The [original Helm 3 guide](12-helm-and-kustomize.md) remains available for older labs.

## Lab

```bash
helm version --short
helm plugin list
helm upgrade --help | grep -E 'atomic|rollback-on-failure|server-side|wait|force'
helm install --help | grep -E 'dry-run|wait|server-side'
helm template "$REL" "$CHART" -n "$NS" > "$LAB/v4.yaml"
```

## Read the result and recover

Compare this file with output from the pinned v3 client using the same values. Helm 4 introduces server-side apply [the API server tracks field owners] by default for new installs. Existing releases may retain previous behavior. Inspect managedFields during a test upgrade. Resolve ownership before using any force option.

Review v3 `--atomic` uses against Helm 4 `--rollback-on-failure`. Check watcher, legacy and hook-only wait choices in local help. Verify install failure and upgrade failure separately. Helm 4 changes plugin packaging and verification. Use trusted compatible plugins and test any post-renderer [program changing manifests after rendering]. Preserve the known working client until rollback and history access have been exercised.

## Reference

[Technical documentation](https://helm.sh/docs/plugins/migrate/)

[Course index](00-start.md) · [18 · Automate checks and release promotion](18-delivery.md) · [20 · Trace a release from CLI to container logs](20-diagnostics.md)
