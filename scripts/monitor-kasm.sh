#!/bin/bash
#
# KASM Real-Time Monitoring Script
#
# Monitors KASM Workspaces health, performance, and resource usage
#
# Usage: ./monitor-kasm.sh <VM_IP> [refresh_seconds]
#

set -e

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
NC='\033[0m'

# Configuration
VM_IP="${1:-192.168.1.201}"
REFRESH="${2:-5}"

# Check if VM IP provided
if [ $# -eq 0 ]; then
    echo "Usage: $0 <VM_IP> [refresh_seconds]"
    echo "Example: $0 192.168.1.201 5"
    exit 1
fi

# Function to get container stats
get_container_stats() {
    ssh ubuntu@"$VM_IP" "sudo docker stats --no-stream --format 'table {{.Name}}\t{{.CPUPerc}}\t{{.MemUsage}}\t{{.NetIO}}\t{{.BlockIO}}' | grep kasm_"
}

# Function to get active sessions count
get_active_sessions() {
    ssh ubuntu@"$VM_IP" "sudo docker exec kasm_db psql -U kasmapp -d kasm -t -c 'SELECT COUNT(*) FROM kasms WHERE operational_status = '\''running'\'';'" 2>/dev/null | xargs
}

# Function to get user count
get_user_count() {
    ssh ubuntu@"$VM_IP" "sudo docker exec kasm_db psql -U kasmapp -d kasm -t -c 'SELECT COUNT(*) FROM users WHERE disabled = false;'" 2>/dev/null | xargs
}

# Function to get system resources
get_system_stats() {
    ssh ubuntu@"$VM_IP" "bash -s" << 'EOF'
# CPU Usage
CPU_USAGE=$(top -bn1 | grep "Cpu(s)" | awk '{print $2}' | cut -d'%' -f1)

# Memory Usage
MEM_TOTAL=$(free -m | awk 'NR==2{print $2}')
MEM_USED=$(free -m | awk 'NR==2{print $3}')
MEM_PERCENT=$(awk "BEGIN {printf \"%.1f\", ($MEM_USED/$MEM_TOTAL)*100}")

# Disk Usage
DISK_USAGE=$(df -h /opt/kasm | awk 'NR==2{print $5}' | sed 's/%//')

# GPU Status (if available)
if command -v rocm-smi &> /dev/null; then
    GPU_STATUS=$(rocm-smi --showproductname 2>/dev/null | grep -v "=" | head -1 | xargs || echo "N/A")
else
    GPU_STATUS="N/A"
fi

echo "$CPU_USAGE|$MEM_USED|$MEM_TOTAL|$MEM_PERCENT|$DISK_USAGE|$GPU_STATUS"
EOF
}

# Function to get uptime
get_kasm_uptime() {
    ssh ubuntu@"$VM_IP" "sudo docker inspect kasm_api --format='{{.State.StartedAt}}' 2>/dev/null" | cut -d'T' -f1,2 | cut -d'.' -f1 || echo "Unknown"
}

# Main monitoring loop
clear
echo -e "${BLUE}╔═══════════════════════════════════════════════════════════╗${NC}"
echo -e "${BLUE}║          KASM Workspaces Real-Time Monitor               ║${NC}"
echo -e "${BLUE}╚═══════════════════════════════════════════════════════════╝${NC}"
echo ""
echo "Target: $VM_IP"
echo "Refresh: Every ${REFRESH}s (Press Ctrl+C to exit)"
echo ""

while true; do
    # Move cursor to top
    tput home
    
    # Header
    echo -e "${BLUE}╔═══════════════════════════════════════════════════════════╗${NC}"
    echo -e "${BLUE}║          KASM Workspaces Real-Time Monitor               ║${NC}"
    echo -e "${BLUE}╚═══════════════════════════════════════════════════════════╝${NC}"
    echo ""
    echo -e "${CYAN}Target:${NC} $VM_IP | ${CYAN}Time:${NC} $(date '+%Y-%m-%d %H:%M:%S') | ${CYAN}Refresh:${NC} ${REFRESH}s"
    echo ""
    
    # System Resources
    echo -e "${YELLOW}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
    echo -e "${YELLOW}SYSTEM RESOURCES${NC}"
    echo -e "${YELLOW}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
    
    STATS=$(get_system_stats)
    CPU=$(echo "$STATS" | cut -d'|' -f1)
    MEM_USED=$(echo "$STATS" | cut -d'|' -f2)
    MEM_TOTAL=$(echo "$STATS" | cut -d'|' -f3)
    MEM_PERCENT=$(echo "$STATS" | cut -d'|' -f4)
    DISK=$(echo "$STATS" | cut -d'|' -f5)
    GPU=$(echo "$STATS" | cut -d'|' -f6)
    
    # Color code based on usage
    if (( $(echo "$CPU > 80" | bc -l) )); then
        CPU_COLOR=$RED
    elif (( $(echo "$CPU > 60" | bc -l) )); then
        CPU_COLOR=$YELLOW
    else
        CPU_COLOR=$GREEN
    fi
    
    if (( $(echo "$MEM_PERCENT > 80" | bc -l) )); then
        MEM_COLOR=$RED
    elif (( $(echo "$MEM_PERCENT > 60" | bc -l) )); then
        MEM_COLOR=$YELLOW
    else
        MEM_COLOR=$GREEN
    fi
    
    if [ "$DISK" -gt 80 ]; then
        DISK_COLOR=$RED
    elif [ "$DISK" -gt 60 ]; then
        DISK_COLOR=$YELLOW
    else
        DISK_COLOR=$GREEN
    fi
    
    echo -e "CPU Usage:    ${CPU_COLOR}${CPU}%${NC}"
    echo -e "Memory:       ${MEM_COLOR}${MEM_USED}MB / ${MEM_TOTAL}MB (${MEM_PERCENT}%)${NC}"
    echo -e "Disk Usage:   ${DISK_COLOR}${DISK}%${NC}"
    echo -e "GPU:          ${GREEN}${GPU}${NC}"
    echo ""
    
    # KASM Statistics
    echo -e "${YELLOW}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
    echo -e "${YELLOW}KASM STATISTICS${NC}"
    echo -e "${YELLOW}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
    
    SESSIONS=$(get_active_sessions || echo "0")
    USERS=$(get_user_count || echo "0")
    UPTIME=$(get_kasm_uptime)
    
    echo -e "Active Sessions:  ${GREEN}${SESSIONS}${NC}"
    echo -e "Total Users:      ${BLUE}${USERS}${NC}"
    echo -e "Uptime Since:     ${CYAN}${UPTIME}${NC}"
    echo ""
    
    # Container Status
    echo -e "${YELLOW}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
    echo -e "${YELLOW}CONTAINER STATUS & RESOURCES${NC}"
    echo -e "${YELLOW}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
    
    # Check if containers are running
    CONTAINER_COUNT=$(ssh ubuntu@"$VM_IP" "sudo docker ps --filter 'name=kasm_' --format '{{.Names}}' | wc -l" 2>/dev/null || echo "0")
    
    if [ "$CONTAINER_COUNT" -eq 0 ]; then
        echo -e "${RED}⚠️  WARNING: No KASM containers running!${NC}"
        echo ""
        echo "Run './scripts/verify-deployment.sh $VM_IP' to diagnose"
    else
        get_container_stats 2>/dev/null || echo "Unable to fetch container stats"
    fi
    
    echo ""
    echo -e "${YELLOW}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
    echo ""
    echo -e "${CYAN}Press Ctrl+C to exit${NC}"
    
    # Wait before refresh
    sleep "$REFRESH"
    
    # Clear screen for next iteration
    clear
done
