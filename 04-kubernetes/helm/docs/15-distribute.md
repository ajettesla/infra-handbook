# 15 · Package, sign and distribute charts

> **Draft lab** · Helm 4 · Bash · Run from the checkout root with the [course variables](00-start.md) · Live test pending

Package a reviewed chart once per version. An HTTP chart repository serves index.yaml and archives. An OCI registry [service for versioned artifacts] resolves a path and tag. It has its own login and requires no Helm repository alias.

## Lab

```bash
mkdir -p "$LAB/repo"
helm package "$CHART" --destination "$LAB/repo"
helm repo index "$LAB/repo" --url https://charts.example.test/lab
helm show chart "$LAB/repo/demo-app-0.1.0.tgz"
sha256sum "$LAB/repo/"*.tgz
```

## Read the result and recover

Inspect the generated URLs. The example domain is reserved. Publish only to an authorized test location. Merge the previous index with `--merge` before updating an existing repository, and publish packages before the new index.

For provenance [evidence of origin], use `helm package --sign --key "$SIGNER" --keyring "$SIGNING_RING" "$CHART" -d "$LAB/repo"` with a supported private signing keyring outside the project. Verify the detached .prov file using `helm verify "$LAB/repo/demo-app-0.1.0.tgz" --keyring "$TRUSTED_PUBLIC_RING"`. Stop on an unknown signer.

For an approved test registry use interactive `helm registry login "$REGISTRY"`, then `helm push "$LAB/repo/demo-app-0.1.0.tgz" "oci://$REGISTRY/lab"`. Pull with `helm pull "oci://$REGISTRY/lab/demo-app" --version 0.1.0 -d "$LAB"` and compare the package. Log out. Use a new version for a corrected package.

## Reference

[Technical documentation](https://helm.sh/docs/topics/registries/)

[Course index](00-start.md) · [14 · Run tests and manage hooks and CRDs](14-hooks.md) · [16 · Prepare a repeatable offline installation](16-offline.md)
