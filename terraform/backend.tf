# Terraform Remote State Backend Configuration
#
# This file configures remote state storage for team collaboration.
# Supports multiple backend types: S3, Consul, Terraform Cloud
#
# IMPORTANT: This file should be configured AFTER initial deployment
# Run 'terraform init -migrate-state' to move local state to remote backend

# ============================================================================
# Option 1: AWS S3 Backend (Recommended for Production)
# ============================================================================
#
# Prerequisites:
# 1. Create S3 bucket: aws s3 mb s3://your-terraform-state-bucket
# 2. Create DynamoDB table for locking:
#    aws dynamodb create-table \
#      --table-name terraform-state-lock \
#      --attribute-definitions AttributeName=LockID,AttributeType=S \
#      --key-schema AttributeName=LockID,KeyType=HASH \
#      --billing-mode PAY_PER_REQUEST
#
# Uncomment to enable:
# terraform {
#   backend "s3" {
#     bucket         = "your-terraform-state-bucket"
#     key            = "kasm/proxmox/terraform.tfstate"
#     region         = "us-east-1"
#     encrypt        = true
#     dynamodb_table = "terraform-state-lock"
#     
#     # Optional: Use IAM role for authentication
#     # role_arn = "arn:aws:iam::ACCOUNT_ID:role/TerraformStateRole"
#   }
# }

# ============================================================================
# Option 2: MinIO/S3-Compatible Storage (Self-Hosted)
# ============================================================================
#
# Great for on-premise deployments or homelab
# Setup MinIO: https://min.io/docs/minio/linux/operations/install-deploy-manage.html
#
# Uncomment to enable:
# terraform {
#   backend "s3" {
#     endpoints = {
#       s3 = "https://minio.yourdomain.com"
#     }
#     bucket                      = "terraform-state"
#     key                         = "kasm/proxmox/terraform.tfstate"
#     region                      = "us-east-1"  # MinIO ignores this but it's required
#     skip_credentials_validation = true
#     skip_metadata_api_check     = true
#     skip_region_validation      = true
#     force_path_style            = true
#     encrypt                     = true
#     
#     # Set these as environment variables:
#     # export AWS_ACCESS_KEY_ID="minio-access-key"
#     # export AWS_SECRET_ACCESS_KEY="minio-secret-key"
#   }
# }

# ============================================================================
# Option 3: Terraform Cloud (Easiest for Teams)
# ============================================================================
#
# Prerequisites:
# 1. Create account at https://app.terraform.io
# 2. Create organization and workspace
# 3. Run: terraform login
#
# Uncomment to enable:
# terraform {
#   cloud {
#     organization = "your-organization"
#     
#     workspaces {
#       name = "kasm-proxmox-deployment"
#     }
#   }
# }

# ============================================================================
# Option 4: HashiCorp Consul (For Existing Consul Infrastructure)
# ============================================================================
#
# Uncomment to enable:
# terraform {
#   backend "consul" {
#     address = "consul.yourdomain.com:8500"
#     scheme  = "https"
#     path    = "terraform/kasm-proxmox"
#     
#     # Optional: Enable ACL
#     # access_token = "your-consul-token"
#   }
# }

# ============================================================================
# Option 5: Git-backed State (For Small Teams, Not Recommended)
# ============================================================================
#
# Uses git repository itself to store state
# WARNING: Not recommended for production due to merge conflicts
#
# Uncomment to enable:
# terraform {
#   backend "http" {
#     address        = "https://gitlab.com/api/v4/projects/PROJECT_ID/terraform/state/kasm-proxmox"
#     lock_address   = "https://gitlab.com/api/v4/projects/PROJECT_ID/terraform/state/kasm-proxmox/lock"
#     unlock_address = "https://gitlab.com/api/v4/projects/PROJECT_ID/terraform/state/kasm-proxmox/lock"
#     username       = "your-username"
#     password       = "your-access-token"
#   }
# }

# ============================================================================
# Migration Instructions
# ============================================================================
#
# To migrate from local state to remote backend:
#
# 1. Configure one of the backends above by uncommenting the relevant section
#
# 2. Initialize with migration:
#    terraform init -migrate-state
#
# 3. Terraform will prompt to copy existing state to new backend
#
# 4. Verify migration:
#    terraform state list
#
# 5. Remove local state file (after backup):
#    cp terraform.tfstate terraform.tfstate.backup
#    rm terraform.tfstate
#
# To migrate back to local state:
# 1. Comment out the backend block
# 2. Run: terraform init -migrate-state
#
# ============================================================================
# State Locking
# ============================================================================
#
# State locking prevents concurrent operations that could corrupt state.
# All backends except local support locking automatically.
#
# Manual lock operations:
#   terraform force-unlock <lock-id>  # Emergency unlock
#
# ============================================================================
