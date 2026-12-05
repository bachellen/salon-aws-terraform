# Network ACLs: a stateless firewall at the SUBNET boundary, one per tier.
# Security groups (stateful, per resource) are the main control; NACLs are a second layer.
# Because NACLs are stateless, every allowed connection also needs a rule for its RETURN
# traffic, which arrives on an ephemeral port (1024-65535). Anything not allowed is denied
# by the final implicit "*" rule.

locals {
  ephemeral_from = 1024
  ephemeral_to   = 65535
}

# ---------------- Public tier (ALB, NAT gateway) ----------------
resource "aws_network_acl" "public" {
  vpc_id     = aws_vpc.this.id
  subnet_ids = aws_subnet.public[*].id
  tags       = { Name = "${var.name}-nacl-public" }

  # IN: the ALB listener port from the internet / CloudFront: 443 (HTTPS) or 80 (HTTP fallback).
  ingress {
    rule_no    = 100
    action     = "allow"
    protocol   = "tcp"
    cidr_block = "0.0.0.0/0"
    from_port  = var.alb_listener_port
    to_port    = var.alb_listener_port
  }
  # IN: return traffic for connections the NAT gateway opened to the internet.
  ingress {
    rule_no    = 120
    action     = "allow"
    protocol   = "tcp"
    cidr_block = "0.0.0.0/0"
    from_port  = local.ephemeral_from
    to_port    = local.ephemeral_to
  }
  # IN: anything from inside the VPC (app servers going out through the NAT, and their
  # responses to the ALB).
  ingress {
    rule_no    = 130
    action     = "allow"
    protocol   = "-1"
    cidr_block = var.vpc_cidr
    from_port  = 0
    to_port    = 0
  }

  # OUT: the NAT gateway forwards HTTPS to the internet (packages, AWS APIs, GitHub, PyPI).
  egress {
    rule_no    = 100
    action     = "allow"
    protocol   = "tcp"
    cidr_block = "0.0.0.0/0"
    from_port  = 443
    to_port    = 443
  }
  # OUT: responses from the ALB to clients / CloudFront (ephemeral ports).
  egress {
    rule_no    = 110
    action     = "allow"
    protocol   = "tcp"
    cidr_block = "0.0.0.0/0"
    from_port  = local.ephemeral_from
    to_port    = local.ephemeral_to
  }
  # OUT: anything into the VPC (ALB -> app servers, NAT -> responses to app servers).
  egress {
    rule_no    = 120
    action     = "allow"
    protocol   = "-1"
    cidr_block = var.vpc_cidr
    from_port  = 0
    to_port    = 0
  }
}

# ---------------- App tier (EC2) ----------------
resource "aws_network_acl" "app" {
  vpc_id     = aws_vpc.this.id
  subnet_ids = aws_subnet.app[*].id
  tags       = { Name = "${var.name}-nacl-app" }

  # IN: HTTPS (Nginx, self-signed) only from the public subnets, where the ALB lives.
  dynamic "ingress" {
    for_each = var.public_subnet_cidrs
    content {
      rule_no    = 100 + ingress.key
      action     = "allow"
      protocol   = "tcp"
      cidr_block = ingress.value
      from_port  = 443
      to_port    = 443
    }
  }
  # IN: return traffic for connections the servers opened (AWS APIs, S3, RDS, internet).
  ingress {
    rule_no    = 110
    action     = "allow"
    protocol   = "tcp"
    cidr_block = "0.0.0.0/0"
    from_port  = local.ephemeral_from
    to_port    = local.ephemeral_to
  }

  # OUT: HTTPS anywhere (Systems Manager, Secrets Manager, CloudWatch, S3, packages).
  egress {
    rule_no    = 100
    action     = "allow"
    protocol   = "tcp"
    cidr_block = "0.0.0.0/0"
    from_port  = 443
    to_port    = 443
  }
  # OUT: PostgreSQL only to the database subnets.
  dynamic "egress" {
    for_each = var.db_subnet_cidrs
    content {
      rule_no    = 110 + egress.key
      action     = "allow"
      protocol   = "tcp"
      cidr_block = egress.value
      from_port  = 5432
      to_port    = 5432
    }
  }
  # OUT: responses to the ALB (ephemeral ports) in the public subnets.
  dynamic "egress" {
    for_each = var.public_subnet_cidrs
    content {
      rule_no    = 120 + egress.key
      action     = "allow"
      protocol   = "tcp"
      cidr_block = egress.value
      from_port  = local.ephemeral_from
      to_port    = local.ephemeral_to
    }
  }
}

