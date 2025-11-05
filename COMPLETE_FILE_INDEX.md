# Complete Repository File Index

This document provides a comprehensive index of all files in the repository with their purposes and interdependencies.

## 📁 Root Directory

| File | Purpose | When to Edit |
|------|---------|--------------|
| `README.md` | Project overview, quick start, features | Adding features, changing setup |
| `SETUP.md` | Complete deployment walkthrough | Process changes, new steps |
| `QUICK_REFERENCE.md` | Command cheat sheet | New commands added |
| `CONTRIBUTING.md` | Contribution guidelines | Changing development process |
| `DIRECTORY_STRUCTURE.md` | Repository organization guide | Adding new directories |
| `COMPLETE_FILE_INDEX.md` | This file | Adding new files |
| `LICENSE` | MIT License | Never (unless changing license) |
| `.gitignore` | Files to exclude from git | New secret/temp file types |

## 📂 terraform/ - Infrastructure as Code

| File | Purpose | Dependencies | When to Edit |
|------|---------|--------------|--------------|
| `main.tf` | VM resource definition | `variables.tf`, Proxmox | VM config changes |
| `variables.tf` | Variable definitions | - | Adding configuration options |
| `outputs.tf` | Output values (VM IP, etc.) | `main.tf` | Exposing new values |
| `backend.tf` | Remote state configuration | External backend | Changing state storage |
| `terraform.tfvars.example` | Example configuration | `variables.tf` | New variables added |
| `terraform.tfvars` | **YOUR config (gitignored)** | `terraform.tfvars.example` | Personal setup |

**Key Relationships:**
- `main.tf` uses variables from `variables.tf`
- `terraform.tfvars` provides values for `variables.tf`
- `outputs.tf` exposes values from `main.tf`
- `backend.tf` configures where `terraform.tfstate` is stored

## 📂 ansible/ - Configuration Management

| File | Purpose | Dependencies | When to Edit |
|------|---------|--------------|--------------|
| `playbook.yml` | Main deployment playbook | `host_vars/`, KASM installer | Deployment changes |
| `ansible.cfg` | Ansible configuration | - | Ansible behavior changes |
| `inventory.example.yml` | Example inventory | - | New inventory patterns |
| `inventory.yml` | **YOUR inventory (gitignored)** | `inventory.example.yml` | Your VMs |

### ansible/host_vars/

| File | Purpose | Dependencies | Security |
|------|---------|--------------|----------|
| `192.168.1.201.yml` | **Encrypted passwords** | `playbook.yml` | **MUST BE ENCRYPTED** |
| `.gitkeep` | Keeps directory in git | - | Don't delete |

**Critical:** All files in `host_vars/` with passwords **MUST** be encrypted with `ansible-vault`.

## 📂 scripts/ - Automation Scripts

| Script | Purpose | Dependencies | Typical Usage |
|--------|---------|--------------|---------------|
| `verify-deployment.sh` | Multi-layer validation | SSH access to VM | After deployment, troubleshooting |
| `reset-admin-password.sh` | Emergency password reset | SSH, Docker on VM | Lost password recovery |
| `backup-kasm.sh` | Automated backup | SSH, KASM running | Daily via cron |
| `restore-kasm.sh` | Restore from backup | Backup files, SSH | Disaster recovery |
| `monitor-kasm.sh` | Real-time monitoring | SSH, Docker on VM | Ongoing monitoring |
| `setup-remote-state.sh` | Setup Terraform backend | AWS CLI / MinIO / Terraform Cloud | One-time backend setup |

**Script Dependencies:**
```
backup-kasm.sh → Creates backups
     ↓
restore-kasm.sh → Restores from backups

verify-deployment.sh → Diagnoses issues
     ↓
reset-admin-password.sh → Fixes authentication
```

## 📂 docs/ - Documentation

