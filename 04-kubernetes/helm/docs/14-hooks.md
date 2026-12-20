# 14 · Run tests and manage hooks and CRDs

> **Draft lab** · Helm 4 · Bash · Run from the checkout root with the [course variables](00-start.md) · Live test pending

A hook [resource started at a release lifecycle event] can run a check or a preparation Job. The test Pod uses cluster DNS and HTTP to reach the Service from inside the namespace. It has a separate lifecycle. A successful upgrade alone does not execute this test.

## Lab

```bash
cat "$CHART/templates/tests/test-connection.yaml"
helm get hooks "$REL" --kube-context "$CTX" -n "$NS"
helm test "$REL" --logs --timeout 90s --kube-context "$CTX" -n "$NS"
kubectl --context "$CTX" -n "$NS" get pods,endpointslices
helm show crds "$CHART"
```

## Read the result and recover

Expect HTTP output. The hook deletion policy removes a successful test Pod. A failed Pod may remain. Inspect its events and logs, correct the Service or selector and run the test again. Hook ordering starts with lower weights. Keep migrations repeatable and give Jobs an explicit cleanup policy.

A CRD [custom resource definition] registers an API type cluster-wide. This chart has none. For charts that do, review `crds/` separately. Helm installs missing definitions before dependent resources and skips existing ones. Plan upgrades, backups and removal separately with the API owner. A dry-run cannot register a missing type for subsequent validation.

## Reference

[Technical documentation](https://helm.sh/docs/topics/charts_hooks/)

[Course index](00-start.md) · [13 · Recover a failed revision and remove a release](13-rollback.md) · [15 · Package, sign and distribute charts](15-distribute.md)
