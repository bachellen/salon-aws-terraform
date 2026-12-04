# Bootstrap: creates the S3 bucket that stores the main configuration's Terraform state.
# It uses LOCAL state (git-ignored) because the bucket cannot store its own creation.
terraform {
  # 1.11+ for write-only arguments and S3 native locking (use_lockfile); tested with 1.17.
  required_version = ">= 1.11, < 2.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.75" # >= 6.75, < 7.0
    }
  }
}

provider "aws" {
  region  = var.region
  profile = var.aws_profile

  # Every resource gets these tags automatically.
  default_tags {
    tags = {
      project     = var.project
      environment = var.environment
      owner       = var.owner
      managed-by  = "terraform"
    }
  }
}
