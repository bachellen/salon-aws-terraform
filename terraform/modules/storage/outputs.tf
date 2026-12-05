output "site_bucket_name" {
  value = aws_s3_bucket.site.bucket
}

output "site_bucket_arn" {
  value = aws_s3_bucket.site.arn
}

output "site_bucket_regional_domain_name" {
  description = "Origin domain for CloudFront (regional endpoint, required for OAC)."
  value       = aws_s3_bucket.site.bucket_regional_domain_name
}

