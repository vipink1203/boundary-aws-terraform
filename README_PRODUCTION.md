# Production-Grade HashiCorp Boundary on AWS

This repository contains enterprise-ready Terraform configurations for deploying HashiCorp Boundary on AWS with high availability, scalability, and production-grade security features.

## Architecture Overview

```
┌─────────────────────────────────────────────────────────────────────────┐
│                          Production Architecture                         │
└─────────────────────────────────────────────────────────────────────────┘

Internet
   │
   ├─► WAF (Optional)
   │
   ▼
┌──────────────────────────────────────────────────────────┐
│               Application Load Balancer                   │
│  ┌─────────┬─────────┬──────────────────────────────┐   │
│  │Port9200 │Port9202 │ Ports 9000-9099 (Dynamic)    │   │
│  └─────────┴─────────┴──────────────────────────────┘   │
└──────────────────────────────────────────────────────────┘
         │                        │
         ▼                        ▼
┌─────────────────┐      ┌─────────────────┐
│   Controllers   │      │    Workers      │
│   (Private)     │      │   (Public)      │
│                 │      │                 │
│   ┌──────┐     │      │   ┌──────┐      │
│   │ASG   │     │      │   │ASG   │      │
│   │Min: 2│     │      │   │Min: 2│      │
│   │Max: 4│     │      │   │Max: 6│      │
│   └──────┘     │      │   └──────┘      │
│  Multi-AZ      │      │  Multi-AZ       │
└───────┬─────────┘      └─────────────────┘
        │
        ▼
┌──────────────────────────────────┐
│       RDS PostgreSQL             │
│       Multi-AZ with              │
│       Read Replicas (Optional)   │
│       Automated Backups          │
└──────────────────────────────────┘
```

## Key Features

### High Availability
- **Auto Scaling Groups**: Controllers and workers deployed across multiple AZs
- **Multi-AZ RDS**: PostgreSQL database with automated failover
- **Application Load Balancer**: Distributes traffic with health checks
- **Read Replicas**: Optional database read replicas for improved performance

### Security
- **VPC with Private/Public Subnets**: Network isolation
- **Security Groups**: Principle of least privilege
- **KMS Encryption**: All data encrypted at rest
- **AWS Secrets Manager**: Secure credential management
- **WAF Integration**: Optional Web Application Firewall
- **VPC Endpoints**: Secure access to AWS services
- **IMDSv2**: Enhanced EC2 metadata security

### Scalability
- **Auto Scaling Policies**: CPU-based scaling for controllers and workers
- **Storage Auto-scaling**: RDS storage grows automatically
- **Load Balancer**: Handles up to 100 worker ports (9000-9099)
- **CloudWatch Monitoring**: Comprehensive metrics and alarms

### Operational Excellence
- **Access Logging**: ALB logs to S3
- **VPC Flow Logs**: Network traffic monitoring
- **CloudWatch Log Groups**: Centralized logging
- **Automated Backups**: RDS and AWS Backup integration
- **Monitoring Dashboards**: Pre-configured CloudWatch alarms
- **State Management**: S3 backend with DynamoDB locking

## Modules

### 1. VPC Module (`modules/vpc/`)
Creates a production-grade VPC with:
- Public, private, and database subnets across 3 AZs
- NAT Gateways for private subnet internet access
- VPC Flow Logs
- VPC Endpoints for AWS services (S3, KMS, RDS, SSM, Secrets Manager)
- Internet Gateway for public access

### 2. RDS Module (`modules/rds/`)
Deploys a highly available PostgreSQL database with:
- Multi-AZ deployment
- Automated backups (30-day retention)
- Optional read replicas
- Enhanced monitoring
- Performance Insights
- CloudWatch alarms (CPU, memory, storage, connections)
- KMS encryption
- AWS Backup integration

### 3. Controller Module (`modules/controller/`)
Manages Boundary controllers with:
- Auto Scaling Group or standalone EC2 deployment
- Launch templates with IMDSv2
- IAM roles and instance profiles
- S3 bucket for file storage
- CloudWatch log groups
- Auto-scaling policies based on CPU

### 4. Worker Module (`modules/worker/`)
Manages Boundary workers with:
- Auto Scaling Group or standalone EC2 deployment
- Launch templates with IMDSv2
- IAM roles and instance profiles
- CloudWatch log groups
- Auto-scaling policies based on CPU

