output "alb_security_group_id" {
  value = aws_security_group.alb.id
}

output "app_security_group_id" {
  value = aws_security_group.app.id
}

output "db_security_group_id" {
  value = aws_security_group.db.id
}

output "waf_cloudfront_web_acl_arn" {
  description = "Attach to the CloudFront distribution (edge module). Null in plan B."
  value       = try(aws_wafv2_web_acl.this["cloudfront"].arn, null)
}

output "waf_alb_web_acl_arn" {
  description = "Associate with the ALB (compute module)."
  value       = aws_wafv2_web_acl.this["alb"].arn
}

output "django_secret_arn" {
  value = aws_secretsmanager_secret.django.arn
}

output "web_security_group_id" {
  description = "Web tier security group (plan B only). Null in plan A."
  value       = try(aws_security_group.web[0].id, null)
}
