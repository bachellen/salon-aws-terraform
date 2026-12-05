output "target_group_arn" {
  value = aws_lb_target_group.web.arn
}

output "target_group_arn_suffix" {
  description = "For CloudWatch target group metrics (TargetGroup dimension)."
  value       = aws_lb_target_group.web.arn_suffix
}

output "asg_name" {
  value = aws_autoscaling_group.web.name
}

output "instance_role_name" {
  value = aws_iam_role.web.name
}
