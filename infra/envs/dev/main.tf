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
  source      = "../../modules/igw"
  aws_vpc_id  = module.vpc.vpc_id
  name        = "taskforge-dev-igw"
}