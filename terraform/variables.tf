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

variable "db_subnet_cidrs" {
  description = "Private database tier, one per AZ: RDS primary and standby. No internet route."
  type        = list(string)
  default     = ["10.0.20.0/24", "10.0.21.0/24"]
}
