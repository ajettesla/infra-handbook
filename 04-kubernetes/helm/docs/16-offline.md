# 16 · Prepare a repeatable offline installation

> **Draft lab** · Helm 4 · Bash · Run from the checkout root with the [course variables](00-start.md) · Live test pending

An offline cluster needs chart dependencies, CRDs, image layers, DNS and trust in the internal registry. Helm can render a local package while the node is unable to start a single container. Start on the connected staging host after lesson 15.

## Lab

```bash
mkdir -p "$LAB/bundle"
cp "$LAB/repo/demo-app-0.1.0.tgz" "$LAB/bundle/"
cp "$CHART/values-prod.yaml" "$LAB/bundle/values.yaml"
cd "$LAB/bundle"
helm template demo-app ./demo-app-0.1.0.tgz -f values.yaml --include-crds > rendered.yaml
grep -E '^[[:space:]]*image:' rendered.yaml | sort -u
# On a connected Docker host matching the target CPU
docker pull nginx:1.27
docker pull busybox:1.36
docker save -o images.tar nginx:1.27 busybox:1.36
sha256sum *.tgz *.yaml images.tar > SHA256SUMS
cd -
```

## Read the result and recover

Review the rendered list, including test and initialization images. Record trusted image digests, architecture and Helm version. Transfer the bundle and an authenticated checksum record by the approved route. On the disconnected target run `sha256sum -c SHA256SUMS`, then `minikube -p handbook image load images.tar` and verify `minikube -p handbook image ls`. Install from the archive with the supplied file and run the test.

For several nodes mirror images to an internal registry, configure the CA on every node and rewrite every reference, including hard-coded test images. A temporary pull failure can mean missing credentials, an unsupported architecture or Always pull policy. Prove recovery on a clean node before removing staged copies.

## Reference

[Technical documentation](https://helm.sh/docs/helm/helm_package/)

[Course index](00-start.md) · [15 · Package, sign and distribute charts](15-distribute.md) · [17 · Separate deployment and runtime permissions](17-permissions.md)
