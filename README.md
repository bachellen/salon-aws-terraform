# Salon booking platform on AWS (Terraform)

Infrastructure for a scalable, secure, highly available deployment of the
[Salon booking app](https://github.com/bachellen/Salon-Appointment-Booking-Platform)
(Django REST API + React + PostgreSQL) in **us-east-1**, built entirely with Terraform.

![Architecture, Plan B (deployed)](docs/architecture-plan-b-ec2-web.png)

## What it builds
- **Network:** 1 VPC across 2 Availability Zones; public, web, app and database subnets; 1 NAT gateway;
  security groups and NACLs per tier; S3 gateway endpoint.
- **Front end:** React build in a private S3 bucket, served by its own EC2 web servers (Plan B, now)
  or by CloudFront (Plan A, once the account is verified).
- **API:** Django on EC2 t4g.small in an auto scaling group behind an Application Load Balancer.
- **Database:** RDS PostgreSQL 17, Multi-AZ, encrypted, 7-day point-in-time recovery.
- **Security:** WAF, Shield Standard, least-privilege IAM roles, Secrets Manager, HTTPS end to end,
  Session Manager instead of SSH.
- **Monitoring:** 7 CloudWatch alarms, application logs, multi-Region CloudTrail.

## Documents
| Document | What is in it |
|---|---|
| [ARCHITECTURE.md](docs/ARCHITECTURE.md) | Diagrams, domain analysis, decisions, Plan A vs Plan B |
| [DEPLOYMENT.md](docs/DEPLOYMENT.md) | Build from scratch, deploy the app, seed data, update |
| [COST.md](docs/COST.md) | Monthly cost estimate (about $170-180) |
| [TEARDOWN.md](docs/TEARDOWN.md) | Remove everything safely |

## Layout
```
terraform/
  bootstrap/   S3 bucket for Terraform state (run once)
  modules/     network, security, database, compute, web, storage, edge, observability
docs/          architecture, deployment, cost, teardown, diagrams
```

## Quick start
```powershell
aws sso login --profile <profile>
cd terraform
terraform init "-backend-config=backend.hcl"
terraform plan "-out=main.tfplan"
terraform apply main.tfplan
```
First time? Follow [DEPLOYMENT.md](docs/DEPLOYMENT.md) from step 1 (state bucket and certificate).

## Plan A and Plan B
CloudFront is blocked until AWS verifies the account, so the front end runs on its own EC2 web tier
(`enable_cloudfront = false`). After verification, set `enable_cloudfront = true` and apply.
Details in [ARCHITECTURE.md](docs/ARCHITECTURE.md).

## Rules followed
- No credentials in the repository: SSO sign-in only, secrets in AWS Secrets Manager,
  `terraform.tfvars` and state are git-ignored, secret scanning runs on every commit
  (`pip install pre-commit && pre-commit install`).
- Pinned versions: Terraform providers and the exact app commit (`app_git_ref`).
- Every resource is tagged with project, environment and owner.
- Every change goes through `fmt`, `validate` and a reviewed plan before apply.
