output "alb_dns_name" {
  value = aws_lb.this.dns_name
}

output "alb_arn" {
  value = aws_lb.this.arn
}

output "alb_arn_suffix" {
  description = "For CloudWatch ALB metrics (LoadBalancer dimension)."
  value       = aws_lb.this.arn_suffix
}

output "target_group_arn_suffix" {
  description = "For CloudWatch target group metrics (TargetGroup dimension)."
  value       = aws_lb_target_group.app.arn_suffix
}

output "asg_name" {
  value = aws_autoscaling_group.app.name
}

output "instance_role_name" {
  value = aws_iam_role.app.name
}

output "app_log_group_names" {
  value = [for g in aws_cloudwatch_log_group.app : g.name]
}
