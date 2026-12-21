# Find the first broken configuration with git bisect

> Local practice · Bash or Git Bash · No hosting account required

The service health check expects port 8080. Several changes reached the repository between the last known good version and the first failed test. The task is to identify the earliest failing commit and produce a patch for review.

## Start in a fresh local lab

In a new Bash or Git Bash terminal at the handbook root, run this setup once for this lesson. The [lab helper](../../labs/docs/01-team-lab.md) creates two practice checkouts and a local remote. Use only the generated directory and return with `cd "$HANDBOOK"` when finished. Review and remove the practice directory afterward.

```bash
HANDBOOK=$PWD
LAB=$(bash 13-version-control/labs/scripts/git-lab.sh start) && cd "$LAB/admin" || exit 1
printf 'Practice folder: %s\n' "$LAB"
```

## Create a small incident

```bash
good=$(git rev-parse HEAD)
printf 'Health check uses port 8080.\n' >> docs/runbook.md
git commit -am 'Document the health check'
printf 'port=8081\n' > service.conf
git commit -am 'Move listener to 8081'
printf 'Restart after changes.\n' >> docs/runbook.md
git commit -am 'Clarify restart procedure'
bad=$(git rev-parse HEAD)
git grep -n '8080' HEAD -- docs/
git log --follow --oneline -- service.conf
git log -S'port=8081' -p -- service.conf
git log -G'^port=' --oneline -- service.conf
git blame -L 1,1 -- service.conf
```

The search with `-S` finds commits that change the count of an exact string. The regular expression with `-G` looks for matching changed lines. Blame identifies the last recorded change to each line. It does not identify who approved or deployed that change. Use `git log --first-parent` to examine the integration sequence and `git show` to inspect the surrounding decision.

## Let Git narrow the range

```bash
git bisect start "$bad" "$good"
git bisect run sh -c 'test -r service.conf || exit 125; grep -qx "port=8080" service.conf'
git bisect log > "$LAB/bisect.log"
git show --stat refs/bisect/bad
git bisect reset
git status -sb
```

Bisect [repeatedly testing the midpoint of a range] should identify Move listener to 8081. The test exits 0 for good, 1 for a failed check and 125 for a version that cannot be tested. In a real test distinguish a broken test environment from a broken application. Confirm both endpoints explicitly, use a clean worktree and avoid executing code from untrusted revisions. A flaky test can identify the wrong change. Multiple introductions and later fixes can also break the assumed good-to-bad progression.

Confirm the cause by reviewing the patch and testing a targeted fix. The right fix might update the health check if the port change was approved. Keep the bisect log, bad ID, expected result and observed result in the incident record. Reset exits bisect and returns to the original checkout.

## References

[Bisect](https://git-scm.com/docs/git-bisect) · [History filtering](https://git-scm.com/docs/git-log) · [Blame](https://git-scm.com/docs/git-blame)

[Version Control index](../../overview/docs/00-index.md) · [Previous guide](01-undo.md) · [Next guide](03-backups.md)
