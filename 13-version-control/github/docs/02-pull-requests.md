# Open, review and merge a pull request

> Hosted practice · Verify in an authorized test project

A pull request (PR) proposes changes from a head branch into a base branch. The base receives the change. The head contains the proposal. A review records reasoning, requested changes and an approval for a particular version.

## Prepare a branch

In the authorized git-practice clone from [account setup](01-access.md), confirm `git status --short` is empty and the URL matches the practice project. Set an approved local identity. For a shared-repository exercise origin is the project. For a fork exercise origin is your fork and upstream is the parent. Add upstream once using `git remote add upstream URL`. Fetch from upstream and branch from upstream/main, then push only to your fork.

```bash
git fetch origin
git switch -c docs/health-check origin/main
mkdir -p docs
printf '# Health check\n\nConfirm the service port before restart.\n' > docs/health-check.md
git add -- docs/health-check.md
git diff --cached --check
git diff --cached
git commit -m 'Document the pre-restart check'
git log --oneline origin/main..HEAD
git diff --stat origin/main...HEAD
git push -u origin docs/health-check
```

If the branch or path already exists, choose a new name before writing. Check that the diff contains exactly one new document. Use GitHub → Pull requests → New pull request and check the base, head and Files changed. The CLI equivalent for the same practice repository is below. Run either method once.

```bash
gh pr create --base main --head docs/health-check --draft \
  --title 'Document the pre-restart check' \
  --body 'Adds the service check. Verified the staged diff and Markdown. Revert the change to undo.'
gh pr view --json number,url,baseRefName,headRefName,headRefOid,isDraft
gh pr diff
```

For a fork, explicitly choose the parent as base and the fork's topic branch as head. Forking private repositories depends on policy. Never copy internal code into an unapproved account.

## Get a review

1. Open Files changed. Review every path, generated file and permission change. Add the evidence and a recovery plan. Mark the draft ready for review.
2. Ask an authorized reviewer to leave one concrete suggestion in the practice project. Apply the change on the same local topic branch, inspect it, commit and push. The open PR should update.
3. Confirm that the head ID changed. Check the latest workflow run and approval state with `gh pr checks` and the web view. If there are no checks, confirm which events the workflow listens for. Older approvals can be invalidated by a new push.
4. Where no second reviewer is available, mark independent approval as untested. A self-review cannot satisfy a required independent approval.

## Select a merge method

| Method | Result on the base branch | Consequence |
|---|---|---|
| Merge commit | Both lines of history and a merge commit | Parent links preserve the relationship |
| Squash merge | A single new commit for the entire proposal | Original topic commit IDs generally are not ancestors of main |
| Rebase and merge on GitHub | Individual changes replayed with new commit IDs | Linear history, new identities for the commits |

Choose a method supported by the repository. Inspect the final changed files and required checks first. If the original PR must be reverted, review the integration commit and choose the recovery path for its merge method.

```bash
git switch main
git pull --ff-only origin main
git log -3 --oneline
git show HEAD:docs/health-check.md
git fetch origin --prune
git branch --merged main
```

After a squash, the topic branch may still appear unmerged even when the file is present. Review the PR's recorded final commit and remaining diff before deleting the practice branch. Avoid forcing branch deletion simply to silence the warning.

## References

[Create a PR](https://cli.github.com/manual/gh_pr_create) · [Review checks](https://cli.github.com/manual/gh_pr_checks) · [Pull request merges](https://docs.github.com/en/pull-requests/reference/pull-request-merges)

[Version Control index](../../overview/docs/00-index.md) · [Previous guide](01-access.md) · [Next guide](03-rules.md)
