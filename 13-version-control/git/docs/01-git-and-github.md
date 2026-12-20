# Git and GitHub

> **Status:** imported · **Source:** Google Docs — "Git and GitHub" · **Last tested:** — · **Applies to:** Git

## Goal

Learn Git from first principles: the three areas, the core daily commands, branches and merging, remotes, undo and recovery, power-user tools, conflict resolution, and the object model underneath. By the end you will know which command to reach for and why it behaves that way.

## Prerequisites

- Git installed locally (`git --version`)
- A terminal and a project directory you can experiment in
- A GitHub or GitLab account for the remote and collaboration sections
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
- Stores the full history on your machine.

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

**Why staging exists (why not commit directly?)**

Staging lets you:

- commit only part of your work (clean commits),
- separate unrelated changes into separate commits,
- review what you are about to commit.

#### 2.3 The "Three Trees" mental model (how commands move changes)

Think of:

- **HEAD** = snapshot of the last commit
- **Index** = snapshot being prepared (staged)
- **Working tree** = current files

Most Git commands move content between these:

| Command | Movement |
|---|---|
| `git add` | Working tree → Index |
| `git commit` | Index → HEAD |
| `git restore` | HEAD/Index → Working tree |
| `git reset` | Moves HEAD and/or Index (Chapter 9) |

This model connects almost every Git command logically.

### 3. Installing identity and starting a repository

#### 3.1 git config (who you are)

**What it does:** sets your identity for commits (name/email), plus other Git behavior.

**Why we use it:** commits record author info. Without this, Git may block commits or use the wrong identity.

**How to use:**

```bash
git config --global user.name "Your Name"
git config --global user.email "you@example.com"
git config --list
```

**Notes:**

- `--global` applies to all repos on your machine.
- Without `--global`, it sets the value for only the current repo.

#### 3.2 git init (create a new repo)

**What it does:** creates a `.git/` folder, turning your directory into a Git repository.

**Why we use it:** to start tracking a project with Git.

**How to use:**

```bash
git init
git init --initial-branch main
```

**What happens internally (conceptually):** `.git/` is created (objects database, refs, config).

#### 3.3 git clone (copy an existing repo)

**What it does:** downloads a remote repo and sets up the `origin` remote automatically.

**Why we use it:** to start working on an existing GitHub/GitLab project.

**How to use:**

```bash
git clone <url>
```

### 4. Seeing what's going on: status, log, diff (before editing)

This chapter gives you "visibility commands." You should use these constantly.

#### 4.1 git status

**What it does** — shows:

- which files are modified,
- which are staged,
- which are untracked,
- which branch you are on.

**Why we use it:** it is your "dashboard" before any add/commit/push.

**How to use:**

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

**What it does:** shows commit history.

**Why we use it:** to understand what changed, when, and by whom, and to find commit hashes.

**How to use:**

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
git log --pretty=<format>    # e.g. --pretty=oneline
```

#### 4.3 git diff

**What it does:** shows line-by-line differences between areas.

**Why we use it:** to review changes before staging/committing and to keep commits clean.

**How to use (very important):**

```bash
git diff              # working directory vs index
git diff --staged     # index vs HEAD (what will be committed)
```

#### 4.4 git show

**What it does:** shows a specific commit (metadata + diff) or object.

**Why we use it:** to inspect exactly what a commit did.

**How to use:**

```bash
git show <commit_hash>
```

### 5. Making commits properly (add, commit, amend, remove)

Now that you can "see," this chapter shows you how to record history.

#### 5.1 git add

**What it does:** moves changes from the working directory into the staging area (index).

**Why we use it:** because commits are made from what is staged, not directly from your files.

**How to use:**

```bash
git add <file>
git add .
```

**Common mistake:** people edit files and run `git commit` but forget `git add`. Then the commit is empty or missing changes.

#### 5.2 git commit

**What it does:** creates a commit from the staged snapshot (index → repository/HEAD).

**Why we use it:** to save a meaningful checkpoint in history.

**How to use:**

```bash
git commit -m "message"
```

**Best practice:** one commit = one logical change. Keep it small and explain *why*, not only *what*.

#### 5.3 git commit -a (commit tracked changes without the staging step)

**What it does:** automatically stages tracked modified/deleted files, then commits.

**Why we use it:** fast commits for small edits when you do not need careful staging.

**How to use:**

```bash
git commit -a -m "message"
```

**Important limitation:** it does not add new files (untracked files). New files still need `git add`.

#### 5.4 Removing from staging (without deleting the file)

**Option A: `git restore --staged`**

What it does: unstages a file (index → working directory), keeping your edits.

```bash
git restore --staged <file>
```

**Option B: `git rm --cached`**

What it does: removes a file from Git tracking (index) but keeps it on disk.

```bash
git rm --cached <file>
```

Why we use `rm --cached`:

- you accidentally committed a file that should be ignored (like `.env`),
- you want Git to stop tracking a file but not delete it locally.

#### 5.5 Amend (modify the last commit)

**`git commit --amend -m "$MSG"`**

What it does: rewrites the last commit (replaces it).

Why we use it:

- fix the commit message,
- add missing files/changes to the last commit.

How:

```bash
git add <missing_file>
git commit --amend -m "$MSG"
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

