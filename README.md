# KASM Workspaces on Proxmox with AMD GPU Passthrough

**Declarative, Idempotent, Production-Ready Deployment**

This repository provides a complete Infrastructure-as-Code solution for deploying KASM Workspaces v1.18.0 on Proxmox VE with AMD GPU passthrough using ROCm drivers.

## 🎯 What This Solves

This deployment fixes the critical **non-deterministic password generation** flaw found in basic KASM installations by using:
- ✅ Declarative credential management via Ansible Vault
- ✅ Idempotent provisioning with OpenTofu/Terraform
- ✅ Full AMD GPU passthrough configuration
- ✅ Automated ROCm driver installation and KASM GPU integration

## 📋 Prerequisites

### On Your Control Machine
- Ansible 2.9+
- OpenTofu or Terraform 1.0+
- SSH key pair generated

### On Your Proxmox Host
- Proxmox VE 8.x
- AMD GPU with IOMMU support
- Ubuntu 22.04 template (VM ID 9001) with qemu-guest-agent installed
- VFIO/IOMMU configuration completed (see [docs/proxmox-gpu-setup.md](docs/proxmox-gpu-setup.md))

## 🚀 Quick Start

### 1. Clone and Configure

```bash
git clone https://github.com/yourusername/kasm-proxmox-deployment.git
cd kasm-proxmox-deployment

# Copy example configurations
cp terraform/terraform.tfvars.example terraform/terraform.tfvars
cp ansible/inventory.example.yml ansible/inventory.yml

# Edit with your values
vim terraform/terraform.tfvars
vim ansible/inventory.yml
```

### 2. Create Encrypted Credentials

```bash
# Create vaulted password file
ansible-vault create ansible/host_vars/192.168.1.201.yml
```

Add this content (use your own secure passwords):
```yaml
---
kasm_admin_password: "YourSecureAdminPassword123!"
kasm_user_password: "YourSecureUserPassword123!"
kasm_database_password: "YourSecureDbPassword123!"
kasm_redis_password: "YourSecureRedisPassword123!"
```

Save and exit. **Remember your vault password!**

### 3. Provision Infrastructure

```bash
cd terraform
tofu init
tofu plan
tofu apply

# Note the VM IP (should be 192.168.1.201)
```

### 4. Deploy KASM with GPU Support

```bash
cd ../ansible

# Run the playbook (will prompt for vault password)
ansible-playbook -i inventory.yml playbook.yml --ask-vault-pass

# Or use a vault password file
ansible-playbook -i inventory.yml playbook.yml --vault-password-file ~/.vault_pass
```

### 5. Access KASM

Open your browser to: `https://192.168.1.201/`

- **Username**: `admin@kasm.local`
- **Password**: (the password you set in the vault file)

## 📁 Repository Structure

```
kasm-proxmox-deployment/
├── README.md
├── docs/
│   ├── proxmox-gpu-setup.md          # Proxmox VFIO/IOMMU configuration
│   ├── architecture.md                # Architecture decisions document
│   └── troubleshooting.md             # Common issues and solutions
├── terraform/
│   ├── main.tf                        # VM provisioning with GPU passthrough
│   ├── variables.tf                   # Terraform variables
│   ├── outputs.tf                     # Outputs (VM IP, etc.)
│   ├── terraform.tfvars.example       # Example configuration
│   └── .terraform.lock.hcl
├── ansible/
│   ├── playbook.yml                   # Main deployment playbook
│   ├── inventory.example.yml          # Example inventory
│   ├── host_vars/
│   │   └── .gitkeep                   # Encrypted vault files go here
│   ├── roles/
│   │   ├── rocm_drivers/              # AMD ROCm driver installation
│   │   ├── kasm_install/              # KASM installation with declarative passwords
│   │   └── kasm_gpu_config/           # Post-install GPU configuration
│   └── ansible.cfg
└── scripts/
    ├── verify-deployment.sh           # Multi-layer validation script
    └── reset-admin-password.sh        # Emergency password reset
```

## 🔒 Security Best Practices

1. **Never commit vault files unencrypted** - `.gitignore` is pre-configured
2. **Use strong passwords** - Minimum 16 characters with mixed case, numbers, symbols
3. **Rotate credentials regularly** - Use the KASM API for password rotation
4. **Limit SSH access** - Use SSH key authentication only
5. **Enable firewall** - Restrict access to KASM port (443) to trusted networks

## 🔧 Advanced Usage

### Manual Password Reset (Emergency Only)

If you lose access, use the emergency reset script:

```bash
./scripts/reset-admin-password.sh 192.168.1.201 "NewPassword123!"
```

### Validating GPU Passthrough

Run the validation script after deployment:

```bash
./scripts/verify-deployment.sh 192.168.1.201
```

This checks:
- ✅ Proxmox VM has GPU devices assigned
- ✅ VM OS recognizes GPU (/dev/dri/*)
- ✅ ROCm drivers are loaded (rocm-smi)
- ✅ KASM containers can access GPU

## 📚 Documentation

- [Proxmox GPU Setup Guide](docs/proxmox-gpu-setup.md) - IOMMU/VFIO configuration
- [Architecture Decisions](docs/architecture.md) - Why this approach vs alternatives
- [Troubleshooting Guide](docs/troubleshooting.md) - Common issues and fixes

## 🤝 Contributing

Contributions welcome! Please:
1. Fork the repository
2. Create a feature branch
3. Test thoroughly
4. Submit a pull request

## 📄 License

MIT License - See LICENSE file for details

## 🙏 Acknowledgments

Based on research and deployment experience documented in the accompanying technical analysis paper: 
"An Architectural Analysis and Proof of Concept for Declarative KASM Workspaces Deployment on Proxmox with GPU Acceleration"

## 📞 Support

- **Issues**: Use GitHub Issues for bugs and feature requests
- **Discussions**: Use GitHub Discussions for questions
- **KASM Documentation**: https://kasmweb.com/docs/latest/

---

**⚠️ Important Notes:**
- This deploys KASM v1.18.0 - check for updates
- AMD GPU configuration uses the "manual" method (DRI device passthrough)
- For NVIDIA GPUs, see the official KASM GPU documentation
- Always test in a non-production environment first
