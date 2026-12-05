# Estimated monthly cost (us-east-1, on-demand)

Unit prices read from the **AWS Price List API** on 2026-12-05 (the same data the AWS Pricing
Calculator uses). Month = 730 hours. Traffic assumed small (one salon, 20-100 concurrent users).

| Component | Quantity | Unit price | Monthly |
|---|---|---|---|
| EC2 t4g.small (Linux, ARM), API tier | 2 instances (min/desired/max) | $0.0168 / hour | $24.53 |
| EC2 t2.micro (Linux, x86), web tier (plan B only) | 2 instances | $0.0116 / hour | $16.94 |
| EBS gp3 root volumes | 4 x 8 GB | $0.08 / GB-month | $2.56 |
| **NAT gateway** | 1 | $0.045 / hour + $0.045 / GB | $32.85 + ~$0.50 |
| Public IPv4 addresses | 3 (NAT EIP + ALB in 2 AZs) | $0.005 / hour each | $10.95 |
| **Application Load Balancer** | 1 | $0.0225 / hour + $0.008 / LCU-hour | $16.43 + ~$2-6 |
| **RDS PostgreSQL db.t4g.small Multi-AZ** | 1 | $0.065 / hour | $47.45 |
| RDS gp3 storage, Multi-AZ | 20 GB | $0.23 / GB-month | $4.60 |
| RDS backup storage | up to 100% of DB size | free allocation, then $0.095 / GB-month | ~$0 |
| AWS WAF | plan B: 1 web ACL (ALB), 4 rules (plan A: + CloudFront ACL, ~$9 more) | $5 / ACL + $1 / rule + $0.60 / M requests | ~$9 |
| Secrets Manager | 2 secrets (RDS-managed + Django key) | $0.40 / secret | $0.80 |
| CloudWatch alarms | 7 ours (unhealthy x2, 5xx, status check x2, RDS x2) + 4 target-tracking | $0.10 / alarm | ~$1.10 |
| CloudWatch Logs (app, Nginx, CloudTrail) | ~2-4 GB ingested | $0.50 / GB ingest, $0.03 / GB-month | ~$1-2 |
| CloudTrail | 1 multi-Region trail, management events; S3 bucket for its files | first copy free; S3 storage | ~$0-0.50 |
| S3 (site, CloudTrail), S3 gateway endpoint, SSM, Shield Standard | low traffic | free / cents | ~$0-1 |
| **Total (plan B, as deployed)** | | | **~$170-180 / month (~$5.80 / day)** |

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

## Plan B (no CloudFront) differences
While the account waits for CloudFront verification the web tier runs on 2 x t2.micro (1 vCPU each,
chosen to fit the account's 8 vCPU quota) instead of CloudFront + S3, and only the ALB has a WAF
web ACL. Plan A would remove the web tier (-$18.50) and add the CloudFront web ACL (+$9).
