# Application Load Balancer in the two public subnets, spreading requests over the
# healthy instances in both AZs. Protected by the regional WAF web ACL and Shield Standard.

resource "aws_lb" "this" {
  name               = "${var.name}-alb"
  load_balancer_type = "application"
  internal           = false
  subnets            = var.public_subnet_ids
  security_groups    = [var.alb_security_group_id]

  drop_invalid_header_fields = true # reject malformed headers (request smuggling defence)
  idle_timeout               = 60   # Nginx keepalive is 65 s, longer than this on purpose
  # Off so the teardown runbook works in one step; production would turn it on.
  enable_deletion_protection = false
}

# Instances register here; the ALB only sends traffic to targets that pass /health.
# HTTPS to the instances: Nginx has a self-signed certificate (the ALB does not validate it).
# Port and protocol cannot change in place, so a new target group (new name) is created
# before the old one is deleted.
resource "aws_lb_target_group" "app" {
  name                 = "${var.name}-app-https-tg"
  vpc_id               = var.vpc_id
  port                 = 443
  protocol             = "HTTPS"
  target_type          = "instance"
  deregistration_delay = 30 # let in-flight requests finish when an instance is removed

  health_check {
    protocol            = "HTTPS"
    path                = var.health_check_path # shallow: 200 without touching the database
    interval            = 30
    timeout             = 5
    healthy_threshold   = 2
    unhealthy_threshold = 2
    matcher             = "200"
  }

  lifecycle {
    create_before_destroy = true
  }
}

# Listener: HTTPS 443 with the imported certificate, or HTTP 80 (fallback).
resource "aws_lb_listener" "app" {
  load_balancer_arn = aws_lb.this.arn
  port              = var.alb_listener_port
  protocol          = var.alb_listener_port == 443 ? "HTTPS" : "HTTP"
  ssl_policy        = var.alb_listener_port == 443 ? "ELBSecurityPolicy-TLS13-1-2-2021-06" : null
  certificate_arn   = var.alb_listener_port == 443 ? var.alb_certificate_arn : null

  # Plan A: everything here is API traffic from CloudFront. Plan B: pages go to the web tier
  # by default, and the rule below sends /api/* to the API servers.
  default_action {
    type             = "forward"
    target_group_arn = var.route_pages_to_web ? var.web_target_group_arn : aws_lb_target_group.app.arn
  }

  lifecycle {
    precondition {
      condition     = var.alb_listener_port != 443 || var.alb_certificate_arn != null
      error_message = "alb_listener_port = 443 needs alb_certificate_arn."
    }
  }
}

# PLAN B only: path-based routing between the two tiers.
resource "aws_lb_listener_rule" "api" {
  count        = var.route_pages_to_web ? 1 : 0
  listener_arn = aws_lb_listener.app.arn
  priority     = 10

  condition {
    path_pattern {
      values = ["/api/*"]
    }
  }

  action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.app.arn
  }
}

resource "aws_wafv2_web_acl_association" "alb" {
  resource_arn = aws_lb.this.arn
  web_acl_arn  = var.waf_web_acl_arn
}
