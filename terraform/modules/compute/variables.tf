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

variable "public_subnet_ids" {
  description = "ALB subnets (one per AZ)."
  type        = list(string)
}

variable "app_subnet_ids" {
  description = "Private subnets for the EC2 instances (one per AZ)."
  type        = list(string)
}

variable "alb_security_group_id" {
  type = string
}

variable "app_security_group_id" {
  type = string
}

# ---------- Load balancer ----------
variable "alb_listener_port" {
  description = "443 = HTTPS listener with alb_certificate_arn; 80 = HTTP listener."
  type        = number
}

variable "alb_certificate_arn" {
  description = "ACM certificate for the HTTPS listener (required when alb_listener_port = 443)."
  type        = string
  default     = null
}

variable "waf_web_acl_arn" {
  description = "Regional WAF web ACL to associate with the ALB."
  type        = string
}

variable "health_check_path" {
  type    = string
  default = "/health"
}

# ---------- Instances ----------
variable "instance_type" {
  type    = string
  default = "t4g.small"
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
  description = "Target tracking: keep the group's average CPU near this value."
  type        = number
  default     = 60
}

variable "root_volume_gb" {
  type    = number
  default = 8
}

# ---------- Application ----------
variable "app_repo_url" {
  description = "Public Git repository of the application (cloned at boot, no credentials)."
  type        = string
}

variable "app_git_ref" {
  description = "Exact commit SHA to deploy. Changing it rolls the Auto Scaling group (instance refresh)."
  type        = string
}

variable "db_host" {
  type = string
}

variable "db_port" {
  type    = number
  default = 5432
}

variable "db_name" {
  type = string
}

variable "db_secret_arn" {
  description = "RDS-managed master secret (username/password)."
  type        = string
}

variable "django_secret_arn" {
  type = string
}

variable "frontend_url" {
  description = "Public origin for CSRF (Django admin), e.g. https://dxxxx.cloudfront.net. Empty in plan B."
  type        = string
  default     = ""
}

variable "extra_allowed_hosts" {
  description = "Host names accepted by Django besides the ALB DNS name (e.g. the CloudFront domain)."
  type        = list(string)
  default     = []
}

variable "log_retention_days" {
  type    = number
  default = 30
}

variable "web_target_group_arn" {
  description = "PLAN B: target group of the separate web tier. The listener sends /api/* to the API servers and everything else there."
  type        = string
  default     = null
}

variable "route_pages_to_web" {
  description = "PLAN B: true when web_target_group_arn is set (a plain bool, known at plan time)."
  type        = bool
  default     = false
}
