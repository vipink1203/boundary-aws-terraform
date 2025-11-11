variable "name" {
  description = "Name for the Boundary controller and related resources"
  type        = string
}

variable "instance_type" {
  description = "EC2 instance type for the Boundary controller"
  type        = string
  default     = "t3.medium"
}

variable "ami_id" {
  description = "ID of the custom AMI to use for the controller"
  type        = string
}

variable "subnet_ids" {
  description = "List of subnet IDs where the controller will be deployed (for ASG) or single subnet (for standalone)"
  type        = list(string)
}

variable "security_group_id" {
  description = "ID of the security group for the controller"
  type        = string
}

variable "ssh_key_name" {
  description = "Name of the SSH key pair for EC2 instance"
  type        = string
}

# Auto Scaling Configuration
variable "use_auto_scaling" {
  description = "Use Auto Scaling Group for high availability"
  type        = bool
  default     = false
}

variable "desired_capacity" {
  description = "Desired number of controller instances"
  type        = number
  default     = 2
}

variable "min_size" {
  description = "Minimum number of controller instances"
  type        = number
  default     = 1
}

variable "max_size" {
  description = "Maximum number of controller instances"
  type        = number
  default     = 4
}

variable "health_check_type" {
  description = "Health check type for ASG (EC2 or ELB)"
  type        = string
  default     = "ELB"
}

variable "health_check_grace_period" {
  description = "Time in seconds after instance launch before health checks start"
  type        = number
  default     = 300
}

variable "target_group_arns" {
  description = "List of target group ARNs for the ASG"
  type        = list(string)
  default     = []
}

variable "enabled_metrics" {
  description = "List of CloudWatch metrics to enable for ASG"
  type        = list(string)
  default = [
    "GroupDesiredCapacity",
    "GroupInServiceInstances",
    "GroupMinSize",
    "GroupMaxSize",
    "GroupTotalInstances"
  ]
}

variable "enable_autoscaling_policies" {
  description = "Enable CPU-based auto scaling policies"
  type        = bool
  default     = true
}

variable "cpu_high_threshold" {
  description = "CPU utilization threshold for scaling up"
  type        = number
  default     = 75
}

variable "cpu_low_threshold" {
  description = "CPU utilization threshold for scaling down"
  type        = number
  default     = 25
}

# Instance Configuration
variable "root_volume_size" {
  description = "Size of the root volume in GB"
  type        = number
  default     = 50
}

variable "root_volume_type" {
  description = "Type of the root volume (gp2, gp3, io1, io2)"
  type        = string
  default     = "gp3"
}

variable "enable_detailed_monitoring" {
  description = "Enable detailed CloudWatch monitoring"
  type        = bool
  default     = true
}

variable "db_endpoint" {
  description = "Endpoint for the PostgreSQL database"
  type        = string
}

variable "db_username" {
  description = "Username for the database"
  type        = string
  sensitive   = true
}

variable "db_password" {
  description = "Password for the database"
  type        = string
  sensitive   = true
}

variable "root_kms_key_id" {
  description = "KMS key ID for root key encryption"
  type        = string
}

variable "worker_auth_kms_key_id" {
  description = "KMS key ID for worker authentication"
  type        = string
}

variable "recovery_kms_key_id" {
  description = "KMS key ID for recovery"
  type        = string
}

variable "boundary_version" {
  description = "Boundary version to install (include +ent suffix for enterprise)"
  type        = string
  default     = "0.15.0+ent"
}

variable "boundary_license" {
  description = "Contents of the Boundary Enterprise license"
  type        = string
  sensitive   = true
}

variable "initial_admin_username" {
  description = "Username for the initial admin user"
  type        = string
  default     = "admin"
}

variable "initial_admin_password" {
  description = "Password for the initial admin user"
  type        = string
  sensitive   = true
}

variable "common_tags" {
  description = "Common tags to apply to all resources"
  type        = map(string)
  default     = {}
}
