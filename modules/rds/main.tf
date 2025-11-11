# Production-Grade RDS PostgreSQL Module for HashiCorp Boundary
# Multi-AZ deployment with automated backups, encryption, and monitoring

# DB Subnet Group
resource "aws_db_subnet_group" "boundary" {
  name       = "${var.name_prefix}-db-subnet-group"
  subnet_ids = var.subnet_ids

  tags = merge(
    var.tags,
    {
      Name        = "${var.name_prefix}-db-subnet-group"
      Environment = var.environment
    }
  )
}

# DB Parameter Group
resource "aws_db_parameter_group" "boundary" {
  name   = "${var.name_prefix}-pg-params"
  family = var.parameter_group_family

  dynamic "parameter" {
    for_each = var.parameters
    content {
      name         = parameter.value.name
      value        = parameter.value.value
      apply_method = lookup(parameter.value, "apply_method", "immediate")
    }
  }

  tags = merge(
    var.tags,
    {
      Name        = "${var.name_prefix}-pg-params"
      Environment = var.environment
    }
  )

  lifecycle {
    create_before_destroy = true
  }
}

# Enhanced Monitoring IAM Role
resource "aws_iam_role" "enhanced_monitoring" {
  count = var.enable_enhanced_monitoring ? 1 : 0
  name  = "${var.name_prefix}-rds-enhanced-monitoring"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = "sts:AssumeRole"
        Effect = "Allow"
        Principal = {
          Service = "monitoring.rds.amazonaws.com"
        }
      }
    ]
  })

  tags = merge(
    var.tags,
    {
      Name        = "${var.name_prefix}-rds-enhanced-monitoring"
      Environment = var.environment
    }
  )
}

resource "aws_iam_role_policy_attachment" "enhanced_monitoring" {
  count      = var.enable_enhanced_monitoring ? 1 : 0
  role       = aws_iam_role.enhanced_monitoring[0].name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AmazonRDSEnhancedMonitoringRole"
}

# KMS Key for RDS Encryption
resource "aws_kms_key" "rds" {
  count                   = var.create_kms_key ? 1 : 0
  description             = "KMS key for RDS encryption - ${var.name_prefix}"
  deletion_window_in_days = var.kms_key_deletion_window
  enable_key_rotation     = true

  tags = merge(
    var.tags,
    {
      Name        = "${var.name_prefix}-rds-kms-key"
      Environment = var.environment
    }
  )
}

resource "aws_kms_alias" "rds" {
  count         = var.create_kms_key ? 1 : 0
  name          = "alias/${var.name_prefix}-rds"
  target_key_id = aws_kms_key.rds[0].key_id
}

# RDS Instance (Primary)
resource "aws_db_instance" "boundary" {
  identifier     = "${var.name_prefix}-db"
  engine         = "postgres"
  engine_version = var.engine_version

  # Instance Configuration
  instance_class        = var.instance_class
  allocated_storage     = var.allocated_storage
  max_allocated_storage = var.max_allocated_storage
  storage_type          = var.storage_type
  iops                  = var.storage_type == "io1" || var.storage_type == "io2" ? var.iops : null
  storage_encrypted     = true
  kms_key_id            = var.create_kms_key ? aws_kms_key.rds[0].arn : var.kms_key_id

  # Database Configuration
  db_name  = var.database_name
  username = var.master_username
  password = var.master_password
  port     = var.database_port

  # High Availability
  multi_az               = var.multi_az
  db_subnet_group_name   = aws_db_subnet_group.boundary.name
  vpc_security_group_ids = var.vpc_security_group_ids
  publicly_accessible    = false

  # Backup Configuration
  backup_retention_period   = var.backup_retention_period
  backup_window             = var.backup_window
  maintenance_window        = var.maintenance_window
  copy_tags_to_snapshot     = true
  skip_final_snapshot       = var.skip_final_snapshot
  final_snapshot_identifier = var.skip_final_snapshot ? null : "${var.name_prefix}-final-snapshot-${formatdate("YYYY-MM-DD-hhmm", timestamp())}"
  deletion_protection       = var.deletion_protection

  # Monitoring and Logging
  enabled_cloudwatch_logs_exports = var.enabled_cloudwatch_logs_exports
  monitoring_interval             = var.enable_enhanced_monitoring ? var.monitoring_interval : 0
  monitoring_role_arn             = var.enable_enhanced_monitoring ? aws_iam_role.enhanced_monitoring[0].arn : null
  performance_insights_enabled    = var.enable_performance_insights
  performance_insights_kms_key_id = var.enable_performance_insights && var.create_kms_key ? aws_kms_key.rds[0].arn : var.performance_insights_kms_key_id
  performance_insights_retention_period = var.enable_performance_insights ? var.performance_insights_retention : null

  # Parameter Group
  parameter_group_name = aws_db_parameter_group.boundary.name

  # Auto Minor Version Upgrade
  auto_minor_version_upgrade = var.auto_minor_version_upgrade

  # Apply changes immediately or during maintenance window
  apply_immediately = var.apply_immediately

  tags = merge(
    var.tags,
    {
      Name        = "${var.name_prefix}-primary-db"
      Environment = var.environment
      Type        = "primary"
    }
  )

  lifecycle {
    ignore_changes = [
      final_snapshot_identifier,
      password
    ]
  }
}

