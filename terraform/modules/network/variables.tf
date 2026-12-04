variable "name" {
  description = "Name prefix, e.g. salon-prod."
  type        = string
}

variable "region" {
  description = "Region, used for the S3 gateway endpoint service name."
  type        = string
}

variable "vpc_cidr" {
  type = string
}

variable "azs" {
  type = list(string)
  validation {
    condition     = length(var.azs) == 2
    error_message = "This design uses exactly two Availability Zones."
  }
}

variable "public_subnet_cidrs" {
  type = list(string)
}

variable "app_subnet_cidrs" {
  type = list(string)
}

variable "db_subnet_cidrs" {
  type = list(string)
}

variable "alb_listener_port" {
  description = "Port opened to the internet in the public NACL for the ALB (443 or 80)."
  type        = number
}
