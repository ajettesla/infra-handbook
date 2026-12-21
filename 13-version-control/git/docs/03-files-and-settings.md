# Choose files, line endings and permissions

> Local practice · Bash or Git Bash · No hosting account required

Infrastructure repositories often contain a public sample, generated reports and machine-local values. A shared .gitignore covers files the whole team should leave untracked. The repository's .git/info/exclude holds personal exclusions. A global excludes file can apply to all projects on your account. A tracked file stays tracked when you later add an ignore rule.

## Start in a fresh local lab

In a new Bash or Git Bash terminal at the handbook root, run this setup once for this lesson. The [lab helper](../../labs/docs/01-team-lab.md) creates two practice checkouts and a local remote. Use only the generated directory and return with `cd "$HANDBOOK"` when finished. Review and remove the practice directory afterward.

```bash
HANDBOOK=$PWD
LAB=$(bash 13-version-control/labs/scripts/git-lab.sh start) && cd "$LAB/admin" || exit 1
printf 'Practice folder: %s\n' "$LAB"
```

## Find which rule applied

```bash
cp "$HANDBOOK/13-version-control/git/config/ignore.example" .gitignore
cp "$HANDBOOK/13-version-control/git/config/attributes.example" .gitattributes
mkdir -p reports
printf 'sample\n' > reports/result.txt
printf 'public defaults\n' > example.conf
printf 'temporary lab data\n' > machine.local.conf
git status --short --ignored
git check-ignore -v reports/result.txt machine.local.conf
git add -- .gitignore .gitattributes example.conf
git diff --cached --stat
git commit -m 'Define file boundaries for the lab'
```

The ignored paths show `!!` with the ignored option. The check names the matching file, line number and pattern. A rule beginning with `!` can restore a match only when Git can traverse its parent directory. For an already tracked path use `git ls-files -- path` and `git check-ignore -v --no-index path`. A permitted untracking change uses `git rm --cached -- path` followed by review of the staged deletion. Deleting a tracked copy from the new snapshot leaves older copies in history.

## Compare bytes and executable modes

```bash
printf '#!/bin/sh\r\nprintf "ready\\n"\r\n' > health.sh
git check-attr text eol -- health.sh
git add -- health.sh
git update-index --chmod=+x health.sh
git ls-files --eol -- health.sh
git ls-files --stage -- health.sh
git diff --cached --summary
git commit -m 'Keep the health check executable with LF in Git'
git restore --worktree -- health.sh
git ls-files --eol -- health.sh
```

LF is a line feed. CRLF adds a carriage return. The example starts with CRLF and requests LF for shell scripts. Look for `i/lf` in the index. After writing the index version back, check `w/lf`. Mode 100755 marks an executable file in Git. Whether a checkout sets the OS execute bit depends on the file system. Inspect `git config --show-origin --get core.autocrlf` and `git config --show-origin --get core.filemode` before changing local settings. An unset value can produce no output.

For existing projects review normalization in an isolated branch with `git add --renormalize .`, inspect the full staged diff and keep it separate from functional changes. Review mixed binary and text file types before applying broad patterns. On a case-insensitive file system use a temporary name for a case-only rename, then `git mv` to the final spelling.

## Stage only the change you intended

Make two well-separated edits in one tracked text file. Use `git add -p -- path` and inspect each hunk [group of nearby changed lines]. Select `y` for one change, `n` for another, or `s` to split a hunk when available. Review both `git diff --cached` and `git diff`. Use `git restore --staged -- path` to restart selection without losing the edited file. Keep the local copies here inside the temporary lab.

## References

[Ignore patterns](https://git-scm.com/docs/gitignore) · [Attributes](https://git-scm.com/docs/gitattributes) · [Interactive staging](https://git-scm.com/docs/git-add)

[Version Control index](../../overview/docs/00-index.md) · [Previous guide](01-git-and-github.md) · [Next guide](02-git-internals.md)
