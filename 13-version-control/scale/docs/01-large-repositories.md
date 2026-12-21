# Handle large repositories and binary files

> Local practice · Bash or Git Bash · No hosting account required

Slow clones and large working folders have different causes. Inspect `git count-objects -vH` and the size of the checked-out files first. A sparse checkout [keeping selected project directories on disk] changes the working tree. A shallow clone [limited commit depth] reduces available history. A partial clone defers some object downloads until requested. Git LFS [Large File Storage] keeps a small pointer in Git and stores the file content separately.

## Start in a fresh local lab

In a new Bash or Git Bash terminal at the handbook root, run this setup once for this lesson. The [lab helper](../../labs/docs/01-team-lab.md) creates two practice checkouts and a local remote. Use only the generated directory and return with `cd "$HANDBOOK"` when finished. Review and remove the practice directory afterward.

```bash
HANDBOOK=$PWD
LAB=$(bash 13-version-control/labs/scripts/git-lab.sh start) && cd "$LAB/admin" || exit 1
printf 'Practice folder: %s\n' "$LAB"
```

## Compare a sparse working tree and short history

```bash
mkdir -p automation
printf 'example\n' > automation/sample.txt
git add -- automation
git commit -m 'Add a separate automation directory'
git push origin main
git sparse-checkout init --cone
git sparse-checkout set docs
git sparse-checkout list
test ! -e automation/sample.txt
git show HEAD:automation/sample.txt
git sparse-checkout disable
git clone --no-local --depth 1 "$LAB/central.git" "$LAB/shallow"
git -C "$LAB/shallow" rev-parse --is-shallow-repository
git -C "$LAB/shallow" fetch --unshallow
git -C "$LAB/shallow" rev-list --count HEAD
```

Cone mode selects whole directories and includes files at the root and along parent paths. The missing working copy remains readable from the object database. The second clone should report true, then show the two commits after deepening. A short history can break blame, version calculation and bisect. A supporting server can accept `git clone --filter=blob:none --sparse URL`. Opening more paths may then need another network request. Test offline availability before relying on it.

## Optional local LFS exercise

Use the installed git-lfs tool in this disposable repository only. The sample deliberately installs no publishing hook and pushes no payload. A real LFS team needs a supported remote, normal hooks and an approved storage and backup policy.

```bash
git lfs version
git lfs install --local --skip-repo
git lfs track '*.labasset'
printf 'a small stand-in for a binary\n' > demo.labasset
git add -- .gitattributes demo.labasset
git check-attr filter -- demo.labasset
git show :demo.labasset
git lfs ls-files
```

The staged data should be an LFS pointer containing a version line, an object ID and a size. The file on disk still contains the text. If a teammate sees only pointers, inspect the client installation, endpoint, rights and transfer logs before running `git lfs pull`. Tracking a new pattern does not move earlier history. Treat any history conversion as a separately reviewed migration. Avoid committing VM images, database dumps or log archives to this handbook.

## References

[Sparse checkout](https://git-scm.com/docs/git-sparse-checkout) · [Clone options](https://git-scm.com/docs/git-clone) · [Git LFS](https://docs.github.com/en/repositories/working-with-files/managing-large-files/about-git-large-file-storage)

[Version Control index](../../overview/docs/00-index.md) · [Previous guide](../../releases/docs/01-tags.md) · [Next guide](02-submodules.md)
