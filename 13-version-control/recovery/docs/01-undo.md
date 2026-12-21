# Recover work without losing another edit

> Local practice · Bash or Git Bash · No hosting account required

Pause before trying another undo command. Record the current branch, status and both diffs. Preserve valuable uncommitted and untracked work in a private backup. A rescue branch protects a commit only. Git can recover only information it stored and still retains.

| State | Inspect | Next step |
|---|---|---|
| Staged by mistake | `git diff --cached` | `git restore --staged -- path` updates the index from HEAD and leaves the working file alone |
| Wrong unstaged edit | `git diff -- path` | After saving a copy, `git restore -- path` replaces the working file from the index |
| Need an older file | `git show REV:path` | Inspect first, then use `git restore --source=REV --worktree -- path` in a clean branch |
| Private commit needs editing | `git log -2` and both diffs | Preserve the tip with a branch. Soft reset moves the branch while keeping the index. Mixed reset also resets the index |
| Shared commit introduced an error | `git show REV` | Revert on a review branch. The original remains in history |
| Lost branch or detached commit | `git reflog show HEAD` | Inspect the candidate and create a new branch at that ID |
| Untracked file removed before staging | Editor or backup records | Git normally has no stored copy |

## Start in a fresh local lab

In a new Bash or Git Bash terminal at the handbook root, run this setup once for this lesson. The [lab helper](../../labs/docs/01-team-lab.md) creates two practice checkouts and a local remote. Use only the generated directory and return with `cd "$HANDBOOK"` when finished. Review and remove the practice directory afterward.

```bash
HANDBOOK=$PWD
LAB=$(bash 13-version-control/labs/scripts/git-lab.sh start) && cd "$LAB/admin" || exit 1
printf 'Practice folder: %s\n' "$LAB"
```

## Rehearse an accidental detached commit

```bash
git switch --detach HEAD
printf 'Check the port after startup.\n' >> docs/runbook.md
git commit -am 'Add a startup check'
git switch main
git reflog -4 --format='%gd %h %gs'
candidate=$(git rev-parse 'HEAD@{1}')
git show --stat "$candidate"
git branch rescued-startup "$candidate"
git diff main rescued-startup -- docs/runbook.md
git status --short
```

Detached HEAD means you are working directly from a commit. Switching away can leave the new work unnamed. In this exact sequence the previous entry contains the commit. In a real incident choose the ID after reading the log. Entries move whenever HEAD changes. The new branch should contain the extra line while main remains clean.

## Undo a shared change with a new commit

```bash
git switch -c review-fix main
printf 'port=0\n' > service.conf
git commit -am 'Simulate an incorrect port'
bad=$(git rev-parse HEAD)
git revert --no-edit "$bad"
git log --oneline -3
git diff --exit-code main HEAD
```

The final tree matches main even though the branch has two extra commits. With later dependent edits, a revert may conflict. Inspect the affected files and choose `git revert --continue` or `git revert --abort`. A merge revert requires choosing the correct parent to preserve. Inspect `git show -s --format='%P' REV` and compare both parents on a test branch before a team review. Reverting a merge also affects future merges of that history.

For file cleanup, `git clean -nd` previews ordinary untracked files and directories. Stop if any listed path is valuable. Ignored and untracked files can be the only copies of a local configuration. Preserve the entire lab until you have found the rescued branch.

## References

[Restore](https://git-scm.com/docs/git-restore) · [Reset](https://git-scm.com/docs/git-reset) · [Revert](https://git-scm.com/docs/git-revert) · [Reflog](https://git-scm.com/docs/git-reflog)

[Version Control index](../../overview/docs/00-index.md) · [Previous guide](../../collaboration/docs/03-parallel-work.md) · [Next guide](02-investigate.md)