### 5. Load Balancer Module (`modules/load_balancer/`)
Creates an Application Load Balancer with:
- HTTPS listeners (ports 9200, 9202, 9000-9099)
- Health checks for controllers and workers
- Session stickiness
- Access logging to S3
- Optional WAF integration
- TLS 1.3 support
- CloudWatch alarms for unhealthy targets and high response times

### 6. Security Groups Module (`modules/security_groups/`)
Defines security groups for:
- Controllers (ports 9200, 9201, 22)
- Workers (ports 9202, 9000-9100, 22)
- Database (port 5432)
- Load Balancer (ports 9200, 9202, 9000-9100)

### 7. Remote State Backend Module (`modules/remote_state_backend/`)
Bootstrap module for creating:
- S3 bucket for Terraform state
- DynamoDB table for state locking
- Versioning and encryption
- Lifecycle policies

## Deployment Modes

### Production Mode (Recommended)
- **Auto Scaling Groups**: Enabled for both controllers and workers
- **Multi-AZ RDS**: Yes
- **NAT Gateways**: One per AZ
- **VPC Endpoints**: Enabled
- **Deletion Protection**: Enabled
- **Access Logging**: Enabled
- **CloudWatch Alarms**: Enabled

### Development Mode
- **Auto Scaling Groups**: Disabled (single instances)
- **Multi-AZ RDS**: No
- **NAT Gateways**: One shared
- **Deletion Protection**: Disabled
- **Access Logging**: Optional

## Prerequisites

1. **AWS Account** with appropriate permissions
2. **Terraform** >= 1.5.0
3. **AWS CLI** configured with credentials
4. **HashiCorp Boundary Enterprise License**
5. **SSH Key Pair** in AWS
6. **Custom AMIs** for controllers and workers (with Boundary pre-installed)

## Quick Start

### Step 1: Bootstrap Remote State (First Time Only)

```bash
# Navigate to the bootstrap directory
cd bootstrap

# Initialize and apply
terraform init
terraform apply \
  -var="state_bucket_name=your-unique-bucket-name" \
  -var="environment=production"
```

### Step 2: Configure Backend

Update `backend.tf` with your S3 bucket name:

```hcl
terraform {
  backend "s3" {
    bucket         = "your-unique-bucket-name"
    key            = "boundary/terraform.tfstate"
    region         = "us-east-1"
    encrypt        = true
    dynamodb_table = "terraform-state-lock"
  }
}
```

### Step 3: Configure Variables

Create `terraform.tfvars`:

```hcl
# Environment Configuration
environment = "production"
aws_region  = "us-east-1"
aws_profile = "default"

# Network Configuration (Option 1: Use VPC Module)
create_vpc              = true
vpc_cidr                = "10.0.0.0/16"
availability_zone_count = 3

# Or (Option 2: Use Existing VPC)
create_vpc         = false
vpc_id             = "vpc-xxxxx"
public_subnet_ids  = ["subnet-xxxxx", "subnet-yyyyy", "subnet-zzzzz"]
private_subnet_ids = ["subnet-aaaaa", "subnet-bbbbb", "subnet-ccccc"]

# Database Configuration (Option 1: Use RDS Module)
create_rds                = true
db_instance_class         = "db.r6g.xlarge"
db_multi_az               = true
db_allocated_storage      = 100
db_create_read_replica    = true
db_read_replica_count     = 2

# Or (Option 2: Use Existing Database)
create_rds  = false
db_endpoint = "boundary-db.xxxxx.us-east-1.rds.amazonaws.com:5432"

# Auto Scaling Configuration
use_auto_scaling                 = true
controller_desired_capacity      = 2
controller_min_size              = 2
controller_max_size              = 4
worker_desired_capacity          = 3
worker_min_size                  = 2
worker_max_size                  = 6

# Instance Configuration
controller_instance_type = "t3.large"
worker_instance_type     = "t3.large"
ssh_key_name             = "your-ssh-key"

# Boundary Configuration
boundary_version         = "0.15.0+ent"
boundary_license_path    = "path/to/boundary.hclic"
initial_admin_username   = "admin"
initial_admin_password   = "SecurePassword123!"  # Change immediately

# Security Configuration
enable_deletion_protection = true
enable_waf                 = true  # Requires creating WAF ACL separately
enable_vpc_endpoints       = true

# Monitoring Configuration
enable_cloudwatch_alarms = true
alarm_email              = "ops@example.com"

# Tags
common_tags = {
  Project     = "Boundary"
  Environment = "Production"
  ManagedBy   = "Terraform"
  CostCenter  = "Security"
}
```

