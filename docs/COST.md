# Estimated monthly cost (us-east-1, on-demand)

Unit prices read from the **AWS Price List API** on 2026-12-05 (the same data the AWS Pricing
Calculator uses). Month = 730 hours. Traffic assumed small (one salon, 20-100 concurrent users).

| Component | Quantity | Unit price | Monthly |
|---|---|---|---|
| EC2 t4g.small (Linux, ARM) | 2 instances (min/desired) | $0.0168 / hour | $24.53 |
| EBS gp3 root volumes | 2 x 8 GB | $0.08 / GB-month | $1.28 |
| **NAT gateway** | 1 | $0.045 / hour + $0.045 / GB | $32.85 + ~$0.50 |
| Public IPv4 addresses | 3 (NAT EIP + ALB in 2 AZs) | $0.005 / hour each | $10.95 |
| **Application Load Balancer** | 1 | $0.0225 / hour + $0.008 / LCU-hour | $16.43 + ~$2-6 |
| **RDS PostgreSQL db.t4g.small Multi-AZ** | 1 | $0.065 / hour | $47.45 |
| RDS gp3 storage, Multi-AZ | 20 GB | $0.23 / GB-month | $4.60 |
| RDS backup storage | up to 100% of DB size | free allocation, then $0.095 / GB-month | ~$0 |
| AWS WAF | 2 web ACLs (CloudFront + ALB), 4 rules each | $5 / ACL + $1 / rule + $0.60 / M requests | ~$18 |
| Secrets Manager | 2 secrets (RDS-managed + Django key) | $0.40 / secret | $0.80 |
| CloudWatch alarms | ~8 (5 ours + target-tracking) | $0.10 / alarm | ~$0.80 |
| CloudWatch Logs (app, Nginx, CloudTrail) | ~2-4 GB ingested | $0.50 / GB ingest, $0.03 / GB-month | ~$1-2 |
| CloudTrail | 1 multi-Region trail, management events | first copy free | $0 |
| CloudFront, S3, S3 gateway endpoint, SSM, Shield Standard | low traffic | free tier / free | ~$0-1 |
| **Total** | | | **~$160-170 / month (~$5.50 / day)** |

## Billed by the hour, whether used or not
The **NAT gateway, RDS Multi-AZ, the ALB** (and the EC2 instances and public IPv4 addresses) cost
about **$0.20 every hour** while they exist, even with zero traffic. Destroy the environment
when not demonstrating it (see TEARDOWN.md); rebuilding takes about 20-30 minutes.

## Notes
- New AWS accounts may have Free Tier credits; check Billing and Cost Management > Credits.
  This estimate ignores credits.
- CloudFront flat-rate **Free** plan (up to 3 per account) includes WAF with up to 5 rules and
  1M requests / 100 GB a month; it could make the CloudFront web ACL cost $0. Decided in phase 5.
- Biggest savings if this were long-lived: Single-AZ RDS (-$24, but loses automatic failover),
  Reserved Instances / Savings Plans (~-30-40%).
