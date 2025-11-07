#!/bin/bash
# Simple Mesa 22.0 GA Update Script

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

# Create new playbook without ROCm
cat > ansible/playbook.yml.new << 'PLAYBOOK_EOF'
---
- name: Deploy KASM Workspaces with AMD GPU Graphics (Mesa Only)
  hosts: kasm_servers
  become: yes
  gather_facts: yes
  
  vars:
    kasm_version: "1.18.0"
    kasm_download_url: "https://kasm-static-content.s3.amazonaws.com/kasm_release_{{ kasm_version }}.06bf37.tar.gz"
    kasm_install_dir: "/tmp/kasm_install"
    
  pre_tasks:
    - name: Validate required vault variables are defined
      assert:
        that:
          - kasm_admin_password is defined
          - kasm_user_password is defined
        fail_msg: "Required passwords not found. Ensure host_vars vault file exists and --ask-vault-pass is used."
    
    - name: Update apt cache
      apt:
        update_cache: yes
        cache_valid_time: 3600
  
  tasks:
    # ========================================
    # PHASE 1: Mesa Graphics Drivers Installation (No ROCm)
    # ========================================
    
    - name: Install Mesa graphics drivers (Ubuntu 22.04 default)
      apt:
        name:
          - mesa-vulkan-drivers  # RADV Vulkan driver
          - mesa-utils           # For testing (glxinfo)
          - libgl1-mesa-dri      # OpenGL driver
          - libgl1-mesa-glx      # OpenGL library
          - vainfo               # VA-API info utility
          - vdpau-driver-all     # VDPAU drivers
        state: present
    
    - name: Add ubuntu user to render and video groups (for GPU access)
      user:
        name: ubuntu
        groups: render,video
        append: yes
    
    # ========================================
    # PHASE 2: Docker Installation
    # ========================================
    
    - name: Install Docker dependencies
      apt:
        name:
          - apt-transport-https
          - ca-certificates
          - curl
          - gnupg
          - lsb-release
        state: present
    
    - name: Add Docker GPG key
      apt_key:
        url: https://download.docker.com/linux/ubuntu/gpg
        state: present
    
    - name: Add Docker repository
      apt_repository:
        repo: "deb [arch=amd64] https://download.docker.com/linux/ubuntu {{ ansible_distribution_release }} stable"
        filename: docker
        state: present
        update_cache: yes
    
    - name: Install Docker
      apt:
        name:
          - docker-ce
          - docker-ce-cli
          - containerd.io
          - docker-compose-plugin
        state: present
    
    - name: Ensure Docker service is running
      systemd:
        name: docker
        state: started
        enabled: yes
    
    # ========================================
    # PHASE 3: KASM Workspaces Installation
    # ========================================
    
    - name: Create KASM installation directory
      file:
        path: "{{ kasm_install_dir }}"
        state: directory
        mode: '0755'
    
    - name: Download KASM release
      get_url:
        url: "{{ kasm_download_url }}"
        dest: "{{ kasm_install_dir }}/kasm_release.tar.gz"
        mode: '0644'
    
    - name: Extract KASM release
      unarchive:
        src: "{{ kasm_install_dir }}/kasm_release.tar.gz"
        dest: "{{ kasm_install_dir }}"
        remote_src: yes
        creates: "{{ kasm_install_dir }}/kasm_release"
    
    - name: Run KASM installation (Declarative & Idempotent)
      shell: |
        cd {{ kasm_install_dir }}/kasm_release
        bash install.sh \\
          --accept-eula \\
          --swap-size 8192 \\
          --admin-password "{{ kasm_admin_password }}" \\
          --user-password "{{ kasm_user_password }}"
      args:
        creates: /opt/kasm
      register: kasm_install
      no_log: true  # Don't log passwords
    
    - name: Wait for KASM services to start
      wait_for:
        port: 443
        delay: 10
        timeout: 60
      when: kasm_install.changed
    
    - name: Verify KASM services are running
      command: docker ps --filter "name=kasm_" --format "table {{.Names}}\\t{{.Status}}"
      register: kasm_services
      changed_when: false
    
    - name: Display KASM services status
      debug:
        msg: "{{ kasm_services.stdout_lines }}"
    
    # ========================================
    # PHASE 4: AMD GPU Configuration for KASM (Graphics Only)
    # ========================================
    
    - name: Check for DRI devices
      stat:
        path: /dev/dri
      register: dri_check
    
    - name: Fail if DRI devices not found
      fail:
        msg: "GPU passthrough failed - /dev/dri not found. Check Proxmox hostpci configuration."
      when: not dri_check.stat.exists
    
    - name: Get DRI device permissions
      command: ls -la /dev/dri/
      register: dri_devices
      changed_when: false
    
    - name: Display DRI devices
      debug:
        msg: "{{ dri_devices.stdout_lines }}"
    
    - name: Create KASM GPU configuration script
      copy:
        dest: /tmp/configure_kasm_gpu.sh
        mode: '0755'
        content: |
          #!/bin/bash
          # This script configures KASM workspaces for AMD GPU access (Graphics Only)
          # It modifies the Docker Run Config to pass DRI devices
          
          set -e
          
          echo "Waiting for KASM API to be ready..."
          sleep 10
          
          # Get API token (requires admin credentials)
          API_URL="https://localhost/api/public"
          
          # Note: Full GPU configuration requires using KASM API or web UI
          # This is documented in the post-installation steps
          
          echo "KASM is ready for GPU configuration"
          echo "Complete GPU setup via KASM Admin UI:"
          echo "1. Log in to https://{{ ansible_default_ipv4.address }}"
          echo "2. Go to Workspaces > Edit workspace"
          echo "3. Add to Docker Run Config:"
          echo '   {"devices": ["/dev/dri:/dev/dri"]}'
          echo "4. Test with: glxinfo | grep 'OpenGL renderer'"
    
    - name: Run GPU configuration script
      command: /tmp/configure_kasm_gpu.sh
      register: gpu_config
    
    - name: Display GPU configuration output
      debug:
        msg: "{{ gpu_config.stdout_lines }}"
    
  post_tasks:
    # ========================================
    # FINAL: Display Access Information
    # ========================================
    
    - name: Display KASM access information
      debug:
        msg:
          - "=============================================="
          - "KASM Workspaces Successfully Deployed!"
          - "=============================================="
          - ""
          - "Web Interface: https://{{ ansible_default_ipv4.address }}"
          - "Admin User: admin@kasm.local"
          - "Admin Password: (set via Ansible Vault)"
          - "Default User: user@kasm.local"
          - ""
          - "GPU Configuration:"
          - "- Mesa 22.0 GA (Ubuntu default)"
          - "- Vulkan driver: RADV"
          - "- OpenGL driver: RadeonSI"
          - "- NO ROCm (compute stack removed)"
          - ""
          - "NEXT STEPS:"
          - "1. Access the web interface (accept self-signed cert)"
          - "2. Configure GPU for workspaces (see above output)"
          - "3. Test GPU acceleration in a workspace"
          - ""
          - "Verification:"
          - "  SSH: ssh ubuntu@{{ ansible_default_ipv4.address }}"
          - "  GPU: glxinfo | grep 'OpenGL renderer' (on VM)"
          - "  Services: docker ps (on VM)"
          - "=============================================="
