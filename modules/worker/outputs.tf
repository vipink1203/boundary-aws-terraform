output "instance_id" {
  description = "ID of the worker EC2 instance (standalone mode only)"
  value       = var.use_auto_scaling ? null : aws_instance.worker[0].id
}

output "private_ip" {
  description = "Private IP address of the worker (standalone mode only)"
  value       = var.use_auto_scaling ? null : aws_instance.worker[0].private_ip
}

output "public_ip" {
  description = "Public IP address of the worker from EIP (standalone mode only)"
  value       = var.use_auto_scaling ? null : aws_eip.worker[0].public_ip
}

output "elastic_ip_id" {
  description = "ID of the Elastic IP assigned to the worker (standalone mode only)"
  value       = var.use_auto_scaling ? null : aws_eip.worker[0].id
}

output "autoscaling_group_id" {
  description = "ID of the Auto Scaling Group (ASG mode only)"
  value       = var.use_auto_scaling ? aws_autoscaling_group.worker[0].id : null
}

output "autoscaling_group_arn" {
  description = "ARN of the Auto Scaling Group (ASG mode only)"
  value       = var.use_auto_scaling ? aws_autoscaling_group.worker[0].arn : null
}

output "launch_template_id" {
  description = "ID of the Launch Template (ASG mode only)"
  value       = var.use_auto_scaling ? aws_launch_template.worker[0].id : null
}

output "logs_group" {
  description = "CloudWatch Logs group for worker logs"
  value       = aws_cloudwatch_log_group.worker.name
}
