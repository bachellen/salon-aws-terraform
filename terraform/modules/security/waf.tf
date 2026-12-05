# AWS WAF: two web ACLs with the same rules, one per entry point.
#   - scope CLOUDFRONT: attached to the CloudFront distribution (must be created in us-east-1).
#   - scope REGIONAL:   attached to the ALB, in case someone bypasses CloudFront.
# AWS Shield Standard (layer 3/4 DDoS protection) is automatic and free for CloudFront and
# the ALB, so no Shield resource is created.

locals {
  # AWS managed rule groups, evaluated in priority order.
  managed_rule_groups = [
    { name = "AWSManagedRulesAmazonIpReputationList", priority = 10 }, # known bad IPs, bots
    { name = "AWSManagedRulesCommonRuleSet", priority = 20 },          # OWASP-style: XSS, LFI, bad sizes...
    { name = "AWSManagedRulesKnownBadInputsRuleSet", priority = 30 },  # Log4j, Java deserialization...
  ]

  # Rate limit key: CloudFront sees the real client IP. Behind CloudFront the ALB only sees
  # CloudFront's IPs, so there the client IP is read from the X-Forwarded-For header.
  # Plan B (no CloudFront): browsers hit the ALB directly, so the source IP is the client and
  # X-Forwarded-For must NOT be trusted (a client could forge it to dodge the limit).
  all_web_acls = {
    cloudfront = { scope = "CLOUDFRONT", rate_key = "IP" }
    alb        = { scope = "REGIONAL", rate_key = var.enable_cloudfront ? "FORWARDED_IP" : "IP" }
  }
  web_acls = { for k, v in local.all_web_acls : k => v if var.enable_cloudfront || k != "cloudfront" }
}

resource "aws_wafv2_web_acl" "this" {
  for_each = local.web_acls

  name = "${var.name}-waf-${each.key}"
  # WAF descriptions allow only letters, digits, spaces and + = : # @ / - , . (no parentheses).
  description = "Managed rules plus per-IP rate limit for ${each.key}"
  scope       = each.value.scope

  default_action {
    allow {}
  }

  dynamic "rule" {
    for_each = local.managed_rule_groups
    content {
      name     = rule.value.name
      priority = rule.value.priority

      override_action {
        none {} # use the actions defined by AWS in the rule group (block)
      }

      statement {
        managed_rule_group_statement {
          vendor_name = "AWS"
          name        = rule.value.name
        }
      }

      visibility_config {
        cloudwatch_metrics_enabled = true
        metric_name                = "${var.name}-${each.key}-${rule.value.name}"
        sampled_requests_enabled   = true
      }
    }
  }

  rule {
    name     = "rate-limit-per-ip"
    priority = 40

    action {
      block {}
    }

    statement {
      rate_based_statement {
        limit                 = var.waf_rate_limit
        evaluation_window_sec = 300
        aggregate_key_type    = each.value.rate_key

        dynamic "forwarded_ip_config" {
          for_each = each.value.rate_key == "FORWARDED_IP" ? [1] : []
          content {
            header_name       = "X-Forwarded-For"
            fallback_behavior = "MATCH" # no header (not via CloudFront): count it anyway
          }
        }
      }
    }

    visibility_config {
      cloudwatch_metrics_enabled = true
      metric_name                = "${var.name}-${each.key}-rate-limit"
      sampled_requests_enabled   = true
    }
  }

  visibility_config {
    cloudwatch_metrics_enabled = true
    metric_name                = "${var.name}-waf-${each.key}"
    sampled_requests_enabled   = true
  }
}
