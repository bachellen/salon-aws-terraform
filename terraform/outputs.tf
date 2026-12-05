output "vpc_id" {
  value = module.network.vpc_id
}

output "public_subnet_ids" {
  value = module.network.public_subnet_ids
}

output "app_subnet_ids" {
  value = module.network.app_subnet_ids
}

output "web_subnet_ids" {
  description = "PLAN B: private web tier subnets. Empty in plan A."
  value       = module.network.web_subnet_ids
}

output "db_subnet_ids" {
  value = module.network.db_subnet_ids
}

output "nat_gateway_public_ip" {
  description = "All outbound internet traffic from the private app tier leaves from this IP."
  value       = module.network.nat_public_ip
}

output "alb_security_group_id" {
  value = module.security.alb_security_group_id
}

output "app_security_group_id" {
  value = module.security.app_security_group_id
}

output "db_security_group_id" {
  value = module.security.db_security_group_id
}

output "db_address" {
  value = module.database.db_address
}

output "db_master_secret_arn" {
  value = module.database.db_master_secret_arn
}

output "django_secret_arn" {
  value = module.security.django_secret_arn
}

output "alb_dns_name" {
  description = "Test directly: https://<this>/health (self-signed: curl -k)."
  value       = module.compute.alb_dns_name
}

output "asg_name" {
  value = module.compute.asg_name
}

output "site_bucket_name" {
  description = "Used by scripts/deploy-frontend.sh in the app repository."
  value       = module.storage.site_bucket_name
}

output "cloudfront_distribution_id" {
  description = "Used by scripts/deploy-frontend.sh for the cache invalidation. Empty in plan B."
  value       = var.enable_cloudfront ? module.edge[0].distribution_id : ""
}


output "app_url" {
  description = "Public URL of the application."
  value       = var.enable_cloudfront ? "https://${module.edge[0].domain_name}" : "https://${module.compute.alb_dns_name}"
}

output "web_asg_name" {
  description = "PLAN B: web tier Auto Scaling group (scripts/deploy-frontend.sh syncs it). Empty in plan A."
  value       = var.enable_cloudfront ? "" : module.web[0].asg_name
}

output "alarm_names" {
  description = "CloudWatch alarms (CloudWatch > Alarms)."
  value       = module.observability.alarm_names
}

output "cloudtrail_bucket" {
  value = module.observability.cloudtrail_bucket
}

output "cloudtrail_log_group" {
  value = module.observability.cloudtrail_log_group
}