### Step 4: Deploy Infrastructure

```bash
# Initialize Terraform with backend
terraform init

# Review the plan
terraform plan -out=tfplan

# Apply the configuration
terraform apply tfplan
```

### Step 5: Access Boundary

```bash
# Get the Boundary endpoint
terraform output boundary_endpoint

# Login via CLI
boundary authenticate password \
  -auth-method-id=$(terraform output -raw auth_method_id) \
  -login-name=admin \
  -password=SecurePassword123!

# Or access the Web UI
open https://$(terraform output -raw load_balancer_dns):9200
```

## Configuration Examples

### Production Configuration with All Features

```hcl
module "boundary_production" {
  source = "./modules"

  # High Availability
  use_auto_scaling            = true
  controller_desired_capacity = 3
  controller_min_size         = 2
  controller_max_size         = 5
  worker_desired_capacity     = 4
  worker_min_size             = 2
  worker_max_size             = 10

  # RDS Configuration
  db_instance_class       = "db.r6g.2xlarge"
  db_multi_az             = true
  db_allocated_storage    = 500
  db_max_allocated_storage = 2000
  db_create_read_replica  = true
  db_read_replica_count   = 2
  db_backup_retention_period = 35

  # Security
  enable_deletion_protection = true
  enable_waf                 = true
  enable_vpc_endpoints       = true
  enable_flow_logs           = true

  # Monitoring
  enable_cloudwatch_alarms       = true
  enable_enhanced_monitoring     = true
  enable_performance_insights    = true
  enable_access_logs             = true
  access_logs_retention_days     = 90

  # Auto Scaling Thresholds
  controller_cpu_high_threshold = 70
  controller_cpu_low_threshold  = 20
  worker_cpu_high_threshold     = 75
  worker_cpu_low_threshold      = 25
}
```

### Development/Testing Configuration

```hcl
module "boundary_dev" {
  source = "./modules"

  environment = "development"

  # Single Instances (No ASG)
  use_auto_scaling = false

  # Smaller RDS Instance
  db_instance_class        = "db.t3.medium"
  db_multi_az              = false
  db_allocated_storage     = 50
  db_create_read_replica   = false

  # Reduced Costs
  availability_zone_count = 2
  enable_nat_gateway      = true  # One shared NAT
  enable_vpc_endpoints    = false
  enable_flow_logs        = false
  enable_access_logs      = false

  # Faster Tear Down
  enable_deletion_protection = false
  db_deletion_protection     = false
  db_skip_final_snapshot     = true
}
```

## Cost Optimization

### Estimated Monthly Costs (us-east-1, production configuration)

| Component | Configuration | Est. Monthly Cost |
|-----------|--------------|-------------------|
| EC2 Controllers (3x t3.large) | 3 instances × $0.0832/hr | ~$182 |
| EC2 Workers (4x t3.large) | 4 instances × $0.0832/hr | ~$243 |
| RDS PostgreSQL (db.r6g.xlarge) | Multi-AZ | ~$583 |
| RDS Read Replicas (2x) | 2 × db.r6g.xlarge | ~$583 |
| Application Load Balancer | | ~$23 |
| NAT Gateways (3x) | 3 × $0.045/hr + data | ~$100 |
| EBS Volumes | ~500 GB across instances | ~$50 |
| S3 (State + Logs) | 100 GB | ~$2 |
| **Total** | | **~$1,766/month** |

### Cost Savings Tips

1. **Use Savings Plans or Reserved Instances** (up to 72% savings)
2. **Right-size instances** based on actual usage
3. **Use GP3 instead of io1/io2** storage types
4. **Reduce NAT Gateways** (use 1 instead of 3 for dev)
5. **Disable read replicas** if not needed
6. **Use Spot Instances for workers** (up to 90% savings, requires configuration)
7. **Enable S3 lifecycle policies** for log archival
8. **Use VPC Endpoints** to reduce data transfer costs

## Monitoring and Alerting

### CloudWatch Alarms Created

**RDS Alarms:**
- High CPU utilization (>80%)
- Low freeable memory (<1GB)
- Low free storage (<10GB)
- High database connections (>150)

**EC2 Auto Scaling Alarms:**
- High CPU for scale-up (>75%)
- Low CPU for scale-down (<25%)

