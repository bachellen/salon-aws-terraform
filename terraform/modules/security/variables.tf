variable "name" {
  description = "Name prefix, e.g. salon-prod."
  type        = string
}

variable "vpc_id" {
  type = string
}

variable "alb_listener_port" {
  description = "Port the ALB accepts from CloudFront: 443 (HTTPS test) or 80 (HTTP fallback)."
  type        = number
}

variable "app_port" {
  description = "HTTPS port Nginx listens on in the app and web servers (ALB -> instance hop)."
  type        = number
  default     = 443
}

variable "db_port" {
  type    = number
  default = 5432
}

variable "waf_rate_limit" {
  description = "Max requests per client IP in any 5-minute window before WAF blocks that IP."
  type        = number
  default     = 500
}

variable "enable_cloudfront" {
  description = "false (plan B): no CloudFront web ACL, ALB rate limit by source IP, web tier security group."
  type        = bool
  default     = true
}
