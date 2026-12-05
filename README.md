# Salon booking platform on AWS (Terraform)

Infrastructure for a scalable, secure, highly available deployment of the
[Salon booking app](https://github.com/bachellen/Salon-Appointment-Booking-Platform) in **us-east-1**.
This README grows with each build phase; the full architecture, decisions and demo script come in phase 8.

## Layout
```
terraform/
  bootstrap/   S3 bucket for Terraform state (local state, run once)
  modules/     network, security, database, compute, storage, edge, observability
docs/          architecture (docs/ARCHITECTURE.md), cost, teardown, diagrams
```

## Prerequisites
- Terraform >= 1.11 (tested with 1.17), AWS CLI v2
- An IAM Identity Center user with the `SalonTerraformDeployer` permission set
  (`PowerUserAccess` + IAM limited to `salon-*`), logged in with `aws sso login --profile <profile>`.
  No access keys are created or stored anywhere.
- Secret scanning: `pip install pre-commit && pre-commit install`

## Phase 1: state bucket
```bash
cd terraform/bootstrap
cp terraform.tfvars.example terraform.tfvars   # set aws_profile and owner (git-ignored)
terraform init
terraform plan -out=bootstrap.tfplan
terraform apply bootstrap.tfplan
terraform output -raw backend_config > ../backend.hcl   # used by the main configuration
```
Creates: the state bucket `salon-tfstate-<account>-us-east-1` (versioned, encrypted, private, TLS-only,
`prevent_destroy`) and an account-wide S3 Block Public Access setting. Locking uses S3 native lock
files (`use_lockfile = true`); no DynamoDB table (DynamoDB locking is deprecated in Terraform's S3 backend).

The bootstrap's own state is local (`terraform/bootstrap/terraform.tfstate`, git-ignored). If lost,
re-import the bucket with `terraform import aws_s3_bucket.state <bucket-name>`.

## Cost and teardown
See [docs/COST.md](docs/COST.md) and [docs/TEARDOWN.md](docs/TEARDOWN.md).
