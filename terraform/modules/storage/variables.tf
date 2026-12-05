variable "name" {
  description = "Name prefix, e.g. salon-prod."
  type        = string
}

variable "noncurrent_version_days" {
  description = "How long previous versions of site files are kept (rollback window)."
  type        = number
  default     = 30
}

variable "cloudfront_enabled" {
  description = "false (plan B): this module also writes the bucket policy (TLS only)."
  type        = bool
  default     = true
}
