#!/bin/bash
#
# Multi-Layer KASM Deployment Validation Script
#
# This script validates the complete deployment stack:
# 1. Proxmox VM configuration
# 2. VM OS-level GPU recognition
# 3. ROCm driver functionality
# 4. KASM service status
#
# Usage: ./verify-deployment.sh <VM_IP>
#

set -e

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

if [ $# -ne 1 ]; then
    echo -e "${RED}Usage: $0 <VM_IP>${NC}"
    echo "Example: $0 192.168.1.201"
    exit 1
fi

VM_IP="$1"
FAILED=0

echo -e "${BLUE}╔════════════════════════════════════════╗${NC}"
echo -e "${BLUE}║  KASM Deployment Validation Report    ║${NC}"
echo -e "${BLUE}╔════════════════════════════════════════╗${NC}"
echo ""

# ========================================
# Layer 1: SSH Connectivity
# ========================================
echo -e "${YELLOW}[Layer 1] SSH Connectivity${NC}"
echo "Testing connection to $VM_IP..."

if ssh -o ConnectTimeout=5 -o BatchMode=yes ubuntu@"$VM_IP" "echo 'Connected'" &>/dev/null; then
    echo -e "${GREEN}✓ SSH connection successful${NC}"
else
    echo -e "${RED}✗ SSH connection failed${NC}"
    echo "  Cannot proceed with further checks"
    exit 1
fi
echo ""

# ========================================
# Layer 2: VM Configuration (on VM)
# ========================================
echo -e "${YELLOW}[Layer 2] VM GPU Recognition${NC}"
echo "Checking for PCI GPU devices..."

GPU_CHECK=$(ssh ubuntu@"$VM_IP" "lspci | grep -iE 'vga|3d|display'" 2>/dev/null || echo "")
if [ -n "$GPU_CHECK" ]; then
    echo -e "${GREEN}✓ GPU device(s) found:${NC}"
    echo "$GPU_CHECK" | sed 's/^/  /'
else
    echo -e "${RED}✗ No GPU devices found${NC}"
    echo "  Check Proxmox hostpci configuration"
    FAILED=1
fi
echo ""

echo "Checking for DRI devices..."
DRI_CHECK=$(ssh ubuntu@"$VM_IP" "ls -la /dev/dri/ 2>/dev/null" || echo "")
if [ -n "$DRI_CHECK" ]; then
    echo -e "${GREEN}✓ DRI devices found:${NC}"
    echo "$DRI_CHECK" | sed 's/^/  /'
else
    echo -e "${RED}✗ No DRI devices found in /dev/dri/${NC}"
    echo "  GPU passthrough may not be configured"
    FAILED=1
fi
echo ""

# ========================================
# Layer 3: ROCm Driver Status
# ========================================
echo -e "${YELLOW}[Layer 3] ROCm Driver Status${NC}"
echo "Checking ROCm installation..."

if ssh ubuntu@"$VM_IP" "which rocm-smi" &>/dev/null; then
    echo -e "${GREEN}✓ rocm-smi found${NC}"
    
    echo "Running rocm-smi..."
    ROCM_OUTPUT=$(ssh ubuntu@"$VM_IP" "rocm-smi" 2>&1 || echo "FAILED")
    
    if echo "$ROCM_OUTPUT" | grep -qi "GPU"; then
        echo -e "${GREEN}✓ ROCm recognizes GPU:${NC}"
        echo "$ROCM_OUTPUT" | sed 's/^/  /'
    else
        echo -e "${RED}✗ rocm-smi output unexpected:${NC}"
        echo "$ROCM_OUTPUT" | sed 's/^/  /'
        FAILED=1
    fi
else
    echo -e "${RED}✗ rocm-smi not found${NC}"
    echo "  Install ROCm drivers: apt install rocm-dkms rocm-smi"
    FAILED=1
fi
echo ""

# ========================================
# Layer 4: KASM Services
# ========================================
echo -e "${YELLOW}[Layer 4] KASM Service Status${NC}"
echo "Checking KASM installation..."

if ssh ubuntu@"$VM_IP" "sudo test -d /opt/kasm" 2>/dev/null; then
    echo -e "${GREEN}✓ KASM installed at /opt/kasm${NC}"
else
    echo -e "${RED}✗ KASM not found${NC}"
    FAILED=1
fi

echo "Checking Docker containers..."
KASM_CONTAINERS=$(ssh ubuntu@"$VM_IP" "sudo docker ps --filter 'name=kasm_' --format '{{.Names}}\t{{.Status}}'" 2>/dev/null || echo "")

if [ -n "$KASM_CONTAINERS" ]; then
    CONTAINER_COUNT=$(echo "$KASM_CONTAINERS" | wc -l)
    echo -e "${GREEN}✓ $CONTAINER_COUNT KASM containers running:${NC}"
    echo "$KASM_CONTAINERS" | sed 's/^/  /'
    
    # Check for essential containers
    for CONTAINER in kasm_db kasm_api kasm_manager kasm_proxy; do
        if echo "$KASM_CONTAINERS" | grep -q "$CONTAINER"; then
            echo -e "  ${GREEN}✓ $CONTAINER${NC}"
        else
            echo -e "  ${RED}✗ $CONTAINER (missing)${NC}"
            FAILED=1
        fi
    done
else
    echo -e "${RED}✗ No KASM containers running${NC}"
    echo "  Start KASM: sudo /opt/kasm/bin/start"
    FAILED=1
fi
echo ""

echo "Checking KASM web interface..."
if curl -k -s -o /dev/null -w "%{http_code}" "https://$VM_IP/" | grep -q "200\|302"; then
    echo -e "${GREEN}✓ KASM web interface is responding${NC}"
    echo "  URL: https://$VM_IP/"
else
    echo -e "${RED}✗ KASM web interface not responding${NC}"
    FAILED=1
fi
echo ""

# ========================================
# Layer 5: GPU Configuration Check
# ========================================
echo -e "${YELLOW}[Layer 5] KASM GPU Configuration${NC}"
echo "Note: GPU must be configured per-workspace in KASM UI"
echo ""
echo "To enable GPU in a workspace:"
echo "  1. Log in to KASM at https://$VM_IP/"
echo "  2. Navigate to: Workspaces > Edit workspace"
echo "  3. Scroll to 'Docker Run Config Override'"
echo "  4. Add JSON: {\"devices\": [\"/dev/dri:/dev/dri\"]}"
echo "  5. Save and launch the workspace"
echo "  6. Test with: glxinfo | grep 'OpenGL renderer'"
echo ""

# ========================================
# Final Summary
# ========================================
echo -e "${BLUE}╔════════════════════════════════════════╗${NC}"
if [ $FAILED -eq 0 ]; then
    echo -e "${GREEN}║  ✓ ALL CHECKS PASSED                  ║${NC}"
    echo -e "${BLUE}╚════════════════════════════════════════╝${NC}"
    echo ""
    echo -e "${GREEN}Deployment is healthy!${NC}"
    echo "Access KASM: https://$VM_IP/"
    exit 0
else
    echo -e "${RED}║  ✗ SOME CHECKS FAILED                 ║${NC}"
    echo -e "${BLUE}╚════════════════════════════════════════╝${NC}"
    echo ""
    echo -e "${RED}Review the failures above and fix before using KASM.${NC}"
    exit 1
fi
