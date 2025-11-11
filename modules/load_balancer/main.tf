# Production-Grade Application Load Balancer for HashiCorp Boundary

# S3 Bucket for ALB Access Logs
resource "aws_s3_bucket" "alb_logs" {
  count  = var.enable_access_logs ? 1 : 0
  bucket = "${var.name}-alb-logs"

  tags = merge(
    var.common_tags,
    {
      Name        = "${var.name}-alb-logs"
      Purpose     = "ALB Access Logs"
      Environment = var.environment
    }
  )
}

resource "aws_s3_bucket_lifecycle_configuration" "alb_logs" {
  count  = var.enable_access_logs ? 1 : 0
  bucket = aws_s3_bucket.alb_logs[0].id

  rule {
    id     = "delete-old-logs"
    status = "Enabled"

    expiration {
      days = var.access_logs_retention_days
    }
  }
}

resource "aws_s3_bucket_public_access_block" "alb_logs" {
  count  = var.enable_access_logs ? 1 : 0
  bucket = aws_s3_bucket.alb_logs[0].id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_policy" "alb_logs" {
  count  = var.enable_access_logs ? 1 : 0
  bucket = aws_s3_bucket.alb_logs[0].id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Principal = {
          AWS = "arn:aws:iam::${data.aws_elb_service_account.main[0].id}:root"
        }
        Action   = "s3:PutObject"
        Resource = "${aws_s3_bucket.alb_logs[0].arn}/*"
      }
    ]
  })
}

data "aws_elb_service_account" "main" {
  count = var.enable_access_logs ? 1 : 0
}

# Application Load Balancer
resource "aws_lb" "boundary" {
  name               = var.name
  internal           = var.internal
  load_balancer_type = "application"
  security_groups    = [var.security_group_id]
  subnets            = var.public_subnet_ids

  enable_deletion_protection = var.enable_deletion_protection
  enable_cross_zone_load_balancing = true
  enable_http2                     = true
  enable_waf_fail_open             = false
  drop_invalid_header_fields       = true

  dynamic "access_logs" {
    for_each = var.enable_access_logs ? [1] : []
    content {
      bucket  = aws_s3_bucket.alb_logs[0].bucket
      enabled = true
    }
  }

  tags = merge(
    var.common_tags,
    {
      Name        = var.name
      Environment = var.environment
    }
  )
}

# WAF Web ACL Association (Optional)
resource "aws_wafv2_web_acl_association" "boundary" {
  count        = var.enable_waf ? 1 : 0
  resource_arn = aws_lb.boundary.arn
  web_acl_arn  = var.waf_acl_arn
}

# Target Group for Controller API/UI with Enhanced Health Checks
resource "aws_lb_target_group" "controller_api" {
  name     = "${var.name}-controller-api"
  port     = 9200
  protocol = "HTTPS"
  vpc_id   = var.vpc_id

  deregistration_delay = var.deregistration_delay

  health_check {
    enabled             = true
    protocol            = "HTTPS"
    path                = var.controller_health_check_path
    port                = "9200"
    healthy_threshold   = var.healthy_threshold
    unhealthy_threshold = var.unhealthy_threshold
    timeout             = var.health_check_timeout
    interval            = var.health_check_interval
    matcher             = "200-299"
  }

  stickiness {
    type            = "lb_cookie"
    cookie_duration = var.session_stickiness_duration
    enabled         = var.enable_stickiness
  }

  tags = merge(
    var.common_tags,
    {
      Name        = "${var.name}-controller-api-tg"
      Environment = var.environment
    }
  )

  lifecycle {
    create_before_destroy = true
  }
}

# Target Group for Worker Proxy
resource "aws_lb_target_group" "worker_proxy" {
  name     = "${var.name}-worker-proxy"
  port     = 9202
  protocol = "HTTPS"
  vpc_id   = var.vpc_id

  deregistration_delay = var.deregistration_delay

  health_check {
    enabled             = true
    protocol            = "HTTPS"
    path                = var.worker_health_check_path
    port                = "9202"
    healthy_threshold   = var.healthy_threshold
    unhealthy_threshold = var.unhealthy_threshold
    timeout             = var.health_check_timeout
    interval            = var.health_check_interval
    matcher             = "200-499" # Workers may return various status codes
  }

  stickiness {
    type            = "lb_cookie"
    cookie_duration = var.session_stickiness_duration
    enabled         = var.enable_stickiness
  }

  tags = merge(
    var.common_tags,
    {
      Name        = "${var.name}-worker-proxy-tg"
      Environment = var.environment
    }
  )

  lifecycle {
    create_before_destroy = true
  }
}

# Target Group Attachments for Auto Scaling Groups (managed by ASG) or Standalone Instances
resource "aws_lb_target_group_attachment" "controller" {
  count            = var.use_auto_scaling ? 0 : (var.controller_instance_id != null ? 1 : 0)
  target_group_arn = aws_lb_target_group.controller_api.arn
  target_id        = var.controller_instance_id
  port             = 9200
}

resource "aws_lb_target_group_attachment" "worker" {
  count            = var.use_auto_scaling ? 0 : (var.worker_instance_id != null ? 1 : 0)
  target_group_arn = aws_lb_target_group.worker_proxy.arn
  target_id        = var.worker_instance_id
  port             = 9202
}

