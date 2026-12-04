# Security groups: stateful firewalls attached to resources, CHAINED by group ID:
#
#   internet/CloudFront --443 (or 80)--> [alb-sg] --80--> [app-sg] --5432--> [db-sg]
#
# ALB -> app stays HTTP 80: TLS ends at the ALB and that hop never leaves the private subnets.
#
# Each tier accepts traffic only from the group in front of it, so even an address inside
# the VPC cannot reach the database unless it is an app server. Stateful: return traffic
# is allowed automatically (unlike NACLs).

resource "aws_security_group" "alb" {
  name        = "${var.name}-alb-sg"
  description = "Application Load Balancer: traffic from the internet (CloudFront)"
  vpc_id      = var.vpc_id
  tags        = { Name = "${var.name}-alb-sg" }
}

resource "aws_security_group" "app" {
  name        = "${var.name}-app-sg"
  description = "App servers: HTTP from the ALB only"
  vpc_id      = var.vpc_id
  tags        = { Name = "${var.name}-app-sg" }
}

resource "aws_security_group" "db" {
  name        = "${var.name}-db-sg"
  description = "RDS PostgreSQL: 5432 from the app servers only"
  vpc_id      = var.vpc_id
  tags        = { Name = "${var.name}-db-sg" }
}

# ---------- ALB ----------
# Open to the internet because CloudFront's addresses change. Future improvement: use the
# AWS-managed prefix list "com.amazonaws.global.cloudfront.origin-facing" instead of 0.0.0.0/0
# so only CloudFront can reach the ALB.
resource "aws_vpc_security_group_ingress_rule" "alb_in" {
  security_group_id = aws_security_group.alb.id
  description       = var.alb_listener_port == 443 ? "HTTPS from CloudFront / internet" : "HTTP from CloudFront / internet"
  ip_protocol       = "tcp"
  from_port         = var.alb_listener_port
  to_port           = var.alb_listener_port
  cidr_ipv4         = "0.0.0.0/0"
}

resource "aws_vpc_security_group_egress_rule" "alb_to_app" {
  security_group_id            = aws_security_group.alb.id
  description                  = "Forward requests and health checks to app servers"
  ip_protocol                  = "tcp"
  from_port                    = var.app_port
  to_port                      = var.app_port
  referenced_security_group_id = aws_security_group.app.id
}

# ---------- App servers ----------
resource "aws_vpc_security_group_ingress_rule" "app_from_alb" {
  security_group_id            = aws_security_group.app.id
  description                  = "HTTP from the ALB only"
  ip_protocol                  = "tcp"
  from_port                    = var.app_port
  to_port                      = var.app_port
  referenced_security_group_id = aws_security_group.alb.id
}

resource "aws_vpc_security_group_egress_rule" "app_https_out" {
  security_group_id = aws_security_group.app.id
  description       = "HTTPS out: SSM, Secrets Manager, CloudWatch, S3, packages, GitHub, PyPI"
  ip_protocol       = "tcp"
  from_port         = 443
  to_port           = 443
  cidr_ipv4         = "0.0.0.0/0"
}

resource "aws_vpc_security_group_egress_rule" "app_to_db" {
  security_group_id            = aws_security_group.app.id
  description                  = "PostgreSQL to the database only"
  ip_protocol                  = "tcp"
  from_port                    = var.db_port
  to_port                      = var.db_port
  referenced_security_group_id = aws_security_group.db.id
}

# ---------- Database ----------
# No egress rules at all: the database never starts connections.
resource "aws_vpc_security_group_ingress_rule" "db_from_app" {
  security_group_id            = aws_security_group.db.id
  description                  = "PostgreSQL from app servers only"
  ip_protocol                  = "tcp"
  from_port                    = var.db_port
  to_port                      = var.db_port
  referenced_security_group_id = aws_security_group.app.id
}
