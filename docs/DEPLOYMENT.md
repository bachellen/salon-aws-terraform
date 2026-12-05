# Deployment

How to build the whole environment from an empty AWS account, deploy the app, and update it.
Commands are for PowerShell on Windows unless marked `bash` (Git Bash or Session Manager).

## 1. Before you start
- Terraform >= 1.11 (tested 1.17), AWS CLI v2, Git, Node.js (for the front end build).
- An IAM Identity Center user with the `SalonTerraformDeployer` permission set. No access keys.
- Sign in:
```powershell
aws sso login --profile <profile>
```

## 2. State bucket (once)
```powershell
cd terraform/bootstrap
copy terraform.tfvars.example terraform.tfvars   # set aws_profile and owner
terraform init
terraform plan "-out=bootstrap.tfplan"
terraform apply bootstrap.tfplan
terraform output -raw backend_config > ../backend.hcl
cd ..
```
Creates the private, versioned S3 bucket for Terraform state (locking uses S3 lock files).

## 3. HTTPS certificate (once)
There is no domain, so the load balancer uses a self-signed certificate imported into ACM (bash):
```bash
openssl req -x509 -newkey rsa:2048 -nodes -days 365 -keyout alb.key -out alb.crt \
  -subj "/CN=salon-alb" -addext "subjectAltName=DNS:*.us-east-1.elb.amazonaws.com"
aws acm import-certificate --profile <profile> --region us-east-1 \
  --certificate fileb://alb.crt --private-key fileb://alb.key --query CertificateArn --output text
rm alb.key   # the private key is now only in ACM
```
Put the printed ARN in `terraform.tfvars` as `alb_certificate_arn`.

## 4. Main environment
```powershell
copy terraform.tfvars.example terraform.tfvars   # aws_profile, owner, alb_certificate_arn
# Plan B (CloudFront not available yet):  enable_cloudfront = false
terraform init "-backend-config=backend.hcl"
terraform fmt -check -recursive
terraform validate
terraform plan "-out=main.tfplan"     # read it before applying
terraform apply main.tfplan
terraform output app_url
```
Takes about 20-30 minutes (RDS Multi-AZ is the slowest part). On boot each server installs
the app from Git at the exact commit in `app_git_ref`, reads its secrets from Secrets Manager,
and registers with the load balancer once `/health` answers.

## 5. Front end
Build React and upload it to the private S3 bucket (bash, from the app repository):
```bash
AWS_PROFILE=<profile> TF_DIR=../salon-aws-terraform/terraform scripts/deploy-frontend.sh
```
Plan B: the web servers pick up the new build at once (SSM Run Command) and re-sync every
5 minutes. Plan A: the CloudFront cache is invalidated.

## 6. Sample data
Open a Session Manager shell on one **API** server (EC2 > Instances > Connect > Session Manager),
then (bash):
```bash
cd /opt/salon/app/backend
read -rsp 'Seed password: ' SEED_PASSWORD; echo; export SEED_PASSWORD
HOME=/tmp runuser -u salon --preserve-environment -- /opt/salon/venv/bin/python manage.py seed_demo
unset SEED_PASSWORD
```
Creates users `admin`, `priya` (staff) and `demo` (customer) with your password, 3 services
and 21 slots over the next 3 days. Safe to run again.

## 7. Check it works
Open `terraform output app_url` in a browser and accept the certificate warning, then:
- `/health` returns `ok`; `/api/services/` without login returns 401;
- log in as `demo`, book a slot, try to book it again (refused), cancel it;
- EC2 > Target groups: all targets healthy; CloudWatch > Alarms: all OK.

## Updating
| Change | How |
|---|---|
| Back end or server setup | Push to the app repo, set `app_git_ref` to the new commit SHA, plan, apply. Instance refresh replaces the servers one at a time (about 10-15 minutes) |
| Front end only | Run `deploy-frontend.sh` (step 5); no Terraform needed |
| Infrastructure | Edit Terraform, `fmt`, `validate`, plan, read the plan, apply |
| Switch to Plan A | Once the account is verified for CloudFront: `enable_cloudfront = true`, plan, apply, then run step 5 again |

## Removing everything
See [TEARDOWN.md](TEARDOWN.md). Cost while running: [COST.md](COST.md).