# ---------------- Database tier (RDS) ----------------
resource "aws_network_acl" "db" {
  vpc_id     = aws_vpc.this.id
  subnet_ids = aws_subnet.db[*].id
  tags       = { Name = "${var.name}-nacl-db" }

  # IN: PostgreSQL only from the app subnets.
  dynamic "ingress" {
    for_each = var.app_subnet_cidrs
    content {
      rule_no    = 100 + ingress.key
      action     = "allow"
      protocol   = "tcp"
      cidr_block = ingress.value
      from_port  = 5432
      to_port    = 5432
    }
  }
  # IN: traffic between the two database subnets (RDS primary and standby).
  dynamic "ingress" {
    for_each = var.db_subnet_cidrs
    content {
      rule_no    = 110 + ingress.key
      action     = "allow"
      protocol   = "-1"
      cidr_block = ingress.value
      from_port  = 0
      to_port    = 0
    }
  }

  # OUT: responses to the app servers (ephemeral ports).
  dynamic "egress" {
    for_each = var.app_subnet_cidrs
    content {
      rule_no    = 100 + egress.key
      action     = "allow"
      protocol   = "tcp"
      cidr_block = egress.value
      from_port  = local.ephemeral_from
      to_port    = local.ephemeral_to
    }
  }
  dynamic "egress" {
    for_each = var.db_subnet_cidrs
    content {
      rule_no    = 110 + egress.key
      action     = "allow"
      protocol   = "-1"
      cidr_block = egress.value
      from_port  = 0
      to_port    = 0
    }
  }
}

# ---------------- Web tier (PLAN B only) ----------------
# Like the app tier, but with NO path to the database subnets.
resource "aws_network_acl" "web" {
  count      = var.create_web_subnets ? 1 : 0
  vpc_id     = aws_vpc.this.id
  subnet_ids = aws_subnet.web[*].id
  tags       = { Name = "${var.name}-nacl-web" }

  # IN: HTTPS (Nginx, self-signed) only from the public subnets, where the ALB lives.
  dynamic "ingress" {
    for_each = var.public_subnet_cidrs
    content {
      rule_no    = 100 + ingress.key
      action     = "allow"
      protocol   = "tcp"
      cidr_block = ingress.value
      from_port  = 443
      to_port    = 443
    }
  }
  # IN: return traffic for connections the servers opened (S3, SSM, CloudWatch, packages).
  ingress {
    rule_no    = 110
    action     = "allow"
    protocol   = "tcp"
    cidr_block = "0.0.0.0/0"
    from_port  = local.ephemeral_from
    to_port    = local.ephemeral_to
  }

  # OUT: HTTPS anywhere (S3, Systems Manager, CloudWatch, packages, GitHub).
  egress {
    rule_no    = 100
    action     = "allow"
    protocol   = "tcp"
    cidr_block = "0.0.0.0/0"
    from_port  = 443
    to_port    = 443
  }
  # OUT: responses to the ALB (ephemeral ports) in the public subnets.
  dynamic "egress" {
    for_each = var.public_subnet_cidrs
    content {
      rule_no    = 120 + egress.key
      action     = "allow"
      protocol   = "tcp"
      cidr_block = egress.value
      from_port  = local.ephemeral_from
      to_port    = local.ephemeral_to
    }
  }
}
