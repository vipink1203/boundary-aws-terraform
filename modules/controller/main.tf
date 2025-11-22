# Generate a random token for worker authentication
resource "random_string" "worker_token" {
  length  = 32
  special = false
}

# Create IAM role for Boundary controller
resource "aws_iam_role" "controller" {
  name = "${var.name}-role"
  
  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = "sts:AssumeRole"
        Effect = "Allow"
        Principal = {
          Service = "ec2.amazonaws.com"
        }
      }
    ]
  })
  
  tags = var.common_tags
}

# Create IAM instance profile
resource "aws_iam_instance_profile" "controller" {
  name = "${var.name}-profile"
  role = aws_iam_role.controller.name
}

# Create IAM policy for KMS access
resource "aws_iam_policy" "kms_access" {
  name        = "${var.name}-kms-access"
  description = "Allow Boundary controller to use KMS keys"
  
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = [
          "kms:Decrypt",
          "kms:Encrypt",
          "kms:DescribeKey"
        ]
        Effect   = "Allow"
        Resource = [
          var.root_kms_key_id,
          var.worker_auth_kms_key_id,
          var.recovery_kms_key_id
        ]
      }
    ]
  })
}

# Attach KMS policy to role
resource "aws_iam_role_policy_attachment" "kms_access" {
  role       = aws_iam_role.controller.name
  policy_arn = aws_iam_policy.kms_access.arn
}

# Launch Template for Auto Scaling Group
resource "aws_launch_template" "controller" {
  count         = var.use_auto_scaling ? 1 : 0
  name_prefix   = "${var.name}-lt-"
  image_id      = var.ami_id
  instance_type = var.instance_type
  key_name      = var.ssh_key_name

  iam_instance_profile {
    arn = aws_iam_instance_profile.controller.arn
  }

  vpc_security_group_ids = [var.security_group_id]

  block_device_mappings {
    device_name = "/dev/xvda"

    ebs {
      volume_size           = var.root_volume_size
      volume_type           = var.root_volume_type
      encrypted             = true
      delete_on_termination = true
    }
  }

  metadata_options {
    http_endpoint               = "enabled"
    http_tokens                 = "required"
    http_put_response_hop_limit = 1
  }

  monitoring {
    enabled = var.enable_detailed_monitoring
  }

  tag_specifications {
    resource_type = "instance"
    tags = merge(
      var.common_tags,
      {
        Name = "${var.name}-asg"
      }
    )
  }

  tag_specifications {
    resource_type = "volume"
    tags = merge(
      var.common_tags,
      {
        Name = "${var.name}-volume"
      }
    )
  }

  user_data = base64encode(templatefile("${path.module}/templates/controller_user_data.tmpl", {
    boundary_version       = var.boundary_version
    boundary_license       = var.boundary_license
    db_endpoint            = var.db_endpoint
    db_username            = var.db_username
    db_password            = var.db_password
    root_kms_key_id        = var.root_kms_key_id
    worker_auth_kms_key_id = var.worker_auth_kms_key_id
    recovery_kms_key_id    = var.recovery_kms_key_id
    worker_token           = random_string.worker_token.result
    initial_admin_username = var.initial_admin_username
    initial_admin_password = var.initial_admin_password
  }))

  lifecycle {
    create_before_destroy = true
  }
}

# Auto Scaling Group for Controllers
resource "aws_autoscaling_group" "controller" {
  count               = var.use_auto_scaling ? 1 : 0
  name_prefix         = "${var.name}-asg-"
  desired_capacity    = var.desired_capacity
  max_size            = var.max_size
  min_size            = var.min_size
  vpc_zone_identifier = var.subnet_ids
  health_check_type   = var.health_check_type
  health_check_grace_period = var.health_check_grace_period
  target_group_arns   = var.target_group_arns

  launch_template {
    id      = aws_launch_template.controller[0].id
    version = "$Latest"
  }

  enabled_metrics = var.enabled_metrics

  instance_refresh {
    strategy = "Rolling"
    preferences {
      min_healthy_percentage = 50
    }
  }

  tag {
    key                 = "Name"
    value               = "${var.name}-asg"
    propagate_at_launch = true
  }

  dynamic "tag" {
    for_each = var.common_tags
    content {
      key                 = tag.key
      value               = tag.value
      propagate_at_launch = true
    }
  }

  lifecycle {
    create_before_destroy = true
  }
}

# Auto Scaling Policies
resource "aws_autoscaling_policy" "scale_up" {
  count                  = var.use_auto_scaling && var.enable_autoscaling_policies ? 1 : 0
  name                   = "${var.name}-scale-up"
  scaling_adjustment     = 1
  adjustment_type        = "ChangeInCapacity"
  cooldown               = 300
  autoscaling_group_name = aws_autoscaling_group.controller[0].name
}

