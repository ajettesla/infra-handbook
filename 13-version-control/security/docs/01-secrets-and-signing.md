# Protect credentials and verify signed changes

> Local practice · Bash or Git Bash · No hosting account required

A commit can appear in other clones, forks, caches and build logs. A later deletion leaves earlier snapshots accessible. Treat configuration examples as public inputs. Use placeholders, keep sensitive values in an approved secret manager and arrange runtime access for the smallest necessary identity.

## Start in a fresh local lab

In a new Bash or Git Bash terminal at the handbook root, run this setup once for this lesson. The [lab helper](../../labs/docs/01-team-lab.md) creates two practice checkouts and a local remote. Use only the generated directory and return with `cd "$HANDBOOK"` when finished. Review and remove the practice directory afterward.

```bash
HANDBOOK=$PWD
LAB=$(bash 13-version-control/labs/scripts/git-lab.sh start) && cd "$LAB/admin" || exit 1
printf 'Practice folder: %s\n' "$LAB"
```

## Rehearse with a harmless file

Use only the supplied training text. Never test this with a real token or private key. The two clones and server in this exercise are local.

```bash
printf 'training marker\n' > machine.local.conf
git add -- machine.local.conf
git diff --cached --name-only
git restore --staged -- machine.local.conf
printf '*.local.conf\n' > .gitignore
git check-ignore -v machine.local.conf
git add -- .gitignore
git commit -m 'Exclude machine settings from future commits'
git status --ignored --short
git ls-files -- machine.local.conf
```

Expect the ignored marker `!!` and no tracked entry for that file. Before a real commit inspect the staged names and a private staged diff. Ignore rules do not protect tracked files, existing history or forced additions. Where available, configure secret scanning and push protection, test with approved non-sensitive fixtures and investigate alerts through the security team.

## If a credential actually escaped

1. Notify the responsible owner through the approved incident process. Revoke or rotate the exposed credential promptly. Restore affected clients using a replacement and confirm the retired credential is no longer accepted.
2. Record the first known exposure time, repository, path, commit, affected permissions and public or private visibility. Preserve restricted evidence. Never paste the credential into issues, PRs, tickets or command history.
3. Inspect service usage, repository and workflow audit records from exposure through revocation. Check whether artifacts, build logs, release attachments or caches contain copies. Record what was unavailable.
4. Stop tracking the file, add a safe example and correct the source of the leak. For an already tracked file, `git rm --cached -- path` stages its removal while keeping the current local copy. Review impact on other clones.
5. Decide with maintainers whether additional history cleanup is necessary. History changes affect commit IDs, signatures and collaborators. A repository rewrite cannot erase other people's clones. Confirm the alert outcome and add a regression test.

## Distinguish authorship, sign-off and signatures

| Signal | What it establishes | Additional check |
|---|---|---|
| Author and committer | Metadata saved with the change | Verify account mapping and trusted identity |
| `git commit -s` | A textual Signed-off-by declaration | Use only when entitled to make the project's declaration |
| `git commit -S` | A cryptographic signature on the commit | Verify against a trusted key and the intended identity |
| `git tag -s` | A signed tag object | Verify the tag and compare its target with the build |
| Review approval | A platform-recorded review decision | Check the exact head revision, required checks and later edits |

For an optional signing test, use an existing approved signing identity on a separate practice branch. For SSH signing, Git 2.34 or newer supports `git config --local gpg.format ssh`. Configure user.signingkey for the selected public key and its matching agent identity. Local SSH verification also needs an approved gpg.ssh.allowedSignersFile mapping trusted principals to public keys. For GPG signing use the team's configured OpenPGP key and trust process. Keep private key material outside the repository.

Create a harmless signed test commit with `git commit -S --allow-empty -m "Verify lab signing"`, inspect `git log -1 --show-signature` and run `git verify-commit HEAD`. A normal unsigned commit can be perfectly readable yet fail verification. A missing trusted key and an invalid signature are different errors. A Verified badge alone cannot establish that a change was reviewed, safe or deployed. Restore the original local signing configuration when done.

## References

[Respond to sensitive data in Git](https://docs.github.com/en/authentication/keeping-your-account-and-data-secure/removing-sensitive-data-from-a-repository) · [Signature verification](https://docs.github.com/en/authentication/managing-commit-signature-verification/about-commit-signature-verification) · [Choose a signing key](https://docs.github.com/en/authentication/managing-commit-signature-verification/telling-git-about-your-signing-key)

[Version Control index](../../overview/docs/00-index.md) · [Previous guide](../../scale/docs/02-submodules.md) · [Next guide](../../logging/docs/01-audit-and-detection.md)
