# CI/CD Setup Guide

This guide explains how to set up and configure the GitHub Actions CI/CD pipelines for automated testing, validation, and releases.

## Overview

This repository includes 4 automated workflows:

1. **Terraform Validation** - Validates Terraform configurations
2. **Ansible Validation** - Lints and validates Ansible playbooks
3. **Documentation Check** - Validates documentation quality
4. **Release Automation** - Creates releases with packaged artifacts

## Prerequisites

- GitHub repository (public or private)
- GitHub Actions enabled (default for new repos)
- Basic understanding of YAML and CI/CD concepts

## Workflow Files

All workflows are in `.github/workflows/`:

```
.github/workflows/
├── terraform-validate.yml    # Terraform checks
├── ansible-validate.yml      # Ansible checks
├── docs-check.yml            # Documentation checks
└── release.yml               # Release automation
```

## Setup Instructions

### 1. Enable GitHub Actions

GitHub Actions should be enabled by default. Verify in:

**Settings** → **Actions** → **General** → **Actions permissions**

Select: **Allow all actions and reusable workflows**

### 2. Configure Branch Protection (Optional but Recommended)

Protect your `main` branch to require CI checks before merging:

1. Go to **Settings** → **Branches**
2. Add branch protection rule for `main`:
   - ☑ Require a pull request before merging
   - ☑ Require status checks to pass before merging
   - Select checks:
     - `Validate Terraform Configuration`
     - `Ansible Lint`
     - `Markdown Lint`

### 3. Configure Secrets (If Needed)

Some workflows may need secrets. Go to **Settings** → **Secrets and variables** → **Actions**:

#### For Remote State Backend (Optional)

If using AWS S3 backend:

```
AWS_ACCESS_KEY_ID=<your-access-key>
AWS_SECRET_ACCESS_KEY=<your-secret-key>
```

If using Terraform Cloud:

```
TF_API_TOKEN=<your-terraform-cloud-token>
```

#### For Release Automation (Already configured)

The `GITHUB_TOKEN` is automatically provided by GitHub Actions.

### 4. Test the Workflows

#### Test via Pull Request

1. Create a test branch:
```bash
git checkout -b test/ci-pipeline
```

2. Make a small change:
```bash
echo "# Test" >> README.md
git add README.md
git commit -m "test: Trigger CI pipeline"
git push origin test/ci-pipeline
```

3. Create a Pull Request on GitHub

4. Watch the CI checks run in the PR:
   - Green checkmark ✅ = Passed
   - Red X ❌ = Failed (click Details to see why)

#### Test Individual Workflows

You can also manually trigger workflows:

1. Go to **Actions** tab
2. Select a workflow (e.g., "Terraform Validation")
3. Click **Run workflow** → **Run workflow**

## Understanding Each Workflow

### Terraform Validation Workflow

**File:** `.github/workflows/terraform-validate.yml`

**Triggers:**
- Push to `main` or `develop` branches
- Pull requests to `main`
- Only when Terraform files change

**What it does:**
1. Checks Terraform code formatting (`terraform fmt`)
2. Initializes Terraform (`terraform init`)
3. Validates configuration (`terraform validate`)
4. Runs `tflint` for best practices
5. Runs `checkov` for security scanning
6. Posts results as PR comment

**How to fix failures:**

```bash
# Format code
cd terraform
terraform fmt -recursive

# Validate
terraform init
terraform validate

# Run tflint
tflint --init
tflint
```

### Ansible Validation Workflow

**File:** `.github/workflows/ansible-validate.yml`

**Triggers:**
- Push to `main` or `develop` branches
- Pull requests to `main`
- Only when Ansible files change

**What it does:**
1. Runs `yamllint` on YAML files
2. Runs `ansible-lint` on playbooks
3. Checks playbook syntax
4. Scans for unencrypted secrets
5. Runs security scan with `gitleaks`

**How to fix failures:**

```bash
# Fix YAML formatting
yamllint ansible/

# Fix Ansible issues
cd ansible
ansible-lint playbook.yml

# Check syntax
ansible-playbook playbook.yml --syntax-check
```

### Documentation Check Workflow

**File:** `.github/workflows/docs-check.yml`

**Triggers:**
- Push to `main` or `develop` branches
- Pull requests to `main`
- Only when documentation changes

**What it does:**
1. Lints Markdown files
2. Checks for broken links
3. Runs spell checker
4. Verifies required docs exist
5. Checks for TODO items

**How to fix failures:**

```bash
# Fix markdown issues
markdownlint **/*.md

# Check links manually
# or install lychee: brew install lychee
lychee **/*.md
```

### Release Workflow

**File:** `.github/workflows/release.yml`

**Triggers:**
- Push of version tags (e.g., `v1.0.0`)

**What it does:**
1. Extracts version from git tag
2. Generates changelog from commits
3. Creates deployment package (tarball)
4. Generates SHA256 checksums
5. Creates GitHub release with assets
6. Updates release notes

**How to create a release:**

```bash
# Tag your release
git tag -a v1.0.0 -m "Release version 1.0.0"
git push origin v1.0.0

# Workflow will automatically:
# - Create release on GitHub
# - Attach packaged tarball
# - Generate release notes
```

## Customizing Workflows

### Modify Trigger Conditions

Edit the `on:` section in workflow files:

```yaml
# Run on specific branches
on:
  push:
    branches: [ main, staging, production ]

# Run on schedule (daily at 2 AM)
on:
  schedule:
    - cron: '0 2 * * *'

# Manual trigger only
on:
  workflow_dispatch:
```

