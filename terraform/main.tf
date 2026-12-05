locals {
  name = "${var.project}-${var.environment}" # prefix for resource names, e.g. salon-prod-vpc
}

# Phase 2: VPC, six subnets in two AZs (eight in plan B: + web tier), internet and NAT gateways,
# routing, NACLs, S3 endpoint.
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

  # Plan B: private subnets for the separate web tier.
  create_web_subnets = !var.enable_cloudfront
  web_subnet_cidrs   = var.web_subnet_cidrs
}

# Phase 3: chained security groups, WAF web ACLs (CloudFront + ALB), Django secret.
module "security" {
  source = "./modules/security"

  name              = local.name
  vpc_id            = module.network.vpc_id
  alb_listener_port = var.alb_listener_port
  waf_rate_limit    = var.waf_rate_limit
  enable_cloudfront = var.enable_cloudfront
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

# Phase 4: ALB (+ WAF), launch template, Auto Scaling group 2-4 x t4g.small, instance role.
module "compute" {
  source = "./modules/compute"

  name                  = local.name
  region                = var.region
  vpc_id                = module.network.vpc_id
  public_subnet_ids     = module.network.public_subnet_ids
  app_subnet_ids        = module.network.app_subnet_ids
  alb_security_group_id = module.security.alb_security_group_id
  app_security_group_id = module.security.app_security_group_id
  alb_listener_port     = var.alb_listener_port
  alb_certificate_arn   = var.alb_certificate_arn
  waf_web_acl_arn       = module.security.waf_alb_web_acl_arn

  instance_type      = var.instance_type
  min_size           = var.asg_min_size
  desired_capacity   = var.asg_desired_capacity
  max_size           = var.asg_max_size
  cpu_target_percent = var.asg_cpu_target_percent

  app_repo_url      = var.app_repo_url
  app_git_ref       = var.app_git_ref
  db_host           = module.database.db_address
  db_name           = module.database.db_name
  db_secret_arn     = module.database.db_master_secret_arn
  django_secret_arn = module.security.django_secret_arn
  # Plan A: set by hand after CloudFront exists (CloudFront depends on the ALB, so the ALB's
  # instances cannot depend on CloudFront). Plan B: empty, the page and API share the ALB origin.
  frontend_url       = var.frontend_url
  log_retention_days = var.log_retention_days

  # Plan B: pages go to the separate web tier, /api/* stays on these API servers.
  route_pages_to_web   = !var.enable_cloudfront
  web_target_group_arn = var.enable_cloudfront ? null : module.web[0].target_group_arn
}

# PLAN B only: separate web tier (its own ASG) serving the React build from the private bucket.
module "web" {
  source = "./modules/web"
  count  = var.enable_cloudfront ? 0 : 1

  name              = local.name
  region            = var.region
  vpc_id            = module.network.vpc_id
  subnet_ids        = module.network.web_subnet_ids # own private subnets, own NACL
  security_group_id = module.security.web_security_group_id

  instance_types     = var.web_instance_types
  min_size           = var.web_asg_min_size
  desired_capacity   = var.web_asg_desired_capacity
  max_size           = var.web_asg_max_size
  cpu_target_percent = var.asg_cpu_target_percent

  app_repo_url       = var.app_repo_url
  app_git_ref        = var.app_git_ref
  site_bucket_name   = module.storage.site_bucket_name
  site_bucket_arn    = module.storage.site_bucket_arn
  log_retention_days = var.log_retention_days
}

# Phase 5: private S3 bucket for the React build (read by CloudFront in plan A, by the web
# tier in plan B).
module "storage" {
  source             = "./modules/storage"
  name               = local.name
  cloudfront_enabled = var.enable_cloudfront
}

# Phase 5: CloudFront (S3 + ALB origins), Origin Access Control, SPA function, WAF.
# Not created in plan B (account not yet verified for CloudFront).
module "edge" {
  source = "./modules/edge"
  count  = var.enable_cloudfront ? 1 : 0

  name                             = local.name
  site_bucket_name                 = module.storage.site_bucket_name
  site_bucket_arn                  = module.storage.site_bucket_arn
  site_bucket_regional_domain_name = module.storage.site_bucket_regional_domain_name
  alb_dns_name                     = module.compute.alb_dns_name
  alb_listener_port                = var.alb_listener_port
  waf_web_acl_arn                  = module.security.waf_cloudfront_web_acl_arn
}

# The edge module gained "count" for plan B; keep existing state addresses.
moved {
  from = module.edge
  to   = module.edge[0]
}

# Phase 6: CloudWatch alarms (no SNS: visible in the console) and a multi-Region CloudTrail
# to S3 + CloudWatch Logs. Backups are in the database (7 days + PITR) and storage (S3
# versioning) modules.
module "observability" {
  source = "./modules/observability"

  name           = local.name
  alb_arn_suffix = module.compute.alb_arn_suffix
  target_groups = merge(
    { api = module.compute.target_group_arn_suffix },
    var.enable_cloudfront ? {} : { web = module.web[0].target_group_arn_suffix },
  )
  asg_names = merge(
    { api = module.compute.asg_name },
    var.enable_cloudfront ? {} : { web = module.web[0].asg_name },
  )
  db_instance_id          = module.database.db_instance_id
  db_allocated_storage_gb = var.db_allocated_storage_gb
  log_retention_days      = var.log_retention_days
}

# The web subnets' S3 routes moved into the endpoint's own route_table_ids list (network module);
# forget the old separate association resources without deleting the routes.
removed {
  from = module.network.aws_vpc_endpoint_route_table_association.web_s3
  lifecycle {
    destroy = false
  }
}
