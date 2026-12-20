# Git Internals

> **Status:** imported · **Source:** Google Docs — "gitscrachfile" · **Last tested:** — · **Applies to:** Git

## Goal

Understand how Git stores data: the three object types (blob, tree, commit), how to inspect them with `git cat-file`, and how to build a commit by hand with plumbing commands. This is the layer that explains why the everyday commands behave the way they do.

## Prerequisites

- Git installed (`git --version`)
- A scratch repository you can experiment in (`git init scratch && cd scratch`)
- Basic shell familiarity (pipes, `echo`, `printf`)
- Related reading: [Git and GitHub](01-git-and-github.md) for the everyday command set

## Steps

### 1. Git, GitHub, and GitLab

Git is a distributed version control system that lets developers track changes in their code and collaborate efficiently. GitHub is a cloud-based hosting service built on top of Git, providing remote collaboration, code sharing, and project management. Git manages local version control; GitHub adds issue tracking, pull requests, and integrated CI/CD pipelines.

Inside a repository, Git stores data in three fundamental types of object files:

1. **Blob** (Binary Large Object)
2. **Tree**
3. **Commit**

Understanding these objects and how they relate to each other is the key to grasping how Git works under the hood.

### 2. The three Git object types

> The hashes in these examples are illustrative placeholders from the source walkthrough. Git derives every hash from the object's exact content — and for commits, also the tree, parents, author/committer identity, and timestamps — so the hashes you see will differ.

#### 2.1 Blob

A blob is the fundamental data storage unit in Git. It stores the content of a file but does not contain any metadata about the file (such as its name or its location in the directory structure). Each blob is identified by a SHA-1 hash of its contents, which ensures identical files are stored only once.

To read the content of a blob object:

```bash
git cat-file -p <blob_hash>
```

Replace `<blob_hash>` with the actual hash of the blob.

Example:

```bash
git cat-file -p e69de29bb2d1d6434b8b29ae775ad8c2e48c5391
```

Output:

```text
Hello, Git!
```

#### 2.2 Tree

A tree object represents one level of directory information, including pointers to blob objects (files) and other tree objects (subdirectories). It records the file names, their associated blob hashes, and file permissions.

**Creating a tree manually:** prepare a list of entries, each specifying file permissions, object type, SHA-1 hash, and file name.

**Reading a tree:**

```bash
git cat-file -p <tree_hash>
```

Example:

```bash
git cat-file -p 4b825dc642cb6eb9a060e54bf8d69288fbee4904
```

Output:

```text
100644 blob e69de29bb2d1d6434b8b29ae775ad8c2e48c5391	hello.txt
```

#### 2.3 Commit

A commit object ties the directory structure (tree) together with metadata about who made the commit, when, and why. It also contains a reference to parent commits, which is what makes a history possible.

**Reading a commit:**

```bash
git cat-file -p <commit_hash>
```

Example:

```bash
git cat-file -p 83baae61804e65cc73a7201a7252750c76066a30
```

Output (something like):

```text
tree 4b825dc642cb6eb9a060e54bf8d69288fbee4904
author Your Name <your.email@example.com> 1609459200 +0000
committer Your Name <your.email@example.com> 1609459200 +0000
```

### 3. Complete example: manually creating Git objects

Let's tie everything together with a step-by-step example that builds a commit from the bottom up: blob → tree → commit.

#### Step 1: Create a blob object

Store the content `Hello, Git!` in a blob:

```bash
echo "Hello, Git!" | git hash-object -w --stdin
```

Output (blob hash):

```text
e69de29bb2d1d6434b8b29ae775ad8c2e48c5391
```

#### Step 2: Create a tree object

Prepare the tree entry. The format is `<mode> <type> <hash> <TAB> <filename>`, so the hash and filename are separated by a literal tab:

```text
100644 blob e69de29bb2d1d6434b8b29ae775ad8c2e48c5391	hello.txt
```

Create the tree object (`printf` makes the required tab explicit):

```bash
printf '100644 blob e69de29bb2d1d6434b8b29ae775ad8c2e48c5391\thello.txt\n' | git mktree
```

Output (tree hash):

```text
4b825dc642cb6eb9a060e54bf8d69288fbee4904
```

#### Step 3: Create a commit object

Create the commit object with a message:

```bash
git commit-tree 4b825dc642cb6eb9a060e54bf8d69288fbee4904 -m "Initial commit"
```

Output (commit hash):

```text
83baae61804e65cc73a7201a7252750c76066a30
```

#### Step 4: Verify the commit

```bash
git cat-file -p 83baae61804e65cc73a7201a7252750c76066a30
```

Output:

```text
tree 4b825dc642cb6eb9a060e54bf8d69288fbee4904
author Your Name <your.email@example.com> 1609459200 +0000
committer Your Name <your.email@example.com> 1609459200 +0000

Initial commit
```

#### Step 5: Verify the tree

```bash
git cat-file -p 4b825dc642cb6eb9a060e54bf8d69288fbee4904
```

