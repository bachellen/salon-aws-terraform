output "alarm_names" {
  description = "All alarms created here (CloudWatch > Alarms)."
  value = concat(
    [for a in aws_cloudwatch_metric_alarm.unhealthy_targets : a.alarm_name],
    [aws_cloudwatch_metric_alarm.alb_5xx.alarm_name],
    [for a in aws_cloudwatch_metric_alarm.ec2_status_check : a.alarm_name],
    [aws_cloudwatch_metric_alarm.rds_free_storage.alarm_name, aws_cloudwatch_metric_alarm.rds_cpu.alarm_name],
  )
}

output "cloudtrail_name" {
  value = aws_cloudtrail.this.name
}

output "cloudtrail_bucket" {
  value = aws_s3_bucket.trail.bucket
}

output "cloudtrail_log_group" {
  value = aws_cloudwatch_log_group.trail.name
}