| File | Purpose | Audience | Update Frequency |
|------|---------|----------|------------------|
| `proxmox-gpu-setup.md` | **CRITICAL:** GPU passthrough guide | Operators | When Proxmox/VFIO changes |
| `troubleshooting.md` | Problem diagnosis and solutions | Operators | As issues discovered |
| `api-integration.md` | KASM API usage and automation | Developers | When adding API examples |
| `architecture.md` | Design decisions, rationale | Architects, Developers | Major changes only |
| `cicd-setup.md` | GitHub Actions configuration | DevOps Engineers | When workflows change |

**Documentation Flow:**
```
New user → README.md → SETUP.md → docs/proxmox-gpu-setup.md
             ↓
         QUICK_REFERENCE.md (daily use)
             ↓
         docs/troubleshooting.md (when issues occur)
```

## 📂 .github/workflows/ - CI/CD Pipelines

| Workflow | Triggers | Purpose | Runs On |
|----------|----------|---------|---------|
| `terraform-validate.yml` | PR, push to terraform/ | Validate Terraform code | Every push/PR |
| `ansible-validate.yml` | PR, push to ansible/ | Lint Ansible playbooks | Every push/PR |
| `docs-check.yml` | PR, push to docs/ | Validate documentation | Every push/PR |
| `release.yml` | Tags (v*.*.*) | Create GitHub releases | Manual tag push |

**Workflow Dependencies:**
- All workflows use `actions/checkout@v4`
- Terraform workflow requires `hashicorp/setup-terraform@v3`
- Ansible workflow requires Python and ansible-lint
- Release workflow requires successful validation workflows

## 📂 Configuration Files (Root)

| File | Purpose | Used By | Format |
|------|---------|---------|--------|
| `.yamllint` | YAML linting rules | CI, ansible-lint | YAML |
| `.markdownlint.json` | Markdown linting rules | CI | JSON |
| `.spellcheck.yml` | Spell check configuration | CI | YAML |

## 🔒 Security-Critical Files

### Never Commit Unencrypted

| File | Contains | Status | How to Secure |
|------|----------|--------|---------------|
| `terraform/terraform.tfvars` | Proxmox credentials, IPs | **Gitignored** | Keep local only |
| `ansible/inventory.yml` | VM IPs, usernames | **Gitignored** | Keep local only |
| `ansible/host_vars/*.yml` | KASM passwords | **Must encrypt** | `ansible-vault encrypt` |
| `terraform/minio-credentials.sh` | MinIO keys | **Gitignored** | `chmod 600` |

### Safe to Commit (But Be Careful)

| File | Contains | Status | Notes |
|------|----------|--------|-------|
| `ansible/host_vars/*.yml` | Passwords | **Safe IF ENCRYPTED** | Check with `head -n 1` for `$ANSIBLE_VAULT` |
| `terraform/backend.tf` | Backend config | **Safe** | No actual credentials, just structure |

## 📊 File Interdependencies

### Critical Path: First Deployment

```
1. docs/proxmox-gpu-setup.md (Proxmox host prep)
   ↓
2. terraform/terraform.tfvars (Configure VM)
   ↓
3. terraform/main.tf (Provision VM)
   ↓
4. ansible/inventory.yml (Target VM)
   ↓
5. ansible/host_vars/192.168.1.201.yml (Passwords)
   ↓
6. ansible/playbook.yml (Deploy KASM)
   ↓
7. scripts/verify-deployment.sh (Verify)
```

### Recovery Path: Disaster Recovery

```
1. scripts/backup-kasm.sh (Regular backups)
   ↓
2. Problem occurs
   ↓
3. scripts/verify-deployment.sh (Diagnose)
   ↓
4. docs/troubleshooting.md (Solutions)
   ↓
5. scripts/reset-admin-password.sh (If needed)
   OR
5. scripts/restore-kasm.sh (If catastrophic)
```

### API Automation Path

