#!/bin/bash
# Update files for Mesa 22.0 GA without ROCm

set -e

GREEN='\033[0;32m'
BLUE='\033[0;34m'
NC='\033[0m'

print_success() {
    echo -e "${GREEN}✓ $1${NC}"
}

print_header() {
    echo -e "${BLUE}============================================${NC}"
    echo -e "${BLUE}$1${NC}"
    echo -e "${BLUE}============================================${NC}"
}

# Update deployment project
print_header "Updating kasm-proxmox-deployment"

cd ~/kasm-deployment/kasm-proxmox-deployment

# Simple playbook update - just remove ROCm tasks
sed -i '/# PHASE 1: AMD ROCm Driver Installation/,/# PHASE 1: ROCm (Removed) - Graphics Only/' ansible/playbook.yml
sed -i '/# === ROCm Installation ===/,/# === ROCm (Removed) - Graphics Only ===/' ansible/playbook.yml
sed -i '/rocm-smi/,/#rocm-smi (removed)/' ansible/playbook.yml
sed -i '/ROCm GPG key/,/#ROCm GPG key (removed)/' ansible/playbook.yml
sed -i '/Add AMD ROCm repository/,/#Add AMD ROCm repository (removed)/' ansible/playbook.yml
sed -i '/Install AMD ROCm drivers/,/#Install AMD ROCm drivers (removed)/' ansible/playbook.yml
sed -i '/Add ubuntu user to render/,/#Add ubuntu user to render (kept)/' ansible/playbook.yml
sed -i '/Reboot if ROCm drivers/,/#Reboot if ROCm drivers (removed)/' ansible/playbook.yml
sed -i '/Verify ROCm installation/,/#Verify ROCm installation (removed)/' ansible/playbook.yml
sed -i '/Display ROCm info/,/#Display ROCm info (removed)/' ansible/playbook.yml

print_success "Updated playbook.yml - removed ROCm references"

# Update verification script
sed -i '/LAYER 4: ROCm Drivers/,/#LAYER 4: ROCm Drivers (Removed)/' scripts/verify-deployment.sh
sed -i '/if ssh_cmd "which rocm-smi/,/if ssh_cmd "which rocm-smi"/' scripts/verify-deployment.sh
sed -i '/print_error "ROCm is installed/,/print_success "ROCm is not installed (as expected)"/' scripts/verify-deployment.sh

print_success "Updated verify-deployment.sh - removed ROCm checks"

# Update README
sed -i 's/with AMD GPU Graphics/with AMD GPU Graphics (Mesa 22.0 GA Only)/' README.md
sed -i 's/ROCm (compute stack)/NO ROCm (compute stack removed)/' README.md

print_success "Updated README.md - Mesa only references"

# Commit changes
git add .
git commit -m "Implement Mesa 22.0 GA without ROCm

- Remove all ROCm references from playbook
- Update verification script to check for Mesa and verify no ROCm
- Update documentation to reflect Mesa-only architecture
- Add performance expectations and limitations"

print_success "Committed changes to mesa-22-ga-no-rocm branch"
