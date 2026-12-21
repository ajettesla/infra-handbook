# Two contributors, one service change

> Local practice · Bash or Git Bash · No hosting account required

Two administrators independently change a service listening port. One publishes 8090 while the other proposes 8081. The approved outcome is 8081 with a matching runbook. This exercise uses two real Git checkouts and a bare repository [shared Git database with no editable working directory] on your disk. It does not require a GitHub account, SSH key, real service or network.

## Run the self-check

Use Bash or Git Bash, Git 2.28 or newer and a writable temporary folder. Run at the handbook root. Read [the lab script](https://github.com/ajettesla/infra-handbook/blob/main/13-version-control/labs/scripts/git-lab.sh) first.

```bash
bash 13-version-control/labs/scripts/git-lab.sh check
```

| Expected result | What the script checks |
|---|---|
| PASS staging and restore | The working file goes back to staged 8081 after a temporary 8082 edit |
| PASS rejected push and fetch | Both sides have one unique commit. The normal push cannot discard the peer's commit |
| PASS conflict resolution and fast-forward | Git exposes base 8080, current 8081 and incoming 8090. The approved merge is committed |
| PASS annotated tag, reflog recovery and bundle restore | A detached commit gets a rescue branch and both the branch and release survive a restore |
| PASS second clone matches the approved version | The peer receives 8081 without rewriting history |

Each check exits on an unexpected result. Check mode removes only its own new temporary directory on exit. It disables network transports and ignores inherited Git configuration in the helper process. Running the check from another directory is also supported using the script's absolute path.

## Explore the starting state yourself

The start mode creates a separate lab and leaves it in place. Run the block below from the handbook root in a new Bash session. It prints the directory so you can inspect it afterward.

```bash
HANDBOOK=$PWD
LAB=$(bash 13-version-control/labs/scripts/git-lab.sh start) || exit 1
printf 'Lab directory: %s\n' "$LAB"
git -C "$LAB/admin" status -sb
git -C "$LAB/peer" status -sb
git -C "$LAB/central.git" show-ref --heads
git -C "$LAB/admin" remote get-url origin
```

Expect two clean main branches. The server has one initial commit. Origin must be the local central.git path. Do not replace it with a real repository URL. Start mode leaves normal shell preferences in the calling terminal. The helper sets local lab identity, hook path, line-ending and signing options only inside the practice repositories.

To work manually, follow [the rejected push lesson](../../collaboration/docs/01-remotes.md), [resolve a conflict](../../collaboration/docs/02-conflicts.md), then [restore an offline backup](../../recovery/docs/03-backups.md). Each page starts with a fresh lab. Record the initial and final commit IDs, the first failure message, expected file contents and the recovery check. Confirm that a successful push and application deployment are different events.

## Troubleshooting and cleanup

If Git reports an unknown option, check the executable and version. If a corporate policy blocks local file transport, use an authorized development environment. If a manual lesson starts in the wrong directory, return to the checkout root before creating the next lab. Never run a lab push against a real project.

For manual cleanup, return to the handbook with `cd "$HANDBOOK"`, inspect `printf '%s\n' "$LAB"` and close editors using that folder. Remove only the generated handbook-git directory after saving any notes. Check mode needs no manual cleanup.

## References

[Local remotes](https://git-scm.com/book/en/v2/Git-on-the-Server-The-Protocols) · [Git bundle](https://git-scm.com/docs/git-bundle) · [Reflog](https://git-scm.com/docs/git-reflog)

[Version Control index](../../overview/docs/00-index.md) · [Previous guide](../../git/docs/02-git-internals.md) · [Next guide](../../collaboration/docs/01-remotes.md)
