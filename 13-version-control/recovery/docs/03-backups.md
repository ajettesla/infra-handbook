# Back up and restore Git history offline

> Local practice · Bash or Git Bash · No hosting account required

A bundle [portable file containing Git objects and references] can carry a repository across an offline boundary. A complete bundle needs no earlier history. An incremental bundle needs specified previous commits at the destination. Keep an independent protected backup outside the machine in real use. The local example demonstrates recovery only.

## Start in a fresh local lab

In a new Bash or Git Bash terminal at the handbook root, run this setup once for this lesson. The [lab helper](../../labs/docs/01-team-lab.md) creates two practice checkouts and a local remote. Use only the generated directory and return with `cd "$HANDBOOK"` when finished. Review and remove the practice directory afterward.

```bash
HANDBOOK=$PWD
LAB=$(bash 13-version-control/labs/scripts/git-lab.sh start) && cd "$LAB/admin" || exit 1
printf 'Practice folder: %s\n' "$LAB"
```

## Save two branches and a tag

```bash
git tag -a v1.0.0 -m 'Baseline for restore'
git switch -c pending
printf 'Review firewall scope.\n' >> docs/runbook.md
git commit -am 'Capture a pending review'
git switch main
printf 'local only\n' > private-note.txt
git bundle create "$LAB/handbook.bundle" --branches --tags HEAD
git bundle verify "$LAB/handbook.bundle"
git bundle list-heads "$LAB/handbook.bundle"
git clone -b main "$LAB/handbook.bundle" "$LAB/restored"
git -C "$LAB/restored" fsck --full
```

The bundle includes all local branches, tags and HEAD. It excludes the untracked note, index-only changes, remote-only branches that were never saved locally, hooks, repository settings and external large-file payloads. Treat the bundle as sensitive because earlier snapshots may contain data removed from the latest branch.

## Prove recovery beyond the default branch

```bash
test "$(git rev-parse main)" = "$(git -C "$LAB/restored" rev-parse main)"
test "$(git rev-parse pending)" = "$(git -C "$LAB/restored" rev-parse origin/pending)"
test "$(git rev-parse v1.0.0)" = "$(git -C "$LAB/restored" rev-parse v1.0.0)"
test ! -e "$LAB/restored/private-note.txt"
git -C "$LAB/restored" show origin/pending:docs/runbook.md
```

Look for the review line in the restored branch. `git fsck` checks object consistency and connectivity. It cannot tell whether the backup contained every expected branch. Compare a separate inventory of names and IDs and rebuild the application or documentation from the restore.

For an organization backup, inventory all authorized remote references, Git LFS payloads, submodule repositories, issues, review records, release attachments, workflow settings and access policies. A mirror clone can copy additional refs exposed by a server. Keep dated copies because a synchronized mirror may also reflect deletions. Restore into an empty test location and review every proposed change before connecting it to a shared remote. A mirror push can overwrite or delete remote references.

## References

[Bundles](https://git-scm.com/docs/git-bundle) · [Integrity checks](https://git-scm.com/docs/git-fsck) · [Clone options](https://git-scm.com/docs/git-clone)

[Version Control index](../../overview/docs/00-index.md) · [Previous guide](02-investigate.md) · [Next guide](../../github/docs/01-access.md)
