output "vpc_id" {
  value = module.network.vpc_id
}

output "public_subnet_ids" {
  value = module.network.public_subnet_ids
}

output "app_subnet_ids" {
  value = module.network.app_subnet_ids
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
