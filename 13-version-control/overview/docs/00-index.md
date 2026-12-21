# Version Control

Use Git to track a real configuration change from the file on disk through review, release and recovery. The practice service uses one setting called `port`, so you can follow exactly which change reached each copy.

## Choose a starting point

- **First time using Git** — [create a repository](../../git/docs/00-first-repository.md) and see three different versions of one file.
- **Already know add and commit** — [run the two-contributor lab](../../labs/docs/01-team-lab.md). It works offline without a GitHub account.
- **A push failed or a change disappeared** — inspect [remote history](../../collaboration/docs/01-remotes.md) or [recover work](../../recovery/docs/01-undo.md) before changing the checkout.
- **Reviewing an infrastructure change** — start with [pull requests](../../github/docs/02-pull-requests.md), follow the [automated check](../../automation/docs/01-checks.md), then [trace the audit evidence](../../logging/docs/01-audit-and-detection.md).

## Guides

Follow the groups in order or choose an individual problem. Local labs use Bash or Git Bash. Each exercise starts with a clean practice directory. Hosted exercises belong in a separate authorized practice project.

### Learn Git

| Guide | Practice goal |
|---|---|
| [First repository and first commit](../../git/docs/00-first-repository.md) | Install Git, choose the right author and compare the three places a file can live. |
| [Git and GitHub command reference](../../git/docs/01-git-and-github.md) | Look up staging, commits, branches, remotes, undo and command options. |
| [Choose files, line endings and permissions](../../git/docs/03-files-and-settings.md) | Use ignore rules, attributes, partial staging and file modes across Linux and Windows. |
| [Git internals](../../git/docs/02-git-internals.md) | Build actual Git objects and verify their relationships. |
| [Two contributors, one service change](../../labs/docs/01-team-lab.md) | Run an offline exercise covering a failed push, conflict, recovery and clean restore. |

### Work with a team

| Guide | Practice goal |
|---|---|
| [Fetch, compare and fix a rejected push](../../collaboration/docs/01-remotes.md) | See exactly when local main, origin/main and the server disagree. |
| [Resolve a conflict and prove the result](../../collaboration/docs/02-conflicts.md) | Compare the common version with both edits and practice abort, merge and rebase. |
| [Handle an urgent fix while work is unfinished](../../collaboration/docs/03-parallel-work.md) | Use a second working directory, transfer a focused commit and inspect a stash. |

### Diagnose and recover

| Guide | Practice goal |
|---|---|
| [Recover work without losing another edit](../../recovery/docs/01-undo.md) | Distinguish unstage, restore, reset, revert and recovery through the reflog. |
| [Find the first broken configuration with git bisect](../../recovery/docs/02-investigate.md) | Use file history, blame, text searches and an automated bisect with a repeatable test. |
| [Back up and restore Git history offline](../../recovery/docs/03-backups.md) | Verify a bundle in an independent clone and identify what the backup excludes. |

### GitHub and GitLab

| Guide | Practice goal |
|---|---|
| [Connect Git to the right GitHub account](../../github/docs/01-access.md) | Separate commit authorship, HTTPS or SSH login, and permission to push. |
| [Open, review and merge a pull request](../../github/docs/02-pull-requests.md) | Follow a change from a clean branch to a verified update of main. |
| [Design branch rules, ownership and review gates](../../github/docs/03-rules.md) | Set up a review policy in a practice repository and test which checks actually block a merge. |
| [Apply the same workflow on GitLab](../../gitlab/docs/01-merge-requests.md) | Map a GitHub review to a GitLab merge request and inspect branch and pipeline rules. |

### Automation and releases

| Guide | Practice goal |
|---|---|
| [Connect local hooks, GitHub Actions and MkDocs](../../automation/docs/01-checks.md) | Read a workflow, reproduce a failed check and separate validation from publication. |
| [Tag a release and trace a deployment](../../releases/docs/01-tags.md) | Identify the exact revision behind a release and compare the next version. |
| [Handle large repositories and binary files](../../scale/docs/01-large-repositories.md) | Choose sparse checkout, shallow history, partial clones or Git LFS and test their limits. |
| [Pin and update a submodule](../../scale/docs/02-submodules.md) | Observe the parent repository, child commit and missing checkout as distinct states. |

### Security and logs

| Guide | Practice goal |
|---|---|
| [Protect credentials and verify signed changes](../../security/docs/01-secrets-and-signing.md) | Prevent accidental secret commits, practice incident response and separate signing from approval. |
| [Investigate Git, GitHub and CI activity](../../logging/docs/01-audit-and-detection.md) | Trace an approved change into a security monitoring system and distinguish a missing log from a missing action. |

## Lab files and test coverage

- [Two-clone lab](https://github.com/ajettesla/infra-handbook/blob/main/13-version-control/labs/scripts/git-lab.sh) · [Ignore and attributes examples](https://github.com/ajettesla/infra-handbook/tree/main/13-version-control/git/config)
- [Local hook and practice workflow](https://github.com/ajettesla/infra-handbook/tree/main/13-version-control/automation/config) · [Example code owners](https://github.com/ajettesla/infra-handbook/blob/main/13-version-control/github/config/CODEOWNERS.example)

The local exercises were checked on Linux with Git 2.56.1 and Git LFS 3.6.1. The object exercise ran with both SHA-1 and SHA-256 repository formats. The automated build runs the offline team lab. The hosted exercises, real signing identities, organization rules and audit exports need separate verification on your own authorized test system.

## Related

[Command index](../../../99-reference/commands/docs/command-index.md) · [Writing a handbook guide](../../../00-getting-started/overview/docs/00-index.md) · [Scripting](../../../11-scripting/overview/docs/00-index.md) · [Security monitoring](../../../08-security/siem/docs/00-index.md) · [Pro Git](https://git-scm.com/book/en/v2) · [GitHub Docs](https://docs.github.com/)
