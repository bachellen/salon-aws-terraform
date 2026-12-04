terraform {
  # 1.11+ for write-only arguments (secrets never stored in state) and S3 native locking.
  required_version = ">= 1.11, < 2.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.75" # >= 6.75, < 7.0
    }
    random = {
      source  = "hashicorp/random"
      version = "~> 3.9" # ephemeral random_password (value never stored in state)
    }
  }

  # Remote state in the bucket created by ./bootstrap. Settings come from backend.hcl:
  #   terraform init -backend-config=backend.hcl
  # Locking: S3 native lock file (use_lockfile = true), no DynamoDB table.
  backend "s3" {}
}

# One provider: everything, including the CloudFront-scoped WAF web ACL, lives in us-east-1.
provider "aws" {
  region  = var.region
  profile = var.aws_profile

  default_tags {
    tags = {
      project     = var.project
      environment = var.environment
      owner       = var.owner
      managed-by  = "terraform"
    }
  }
}
