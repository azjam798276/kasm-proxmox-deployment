#!/bin/bash
#
# Terraform Remote State Setup Script
#
# Automates the setup of remote state backend for team collaboration
#
# Usage: ./setup-remote-state.sh <backend_type>
# Backends: s3, minio, terraform-cloud, consul
#

set -e

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

BACKEND_TYPE="${1:-s3}"

echo -e "${BLUE}╔════════════════════════════════════════╗${NC}"
echo -e "${BLUE}║  Terraform Remote State Setup         ║${NC}"
echo -e "${BLUE}╚════════════════════════════════════════╝${NC}"
echo ""

# ========================================
# Function: Setup AWS S3 Backend
# ========================================
setup_s3_backend() {
    echo -e "${YELLOW}Setting up AWS S3 backend...${NC}"
    echo ""
    
    read -p "Enter S3 bucket name: " S3_BUCKET
    read -p "Enter AWS region (e.g., us-east-1): " AWS_REGION
    read -p "Enter DynamoDB table name for locking: " DYNAMODB_TABLE
    
    echo ""
    echo -e "${YELLOW}Creating S3 bucket...${NC}"
    
    # Check if bucket exists
    if aws s3 ls "s3://${S3_BUCKET}" 2>/dev/null; then
        echo -e "${GREEN}✓ Bucket already exists${NC}"
    else
        aws s3 mb "s3://${S3_BUCKET}" --region "${AWS_REGION}"
        
        # Enable versioning
        aws s3api put-bucket-versioning \
            --bucket "${S3_BUCKET}" \
            --versioning-configuration Status=Enabled
        
        # Enable encryption
        aws s3api put-bucket-encryption \
            --bucket "${S3_BUCKET}" \
            --server-side-encryption-configuration '{
                "Rules": [{
                    "ApplyServerSideEncryptionByDefault": {
                        "SSEAlgorithm": "AES256"
                    }
                }]
            }'
        
        echo -e "${GREEN}✓ S3 bucket created and configured${NC}"
    fi
    
    echo ""
    echo -e "${YELLOW}Creating DynamoDB table for state locking...${NC}"
    
    # Check if table exists
    if aws dynamodb describe-table --table-name "${DYNAMODB_TABLE}" --region "${AWS_REGION}" 2>/dev/null; then
        echo -e "${GREEN}✓ DynamoDB table already exists${NC}"
    else
        aws dynamodb create-table \
            --table-name "${DYNAMODB_TABLE}" \
            --attribute-definitions AttributeName=LockID,AttributeType=S \
            --key-schema AttributeName=LockID,KeyType=HASH \
            --billing-mode PAY_PER_REQUEST \
            --region "${AWS_REGION}"
        
        echo -e "${GREEN}✓ DynamoDB table created${NC}"
    fi
    
    # Generate backend configuration
    cat > ../terraform/backend.tf << EOF
terraform {
  backend "s3" {
    bucket         = "${S3_BUCKET}"
    key            = "kasm/proxmox/terraform.tfstate"
    region         = "${AWS_REGION}"
    encrypt        = true
    dynamodb_table = "${DYNAMODB_TABLE}"
  }
}
EOF
    
    echo ""
    echo -e "${GREEN}✓ S3 backend configured${NC}"
}

# ========================================
# Function: Setup MinIO Backend
# ========================================
setup_minio_backend() {
    echo -e "${YELLOW}Setting up MinIO S3-compatible backend...${NC}"
    echo ""
    
    read -p "Enter MinIO endpoint URL (e.g., https://minio.example.com): " MINIO_ENDPOINT
    read -p "Enter bucket name: " MINIO_BUCKET
    read -p "Enter access key: " MINIO_ACCESS_KEY
    read -s -p "Enter secret key: " MINIO_SECRET_KEY
    echo ""
    
    echo ""
    echo -e "${YELLOW}Creating MinIO bucket...${NC}"
    
    # Configure mc (MinIO Client)
    if ! command -v mc &> /dev/null; then
        echo "Installing MinIO client..."
        wget https://dl.min.io/client/mc/release/linux-amd64/mc -O /tmp/mc
        chmod +x /tmp/mc
        sudo mv /tmp/mc /usr/local/bin/
    fi
    
    # Add MinIO host
    mc alias set mymin "${MINIO_ENDPOINT}" "${MINIO_ACCESS_KEY}" "${MINIO_SECRET_KEY}"
    
    # Create bucket if not exists
    if mc ls mymin/"${MINIO_BUCKET}" 2>/dev/null; then
        echo -e "${GREEN}✓ Bucket already exists${NC}"
    else
        mc mb mymin/"${MINIO_BUCKET}"
        mc versioning enable mymin/"${MINIO_BUCKET}"
        echo -e "${GREEN}✓ MinIO bucket created${NC}"
    fi
    
    # Generate backend configuration
    cat > ../terraform/backend.tf << EOF
terraform {
  backend "s3" {
    endpoints = {
      s3 = "${MINIO_ENDPOINT}"
    }
    bucket                      = "${MINIO_BUCKET}"
    key                         = "kasm/proxmox/terraform.tfstate"
    region                      = "us-east-1"
    skip_credentials_validation = true
    skip_metadata_api_check     = true
    skip_region_validation      = true
    force_path_style            = true
    encrypt                     = true
  }
}
EOF
    
    # Create credentials script
    cat > ../terraform/minio-credentials.sh << EOF
#!/bin/bash
export AWS_ACCESS_KEY_ID="${MINIO_ACCESS_KEY}"
export AWS_SECRET_ACCESS_KEY="${MINIO_SECRET_KEY}"
EOF
    chmod 600 ../terraform/minio-credentials.sh
    
    echo ""
    echo -e "${GREEN}✓ MinIO backend configured${NC}"
    echo -e "${YELLOW}⚠️  Remember to source credentials before Terraform operations:${NC}"
    echo "   source terraform/minio-credentials.sh"
}