### Add Slack/Discord Notifications

Add notification step at end of workflow:

```yaml
- name: Notify Slack
  if: failure()
  uses: 8398a7/action-slack@v3
  with:
    status: ${{ job.status }}
    webhook_url: ${{ secrets.SLACK_WEBHOOK }}
```

### Add Deployment Step

Add deployment step to release workflow:

```yaml
- name: Deploy to production
  if: startsWith(github.ref, 'refs/tags/v')
  run: |
    # Your deployment script
    ./scripts/deploy-production.sh
```

## Monitoring Workflows

### View Workflow Runs

**Actions** tab shows all workflow runs:

- ✅ Green = Success
- ❌ Red = Failure
- 🟡 Yellow = Running
- ⚪ Gray = Queued/Canceled

Click any run to see detailed logs.

### Set Up Notifications

Enable email notifications:

1. **Settings** → **Notifications** → **Actions**
2. Choose notification preferences:
   - Only failures
   - All runs
   - Specific workflows

### Monitor Workflow Status

Add status badges to README.md:

```markdown
![Terraform Validation](https://github.com/username/repo/workflows/Terraform%20Validation/badge.svg)
![Ansible Validation](https://github.com/username/repo/workflows/Ansible%20Validation/badge.svg)
```

## Troubleshooting

### Workflow Not Triggering

**Check:**
- Workflow file syntax (YAML errors)
- Trigger conditions match your changes
- Actions enabled in repository settings

**Fix:**
```bash
# Validate YAML syntax
yamllint .github/workflows/*.yml
```

### Workflow Fails on Secrets

**Check:**
- Secrets are set in repository settings
- Secret names match exactly (case-sensitive)
- Secrets are accessible to the workflow

**Fix:**
Go to **Settings** → **Secrets and variables** → **Actions** and verify.

### Permission Denied Errors

**Check:**
- Workflow has correct permissions:

```yaml
permissions:
  contents: write  # For releases
  pull-requests: write  # For PR comments
```

### Rate Limiting

GitHub Actions has usage limits:

- **Public repos:** Unlimited minutes
- **Private repos:** 2000-3000 minutes/month (depends on plan)

**Monitor usage:**
**Settings** → **Billing** → **Plans and usage**

## Advanced Configuration

### Matrix Builds

Test against multiple versions:

```yaml
strategy:
  matrix:
    terraform-version: [1.5.0, 1.6.0, 1.7.0]
    
steps:
  - uses: hashicorp/setup-terraform@v3
    with:
      terraform_version: ${{ matrix.terraform-version }}
```

### Caching Dependencies

Speed up workflows with caching:

```yaml
- name: Cache Terraform providers
  uses: actions/cache@v3
  with:
    path: ~/.terraform.d/plugin-cache
    key: terraform-${{ hashFiles('**/.terraform.lock.hcl') }}
```

### Conditional Execution

Run steps conditionally:

```yaml
- name: Deploy to production
  if: github.ref == 'refs/heads/main' && github.event_name == 'push'
  run: ./deploy.sh
```

### Custom Actions

Create reusable actions in `.github/actions/`:

```yaml
# .github/actions/validate-kasm/action.yml
name: 'Validate KASM Deployment'
description: 'Runs validation script'
runs:
  using: 'composite'
  steps:
    - run: ./scripts/verify-deployment.sh
      shell: bash
```

Use in workflow:

```yaml
- name: Validate deployment
  uses: ./.github/actions/validate-kasm
```

## Best Practices

1. **Keep workflows fast:** Use caching, run only necessary checks
2. **Fail fast:** Put quick checks first (syntax) before slow ones (deployment)
3. **Use secrets wisely:** Never log secrets, rotate regularly
4. **Monitor usage:** Check Actions usage to avoid overages
5. **Keep workflows DRY:** Use reusable actions for common tasks
6. **Add status badges:** Show CI status in README
7. **Review logs:** Check failed workflows promptly
8. **Test locally:** Run checks locally before pushing

## Example: Complete CI/CD Flow

1. **Developer creates feature branch**
   ```bash
   git checkout -b feature/new-workspace
   ```

2. **Makes changes and pushes**
   ```bash
   git add .
   git commit -m "feat: Add new workspace type"
   git push origin feature/new-workspace
   ```

3. **Creates Pull Request**
   - Terraform Validation runs ✅
   - Ansible Validation runs ✅
   - Documentation Check runs ✅

4. **PR reviewed and approved**
   - Merged to `main`

5. **Create release**
   ```bash
   git tag -a v1.1.0 -m "Add new workspace type"
   git push origin v1.1.0
   ```

6. **Release workflow runs**
   - Creates GitHub release
   - Packages deployment files
   - Generates changelog
   - Publishes artifacts

## Resources

- [GitHub Actions Documentation](https://docs.github.com/en/actions)
- [Terraform GitHub Actions](https://github.com/hashicorp/setup-terraform)
- [Ansible Lint Action](https://github.com/ansible/ansible-lint-action)
- [GitHub Actions Marketplace](https://github.com/marketplace?type=actions)

## Support

For CI/CD issues:

1. Check workflow logs in Actions tab
2. Review [GitHub Actions Documentation](https://docs.github.com/en/actions)
3. Open an issue with workflow logs attached

---

**With CI/CD configured, every change is automatically validated, ensuring high-quality, reliable deployments! 🚀**
