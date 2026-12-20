# 05 · Render and validate before install

> **Draft lab** · Helm 4 · Bash · Run from the checkout root with the [course variables](00-start.md) · Live test pending

Rendering [turning templates and values into concrete YAML] can run locally. The local renderer has simulated API capabilities. Server dry-run checks the target cluster, including permissions and applicable admission policies [checks before accepting an object]. Use only harmless sample values in debug output.

## Lab

```bash
helm lint "$CHART" --strict
helm template "$REL" "$CHART" -n "$NS" > "$LAB/default.yaml"
helm template second "$CHART" -n "$NS" --show-only templates/service.yaml
helm template "$REL" "$CHART" --kube-version 1.34.0 --api-versions example.test/v1 | grep '^kind:'
helm install preview "$CHART" --dry-run=client --hide-secret -n "$NS"
kubectl --context "$CTX" create namespace "$NS"
helm install preview "$CHART" --dry-run=server --hide-secret --kube-context "$CTX" -n "$NS"
```

## Read the result and recover

Use a fresh namespace. Stop if it already belongs to someone else. The second release gets a distinct name and selector. No preview release should appear in `helm list`. If the server rejects an object that renders locally, compare installed APIs, namespace policy, webhook responses and user permissions. A template using `lookup` may render differently when it can reach the API. Keep the new namespace for the next lesson.

## Reference

[Technical documentation](https://helm.sh/docs/helm/helm_template/)

[Course index](00-start.md) · [04 · Read a chart like a project](04-anatomy.md) · [06 · Install two independent releases](06-first-release.md)
