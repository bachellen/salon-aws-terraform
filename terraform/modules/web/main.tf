# WEB TIER (plan B, while the AWS account waits for CloudFront verification):
# its own Auto Scaling group of small x86 instances (t2.micro), separate from the API servers.
# Nginx serves the React build, copied from the private S3 site bucket.
#
#   ALB --/api/*-----> API target group (compute module)
#       --everything--> web target group (this module)

locals {
  log_prefix = "/${replace(var.name, "-", "/")}" # salon-prod -> /salon/prod
}

# x86 image: the web tier runs on t2 (1 vCPU), the API tier on Graviton t4g (ARM, 2 vCPUs).
data "aws_ssm_parameter" "al2023_x86_64" {
  name = "/aws/service/ami-amazon-linux-latest/al2023-ami-kernel-default-x86_64"
}

resource "aws_cloudwatch_log_group" "web" {
  for_each          = toset(["web-nginx-access", "web-nginx-error"])
  name              = "${local.log_prefix}/${each.key}"
  retention_in_days = var.log_retention_days
}

resource "aws_lb_target_group" "web" {
  name                 = "${var.name}-web-tg"
  vpc_id               = var.vpc_id
  port                 = 443 # HTTPS to Nginx (self-signed certificate, not validated by the ALB)
  protocol             = "HTTPS"
  target_type          = "instance"
  deregistration_delay = 30

  health_check {
    protocol            = "HTTPS"
    path                = "/health" # answered by Nginx itself
    interval            = 30
    timeout             = 5
    healthy_threshold   = 2
    unhealthy_threshold = 2
    matcher             = "200"
  }
}

resource "aws_launch_template" "web" {
  name                   = "${var.name}-web-lt"
  description            = "Salon web tier (Nginx + React build), app ref ${var.app_git_ref}"
  image_id               = data.aws_ssm_parameter.al2023_x86_64.insecure_value # an AMI ID, not a secret
  instance_type          = var.instance_types[0]                               # overridden by the ASG's type list below
  vpc_security_group_ids = [var.security_group_id]
  update_default_version = true

  iam_instance_profile {
    arn = aws_iam_instance_profile.web.arn
  }

  # IMDSv2 only.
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
    app_repo_url = var.app_repo_url
    app_git_ref  = var.app_git_ref
    region       = var.region
    site_bucket  = var.site_bucket_name
    log_prefix   = local.log_prefix
  }))

  tag_specifications {
    resource_type = "instance"
    tags          = { Name = "${var.name}-web" }
  }
  tag_specifications {
    resource_type = "volume"
    tags          = { Name = "${var.name}-web-root" }
  }
}

resource "aws_autoscaling_group" "web" {
  name                = "${var.name}-web-asg"
  vpc_zone_identifier = var.subnet_ids # spread across both AZs
  min_size            = var.min_size
  max_size            = var.max_size
  desired_capacity    = var.desired_capacity
  target_group_arns   = [aws_lb_target_group.web.arn]


  health_check_type         = "ELB"
  health_check_grace_period = 300 # boot + nginx install + first S3 sync
  default_instance_warmup   = 120

  # Instance types: t2.micro first, t2.small if an AZ has no t2.micro capacity, so both AZs
  # always get a server. Both have 1 vCPU: with the 8 vCPU account quota, 2 web (2 vCPUs) +
  # 2 API (4 vCPUs) leave 2 vCPUs free for rolling deploys and AZ rebalancing.
  mixed_instances_policy {
    launch_template {
      launch_template_specification {
        launch_template_id = aws_launch_template.web.id
        version            = aws_launch_template.web.latest_version
      }
      dynamic "override" {
        for_each = var.instance_types
        content {
          instance_type = override.value
        }
      }
    }
    instances_distribution {
      on_demand_allocation_strategy            = "prioritized" # list order = preference
      on_demand_base_capacity                  = 0
      on_demand_percentage_above_base_capacity = 100 # on-demand only, no Spot
    }
  }

  # Rolling replacement when the launch template, instance types or subnets change, ONE
  # instance at a time (the 8 vCPU account quota leaves no room to start new ones first).
  instance_refresh {
    strategy = "Rolling"
    triggers = ["vpc_zone_identifier"]
    preferences {
      min_healthy_percentage = 50
      max_healthy_percentage = 100
      instance_warmup        = 120
    }
  }

  enabled_metrics = [
    "GroupMinSize", "GroupMaxSize", "GroupDesiredCapacity",
    "GroupInServiceInstances", "GroupPendingInstances", "GroupTerminatingInstances",
    "GroupTotalInstances",
  ]

  tag {
    key                 = "Name"
    value               = "${var.name}-web"
    propagate_at_launch = true
  }

  lifecycle {
    ignore_changes = [desired_capacity]
  }

  depends_on = [aws_cloudwatch_log_group.web, aws_iam_role_policy.web]
}

# Scales independently of the API: keep average CPU of the web tier near the target.
resource "aws_autoscaling_policy" "cpu" {
  name                   = "${var.name}-web-cpu-target-tracking"
  autoscaling_group_name = aws_autoscaling_group.web.name
  policy_type            = "TargetTrackingScaling"

  target_tracking_configuration {
    predefined_metric_specification {
      predefined_metric_type = "ASGAverageCPUUtilization"
    }
    target_value = var.cpu_target_percent
  }
}
