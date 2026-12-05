# EC2 instance role: what the app servers are allowed to do, and nothing more.
#   - Systems Manager Session Manager (shell access without SSH, no open port 22, no keys)
#   - read exactly two secrets: the RDS master password and the Django SECRET_KEY
#   - CloudWatch agent: write to this app's three log groups and publish CWAgent metrics
# No access keys exist: EC2 delivers short-lived role credentials through IMDSv2.

data "aws_iam_policy_document" "ec2_assume" {
  statement {
    actions = ["sts:AssumeRole"]
    principals {
      type        = "Service"
      identifiers = ["ec2.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "app" {
  name               = "${var.name}-app-instance-role" # salon-* prefix: allowed by the deployer permission set
  description        = "Salon API EC2 instances: SSM, two secrets, CloudWatch agent"
  assume_role_policy = data.aws_iam_policy_document.ec2_assume.json
}

# AWS managed policy required for Session Manager / Systems Manager.
resource "aws_iam_role_policy_attachment" "ssm_core" {
  role       = aws_iam_role.app.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore"
}

data "aws_iam_policy_document" "app" {
  statement {
    sid       = "ReadAppSecrets"
    actions   = ["secretsmanager:GetSecretValue"]
    resources = [var.db_secret_arn, var.django_secret_arn]
  }

  statement {
    sid = "WriteAppLogs"
    actions = [
      "logs:CreateLogStream",
      "logs:PutLogEvents",
      "logs:DescribeLogStreams",
    ]
    resources = flatten([
      for g in aws_cloudwatch_log_group.app : [g.arn, "${g.arn}:log-stream:*"]
    ])
  }

  statement {
    sid       = "PublishAgentMetrics"
    actions   = ["cloudwatch:PutMetricData"]
    resources = ["*"] # PutMetricData has no resource-level permissions; limited by namespace below
    condition {
      test     = "StringEquals"
      variable = "cloudwatch:namespace"
      values   = ["CWAgent"]
    }
  }

  statement {
    sid       = "AgentReadsOwnTags"
    actions   = ["ec2:DescribeTags"] # agent adds the AutoScalingGroupName dimension
    resources = ["*"]                # Describe* calls do not support resource-level permissions
  }
}

resource "aws_iam_role_policy" "app" {
  name   = "${var.name}-app-least-privilege"
  role   = aws_iam_role.app.id
  policy = data.aws_iam_policy_document.app.json
}

resource "aws_iam_instance_profile" "app" {
  name = "${var.name}-app-instance-profile"
  role = aws_iam_role.app.name
}
