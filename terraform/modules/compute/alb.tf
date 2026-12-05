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
resource "aws_lb_target_group" "app" {
  name                 = "${var.name}-app-tg"
  vpc_id               = var.vpc_id
  port                 = 80 # Nginx on the instances (private subnets, ALB -> app hop)
  protocol             = "HTTP"
  target_type          = "instance"
  deregistration_delay = 30 # let in-flight requests finish when an instance is removed

  health_check {
    path                = var.health_check_path # shallow: 200 without touching the database
    interval            = 30
    timeout             = 5
    healthy_threshold   = 2
    unhealthy_threshold = 2
    matcher             = "200"
  }
}

# Listener: HTTPS 443 with the imported certificate, or HTTP 80 (fallback).
resource "aws_lb_listener" "app" {
  load_balancer_arn = aws_lb.this.arn
  port              = var.alb_listener_port
  protocol          = var.alb_listener_port == 443 ? "HTTPS" : "HTTP"
  ssl_policy        = var.alb_listener_port == 443 ? "ELBSecurityPolicy-TLS13-1-2-2021-06" : null
  certificate_arn   = var.alb_listener_port == 443 ? var.alb_certificate_arn : null

  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.app.arn
  }

  lifecycle {
    precondition {
      condition     = var.alb_listener_port != 443 || var.alb_certificate_arn != null
      error_message = "alb_listener_port = 443 needs alb_certificate_arn."
    }
  }
}

resource "aws_wafv2_web_acl_association" "alb" {
  resource_arn = aws_lb.this.arn
  web_acl_arn  = var.waf_web_acl_arn
}
