output "dns_name" {
  description = "DNS name of the load balancer"
  value       = aws_lb.boundary.dns_name
}

output "zone_id" {
  description = "Hosted zone ID of the load balancer"
  value       = aws_lb.boundary.zone_id
}

output "load_balancer_arn" {
  description = "ARN of the load balancer"
  value       = aws_lb.boundary.arn
}

output "load_balancer_arn_suffix" {
  description = "ARN suffix of the load balancer"
  value       = aws_lb.boundary.arn_suffix
}

output "controller_target_group_arn" {
  description = "ARN of the controller target group"
  value       = aws_lb_target_group.controller_api.arn
}

output "controller_target_group_arn_suffix" {
  description = "ARN suffix of the controller target group"
  value       = aws_lb_target_group.controller_api.arn_suffix
}

output "worker_target_group_arn" {
  description = "ARN of the worker target group"
  value       = aws_lb_target_group.worker_proxy.arn
}

output "worker_target_group_arn_suffix" {
  description = "ARN suffix of the worker target group"
  value       = aws_lb_target_group.worker_proxy.arn_suffix
}

output "certificate_arn" {
  description = "ARN of the SSL certificate"
  value       = var.certificate_arn != null ? var.certificate_arn : aws_acm_certificate.boundary[0].arn
}

output "access_logs_bucket" {
  description = "S3 bucket for ALB access logs"
  value       = var.enable_access_logs ? aws_s3_bucket.alb_logs[0].bucket : null
}

output "boundary_endpoint_url" {
  description = "HTTPS endpoint URL for Boundary (controller)"
  value       = "https://${aws_lb.boundary.dns_name}:9200"
}

output "worker_proxy_url" {
  description = "HTTPS endpoint URL for Boundary worker proxy"
  value       = "https://${aws_lb.boundary.dns_name}:9202"
}
