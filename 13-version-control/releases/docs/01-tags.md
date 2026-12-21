# Tag a release and trace a deployment

> Local practice · Bash or Git Bash · No hosting account required

A branch is expected to move. A tag gives a release a stable name by convention. A lightweight tag points directly to an object. An annotated tag adds a separate object holding a message, tagger and optional signature. A GitHub Release can add notes and downloadable assets on top of a tag. The deployed system can still be running a different build.

## Start in a fresh local lab

In a new Bash or Git Bash terminal at the handbook root, run this setup once for this lesson. The [lab helper](../../labs/docs/01-team-lab.md) creates two practice checkouts and a local remote. Use only the generated directory and return with `cd "$HANDBOOK"` when finished. Review and remove the practice directory afterward.

```bash
HANDBOOK=$PWD
LAB=$(bash 13-version-control/labs/scripts/git-lab.sh start) && cd "$LAB/admin" || exit 1
printf 'Practice folder: %s\n' "$LAB"
```

## Compare both kinds of tags

```bash
git tag preview
git tag -a v1.0.0 -m 'First internal lab release'
git cat-file -t preview
git cat-file -t v1.0.0
git rev-parse v1.0.0 'v1.0.0^{commit}'
git push origin refs/tags/v1.0.0
git -C "$LAB/peer" fetch origin --tags
git -C "$LAB/peer" show --no-patch v1.0.0
git ls-remote --tags origin
```

Expect commit for preview and tag for v1.0.0. The annotated tag's ID differs from its target commit. The peer should receive the named version. Preview stayed local. Publishing only the intended tag avoids sending unrelated private tags.

## Prepare release notes

```bash
printf 'Confirm the listener after a restart.\n' >> docs/runbook.md
git commit -am 'Add a restart check'
git log --oneline v1.0.0..HEAD
git diff --stat v1.0.0 HEAD
git describe --tags --always --dirty
git tag -a v1.0.1 -m 'Clarify restart checks'
git rev-parse 'v1.0.1^{commit}'
```

The range contains the documentation change. If the project follows semantic versioning [major, minor and patch numbers describing compatibility], define its public contract first. A patch normally corrects a compatible defect. A new compatible feature increments minor, and a breaking change increments major for a stable API. For documentation-only edits use the project's release policy.

In a hosted practice project, open Releases, draft a release for the reviewed tag and compare the target commit against the successful build. Record the workflow run, artifact digest [file fingerprint], deployment target and observed version. A tag alone cannot prove an artifact came from a specific workflow. A rollback should redeploy a verified prior artifact and check application and data compatibility. Correct a published mistake with a new reviewed version instead of moving a tag that other users may already have downloaded.

## References

[Git tags](https://git-scm.com/docs/git-tag) · [GitHub releases](https://docs.github.com/en/repositories/releasing-projects-on-github/about-releases) · [Semantic versioning](https://semver.org/)

[Version Control index](../../overview/docs/00-index.md) · [Previous guide](../../automation/docs/01-checks.md) · [Next guide](../../scale/docs/01-large-repositories.md)