# ========================================
# Function: Setup Terraform Cloud
# ========================================
setup_terraform_cloud() {
    echo -e "${YELLOW}Setting up Terraform Cloud backend...${NC}"
    echo ""
    
    read -p "Enter Terraform Cloud organization: " TF_ORG
    read -p "Enter workspace name: " TF_WORKSPACE
    
    echo ""
    echo -e "${YELLOW}Logging into Terraform Cloud...${NC}"
    terraform login
    
    # Generate backend configuration
    cat > ../terraform/backend.tf << EOF
terraform {
  cloud {
    organization = "${TF_ORG}"
    
    workspaces {
      name = "${TF_WORKSPACE}"
    }
  }
}
EOF
    
    echo ""
    echo -e "${GREEN}✓ Terraform Cloud backend configured${NC}"
}

# ========================================
# Function: Setup Consul Backend
# ========================================
setup_consul_backend() {
    echo -e "${YELLOW}Setting up Consul backend...${NC}"
    echo ""
    
    read -p "Enter Consul address (e.g., consul.example.com:8500): " CONSUL_ADDR
    read -p "Enter Consul path (e.g., terraform/kasm-proxmox): " CONSUL_PATH
    read -p "Enter Consul token (leave empty if no ACL): " CONSUL_TOKEN
    
    # Generate backend configuration
    cat > ../terraform/backend.tf << EOF
terraform {
  backend "consul" {
    address = "${CONSUL_ADDR}"
    scheme  = "https"
    path    = "${CONSUL_PATH}"
$([ -n "$CONSUL_TOKEN" ] && echo "    access_token = \"${CONSUL_TOKEN}\"")
  }
}
EOF
    
    echo ""
    echo -e "${GREEN}✓ Consul backend configured${NC}"
}

# ========================================
# Main Logic
# ========================================

case "$BACKEND_TYPE" in
    s3)
        setup_s3_backend
        ;;
    minio)
        setup_minio_backend
        ;;
    terraform-cloud|tfc)
        setup_terraform_cloud
        ;;
    consul)
        setup_consul_backend
        ;;
    *)
        echo -e "${RED}Unknown backend type: $BACKEND_TYPE${NC}"
        echo ""
        echo "Usage: $0 <backend_type>"
        echo "Supported backends: s3, minio, terraform-cloud, consul"
        exit 1
        ;;
esac

# ========================================
# Migrate State
# ========================================

echo ""
echo -e "${YELLOW}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
echo -e "${YELLOW}Migrating Terraform State${NC}"
echo -e "${YELLOW}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
echo ""

cd ../terraform

echo -e "${YELLOW}Current state status:${NC}"
if [ -f "terraform.tfstate" ]; then
    echo "  Local state file exists"
    RESOURCES=$(terraform state list 2>/dev/null | wc -l || echo "0")
    echo "  Resources in state: $RESOURCES"
else
    echo "  No local state file found"
fi

echo ""
read -p "Do you want to initialize Terraform with the new backend? (yes/no): " INIT_CONFIRM

if [ "$INIT_CONFIRM" = "yes" ]; then
    echo ""
    echo -e "${YELLOW}Initializing Terraform...${NC}"
    
    if [ -f "terraform.tfstate" ]; then
        # Migrate existing state
        terraform init -migrate-state
    else
        # First time init
        terraform init
    fi
    
    echo ""
    echo -e "${GREEN}✓ Terraform initialized with remote backend${NC}"
    
    # Verify
    echo ""
    echo -e "${YELLOW}Verifying state backend...${NC}"
    terraform state list
    
    echo ""
    echo -e "${GREEN}✓ Remote state setup complete!${NC}"
    
    # Backup local state
    if [ -f "terraform.tfstate" ]; then
        echo ""
        echo -e "${YELLOW}Backing up local state file...${NC}"
        cp terraform.tfstate terraform.tfstate.local.backup
        echo -e "${GREEN}✓ Local state backed up to terraform.tfstate.local.backup${NC}"
        echo ""
        echo "You can safely delete the local state file after verifying remote state:"
        echo "  rm terraform/terraform.tfstate"
    fi
else
    echo "Initialization skipped. Run manually:"
    echo "  cd terraform && terraform init -migrate-state"
fi

echo ""
echo -e "${BLUE}╔════════════════════════════════════════╗${NC}"
echo -e "${BLUE}║  Remote State Setup Complete          ║${NC}"
echo -e "${BLUE}╚════════════════════════════════════════╝${NC}"
echo ""
echo "Backend type: $BACKEND_TYPE"
echo "Configuration: terraform/backend.tf"
echo ""
echo "Next steps:"
echo "  1. Commit backend.tf to git"
echo "  2. Share backend credentials with team (via secure method)"
echo "  3. Team members run: cd terraform && terraform init"
echo ""
