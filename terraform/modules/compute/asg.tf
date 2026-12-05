# Auto Scaling group of t4g.small (ARM) instances in the two private app subnets.
# Instances are stateless (no data on disk): any of them can be terminated and replaced.

locals {
  log_prefix = "/${replace(var.name, "-", "/")}" # salon-prod -> /salon/prod
}

# Latest Amazon Linux 2023 ARM image, published by AWS in a public SSM parameter.
# A new AMI changes the launch template; the instance refresh below then rolls it out.
data "aws_ssm_parameter" "al2023_arm64" {
  name = "/aws/service/ami-amazon-linux-latest/al2023-ami-kernel-default-arm64"
}

# App log groups, created here so they exist (with 30-day retention) before the
# CloudWatch agent on the first instance starts writing.
resource "aws_cloudwatch_log_group" "app" {
  for_each          = toset(["app", "nginx-access", "nginx-error"])
  name              = "${local.log_prefix}/${each.key}"
  retention_in_days = var.log_retention_days
}

resource "aws_launch_template" "app" {
  name                   = "${var.name}-app-lt"
  description            = "Salon API on Amazon Linux 2023 ARM, app ref ${var.app_git_ref}"
  image_id               = data.aws_ssm_parameter.al2023_arm64.insecure_value # an AMI ID, not a secret
  instance_type          = var.instance_type
  vpc_security_group_ids = [var.app_security_group_id]
  update_default_version = true

  iam_instance_profile {
    arn = aws_iam_instance_profile.app.arn
  }

  # IMDSv2 only: credentials can't be stolen through simple SSRF GET requests.
  metadata_options {
    http_endpoint               = "enabled"
    http_tokens                 = "required"
    http_put_response_hop_limit = 1
    instance_metadata_tags      = "disabled"
  }

  block_device_mappings {
    device_name = "/dev/xvda"
    ebs {
      volume_type           = "gp3"
      volume_size           = var.root_volume_gb
      encrypted             = true
      delete_on_termination = true
    }
  }

  # No key pair: shell access is through Session Manager only.

  user_data = base64encode(templatefile("${path.module}/templates/user-data.sh.tftpl", {
    app_repo_url      = var.app_repo_url
    app_git_ref       = var.app_git_ref
    region            = var.region
    db_host           = var.db_host
    db_port           = var.db_port
    db_name           = var.db_name
    db_secret_arn     = var.db_secret_arn
    django_secret_arn = var.django_secret_arn
    allowed_hosts     = join(",", concat([aws_lb.this.dns_name], var.extra_allowed_hosts))
    frontend_url      = var.frontend_url
    log_prefix        = local.log_prefix
  }))

  tag_specifications {
    resource_type = "instance"
    tags          = { Name = "${var.name}-app" }
  }
  tag_specifications {
    resource_type = "volume"
    tags          = { Name = "${var.name}-app-root" }
  }
}

resource "aws_autoscaling_group" "app" {
  name                = "${var.name}-app-asg"
  vpc_zone_identifier = var.app_subnet_ids # spread across both AZs
  min_size            = var.min_size
  max_size            = var.max_size
  desired_capacity    = var.desired_capacity
  target_group_arns   = [aws_lb_target_group.app.arn]


  # Replace instances that the ALB marks unhealthy, not only ones whose VM fails.
  health_check_type = "ELB"
  # Boot + package install + pip + migrations take a few minutes; don't judge before that.
  health_check_grace_period = 420
  default_instance_warmup   = 300

  launch_template {
    id      = aws_launch_template.app.id
    version = aws_launch_template.app.latest_version
  }

  # Rolling replacement whenever the launch template changes (new app_git_ref or AMI), ONE
  # instance at a time: the 8 vCPU account quota leaves no room to start a new instance first,
  # so one old instance leaves, its replacement starts, and the other AZ keeps serving.
  # With a higher quota: min 100 / max 200 (start new first, zero capacity loss).
  instance_refresh {
    strategy = "Rolling"
    preferences {
      min_healthy_percentage = 50
      max_healthy_percentage = 100
      instance_warmup        = 300
    }
  }

  # 1-minute group metrics (free): in-service, pending, desired... for dashboards and alarms.
  enabled_metrics = [
    "GroupMinSize", "GroupMaxSize", "GroupDesiredCapacity",
    "GroupInServiceInstances", "GroupPendingInstances", "GroupTerminatingInstances",
    "GroupTotalInstances",
  ]

  tag {
    key                 = "Name"
    value               = "${var.name}-app"
    propagate_at_launch = true
  }

  # Scaling changes desired_capacity at runtime; don't let the next apply reset it.
  lifecycle {
    ignore_changes = [desired_capacity]
  }

  depends_on = [aws_cloudwatch_log_group.app, aws_iam_role_policy.app]
}

# Target tracking: AWS adds/removes instances to keep average CPU near the target
# (it creates and manages the two CloudWatch alarms itself).
resource "aws_autoscaling_policy" "cpu" {
  name                   = "${var.name}-cpu-target-tracking"
  autoscaling_group_name = aws_autoscaling_group.app.name
  policy_type            = "TargetTrackingScaling"

  target_tracking_configuration {
    predefined_metric_specification {
      predefined_metric_type = "ASGAverageCPUUtilization"
    }
    target_value = var.cpu_target_percent
  }
}
