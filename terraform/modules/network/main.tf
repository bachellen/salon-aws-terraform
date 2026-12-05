# Network: one VPC, three tiers x two Availability Zones.
#
#   tier      AZ a            AZ b            route to internet
#   public    10.0.0.0/24     10.0.1.0/24     Internet Gateway   (ALB, NAT gateway)
#   app       10.0.10.0/24    10.0.11.0/24    NAT gateway        (EC2, outbound only)
#   db        10.0.20.0/24    10.0.21.0/24    none               (RDS)

resource "aws_vpc" "this" {
  cidr_block           = var.vpc_cidr
  enable_dns_support   = true # required for RDS endpoints and VPC endpoints
  enable_dns_hostnames = true
  tags                 = { Name = "${var.name}-vpc" }
}

# The default security group allows all traffic between its members; strip it so it
# cannot be used by accident. Every resource gets its own explicit group instead.
resource "aws_default_security_group" "this" {
  vpc_id = aws_vpc.this.id
  tags   = { Name = "${var.name}-default-unused" }
}

# ---------------- Subnets ----------------
resource "aws_subnet" "public" {
  count             = length(var.azs)
  vpc_id            = aws_vpc.this.id
  availability_zone = var.azs[count.index]
  cidr_block        = var.public_subnet_cidrs[count.index]
  # Nothing launched here gets a public IP automatically (ALB and NAT get their own).
  map_public_ip_on_launch = false
  tags                    = { Name = "${var.name}-public-${var.azs[count.index]}", tier = "public" }
}

resource "aws_subnet" "app" {
  count             = length(var.azs)
  vpc_id            = aws_vpc.this.id
  availability_zone = var.azs[count.index]
  cidr_block        = var.app_subnet_cidrs[count.index]
  tags              = { Name = "${var.name}-app-${var.azs[count.index]}", tier = "app" }
}

resource "aws_subnet" "db" {
  count             = length(var.azs)
  vpc_id            = aws_vpc.this.id
  availability_zone = var.azs[count.index]
  cidr_block        = var.db_subnet_cidrs[count.index]
  tags              = { Name = "${var.name}-db-${var.azs[count.index]}", tier = "db" }
}

# ---------------- Internet and NAT gateways ----------------
resource "aws_internet_gateway" "this" {
  vpc_id = aws_vpc.this.id
  tags   = { Name = "${var.name}-igw" }
}

# ONE NAT gateway (in the first AZ) to save ~$33/month + $3.65 for its IP.
# Trade-off: if AZ a fails, instances in AZ b lose OUTBOUND internet access (package
# installs, GitHub, PyPI); inbound traffic via the ALB keeps working.
# Upgrade path to one NAT per AZ: set count = length(var.azs) on the EIP and NAT gateway
# below, and in aws_route.app_default use aws_nat_gateway.this[count.index].id.
# The app route tables are already one per AZ, so nothing else changes.
resource "aws_eip" "nat" {
  count  = 1
  domain = "vpc"
  tags   = { Name = "${var.name}-nat-eip-${var.azs[count.index]}" }
}

resource "aws_nat_gateway" "this" {
  count         = 1
  allocation_id = aws_eip.nat[count.index].id
  subnet_id     = aws_subnet.public[count.index].id
  tags          = { Name = "${var.name}-nat-${var.azs[count.index]}" }

  depends_on = [aws_internet_gateway.this]
}

# ---------------- Route tables ----------------
# Public: default route to the Internet Gateway.
resource "aws_route_table" "public" {
  vpc_id = aws_vpc.this.id
  tags   = { Name = "${var.name}-rt-public" }
}

resource "aws_route" "public_default" {
  route_table_id         = aws_route_table.public.id
  destination_cidr_block = "0.0.0.0/0"
  gateway_id             = aws_internet_gateway.this.id
}

resource "aws_route_table_association" "public" {
  count          = length(var.azs)
  subnet_id      = aws_subnet.public[count.index].id
  route_table_id = aws_route_table.public.id
}

# App: one route table per AZ (ready for one NAT per AZ), default route to the NAT gateway.
resource "aws_route_table" "app" {
  count  = length(var.azs)
  vpc_id = aws_vpc.this.id
  tags   = { Name = "${var.name}-rt-app-${var.azs[count.index]}" }
}

resource "aws_route" "app_default" {
  count                  = length(var.azs)
  route_table_id         = aws_route_table.app[count.index].id
  destination_cidr_block = "0.0.0.0/0"
  nat_gateway_id         = aws_nat_gateway.this[0].id # per-AZ NAT: aws_nat_gateway.this[count.index].id
}

resource "aws_route_table_association" "app" {
  count          = length(var.azs)
  subnet_id      = aws_subnet.app[count.index].id
  route_table_id = aws_route_table.app[count.index].id
}

# Database: only the implicit local VPC route. The database can never reach the internet.
resource "aws_route_table" "db" {
  vpc_id = aws_vpc.this.id
  tags   = { Name = "${var.name}-rt-db" }
}

resource "aws_route_table_association" "db" {
  count          = length(var.azs)
  subnet_id      = aws_subnet.db[count.index].id
  route_table_id = aws_route_table.db.id
}

# ---------------- S3 gateway endpoint ----------------
# Traffic from the app tier to S3 stays on the AWS network and skips the NAT gateway
# (no NAT data-processing charge). Gateway endpoints are free.
resource "aws_vpc_endpoint" "s3" {
  vpc_id            = aws_vpc.this.id
  service_name      = "com.amazonaws.${var.region}.s3"
  vpc_endpoint_type = "Gateway"
  # App and (plan B) web route tables. Listed here only: a separate association resource
  # for the same endpoint would fight with this list.
  route_table_ids = concat(aws_route_table.app[*].id, aws_route_table.web[*].id)
  tags            = { Name = "${var.name}-s3-endpoint" }
}

# ---------------- Web tier subnets (PLAN B only) ----------------
# While CloudFront is unavailable, a separate web tier serves the React build. It gets its own
# private subnets, route tables and NACL (nacl.tf), so it is isolated from the API and database
# at the subnet level too, not only by security groups.
locals {
  web_azs = var.create_web_subnets ? var.azs : []
}

resource "aws_subnet" "web" {
  count             = length(local.web_azs)
  vpc_id            = aws_vpc.this.id
  availability_zone = local.web_azs[count.index]
  cidr_block        = var.web_subnet_cidrs[count.index]
  tags              = { Name = "${var.name}-web-${local.web_azs[count.index]}", tier = "web" }
}

# One route table per AZ, default route to the (single) NAT gateway, like the app tier.
resource "aws_route_table" "web" {
  count  = length(local.web_azs)
  vpc_id = aws_vpc.this.id
  tags   = { Name = "${var.name}-rt-web-${local.web_azs[count.index]}" }
}

resource "aws_route" "web_default" {
  count                  = length(local.web_azs)
  route_table_id         = aws_route_table.web[count.index].id
  destination_cidr_block = "0.0.0.0/0"
  nat_gateway_id         = aws_nat_gateway.this[0].id
}

resource "aws_route_table_association" "web" {
  count          = length(local.web_azs)
  subnet_id      = aws_subnet.web[count.index].id
  route_table_id = aws_route_table.web[count.index].id
}
