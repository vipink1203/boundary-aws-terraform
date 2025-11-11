# Terraform Remote State Configuration
# This file configures S3 backend for state management with DynamoDB locking
#
# To enable remote state:
# 1. Create S3 bucket: aws s3 mb s3://your-terraform-state-bucket
# 2. Create DynamoDB table: aws dynamodb create-table --table-name terraform-state-lock \
#    --attribute-definitions AttributeName=LockID,AttributeType=S \
#    --key-schema AttributeName=LockID,KeyType=HASH \
#    --provisioned-throughput ReadCapacityUnits=5,WriteCapacityUnits=5
# 3. Uncomment the terraform block below and run: terraform init -migrate-state

# terraform {
#   backend "s3" {
#     bucket         = "your-terraform-state-bucket"
#     key            = "boundary/terraform.tfstate"
#     region         = "us-east-1"
#     encrypt        = true
#     dynamodb_table = "terraform-state-lock"
#
#     # Optional: Enable versioning on S3 bucket for state history
#     # versioning    = true
#   }
# }

# Alternative: Use backend configuration file
# Create a file named backend-config.hcl with:
# bucket         = "your-terraform-state-bucket"
# key            = "boundary/terraform.tfstate"
# region         = "us-east-1"
# encrypt        = true
# dynamodb_table = "terraform-state-lock"
#
# Then run: terraform init -backend-config=backend-config.hcl
