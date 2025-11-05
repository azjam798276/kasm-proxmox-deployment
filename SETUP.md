# Complete Setup Guide - KASM on Proxmox with AMD GPU

This guide walks you through the **entire deployment process** from scratch.

## Overview

This deployment consists of 4 phases:

1. **Proxmox Host Preparation** (one-time, ~30 min)
2. **Infrastructure Provisioning** (Terraform, ~5 min)
3. **KASM Deployment** (Ansible, ~15 min)
4. **GPU Configuration** (manual, ~5 min)

**Total Time: ~1 hour** (first-time setup)

---

## Phase 1: Proxmox Host Preparation

**⚠️ Do this ONCE on your Proxmox host before any VM deployment.**

### 1.1 SSH into Proxmox Host

```bash
ssh root@your-proxmox-host
```

### 1.2 Follow GPU Passthrough Guide

Follow **every step** in [docs/proxmox-gpu-setup.md](docs/proxmox-gpu-setup.md).

Key checkpoints:
- ✅ IOMMU enabled in GRUB
- ✅ VFIO modules loaded
- ✅ GPU drivers blacklisted
- ✅ System rebooted
- ✅ GPU bound to VFIO (verify with `lspci -k`)
- ✅ Resource mappings created in Proxmox UI
- ✅ Ubuntu 22.04 template (VM 9001) created

**Do not proceed until ALL checkpoints pass.**

---

## Phase 2: Repository Setup

### 2.1 Clone Repository

On your **control machine** (laptop/workstation):

```bash
git clone https://github.com/yourusername/kasm-proxmox-deployment.git
cd kasm-proxmox-deployment
```

### 2.2 Install Dependencies

**Terraform/OpenTofu:**
```bash
# Option 1: OpenTofu (recommended)
brew install opentofu  # macOS
# or
sudo snap install opentofu --classic  # Linux

# Option 2: Terraform
brew install terraform  # macOS
```

**Ansible:**
```bash
# macOS
brew install ansible

# Ubuntu/Debian
sudo apt install ansible

# Verify
ansible --version  # Should be 2.9+
```

### 2.3 Configure SSH Key

Ensure you have an SSH key pair:

```bash
# Check if key exists
ls -la ~/.ssh/id_rsa.pub

# If not, create one
ssh-keygen -t rsa -b 4096 -C "your_email@example.com"
```

---

## Phase 3: Infrastructure Configuration

### 3.1 Configure Terraform Variables

```bash
cd terraform
cp terraform.tfvars.example terraform.tfvars
```

Edit `terraform.tfvars`:

```hcl
# Proxmox connection
proxmox_api_url  = "https://192.168.1.100:8006"  # Your Proxmox IP
proxmox_user     = "root@pam"
proxmox_password = "your-proxmox-password"
proxmox_node     = "proxmox"  # Your node name

# VM configuration
vm_ip_address = "192.168.1.201"
vm_gateway    = "192.168.1.1"

# GPU resource mappings (must match Proxmox UI)
gpu_mapping_id       = "gpu0"  # Primary GPU mapping ID
gpu_audio_mapping_id = "gpu1"  # GPU audio mapping ID

# SSH key
ssh_public_key_path = "~/.ssh/id_rsa.pub"

# Optional: adjust resources
vm_cores  = 4
vm_memory = 8192
boot_disk_size = 50
```

**Important:** The `gpu_mapping_id` values **must match** the IDs you created in Proxmox UI (Datacenter → Resource Mappings).

### 3.2 Initialize and Deploy VM

```bash
# Initialize Terraform
tofu init  # or: terraform init

# Preview changes
tofu plan

# Deploy VM
tofu apply

# Confirm with: yes
```

**Expected output:**
```
Apply complete! Resources: 1 added, 0 changed, 0 destroyed.

Outputs:
vm_ip = "192.168.1.201"
```

### 3.3 Verify VM

```bash
# Wait 30 seconds for cloud-init, then test SSH
ssh ubuntu@192.168.1.201 "echo 'VM is ready'"

# Should output: VM is ready
```

**Troubleshooting:**
- Can't SSH? Check Proxmox console for errors
- Wrong IP? Verify cloud-init in Proxmox (Hardware → Cloud-Init)

---

## Phase 4: KASM Deployment

### 4.1 Configure Ansible Inventory

```bash
cd ../ansible
cp inventory.example.yml inventory.yml
```

Edit `inventory.yml`:

```yaml
all:
  children:
    kasm_servers:
      hosts:
        192.168.1.201:  # Your VM IP
          ansible_user: ubuntu
          ansible_ssh_private_key_file: ~/.ssh/id_rsa
          ansible_python_interpreter: /usr/bin/python3
```

### 4.2 Create Encrypted Credentials

**This is critical for security.**

```bash
# Create encrypted password file
ansible-vault create host_vars/192.168.1.201.yml
```

Ansible will prompt for a **vault password**. Choose a strong password and **remember it**.

In the editor, add:

```yaml
---
# KASM Credentials (Encrypted with Ansible Vault)
kasm_admin_password: "YourSecure@dminP@ssw0rd!"
kasm_user_password: "YourSecureUs3rP@ssw0rd!"
```

