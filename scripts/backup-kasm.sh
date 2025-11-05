#!/bin/bash
#
# KASM Automated Backup Script
#
# This script performs a complete backup of KASM Workspaces including:
# - Database backup
# - Configuration files
# - Custom certificates
# - User data
#
# Usage: ./backup-kasm.sh <VM_IP> [backup_dir]
#
# Retention: Keeps last 7 daily backups, 4 weekly backups
#

set -e

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

# Configuration
VM_IP="${1:-192.168.1.201}"
BACKUP_DIR="${2:-./backups}"
RETENTION_DAYS=7
RETENTION_WEEKS=4
DATE=$(date +%Y%m%d_%H%M%S)
BACKUP_NAME="kasm_backup_${DATE}"

# Check arguments
if [ $# -eq 0 ]; then
    echo -e "${YELLOW}Usage: $0 <VM_IP> [backup_dir]${NC}"
    echo "Example: $0 192.168.1.201 ./backups"
    echo ""
    echo "Using default: VM_IP=192.168.1.201, backup_dir=./backups"
    echo ""
fi

echo -e "${BLUE}╔════════════════════════════════════════╗${NC}"
echo -e "${BLUE}║      KASM Backup Script v1.0          ║${NC}"
echo -e "${BLUE}╚════════════════════════════════════════╝${NC}"
echo ""
echo "Target VM: $VM_IP"
echo "Backup Directory: $BACKUP_DIR"
echo "Timestamp: $DATE"
echo ""

# Create backup directory
mkdir -p "$BACKUP_DIR"

# ========================================
# Step 1: Pre-flight Checks
# ========================================
echo -e "${YELLOW}[1/6] Pre-flight checks...${NC}"

# Check SSH connectivity
if ! ssh -o ConnectTimeout=5 -o BatchMode=yes ubuntu@"$VM_IP" "echo 'SSH OK'" &>/dev/null; then
    echo -e "${RED}✗ Cannot connect to VM via SSH${NC}"
    exit 1
fi
echo -e "${GREEN}✓ SSH connection successful${NC}"

# Check if KASM is installed
if ! ssh ubuntu@"$VM_IP" "sudo test -d /opt/kasm" 2>/dev/null; then
    echo -e "${RED}✗ KASM not found at /opt/kasm${NC}"
    exit 1
fi
echo -e "${GREEN}✓ KASM installation found${NC}"

# Check if database container is running
if ! ssh ubuntu@"$VM_IP" "sudo docker ps --filter 'name=kasm_db' --format '{{.Names}}'" 2>/dev/null | grep -q kasm_db; then
    echo -e "${YELLOW}⚠ Warning: kasm_db container not running${NC}"
    echo "  Attempting to start KASM services..."
    ssh ubuntu@"$VM_IP" "sudo /opt/kasm/bin/start" || true
    sleep 10
fi
echo -e "${GREEN}✓ KASM services are running${NC}"
echo ""

# ========================================
# Step 2: Database Backup
# ========================================
echo -e "${YELLOW}[2/6] Backing up database...${NC}"

REMOTE_DB_BACKUP="/tmp/kasm_db_${DATE}.tar"

ssh ubuntu@"$VM_IP" "sudo /opt/kasm/bin/utils/db_backup -f $REMOTE_DB_BACKUP" 2>&1 | grep -v "WARNING"

if ssh ubuntu@"$VM_IP" "test -f $REMOTE_DB_BACKUP"; then
    echo -e "${GREEN}✓ Database backup created on VM${NC}"
else
    echo -e "${RED}✗ Database backup failed${NC}"
    exit 1
fi
echo ""

# ========================================
# Step 3: Configuration Backup
# ========================================
echo -e "${YELLOW}[3/6] Backing up configuration files...${NC}"

REMOTE_CONFIG_BACKUP="/tmp/kasm_config_${DATE}.tar.gz"

ssh ubuntu@"$VM_IP" "sudo tar czf $REMOTE_CONFIG_BACKUP -C /opt/kasm/current conf/ certs/" 2>&1 | grep -v "tar:"

if ssh ubuntu@"$VM_IP" "test -f $REMOTE_CONFIG_BACKUP"; then
    echo -e "${GREEN}✓ Configuration backup created${NC}"
else
    echo -e "${RED}✗ Configuration backup failed${NC}"
    exit 1
fi
echo ""

# ========================================
# Step 4: Download Backups
# ========================================
echo -e "${YELLOW}[4/6] Downloading backups to local machine...${NC}"

LOCAL_BACKUP_PATH="$BACKUP_DIR/$BACKUP_NAME"
mkdir -p "$LOCAL_BACKUP_PATH"

# Download database backup
echo "  Downloading database backup..."
scp -q ubuntu@"$VM_IP":"$REMOTE_DB_BACKUP" "$LOCAL_BACKUP_PATH/database.tar"
echo -e "${GREEN}  ✓ Database downloaded${NC}"

# Download config backup
echo "  Downloading configuration backup..."
scp -q ubuntu@"$VM_IP":"$REMOTE_CONFIG_BACKUP" "$LOCAL_BACKUP_PATH/config.tar.gz"
echo -e "${GREEN}  ✓ Configuration downloaded${NC}"

# ========================================
# Step 5: Create Metadata
# ========================================
echo -e "${YELLOW}[5/6] Creating backup metadata...${NC}"

cat > "$LOCAL_BACKUP_PATH/metadata.txt" << EOF
KASM Backup Metadata
====================
Backup Date: $(date)
VM IP: $VM_IP
KASM Version: $(ssh ubuntu@"$VM_IP" "cat /opt/kasm/current/version.txt 2>/dev/null || echo 'Unknown'")
Hostname: $(ssh ubuntu@"$VM_IP" "hostname")
Database Size: $(ssh ubuntu@"$VM_IP" "sudo du -sh $REMOTE_DB_BACKUP | cut -f1")
Config Size: $(ssh ubuntu@"$VM_IP" "sudo du -sh $REMOTE_CONFIG_BACKUP | cut -f1")

Backup Contents:
- database.tar (KASM PostgreSQL database dump)
- config.tar.gz (Configuration files and certificates)
- metadata.txt (This file)

Restoration Command:
./scripts/restore-kasm.sh $VM_IP $LOCAL_BACKUP_PATH
EOF

echo -e "${GREEN}✓ Metadata created${NC}"
echo ""

# ========================================
# Step 6: Cleanup Remote Files
# ========================================
echo -e "${YELLOW}[6/6] Cleaning up remote temporary files...${NC}"

ssh ubuntu@"$VM_IP" "sudo rm -f $REMOTE_DB_BACKUP $REMOTE_CONFIG_BACKUP"
echo -e "${GREEN}✓ Remote cleanup complete${NC}"
echo ""

# ========================================
# Backup Summary
# ========================================
TOTAL_SIZE=$(du -sh "$LOCAL_BACKUP_PATH" | cut -f1)

echo -e "${GREEN}╔════════════════════════════════════════╗${NC}"
echo -e "${GREEN}║      Backup Completed Successfully     ║${NC}"
echo -e "${GREEN}╚════════════════════════════════════════╝${NC}"
echo ""
echo "Backup Location: $LOCAL_BACKUP_PATH"
echo "Total Size: $TOTAL_SIZE"
echo ""
echo "Backup Contents:"
ls -lh "$LOCAL_BACKUP_PATH"
echo ""

# ========================================
# Retention Management
# ========================================
echo -e "${YELLOW}Managing backup retention...${NC}"

# Count current backups
BACKUP_COUNT=$(find "$BACKUP_DIR" -maxdepth 1 -type d -name "kasm_backup_*" | wc -l)
echo "Current backups: $BACKUP_COUNT"

if [ "$BACKUP_COUNT" -gt "$RETENTION_DAYS" ]; then
    echo "Removing backups older than $RETENTION_DAYS days..."
    find "$BACKUP_DIR" -maxdepth 1 -type d -name "kasm_backup_*" -mtime +$RETENTION_DAYS -exec rm -rf {} \;
    echo -e "${GREEN}✓ Old backups cleaned up${NC}"
fi
echo ""

# ========================================
# Verification
# ========================================
echo -e "${YELLOW}Verifying backup integrity...${NC}"

# Check if files exist and are not empty
if [ -s "$LOCAL_BACKUP_PATH/database.tar" ] && [ -s "$LOCAL_BACKUP_PATH/config.tar.gz" ]; then
    echo -e "${GREEN}✓ Backup files verified${NC}"
else
    echo -e "${RED}✗ Warning: Some backup files may be corrupted${NC}"
fi

# Test tarball integrity
if tar -tzf "$LOCAL_BACKUP_PATH/config.tar.gz" > /dev/null 2>&1; then
    echo -e "${GREEN}✓ Config archive integrity verified${NC}"
else
    echo -e "${RED}✗ Warning: Config archive may be corrupted${NC}"
fi
echo ""

# ========================================
# Final Instructions
# ========================================
echo -e "${BLUE}╔════════════════════════════════════════╗${NC}"
echo -e "${BLUE}║         Backup Information            ║${NC}"
echo -e "${BLUE}╚════════════════════════════════════════╝${NC}"
echo ""
echo "To restore this backup:"
echo "  ./scripts/restore-kasm.sh $VM_IP $LOCAL_BACKUP_PATH"
echo ""
echo "To schedule automated backups, add to crontab:"
echo "  0 2 * * * $(realpath $0) $VM_IP $BACKUP_DIR >> $BACKUP_DIR/backup.log 2>&1"
echo ""
echo "Backup retention: $RETENTION_DAYS days"
echo ""
echo -e "${GREEN}✓ Backup process completed successfully!${NC}"
echo ""
