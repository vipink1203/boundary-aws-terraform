output "instance_id" {
  description = "ID of the controller EC2 instance (standalone mode only)"
  value       = var.use_auto_scaling ? null : aws_instance.controller[0].id
}

output "private_ip" {
  description = "Private IP address of the controller (standalone mode only)"
  value       = var.use_auto_scaling ? null : aws_instance.controller[0].private_ip
}

output "autoscaling_group_id" {
  description = "ID of the Auto Scaling Group (ASG mode only)"
  value       = var.use_auto_scaling ? aws_autoscaling_group.controller[0].id : null
}

output "autoscaling_group_arn" {
  description = "ARN of the Auto Scaling Group (ASG mode only)"
  value       = var.use_auto_scaling ? aws_autoscaling_group.controller[0].arn : null
}

output "launch_template_id" {
  description = "ID of the Launch Template (ASG mode only)"
  value       = var.use_auto_scaling ? aws_launch_template.controller[0].id : null
}

output "worker_token" {
  description = "Token for worker authentication"
  value       = random_string.worker_token.result
  sensitive   = true
}

output "auth_method_id" {
  description = "ID of the password auth method"
  value       = data.local_file.auth_method_id.content
}

output "storage_bucket" {
  description = "S3 bucket for Boundary storage"
  value       = aws_s3_bucket.storage.bucket
}

output "logs_group" {
  description = "CloudWatch Logs group for controller logs"
  value       = aws_cloudwatch_log_group.controller.name
}
