# Design branch rules, ownership and review gates

> Hosted practice · Verify in an authorized test project

A repository role determines a user's general access. A ruleset [policy matching selected branches or tags] can add restrictions to specific changes. CODEOWNERS maps paths to reviewers. An approval requirement gives those reviews enforcement. Status checks report automated results. A successful deployment has its own evidence.

Use only a practice repository where you can administer settings. Some controls depend on hosting plan, repository visibility and organization policy. Do not make a private repository public to unlock a feature. Record existing rules, who can change them and how an administrator can restore access.

## Start with the process

For short-lived branches, keep main releasable, open a small PR and merge after checks. For maintained releases, document which release branch gets a reviewed backport and who tests both versions. A long-lived development branch adds a second integration point. Choose it only when releases actually need that separation.

1. Set the minimum role for each participant. Read covers inspection. Triage supports issue handling. Write supports contributions and review. Maintain and Admin add broader project administration. Available custom roles can change these boundaries.
2. Test the [validation workflow](../../automation/docs/01-checks.md) once before selecting its named check as required. A workflow triggered only after pushes to main cannot provide a pre-merge PR result.
3. Put a reviewed CODEOWNERS file on the **base** branch. GitHub searches .github, the repository root and docs in order. Use one location. Replace the sample handles in `13-version-control/github/config/CODEOWNERS.example` with real authorized owners who have write access. A later matching pattern wins. Put multiple eligible owners on the same line.
4. In Settings → Rules → Rulesets, create a branch ruleset targeting the practice default branch. Review inherited organization rules. Require a pull request, the agreed approvals, resolved conversations and the exact validation check. Require code owner review only after the owner mapping works. Restrict deletion and force pushes. Keep exceptions narrow and recorded.
5. Review the impact in evaluation mode where offered, then activate only on the test target. If a merge queue is used, ensure the workflow handles `merge_group`. A required job that never reports can block the entire queue.

## Prove the decision

| Test using an authorized topic branch | Expected evidence |
|---|---|
| Draft PR changes an owned path | Inspect matching owners. Automatic review requests normally wait until ready for review |
| Mark ready with a deliberate failed check | Review request and a blocking check with the correct job name |
| Correct the failure on the same branch | New head ID and a new successful check |
| Change the PR after approval | Approval state follows the configured stale-review policy |
| Review is complete | Merge becomes available only after all applicable rules are satisfied |

Compare the PR timeline, workflow run and rule results. If a job is missing, check filters, event type, permissions, required check name and expected app. Avoid creating two jobs with identical names in competing workflows. For cleanup remove the temporary rule through the authorized admin account, restore the original CODEOWNERS file by review and verify the baseline access. Capture only redacted evidence.

## References

[Rulesets](https://docs.github.com/en/repositories/configuring-branches-and-merges-in-your-repository/managing-rulesets/about-rulesets) · [Code owners](https://docs.github.com/en/repositories/managing-your-repositorys-settings-and-features/customizing-your-repository/about-code-owners) · [Merge queues](https://docs.github.com/en/repositories/configuring-branches-and-merges-in-your-repository/configuring-pull-request-merges/managing-a-merge-queue)

[Version Control index](../../overview/docs/00-index.md) · [Previous guide](02-pull-requests.md) · [Next guide](../../gitlab/docs/01-merge-requests.md)