# Read Replica (Optional)
resource "aws_db_instance" "read_replica" {
  count              = var.create_read_replica ? var.read_replica_count : 0
  identifier         = "${var.name_prefix}-db-replica-${count.index + 1}"
  replicate_source_db = aws_db_instance.boundary.identifier

  # Instance Configuration
  instance_class        = var.read_replica_instance_class
  allocated_storage     = var.allocated_storage
  max_allocated_storage = var.max_allocated_storage
  storage_type          = var.storage_type
  iops                  = var.storage_type == "io1" || var.storage_type == "io2" ? var.iops : null

  # High Availability
  multi_az               = false # Read replicas are in different AZs by default
  publicly_accessible    = false
  vpc_security_group_ids = var.vpc_security_group_ids

  # Monitoring and Logging
  enabled_cloudwatch_logs_exports = var.enabled_cloudwatch_logs_exports
  monitoring_interval             = var.enable_enhanced_monitoring ? var.monitoring_interval : 0
  monitoring_role_arn             = var.enable_enhanced_monitoring ? aws_iam_role.enhanced_monitoring[0].arn : null
  performance_insights_enabled    = var.enable_performance_insights
  performance_insights_kms_key_id = var.enable_performance_insights && var.create_kms_key ? aws_kms_key.rds[0].arn : var.performance_insights_kms_key_id

  # Auto Minor Version Upgrade
  auto_minor_version_upgrade = var.auto_minor_version_upgrade

  # Apply changes immediately or during maintenance window
  apply_immediately = var.apply_immediately

  skip_final_snapshot = true

  tags = merge(
    var.tags,
    {
      Name        = "${var.name_prefix}-read-replica-${count.index + 1}"
      Environment = var.environment
      Type        = "read-replica"
    }
  )
}

# CloudWatch Alarms
resource "aws_cloudwatch_metric_alarm" "database_cpu" {
  count               = var.create_cloudwatch_alarms ? 1 : 0
  alarm_name          = "${var.name_prefix}-db-cpu-utilization"
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = "2"
  metric_name         = "CPUUtilization"
  namespace           = "AWS/RDS"
  period              = "300"
  statistic           = "Average"
  threshold           = var.cpu_utilization_threshold
  alarm_description   = "This metric monitors RDS CPU utilization"
  alarm_actions       = var.alarm_actions

  dimensions = {
    DBInstanceIdentifier = aws_db_instance.boundary.id
  }

  tags = merge(
    var.tags,
    {
      Name        = "${var.name_prefix}-db-cpu-alarm"
      Environment = var.environment
    }
  )
}

