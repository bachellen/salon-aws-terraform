locals {
  name = "${var.project}-${var.environment}" # prefix for resource names, e.g. salon-prod-vpc
}

# Phase 2: VPC, six subnets in two AZs, internet and NAT gateways, routing, NACLs, S3 endpoint.
module "network" {
  source = "./modules/network"

  name                = local.name
  region              = var.region
  vpc_cidr            = var.vpc_cidr
  azs                 = var.azs
  public_subnet_cidrs = var.public_subnet_cidrs
  app_subnet_cidrs    = var.app_subnet_cidrs
  db_subnet_cidrs     = var.db_subnet_cidrs
  alb_listener_port   = var.alb_listener_port
}

# Phase 3: chained security groups, WAF web ACLs (CloudFront + ALB), Django secret.
module "security" {
  source = "./modules/security"

  name              = local.name
  vpc_id            = module.network.vpc_id
  alb_listener_port = var.alb_listener_port
  waf_rate_limit    = var.waf_rate_limit
}

# Phase 3: RDS PostgreSQL 17, Multi-AZ, encrypted, private, automated backups + PITR.
module "database" {
  source = "./modules/database"

  name                     = local.name
  db_subnet_ids            = module.network.db_subnet_ids
  db_security_group_id     = module.security.db_security_group_id
  instance_class           = var.db_instance_class
  allocated_storage_gb     = var.db_allocated_storage_gb
  max_allocated_storage_gb = var.db_max_allocated_storage_gb
  multi_az                 = var.db_multi_az
  backup_retention_days    = var.db_backup_retention_days
  deletion_protection      = var.db_deletion_protection
  log_retention_days       = var.log_retention_days
}
