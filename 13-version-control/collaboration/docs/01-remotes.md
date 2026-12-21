# Fetch, compare and fix a rejected push

> Local practice · Bash or Git Bash · No hosting account required

A remote [named connection to another repository] normally has a name such as origin. A remote-tracking name like origin/main records the last server state learned locally. An upstream [branch your local branch follows] sets the default comparison for status and often the source for pull. Neither is a live view.

## Start in a fresh local lab

In a new Bash or Git Bash terminal at the handbook root, run this setup once for this lesson. The [lab helper](../../labs/docs/01-team-lab.md) creates two practice checkouts and a local remote. Use only the generated directory and return with `cd "$HANDBOOK"` when finished. Review and remove the practice directory afterward.

```bash
HANDBOOK=$PWD
LAB=$(bash 13-version-control/labs/scripts/git-lab.sh start) && cd "$LAB/admin" || exit 1
printf 'Practice folder: %s\n' "$LAB"
```

## Make two people edit different files

```bash
git remote -v
git branch -vv
git rev-parse --abbrev-ref '@{upstream}'
printf 'Owner: operations\n' >> docs/runbook.md
git commit -am 'Name the on-call team'
git -C "$LAB/peer" switch -c peer-port
printf 'port=8090\n' > "$LAB/peer/service.conf"
git -C "$LAB/peer" commit -am 'Choose the peer port'
git -C "$LAB/peer" push origin HEAD:main
git status -sb
git rev-parse origin/main
git ls-remote origin refs/heads/main
```

The final IDs differ because the peer published first. In this private simulation we deliberately send a branch to main. In a real team use a reviewed pull request. The following normal push should be rejected because accepting it would remove the peer's commit from the shared branch.

```bash
if git push origin main; then
  echo 'Unexpected success. Check that this is a fresh lab.' >&2
  exit 1
fi
git fetch origin
git rev-list --left-right --count HEAD...origin/main
git log --oneline --left-right HEAD...origin/main
git diff --stat origin/main...HEAD
git diff --stat origin/main HEAD
```

Expect one unique commit on each side. For log, three dots select commits reachable from only one side. For diff, three dots compare the shared starting point to the right side. Comparing the tips directly also shows the peer's change. This difference matters when deciding what a reviewer should see.

## Integrate and verify

```bash
git merge --no-edit origin/main
git log --oneline --graph -4
git push origin main
git -C "$LAB/peer" switch main
git -C "$LAB/peer" pull --ff-only origin main
git rev-parse HEAD
git -C "$LAB/peer" rev-parse HEAD
```

The final IDs must match. A fast-forward [moving a branch forward without combining histories] works when the old tip is an ancestor of the new tip. Before the merge, `git pull --ff-only` would have stopped because the histories diverged.

For unpublished private changes, another option after fetching is `git rebase origin/main`. Choose one integration method. When a server reports a permission or protected-branch rejection instead, fetch cannot grant access. Check [repository rules](../../github/docs/03-rules.md). Avoid forcing a shared push. After a branch is retired inspect `git remote prune origin --dry-run` before pruning old tracking names. Review the lab directory before cleanup.

## References

[Fetch](https://git-scm.com/docs/git-fetch) · [Pull](https://git-scm.com/docs/git-pull) · [Push](https://git-scm.com/docs/git-push) · [Revision ranges](https://git-scm.com/docs/gitrevisions)

[Version Control index](../../overview/docs/00-index.md) · [Previous guide](../../labs/docs/01-team-lab.md) · [Next guide](02-conflicts.md)
