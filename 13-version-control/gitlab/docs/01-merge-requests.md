# Apply the same workflow on GitLab

> Hosted practice · Verify in an authorized test project

Git commands remain the same across hosts. The collaboration records, account permissions, automation settings and evidence sources change. Use a private GitLab practice project with a README and an authorized test account. Check its default branch before cloning. Confirm whether you use GitLab.com or a self-managed instance.

| Task | GitHub | GitLab |
|---|---|---|
| Propose and review changes | Pull request | Merge request (MR) |
| Protect a branch | Ruleset or branch protection | Branch rules and protected branches |
| Define automated jobs | .github/workflows files | .gitlab-ci.yml and approved includes |
| Execute automation | Actions runner | GitLab Runner |
| Inspect an attempt | Actions run, attempt and job | Pipeline ID, source, job and trace |
| Review administrative changes | Personal, organization or enterprise records | Authorized project, group or instance audit events where supported |

## Practice one merge request

```bash
git status --short
git fetch origin
git switch -c docs/health-review origin/main
printf '\nVerify health before restart.\n' >> README.md
git diff -- README.md
git add -- README.md
git diff --cached --check
git commit -m 'Clarify the service restart check'
git push -u origin docs/health-review
```

In the project open Merge requests → New merge request. Select docs/health-review as the source and main as the target. Review Changes and Commits, enter the test result and assign a permitted reviewer. Resolve one discussion by recording the decision and pushing a small correction on the same branch. The MR should show the latest commit.

## Inspect the controls

With authorized maintainer access on a practice project, inspect Settings → Repository → Branch rules. Check who is allowed to merge and who is allowed to push and merge. For an MR-only flow set direct pushes to No one where supported and verify overlapping rules. Leaving a selector unconfigured can have different effects. Keep a recovery path for the administrator.

Check the pipeline source. A branch push pipeline and a merge request pipeline are distinct. A merge request pipeline needs rules matching `CI_PIPELINE_SOURCE == "merge_request_event"`. Standard MR pipelines test the source branch contents. Merged-results pipelines can test a generated result with the target branch when supported. Compare the job's checked commit to the expected source or merged result. If no job appears, inspect workflow rules, job rules, runner tags and capacity. Keep sensitive variables and privileged runners away from untrusted fork code.

After approval, merge only the test change. Update a clean local main with `git pull --ff-only origin main` after switching to it. Compare README, merge ID, pipeline source and result. Restore temporary test controls and membership. The GitLab interface and available features depend on the deployed edition and version.

## References

[Merge requests](https://docs.gitlab.com/user/project/merge_requests/) · [Branch protection](https://docs.gitlab.com/user/project/repository/branches/protection_rules/) · [Merge request pipelines](https://docs.gitlab.com/ci/pipelines/merge_request_pipelines/)

[Version Control index](../../overview/docs/00-index.md) · [Previous guide](../../github/docs/03-rules.md) · [Next guide](../../automation/docs/01-checks.md)
