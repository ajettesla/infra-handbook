# Git Internals

Git 2.28 or newer · Bash or Git Bash · Local, isolated exercise

## Goal

Build a saved version by hand. Identify the object that owns file contents, the object that names those contents, the object that joins them to a history, and the object that describes a release. Confirm the result without editing an existing project.

## Prerequisites

Start in a new terminal. Use the same shell throughout sections 1–4. This exercise creates a private directory and sets identity only in that directory.

```bash
scratch=$(mktemp -d)
git init -q -b main "$scratch"
cd "$scratch"
git config user.name "Lab Maintainer"
git config user.email "maintainer@example.invalid"
git rev-parse --show-object-format
```

## Steps

### 1. Git, GitHub, and GitLab

Git owns the database on this computer. Hosting services add reviews, permissions, issues and automation. This exercise never contacts a service. The object format displayed above determines the form of the IDs you see. Use the actual values Git prints in this repository.

<a id="2-the-three-git-object-types"></a>

### 2. Four types of Git objects

#### 2.1 Blob

A blob [stored file content] holds bytes. Git stores the filename separately. Identical stored content under two paths can reuse one object. A final newline changes the bytes. A filter or line-ending policy can change the version stored in Git compared with the file on disk.

#### 2.2 Tree

A tree [one directory snapshot] pairs each name with a mode and an object ID. Regular files typically have mode 100644 or 100755. A nested directory points to a subtree. Git records an executable bit for ordinary files, without preserving every operating-system permission or owner. A submodule entry points at a commit in another repository.

#### 2.3 Commit

A commit records the root tree, message, author and committer with times and zero or more parents. A root commit has no parent. A merge can have two or more. Two commits can refer to exactly the same tree even if their parents or messages differ.

#### 2.4 Annotated tag

An annotated tag [named object describing another object] has its own ID, tagger, message, target and optional signature. A lightweight tag is simply a reference to an existing object. A branch name normally moves on each commit. A release tag should remain stable.

### 3. Complete example: manually creating Git objects

The examples pass IDs between steps as variables. Keep the tab in the tree format. The literal text, newline and filename all matter.

#### Step 1: Create a blob object

```bash
blob=$(printf 'Hello, Git!\n' | git hash-object -w --stdin)
printf '%s\n' "$blob"
git cat-file -t "$blob"
git cat-file -s "$blob"
```

Expect blob and 12 bytes. Drop the newline in a second `git hash-object --stdin` invocation and compare the IDs. Without `-w` the second command computes the ID without storing that object.

#### Step 2: Create a tree object

```bash
tree=$(printf '100644 blob %s\thello.txt\n' "$blob" | git mktree)
git ls-tree "$tree"
```

One entry should contain mode 100644, type blob, the exact ID above and hello.txt. A missing tab can cause a format error. A tree containing zero entries cannot represent this directory.

#### Step 3: Create a commit object

```bash
commit=$(git commit-tree "$tree" -m "Store the greeting")
git cat-file -t "$commit"
git status --short --branch
```

Expect commit, but main still has no commits. This low-level command writes an object. No branch, staging entry or working file has been created by it.

#### Step 4: Verify the commit

```bash
git cat-file -p "$commit"
test "$(git rev-parse "$commit^{tree}")" = "$tree"
git branch lab-snapshot "$commit"
git log -1 --oneline lab-snapshot
```

The new branch name keeps the snapshot reachable. You can inspect it without moving the current checkout. A root commit has a tree line and author and committer lines, with no parent line.

#### Step 5: Verify the tree

```bash
git cat-file -p "$tree"
test "$(git rev-parse lab-snapshot:hello.txt)" = "$blob"
git ls-files --stage
```

The tree lists hello.txt. The index remains empty. This distinction explains why a branch can name a saved file even when the working directory has no such file.

#### Step 6: Verify the blob

```bash
git cat-file -p "$blob"
git show lab-snapshot:hello.txt
git switch lab-snapshot
git tag -a lab-v1 -m 'First lab release'
git cat-file -t lab-v1
git cat-file -t 'lab-v1^{commit}'
git ls-files --stage
git status --porcelain
```

Both reads print Hello, Git! After switching, the index and working tree contain hello.txt. The tag object resolves to type tag, then type commit after following the tag to its target. A clean status emits no paths. The directory has no remote. Return to your original folder and remove only this exercise directory when done.

### 4. Inspecting objects with git cat-file

The `-p` option shows the contents of the object, `-t` shows its type, and `-s` shows its size:

```bash
git cat-file -p "$commit"
git cat-file -t "$tree"
git cat-file -s "$blob"
git count-objects -v
```

Loose objects are stored individually. A packfile [group of compressed Git objects] can store the same objects more compactly. Packing does not change their IDs. Use `git fsck --full` for connectivity and consistency checks. A dangling object can be left by a normal amend. Investigate missing objects separately before running cleanup.

### 5. Common inspection commands

