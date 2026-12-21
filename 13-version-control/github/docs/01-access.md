# Connect Git to the right GitHub account

> Hosted practice · Verify in an authorized test project

Git has three separate questions to answer. Whose name goes into a commit, which account the remote recognizes, and what that account can change. An author email by itself grants no access. Repository rules may block a push from a user with normal write permission.

## Check the destination first

Use a practice repository that you own. For a new one choose New repository in GitHub, select your personal account, use a private repository named git-practice and initialize it with a README. Confirm its default branch. The exercises below assume main. Choose one transport method and copy its URL from the Code menu. A clone downloads the project. A fork creates another hosted repository under a different owner.

| Method | Use | Check |
|---|---|---|
| HTTPS with GitHub CLI or Git Credential Manager | Interactive development with a browser login | Confirm account, hostname and selected Git protocol |
| SSH [encrypted connection using a registered key] | A machine with an approved SSH key and agent | Verify GitHub's host fingerprint and the account named by the test |
| Fine-grained token | A supported API client with specific permissions | Confirm owner, selected repositories, minimum permissions, approval and expiry |
| GitHub App or workflow token | Automation with limited lifetime and repository scope | Review installation permissions and workflow permissions separately |

## HTTPS example

For an approved computer with the GitHub CLI, check the currently selected account locally. Do not include credential output in a support ticket. If needed, use `gh auth login --hostname github.com --git-protocol https --web` and choose to configure Git authentication. Check secure credential storage is available and use your organization's approved helper. A normal account password cannot authenticate HTTPS Git operations on GitHub.com.

```bash
gh auth status --hostname github.com
read -r -p 'Your GitHub practice account: ' OWNER
git clone "https://github.com/$OWNER/git-practice.git"
cd git-practice
git remote get-url origin
git config --show-origin --get user.email
git ls-remote origin HEAD
```

A public repository might allow this read without authentication. Reading a private practice repository provides stronger evidence. Use a topic branch to check write permission in the next lesson. If your personal and work accounts differ, inspect the stored account before changing anything. Keep tokens out of URLs, shell history, configuration files, screenshots and logs.

## SSH alternative

Use an existing authorized key or generate a dedicated one following [GitHub's setup steps](https://docs.github.com/en/authentication/connecting-to-github-with-ssh/generating-a-new-ssh-key-and-adding-it-to-the-ssh-agent). Choose a new filename, protect the private key with a passphrase and add only the public file under Settings → SSH and GPG keys. Compare a first connection's server fingerprint [short identifier of the server key] against [GitHub's published fingerprints](https://docs.github.com/en/authentication/keeping-your-account-and-data-secure/githubs-ssh-key-fingerprints) before trusting it.

```bash
ssh-add -l
ssh -T git@github.com
```

GitHub's greeting should identify the intended account. This test can exit 1 after successful authentication because shell access is unavailable. A wrong identity means revisit agent selection. A host-key mismatch needs investigation. Keep verification enabled. To switch just the practice clone after recording its original URL, use `git remote set-url origin "git@github.com:$OWNER/git-practice.git"` and repeat the remote read. Restore the old URL with the same command if needed.

## Diagnose and close

A missing repository response can indicate a typo, private visibility or inadequate permission. For SSO [organization-managed sign-in] check whether the key or token needs authorization. For a denied write, verify repository role, token scope, branch rules and required reviews in that order. Keep project author settings local. Retire lab-only keys, tokens and permissions after the exercises, without disturbing shared machine credentials.

## References

[GitHub authentication](https://docs.github.com/en/authentication/keeping-your-account-and-data-secure/about-authentication-to-github) · [SSH connection test](https://docs.github.com/en/authentication/connecting-to-github-with-ssh/testing-your-ssh-connection) · [Token management](https://docs.github.com/en/authentication/keeping-your-account-and-data-secure/managing-your-personal-access-tokens)

[Version Control index](../../overview/docs/00-index.md) · [Previous guide](../../recovery/docs/03-backups.md) · [Next guide](02-pull-requests.md)
