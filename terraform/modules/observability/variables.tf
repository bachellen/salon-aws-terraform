variable "name" {
  description = "Name prefix, e.g. salon-prod."
  type        = string
}

variable "alb_arn_suffix" {
  description = "ALB metric dimension (LoadBalancer), e.g. app/salon-prod-alb/abc123."
  type        = string
}

variable "target_groups" {
  description = "Tier name => target group ARN suffix (TargetGroup dimension). Web tier only in plan B."
  type        = map(string)
}

variable "asg_names" {
  description = "Tier name => Auto Scaling group name, for the EC2 status check alarms."
  type        = map(string)
}

variable "db_instance_id" {
  type = string
}

variable "db_allocated_storage_gb" {
  description = "Base for the 'free storage below 20%' threshold."
  type        = number
}

variable "alb_5xx_threshold" {
  description = "5xx responses (ALB + targets) in 5 minutes before the alarm fires."
  type        = number
  default     = 10
}

variable "log_retention_days" {
  type    = number
  default = 30
}