# HTTPS Listener for Controller API/UI
resource "aws_lb_listener" "controller_api" {
  load_balancer_arn = aws_lb.boundary.arn
  port              = 9200
  protocol          = "HTTPS"
  ssl_policy        = var.ssl_policy
  certificate_arn   = var.certificate_arn != null ? var.certificate_arn : aws_acm_certificate.boundary[0].arn

  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.controller_api.arn
  }

  tags = merge(
    var.common_tags,
    {
      Name        = "${var.name}-controller-listener"
      Environment = var.environment
    }
  )
}

# HTTPS Listener for Worker Proxy
resource "aws_lb_listener" "worker_proxy" {
  load_balancer_arn = aws_lb.boundary.arn
  port              = 9202
  protocol          = "HTTPS"
  ssl_policy        = var.ssl_policy
  certificate_arn   = var.certificate_arn != null ? var.certificate_arn : aws_acm_certificate.boundary[0].arn

  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.worker_proxy.arn
  }

  tags = merge(
    var.common_tags,
    {
      Name        = "${var.name}-worker-proxy-listener"
      Environment = var.environment
    }
  )
}

# HTTPS Listeners for Worker On-Demand Ports (9000-9099)
resource "aws_lb_listener" "worker_ports" {
  count = var.worker_port_count

  load_balancer_arn = aws_lb.boundary.arn
  port              = var.worker_port_start + count.index
  protocol          = "HTTPS"
  ssl_policy        = var.ssl_policy
  certificate_arn   = var.certificate_arn != null ? var.certificate_arn : aws_acm_certificate.boundary[0].arn

  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.worker_proxy.arn
  }

  tags = merge(
    var.common_tags,
    {
      Name        = "${var.name}-worker-port-${var.worker_port_start + count.index}"
      Environment = var.environment
    }
  )
}

# Self-Signed Certificate (Optional - only if certificate_arn not provided)
resource "tls_private_key" "boundary" {
  count     = var.certificate_arn == null ? 1 : 0
  algorithm = "RSA"
  rsa_bits  = 4096
}

resource "tls_self_signed_cert" "boundary" {
  count           = var.certificate_arn == null ? 1 : 0
  private_key_pem = tls_private_key.boundary[0].private_key_pem

  subject {
    common_name  = var.domain_name
    organization = var.organization_name
  }

  validity_period_hours = 8760 # 1 year

  allowed_uses = [
    "key_encipherment",
    "digital_signature",
    "server_auth",
  ]
}

resource "aws_acm_certificate" "boundary" {
  count           = var.certificate_arn == null ? 1 : 0
  private_key     = tls_private_key.boundary[0].private_key_pem
  certificate_body = tls_self_signed_cert.boundary[0].cert_pem

  tags = merge(
    var.common_tags,
    {
      Name        = "${var.name}-certificate"
      Environment = var.environment
    }
  )

  lifecycle {
    create_before_destroy = true
  }
}

# CloudWatch Alarms for ALB
resource "aws_cloudwatch_metric_alarm" "unhealthy_hosts" {
  count               = var.create_cloudwatch_alarms ? 1 : 0
  alarm_name          = "${var.name}-unhealthy-hosts"
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = "2"
  metric_name         = "UnHealthyHostCount"
  namespace           = "AWS/ApplicationELB"
  period              = "60"
  statistic           = "Average"
  threshold           = "0"
  alarm_description   = "Alert when unhealthy hosts detected"
  alarm_actions       = var.alarm_actions

  dimensions = {
    LoadBalancer = aws_lb.boundary.arn_suffix
    TargetGroup  = aws_lb_target_group.controller_api.arn_suffix
  }

  tags = merge(
    var.common_tags,
    {
      Name        = "${var.name}-unhealthy-hosts-alarm"
      Environment = var.environment
    }
  )
}

resource "aws_cloudwatch_metric_alarm" "target_response_time" {
  count               = var.create_cloudwatch_alarms ? 1 : 0
  alarm_name          = "${var.name}-high-response-time"
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = "2"
  metric_name         = "TargetResponseTime"
  namespace           = "AWS/ApplicationELB"
  period              = "60"
  statistic           = "Average"
  threshold           = var.target_response_time_threshold
  alarm_description   = "Alert when target response time is high"
  alarm_actions       = var.alarm_actions

  dimensions = {
    LoadBalancer = aws_lb.boundary.arn_suffix
  }

  tags = merge(
    var.common_tags,
    {
      Name        = "${var.name}-response-time-alarm"
      Environment = var.environment
    }
  )
}

resource "aws_cloudwatch_metric_alarm" "alb_5xx_errors" {
  count               = var.create_cloudwatch_alarms ? 1 : 0
  alarm_name          = "${var.name}-5xx-errors"
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = "2"
  metric_name         = "HTTPCode_Target_5XX_Count"
  namespace           = "AWS/ApplicationELB"
  period              = "60"
  statistic           = "Sum"
  threshold           = var.error_5xx_threshold
  alarm_description   = "Alert when 5XX errors are high"
  alarm_actions       = var.alarm_actions

  dimensions = {
    LoadBalancer = aws_lb.boundary.arn_suffix
  }

  tags = merge(
    var.common_tags,
    {
      Name        = "${var.name}-5xx-errors-alarm"
      Environment = var.environment
    }
  )
}
