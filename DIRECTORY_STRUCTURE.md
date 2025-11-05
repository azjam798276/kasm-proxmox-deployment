# Repository Directory Structure

```
kasm-proxmox-deployment/
│
├── README.md                          # Main project overview and quick start
├── SETUP.md                           # Complete step-by-step setup guide
├── QUICK_REFERENCE.md                 # Command reference card
├── DIRECTORY_STRUCTURE.md             # This file
├── LICENSE                            # MIT License
├── .gitignore                         # Git ignore rules (protects secrets)
│
├── docs/                              # Documentation
│   ├── proxmox-gpu-setup.md          # CRITICAL: Proxmox VFIO/IOMMU guide
│   ├── architecture.md                # Architecture decisions and rationale
│   ├── troubleshooting.md             # Common issues and solutions
│   └── api-integration.md             # KASM API usage examples
│
├── terraform/                         # Infrastructure as Code (VM provisioning)
│   ├── main.tf                       # Main Terraform configuration
│   ├── variables.tf                  # Variable definitions
│   ├── outputs.tf                    # Output definitions (VM IP, etc.)
│   ├── terraform.tfvars.example      # Example configuration (safe to commit)
│   ├── terraform.tfvars              # YOUR config (gitignored - DO NOT COMMIT)
│   ├── .terraform/                   # Terraform plugins (gitignored)
│   └── .terraform.lock.hcl           # Provider version lock
│
├── ansible/                           # Configuration Management (KASM deployment)
│   ├── playbook.yml                  # Main Ansible playbook
│   ├── ansible.cfg                   # Ansible configuration
│   ├── inventory.example.yml         # Example inventory (safe to commit)
│   ├── inventory.yml                 # YOUR inventory (gitignored)
│   │
│   ├── host_vars/                    # Per-host variables
│   │   ├── .gitkeep                  # Keeps directory in git
│   │   └── 192.168.1.201.yml        # ENCRYPTED vault file (safe to commit when encrypted)
│   │
│   ├── group_vars/                   # Group-level variables (optional)
│   │   └── kasm_servers.yml         # Variables for all KASM servers
│   │
│   └── roles/                        # Ansible roles (optional advanced structure)
│       ├── common/                   # Common system setup
│       ├── rocm_drivers/             # AMD GPU driver installation
│       ├── docker/                   # Docker installation
│       ├── kasm_install/             # KASM installation
│       └── kasm_gpu_config/          # KASM GPU configuration
│
├── scripts/                           # Utility scripts
│   ├── verify-deployment.sh          # Multi-layer validation script
│   ├── reset-admin-password.sh       # Emergency password reset
│   ├── backup-kasm.sh                # Database backup script
│   └── rotate-credentials.sh         # Credential rotation automation
│
├── backups/                           # Backup storage (gitignored)
│   └── .gitkeep                      # Keeps directory in git
│
└── tests/                             # Testing (optional)
    ├── terraform/                    # Terraform validation tests
    └── ansible/                      # Ansible playbook tests
```

## File Purposes and Usage

### Root Level

#### README.md
- **Purpose:** Project overview, features, quick start
- **Audience:** First-time users
- **Update when:** Major features added

#### SETUP.md
- **Purpose:** Complete deployment walkthrough
- **Audience:** Operators performing deployment
- **Update when:** Process changes

#### QUICK_REFERENCE.md
- **Purpose:** Command cheat sheet
- **Audience:** Daily operators
- **Update when:** New commands added

#### .gitignore
- **Purpose:** Prevent sensitive files from being committed
- **Critical files protected:**
  - `terraform.tfvars` (Proxmox credentials)
  - `inventory.yml` (IP addresses)
  - Unencrypted vault files
  - SSH keys

### docs/

#### proxmox-gpu-setup.md
- **Purpose:** Proxmox host VFIO/IOMMU configuration
- **When to use:** BEFORE running Terraform
- **Critical:** Must be completed first

#### architecture.md
- **Purpose:** Design decisions, alternatives considered
- **Audience:** Developers, architects
- **Contains:** Why declarative, why Ansible Vault, AMD vs NVIDIA

#### troubleshooting.md
- **Purpose:** Common issues and solutions
- **When to use:** When deployment fails
- **Contains:** Symptoms, causes, fixes

### terraform/

#### main.tf
- **Purpose:** Defines the KASM VM with GPU passthrough
- **Edit when:** Changing VM configuration
- **Key resources:**
  - `proxmox_virtual_environment_vm`
  - UEFI/Q35 settings
  - GPU hostpci devices

#### variables.tf
- **Purpose:** Define all configurable parameters
- **Edit when:** Adding new configuration options
- **Pattern:** Always use variables, never hardcode

#### terraform.tfvars.example
- **Purpose:** Template for users
- **Safe to commit:** Yes (no real credentials)
- **Users should:** Copy to `terraform.tfvars` and customize

#### terraform.tfvars
- **Purpose:** YOUR actual configuration
- **Safe to commit:** NO - gitignored
- **Contains:**
  - Proxmox API credentials
  - IP addresses
  - GPU mapping IDs

### ansible/

