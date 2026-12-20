# 18 · Automate checks and release promotion

> **Draft lab** · Helm 4 · Bash · Run from the checkout root with the [course variables](00-start.md) · Live test pending

Keep one reviewed package across environments and change only approved inputs. Store its checksum, chart version, application image digest and dependencies. A GitOps controller [service that reconciles cluster state with a Git revision] and a manual Helm session should never compete to own the same release.

## Lab

```bash
bash 04-kubernetes/helm/scripts/helm-lab.sh lint
bash 04-kubernetes/helm/scripts/helm-lab.sh template > "$LAB/render-check.yaml"
helm lint "$CHART" --strict -f "$CHART/values-prod.yaml"
if helm template invalid "$CHART" --set service.port=70000 >/dev/null 2>&1; then
  echo 'Unexpected acceptance of invalid port' >&2
  false
fi
```

## Read the result and recover

The negative check should reject a port above 65535. Compare the two renderings and validate against target APIs with server dry-run. In a disposable cluster, install, test, change the values, test again, restore the prior revision and uninstall. Keep anonymized results and events. The repository workflow separates render checks from live tests.

For GitOps, pin the package, review the diff, merge only approved changes, then observe controller conditions and application health. To recover, revert the desired version through the same owner. A manual rollback can be immediately overwritten by reconciliation.

## Reference

[Technical documentation](https://helm.sh/docs/topics/chart_tests/)

[Course index](00-start.md) · [17 · Separate deployment and runtime permissions](17-permissions.md) · [19 · Move a Helm 3 workflow to Helm 4](19-helm-versions.md)
