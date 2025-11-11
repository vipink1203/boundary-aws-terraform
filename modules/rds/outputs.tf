output "db_instance_id" {
  description = "The RDS instance ID"
  value       = aws_db_instance.boundary.id
}

output "db_instance_arn" {
  description = "The ARN of the RDS instance"
  value       = aws_db_instance.boundary.arn
}

output "db_instance_endpoint" {
  description = "The connection endpoint in address:port format"
  value       = aws_db_instance.boundary.endpoint
}

output "db_instance_address" {
  description = "The hostname of the RDS instance"
  value       = aws_db_instance.boundary.address
}

output "db_instance_port" {
  description = "The database port"
  value       = aws_db_instance.boundary.port
}

output "db_instance_name" {
  description = "The database name"
  value       = aws_db_instance.boundary.db_name
}

output "db_instance_username" {
  description = "The master username for the database"
  value       = aws_db_instance.boundary.username
  sensitive   = true
}

output "db_instance_resource_id" {
  description = "The RDS Resource ID of this instance"
  value       = aws_db_instance.boundary.resource_id
}

output "db_subnet_group_id" {
  description = "The db subnet group name"
  value       = aws_db_subnet_group.boundary.id
}

output "db_subnet_group_arn" {
  description = "The ARN of the db subnet group"
  value       = aws_db_subnet_group.boundary.arn
}

output "db_parameter_group_id" {
  description = "The db parameter group id"
  value       = aws_db_parameter_group.boundary.id
}

output "db_parameter_group_arn" {
  description = "The ARN of the db parameter group"
  value       = aws_db_parameter_group.boundary.arn
}

output "kms_key_id" {
  description = "The KMS key ID used for encryption"
  value       = var.create_kms_key ? aws_kms_key.rds[0].id : var.kms_key_id
}

output "kms_key_arn" {
  description = "The KMS key ARN used for encryption"
  value       = var.create_kms_key ? aws_kms_key.rds[0].arn : null
}

output "read_replica_endpoints" {
  description = "The connection endpoints of read replicas"
  value       = var.create_read_replica ? aws_db_instance.read_replica[*].endpoint : []
}

output "read_replica_addresses" {
  description = "The hostnames of read replicas"
  value       = var.create_read_replica ? aws_db_instance.read_replica[*].address : []
}

output "enhanced_monitoring_role_arn" {
  description = "The ARN of the enhanced monitoring IAM role"
  value       = var.enable_enhanced_monitoring ? aws_iam_role.enhanced_monitoring[0].arn : null
}

output "backup_vault_arn" {
  description = "The ARN of the backup vault"
  value       = var.enable_aws_backup ? aws_backup_vault.boundary_db[0].arn : null
}

output "backup_plan_id" {
  description = "The ID of the backup plan"
  value       = var.enable_aws_backup ? aws_backup_plan.boundary_db[0].id : null
}

output "cloudwatch_alarm_ids" {
  description = "CloudWatch alarm IDs"
  value = {
    cpu         = var.create_cloudwatch_alarms ? aws_cloudwatch_metric_alarm.database_cpu[0].id : null
    memory      = var.create_cloudwatch_alarms ? aws_cloudwatch_metric_alarm.database_memory[0].id : null
    storage     = var.create_cloudwatch_alarms ? aws_cloudwatch_metric_alarm.database_storage[0].id : null
    connections = var.create_cloudwatch_alarms ? aws_cloudwatch_metric_alarm.database_connections[0].id : null
  }
}
