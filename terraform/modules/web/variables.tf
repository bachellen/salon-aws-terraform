variable "name" {
  description = "Name prefix, e.g. salon-prod."
  type        = string
}

variable "region" {
  type = string
}

variable "vpc_id" {
  type = string
}

variable "subnet_ids" {
  description = "Private subnets (one per AZ) for the web instances."
  type        = list(string)
}

variable "security_group_id" {
  description = "Web tier security group: HTTPS from the ALB only."
  type        = string
}

variable "instance_types" {
  description = "Preferred first; later ones are used when an AZ lacks capacity for the first."
  type        = list(string)
  default     = ["t2.micro", "t2.small"]
}

variable "min_size" {
  type    = number
  default = 2
}

variable "desired_capacity" {
  type    = number
  default = 2
}

variable "max_size" {
  type    = number
  default = 4
}

variable "cpu_target_percent" {
  type    = number
  default = 60
}

variable "root_volume_gb" {
  type    = number
  default = 8
}

variable "app_repo_url" {
  description = "Public Git repository with frontend/deploy/ (Nginx config, sync script, installer)."
  type        = string
}

variable "app_git_ref" {
  description = "Exact commit of the app repository to install."
  type        = string
}

variable "site_bucket_name" {
  description = "Private S3 bucket holding the React build."
  type        = string
}

variable "site_bucket_arn" {
  type = string
}

variable "log_retention_days" {
  type    = number
  default = 30
}
