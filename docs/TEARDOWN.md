# Teardown runbook

Destroy in the reverse order of creation. Each step needs an explicit `terraform destroy` confirmation.

## 1. Main environment (phases 2-7)
Run in PowerShell from `C:\w\salon-aws-terraform\terraform` (quote `-flag=value` arguments):
```powershell
aws sso login --profile <profile>
terraform plan -destroy "-out=destroy.tfplan"   # read the list: everything shown will be deleted
terraform apply destroy.tfplan
terraform state list                            # must print nothing
```
What disappears, by phase:
- Phase 2 network: VPC, 6 subnets, Internet Gateway, **NAT gateway + Elastic IP** (billed hourly), route tables, NACLs, S3 endpoint.
_Later phases are added here as they are built._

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
