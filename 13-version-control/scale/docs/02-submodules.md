# Pin and update a submodule

> Local practice · Bash or Git Bash · No hosting account required

A submodule [another Git repository pinned inside a parent project] has its own history. The parent stores a special entry called a gitlink [the chosen child commit ID] plus a path and URL in .gitmodules. This works well for independently released dependencies. Copying a reviewed version into one repository can simplify distribution when independent history is unnecessary.

## Start in a fresh local lab

In a new Bash or Git Bash terminal at the handbook root, run this setup once for this lesson. The [lab helper](../../labs/docs/01-team-lab.md) creates two practice checkouts and a local remote. Use only the generated directory and return with `cd "$HANDBOOK"` when finished. Review and remove the practice directory afterward.

```bash
HANDBOOK=$PWD
LAB=$(bash 13-version-control/labs/scripts/git-lab.sh start) && cd "$LAB/admin" || exit 1
printf 'Practice folder: %s\n' "$LAB"
```

## Set up an entirely local dependency

```bash
git init -b main "$LAB/library"
git -C "$LAB/library" config user.name 'Lab Library'
git -C "$LAB/library" config user.email 'library@example.invalid'
printf 'schema=1\n' > "$LAB/library/schema.conf"
git -C "$LAB/library" add -- schema.conf
git -C "$LAB/library" commit -m 'Publish the first schema'
git -c protocol.file.allow=always submodule add "$LAB/library" vendor/schema
git add -- .gitmodules vendor/schema
git commit -m 'Pin the reviewed schema revision'
git ls-tree HEAD vendor/schema
git clone "$LAB/admin" "$LAB/consumer"
git -C "$LAB/consumer" submodule status
git -C "$LAB/consumer" config -f .gitmodules --get-regexp '^submodule\.'
```

Expect mode 160000 and a leading minus for the uninitialized copy. Inspect the printed URL before fetching. The file protocol exception here applies only to one command for a repository created by this exercise. Never allow file transport globally or use this exception for an unfamiliar project.

```bash
git -C "$LAB/consumer" -c protocol.file.allow=always submodule update --init -- vendor/schema
git -C "$LAB/consumer/vendor/schema" rev-parse HEAD
git -C "$LAB/consumer" submodule status
cat "$LAB/consumer/vendor/schema/schema.conf"
```

The child ID should match the parent entry. Submodules commonly check out a detached HEAD. Create a branch inside the child before editing it. For an upgrade, publish the reviewed child commit to its own accessible remote first. Check out that revision in the parent's submodule, inspect `git diff --submodule=log`, then stage the submodule path in the parent and commit the updated pin. Verify from a fresh clone.

If the parent points to an unavailable child, check URL, access and whether the child commit was published. After a reviewed URL change, use `git submodule sync --recursive`. A local absolute path like this lab's must never be published as a team dependency. To undo an upgrade, restore the earlier parent pin on a review branch, preserve local child edits, then update the child checkout to match.

## References

[Working with submodules](https://git-scm.com/docs/git-submodule) · [Submodule structure](https://git-scm.com/docs/gitsubmodules)

[Version Control index](../../overview/docs/00-index.md) · [Previous guide](01-large-repositories.md) · [Next guide](../../security/docs/01-secrets-and-signing.md)
