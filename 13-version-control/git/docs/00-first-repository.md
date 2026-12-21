# First repository and first commit

> Local practice · Bash or Git Bash · No hosting account required

A version control system records named changes so you can inspect an earlier configuration, explain a difference and review a proposed update. Git is distributed [each normal clone has its own history]. Several people can commit offline and exchange their changes later. A centralized system such as Subversion normally records shared commits on a central server. GitHub and GitLab add access controls, reviews and automation around Git repositories.

Use Git 2.28 or newer and a fresh Bash session. On Windows, install [Git for Windows](https://git-scm.com/downloads/win) and open Git Bash. Ubuntu users can install the distribution package with `sudo apt install git` after a successful package index refresh. On RHEL use `sudo dnf install git`. On macOS use the supported command line tools or the [installation guide](https://git-scm.com/book/en/v2/Getting-Started-Installing-Git). Check `git --version` and `type -a git` before troubleshooting missing commands.

## One file in three places

The working tree is what the editor sees. The index [staging area] holds the proposed next snapshot. HEAD normally follows your current branch. Before the first commit there is no previous snapshot. Create a throwaway directory, use local author settings and make one small change.

```bash
git --version
DEMO=$(mktemp -d) && cd "$DEMO" || exit 1
git init -b main
pwd
git config --local user.name 'Lab Admin'
git config --local user.email 'admin@example.invalid'
git config --show-origin --get user.email
printf 'port=8080\n' > service.conf
git status --short
git add -- service.conf
git diff --cached
git commit -m 'Start the demo on port 8080'
git log -1 --format='%h %an %s'
```

The first status shows `?? service.conf`. A plain diff normally omits an untracked file. The cached diff shows the proposed addition. The first commit has no parent. Local author details are recorded in that commit. Logging in to a server is a separate step.

## Make staging visible

```bash
printf 'port=8081\n' > service.conf
git add -- service.conf
printf 'port=8082\n' > service.conf
git status --short
git show HEAD:service.conf
git show :service.conf
cat service.conf
git diff --cached -- service.conf
git diff -- service.conf
```

Read the short status from left to right. The first column compares the index to HEAD and the second compares the working file to the index. Here `MM` means both comparisons differ. The three reads show 8080, 8081 and 8082 in that order.

```bash
git commit -m 'Move the demo to the reviewed port'
git show HEAD:service.conf
git diff -- service.conf
git status --porcelain
```

Expect 8081 in the commit and an outstanding change to 8082. Decide whether to stage it separately or discard only this lab edit using `git restore -- service.conf`. Before doing either, look at the diff. An identity error usually points to a missing local value. If signing is mandatory, set up the approved signer on your host before continuing.

Close the practice shell. Review the path printed by `pwd` before removing this newly created directory. No server was contacted. Keep your real project's name and email separate.

## References

[Recording changes](https://git-scm.com/book/en/v2/Git-Basics-Recording-Changes-to-the-Repository) · [Status columns](https://git-scm.com/docs/git-status) · [Git configuration](https://git-scm.com/docs/git-config)

[Version Control index](../../overview/docs/00-index.md) · [Next guide](01-git-and-github.md)
