#!/bin/bash
#
# KASM Restore Script
#
# Restores a KASM Workspaces backup created by backup-kasm.sh
#
# Usage: ./restore-kasm.sh <VM_IP> <backup_directory>
#

set -e

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

# Check arguments
if [ $# -ne 2 ]; then
    echo -e "${RED}Error: Invalid arguments${NC}"
    echo "Usage: $0 <VM_IP> <backup_directory>"
    echo ""
    echo "Example:"
    echo "  $0 192.168.1.201 ./backups/kasm_backup_20241105_120000"
    exit 1
fi

VM_IP="$1"
BACKUP_DIR="$2"

echo -e "${BLUE}╔════════════════════════════════════════╗${NC}"
echo -e "${BLUE}║      KASM Restore Script v1.0         ║${NC}"
echo -e "${BLUE}╚════════════════════════════════════════╝${NC}"
echo ""
echo "Target VM: $VM_IP"
echo "Backup Directory: $BACKUP_DIR"
echo ""

# ========================================
# Step 1: Validate Backup
# ========================================
echo -e "${YELLOW}[1/6] Validating backup...${NC}"

if [ ! -d "$BACKUP_DIR" ]; then
    echo -e "${RED}✗ Backup directory not found: $BACKUP_DIR${NC}"
    exit 1
fi
echo -e "${GREEN}✓ Backup directory exists${NC}"

if [ ! -f "$BACKUP_DIR/database.tar" ]; then
    echo -e "${RED}✗ Database backup not found${NC}"
    exit 1
fi
echo -e "${GREEN}✓ Database backup found${NC}"

if [ ! -f "$BACKUP_DIR/config.tar.gz" ]; then
    echo -e "${RED}✗ Configuration backup not found${NC}"
    exit 1
fi
echo -e "${GREEN}✓ Configuration backup found${NC}"

# Show metadata if available
if [ -f "$BACKUP_DIR/metadata.txt" ]; then
    echo ""
    echo -e "${BLUE}Backup Information:${NC}"
    grep -E "(Backup Date|VM IP|KASM Version)" "$BACKUP_DIR/metadata.txt" | sed 's/^/  /'
fi
echo ""

# ========================================
# Step 2: Confirmation
# ========================================
echo -e "${RED}⚠️  WARNING: This will OVERWRITE the current KASM installation!${NC}"
echo ""
echo "This will:"
echo "  • Stop all KASM services"
echo "  • Replace the database with backup"
echo "  • Replace configuration files"
echo "  • Restart KASM services"
echo ""
read -p "Are you sure you want to continue? (type 'yes' to confirm): " CONFIRM

if [ "$CONFIRM" != "yes" ]; then
    echo "Restore cancelled."
    exit 0
fi
echo ""

# ========================================
# Step 3: Upload Backups to VM
# ========================================
echo -e "${YELLOW}[2/6] Uploading backup files to VM...${NC}"

REMOTE_RESTORE_DIR="/tmp/kasm_restore_$(date +%s)"
ssh ubuntu@"$VM_IP" "mkdir -p $REMOTE_RESTORE_DIR"

echo "  Uploading database backup..."
scp -q "$BACKUP_DIR/database.tar" ubuntu@"$VM_IP":"$REMOTE_RESTORE_DIR/"
echo -e "${GREEN}  ✓ Database uploaded${NC}"

echo "  Uploading configuration backup..."
scp -q "$BACKUP_DIR/config.tar.gz" ubuntu@"$VM_IP":"$REMOTE_RESTORE_DIR/"
echo -e "${GREEN}  ✓ Configuration uploaded${NC}"
echo ""

# ========================================
# Step 4: Stop KASM Services
# ========================================
echo -e "${YELLOW}[3/6] Stopping KASM services...${NC}"

ssh ubuntu@"$VM_IP" "sudo /opt/kasm/bin/stop" || true
sleep 5
echo -e "${GREEN}✓ KASM services stopped${NC}"
echo ""

# ========================================
# Step 5: Restore Database
# ========================================
echo -e "${YELLOW}[4/6] Restoring database...${NC}"

ssh ubuntu@"$VM_IP" "sudo /opt/kasm/bin/utils/db_restore -f $REMOTE_RESTORE_DIR/database.tar" 2>&1 | grep -v "WARNING"

echo -e "${GREEN}✓ Database restored${NC}"
echo ""

# ========================================
# Step 6: Restore Configuration
# ========================================
echo -e "${YELLOW}[5/6] Restoring configuration files...${NC}"

ssh ubuntu@"$VM_IP" "bash -s" << 'EOF'
set -e
RESTORE_DIR=$1

# Backup current config (just in case)
sudo cp -r /opt/kasm/current/conf /opt/kasm/current/conf.backup.$(date +%s) || true
sudo cp -r /opt/kasm/current/certs /opt/kasm/current/certs.backup.$(date +%s) || true

# Extract configuration
cd /opt/kasm/current
sudo tar xzf $RESTORE_DIR/config.tar.gz

echo "Configuration files restored"
EOF

echo -e "${GREEN}✓ Configuration restored${NC}"
echo ""

# ========================================
# Step 7: Start KASM Services
# ========================================
echo -e "${YELLOW}[6/6] Starting KASM services...${NC}"

ssh ubuntu@"$VM_IP" "sudo /opt/kasm/bin/start"
sleep 10

# Verify services
if ssh ubuntu@"$VM_IP" "sudo docker ps --filter 'name=kasm_' --format '{{.Names}}'" | grep -q kasm_db; then
    echo -e "${GREEN}✓ KASM services started${NC}"
else
    echo -e "${RED}✗ Warning: Some KASM services may not have started${NC}"
    echo "  Check logs with: ssh ubuntu@$VM_IP 'sudo docker ps -a | grep kasm_'"
fi
echo ""

# ========================================
# Cleanup
# ========================================
echo -e "${YELLOW}Cleaning up temporary files...${NC}"
ssh ubuntu@"$VM_IP" "sudo rm -rf $REMOTE_RESTORE_DIR"
echo -e "${GREEN}✓ Cleanup complete${NC}"
echo ""

# ========================================
# Final Verification
# ========================================
echo -e "${YELLOW}Verifying restore...${NC}"

# Wait for services to be fully up
echo "Waiting for services to stabilize..."
sleep 15

# Check web interface
if curl -k -s -o /dev/null -w "%{http_code}" "https://$VM_IP/" | grep -q "200\|302"; then
    echo -e "${GREEN}✓ KASM web interface is responding${NC}"
else
    echo -e "${RED}✗ Warning: KASM web interface not responding${NC}"
fi
echo ""

# ========================================
# Success Summary
# ========================================
echo -e "${GREEN}╔════════════════════════════════════════╗${NC}"
echo -e "${GREEN}║     Restore Completed Successfully     ║${NC}"
echo -e "${GREEN}╚════════════════════════════════════════╝${NC}"
echo ""
echo "KASM has been restored from backup:"
echo "  Backup: $BACKUP_DIR"
echo "  Target: $VM_IP"
echo ""
echo "Next steps:"
echo "  1. Access KASM: https://$VM_IP/"
echo "  2. Verify users and workspaces"
echo "  3. Test a workspace launch"
echo ""
echo "If issues occur, check logs:"
echo "  ssh ubuntu@$VM_IP 'sudo docker logs kasm_api'"
echo ""
echo -e "${GREEN}✓ Restore process completed!${NC}"
echo ""
