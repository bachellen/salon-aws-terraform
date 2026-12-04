variable "name" {
  description = "Name prefix, e.g. salon-prod."
  type        = string
}

variable "db_subnet_ids" {
  description = "Private database subnets, one per AZ (primary in one, standby in the other)."
  type        = list(string)
}

variable "db_security_group_id" {
  type = string
}

variable "engine_version" {
  description = "Major version only; minor versions are upgraded automatically in the maintenance window."
  type        = string
  default     = "17"
}

variable "instance_class" {
  type    = string
  default = "db.t4g.small"
}

variable "allocated_storage_gb" {
  type    = number
  default = 20
}

variable "max_allocated_storage_gb" {
  description = "Storage autoscaling ceiling: RDS grows the disk automatically up to this size."
  type        = number
  default     = 100
}

variable "multi_az" {
  description = "Synchronous standby in the second AZ with automatic failover."
  type        = bool
  default     = true
}

variable "backup_retention_days" {
  description = "Automated backups + point-in-time recovery window. RDS API default is only 1; max 35."
  type        = number
  default     = 7
}

variable "deletion_protection" {
  description = "Must be set to false (and applied) before the database can be destroyed."
  type        = bool
  default     = true
}

variable "skip_final_snapshot" {
  description = "false = take a final snapshot on destroy (kept, and billed, until deleted by hand)."
  type        = bool
  default     = false
}

variable "log_retention_days" {
  type    = number
  default = 30
}