#### 5.1 git status

Displays the state of the working directory and the staging area. It shows which changes have been staged, which have not, and which files are not tracked by Git. Use it to see what is ready to commit and to catch uncommitted changes.

```bash
git status
```

#### 5.2 git log

Shows the commit history of the repository, starting from the most recent commit. Each entry includes the commit hash, author, date, and commit message. Useful for reviewing the project's history and tracking changes over time.

```bash
git log
```

Common options:

- `git log --oneline` — simplified output, one commit per line.
- `git log --graph` — text-based graph of the commit history, useful for visualizing branches and merges.
- `git log -p` — shows the diff introduced in each commit.

#### 5.3 git ls-files

Lists all files in the repository that are tracked by Git — the files currently in the index (staging area) that will be committed next. Helpful for viewing everything under version control.

```bash
git ls-files
```

Common options:

- `git ls-files --stage` — includes detailed information such as file modes and object names.
- `git ls-files --others --exclude-standard` — lists untracked paths while respecting normal ignore rules.
- `git ls-files --ignored --exclude-standard --others` — shows files ignored by Git (based on `.gitignore`); `--ignored` must be combined with `--others` or `--cached`.

#### 5.4 git show-ref

Displays references in the local repository, such as branches and tags, along with their corresponding commit hashes. It shows the internal mapping of refs to commits, which is useful for scripting and advanced Git operations.

```bash
git show-ref
```

Common options:

- `git show-ref --heads` — only branch references.
- `git show-ref --tags` — only tag references.
- `git show-ref <pattern>` — filters refs matching the pattern.

#### 5.5 git remote -v

Lists the remote repositories associated with the local repository, along with their URLs. The `-v` (verbose) option shows both the fetch and push URLs for each remote, so you can see where code is pushed to or pulled from.

```bash
git remote -v
```

Note: adding more `v`s (`git remote -vv`, `git remote -vvv`) does not provide more information than the standard verbose output. Use a single `-v`.

### 6. Git from scratch: setup, staging, and committing

The remainder is a lookup reference. Angle brackets indicate placeholders. Treat each example separately. Git has three working areas.

| Stage | What it holds |
|---|---|
| Working directory | The files you edit on disk |
| Staging area | The index; inspect it with `git ls-files -s` |
| Git repository | The committed history stored in `.git/` |

#### 6.1 Initialize a repository

```bash
git init --initial-branch main another-lab
```

#### 6.2 Stage files

`git add` brings files into the staging area:

```text
git add <filename>
```

`git rm --cached` removes files from the staging area without deleting them from disk:

```text
git rm --cached <filename> <filename2>
```

#### 6.3 Check status

```bash
git status -s   # short output
git status -v   # verbose
```

#### 6.4 Commit tracked changes

Once a file has been added and is tracked, later modifications do not have to be staged again if you use `-a`:

```bash
git commit -a -m "msg"
```

#### 6.5 Amend the previous commit

To add a file to the previous commit instead of creating a new one, first add it to the staging area:

```bash
git add test.txt
git commit --amend
```

To amend without changing the commit message:

```bash
git commit --amend --no-edit
```

#### 6.6 Sign-off and cryptographic signatures

Sign-off (adds a `Signed-off-by` line):

```bash
git commit -s -m "message"
```

Cryptographic signature with your private key, verifiable with your public key:

```bash
git commit -S -m "message"
```

#### 6.7 Empty commit

Create a dummy commit with no changes (useful for triggering CI or marking a point in history):

```bash
git commit --allow-empty -m "dummy"
```

### 7. Viewing history with git log

```bash
git log -n 2                          # last two commits, full data
git log -p                            # show the changes each commit made, in detail
git log --pretty=oneline              # one line per commit
git log --pretty=format:'%h %s'       # custom format
git log --since="1 week ago"
git log --since="yesterday"
git log --since="2025-04-05" --until="2026-04-05"
git log --author="ajet"               # only one author, when several people work on the project
git log --grep="MODIFIED"             # search commit messages
```

### 8. Undoing commits: reset and revert

```text
git reset --soft <hash>    # move HEAD back; changes stay staged
git reset --mixed <hash>   # move HEAD back; changes stay in the working directory, unstaged
git reset --hard <hash>    # replaces tracked files and index, risking data loss
git revert <hash>          # create a new commit that reverses the specified commit
```

Notes:

- `--soft` is the safest reset when you want to re-commit the same content differently.
- `--mixed` is the default when no mode is given.
- `--hard` is destructive: uncommitted work is lost.
- `revert` is safe on shared branches because it adds a new commit instead of rewriting history.

### 9. Command reference

#### 9.1 Repository setup and configuration

| Command | Purpose |
|---|---|
| `git init` | Create a new repository (`.git/`) |
| `git init --initial-branch main` | Create a repository whose first branch is `main` |
| `git clone <url>` | Copy an existing remote repository |
| `git config --global user.name "<name>"` | Set the author name for all repos |
| `git config --global user.email "<email>"` | Set the author email for all repos |
| `git config --list --name-only` | List setting names while keeping potentially sensitive values out of terminal output |

