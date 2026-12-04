output "db_instance_id" {
  value = aws_db_instance.this.identifier
}

output "db_address" {
  description = "Endpoint hostname (same before and after a Multi-AZ failover)."
  value       = aws_db_instance.this.address
}

output "db_port" {
  value = aws_db_instance.this.port
}

output "db_name" {
  value = aws_db_instance.this.db_name
}

output "db_master_secret_arn" {
  description = "RDS-managed secret holding username and password."
  value       = aws_db_instance.this.master_user_secret[0].secret_arn
}