**Load Balancer Alarms:**
- Unhealthy target count (>0)
- High response time (>2s)
- High 5XX error rate (>10)

### Creating SNS Topic for Alerts

```bash
# Create SNS topic
aws sns create-topic --name boundary-alerts

# Subscribe email
aws sns subscribe \
  --topic-arn arn:aws:sns:us-east-1:ACCOUNT_ID:boundary-alerts \
  --protocol email \
  --notification-endpoint ops@example.com

# Update terraform.tfvars
alarm_actions = ["arn:aws:sns:us-east-1:ACCOUNT_ID:boundary-alerts"]
```

## Security Best Practices

1. **Use AWS Secrets Manager** for database credentials
2. **Enable MFA** for IAM users
3. **Use SSM Session Manager** instead of SSH key access
4. **Enable GuardDuty** for threat detection
5. **Use AWS WAF** with OWASP rules
6. **Enable CloudTrail** for audit logging
7. **Implement least privilege** IAM policies
8. **Rotate credentials** regularly
9. **Enable encryption** for all data (in-transit and at-rest)
10. **Use private subnets** for controllers
11. **Enable VPC Flow Logs** for network monitoring
12. **Implement backup and disaster recovery** procedures

## Backup and Disaster Recovery

### RDS Automated Backups
- Retention: 30 days
- Backup window: 03:00-04:00 UTC
- Point-in-time recovery enabled

### AWS Backup
- Daily backups at 05:00 UTC
- Retention: 30 days
- Cross-region copy (optional)

### Terraform State Backup
- S3 versioning enabled
- 90-day version retention
- MFA delete (optional)

### Disaster Recovery Procedure

1. **RDS Restore**: Restore from automated backup or snapshot
2. **Controllers**: Auto Scaling Group will launch new instances automatically
3. **Workers**: Auto Scaling Group will launch new instances automatically
4. **Load Balancer**: Health checks will route traffic to healthy targets

## Maintenance Windows

- **RDS Maintenance**: Sundays 04:00-05:00 UTC
- **RDS Backup**: Daily 03:00-04:00 UTC
- **Instance Updates**: Rolling updates with 50% minimum healthy

## Troubleshooting

### Controllers Not Healthy
```bash
# Check controller logs
aws logs tail /boundary/controller/boundary-controller --follow

# Check security group rules
aws ec2 describe-security-groups --group-ids sg-xxxxx

# Verify KMS key permissions
aws kms describe-key --key-id <key-id>
```

### Workers Not Connecting
```bash
# Check worker logs
aws logs tail /boundary/worker/boundary-worker --follow

# Verify worker token
terraform output -raw worker_token

# Check NAT Gateway connectivity
aws ec2 describe-nat-gateways
```

### Database Connection Issues
```bash
# Test database connectivity
psql -h $(terraform output -raw db_endpoint) -U boundary -d boundary

# Check RDS status
aws rds describe-db-instances --db-instance-identifier boundary-db

# Verify security group rules
aws ec2 describe-security-groups --filters "Name=group-name,Values=*database*"
```

## Scaling Operations

### Scale Controllers
```hcl
# Update terraform.tfvars
controller_desired_capacity = 5
controller_max_size = 6

# Apply changes
terraform apply
```

### Scale Workers
```hcl
# Update terraform.tfvars
worker_desired_capacity = 8
worker_max_size = 12

# Apply changes
terraform apply
```

### Scale Database
```bash
# Modify instance class
aws rds modify-db-instance \
  --db-instance-identifier boundary-db \
  --db-instance-class db.r6g.4xlarge \
  --apply-immediately
```

## Upgrading

### Boundary Version Upgrade
```hcl
# Update terraform.tfvars
boundary_version = "0.16.0+ent"

# Apply with rolling update
terraform apply

# Auto Scaling Group will perform rolling replacement
```

### Database Upgrade
```bash
# Create snapshot first
aws rds create-db-snapshot \
  --db-instance-identifier boundary-db \
  --db-snapshot-identifier boundary-db-pre-upgrade

# Modify engine version
aws rds modify-db-instance \
  --db-instance-identifier boundary-db \
  --engine-version 16.1 \
  --apply-immediately
```

## Cleanup

```bash
# Destroy all resources
terraform destroy

# Remove state backend (if needed)
cd bootstrap
terraform destroy
```

## Support and Contributing

For issues, questions, or contributions, please refer to the project repository.

## License

This project is licensed under the terms specified in the LICENSE file.
