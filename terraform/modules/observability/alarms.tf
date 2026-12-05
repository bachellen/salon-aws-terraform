# CloudWatch alarms. No SNS topic by design (no notification target in this project): the
# alarms change state (OK / ALARM) and are visible in CloudWatch > Alarms. Production would
# add alarm_actions = [<SNS topic for e-mail / Slack / PagerDuty>].
#
#   1. unhealthy targets          (per tier: API, web)
#   2. ALB 5xx errors             (ALB-generated + target-generated)
#   3. EC2 status check failed    (per tier: API, web)
#   4. RDS free storage < 20%
#   5. RDS CPU > 80% for 10 minutes

locals {
  # Free storage threshold in bytes: 20% of the allocated size. (Storage autoscaling grows the
  # disk when it is nearly full; this alarm warns before that happens.)
  db_free_storage_threshold_bytes = var.db_allocated_storage_gb * 0.2 * 1024 * 1024 * 1024
}

# 1. Any target failing its health check for 2 consecutive minutes.
resource "aws_cloudwatch_metric_alarm" "unhealthy_targets" {
  for_each = var.target_groups

  alarm_name          = "${var.name}-${each.key}-unhealthy-targets"
  alarm_description   = "At least one ${each.key} instance fails the ALB health check."
  namespace           = "AWS/ApplicationELB"
  metric_name         = "UnHealthyHostCount"
  dimensions          = { LoadBalancer = var.alb_arn_suffix, TargetGroup = each.value }
  statistic           = "Maximum"
  period              = 60
  evaluation_periods  = 2
  comparison_operator = "GreaterThanOrEqualToThreshold"
  threshold           = 1
  treat_missing_data  = "notBreaching"
}

# 2. 5xx errors: those the ALB returns itself (502/503/504: no healthy target, timeouts) plus
#    those the application returns (500...). Metric math adds both.
resource "aws_cloudwatch_metric_alarm" "alb_5xx" {
  alarm_name          = "${var.name}-alb-5xx"
  alarm_description   = "More than ${var.alb_5xx_threshold} 5xx responses (ALB + targets) in 5 minutes."
  comparison_operator = "GreaterThanThreshold"
  threshold           = var.alb_5xx_threshold
  evaluation_periods  = 1
  treat_missing_data  = "notBreaching"

  metric_query {
    id          = "total"
    expression  = "FILL(elb, 0) + FILL(target, 0)"
    label       = "5xx responses"
    return_data = true
  }

  metric_query {
    id = "elb"
    metric {
      namespace   = "AWS/ApplicationELB"
      metric_name = "HTTPCode_ELB_5XX_Count"
      dimensions  = { LoadBalancer = var.alb_arn_suffix }
      stat        = "Sum"
      period      = 300
    }
  }

  metric_query {
    id = "target"
    metric {
      namespace   = "AWS/ApplicationELB"
      metric_name = "HTTPCode_Target_5XX_Count"
      dimensions  = { LoadBalancer = var.alb_arn_suffix }
      stat        = "Sum"
      period      = 300
    }
  }
}

# 3. EC2 status checks (instance or underlying host broken), aggregated per Auto Scaling group.
#    Basic monitoring: 5-minute data points, so 2 periods = 10 minutes.
resource "aws_cloudwatch_metric_alarm" "ec2_status_check" {
  for_each = var.asg_names

  alarm_name          = "${var.name}-${each.key}-ec2-status-check"
  alarm_description   = "An EC2 instance in ${each.value} fails its system or instance status check."
  namespace           = "AWS/EC2"
  metric_name         = "StatusCheckFailed"
  dimensions          = { AutoScalingGroupName = each.value }
  statistic           = "Maximum"
  period              = 300
  evaluation_periods  = 2
  comparison_operator = "GreaterThanOrEqualToThreshold"
  threshold           = 1
  treat_missing_data  = "notBreaching"
}

# 4. RDS free storage below 20% of the allocated size.
resource "aws_cloudwatch_metric_alarm" "rds_free_storage" {
  alarm_name          = "${var.name}-rds-free-storage-low"
  alarm_description   = "RDS free storage below 20% of ${var.db_allocated_storage_gb} GB."
  namespace           = "AWS/RDS"
  metric_name         = "FreeStorageSpace"
  dimensions          = { DBInstanceIdentifier = var.db_instance_id }
  statistic           = "Minimum"
  period              = 300
  evaluation_periods  = 1
  comparison_operator = "LessThanThreshold"
  threshold           = local.db_free_storage_threshold_bytes
  treat_missing_data  = "breaching" # no data from the database is itself a problem
}

# 5. RDS CPU above 80% for 10 minutes (2 x 5-minute averages).
resource "aws_cloudwatch_metric_alarm" "rds_cpu" {
  alarm_name          = "${var.name}-rds-cpu-high"
  alarm_description   = "RDS CPU above 80% for 10 minutes."
  namespace           = "AWS/RDS"
  metric_name         = "CPUUtilization"
  dimensions          = { DBInstanceIdentifier = var.db_instance_id }
  statistic           = "Average"
  period              = 300
  evaluation_periods  = 2
  comparison_operator = "GreaterThanThreshold"
  threshold           = 80
  treat_missing_data  = "notBreaching"
}