#### playbook.yml
- **Purpose:** Main deployment orchestration
- **Phases:**
  1. ROCm driver installation
  2. Docker installation
  3. KASM installation (declarative passwords)
  4. GPU configuration

#### inventory.yml
- **Purpose:** Define target hosts
- **Safe to commit:** Depends (IPs may be sensitive)
- **Best practice:** Use example file, gitignore actual

#### host_vars/192.168.1.201.yml
- **Purpose:** Per-host secrets (passwords)
- **Safe to commit:** YES, IF ENCRYPTED with ansible-vault
- **Never commit:** Unencrypted version
- **Contains:**
  - `kasm_admin_password`
  - `kasm_user_password`

### scripts/

#### verify-deployment.sh
- **Purpose:** Validate entire stack
- **When to run:** After deployment, after changes
- **Checks:**
  - Layer 1: SSH connectivity
  - Layer 2: GPU devices in VM
  - Layer 3: ROCm drivers
  - Layer 4: KASM services
  - Layer 5: GPU configuration

#### reset-admin-password.sh
- **Purpose:** Emergency access recovery
- **When to use:** Lost password, lockout
- **Method:** Direct database manipulation
- **Warning:** Bypasses normal authentication

## Git Workflow

### Safe to Commit
✅ All `.example` files
✅ Scripts in `scripts/`
✅ Documentation in `docs/`
✅ `main.tf`, `variables.tf`, `outputs.tf`
✅ `playbook.yml`, `ansible.cfg`
✅ **Encrypted** vault files

### Never Commit
❌ `terraform.tfvars`
❌ `inventory.yml`
❌ **Unencrypted** vault files
❌ `*.pem`, `*.key`, SSH keys
❌ `.vault_pass` files
❌ Backups (`*.tar`, `*.tar.gz`)

### Checking Before Commit
```bash
# Show what will be committed
git status

# Show diff of changes
git diff

# Scan for secrets
git secrets --scan  # Requires git-secrets tool

# Check for unencrypted vault files
ansible-vault view ansible/host_vars/*.yml
```

## Backup Recommendations

### What to Backup

1. **Encrypted vault files** (already in git if encrypted)
2. **KASM database** (use backup script)
3. **Terraform state** (if using remote backend)
4. **Custom configurations** (any .tfvars or .yml you created)

### What NOT to Backup to Git

1. **Terraform state files** (contain resource IDs, possibly sensitive)
2. **Large database dumps** (use separate backup system)
3. **SSH keys** (manage separately)

### Backup Commands

```bash
# Backup KASM database
ssh ubuntu@192.168.1.201 'sudo /opt/kasm/bin/utils/db_backup -f /tmp/kasm-backup.tar'
scp ubuntu@192.168.1.201:/tmp/kasm-backup.tar ./backups/kasm-$(date +%Y%m%d).tar

# Backup Terraform state (if local)
cp terraform/terraform.tfstate backups/terraform-$(date +%Y%m%d).tfstate

# Backup encrypted vault file (already in git, but extra safety)
cp ansible/host_vars/192.168.1.201.yml backups/vault-$(date +%Y%m%d).yml
```

## Development Workflow

### Adding a New Feature

1. Create feature branch: `git checkout -b feature/new-workspace-type`
2. Modify relevant files (e.g., `playbook.yml`)
3. Test thoroughly
4. Update documentation
5. Commit and push

### Testing Changes

```bash
# Terraform changes
cd terraform
tofu plan  # Preview
tofu apply  # Apply to test VM

# Ansible changes
cd ansible
ansible-playbook playbook.yml --check  # Dry run
ansible-playbook playbook.yml --ask-vault-pass  # Real run
```

### Rollback

```bash
# Terraform rollback
cd terraform
tofu state list
tofu state rm <resource>  # Remove from state
tofu apply  # Recreate

# Ansible rollback
# Re-run playbook with previous git commit
git checkout <previous-commit>
ansible-playbook playbook.yml --ask-vault-pass
```

## Advanced: Role-Based Structure (Optional)

For larger deployments, consider breaking `playbook.yml` into roles:

```
ansible/roles/
├── common/
│   └── tasks/main.yml       # System updates, base packages
├── rocm_drivers/
│   ├── tasks/main.yml       # ROCm installation
│   ├── handlers/main.yml    # Reboot handlers
│   └── defaults/main.yml    # Default ROCm version
├── docker/
│   └── tasks/main.yml       # Docker installation
├── kasm_install/
│   ├── tasks/main.yml       # KASM installation
│   ├── templates/
│   │   └── config.j2        # Config file templates
│   └── defaults/main.yml    # Default KASM version
└── kasm_gpu_config/
    └── tasks/main.yml       # GPU configuration
```

Then in `playbook.yml`:
```yaml
- hosts: kasm_servers
  roles:
    - common
    - rocm_drivers
    - docker
    - kasm_install
    - kasm_gpu_config
```

---

**This structure supports:**
- ✅ Security (secrets protected)
- ✅ Reproducibility (IaC principles)
- ✅ Collaboration (clear organization)
- ✅ Maintainability (logical separation)
