variable "region" {
  description = "AWS Region for everything in this project."
  type        = string
  default     = "us-east-1"
}

variable "aws_profile" {
  description = "AWS CLI profile (IAM Identity Center / SSO). No access keys are stored."
  type        = string
}

variable "project" {
  description = "Project name, used in resource names and the project tag."
  type        = string
  default     = "salon"
}

variable "environment" {
  description = "Environment name for the environment tag."
  type        = string
  default     = "prod"
}

variable "owner" {
  description = "Owner tag: who is responsible for these resources."
  type        = string
}

variable "noncurrent_state_retention_days" {
  description = "How long old versions of the state file are kept (recovery from a bad apply)."
  type        = number
  default     = 90
}
