# Create IAM role for Boundary worker
resource "aws_iam_role" "worker" {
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
resource "aws_iam_instance_profile" "worker" {
  name = "${var.name}-profile"
  role = aws_iam_role.worker.name
}

# Launch Template for Auto Scaling Group
resource "aws_launch_template" "worker" {
  count         = var.use_auto_scaling ? 1 : 0
  name_prefix   = "${var.name}-lt-"
  image_id      = var.ami_id
  instance_type = var.instance_type
  key_name      = var.ssh_key_name

  iam_instance_profile {
    arn = aws_iam_instance_profile.worker.arn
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

  user_data = base64encode(templatefile("${path.module}/templates/worker_user_data.tmpl", {
    boundary_version         = var.boundary_version
    boundary_license         = var.boundary_license
    controller_token         = var.controller_generated_token
    worker_name              = var.name
  }))

  lifecycle {
    create_before_destroy = true
  }
}

# Auto Scaling Group for Workers
resource "aws_autoscaling_group" "worker" {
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
    id      = aws_launch_template.worker[0].id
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
  autoscaling_group_name = aws_autoscaling_group.worker[0].name
}

resource "aws_autoscaling_policy" "scale_down" {
  count                  = var.use_auto_scaling && var.enable_autoscaling_policies ? 1 : 0
  name                   = "${var.name}-scale-down"
  scaling_adjustment     = -1
  adjustment_type        = "ChangeInCapacity"
  cooldown               = 300
  autoscaling_group_name = aws_autoscaling_group.worker[0].name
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
    AutoScalingGroupName = aws_autoscaling_group.worker[0].name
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
    AutoScalingGroupName = aws_autoscaling_group.worker[0].name
  }

  alarm_description = "Scale down if CPU is below ${var.cpu_low_threshold}%"
  alarm_actions     = [aws_autoscaling_policy.scale_down[0].arn]
}

# Create worker EC2 instance (legacy mode when ASG is disabled)
resource "aws_instance" "worker" {
  count                  = var.use_auto_scaling ? 0 : 1
  ami                    = var.ami_id
  instance_type          = var.instance_type
  subnet_id              = var.subnet_ids[0]
  vpc_security_group_ids = [var.security_group_id]
  key_name               = var.ssh_key_name
  iam_instance_profile   = aws_iam_instance_profile.worker.name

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

  user_data = templatefile("${path.module}/templates/worker_user_data.tmpl", {
    boundary_version         = var.boundary_version
    boundary_license         = var.boundary_license
    controller_token         = var.controller_generated_token
    worker_name              = var.name
  })

  lifecycle {
    create_before_destroy = true
  }
}

# Allocate Elastic IP (standalone mode only)
resource "aws_eip" "worker" {
  count  = var.use_auto_scaling ? 0 : 1
  domain = "vpc"

  tags = merge(
    var.common_tags,
    {
      Name = "${var.name}-eip"
    }
  )
}

# Associate Elastic IP with worker (standalone mode only)
resource "aws_eip_association" "worker" {
  count         = var.use_auto_scaling ? 0 : 1
  instance_id   = aws_instance.worker[0].id
  allocation_id = aws_eip.worker[0].id
}

# Create CloudWatch Log Group for worker logs
resource "aws_cloudwatch_log_group" "worker" {
  name              = "/boundary/worker/${var.name}"
  retention_in_days = 30
  
  tags = var.common_tags
}
