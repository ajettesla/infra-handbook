# Git and GitHub

Updated command reference · Git 2.28 or newer · Bash and Git Bash

## Goal

Pick the command that preserves the work you want to keep. Start with [the first repository](00-first-repository.md) for a continuous exercise. This page collects separate examples. Replace angle-bracket placeholders before running individual commands. Commands grouped as alternatives are independent choices. Practice changes in the [offline lab](../../labs/docs/01-team-lab.md).

## Prerequisites

- Git installed locally (`git --version`)
- A terminal and a project directory you can experiment in
- A GitHub or GitLab account only for hosted exercises. Local paths also work as remotes.
- Related reading: [Git internals](02-git-internals.md) for a deeper look at blobs, trees, and commits

## Steps

### 0. How to read this guide (learning flow)

Git becomes easy when you learn it in this order:

1. What Git is trying to solve (versioning + collaboration)
2. Git's 3 areas (Working Directory, Staging/Index, Repository)
3. Core daily commands (`status` → `add` → `commit` → `log` → `diff`)
4. Branches and merging (how teams work safely)
5. Remotes (GitHub/GitLab and collaboration)
6. Undo and recovery (`reset`/`revert`/`reflog`)
7. Power-user tools (`stash`, `cherry-pick`, interactive rebase)
8. Merge conflicts (how to resolve them properly)
9. Internals (objects, refs, plumbing — so everything "clicks")

Keep that order in mind: every later chapter depends on earlier ones.

### 1. Git, GitHub, GitLab: what they are and why we use them

#### 1.1 The problem Git solves

When developers work on code, they need:

- a history of changes (who changed what and why),
- the ability to undo mistakes safely,
- a way for multiple people to work without overwriting each other,
- a way to create "parallel work streams" (features) and combine them later.

Git solves this by saving commits (snapshots) and organizing them in a history graph.

#### 1.2 Git (tool) vs GitHub/GitLab (platforms)

**Git**

- A version control system installed locally.
- Works offline.
- A normal full clone stores the history reachable from the downloaded references. Shallow and partial clones can omit data.

**GitHub / GitLab**

- Remote hosting, collaboration, and project management.
- Provide:
  - merge/pull requests and code reviews,
  - issues and boards,
  - CI/CD pipelines.

Important: Git is the core system. GitHub/GitLab are "services around Git."

### 2. The core Git model: repo, commits, snapshots, and the "three areas"

#### 2.1 Key definitions (used everywhere later)

| Term | Meaning |
|---|---|
| Repository (repo) | The project plus the Git database (usually the `.git/` folder). |
| Commit | A saved snapshot plus metadata (author/time/message). |
| Snapshot | Git stores the state of files at that moment (efficiently). |
| Hash | An ID for objects/commits; Git uses hashes as identifiers. |
| Branch | A movable pointer to a commit (more in Chapter 6). |
| Remote | Another copy of a repository (usually on GitHub/GitLab). |

#### 2.2 The three areas of Git (most important foundation)

Git manages your changes across these areas:

| Area | What it is |
|---|---|
| Working Directory | Your actual files on disk. |
| Staging Area (Index) | A "prepare the next commit" area. You choose what goes into the next commit. |
| Repository (`.git` history) | Stored commits and history. |

Staging gives you control over the next snapshot. You can

- commit only part of your work (clean commits),
- separate unrelated changes into separate commits,
- review what you are about to commit.

#### 2.3 The "Three Trees" mental model (how commands move changes)

Think of:

- **HEAD** usually names the current branch. With detached HEAD it refers directly to a commit. Before the first commit, the branch has no saved snapshot.
- **Index** = snapshot being prepared (staged)
- **Working tree** = current files

Most Git commands move content between these:

| Command | Movement |
|---|---|
| `git add` | Working tree → Index |
| `git commit` | Index → HEAD |
| `git restore -- path` | Index → working tree by default |
| `git restore --staged -- path` | HEAD → index by default |
| `git reset` | Moves HEAD and/or Index (Chapter 9) |