Why: trigger CI/CD, mark a milestone, test a pipeline:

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

Why: modern and clearer than `checkout`.

```bash
git switch <branch>
git switch -c <new-branch>   # create and switch
```

**Legacy: `git checkout`**

Still works, but overloaded (branches + files):

```bash
git checkout <branch>
git checkout -b <new-branch>
```

You can also move to a particular commit:

```bash
git checkout <commit_hash>
```

Be cautious with this: you can lose track of the latest commit. Before you move, note the current commit hash so you can jump back. `git reflog` shows where HEAD has been.

#### 6.4 Rename and delete branches

```bash
git branch -m old new
git branch -d <branch>
```

### 7. Combining work: merge vs rebase (and when to use each)

#### 7.1 git merge

**What it does:** combines another branch into your current branch.

**Why we use it:** to integrate finished feature work into the main branch.

**How:**

```bash
git switch main
git merge feature/login
```

**Types of merges:**

- **Fast-forward:** if `main` has not diverged, Git just moves the pointer.
- **Merge commit:** if both sides diverged, Git creates a new merge commit.

#### 7.2 git rebase

**What it does:** moves (replays) your commits on top of another base commit.

**Why we use it:** to keep a clean linear history and avoid many merge commits.

**How:**

```bash
git switch feature/login
git rebase main
```

**Warning (very important):** rebase rewrites commit hashes. Avoid rebasing commits that others have already pulled (shared history).

### 8. Remotes: collaboration with GitHub/GitLab

This chapter builds on branches: remote branches are just branch pointers stored on the remote.

#### 8.1 git remote and origin

**What it does:** shows/controls remote repo connections.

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

**git pull** — fetch + integrate into your current branch (merge or rebase, depending on config):

```bash
git pull origin main
```

Why prefer fetch sometimes: it is safer; you can inspect first.

#### 8.3 git push and upstream tracking

**First push (set upstream):**

```bash
git push -u origin main
```

After upstream is set, you can often just run:

```bash
git push
git pull
```

Fetch all remotes, or one branch:

```bash
git fetch --all
git fetch origin <branch>
```

#### 8.4 Delete remote branch

```bash
git push origin -d feature/login
```

#### 8.5 Prune deleted remote branches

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

```bash
git restore <file>
```

Why: abandon edits and return the file to its last committed state.

**Unstage changes:**

```bash
git restore --staged <file>
```

Why: keep edits but remove them from the index.

#### 9.3 git reset (moves the branch pointer; can also change staging)

**Soft reset (keep staged):**

```bash
git reset --soft <commit>
```

Why: keep your work staged but change commit history.

**Mixed reset (default; keep unstaged):**

```bash
git reset --mixed <commit>
```

Why: keep your work but unstage it for editing.

**Hard reset (danger):**

```bash
git reset --hard <commit>
```

Why: throw away local changes completely (use carefully).

#### 9.4 git revert (safe undo in shared history)

```bash
git revert <commit>
```

Why: creates a new commit that cancels the effects of an earlier commit — safe even after pushing.

#### 9.5 git reflog (recovery tool)

If you reset/rebase and "lost" commits:

```bash
git reflog
git reset --hard <reflog_hash>
```

Why: reflog tracks where HEAD used to point locally.

### 10. Power-user daily tools: stash, cherry-pick, interactive rebase

#### 10.1 git stash (save work temporarily without committing)

**What it does:** takes your uncommitted changes and stores them temporarily, cleaning your working directory.

**Why we use it:**

- you need to switch branches quickly but your current work is unfinished,
- you want to pull/rebase but your working tree is not clean.

**How:**

```bash
git stash
git stash push -m "WIP: login form"
git stash list
git stash show -p stash@{0}
```

**Restore stash:**

```bash
git stash pop     # apply and remove from stash
git stash apply   # apply but keep in stash
```

#### 10.2 git cherry-pick (copy specific commit(s) onto the current branch)

**What it does:** applies the changes from a commit onto your current branch as a new commit.

**Why we use it:**

- you fixed a bug on one branch and need the same fix in another,
- you want one specific commit, not the whole branch merge.

**How:**

```bash
git cherry-pick <commit_hash>
```

**Cherry-pick multiple commits:**

```bash
git cherry-pick <hash1> <hash2>
```

**Common conflict:** cherry-pick can cause conflicts. The resolution process is the same pattern as merges (Chapter 11).

#### 10.3 Interactive rebase (clean history like a pro)

**What it does:** lets you rewrite a sequence of commits: reorder, squash, edit messages, drop commits.

**Why we use it:**

