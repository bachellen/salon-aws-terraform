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
  description = "Port Nginx listens on in the app servers."
  type        = number
  default     = 80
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
