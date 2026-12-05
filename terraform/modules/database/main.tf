# RDS PostgreSQL, Multi-AZ, private, encrypted, password managed by RDS in Secrets Manager.

locals {
  identifier = "${var.name}-db"
}

# Which subnets RDS may use: the two private database subnets (one per AZ).
resource "aws_db_subnet_group" "this" {
  name        = "${var.name}-db-subnets"
  description = "Private database subnets in two AZs"
  subnet_ids  = var.db_subnet_ids
}

resource "aws_db_parameter_group" "this" {
  name        = "${var.name}-postgres17"
  family      = "postgres17"
  description = "Salon PostgreSQL 17 settings"

  # Reject unencrypted client connections (the app connects with sslmode=require).
  # RDS stores this static parameter as "pending-reboot"; declaring it avoids a perpetual diff.
  # (1 is already the PostgreSQL 15+ default on RDS, so it is enforced from the first boot.)
  parameter {
    name         = "rds.force_ssl"
    value        = "1"
    apply_method = "pending-reboot"
  }
  # Log statements slower than 1 second: visible in CloudWatch Logs.
  parameter {
    name  = "log_min_duration_statement"
    value = "1000"
  }
}

# Create the log group ourselves so it gets a 30-day retention (RDS would create it with
# "never expire"). The name is fixed by RDS: /aws/rds/instance/<identifier>/<log type>.
resource "aws_cloudwatch_log_group" "postgresql" {
  name              = "/aws/rds/instance/${local.identifier}/postgresql"
  retention_in_days = var.log_retention_days
}

resource "aws_db_instance" "this" {
  identifier     = local.identifier
  engine         = "postgres"
  engine_version = var.engine_version
  instance_class = var.instance_class

  db_name  = "salon"
  username = "salon_admin"
  # RDS generates the master password, stores it in Secrets Manager (encrypted with KMS)
  # and rotates it every 7 days. Terraform never sees it; it is not in the state file.
  manage_master_user_password = true

  # Storage: gp3, encrypted at rest (AWS-managed KMS key), grows automatically.
  storage_type          = "gp3"
  allocated_storage     = var.allocated_storage_gb
  max_allocated_storage = var.max_allocated_storage_gb
  storage_encrypted     = true

  # Network: private subnets only, reachable only from the app security group.
  db_subnet_group_name   = aws_db_subnet_group.this.name
  vpc_security_group_ids = [var.db_security_group_id]
  publicly_accessible    = false
  port                   = 5432

  # High availability: synchronous standby in the other AZ, automatic failover (1-2 min),
  # the endpoint DNS name stays the same.
  multi_az = var.multi_az

  parameter_group_name       = aws_db_parameter_group.this.name
  auto_minor_version_upgrade = true

  # Backups: daily snapshot + transaction logs every 5 minutes = point-in-time restore
  # to any second inside the retention window (RPO target 15 minutes).
  backup_retention_period  = var.backup_retention_days
  backup_window            = "03:00-03:30"         # UTC, quiet hours
  maintenance_window       = "sun:04:00-sun:05:00" # UTC, after the backup window
  copy_tags_to_snapshot    = true
  delete_automated_backups = false # keep automated backups (until they expire) if the DB is deleted

  deletion_protection       = var.deletion_protection
  skip_final_snapshot       = var.skip_final_snapshot
  final_snapshot_identifier = "${local.identifier}-final"

  enabled_cloudwatch_logs_exports = ["postgresql", "upgrade"]

  depends_on = [aws_cloudwatch_log_group.postgresql]
}
