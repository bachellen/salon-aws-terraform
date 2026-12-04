variable "name" {
  description = "Name prefix, e.g. salon-prod."
  type        = string
}

variable "vpc_id" {
  type = string
}

variable "alb_listener_port" {
  description = "Port the ALB listens on. 80: CloudFront cannot use HTTPS to an origin with a self-signed certificate."
  type        = number
  default     = 80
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
