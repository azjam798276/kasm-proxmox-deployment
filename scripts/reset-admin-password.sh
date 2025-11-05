#!/bin/bash
#
# Emergency KASM Admin Password Reset Script
# 
# Usage: ./reset-admin-password.sh <VM_IP> <NEW_PASSWORD>
#
# This script directly modifies the KASM database to reset the admin password.
# Use only when normal access is lost.
#

set -e

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# Check arguments
if [ $# -ne 2 ]; then
    echo -e "${RED}Error: Invalid arguments${NC}"
    echo "Usage: $0 <VM_IP> <NEW_PASSWORD>"
    echo "Example: $0 192.168.1.201 'NewSecurePassword123!'"
    exit 1
fi

VM_IP="$1"
NEW_PASSWORD="$2"

echo -e "${YELLOW}========================================${NC}"
echo -e "${YELLOW}KASM Emergency Password Reset${NC}"
echo -e "${YELLOW}========================================${NC}"
echo ""
echo "Target VM: $VM_IP"
echo "New Password: ********"
echo ""

# Test SSH connectivity
echo -e "${YELLOW}[1/5]${NC} Testing SSH connection..."
if ! ssh -o ConnectTimeout=5 -o BatchMode=yes ubuntu@"$VM_IP" "echo 'SSH OK'" &>/dev/null; then
    echo -e "${RED}Error: Cannot connect to VM via SSH${NC}"
    echo "Ensure:"
    echo "  - VM is running"
    echo "  - SSH key is configured"
    echo "  - IP address is correct"
    exit 1
fi
echo -e "${GREEN}✓ SSH connection successful${NC}"

# Check if KASM is installed
echo -e "${YELLOW}[2/5]${NC} Checking KASM installation..."
if ! ssh ubuntu@"$VM_IP" "sudo test -d /opt/kasm" 2>/dev/null; then
    echo -e "${RED}Error: KASM not found at /opt/kasm${NC}"
    exit 1
fi
echo -e "${GREEN}✓ KASM installation found${NC}"

# Check if database container is running
echo -e "${YELLOW}[3/5]${NC} Checking database container..."
if ! ssh ubuntu@"$VM_IP" "sudo docker ps --filter 'name=kasm_db' --format '{{.Names}}'" 2>/dev/null | grep -q kasm_db; then
    echo -e "${RED}Error: kasm_db container not running${NC}"
    echo "Start KASM services: sudo /opt/kasm/bin/start"
    exit 1
fi
echo -e "${GREEN}✓ Database container is running${NC}"

# Enable pgcrypto extension
echo -e "${YELLOW}[4/5]${NC} Enabling PostgreSQL crypto extension..."
ssh ubuntu@"$VM_IP" "sudo docker exec kasm_db psql -U kasmapp -d kasm -c 'CREATE EXTENSION IF NOT EXISTS pgcrypto;'" &>/dev/null
echo -e "${GREEN}✓ Crypto extension enabled${NC}"

# Reset the password
echo -e "${YELLOW}[5/5]${NC} Resetting admin password..."
RESET_RESULT=$(ssh ubuntu@"$VM_IP" "sudo docker exec kasm_db psql -U kasmapp -d kasm -c \"UPDATE users SET pw_hash = crypt('$NEW_PASSWORD', gen_salt('bf')) WHERE username = 'admin@kasm.local';\"" 2>&1)

if echo "$RESET_RESULT" | grep -q "UPDATE 1"; then
    echo -e "${GREEN}✓ Password reset successful!${NC}"
    echo ""
    echo -e "${GREEN}========================================${NC}"
    echo -e "${GREEN}Password Reset Complete${NC}"
    echo -e "${GREEN}========================================${NC}"
    echo ""
    echo "You can now log in with:"
    echo "  URL: https://$VM_IP/"
    echo "  Username: admin@kasm.local"
    echo "  Password: (the new password you specified)"
    echo ""
else
    echo -e "${RED}Error: Password reset failed${NC}"
    echo "Database output: $RESET_RESULT"
    exit 1
fi

# Verify the change
echo "Verifying password hash..."
VERIFY=$(ssh ubuntu@"$VM_IP" "sudo docker exec kasm_db psql -U kasmapp -d kasm -c \"SELECT username, LENGTH(pw_hash) as hash_len FROM users WHERE username = 'admin@kasm.local';\"" 2>&1)

if echo "$VERIFY" | grep -q "admin@kasm.local"; then
    echo -e "${GREEN}✓ Password hash verified${NC}"
else
    echo -e "${YELLOW}Warning: Could not verify password hash${NC}"
fi

echo ""
echo -e "${YELLOW}Important:${NC}"
echo "- Update your Ansible vault file with the new password"
echo "- Consider rotating other credentials for security"
echo ""