This model connects almost every Git command logically.

### 3. Installing identity and starting a repository

#### 3.1 git config (who you are)

Git records your author name and email in commits. A missing identity can prevent the first commit. An incorrect one can attribute work to the wrong account.

In an existing project, set a project-specific author and check where Git found it.

```bash
git config --local user.name "Lab Admin"
git config --local user.email "admin@example.invalid"
git config --show-origin --get user.email
```

Use your approved name and verified email for real work. Use `--global` only when one default should apply across your account. [Login and repository access](../../github/docs/01-access.md) are separate from commit authorship.

#### 3.2 git init (create a new repo)

Initialize a new directory once. The name after `--initial-branch` selects the first branch, which will become a saved reference when you make the first commit.

```bash
git init --initial-branch main demo
cd demo
# Configure the local identity from 3.1 here.
```

The new `.git/` directory holds the object database, references and local settings.

#### 3.3 git clone (copy an existing repo)

Clone an existing project when its source history is already available elsewhere. Git normally configures origin and checks out the remote default branch.

```text
git clone <url>
```

### 4. Seeing what's going on: status, log, diff (before editing)

Before editing, check your current branch and compare what is saved, staged and still being changed.

#### 4.1 git status

Run status before staging or switching branches. Compare the staged, unstaged and untracked paths with your intended change.

```bash
git status
git status -s    # short
git status -v    # verbose
```

**Typical interpretation:**

- "Changes not staged for commit" = modified in the working directory
- "Changes to be committed" = staged in the index
- "Untracked files" = not added yet

#### 4.2 git log

Start with the latest commits. Add the graph and branch names when the history splits, or a patch when you need to read the changes.

```bash
git log
git log -n 5
git log --oneline
git log --graph --decorate --oneline
git log -p
```

**Filtering examples:**

```bash
git log --since="1 week ago"
git log --author="ajet"
git log --grep="MODIFIED"
git log --since="2025-04-05" --until="2026-04-05"
git log --pretty=format:'%h %ad %s' --date=short
```

#### 4.3 git diff

Compare the working copy to the index and the index to HEAD separately. A clean first diff can still leave staged work.

```bash
git diff              # working directory vs index
git diff --staged     # index vs HEAD (what will be committed)
```

#### 4.4 git show

Inspect one change before applying, reverting or discussing it. A merge commit may need comparison with each parent.

```text
git show <commit_hash>
```

### 5. Making commits properly (add, commit, amend, remove)

Now that you can "see," this chapter shows you how to record history.

#### 5.1 git add

Choose the exact paths for your next commit. Staging records their current content while leaving the working files in place.

```bash
git add -- service.conf
git diff --cached -- service.conf
```

Git snapshots the selected content at staging time. Later edits remain outside the index. With nothing staged, a normal commit stops. Review `git add -p` for selected changes and use `git add .` only after reviewing all affected paths.

#### 5.2 git commit

Record the reviewed index as one new snapshot. Write a message that describes the decision behind the change.

```bash
git commit -m "message"
```

**Best practice:** one commit = one logical change. Keep it small and explain *why*, not only *what*.

#### 5.3 git commit -a (commit tracked changes without the staging step)

The short form automatically includes modified and deleted tracked paths. It can also include unrelated edits. Review tracked changes before using it.

```bash
git commit -a -m "message"
```

**Important limitation:** it does not add new files (untracked files). New files still need `git add`.

#### 5.4 Removing from staging (without deleting the file)

**Option A: `git restore --staged`**

Copies the HEAD version into the index for that path. Your working file keeps its current contents. A newly added path becomes untracked. Before the first commit use `git rm --cached -- path` for a newly staged file.

```text
git restore --staged <file>
```

**Option B: `git rm --cached`**

Remove a path from the index and keep its current working copy.

```text
git rm --cached <file>
```

Two common uses follow.

- you accidentally committed a file that should be ignored (like `.env`),
- you want to keep a working copy here and record a deletion in the next commit.