Output:

```text
100644 blob e69de29bb2d1d6434b8b29ae775ad8c2e48c5391	hello.txt
```

#### Step 6: Verify the blob

```bash
git cat-file -p e69de29bb2d1d6434b8b29ae775ad8c2e48c5391
```

Output:

```text
Hello, Git!
```

### 4. Inspecting objects with git cat-file

The `-p` option shows the contents of the object, `-t` shows its type, and `-s` shows its size:

```bash
git cat-file -p <hash>   # content (pretty-printed)
git cat-file -t <hash>   # type: blob, tree, or commit
git cat-file -s <hash>   # size in bytes
```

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
- `git ls-files --others` — lists untracked files (files not added to the index).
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

Git has three stages:

| Stage | What it holds |
|---|---|
| Working directory | The files you edit on disk |
| Staging area | The index; inspect it with `git ls-files -s` |
| Git repository | The committed history stored in `.git/` |

#### 6.1 Initialize a repository

```bash
git init
git init --initial-branch main
```

#### 6.2 Stage files

`git add` brings files into the staging area:

```bash
git add <filename>
```

`git rm --cached` removes files from the staging area without deleting them from disk:

```bash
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
git log --pretty=<format>             # custom format
git log --since="1 week ago"
git log --since="yesterday"
git log --since="2025-04-05" --until="2026-04-05"
git log --author="ajet"               # only one author, when several people work on the project
git log --grep="MODIFIED"             # search commit messages
```

### 8. Undoing commits: reset and revert

```bash
git reset --soft <hash>    # move HEAD back; changes stay staged
git reset --mixed <hash>   # move HEAD back; changes stay in the working directory, unstaged
git reset --hard <hash>    # move HEAD back and discard all changes up to that commit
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
| `git config --list` | Show the effective configuration |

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
| `git push -u origin <remote>` | Push and set the upstream (`--upstream`) |
| `git remote update origin --prune` | Refresh remote refs and prune deleted branches |
| `git push origin -d <remote_branch>` | Delete a remote branch |
| `git show-ref <branch>` | Check whether local and remote branches point to the same commit |

#### 9.5 Plumbing and low-level inspection

| Command | Purpose |
|---|---|
| `git read-tree <tree_hash>` | Load a tree into the index (staging area). At least 4 hex characters of the hash are enough to identify it |
| `git checkout-index -a` | Write all files from the index into the working directory |
| `cat <file> \| git unpack-objects` | Read a packfile from stdin and unpack its objects into the repository |

## Verify

```bash
git status
git log --oneline
git ls-files -s
git show-ref
git cat-file -t <hash>
git cat-file -s <hash>
git cat-file -p <hash>
```

Expected results:

- `git status` shows the branch and any staged/unstaged changes.
- `git log --oneline` lists the commits in the repository.
- `git ls-files -s` lists the index entries with mode, object hash, stage, and path.
- `git show-ref` maps each branch/tag ref to its commit hash.
- `git cat-file -t` prints `blob`, `tree`, or `commit`.
- `git cat-file -s` prints the object size in bytes.
- `git cat-file -p` prints the object: file content for a blob, entries for a tree, and tree/author/committer/message for a commit.

## Troubleshooting

| Symptom | Likely cause | Fix |
|---|---|---|
| `fatal: not a git repository` | Running the command outside a repository | `cd` into the repo, or run `git init` |
| `fatal: Not a valid object name <hash>` | Wrong hash, or the object was written to a different repository | Re-run `git hash-object -w` inside the repo and use the hash it prints; verify with `git cat-file -t` |
| `git mktree` rejects the input | Entry is not `<mode> <type> <hash> <TAB> <filename>` | Use mode `100644`, type `blob`, a valid hash, and a literal tab before the filename |
| `git commit-tree` fails with "Author identity unknown" | `user.name` / `user.email` not configured | `git config --global user.name "..."` and `git config --global user.email "..."` |
| `git add` leaves the file untracked | Wrong path, or the file is ignored | Check `git status` and `git check-ignore -v <file>` |
| `git rm --cached` says "pathspec did not match" | The file is not tracked | Check `git ls-files`; only tracked files can be removed from the index |
| `git commit` says "nothing to commit" | Nothing staged | `git add <file>` first, or use `git commit -a` for tracked files |
| `git log --since` returns nothing | Date format or range does not match any commits | Use ISO dates (`2025-04-05`) or relative dates (`1 week ago`) |
| Work lost after `git reset --hard` | Uncommitted changes were discarded | Uncommitted work cannot be recovered; committed work can be found with `git reflog` |
| `git ls-files --ignored` errors | It needs an exclude pattern and a file selection | Use `git ls-files --ignored --exclude-standard --others` |

## References

- Official docs: [Pro Git book](https://git-scm.com/book/en/v2)
- GitHub: [GitHub Docs](https://docs.github.com)
- Related guide: [Git and GitHub](01-git-and-github.md)
- Section index: [Version Control](../../overview/docs/00-index.md)