resource "aws_autoscaling_policy" "scale_down" {
  count                  = var.use_auto_scaling && var.enable_autoscaling_policies ? 1 : 0
  name                   = "${var.name}-scale-down"
  scaling_adjustment     = -1
  adjustment_type        = "ChangeInCapacity"
  cooldown               = 300
  autoscaling_group_name = aws_autoscaling_group.controller[0].name
}

# CloudWatch Alarms for Auto Scaling
resource "aws_cloudwatch_metric_alarm" "high_cpu" {
  count               = var.use_auto_scaling && var.enable_autoscaling_policies ? 1 : 0
  alarm_name          = "${var.name}-high-cpu"
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = "2"
  metric_name         = "CPUUtilization"
  namespace           = "AWS/EC2"
  period              = "300"
  statistic           = "Average"
  threshold           = var.cpu_high_threshold

  dimensions = {
    AutoScalingGroupName = aws_autoscaling_group.controller[0].name
  }

  alarm_description = "Scale up if CPU is above ${var.cpu_high_threshold}%"
  alarm_actions     = [aws_autoscaling_policy.scale_up[0].arn]
}

resource "aws_cloudwatch_metric_alarm" "low_cpu" {
  count               = var.use_auto_scaling && var.enable_autoscaling_policies ? 1 : 0
  alarm_name          = "${var.name}-low-cpu"
  comparison_operator = "LessThanThreshold"
  evaluation_periods  = "2"
  metric_name         = "CPUUtilization"
  namespace           = "AWS/EC2"
  period              = "300"
  statistic           = "Average"
  threshold           = var.cpu_low_threshold

  dimensions = {
    AutoScalingGroupName = aws_autoscaling_group.controller[0].name
  }

  alarm_description = "Scale down if CPU is below ${var.cpu_low_threshold}%"
  alarm_actions     = [aws_autoscaling_policy.scale_down[0].arn]
}

# Create controller EC2 instance (legacy mode when ASG is disabled)
resource "aws_instance" "controller" {
  count                  = var.use_auto_scaling ? 0 : 1
  ami                    = var.ami_id
  instance_type          = var.instance_type
  subnet_id              = var.subnet_ids[0]
  vpc_security_group_ids = [var.security_group_id]
  key_name               = var.ssh_key_name
  iam_instance_profile   = aws_iam_instance_profile.controller.name

  root_block_device {
    volume_size = var.root_volume_size
    volume_type = var.root_volume_type
    encrypted   = true
  }

  metadata_options {
    http_endpoint               = "enabled"
    http_tokens                 = "required"
    http_put_response_hop_limit = 1
  }

  monitoring = var.enable_detailed_monitoring

  tags = merge(
    var.common_tags,
    {
      Name = var.name
    }
  )

  user_data = templatefile("${path.module}/templates/controller_user_data.tmpl", {
    boundary_version       = var.boundary_version
    boundary_license       = var.boundary_license
    db_endpoint            = var.db_endpoint
    db_username            = var.db_username
    db_password            = var.db_password
    root_kms_key_id        = var.root_kms_key_id
    worker_auth_kms_key_id = var.worker_auth_kms_key_id
    recovery_kms_key_id    = var.recovery_kms_key_id
    worker_token           = random_string.worker_token.result
    initial_admin_username = var.initial_admin_username
    initial_admin_password = var.initial_admin_password
  })

  lifecycle {
    create_before_destroy = true
  }
}

# Create CloudWatch Log Group for controller logs
resource "aws_cloudwatch_log_group" "controller" {
  name              = "/boundary/controller/${var.name}"
  retention_in_days = 30
  
  tags = var.common_tags
}

# Create S3 bucket for file storage (optional)
resource "aws_s3_bucket" "storage" {
  bucket = "boundary-${var.name}-storage"
  
  tags = var.common_tags
}

resource "aws_s3_bucket_server_side_encryption_configuration" "storage" {
  bucket = aws_s3_bucket.storage.id
  
  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

# Store initial auth method ID in SSM parameter store
resource "aws_ssm_parameter" "auth_method_id" {
  name        = "/boundary/${var.name}/auth_method_id"
  description = "Auth method ID for password authentication"
  type        = "String"
  value       = "ampw_1234567890" # This is a placeholder, will be updated by controller
  
  tags = var.common_tags
}

# Local file for storing the auth method ID (for Terraform reference)
resource "local_file" "auth_method_id" {
  content  = "ampw_1234567890" # This is a placeholder, will be updated manually after deployment
  filename = "${path.module}/auth_method_id"
}

# Data source to read the auth method ID (for outputs)
data "local_file" "auth_method_id" {
  filename = "${path.module}/auth_method_id"
  depends_on = [local_file.auth_method_id]
}
