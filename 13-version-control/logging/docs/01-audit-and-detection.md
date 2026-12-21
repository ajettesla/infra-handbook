# Investigate Git, GitHub and CI activity

> Hosted practice · Verify in an authorized test project

Start with a single question. Which account submitted a change, which commit was approved, which revision was tested and which build reached the target? Each system sees a different part of the sequence. Record all times in UTC and keep the original source alongside normalized fields.

## Select the evidence source

| Evidence | Where to obtain it | What it cannot prove alone |
|---|---|---|
| Local commits and patches | `git log`, `git show`, `git diff` and parent IDs | Which account pushed, approved or deployed |
| Local reference changes | `git reflog show HEAD --date=iso` in that checkout | Actions on another machine or events that expired |
| Account security history | GitHub personal Settings → Security log | Complete activity by every repository collaborator |
| Review and merge | PR timeline, changed files, reviewers and merge details | Runtime health after deployment |
| CI | Actions → workflow → run → job → step | Successful release or publication when the deployment was skipped |
| Organization audit | Authorized owner opens organization Settings → Logs → Audit log | Full local edit history or all Git operations in the web search |
| Runtime | Deployment records, image digest, service and monitoring logs | Which developer authored or approved the source |

This handbook belongs to a personal account. Do not assume an organization audit source exists for it. Run the organization portion only with permission in an appropriate test organization. GitHub Enterprise Cloud keeps Git events for a much shorter period than other audit events. Its documented window is seven days for Git events and 180 days for ordinary enterprise audit events. Verify the product, plan, version and organization settings. Self-hosted GitHub Enterprise Server can require separate Git event enablement. A connector cannot recover records after the source discards them.

## Trace one approved practice change

1. In the practice repository from [the PR lab](../../github/docs/02-pull-requests.md), record repository owner, repository ID, PR number, test start UTC, base and head commit IDs. Use a unique harmless marker in the PR title. Push one reviewed documentation change.
2. Capture the local history, hosted review decision, actor, timestamps and the final merge ID. A squash or rebase may change IDs. Use the PR's actual merge record to bridge the two histories.
3. Inspect the Actions event, run ID, attempt, checked commit, job results and deployment outcome. Compare them with the deployed version or Pages publication record. A synthetic PR merge commit can differ from the source head.
4. In an authorized organization, search audit records by repository, time range, actor and action. Check the documented event types for that host. Where supported, request Git events explicitly via the audit API or JSON export. A default web-only search may omit them.

Read-only local and hosted examples follow. Use the practice repository root with the GitHub CLI signed in. Replace the prompts with the actual identifiers.

```bash
git log -5 --format='%H %P %aI %cI %s'
git reflog show HEAD -5 --date=iso
read -r -p 'Practice pull request number: ' PR
gh pr view "$PR" --json number,url,headRefOid,baseRefName,mergedAt,mergeCommit,reviewDecision
gh run list --limit 10 --json databaseId,event,headSha,conclusion,createdAt
```

For an authorized GitHub Enterprise Cloud audit API session, this optional one-page check selects a small sample and prints limited fields. Use an approved credential provider, a private terminal and the least access required. Keep raw results out of the handbook. An HTTP 403 or 404 is a permissions, plan or scope question before it is evidence of inactivity.

```bash
read -r -p 'Authorized organization: ' ORG
read -r -p 'Practice repository name: ' REPO
gh api --method GET "/orgs/$ORG/audit-log" \
  -f include=all -f phrase="repo:$ORG/$REPO" -F per_page=30 \
  --jq '.[] | {action,actor,repo,created_at,_document_id}'
```

## Route and verify

For ongoing ingestion choose a supported audit stream, API collection or approved webhook [outbound notification for a selected event]. Verify actual source coverage before designing an alert. For API collection, follow pagination, checkpoint successful reads, overlap the previous window slightly and deduplicate by source event ID when present. Handle throttling and preserve the last successful cursor. For a webhook, verify the delivery signature through a maintained library, record delivery ID and reject duplicate processing. Treat an API failure and a page with zero results as separate states.

| Source evidence | Keep in the event record | Validation |
|---|---|---|
| Source identity | Hosting instance, organization, repo ID and full name | A rename should not silently become a different repository |
| Event | Action, event ID, source time, actor ID and actor type | Separate user, app and bot. Check original units before converting epoch time |
| Change | Ref, old and new commit IDs, PR number, review decision | Populate only when supplied or linked by reliable evidence |
| Automation | Workflow, run ID, run attempt, job and conclusion | A rerun has its own attempt. Keep skipped and cancelled separate |
| Delivery | Collection timestamp, SIEM arrival UTC, parser version and duplicate count | Calculate arrival delay and check clock differences |

A SIEM [security information and event management platform] can correlate the records once those fields are retained. In Splunk or Google SecOps first locate the raw practice event, then compare the parsed actor, target, action and timestamp. Confirm the actual source and field names in the installed parser. See [collection and detection guides](../../../08-security/siem/docs/00-index.md).

## Three defensive tests

| Question | Evidence and test | Avoid a false conclusion |
|---|---|---|
| Did newly granted access precede a push? | In an approved test organization, match `repo.add_member` to `git.push` by organization, repository and the added account within a chosen lab interval. Confirm the grant's target field in the raw event | The administrator granting access and the recipient are different actors. A push can be expected onboarding |
| Did a workflow change alter delivery? | Review the PR diff under .github/workflows, review decision, final merge commit and subsequent run | A changed YAML file alone proves neither permission escalation nor execution |
| Did collection stop? | Compare a known approved source event with the collector cursor, request result, parser and SIEM arrival | A quiet repository, a short retention window and a failed collector have different causes |

Record the actual event names and available fields. Where a provider omits a join key, mark the result inconclusive. Restore temporary test permissions and remove any test-only delivery configuration. Preserve audit records under the applicable retention policy.

## References

[Personal security log](https://docs.github.com/en/authentication/keeping-your-account-and-data-secure/reviewing-your-security-log) · [Organization audit log](https://docs.github.com/en/organizations/keeping-your-organization-secure/managing-security-settings-for-your-organization/reviewing-the-audit-log-for-your-organization) · [Audit event dictionary](https://docs.github.com/en/organizations/keeping-your-organization-secure/managing-security-settings-for-your-organization/audit-log-events-for-your-organization) · [Enterprise audit API](https://docs.github.com/en/enterprise-cloud%40latest/admin/monitoring-activity-in-your-enterprise/reviewing-audit-logs-for-your-enterprise/using-the-audit-log-api-for-your-enterprise) · [Organization endpoints](https://docs.github.com/en/rest/orgs/orgs#get-the-audit-log-for-an-organization)

[Version Control index](../../overview/docs/00-index.md) · [Previous guide](../../security/docs/01-secrets-and-signing.md)
