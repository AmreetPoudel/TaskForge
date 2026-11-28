module "vpc" {
  source   = "../../modules/vpc"
  name     = "taskforge-dev"
  vpc_cidr = "10.0.0.0/16"
}

# Private subnets: ECS tasks and RDS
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

# Public subnets: ALB and NAT gateway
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

module "igw" {
  source = "../../modules/igw"
  vpc_id = module.vpc.vpc_id
  name   = "taskforge-dev-igw"
}
# Public route table: all internet traffic (0.0.0.0/0) goes to the IGW.
# Associated with both public subnets -> this is what makes them "public".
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
module "nat" {
  source     = "../../modules/nat-gateway"
  name       = "taskforge-dev-nat"
  subnet_id  = module.subnet_public_a.subnet_id
  depends_on = [module.igw]
}
