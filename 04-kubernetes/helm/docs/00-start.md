# 00 · From chart to running application

> **Draft lab** · Helm 4 · Bash · Run from the checkout root · Live test pending

A chart [package of Kubernetes templates and default values] describes an application. A release [one named installation in a namespace] records the chart, inputs and rendered objects for each revision [saved change]. Helm talks to the Kubernetes API using your kubeconfig [cluster connection settings]. A Deployment asks controllers to create Pods. A Service finds ready Pods by label. These steps can fail independently.

Open Bash at the repository root. Set these variables again whenever you start a shell. The early file exercises work without a cluster. Use a separate disposable Minikube profile for every command that changes cluster state.

[Open the demo chart](https://github.com/ajettesla/infra-handbook/tree/main/04-kubernetes/helm/config/demo-app) · [Read the lab helper](https://github.com/ajettesla/infra-handbook/blob/main/04-kubernetes/helm/scripts/helm-lab.sh)

## Lab

```bash
export CHART="$PWD/04-kubernetes/helm/config/demo-app"
export NS=helm-lab REL=demo-app CTX=handbook
umask 077
export LAB="$(mktemp -d)"
test -s "$CHART/Chart.yaml" && cat "$CHART/Chart.yaml"
printf 'Private working directory %s\n' "$LAB"
```

## Read the result and recover

Expect an application chart named demo-app. Read `version` for the chart and `appVersion` for the advertised application. The image actually used is in the Deployment. A missing file usually means the shell started in a different directory.

Keep this shell for the course. Each exercise specifies its cleanup. Review and remove the private work directory after the labs. Use only synthetic inputs because rendered files and Helm history may retain values. A successful render establishes what Helm would request. Readiness, application tests and logs establish what happened.

## Learning order

- [01 · Install Helm and select Minikube](01-setup.md)
- [02 · Find repository indexes, cache and downloads](02-local-state.md)
- [03 · Search, inspect and pull a version](03-repositories.md)
- [04 · Read a chart like a project](04-anatomy.md)
- [05 · Render and validate before install](05-rendering.md)
- [06 · Install two independent releases](06-first-release.md)
- [07 · Predict merged values and validate types](07-values.md)
- [08 · Practice Go template scope and whitespace](08-templates.md)
- [09 · Design names, labels and stable selectors](09-helpers.md)
- [10 · Build and test a minimal application chart](10-author.md)
- [11 · Lock a local subchart and rebuild](11-dependencies.md)
- [12 · Upgrade and account for every change](12-upgrade.md)
- [13 · Recover a failed revision and remove a release](13-rollback.md)
- [14 · Run tests and manage hooks and CRDs](14-hooks.md)
- [15 · Package, sign and distribute charts](15-distribute.md)
- [16 · Prepare a repeatable offline installation](16-offline.md)
- [17 · Separate deployment and runtime permissions](17-permissions.md)
- [18 · Automate checks and release promotion](18-delivery.md)
- [19 · Move a Helm 3 workflow to Helm 4](19-helm-versions.md)
- [20 · Trace a release from CLI to container logs](20-diagnostics.md)
- [21 · Deploy and verify a single Bindplane server](21-bindplane.md)

## Reference

[Technical documentation](https://helm.sh/docs/intro/using_helm/)

[01 · Install Helm and select Minikube](01-setup.md)
