# Resolve a conflict and prove the result

> Local practice · Bash or Git Bash · No hosting account required

A three-way merge compares two versions with their common ancestor [shared starting commit]. If both sides replace the same line, Git needs a decision. Define the acceptance test first. The service and its runbook must agree on port 8081.

## Start in a fresh local lab

In a new Bash or Git Bash terminal at the handbook root, run this setup once for this lesson. The [lab helper](../../labs/docs/01-team-lab.md) creates two practice checkouts and a local remote. Use only the generated directory and return with `cd "$HANDBOOK"` when finished. Review and remove the practice directory afterward.

```bash
HANDBOOK=$PWD
LAB=$(bash 13-version-control/labs/scripts/git-lab.sh start) && cd "$LAB/admin" || exit 1
printf 'Practice folder: %s\n' "$LAB"
```

## Create the disagreement

```bash
git switch -c change-port
printf 'port=8081\n' > service.conf
git commit -am 'Propose 8081'
git branch original-proposal
git switch main
printf 'port=8090\n' > service.conf
git commit -am 'Test 8090'
git switch change-port
if git merge --no-edit main; then exit 1; fi
git status --short
git ls-files -u
git show :1:service.conf
git show :2:service.conf
git show :3:service.conf
```

The short status should contain `UU`. The three index stages show 8080 for the common ancestor, 8081 for the checked-out side and 8090 for the incoming side. A delete/modify conflict can lack one of these stages. For a binary file choose an approved version or rebuild it from its source.

## Practice cancellation and resolution

```bash
git merge --abort
git status --porcelain
if git merge --no-edit main; then exit 1; fi
printf 'port=8081\n' > service.conf
printf 'Service port: 8081\n' >> docs/runbook.md
git add -- service.conf docs/runbook.md
git diff --cached --check
git diff --cached
git ls-files -u
git commit -m 'Keep the approved service port and document it'
git show -s --format='%h parents %p'
grep -qx 'port=8081' service.conf
grep -qx 'Service port: 8081' docs/runbook.md
```

Expect two parents and no unresolved entries. A file resolved to the current side may vanish from the staged diff. Verify its content explicitly. Start real merges with a clean tree because abort cannot always reconstruct earlier unrelated changes.

## Replay the original proposal separately

```bash
git switch original-proposal
if git rebase main; then exit 1; fi
git show :2:service.conf
git show :3:service.conf
git rebase --show-current-patch
git rebase --abort
git log -1 --oneline
```

During a rebase [replaying commits on a new starting point], stage 2 is the history being built on main and stage 3 is the proposal being replayed. This reverses a common assumption about ours and theirs. Here the lab aborts on purpose. To finish a real rebase, resolve, stage and use `git rebase --continue` for each stop. Use skip only if the effect of that entire commit really should be omitted. All these branches remain private.

## References

[Merge](https://git-scm.com/docs/git-merge) · [Rebase](https://git-scm.com/docs/git-rebase) · [Index stages](https://git-scm.com/docs/git-ls-files)

[Version Control index](../../overview/docs/00-index.md) · [Previous guide](01-remotes.md) · [Next guide](03-parallel-work.md)
