# 02 · Find repository indexes, cache and downloads

> **Draft lab** · Helm 4 · Bash · Run from the checkout root with the [course variables](00-start.md) · Live test pending

Helm keeps settings, downloaded metadata and installed plugins in separate places. Linux defaults may follow XDG directories. Trust the current user's output, especially in CI [automated project checks] or a container. The registry file may contain credentials. Inspect paths without printing its contents.

## Lab

```bash
helm env | grep -E 'HELM_(CACHE_HOME|CONFIG_HOME|DATA_HOME|REPOSITORY|REGISTRY_CONFIG|PLUGINS)'
helm repo list
helm plugin list
pwd
find "$CHART" -maxdepth 2 -type f | sort
```

## Read the result and recover

The repository config maps a short name to a server. Its cache holds indexes for search. `helm repo update` refreshes those indexes. `helm pull` saves the archive to the current directory or the selected destination. `--untar --untardir` extracts a working tree. An install by reference does not create a project folder in the current directory.

In a subshell, set `HELM_CONFIG_HOME` and `HELM_CACHE_HOME` to two new private directories and repeat `helm repo list`. An empty list or no-repositories message demonstrates user-local state. Exit the subshell to restore it. Removing a repository alias leaves releases in the cluster.

## Reference

[Technical documentation](https://helm.sh/docs/helm/helm_env/)

[Course index](00-start.md) · [01 · Install Helm and select Minikube](01-setup.md) · [03 · Search, inspect and pull a version](03-repositories.md)
