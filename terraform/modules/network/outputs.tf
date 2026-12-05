output "vpc_id" {
  value = aws_vpc.this.id
}

output "vpc_cidr" {
  value = aws_vpc.this.cidr_block
}

output "public_subnet_ids" {
  value = aws_subnet.public[*].id
}

output "app_subnet_ids" {
  value = aws_subnet.app[*].id
}

output "db_subnet_ids" {
  value = aws_subnet.db[*].id
}

output "app_route_table_ids" {
  value = aws_route_table.app[*].id
}

output "s3_endpoint_prefix_list_id" {
  description = "Prefix list of S3 addresses, usable in security group egress rules."
  value       = aws_vpc_endpoint.s3.prefix_list_id
}

output "nat_public_ip" {
  value = aws_eip.nat[0].public_ip
}

output "web_subnet_ids" {
  description = "Private web tier subnets (plan B only). Empty in plan A."
  value       = aws_subnet.web[*].id
}
