variable "name" {
  description = "Name prefix, e.g. salon-prod."
  type        = string
}

variable "noncurrent_version_days" {
  description = "How long previous versions of site files are kept (rollback window)."
  type        = number
  default     = 30
}
