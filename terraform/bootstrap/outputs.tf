output "state_bucket_name" {
  description = "Put this in terraform/backend.hcl as `bucket`."
  value       = aws_s3_bucket.state.bucket
}

output "backend_config" {
  description = "Ready-to-paste contents for terraform/backend.hcl."
  value       = <<-EOT
    bucket       = "${aws_s3_bucket.state.bucket}"
    key          = "${var.project}/${var.environment}/terraform.tfstate"
    region       = "${var.region}"
    profile      = "${var.aws_profile}"
    encrypt      = true
    use_lockfile = true
  EOT
}