resource "aws_cloudwatch_metric_alarm" "database_memory" {
  count               = var.create_cloudwatch_alarms ? 1 : 0
  alarm_name          = "${var.name_prefix}-db-freeable-memory"
  comparison_operator = "LessThanThreshold"
  evaluation_periods  = "2"
  metric_name         = "FreeableMemory"
  namespace           = "AWS/RDS"
  period              = "300"
  statistic           = "Average"
  threshold           = var.freeable_memory_threshold
  alarm_description   = "This metric monitors RDS freeable memory"
  alarm_actions       = var.alarm_actions

  dimensions = {
    DBInstanceIdentifier = aws_db_instance.boundary.id
  }

  tags = merge(
    var.tags,
    {
      Name        = "${var.name_prefix}-db-memory-alarm"
      Environment = var.environment
    }
  )
}

resource "aws_cloudwatch_metric_alarm" "database_storage" {
  count               = var.create_cloudwatch_alarms ? 1 : 0
  alarm_name          = "${var.name_prefix}-db-free-storage"
  comparison_operator = "LessThanThreshold"
  evaluation_periods  = "2"
  metric_name         = "FreeStorageSpace"
  namespace           = "AWS/RDS"
  period              = "300"
  statistic           = "Average"
  threshold           = var.free_storage_threshold
  alarm_description   = "This metric monitors RDS free storage space"
  alarm_actions       = var.alarm_actions

  dimensions = {
    DBInstanceIdentifier = aws_db_instance.boundary.id
  }

  tags = merge(
    var.tags,
    {
      Name        = "${var.name_prefix}-db-storage-alarm"
      Environment = var.environment
    }
  )
}

resource "aws_cloudwatch_metric_alarm" "database_connections" {
  count               = var.create_cloudwatch_alarms ? 1 : 0
  alarm_name          = "${var.name_prefix}-db-connections"
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = "2"
  metric_name         = "DatabaseConnections"
  namespace           = "AWS/RDS"
  period              = "300"
  statistic           = "Average"
  threshold           = var.database_connections_threshold
  alarm_description   = "This metric monitors RDS database connections"
  alarm_actions       = var.alarm_actions

  dimensions = {
    DBInstanceIdentifier = aws_db_instance.boundary.id
  }

  tags = merge(
    var.tags,
    {
      Name        = "${var.name_prefix}-db-connections-alarm"
      Environment = var.environment
    }
  )
}

# Automated Snapshots via AWS Backup (Optional)
resource "aws_backup_vault" "boundary_db" {
  count = var.enable_aws_backup ? 1 : 0
  name  = "${var.name_prefix}-db-backup-vault"

  tags = merge(
    var.tags,
    {
      Name        = "${var.name_prefix}-db-backup-vault"
      Environment = var.environment
    }
  )
}

resource "aws_backup_plan" "boundary_db" {
  count = var.enable_aws_backup ? 1 : 0
  name  = "${var.name_prefix}-db-backup-plan"

  rule {
    rule_name         = "daily_backup"
    target_vault_name = aws_backup_vault.boundary_db[0].name
    schedule          = var.backup_schedule

    lifecycle {
      delete_after = var.backup_lifecycle_delete_after
    }
  }

  tags = merge(
    var.tags,
    {
      Name        = "${var.name_prefix}-db-backup-plan"
      Environment = var.environment
    }
  )
}

resource "aws_iam_role" "aws_backup" {
  count = var.enable_aws_backup ? 1 : 0
  name  = "${var.name_prefix}-aws-backup-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = "sts:AssumeRole"
        Effect = "Allow"
        Principal = {
          Service = "backup.amazonaws.com"
        }
      }
    ]
  })

  tags = merge(
    var.tags,
    {
      Name        = "${var.name_prefix}-aws-backup-role"
      Environment = var.environment
    }
  )
}

resource "aws_iam_role_policy_attachment" "aws_backup" {
  count      = var.enable_aws_backup ? 1 : 0
  policy_arn = "arn:aws:iam::aws:policy/service-role/AWSBackupServiceRolePolicyForBackup"
  role       = aws_iam_role.aws_backup[0].name
}

resource "aws_backup_selection" "boundary_db" {
  count        = var.enable_aws_backup ? 1 : 0
  name         = "${var.name_prefix}-db-backup-selection"
  iam_role_arn = aws_iam_role.aws_backup[0].arn
  plan_id      = aws_backup_plan.boundary_db[0].id

  resources = [
    aws_db_instance.boundary.arn
  ]
}
