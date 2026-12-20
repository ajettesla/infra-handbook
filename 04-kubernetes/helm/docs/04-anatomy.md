# 04 · Read a chart like a project

> **Draft lab** · Helm 4 · Bash · Run from the checkout root with the [course variables](00-start.md) · Live test pending

Start at Chart.yaml. API v2 describes the chart format. It is distinct from Kubernetes resource API versions and from the Helm CLI major version. Values supply data. Go templates emit YAML. Named helpers create consistent names and labels across files.

## Lab

```bash
ls -la "$CHART"
helm show chart "$CHART"
helm show values "$CHART"
cat "$CHART/templates/_helpers.tpl"
cat "$CHART/templates/service.yaml"
grep -nE 'Values|include|checksum' "$CHART/templates/deployment.yaml"
```

## Read the result and recover

Trace `service.port` to the Service, `targetPort: http` to the named container port and the HTTP probe to the container. Find the greeting in the ConfigMap and the matching environment variable. Stock nginx still serves its own page. Injecting a variable alone does not rewrite HTML.

`values.schema.json` restricts inputs. `templates/NOTES.txt` supplies instructions. Test hooks live in templates/tests. Optional `charts/` holds dependencies and `crds/` holds custom API definitions. If two objects disagree on names, trace both to the same helper. Work on a private copy for edits.

## Reference

[Technical documentation](https://helm.sh/docs/topics/charts/)

[Course index](00-start.md) · [03 · Search, inspect and pull a version](03-repositories.md) · [05 · Render and validate before install](05-rendering.md)
