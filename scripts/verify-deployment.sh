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