- combine many "WIP" commits into one clean commit,
- fix commit messages before pushing,
- reorganize feature branch history.

**How (example: last 5 commits):**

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

A conflict occurs when Git cannot automatically decide which change to keep because:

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

```bash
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
git merge --abort
git rebase --abort
git cherry-pick --abort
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

Meaning: each commit points to a tree that points to all files.

#### 12.2 git cat-file (inspect objects by hash)

**What it does:** shows the type/content/size of Git objects.

**Why we use it:** to understand Git internals and debug.

**How:**

```bash
git cat-file -t <hash>   # type
git cat-file -p <hash>   # pretty-print content
git cat-file -s <hash>   # size
```

#### 12.3 git show-ref (inspect refs: branches/tags)

**What it does:** shows branch/tag names and which commit hash they point to.

**Why we use it:** to see whether local/remote branches point to the same commit.

**How:**

```bash
git show-ref
git show-ref --heads
git show-ref --tags
```

#### 12.4 Creating objects manually (plumbing demo)

This shows how commits are built from blobs and trees.

**Step 1: Create blob**

```bash
echo "Hello, Git!" | git hash-object -w --stdin
```

**Step 2: Create tree**

```bash
printf "100644 blob %s\thello.txt\n" <blob_hash> | git mktree
```

**Step 3: Create commit**

```bash
git commit-tree <tree_hash> -m "Initial commit"
```

**Inspect them:**

```bash
git cat-file -p <commit_hash>
git cat-file -p <tree_hash>
git cat-file -p <blob_hash>
```

#### 12.5 git read-tree and git checkout-index (advanced plumbing)

**`git read-tree <tree>`** — loads a tree into the index (staging):

```bash
git read-tree <tree_hash>
```

Why: used by Git internally; advanced workflows manipulate the index directly.

**`git checkout-index -a`** — writes index contents into the working directory:

```bash
git checkout-index -a
```

Why: advanced control over the working tree from a staged snapshot.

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
3. Regularly `git fetch` + `git rebase main` (or merge `main`).
4. Open an MR/PR.
5. Merge into `main`.

#### 13.3 Hotfix cherry-pick workflow

A bugfix commit exists in one branch, and you want only that commit on the release branch:

```bash
git switch release
git cherry-pick <bugfix_commit>
```

#### 13.4 Emergency context switch (stash)

```bash
git stash push -m "WIP"
git switch main
# fix the urgent issue
git switch feature/x
git stash pop
```

## Verify

Check that the repository is in the state you expect:

```bash
git status
git log --oneline --graph --decorate -n 10
git diff --staged
git show <commit_hash>
git remote -v
git cat-file -p <commit_hash>
```

Expected results:

- `git status` reports the correct branch and a clean (or intentionally dirty) working tree.
- `git log` shows your commits in the expected order, with branch/tag labels.
- `git diff --staged` is empty after committing what you intended.
- `git show` prints the commit's metadata, tree, parent, and diff.
- `git remote -v` lists `origin` with the expected fetch/push URLs.
- `git cat-file -p` prints the raw commit object (tree, author, committer, message).

## Troubleshooting

| Symptom | Likely cause | Fix |
|---|---|---|
| `git commit` says "nothing to commit" | Changes were never staged, or the file is untracked | Run `git status`, then `git add <file>` and commit again |
| New file missing from a `commit -a` | `-a` only stages tracked files | `git add <new_file>` before committing |
| Commits show the wrong name/email | Identity not set, or set in the wrong scope | `git config --global user.name/user.email`, then `git commit --amend --reset-author` for the last commit |
| Committed a file that should be ignored (e.g. `.env`) | File was added before the ignore rule existed | `git rm --cached <file>`, add it to `.gitignore`, then commit |
| Need to unstage a file but keep edits | File is staged in the index | `git restore --staged <file>` |
| Need to discard local edits | Working tree changes are unwanted | `git restore <file>` (destructive) |
| "Lost" commits after `reset` or `rebase` | HEAD moved and commits are no longer reachable by a branch | `git reflog`, then `git reset --hard <hash>` or `git cherry-pick <hash>` |
| `git push` rejected, or "no upstream branch" | Remote has newer commits, or upstream is not set | `git pull --rebase`, then `git push`; first push with `git push -u origin <branch>` |
| Conflict markers in files after merge/rebase | Git could not auto-merge overlapping changes | Resolve the file, `git add <file>`, then `git commit` / `git rebase --continue` |
| `git branch -d` refuses to delete | Branch has unmerged commits | Merge it first, or confirm with `git branch -D <branch>` if the work is disposable |
| Amended a commit that was already pushed | History was rewritten on a shared branch | Coordinate with the team; prefer `git revert` for shared history |

## References

- Official docs: [Pro Git book](https://git-scm.com/book/en/v2)
- GitHub: [GitHub Docs](https://docs.github.com)
- Related guide: [Git internals](02-git-internals.md)
- Section index: [Version Control](../../overview/docs/00-index.md)
