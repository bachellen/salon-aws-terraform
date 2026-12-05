# Salon Booking on AWS: Architecture

A Django API on auto scaling EC2, a React front end, and PostgreSQL on RDS, all in **us-east-1**,
built with Terraform. Cost: about **$170-180 a month** as deployed (see [COST.md](COST.md)).

The app is the open-source [Salon Appointment Booking Platform](https://github.com/bachellen/Salon-Appointment-Booking-Platform)
(Django, DRF, JWT, PostgreSQL, React + Vite). Assumption: one salon, no real customer data.

## Two plans

| | Plan A: CloudFront (designed) | Plan B: EC2 web tier (**deployed now**) |
|---|---|---|
| Front end | Private S3 bucket served by CloudFront | Own web servers (2 x t2.micro) copy the React build from the private S3 bucket |
| Entry point | CloudFront: `/api/*` to the ALB, the rest to S3 | ALB: `/api/*` to the API servers, the rest to the web servers |
| WAF | On CloudFront and on the ALB | On the ALB |
| Switch | `enable_cloudfront = true` | `enable_cloudfront = false` |

**Why Plan B.** On 2026-12-05 AWS refused new CloudFront resources until the account is verified
(support takes about 24 hours). To keep the demo working, the front end runs on its **own compute**,
separate from the API:
- web subnets 10.0.30.0/24 and 10.0.31.0/24, with their own NACL and security group;
- 2 x t2.micro in their own auto scaling group and target group;
- the S3 bucket stays private; servers pull the build every 5 minutes through the S3 gateway endpoint;
- the ALB talks HTTPS (443) to both tiers, using a self-signed certificate on each instance.

When verification arrives, set `enable_cloudfront = true` and apply: the web tier is removed and
CloudFront takes over.

![Plan B: EC2 web tier (deployed)](architecture-plan-b-ec2-web.png)

![Plan A: CloudFront](architecture-plan-a-cloudfront.png)

## How the requirements are met

| Requirement | How |
|---|---|
| Infrastructure as code | Terraform modules, state in S3 with native locking |
| Compute | Django API on EC2 (2 x t4g.small) in private subnets, in an auto scaling group |
| Networking | 1 VPC, 2 Availability Zones, public / web / app / database subnets, 1 NAT gateway |
| Load balancing | 1 ALB across both zones, health checks on `/health` every 30 seconds |
| Storage | React build in a private S3 bucket; data in RDS PostgreSQL Multi-AZ |
| Security | WAF, Shield Standard, chained security groups, NACLs, least-privilege IAM, Secrets Manager, no SSH |
| Monitoring | 7 CloudWatch alarms, logs kept 30 days, multi-Region CloudTrail |
| Backup | RDS automated backups, 7 days, point-in-time recovery; S3 versioning |

## Targets

| Target | Value |
|---|---|
| Users | about 500 customers, 20-30 at the evening peak, about 100 in a promotion |
| Bookings | 50-80 a day |
| Availability | 99.9% |
| RTO / RPO | 1 hour / 15 minutes |

## Network

VPC 10.0.0.0/16 in us-east-1a and us-east-1b. Each tier only trusts the one in front of it.

| Tier | Subnets | What runs there | Internet |
|---|---|---|---|
| Public | 10.0.0.0/24, 10.0.1.0/24 | ALB, NAT gateway | Internet Gateway |
| Web (Plan B) | 10.0.30.0/24, 10.0.31.0/24 | React web servers | Outbound via NAT |
| App | 10.0.10.0/24, 10.0.11.0/24 | Django API servers | Outbound via NAT |
| Database | 10.0.20.0/24, 10.0.21.0/24 | RDS PostgreSQL | None |

Security groups: ALB takes 443 from the internet; web and API take 443 only from the ALB;
the database takes 5432 only from the API. Each tier also has a NACL. Admin access is through
SSM Session Manager.

## Compute

| Tier | Instances | Scaling |
|---|---|---|
| API | t4g.small (2 vCPU), min 2, max 2 | target tracking at 60% CPU |
| Web (Plan B) | t2.micro (1 vCPU), min 2, max 2 | same |

The account allows 8 vCPUs (2 API x 2 + 2 web x 1 = 6, leaving room for rolling updates). Each
tier is capped at 2 until the quota increase to 16 vCPUs is approved; then max goes to 4.

EC2 was chosen over Fargate (more cost for less capacity), EKS ($73 a month for the control plane
alone) and Lambda (would mean reshaping Django). Instances are stateless and are replaced, not
patched, through instance refresh.

## Database

RDS PostgreSQL 17, db.t4g.small, Multi-AZ, encrypted, 20 GB gp3 growing to 100 GB, password
managed and rotated by RDS in Secrets Manager. PostgreSQL was picked for transactions and
exclusion constraints, which stop a slot from being booked twice.

## Security

- **DDoS:** Shield Standard (automatic, free).
- **WAF:** AWS managed rules (IP reputation, common rules, known bad inputs) plus a rate limit
  of 500 requests per 5 minutes per IP.
- **Identity:** one IAM role per tier with only what it needs; no access keys anywhere.
- **Secrets:** DB password and Django key in Secrets Manager; secret scanning on every commit.
- **Encryption:** HTTPS end to end; RDS and S3 encrypted at rest; S3 public access blocked.

## Monitoring

| Alarm | Fires when |
|---|---|
| Unhealthy targets (API, web) | any target unhealthy for 2 minutes |
| ALB 5xx | more than 10 errors in 5 minutes |
| EC2 status check (API, web) | a check fails for 10 minutes |
| RDS storage | free space under 20% |
| RDS CPU | above 80% for 10 minutes |

CloudTrail records API calls in every Region, to a private S3 bucket (kept 365 days) and CloudWatch Logs.

## Terraform modules

`network`, `security`, `database`, `compute`, `storage`, `web` (Plan B), `edge` (Plan A),
`observability`. Every change goes through `fmt`, `validate` and `plan` before apply.

## Future improvements

| Item | When |
|---|---|
| Back to Plan A (CloudFront) | Account verification arrives |
| Max 4 instances per tier | vCPU quota raised to 16 |
| Second NAT gateway | Availability needs tighten |
| Custom domain and trusted certificate | A domain is available |
| CI/CD for Terraform | More than one person changes infrastructure |
| AWS Backup, cross-Region copies | A compliance policy requires it |
