# Terraform Basics — Installation and AWS CLI

> **Status:** imported · **Source:** Google Docs — "Terraform guide" · **Last tested:** — · **Applies to:** Ubuntu/Debian Linux, Terraform 1.x, AWS CLI v2
> **Files:** `05-infrastructure-automation/terraform/scripts/install-terraform-awscli.sh`, `05-infrastructure-automation/terraform/config/`

## Goal

Install Terraform from HashiCorp's official APT repository on Ubuntu/Debian and install the AWS CLI so Terraform can talk to AWS.

## Prerequisites

- Ubuntu/Debian system with `sudo` and internet access
- Basic shell familiarity

## Steps

### 1. Install prerequisites

```bash
sudo apt-get update && sudo apt-get install -y gnupg software-properties-common
```

`gnupg` is used to handle the repository signing key; `software-properties-common` provides repository management helpers.

### 2. Add HashiCorp's GPG key

```bash
wget -O- https://apt.releases.hashicorp.com/gpg | \
  gpg --dearmor | \
  sudo tee /usr/share/keyrings/hashicorp-archive-keyring.gpg > /dev/null
```

The key verifies the authenticity and integrity of the Terraform packages.

### 3. Add the HashiCorp repository

```bash
echo "deb [signed-by=/usr/share/keyrings/hashicorp-archive-keyring.gpg] \
  https://apt.releases.hashicorp.com $(lsb_release -cs) main" | \
  sudo tee /etc/apt/sources.list.d/hashicorp.list
```

`signed-by` binds the repository to the key installed in step 2.

### 4. Install Terraform

```bash
sudo apt update
sudo apt-get install -y terraform
```

### 5. Install the AWS CLI

The original note used the legacy AWS CLI v1 bundled installer (`awscli-bundle.zip`). AWS recommends the v2 installer now:

```bash
sudo apt-get install -y unzip
curl "https://awscli.amazonaws.com/awscli-exe-linux-x86_64.zip" -o "awscliv2.zip"
unzip -q awscliv2.zip
sudo ./aws/install
```

Then configure credentials:

```bash
aws configure
```

> Running the original lab's v1 commands instead:
> `curl "https://s3.amazonaws.com/aws-cli/awscli-bundle.zip" -o "awscli-bundle.zip" && unzip awscli-bundle.zip && sudo ./awscli-bundle/install -i /usr/local/aws -b /usr/local/bin/aws`

## Verify

```bash
terraform -version
aws --version
aws sts get-caller-identity
```

## Troubleshooting

| Symptom | Likely cause | Fix |
|---|---|---|
| `terraform: command not found` | Repo not added or wrong codename | Check `/etc/apt/sources.list.d/hashicorp.list` and `lsb_release -cs` |
| `NO_PUBKEY` / GPG error | Key not installed or unreadable | Re-run step 2; ensure keyring file is readable |
| `aws` command not found | Installer path not in `$PATH` | Check `which aws`, `/usr/local/bin` in PATH |
| `aws sts` auth error | Credentials not configured | `aws configure` or set profile/env vars |

## References

- HashiCorp: [Install Terraform](https://developer.hashicorp.com/terraform/install)
- AWS: [Install AWS CLI v2](https://docs.aws.amazon.com/cli/latest/userguide/getting-started-install.html)
- Related: [Terraform section index](00-index.md), [Cloud](../../../07-cloud/overview/docs/00-index.md)