Other checkouts can lose their tracked copy when they receive that deletion. Back up any necessary local files. For an exposed credential, [revoke or rotate it immediately](../../security/docs/01-secrets-and-signing.md).

#### 5.5 Amend (modify the last commit)

**`git commit --amend -m "Explain the corrected configuration"`**

Amending replaces the last commit. Use it to correct a message or include a forgotten change in an unpublished commit. Check the staged diff first.

```text
git add <missing_file>
git commit --amend -m "Explain the corrected configuration"
```

**Keep the same message:**

```bash
git commit --amend --no-edit
```

Warning: if you already pushed the commit to a shared remote, amending rewrites history and can confuse others (Chapters 10 and 12).

#### 5.6 Signed-off and signed commits

**`-s` sign-off (DCO)**

Adds a `Signed-off-by` line (policy compliance in many orgs):

```bash
git commit -s -m "message"
```

**`-S` cryptographic signature**

Signs the commit with GPG/SSH depending on config:

```bash
git commit -S -m "message"
```

#### 5.7 Empty commit

A deliberately empty commit can test a push-triggered workflow when its branch and path filters allow the event.

```bash
git commit --allow-empty -m "dummy"
```

### 6. Branching: how teams work safely

#### 6.1 What a branch really is

A branch is a pointer to a commit. When you commit on a branch, the pointer moves forward.

This connects to Chapter 2: commits are snapshots; branches are pointers.

#### 6.2 Listing branches: git branch

```bash
git branch        # local branches
git branch -r     # remote branches
git branch -a     # all
```

#### 6.3 Switching and creating branches (recommended way)

**`git switch`**

Use switch to change branches. To replace files, use restore after inspecting the diff.

```text
git switch <branch>
git switch -c <new-branch>   # create and switch
```

**Also supported — `git checkout`**

Still works, but overloaded (branches + files):

```text
git checkout <branch>
git checkout -b <new-branch>
```

You can also move to a particular commit:

```text
git checkout <commit_hash>
```

Be cautious with this: you can lose track of the latest commit. Before you move, note the current commit hash so you can jump back. `git reflog` shows where HEAD has been.

#### 6.4 Rename and delete branches

```text
git branch -m old new
git branch -d <branch>
```

### 7. Combining work: merge vs rebase (and when to use each)

#### 7.1 git merge

Switch to the receiving branch first. Merging the feature there either moves that branch forward or joins histories.

```bash
git switch main
git merge feature/login
```

**Types of merges:**

- **Fast-forward:** if `main` has not diverged, Git just moves the pointer.
- **Merge commit:** if both sides diverged, Git creates a new merge commit.

#### 7.2 git rebase

Replay feature changes on a new base when a private branch should follow an updated main. In a remote project verify that local main is current first.

```bash
git switch feature/login
git rebase main
```

**Warning (very important):** rebase rewrites commit hashes. Avoid rebasing commits that others have already pulled (shared history).

### 8. Remotes: collaboration with GitHub/GitLab

This chapter builds on branches: remote branches are just branch pointers stored on the remote.

#### 8.1 git remote and origin

Inspect the remote names and destinations. Remote URLs may reveal private details. Redact them before sharing terminal output.

```bash
git remote
git remote -v
git remote show origin
```

#### 8.2 git fetch vs git pull

**git fetch** — downloads updates from the remote and does not modify your current branch:

```bash
git fetch origin
```

`git pull` fetches and integrates into your currently checked-out branch. To update a clean local main without automatically combining divergent histories, run the following.

```bash
git switch main
git pull --ff-only origin main
```

If the branches have separate commits, stop and inspect [the two histories](../../collaboration/docs/01-remotes.md). A fetch normally updates origin/main while local main stays in place.

#### 8.3 git push and upstream tracking

**First push (set upstream):**

```bash
git push -u origin feature/login
```

After upstream is set, you can often just run:

```bash
git push
git pull --ff-only
```

Fetch all remotes, or one branch:

```text
git fetch --all
git fetch origin <branch>
```

#### 8.4 Delete remote branch

Only delete an owned branch once its work is integrated and the team is finished with it. This changes the shared server.

```bash
git push origin -d feature/login
```

#### 8.5 Prune deleted remote branches

With standard fetch settings, pruning removes stale local remote-tracking names. Check `git remote prune origin --dry-run` first, especially if you also fetch tag references explicitly.

```bash
git fetch --prune
# or
git remote update origin --prune
```

### 9. Undo and recovery (safe thinking framework)

#### 9.1 Choose the correct undo tool (concept first)

| If you want to... | Use |
|---|---|
| undo local working changes | `restore` |
| move HEAD backward | `reset` |
| undo a commit safely on shared branches | `revert` |
| recover "lost" commits | `reflog` |

#### 9.2 git restore

**Discard working directory changes:**

```text
git restore <file>
```

This replaces the working file with the **staged** version by default. Unstaged edits can be lost. To read the committed version safely first, use `git show HEAD:service.conf`. Compare both diffs before restoring.

**Unstage changes:**

```text
git restore --staged <file>
```

The working file stays intact. The index now matches the path in HEAD.

#### 9.3 git reset (moves the branch pointer; can also change staging)

**Soft reset (keep staged):**

```text
git reset --soft <commit>
```

The current branch moves. The index and working files stay as they were.

**Mixed reset (default; keep unstaged):**

```text
git reset --mixed <commit>
```

The branch moves and the index matches the target commit. Working files remain available for review.

**Hard reset (danger):**

```text
git reset --hard <commit>
```

This replaces the index and tracked working files and can remove untracked paths that obstruct checkout. It leaves many unrelated untracked files intact. Preserve a copy before using it. See [recovery by state](../../recovery/docs/01-undo.md).

#### 9.4 git revert (safe undo in shared history)

```text
git revert <commit>
```

Revert applies the inverse change in a new commit. It preserves shared history but can conflict with later edits. Review and test the result.

#### 9.5 git reflog (recovery tool)

A reflog [local record of where a reference pointed] may still name a commit after a branch moved. Find the right entry, inspect it and create a second branch pointing to it. This preserves the current checkout.

```bash
git reflog show --date=iso HEAD
# Replace the example entry with the one you identified.
git show --stat 'HEAD@{1}'
git branch recovered-work 'HEAD@{1}'
git log -1 recovered-work
```

Entries can expire and are local to that repository. A reflog cannot reconstruct every unsaved edit. [Try the recovery exercise](../../recovery/docs/01-undo.md).

### 10. Power-user daily tools: stash, cherry-pick, interactive rebase

#### 10.1 git stash (save work temporarily without committing)

Stash tracked edits temporarily when you need a clean checkout. Give the entry a name that will make sense after you return.

```bash
git stash push -m "WIP: login form"
git stash list
git stash show -p 'stash@{0}'
git stash apply 'stash@{0}'
```

The default captures tracked changes. Add `-u` for untracked files only after checking the list for sensitive material. Apply keeps the saved entry. Pop removes it after successful application. Choose one. Inspect the result before dropping any saved entry. See [parallel work](../../collaboration/docs/03-parallel-work.md).

#### 10.2 git cherry-pick (copy specific commit(s) onto the current branch)

Apply a focused change to the current branch. For example, transfer a reviewed incident fix to a maintenance branch without bringing every newer feature.

```text
git cherry-pick <commit_hash>
```

**Cherry-pick multiple commits:**

```text
git cherry-pick <hash1> <hash2>
```

**Common conflict:** cherry-pick can cause conflicts. The resolution process is the same pattern as merges (Chapter 11).

#### 10.3 Interactive rebase (clean history like a pro)

Interactive rebase lets you combine related commits, reorder them, edit messages or remove a change. Review the range and create a backup branch first. This example selects the five most recent commits.

```bash
git rebase -i HEAD~5
```

You will see a todo list like:

| Action | What it does |
|---|---|
| `pick` | keep the commit |
| `reword` | change the message |
| `squash` | combine into the previous commit |
| `drop` | remove the commit |

**Golden rule:** interactive rebase rewrites commit hashes — use it before pushing, or only when coordinated.

### 11. Merge conflicts: why they happen and how to resolve them (step-by-step)

#### 11.1 What a conflict really means

Git may stop when it cannot choose the correct final version. Common causes include the following.

- the same lines were changed differently in two branches, or
- one branch deleted a file while another modified it.

Conflicts can happen during:

- merge,
- rebase,
- cherry-pick,
- sometimes pull (because pull merges/rebases).

#### 11.2 Conflict resolution workflow (universal steps)

These steps work for merge/rebase/cherry-pick conflicts.

**Step 1: Identify conflicted files**

```bash
git status
```

**Step 2: Open conflicted files and resolve the markers**

You will see markers like:

```text
<<<<<<<
=======
>>>>>>>
```

You must edit the file so it contains the final correct code (remove the markers).

**Step 3: Stage resolved files**

```text
git add <file>
```

**Step 4: Continue the operation**

If you were merging, Git often prepares the merge commit message automatically:

```bash
git commit
```

If you were rebasing:

```bash
git rebase --continue
```

If you were cherry-picking:

```bash
git cherry-pick --continue
```

**Step 5: If you want to abort**

```bash
git merge --abort          # for an active merge
# git rebase --abort       # alternative for a rebase
# git cherry-pick --abort  # alternative for a cherry-pick
```

#### 11.3 Best practices to reduce conflicts

- Pull/rebase frequently on feature branches.
- Keep commits small and focused.
- Avoid long-lived branches.
- Coordinate on "hot files" (same config files, same modules).

### 12. Git internals (so everything makes perfect sense)

This chapter explains why Git commands behave the way they do. For a hands-on walkthrough of creating objects, see [Git internals](02-git-internals.md).

#### 12.1 Git objects: blob, tree, commit

| Object | Contains |
|---|---|
| Blob | File content only. |
| Tree | Directory listing: names + permissions + pointers to blobs/trees. |
| Commit | Metadata + pointer to a tree + parent commits. |
| Tag object | Target object, tag name, tagger, message and optional signature for an annotated tag. |

Meaning: each commit points to a tree that points to all files.

#### 12.2 git cat-file (inspect objects by hash)

Inspect a stored object by its ID. Check the type before interpreting the output, especially when a tag has its own object.

```text
git cat-file -t <hash>   # type
git cat-file -p <hash>   # pretty-print content
git cat-file -s <hash>   # size
```

#### 12.3 git show-ref (inspect refs: branches/tags)

List references stored in this checkout. Use `git ls-remote origin` when you need the current server values.

```bash
git show-ref
git show-ref --heads
git show-ref --tags
```

#### 12.4 Creating objects manually (plumbing demo)

Use a fresh lab clone with its own local identity. Save the output of each command. A low-level commit is independent of your current branch until a reference points to it.

```bash
blob=$(printf 'Hello, Git!\n' | git hash-object -w --stdin)
tree=$(printf '100644 blob %s\thello.txt\n' "$blob" | git mktree)
commit=$(git commit-tree "$tree" -m "Build a lab snapshot")
git cat-file -p "$commit"
git cat-file -p "$tree"
git cat-file -p "$blob"
```

#### 12.5 git read-tree and git checkout-index (advanced plumbing)

Use a separate index [staging file] and output directory so your current staged changes and files stay in place. Continue in the same Bash shell.

```bash
scratch=$(mktemp -d)
(
  export GIT_INDEX_FILE="$scratch/index"
  git read-tree "$tree"
  git checkout-index --all --prefix="$scratch/"
)
cat "$scratch/hello.txt"
git status --short
```

Expect Hello, Git! in the temporary file and no new working changes. Remove the two generated files and their temporary directory after inspection. The [internals lab](02-git-internals.md) shows how to retain the new commit.