#### 9.2 Staging and committing

| Command | Purpose |
|---|---|
| `git status` | Show working tree and index state |
| `git add <file>` | Move changes into the staging area |
| `git rm --cached <file>` | Remove a file from the index, keep it on disk |
| `git restore --staged <file>` | Unstage a file, keep the edits |
| `git commit -m "commit"` | Commit the staged snapshot |
| `git log` | Show commit history |

#### 9.3 Branches

| Command | Purpose |
|---|---|
| `git branch` | List local branches |
| `git branch -r` | List remote branches |
| `git branch -a` | List all branches |
| `git branch <branch>` | Create a branch without switching to it (use `git switch <branch>` to switch) |
| `git checkout <branch>` | Switch to a branch (legacy form) |
| `git checkout -b <branch>` | Create a branch and switch to it |
| `git branch -d <branch>` | Delete a branch |
| `git branch -m <old> <new>` | Rename a branch |

#### 9.4 Remotes

| Command | Purpose |
|---|---|
| `git remote` | List remote names |
| `git remote -v` | List remotes with fetch/push URLs |
| `git remote show origin` | Show details about the `origin` remote |
| `git push -u origin <local-branch>` | Push and set the upstream (`--upstream`) |
| `git remote update origin --prune` | Refresh remote refs and prune deleted branches |
| `git push origin -d <remote_branch>` | Delete a remote branch |
| `git show-ref <branch>` | Check whether local and remote branches point to the same commit |

#### 9.5 Plumbing and low-level inspection

| Command | Purpose |
|---|---|
| `git read-tree <tree_hash>` | Load a tree into the index (staging area). Use a full ID or a prefix that uniquely identifies the object in this repository |
| `git checkout-index -a` | Write all files from the index into the working directory |
| `cat <file> \| git unpack-objects` | Read a packfile from stdin and unpack its objects into the repository |

## Verify

```bash
git status
git log --oneline
git ls-files -s
git show-ref
git cat-file -t HEAD
git cat-file -s HEAD
git cat-file -p HEAD
```

Expected results:

- `git status` shows the branch and any staged/unstaged changes.
- `git log --oneline` lists the commits in the repository.
- `git ls-files -s` lists the index entries with mode, object hash, stage, and path.
- `git show-ref` maps each branch/tag ref to its commit hash.
- `git cat-file -t HEAD` prints `commit`. A query for a different object can return `blob`, `tree` or `tag`.
- `git cat-file -s` prints the object size in bytes.
- `git cat-file -p` prints the object: file content for a blob, entries for a tree, and tree/author/committer/message for a commit.

## Troubleshooting

| Symptom | Likely cause | Fix |
|---|---|---|
| `fatal: not a git repository` | Running the command outside a repository | `cd` into the repo, or run `git init` |
| `fatal: Not a valid object name <hash>` | Wrong hash, or the object was written to a different repository | Re-run `git hash-object -w` inside the repo and use the hash it prints; verify with `git cat-file -t` |
| `git mktree` rejects the input | Entry is not `<mode> <type> <hash> <TAB> <filename>` | Use mode `100644`, type `blob`, a valid hash, and a literal tab before the filename |
| `git commit-tree` fails with "Author identity unknown" | `user.name` / `user.email` not configured | Set user.name and user.email locally inside the practice directory |
| `git add` leaves the file untracked | Wrong path, or the file is ignored | Check `git status` and `git check-ignore -v <file>` |
| `git rm --cached` says "pathspec did not match" | The file is not tracked | Check `git ls-files`; only tracked files can be removed from the index |
| `git commit` says "nothing to commit" | Nothing staged | `git add <file>` first, or use `git commit -a` for tracked files |
| `git log --since` returns nothing | Date format or range does not match any commits | Use ISO dates (`2025-04-05`) or relative dates (`1 week ago`) |
| Work lost after `git reset --hard` | Uncommitted changes were discarded | Use a rescue branch for a reachable commit. For other edits look for a stash, editor history or backups. The reflog does not save arbitrary working files |
| `git ls-files --ignored` errors | It needs an exclude pattern and a file selection | Use `git ls-files --ignored --exclude-standard --others` |

## References

- [Git objects](https://git-scm.com/book/en/v2/Git-Internals-Git-Objects) · [Build a tree](https://git-scm.com/docs/git-mktree) · [Create a commit object](https://git-scm.com/docs/git-commit-tree) · [Tags](https://git-scm.com/docs/git-tag)

- Official docs: [Pro Git book](https://git-scm.com/book/en/v2)
- GitHub: [GitHub Docs](https://docs.github.com)
- Related guide: [Git and GitHub](01-git-and-github.md)
- Section index: [Version Control](../../overview/docs/00-index.md)