**Password requirements:**
- Minimum 12 characters
- Mix of uppercase, lowercase, numbers, symbols
- No special shell characters that need escaping (avoid `!` `$` `` ` ``)

Save and exit (in vim: `:wq`, in nano: Ctrl+X, Y, Enter)

### 4.3 Test Ansible Connectivity

```bash
# Ping the host (will ask for vault password)
ansible -i inventory.yml kasm_servers -m ping --ask-vault-pass

# Expected output:
# 192.168.1.201 | SUCCESS => {
#     "ping": "pong"
# }
```

### 4.4 Run the Deployment Playbook

```bash
# Full deployment (will take 10-15 minutes)
ansible-playbook -i inventory.yml playbook.yml --ask-vault-pass

# Or use a password file to avoid repeated prompts
echo "your-vault-password" > ~/.vault_pass
chmod 600 ~/.vault_pass
ansible-playbook -i inventory.yml playbook.yml --vault-password-file ~/.vault_pass
```

**What this does:**
1. ✅ Installs AMD ROCm drivers
2. ✅ Installs Docker
3. ✅ Downloads and installs KASM v1.18.0
4. ✅ Sets your declarative passwords
5. ✅ Configures GPU access

**Expected final output:**
```
PLAY RECAP *******************************************************************
192.168.1.201              : ok=25   changed=15   unreachable=0    failed=0
```

---

## Phase 5: Verification and Access

### 5.1 Run Validation Script

```bash
cd ../scripts
chmod +x verify-deployment.sh
./verify-deployment.sh 192.168.1.201
```

**All checks should pass:**
- ✅ SSH connectivity
- ✅ GPU devices found
- ✅ DRI devices present
- ✅ ROCm drivers working
- ✅ KASM containers running
- ✅ Web interface responding

### 5.2 Access KASM Web Interface

Open browser to: **https://192.168.1.201/**

**Accept the self-signed certificate warning** (this is expected).

**Login credentials:**
- Username: `admin@kasm.local`
- Password: (the password from your vault file)

### 5.3 Configure GPU for Workspaces

**Critical:** GPUs must be enabled per-workspace.

1. In KASM, navigate to: **Workspaces** (left sidebar)
2. Find a workspace (e.g., "Ubuntu Jammy Desktop")
3. Click **Edit** (pencil icon)
4. Scroll to **Docker Run Config Override (JSON)**
5. Add this JSON:

```json
{
  "devices": ["/dev/dri:/dev/dri"]
}
```

6. Click **Save**

### 5.4 Test GPU Acceleration

1. Launch the workspace you just configured
2. Open a terminal inside the workspace
3. Run:

```bash
# Install test tools
sudo apt update && sudo apt install -y mesa-utils

# Check OpenGL
glxinfo | grep "OpenGL renderer"

# Expected: Should show your AMD GPU name
# BAD: "llvmpipe" means software rendering (GPU not working)
```

**If you see your AMD GPU name: SUCCESS! 🎉**

---

## Phase 6: Day-2 Operations

### Password Rotation

Update password in vault:
```bash
ansible-vault edit ansible/host_vars/192.168.1.201.yml
```

Then use KASM API to update (or use emergency script):
```bash
./scripts/reset-admin-password.sh 192.168.1.201 "NewPassword"
```

### Backup

```bash
# Backup KASM database
ssh ubuntu@192.168.1.201 'sudo /opt/kasm/bin/utils/db_backup -f /tmp/kasm-backup.tar'
scp ubuntu@192.168.1.201:/tmp/kasm-backup.tar ./backups/
```

### Updates

Follow KASM upgrade documentation. The declarative playbook can be re-run for configuration drift correction.

---

## Troubleshooting

### Common Issues

**Issue: "Cannot connect to VM"**
- Check Proxmox console for boot errors
- Verify cloud-init completed: `ssh ubuntu@192.168.1.201 'cloud-init status'`

**Issue: "GPU not found in VM"**
- Check Proxmox: `qm config 901 | grep hostpci`
- Verify VFIO on host: `lspci -k | grep vfio`
- Check resource mapping IDs match

**Issue: "KASM services not starting"**
- Check logs: `ssh ubuntu@192.168.1.201 'sudo docker logs kasm_api'`
- Verify disk space: `df -h`

**Issue: "Password not working"**
- Verify vault file is decrypted correctly
- Use emergency reset script
- Check for typos in vault file

**Issue: "GPU shows as 'llvmpipe'"**
- Verify DRI devices: `ls -la /dev/dri/`
- Check Docker Run Config has correct JSON
- Restart workspace after configuration

### Getting Help

1. Check [docs/troubleshooting.md](docs/troubleshooting.md)
2. Review validation script output
3. Check KASM logs: `docker logs kasm_api`
4. Open GitHub issue with validation output

---

## Next Steps

1. **Explore KASM Features**
   - Add more workspaces
   - Configure SSO/SAML
   - Set up user groups

2. **Security Hardening**
   - Configure firewall rules
   - Set up TLS certificates (Let's Encrypt)
   - Enable MFA

3. **Scale Up**
   - Add more KASM agents
   - Configure load balancing
   - Set up monitoring

---

## Success Criteria Checklist

Before considering deployment complete:

- [ ] Validation script shows all green checks
- [ ] Can log into KASM web interface
- [ ] GPU appears in `lspci` on VM
- [ ] `rocm-smi` works on VM
- [ ] `glxinfo` shows AMD GPU (not llvmpipe)
- [ ] Can launch and use a workspace
- [ ] Passwords are in encrypted vault
- [ ] Backup procedure tested

**If all boxes checked: Your deployment is production-ready! 🚀**
