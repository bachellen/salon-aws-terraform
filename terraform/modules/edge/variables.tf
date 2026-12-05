variable "name" {
  description = "Name prefix, e.g. salon-prod."
  type        = string
}

variable "site_bucket_name" {
  type = string
}

variable "site_bucket_arn" {
  type = string
}

variable "site_bucket_regional_domain_name" {
  type = string
}

variable "alb_dns_name" {
  type = string
}

variable "alb_listener_port" {
  description = "443: CloudFront -> ALB over HTTPS only. 80: over HTTP (fallback)."
  type        = number
}

variable "waf_web_acl_arn" {
  description = "WAF web ACL with scope CLOUDFRONT."
  type        = string
}

variable "price_class" {
  description = "PriceClass_100 = North America + Europe edge locations (cheapest)."
  type        = string
  default     = "PriceClass_100"
}
