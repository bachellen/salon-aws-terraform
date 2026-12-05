# ---------- General ----------
variable "region" {
  description = "AWS Region for everything (fixed for this project)."
  type        = string
  default     = "us-east-1"
}

variable "aws_profile" {
  description = "AWS CLI profile from IAM Identity Center (aws sso login). No access keys."
  type        = string
}

variable "project" {
  description = "Project name: resource name prefix and project tag."
  type        = string
  default     = "salon"
}

variable "environment" {
  description = "Environment tag."
  type        = string
  default     = "prod"
}

variable "owner" {
  description = "Owner tag."
  type        = string
}

# ---------- Network ----------
variable "vpc_cidr" {
  description = "VPC address range."
  type        = string
  default     = "10.0.0.0/16"
}

variable "azs" {
  description = "Two Availability Zones (both offer t4g.small and db.t4g.small in this account)."
  type        = list(string)
  default     = ["us-east-1a", "us-east-1b"]
}

variable "public_subnet_cidrs" {
  description = "Public tier, one per AZ: ALB and NAT gateway."
  type        = list(string)
  default     = ["10.0.0.0/24", "10.0.1.0/24"]
}

variable "app_subnet_cidrs" {
  description = "Private app tier, one per AZ: EC2 instances of the Auto Scaling group."
  type        = list(string)
  default     = ["10.0.10.0/24", "10.0.11.0/24"]
}

variable "web_subnet_cidrs" {
  description = "PLAN B only: private web tier, one per AZ: the separate web Auto Scaling group."
  type        = list(string)
  default     = ["10.0.30.0/24", "10.0.31.0/24"]
}

variable "db_subnet_cidrs" {
  description = "Private database tier, one per AZ: RDS primary and standby. No internet route."
  type        = list(string)
  default     = ["10.0.20.0/24", "10.0.21.0/24"]
}

# ---------- Security ----------
variable "alb_listener_port" {
  description = <<-EOT
    Port the ALB accepts from CloudFront; drives the ALB listener, ALB security group and public NACL.
    443 = HTTPS with a self-signed certificate imported into ACM (the test we run first).
    80  = HTTP fallback if CloudFront refuses the self-signed origin certificate (documented limitation).
  EOT
  type        = number
  default     = 443
  validation {
    condition     = contains([80, 443], var.alb_listener_port)
    error_message = "alb_listener_port must be 80 or 443."
  }
}

variable "alb_certificate_arn" {
  description = "ACM certificate for the ALB HTTPS listener (self-signed, imported). Needed when alb_listener_port = 443."
  type        = string
  default     = null
}

variable "waf_rate_limit" {
  description = "WAF: max requests per client IP per 5 minutes before blocking."
  type        = number
  default     = 500
}

# ---------- Database ----------
variable "db_instance_class" {
  type    = string
  default = "db.t4g.small"
}

variable "db_allocated_storage_gb" {
  type    = number
  default = 20
}

variable "db_max_allocated_storage_gb" {
  description = "Storage autoscaling ceiling."
  type        = number
  default     = 100
}

variable "db_multi_az" {
  type    = bool
  default = true
}

variable "db_backup_retention_days" {
  description = "Automated backup / point-in-time recovery window (days)."
  type        = number
  default     = 7
}

variable "db_deletion_protection" {
  description = "Set to false and apply before destroying the environment (see docs/TEARDOWN.md)."
  type        = bool
  default     = true
}

# ---------- Compute ----------
variable "instance_type" {
  description = "Graviton (ARM) burstable instance."
  type        = string
  default     = "t4g.small"
}

variable "asg_min_size" {
  type    = number
  default = 2
}

variable "asg_desired_capacity" {
  type    = number
  default = 2
}

# Account quota: 8 vCPUs for standard instances. API t4g.small = 2 vCPUs each, web t2.micro =
# 1 vCPU each: 2 API + 2 web = 6, leaving 2 for rolling deploys and AZ rebalancing. Each tier is
# capped at 2 until the quota is raised (then max 4 and start-new-first refreshes).
variable "asg_max_size" {
  type    = number
  default = 2
}

variable "asg_cpu_target_percent" {
  description = "Target tracking scaling: average CPU the group aims for."
  type        = number
  default     = 60
}

variable "app_repo_url" {
  description = "Public Git repository of the application."
  type        = string
  default     = "https://github.com/bachellen/Salon-Appointment-Booking-Platform.git"
}

variable "app_git_ref" {
  description = "Exact commit SHA of the application to deploy. Change it to roll out a new version."
  type        = string
  default     = "9186416d889bfa00bb26a106ee9b454f39ce0215"
  validation {
    condition     = can(regex("^[0-9a-f]{40}$", var.app_git_ref))
    error_message = "Use a full 40-character commit SHA, so every instance runs exactly the same code."
  }
}

variable "enable_cloudfront" {
  description = <<-EOT
    true  = PLAN A: React on a PRIVATE bucket behind CloudFront (OAC), /api/* routed to the ALB.
    false = PLAN B (temporary, while the AWS account waits for CloudFront verification):
            no CloudFront. A separate web tier (its own Auto Scaling group) copies the React
            build from the private bucket and Nginx serves it. The ALB sends /api/* to the API
            servers and everything else to the web tier: one origin, https://<ALB>.
  EOT
  type        = bool
  default     = true
}

variable "frontend_url" {
  description = "https://<cloudfront domain> once CloudFront exists (Django CORS/CSRF). Empty before that and in plan B."
  type        = string
  default     = ""
}

# ---------- Observability ----------
variable "log_retention_days" {
  description = "CloudWatch Logs retention for all log groups."
  type        = number
  default     = 30
}

# ---------- Web tier (plan B only) ----------
variable "web_instance_types" {
  description = "Web tier instance types in order of preference (fallback when an AZ lacks capacity)."
  type        = list(string)
  default     = ["t2.micro", "t2.small"]
}

variable "web_asg_min_size" {
  type    = number
  default = 2
}

variable "web_asg_desired_capacity" {
  type    = number
  default = 2
}

variable "web_asg_max_size" {
  description = "Capped at 2 by the 8 vCPU account quota (see asg_max_size)."
  type        = number
  default     = 2
}
