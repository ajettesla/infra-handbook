# 03 · Search, inspect and pull a version

> **Draft lab** · Helm 4 · Bash · Run from the checkout root with the [course variables](00-start.md) · Live test pending

Use an approved chart repository. Here the Minikube lab examines Bindplane's HTTP chart index over HTTPS. It downloads files only. Check the domain, maintainer, dependencies, signatures, cluster requirements and target support before deployment. Confirm the name `bp-lab` is unused.

## Lab

```bash
helm repo add bp-lab https://observiq.github.io/bindplane-op-helm
helm repo update bp-lab
helm search repo bp-lab/bindplane --versions | head
read -r -p 'Approved chart version from the list: ' BPV
export BPV
helm show chart bp-lab/bindplane --version "${BPV:?}"
helm show values bp-lab/bindplane --version "$BPV" > "$LAB/bp-defaults.yaml"
helm pull bp-lab/bindplane --version "$BPV" --destination "$LAB"
helm pull bp-lab/bindplane --version "$BPV" --untar --untardir "$LAB/src"
helm show readme "$LAB/src/bindplane" | head -50
```

## Read the result and recover

Compare the version column to Chart.yaml and the application version to image settings. A chart version such as 1.36.3 can refer to a different application version. Record the actual pair. Search reads cached metadata, while pull must fetch the archive. If only pull fails, check the archive URL, proxy and CA separately. Keep these files for lesson 21. Afterward `helm repo remove bp-lab` removes only this new alias.

## Reference

[Technical documentation](https://helm.sh/docs/topics/chart_repository/)

[Course index](00-start.md) · [02 · Find repository indexes, cache and downloads](02-local-state.md) · [04 · Read a chart like a project](04-anatomy.md)
