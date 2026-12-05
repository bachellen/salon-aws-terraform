# Teardown runbook

Destroy in the reverse order of creation. Each step needs an explicit `terraform destroy` confirmation.

## 1. Main environment (phases 2-7)
Run in PowerShell from `C:\w\salon-aws-terraform\terraform` (quote `-flag=value` arguments):
```powershell
aws sso login --profile <profile>
# a) RDS has deletion protection: turn it off first (add to terraform.tfvars, then apply)
#    db_deletion_protection = false
terraform plan "-out=unprotect.tfplan"          # must show only deletion_protection true -> false
terraform apply unprotect.tfplan
# b) destroy everything in the main configuration
terraform plan -destroy "-out=destroy.tfplan"   # read the list: everything shown will be deleted
terraform apply destroy.tfplan
terraform state list                            # must print nothing
```
What disappears, by phase:
- Phase 2 network: VPC, 6 subnets, Internet Gateway, **NAT gateway + Elastic IP** (billed hourly), route tables, NACLs, S3 endpoint.
- Phase 3 security and database: security groups, both WAF web ACLs, the Django secret (deleted
  immediately, no recovery window), **RDS Multi-AZ** (billed hourly), its subnet and parameter groups,
  the RDS log group.

**Left behind on purpose by the database destroy (they keep costing storage until deleted):**
- the final snapshot `salon-prod-db-final` (RDS > Snapshots > Manual);
- retained automated backups (RDS > Automated backups > Retained), kept until their 7 days expire.
Delete both when you are sure you do not need the data. The final snapshot name must not exist
before the next destroy, or that destroy fails.
- Phase 4 compute: **ALB** (billed hourly) + listener + target group + WAF association, Auto Scaling
  group (its **EC2 instances**, billed hourly, are terminated), launch template, instance role and
  profile, app log groups (their logs are deleted).

- Phase 5 storage and edge: the site bucket **with its objects** (`force_destroy`: the React
  build is re-creatable from git). Plan A also: CloudFront distribution (Terraform disables it,
  then deletes it; 5-15 minutes), SPA function, Origin Access Control. Plan B instead: the web
  tier (its Auto Scaling group and **EC2 instances**, launch template, target group, role,
  security group, web subnets, route tables, NACL, log groups).
- Phase 6 observability: the 7 CloudWatch alarms, the CloudTrail trail, its CloudWatch log
  group and IAM role, and its S3 bucket **with all trail log files** (`force_destroy`).

**Not managed by Terraform (created by hand for the HTTPS test), delete separately:**
```powershell
aws acm delete-certificate --profile <profile> --region us-east-1 --certificate-arn <alb_certificate_arn>
```
It is free, but delete it after the ALB is gone (ACM refuses while a listener uses it).

## 2. State bucket (phase 1) - only when everything else is gone
The bucket has `prevent_destroy = true` and is versioned, so it is removed deliberately:
```bash
# a) confirm the main state is empty
terraform -chdir=terraform state list        # must print nothing

# b) empty the bucket, including all old versions (cannot be undone)
aws s3api delete-objects --bucket <bucket> --profile <profile> \
  --delete "$(aws s3api list-object-versions --bucket <bucket> --profile <profile> \
  --query '{Objects: [Versions, DeleteMarkers][][].{Key: Key, VersionId: VersionId}}' --output json)"

# c) remove prevent_destroy from terraform/bootstrap/main.tf, then
cd terraform/bootstrap && terraform destroy
```
The account-wide S3 Block Public Access setting is removed in the same destroy.

## 3. Verify nothing is still billing
Billing and Cost Management > Bills (next day), and in us-east-1: EC2 (instances, NAT gateways,
Elastic IPs, load balancers), RDS (instances and **manual snapshots**), CloudFront, WAF.