### 13. Putting it all together (typical real workflows)

#### 13.1 Clean commit workflow

1. Edit files.
2. `git status`
3. `git diff`
4. `git add <files>`
5. `git diff --staged`
6. `git commit -m "meaningful message"`
7. `git push`

#### 13.2 Feature branch workflow (team standard)

1. `git switch -c feature/x`
2. Commit small changes.
3. Run `git fetch origin` and compare `HEAD...origin/main`. Merge origin/main into a shared branch or rebase only private work.
4. Push your topic branch and [open a request for review](../../github/docs/02-pull-requests.md).
5. Merge after the required checks and approvals.

#### 13.3 Hotfix cherry-pick workflow

A bugfix commit exists in one branch, and you want only that commit on the release branch:

```text
git switch release
git cherry-pick <bugfix_commit>
```

#### 13.4 Emergency context switch (stash)

```bash
git stash push -m "WIP"
git stash list
# After checking the saved entry, switch branches for the urgent work.
# Return to the original branch and re-check the entry before applying.
git stash show --stat 'stash@{0}'
git stash apply 'stash@{0}'
```

## Verify

Check that the repository is in the state you expect:

```bash
git status
git log --oneline --graph --decorate -n 10
git diff --staged
git show HEAD
git remote -v
git cat-file -p HEAD
```

Expected results:

- `git status` reports the correct branch and a clean (or intentionally dirty) working tree.
- `git log` shows your commits in the expected order, with branch/tag labels.
- `git diff --staged` is empty after committing what you intended.
- `git show` normally prints commit information and a patch. Use `git show --no-patch --format=raw HEAD` for tree and parent IDs.
- `git remote -v` lists configured remotes. A new local repository can have none.
- `git cat-file -p` prints the raw commit object (tree, author, committer, message).

## Troubleshooting

| Symptom | Likely cause | Fix |
|---|---|---|
| `git commit` says "nothing to commit" | Changes were never staged, or the file is untracked | Run `git status`, then `git add <file>` and commit again |
| New file missing from a `commit -a` | `-a` only stages tracked files | `git add <new_file>` before committing |
| Commits show the wrong name/email | Identity not set, or set in the wrong scope | Check `git config --show-origin --get user.email`. Set name and email separately. Amend only an unpublished local commit after reviewing the index |
| Committed a file that should be ignored (e.g. `.env`) | File was added before the ignore rule existed | Revoke exposed credentials first, then stop tracking the file and review earlier copies |
| Need to unstage a file but keep edits | File is staged in the index | `git restore --staged -- <file>` |
| Need to discard local edits | Working tree changes are unwanted | `git restore <file>` (destructive) |
| "Lost" commits after `reset` or `rebase` | HEAD moved and commits are no longer reachable by a branch | Find the ID in `git reflog` and run `git branch recovered-work <hash>` |
| `git push` rejected, or "no upstream branch" | Remote has newer commits, or upstream is not set | Fetch and compare divergence, then integrate per team policy. For an unpublished branch use `git push -u origin <branch>` |
| Conflict markers in files after merge/rebase | Git could not auto-merge overlapping changes | Resolve the file, `git add <file>`, then `git commit` / `git rebase --continue` |
| `git branch -d` refuses to delete | Branch has unmerged commits | Merge it first, or confirm with `git log main..BRANCH` that no work would be lost |
| Amended a commit that was already pushed | History was rewritten on a shared branch | Coordinate with the team; prefer `git revert` for shared history |

## References

- [Restore paths](https://git-scm.com/docs/git-restore) · [Reset modes](https://git-scm.com/docs/git-reset) · [Reflog](https://git-scm.com/docs/git-reflog) · [Stash](https://git-scm.com/docs/git-stash)

- Official docs: [Pro Git book](https://git-scm.com/book/en/v2)
- GitHub: [GitHub Docs](https://docs.github.com)
- Related guide: [Git internals](02-git-internals.md)
- Section index: [Version Control](../../overview/docs/00-index.md)
