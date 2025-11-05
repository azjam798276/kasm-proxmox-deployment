# Quick Reference Card - KASM Deployment

## 🚀 Quick Start Commands

### Initial Setup (One-time)
```bash
# 1. Clone repo
git clone https://github.com/yourusername/kasm-proxmox-deployment.git
cd kasm-proxmox-deployment

# 2. Configure Terraform
cd terraform
cp terraform.tfvars.example terraform.tfvars
vim terraform.tfvars  # Edit with your values

# 3. Deploy VM
tofu init && tofu apply

# 4. Configure Ansible
cd ../ansible
cp inventory.example.yml inventory.yml
vim inventory.yml  # Set your VM IP

# 5. Create encrypted credentials
ansible-vault create host_vars/192.168.1.201.yml
# Add: kasm_admin_password and kasm_user_password

# 6. Deploy KASM
ansible-playbook -i inventory.yml playbook.yml --ask-vault-pass

# 7. Verify
cd ../scripts
./verify-deployment.sh 192.168.1.201
```

---

## 📋 Common Commands

### Terraform/Infrastructure

```bash
# Preview changes
tofu plan

# Apply changes
tofu apply

# Destroy VM (careful!)
tofu destroy

# Show current state
tofu show

# Get VM IP
tofu output vm_ip
```

### Ansible/Configuration

```bash
# Test connectivity
ansible -i inventory.yml kasm_servers -m ping --ask-vault-pass

# Run playbook
ansible-playbook -i inventory.yml playbook.yml --ask-vault-pass

# Run with password file (no prompt)
ansible-playbook -i inventory.yml playbook.yml --vault-password-file ~/.vault_pass

# Dry run (check mode)
ansible-playbook -i inventory.yml playbook.yml --ask-vault-pass --check

# Run specific tasks (with tags, if added)
ansible-playbook -i inventory.yml playbook.yml --ask-vault-pass --tags "rocm,docker"
```

### Vault Management

```bash
# Create new vault file
ansible-vault create host_vars/192.168.1.201.yml

# Edit existing vault file
ansible-vault edit host_vars/192.168.1.201.yml

# View vault file contents
ansible-vault view host_vars/192.168.1.201.yml

# Change vault password
ansible-vault rekey host_vars/192.168.1.201.yml

# Encrypt existing file
ansible-vault encrypt host_vars/192.168.1.201.yml

# Decrypt file (BE CAREFUL - don't commit!)
ansible-vault decrypt host_vars/192.168.1.201.yml
```

### Emergency Operations

```bash
# Reset admin password
./scripts/reset-admin-password.sh 192.168.1.201 "NewPassword123"

# Verify deployment
./scripts/verify-deployment.sh 192.168.1.201

# Check KASM services on VM
ssh ubuntu@192.168.1.201 'sudo docker ps --filter name=kasm_'

# View KASM logs
ssh ubuntu@192.168.1.201 'sudo docker logs kasm_api'
ssh ubuntu@192.168.1.201 'sudo docker logs kasm_manager'

# Restart KASM
ssh ubuntu@192.168.1.201 'sudo /opt/kasm/bin/stop && sudo /opt/kasm/bin/start'

# Check GPU status
ssh ubuntu@192.168.1.201 'rocm-smi'
ssh ubuntu@192.168.1.201 'ls -la /dev/dri/'
```

---

## 🔧 Troubleshooting Quick Fixes

### Can't SSH to VM
```bash
# Check if VM is running (on Proxmox)
qm status 901

# Check cloud-init status
ssh ubuntu@192.168.1.201 'cloud-init status'

# Force cloud-init (if needed)
ssh ubuntu@192.168.1.201 'sudo cloud-init clean && sudo cloud-init init'
```

### GPU Not Working
```bash
# Verify GPU assigned to VM (on Proxmox)
qm config 901 | grep hostpci

# Check VFIO on Proxmox host
lspci -k | grep -A 3 -i vga

# Check DRI devices on VM
ssh ubuntu@192.168.1.201 'ls -la /dev/dri/'

# Check ROCm
ssh ubuntu@192.168.1.201 'rocm-smi'
```

### KASM Not Starting
```bash
# Check disk space
ssh ubuntu@192.168.1.201 'df -h'

# Check Docker
ssh ubuntu@192.168.1.201 'sudo systemctl status docker'

# Restart KASM
ssh ubuntu@192.168.1.201 'sudo /opt/kasm/bin/restart'

# Check all container logs
ssh ubuntu@192.168.1.201 'sudo docker ps -a | grep kasm_'
```

