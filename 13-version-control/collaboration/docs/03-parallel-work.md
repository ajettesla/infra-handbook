# Handle an urgent fix while work is unfinished

> Local practice · Bash or Git Bash · No hosting account required

A worktree [additional checkout attached to the same Git database] has its own HEAD, files and staging area. Branches, objects and most configuration are shared. This lets you fix a production issue without moving half-finished edits. A stash [locally saved work in progress] is useful when you instead need to clear the current directory.

## Start in a fresh local lab

In a new Bash or Git Bash terminal at the handbook root, run this setup once for this lesson. The [lab helper](../../labs/docs/01-team-lab.md) creates two practice checkouts and a local remote. Use only the generated directory and return with `cd "$HANDBOOK"` when finished. Review and remove the practice directory afterward.

```bash
HANDBOOK=$PWD
LAB=$(bash 13-version-control/labs/scripts/git-lab.sh start) && cd "$LAB/admin" || exit 1
printf 'Practice folder: %s\n' "$LAB"
```

## Keep the unfinished change visible

```bash
git switch -c planned-change
printf 'port=8081\n' > service.conf
printf 'Draft note\n' > planning.txt
git worktree add -b urgent-doc "$LAB/urgent" main
git worktree list
printf 'Check the service before restart.\n' >> "$LAB/urgent/docs/runbook.md"
git -C "$LAB/urgent" commit -am 'Add a restart check'
git status --short
git -C "$LAB/urgent" status --short
git worktree remove "$LAB/urgent"
git log -1 --oneline urgent-doc
```

The original checkout still has two pending paths. The second checkout was clean before removal. The urgent branch survives. Git normally prevents simultaneous checkout of the same branch. If removal reports local work, inspect that worktree first.

## Move only one change

```bash
git stash push -u -m 'Private port experiment'
git stash list
git stash show --include-untracked --stat 'stash@{0}'
git switch -c maintenance main
git cherry-pick -x urgent-doc
git log -1 --format='%B'
git switch planned-change
git stash apply 'stash@{0}'
git status --short
cat planning.txt
```

Cherry-pick applies the selected change to the current branch. The `-x` trailer records the source ID for a clean backport [applying a fix to an older line of development]. It does not automatically bring earlier dependencies. Compare the patch and rerun relevant tests. Use `git cherry-pick --abort` during a conflict if you need to back out.

The stash should still exist. Verify both restored paths before dropping the specific entry. Use `--index` with apply when you also require the old staging split. Stashes are local and shared by linked worktrees. Never assume stash number zero still refers to the same work after another session saves changes.

## Prepare a private branch for review

For a clean topic with multiple unpublished commits, create a backup branch, inspect `git log --oneline main..HEAD` and use `git rebase -i main`. Leave the first commit as pick. Mark later corrections fixup to combine their contents. Inspect `git range-diff main..backup-branch main..HEAD` and compare final trees with `git diff backup-branch HEAD`. Keep the backup until verification. Use a follow-up commit when others depend on the original history.

## References

[Worktrees](https://git-scm.com/docs/git-worktree) · [Stash](https://git-scm.com/docs/git-stash) · [Cherry-pick](https://git-scm.com/docs/git-cherry-pick) · [Range comparison](https://git-scm.com/docs/git-range-diff)

[Version Control index](../../overview/docs/00-index.md) · [Previous guide](02-conflicts.md) · [Next guide](../../recovery/docs/01-undo.md)
