# 11 · Lock a local subchart and rebuild

> **Draft lab** · Helm 4 · Bash · Run from the checkout root with the [course variables](00-start.md) · Live test pending

A parent chart can install another chart as a dependency. Use an alias [local name] to group its values. A condition can switch a child on or off. Tags group multiple children. Values under global are visible to children. Library charts share templates without deploying workloads.

## Lab

```bash
mkdir -p "$LAB/parent"
cp -R "$CHART" "$LAB/child"
cat > "$LAB/parent/Chart.yaml" <<'EOF'
apiVersion: v2
name: parent
version: 0.1.0
dependencies:
  - name: demo-app
    alias: web
    version: "0.1.0"
    repository: "file://../child"
    condition: web.enabled
EOF
printf 'web:\n  enabled: true\n  replicaCount: 1\n' > "$LAB/parent/values.yaml"
helm dependency update "$LAB/parent"
helm dependency list "$LAB/parent"
helm dependency build "$LAB/parent"
helm template lab "$LAB/parent" | grep replicas
helm template lab "$LAB/parent" --set web.enabled=false
```

## Read the result and recover

Expect one replica with the child enabled and no application resources when disabled. Update resolves constraints and writes Chart.lock. Build uses an existing lock to reconstruct dependencies. Without a lock it behaves like update. Review lock changes, keep the matching package and record file hashes for offline use. For a file dependency preserve the source and avoid changing its contents under a reused version.

## Reference

[Technical documentation](https://helm.sh/docs/helm/helm_dependency/)

[Course index](00-start.md) · [10 · Build and test a minimal application chart](10-author.md) · [12 · Upgrade and account for every change](12-upgrade.md)