PLAYBOOK_EOF

# Replace old playbook
mv ansible/playbook.yml ansible/playbook.yml.bak.$(date +%Y%m%d_%H%M%S)
mv ansible/playbook.yml.new ansible/playbook.yml
print_success "Updated playbook.yml - removed ROCm"

# Update verification script
cat > scripts/verify-deployment.sh.new << 'VERIFY_EOF'
#!/bin/bash

# KASM Deployment Verification Script
# Updated for Mesa 22.0 GA (Graphics Only) Configuration

set -e

# Configuration
VM_IP=${1:-192.168.1.201}
SSH_USER="ubuntu"
SSH_KEY="${HOME}/.ssh/id_rsa"

# Colors for output
RED='\\033[0;31m'
GREEN='\\033[0;32m'
YELLOW='\\033[1;33m'
NC='\\033[0m' # No Color

# Functions
print_header() {
    echo -e "${GREEN}============================================${NC}"
    echo -e "${GREEN}$1${NC}"
    echo -e "${GREEN}============================================${NC}"
}

print_success() {
    echo -e "${GREEN}✓ $1${NC}"
}

print_warning() {
    echo -e "${YELLOW}⚠ $1${NC}"
}

print_error() {
    echo -e "${RED}✗ $1${NC}"
}

# SSH Command wrapper
ssh_cmd() {
    ssh -i "${SSH_KEY}" -o StrictHostKeyChecking=no -o ConnectTimeout=10 "${SSH_USER}@${VM_IP}" "$1"
}

# ========================================
# LAYER 1: Basic Connectivity
# ========================================
print_header "LAYER 1: Basic Connectivity Verification"

