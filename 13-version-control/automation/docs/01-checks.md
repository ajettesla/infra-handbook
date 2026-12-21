# Connect local hooks, GitHub Actions and MkDocs

> Hosted practice · Verify in an authorized test project

A hook [program invoked during a Git operation] can give immediate feedback. A workflow [automated jobs triggered by a repository event] runs on a runner [machine executing the job]. Continuous integration (CI) checks a specific revision. A deployment publishes a result to a target environment, which can have separate permissions and approval.

## Check staged changes locally

In a new offline lab, inspect the existing hooks path before installing anything. This practice script sets a dedicated local path in the admin clone. Run from the handbook root.

```bash
HANDBOOK=$PWD
LAB=$(bash 13-version-control/labs/scripts/git-lab.sh start) && cd "$LAB/admin" || exit 1
git config --local --get core.hooksPath
mkdir -p .git/handbook-hooks
cp "$HANDBOOK/13-version-control/automation/config/pre-commit.example" .git/handbook-hooks/pre-commit
chmod +x .git/handbook-hooks/pre-commit
printf 'Trailing spaces   \n' >> docs/runbook.md
git add -- docs/runbook.md
if git commit -m 'Demonstrate a whitespace failure'; then exit 1; fi
git diff --cached --check || echo 'Expected whitespace error'
printf '# Lab service\n\nCheck readiness.\n' > docs/runbook.md
git add -- docs/runbook.md
git commit -m 'Remove the trailing spaces'
git status --short
```

The first commit should stop at a named file and line. The second succeeds. The sample checks the staged patch only. Local hooks are machine settings and ordinary clones do not install them. Review shared hooks as executable code. A server-side required check provides a consistent team decision.

## Configure a practice workflow

Read `13-version-control/automation/config/pr-check.yml` first. It is an inert example in this repository. In an authorized test project, put the reviewed file under .github/workflows/pr-check.yml on its default branch. Confirm that the checkout action is allowed by policy and resolve it to a reviewed full commit ID for production. The example limits permissions, uses a hosted runner, keeps credentials out of the checkout and downloads sufficient history to compare commits.

In the practice repository create docs/health-check.md if necessary. On a topic branch open a PR whose first line reads `# Wrong heading`. The job looks for an exact `# Health check` line. Make sure no other line contains that heading during the failure test. Watch it fail, correct the heading and confirm the new run tests the new head. A PR workflow can check a generated merge commit. Record both the contributor head and the checked revision. Do not run untrusted PR code in a privileged workflow. Avoid passing untrusted text directly into shell programs. Keep access tokens and production environments out of simple validation.

## Follow the handbook's real build

Return to the actual checkout root. Open [.github/workflows/docs.yml](https://github.com/ajettesla/infra-handbook/blob/main/.github/workflows/docs.yml) to see the active triggers. It responds to main pushes and manual dispatch. Its build and Windows checks are distinct jobs. The Pages deployment depends on job success and the Pages setting. The sample PR check is separate.

```bash
python tools/check.py
python -m mkdocs build --strict
gh run list --repo ajettesla/infra-handbook --workflow docs --limit 5
```

Install the root requirements in a virtual environment first. Inspect a specific run using `gh run view RUN_ID --repo ajettesla/infra-handbook` and `--log-failed` for failed steps. Compare the run's commit, trigger, job, first failed command and exit code. A missing page requires a source or menu fix. A skipped deployment can follow a successful build when Pages is disabled. A rerun of an older revision cannot verify a newer fix. Keep logs private if they contain internal paths.

Remove the practice workflow only after removing dependencies on its required check. The temporary local hook disappears when its lab is removed.

## References

[Git hooks](https://git-scm.com/docs/githooks) · [Actions events](https://docs.github.com/en/actions/reference/workflows-and-actions/events-that-trigger-workflows) · [Secure workflow design](https://docs.github.com/en/actions/reference/security/secure-use) · [Run logs](https://docs.github.com/en/actions/how-tos/monitor-workflows/use-workflow-run-logs)

[Version Control index](../../overview/docs/00-index.md) · [Previous guide](../../gitlab/docs/01-merge-requests.md) · [Next guide](../../releases/docs/01-tags.md)