```
1. KASM deployed and running
   ↓
2. docs/api-integration.md (Learn API)
   ↓
3. scripts/kasm_client.py (Python SDK)
   ↓
4. Your custom automation
```

## 🔄 Update Scenarios

### Scenario: New Terraform Variable

1. **Add to:** `terraform/variables.tf`
2. **Update:** `terraform/terraform.tfvars.example`
3. **Modify:** `terraform/main.tf` (if needed)
4. **Update:** `SETUP.md` (configuration section)
5. **Test:** Run `terraform plan`

### Scenario: New Ansible Task

1. **Modify:** `ansible/playbook.yml`
2. **Test:** `ansible-playbook playbook.yml --syntax-check`
3. **Update:** `SETUP.md` (if user-facing)
4. **Add troubleshooting:** `docs/troubleshooting.md` (if complex)

### Scenario: New Script

1. **Create:** `scripts/your-script.sh`
2. **Add:** Usage to `QUICK_REFERENCE.md`
3. **Document:** Purpose in `SETUP.md` (if essential)
4. **Make executable:** `chmod +x scripts/your-script.sh`
5. **Test:** Run manually

### Scenario: New Documentation

1. **Create:** `docs/your-doc.md`
2. **Link from:** `README.md` or `SETUP.md`
3. **Add to:** `.github/workflows/docs-check.yml` (if required)
4. **Validate:** `markdownlint docs/your-doc.md`

## 📋 File Count Summary

| Directory | Total Files | Key Files | Configuration Files |
|-----------|-------------|-----------|---------------------|
| Root | 8 | README.md, SETUP.md | .gitignore |
| terraform/ | 6 | main.tf, variables.tf | backend.tf |
| ansible/ | 4 | playbook.yml | ansible.cfg |
| scripts/ | 6 | verify-deployment.sh | - |
| docs/ | 5 | troubleshooting.md | - |
| .github/workflows/ | 4 | All workflows | - |
| Config files | 3 | - | .yamllint, .markdownlint.json |

**Total:** ~36 essential files

## 🎯 Quick Lookup: "I Need To..."

| Task | Files to Check | Order |
|------|----------------|-------|
| Deploy from scratch | `docs/proxmox-gpu-setup.md` → `terraform/` → `ansible/` | 1→2→3 |
| Change VM resources | `terraform/terraform.tfvars` | 1 |
| Add users | `docs/api-integration.md` | 1 |
| Fix GPU not working | `docs/troubleshooting.md` § GPU | 1 |
| Reset password | `scripts/reset-admin-password.sh` | 1 |
| Backup | `scripts/backup-kasm.sh` | 1 |
| Monitor | `scripts/monitor-kasm.sh` | 1 |
| Understand design | `docs/architecture.md` | 1 |
| Setup CI/CD | `docs/cicd-setup.md` | 1 |
| Contribute | `CONTRIBUTING.md` | 1 |

## 🔍 File Size Reference

| Category | Typical Size | Large If Over |
|----------|--------------|---------------|
| Documentation (*.md) | 5-20 KB | 100 KB |
| Terraform (*.tf) | 2-10 KB | 50 KB |
| Ansible (*.yml) | 5-30 KB | 100 KB |
| Scripts (*.sh) | 3-15 KB | 50 KB |
| Config files | 1-5 KB | 10 KB |

## 📝 Maintenance Checklist

### Monthly

- [ ] Review and update `docs/troubleshooting.md`
- [ ] Check for outdated links in all docs
- [ ] Update KASM version in `ansible/playbook.yml`
- [ ] Review and rotate API keys

### Quarterly

- [ ] Update Terraform provider versions
- [ ] Review and update security configurations
- [ ] Update screenshots in documentation
- [ ] Review and archive old backups

### Yearly

- [ ] Review entire documentation set
- [ ] Update architecture diagrams
- [ ] Review and update CI/CD workflows
- [ ] Audit secret management practices

---

**This index is your map to the repository. Bookmark it! 🗺️**
