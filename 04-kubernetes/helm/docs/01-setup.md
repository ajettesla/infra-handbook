# 01 · Install Helm and select Minikube

> **Draft lab** · Helm 4 · Bash · Run from the checkout root with the [course variables](00-start.md) · Live test pending

On Linux x86-64 with curl, tar and sha256sum, select a reviewed Helm 4 release from the official release page. This example pins the CLI. Compare the digest [file fingerprint] with the release listing from a trusted channel. A checksum downloaded beside the archive only checks transfer integrity. Verify the release signature against an independently trusted signer when required.

Install kubectl and Minikube first using the [cluster guide](../../installation/docs/02-installation-and-cluster-lifecycle.md). A Minikube profile names a separate local cluster. Check for an existing profile before creating one.

## Lab

```bash
v=v4.3.3
a=helm-$v-linux-amd64.tar.gz
(
  set -eu
  cd "$LAB"
  curl -fsSLO "https://get.helm.sh/$a"
  curl -fsSLO "https://get.helm.sh/$a.sha256sum"
  sha256sum -c "$a.sha256sum"
  tar -xzf "$a" linux-amd64/helm
)
# Continue only after successful verification.
export PATH="$LAB/linux-amd64:$PATH"
helm version
helm completion bash > "$LAB/helm-completion"
source "$LAB/helm-completion"
minikube profile list
kubectl config current-context
minikube start -p "$CTX"
kubectl --context "$CTX" get nodes
helm list --kube-context "$CTX" -A
```

## Read the result and recover

Wait for Ready. An empty list is normal. If kubectl works but Helm fails, compare `KUBECONFIG`, the selected context, credentials and rights to list release Secrets. Use `helm list -n "$NS"` with the same explicit context if cluster-wide listing is denied. Fix trust at the issuing CA [certificate authority]. Never turn off verification. Restore the prior kubectl context when finished and stop the profile after the course.

## Reference

[Technical documentation](https://helm.sh/docs/intro/install/)

[Course index](00-start.md) · [00 · From chart to running application](00-start.md) · [02 · Find repository indexes, cache and downloads](02-local-state.md)
