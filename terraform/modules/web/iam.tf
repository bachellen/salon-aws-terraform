# Web instance role: much smaller than the API role. No secrets, no database:
#   - Systems Manager (Session Manager shell, Run Command for front-end deploys)
#   - read the React build from the site bucket (list + get, nothing else)
#   - CloudWatch agent: write the two web log groups and publish CWAgent metrics

data "aws_iam_policy_document" "ec2_assume" {
  statement {
    actions = ["sts:AssumeRole"]
    principals {
      type        = "Service"
      identifiers = ["ec2.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "web" {
  name               = "${var.name}-web-instance-role" # salon-* prefix: allowed by the deployer permission set
  description        = "Salon web tier EC2 instances: SSM, read site bucket, CloudWatch agent"
  assume_role_policy = data.aws_iam_policy_document.ec2_assume.json
}

resource "aws_iam_role_policy_attachment" "ssm_core" {
  role       = aws_iam_role.web.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore"
}

data "aws_iam_policy_document" "web" {
  statement {
    sid       = "ReadSiteBuild"
    actions   = ["s3:ListBucket", "s3:GetObject"]
    resources = [var.site_bucket_arn, "${var.site_bucket_arn}/*"]
  }

  statement {
    sid = "WriteWebLogs"
    actions = [
      "logs:CreateLogStream",
      "logs:PutLogEvents",
      "logs:DescribeLogStreams",
    ]
    resources = flatten([
      for g in aws_cloudwatch_log_group.web : [g.arn, "${g.arn}:log-stream:*"]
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

resource "aws_iam_role_policy" "web" {
  name   = "${var.name}-web-least-privilege"
  role   = aws_iam_role.web.id
  policy = data.aws_iam_policy_document.web.json
}

resource "aws_iam_instance_profile" "web" {
  name = "${var.name}-web-instance-profile"
  role = aws_iam_role.web.name
}
