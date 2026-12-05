# S3 bucket for the React build (HTML, JS, CSS, images).
# PLAN A (cloudfront_enabled = true): private. CloudFront fetches objects through Origin Access
#   Control, allowed by the bucket policy in the edge module (it needs the distribution ARN).
# PLAN B (cloudfront_enabled = false, temporary while the account waits for CloudFront
#   verification): still private. The separate web tier copies the build with its instance
#   role (through the free S3 gateway endpoint, not the NAT) and Nginx serves it behind the ALB.

data "aws_caller_identity" "current" {}

resource "aws_s3_bucket" "site" {
  bucket = "${var.name}-site-${data.aws_caller_identity.current.account_id}"
  # Static build output, re-creatable from git with scripts/deploy-frontend.sh, so the
  # bucket may be destroyed with its objects during teardown.
  force_destroy = true
}

resource "aws_s3_bucket_ownership_controls" "site" {
  bucket = aws_s3_bucket.site.id
  rule {
    object_ownership = "BucketOwnerEnforced" # ACLs disabled
  }
}

resource "aws_s3_bucket_public_access_block" "site" {
  bucket                  = aws_s3_bucket.site.id
  block_public_acls       = true
  ignore_public_acls      = true
  block_public_policy     = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_server_side_encryption_configuration" "site" {
  bucket = aws_s3_bucket.site.id
  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256" # SSE-S3: works with OAC without extra KMS key policy
    }
    bucket_key_enabled = true
  }
}

# Versioning: a bad deploy can be rolled back by restoring the previous object versions.
resource "aws_s3_bucket_versioning" "site" {
  bucket = aws_s3_bucket.site.id
  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_lifecycle_configuration" "site" {
  bucket = aws_s3_bucket.site.id
  rule {
    id     = "expire-old-versions"
    status = "Enabled"
    filter {}
    noncurrent_version_expiration {
      noncurrent_days = var.noncurrent_version_days
    }
    abort_incomplete_multipart_upload {
      days_after_initiation = 7
    }
  }
  depends_on = [aws_s3_bucket_versioning.site]
}

# PLAN B only: the edge module owns the bucket policy in plan A (it needs the distribution
# ARN). Without CloudFront the policy here only refuses requests that are not over TLS;
# read access comes from the web instance role's IAM policy (same account).
data "aws_iam_policy_document" "tls_only" {
  count = var.cloudfront_enabled ? 0 : 1

  statement {
    sid       = "DenyInsecureTransport"
    effect    = "Deny"
    actions   = ["s3:*"]
    resources = [aws_s3_bucket.site.arn, "${aws_s3_bucket.site.arn}/*"]
    principals {
      type        = "*"
      identifiers = ["*"]
    }
    condition {
      test     = "Bool"
      variable = "aws:SecureTransport"
      values   = ["false"]
    }
  }
}

resource "aws_s3_bucket_policy" "tls_only" {
  count      = var.cloudfront_enabled ? 0 : 1
  bucket     = aws_s3_bucket.site.id
  policy     = data.aws_iam_policy_document.tls_only[0].json
  depends_on = [aws_s3_bucket_public_access_block.site]
}
