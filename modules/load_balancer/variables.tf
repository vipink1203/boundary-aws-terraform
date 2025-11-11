variable "name" {
  description = "Name for the load balancer and related resources"
  type        = string
}

variable "environment" {
  description = "Environment name (e.g., dev, staging, production)"
  type        = string
  default     = "production"
}

variable "vpc_id" {
  description = "ID of the VPC"
  type        = string
}

variable "public_subnet_ids" {
  description = "List of public subnet IDs for the load balancer"
  type        = list(string)
}

variable "security_group_id" {
  description = "ID of the security group for the load balancer"
  type        = string
}

# Instance Configuration
variable "use_auto_scaling" {
  description = "Whether Auto Scaling Groups are being used"
  type        = bool
  default     = false
}

variable "controller_instance_id" {
  description = "ID of the Boundary controller EC2 instance (for standalone mode)"
  type        = string
  default     = null
}

variable "worker_instance_id" {
  description = "ID of the Boundary worker EC2 instance (for standalone mode)"
  type        = string
  default     = null
}

# Load Balancer Configuration
variable "internal" {
  description = "Whether the load balancer is internal"
  type        = bool
  default     = false
}

variable "enable_deletion_protection" {
  description = "Enable deletion protection on the load balancer"
  type        = bool
  default     = true
}

# SSL/TLS Configuration
variable "ssl_policy" {
  description = "SSL policy for HTTPS listeners"
  type        = string
  default     = "ELBSecurityPolicy-TLS13-1-2-2021-06"
}

variable "certificate_arn" {
  description = "ARN of an existing ACM certificate (if null, a self-signed cert will be created)"
  type        = string
  default     = null
}

variable "domain_name" {
  description = "Domain name for self-signed certificate"
  type        = string
  default     = "boundary.example.com"
}

variable "organization_name" {
  description = "Organization name for self-signed certificate"
  type        = string
  default     = "Boundary"
}

# Health Check Configuration
variable "controller_health_check_path" {
  description = "Health check path for controller"
  type        = string
  default     = "/v1/auth-methods"
}

variable "worker_health_check_path" {
  description = "Health check path for worker"
  type        = string
  default     = "/"
}

variable "health_check_interval" {
  description = "Health check interval in seconds"
  type        = number
  default     = 30
}

variable "health_check_timeout" {
  description = "Health check timeout in seconds"
  type        = number
  default     = 5
}

variable "healthy_threshold" {
  description = "Number of consecutive successful health checks before marking healthy"
  type        = number
  default     = 2
}

variable "unhealthy_threshold" {
  description = "Number of consecutive failed health checks before marking unhealthy"
  type        = number
  default     = 3
}

# Target Group Configuration
variable "deregistration_delay" {
  description = "Time in seconds before deregistering a target"
  type        = number
  default     = 30
}

variable "enable_stickiness" {
  description = "Enable session stickiness"
  type        = bool
  default     = true
}

variable "session_stickiness_duration" {
  description = "Session stickiness duration in seconds"
  type        = number
  default     = 86400 # 24 hours
}

# Worker Ports Configuration
variable "worker_port_start" {
  description = "Starting port for worker on-demand ports"
  type        = number
  default     = 9000
}

variable "worker_port_count" {
  description = "Number of worker on-demand ports to configure"
  type        = number
  default     = 100

  validation {
    condition     = var.worker_port_count >= 0 && var.worker_port_count <= 100
    error_message = "worker_port_count must be between 0 and 100."
  }
}

# Access Logging
variable "enable_access_logs" {
  description = "Enable access logging to S3"
  type        = bool
  default     = true
}

variable "access_logs_retention_days" {
  description = "Number of days to retain access logs"
  type        = number
  default     = 90
}

# WAF Configuration
variable "enable_waf" {
  description = "Enable WAF for the load balancer"
  type        = bool
  default     = false
}

variable "waf_acl_arn" {
  description = "ARN of the WAF Web ACL to associate (required if enable_waf is true)"
  type        = string
  default     = null
}

# CloudWatch Alarms
variable "create_cloudwatch_alarms" {
  description = "Create CloudWatch alarms for load balancer metrics"
  type        = bool
  default     = true
}

variable "target_response_time_threshold" {
  description = "Target response time threshold in seconds for alarms"
  type        = number
  default     = 2
}

variable "error_5xx_threshold" {
  description = "Threshold for 5XX errors alarm"
  type        = number
  default     = 10
}

variable "alarm_actions" {
  description = "List of ARNs to notify when alarm triggers (e.g., SNS topic ARN)"
  type        = list(string)
  default     = []
}

# Tags
variable "common_tags" {
  description = "Common tags to apply to all resources"
  type        = map(string)
  default     = {}
}