### Password Issues
```bash
# Verify vault file exists
ls -la ansible/host_vars/192.168.1.201.yml

# Check vault contents
ansible-vault view ansible/host_vars/192.168.1.201.yml

# Emergency reset
./scripts/reset-admin-password.sh 192.168.1.201 "NewPass123"
```

---

## 📝 Important File Paths

### On Control Machine
```
~/.ssh/id_rsa.pub              # SSH public key
~/.vault_pass                   # Vault password file (optional)
terraform/terraform.tfvars      # Terraform variables
ansible/inventory.yml           # Ansible inventory
ansible/host_vars/192.168.1.201.yml  # Encrypted credentials
```

### On KASM VM (192.168.1.201)
```
/opt/kasm/                     # KASM installation
/opt/kasm/current/conf/        # KASM configuration
/opt/kasm/bin/start            # Start KASM
/opt/kasm/bin/stop             # Stop KASM
/opt/kasm/bin/restart          # Restart KASM
/opt/kasm/bin/utils/db_backup  # Database backup
/dev/dri/                      # GPU DRI devices
/var/log/syslog                # System logs
```

### On Proxmox Host
```
/etc/default/grub              # GRUB config (IOMMU)
/etc/modules                   # Kernel modules
/etc/modprobe.d/blacklist.conf # GPU driver blacklist
/etc/modprobe.d/vfio.conf      # VFIO configuration
```

---

## 🔑 Default Credentials

### KASM Web Interface
- **URL:** `https://192.168.1.201/`
- **Admin User:** `admin@kasm.local`
- **Admin Password:** (from your vault file)
- **Regular User:** `user@kasm.local`
- **Regular Password:** (from your vault file)

### VM SSH Access
- **Host:** `192.168.1.201`
- **User:** `ubuntu`
- **Auth:** SSH key (`~/.ssh/id_rsa`)
- **Command:** `ssh ubuntu@192.168.1.201`

---

## 🌐 Important URLs

- **KASM Web:** `https://192.168.1.201/`
- **Proxmox:** `https://your-proxmox-ip:8006/`
- **KASM Docs:** https://kasmweb.com/docs/latest/
- **ROCm Docs:** https://rocm.docs.amd.com/

---

## 📊 Resource Limits

### Default VM Resources
- **CPU:** 4 cores
- **RAM:** 8 GB
- **Disk:** 50 GB
- **Network:** 1 Gbps (vmbr0)

### Minimum Requirements
- **CPU:** 2 cores
- **RAM:** 4 GB
- **Disk:** 20 GB

### Recommended for Production
- **CPU:** 8+ cores
- **RAM:** 16+ GB
- **Disk:** 100+ GB
- **GPU:** Dedicated passthrough

---

## 🔐 Security Checklist

- [ ] Vault files are encrypted
- [ ] `.gitignore` prevents credential commits
- [ ] SSH key-based auth only (no passwords)
- [ ] Firewall configured (only necessary ports)
- [ ] HTTPS enforced (self-signed cert minimum)
- [ ] Strong passwords (16+ chars, mixed)
- [ ] Regular backups configured
- [ ] Updates scheduled

---

## 💡 Pro Tips

1. **Use password file for vault:**
   ```bash
   echo "your-vault-pass" > ~/.vault_pass
   chmod 600 ~/.vault_pass
   export ANSIBLE_VAULT_PASSWORD_FILE=~/.vault_pass
   ```

2. **Create aliases:**
   ```bash
   alias kasm-deploy='cd ~/kasm-proxmox-deployment/ansible && ansible-playbook -i inventory.yml playbook.yml --vault-password-file ~/.vault_pass'
   alias kasm-verify='~/kasm-proxmox-deployment/scripts/verify-deployment.sh 192.168.1.201'
   ```

3. **Monitor KASM services:**
   ```bash
   watch -n 5 'ssh ubuntu@192.168.1.201 "sudo docker ps --format \"table {{.Names}}\t{{.Status}}\""'
   ```

4. **Quick GPU check:**
   ```bash
   ssh ubuntu@192.168.1.201 'rocm-smi --showproductname'
   ```

---

**For full documentation, see [SETUP.md](SETUP.md)**
