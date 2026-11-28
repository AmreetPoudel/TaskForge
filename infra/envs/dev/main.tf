# VPC is regional: it spans every AZ in ap-south-1. AZs are chosen per subnet.
module "vpc" {
  source   = "../../modules/vpc"
  name     = "taskforge-dev"
  vpc_cidr = "10.0.0.0/16"
}

# Private subnets: ECS tasks and RDS. No public IPs; they reach the internet
# only outbound, through the NAT gateway (see rt_private).
module "subnet_private_a" {
  source            = "../../modules/subnet"
  vpc_id            = module.vpc.vpc_id
  cidr_block        = "10.0.1.0/24"
  availability_zone = "ap-south-1a"
  name              = "taskforge-dev-private-a"
}

module "subnet_private_b" {
  source            = "../../modules/subnet"
  vpc_id            = module.vpc.vpc_id
  cidr_block        = "10.0.2.0/24"
  availability_zone = "ap-south-1b"
  name              = "taskforge-dev-private-b"
}

# Public subnets: ALB and NAT gateway. Only "public" because rt_public routes
# them to the IGW; a subnet by itself is neither public nor private.
module "subnet_public_a" {
  source            = "../../modules/subnet"
  vpc_id            = module.vpc.vpc_id
  cidr_block        = "10.0.101.0/24"
  availability_zone = "ap-south-1a"
  name              = "taskforge-dev-public-a"
}

module "subnet_public_b" {
  source            = "../../modules/subnet"
  vpc_id            = module.vpc.vpc_id
  cidr_block        = "10.0.102.0/24"
  availability_zone = "ap-south-1b"
  name              = "taskforge-dev-public-b"
}

# Internet gateway: attached to the VPC via vpc_id. Does nothing until a route
# table sends traffic to it.
module "igw" {
  source = "../../modules/igw"
  vpc_id = module.vpc.vpc_id
  name   = "taskforge-dev-igw"
}

# Public route table: ONE table shared by both public subnets.
# Routes: 10.0.0.0/16 -> local (added by AWS automatically, inside the VPC)
#         0.0.0.0/0   -> IGW   (everything else; most specific match wins)
module "rt_public" {
  source     = "../../modules/route-table"
  vpc_id     = module.vpc.vpc_id
  name       = "taskforge-dev-public"
  cidr_block = "0.0.0.0/0"
  gateway_id = module.igw.igw_id
  subnet_ids = [module.subnet_public_a.subnet_id, module.subnet_public_b.subnet_id]
}

# One NAT gateway in public-a, shared by both private subnets (lab: saves cost;
# production: one NAT per AZ so an AZ outage doesn't cut the other AZ off).
# depends_on: the NAT sends traffic out via the IGW, but nothing references the
# IGW directly, so we tell Terraform the order explicitly.
# depends_on is always a list and only takes direct references (no variables).
module "ngw" {
  source     = "../../modules/nat-gateway"
  name       = "taskforge-dev-nat"
  subnet_id  = module.subnet_public_a.subnet_id
  depends_on = [module.igw]
}

# Private route table: ONE table shared by both private subnets (1 NAT = 1 target).
# Flow: private subnet -> NAT (in public-a) -> rt_public -> IGW -> internet.
# No NAT -> IGW route needed: the NAT lives in a public subnet, so rt_public covers it.
# Uses nat_gateway_id (not gateway_id): putting a NAT ID in gateway_id causes a
# diff on every plan. HA version: 2 NATs + 2 private route tables, one per AZ.
module "rt_private" {
  source         = "../../modules/route-table"
  vpc_id         = module.vpc.vpc_id
  name           = "taskforge-dev-private"
  cidr_block     = "0.0.0.0/0"
  nat_gateway_id = module.ngw.nat_gateway_id
  subnet_ids     = [module.subnet_private_a.subnet_id, module.subnet_private_b.subnet_id]
}

