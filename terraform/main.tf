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
}