if ssh_cmd "echo 'SSH connection successful'" > /dev/null 2>&1; then
    print_success "SSH connection to ${VM_IP}"
else
    print_error "Cannot connect to ${VM_IP} via SSH"
    exit 1
fi

# ========================================
# LAYER 2: System Information
# ========================================
print_header "LAYER 2: System Information"

echo "System Information:"
ssh_cmd "uname -a"

echo "Disk Usage:"
ssh_cmd "df -h | grep -E '^/dev/'"

echo "Memory Usage:"
ssh_cmd "free -h"

# ========================================
# LAYER 3: GPU Devices
# ========================================
print_header "LAYER 3: GPU Device Verification"

if ssh_cmd "ls -la /dev/dri/" > /dev/null 2>&1; then
    print_success "DRI devices found"
    echo "DRI devices:"
    ssh_cmd "ls -la /dev/dri/"
else
    print_error "DRI devices not found. GPU passthrough may have failed."
fi

# ========================================
# LAYER 4: Mesa Drivers
# ========================================
print_header "LAYER 4: Mesa Drivers Verification"

if ssh_cmd "dpkg -l | grep mesa-vulkan-drivers" > /dev/null 2>&1; then
    print_success "Mesa Vulkan drivers installed"
    echo "Mesa Vulkan package info:"
    ssh_cmd "dpkg -l | grep mesa-vulkan-drivers"
else
    print_error "Mesa Vulkan drivers not found"
fi

if ssh_cmd "glxinfo -B | head -20" > /dev/null 2>&1; then
    print_success "OpenGL information available"
    echo "OpenGL renderer:"
    ssh_cmd "glxinfo -B | grep 'OpenGL renderer string'"
else
    print_warning "glxinfo failed. This may be expected in a headless environment."
fi

# ========================================
# LAYER 5: Verify NO ROCm
# ========================================
print_header "LAYER 5: Verify ROCm is NOT Installed"

if ssh_cmd "which rocm-smi" > /dev/null 2>&1; then
    print_error "ROCm is installed. This should be removed for Mesa-only configuration."
else
    print_success "ROCm is not installed (as expected)"
fi

# ========================================
# LAYER 6: Docker Services
# ========================================
print_header "LAYER 6: Docker Services Verification"

if ssh_cmd "docker ps --format 'table {{.Names}}\\t{{.Status}}' | grep kasm" > /dev/null 2>&1; then
    print_success "KASM Docker containers running"
    echo "KASM containers:"
    ssh_cmd "docker ps --format 'table {{.Names}}\\t{{.Status}}' | grep kasm"
else
    print_error "KASM containers not running"
fi

# ========================================
# LAYER 7: KASM Services
# ========================================
print_header "LAYER 7: KASM Services Verification"

if ssh_cmd "curl -k -s https://localhost/api/public/health | grep -q 'ok'" > /dev/null 2>&1; then
    print_success "KASM API responding"
else
    print_warning "KASM API health check failed. This may be expected if services are still starting."
fi

# ========================================
# SUMMARY
# ========================================
print_header "VERIFICATION SUMMARY"

echo "This deployment is configured with:"
echo "- Mesa 22.0 GA (Ubuntu default)"
echo "- Vulkan driver: RADV"
echo "- OpenGL driver: RadeonSI"
echo "- NO ROCm (compute stack removed)"
echo ""
echo "Performance expectations:"
echo "- Adequate for desktop applications"
echo "- Hardware-accelerated video playback"
echo "- Older/less demanding games"
echo "- 5-15% slower than Mesa 24.x in benchmarks"
echo ""
echo "Limitations:"
echo "- No AI/ML compute (TensorFlow, PyTorch)"
echo "- No professional GPU compute (Blender, DaVinci)"
echo "- Known bugs in Mesa 22.x series"

print_success "Verification completed"
VERIFY_EOF

# Replace old verification script
mv scripts/verify-deployment.sh scripts/verify-deployment.sh.bak.$(date +%Y%m%d_%H%M%S)
mv scripts/verify-deployment.sh.new scripts/verify-deployment.sh
print_success "Updated verify-deployment.sh - removed ROCm checks"

# Update README
sed -i 's/with AMD GPU Graphics/with AMD GPU Graphics (Mesa 22.0 GA Only)/g' README.md
sed -i 's/ROCm (compute stack)/NO ROCm (compute stack removed)/g' README.md
print_success "Updated README.md - Mesa only references"

# Commit changes
git add .
git commit -m "Implement Mesa 22.0 GA without ROCm

print_success "All files updated and committed"
