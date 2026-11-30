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

module "sg_alb" {
  source = "../../modules/security-group"
  name   = "taskforge-dev-alb-sg"
  vpc_id = module.vpc.vpc_id
  ingress_rules = [
    { port = 80, cidr = "0.0.0.0/0", description = "Allow HTTP from the internet." },
  ]
  allow_all_egress = true
}

module "sg_frontend" {
  source = "../../modules/security-group"
  name   = "taskforge-dev-frontend-sg"
  vpc_id = module.vpc.vpc_id
  ingress_rules = [
    { port = 8080, source_sg_id = module.sg_alb.sg_id, description = "Allow HTTP from the ALB." },
  ]
  allow_all_egress = true

}
module "sg_worker" {
  source = "../../modules/security-group"
  name   = "taskforge-dev-worker-sg"
  vpc_id = module.vpc.vpc_id
}

module "sg_api" {
  source = "../../modules/security-group"
  name   = "taskforge-dev-api-sg"
  vpc_id = module.vpc.vpc_id
  ingress_rules = [
    { port = 8000, source_sg_id = module.sg_alb.sg_id, description = "Allow HTTP from the ALB." },
  ]
  allow_all_egress = true
}
module "sg_rds" {
  source = "../../modules/security-group"
  name   = "taskforge-dev-rds-sg"
  vpc_id = module.vpc.vpc_id
  ingress_rules = [
    { port = 5432, source_sg_id = module.sg_api.sg_id, description = "Allow Postgres from the API." },
    { port = 5432, source_sg_id = module.sg_worker.sg_id, description = "Allow Postgres from the worker." },
  ]
  allow_all_egress = false
}
# Task event queue + DLQ. Worker must use MAX_RECEIVE_COUNT = max_receive_count.
module "sqs" {
  source = "../../modules/sqs"
  name   = "taskforge-dev-task-events"
}

# Subnet group for RDS: both private subnets (2 AZs required by AWS).
module "db_subnet_group" {
  source     = "../../modules/db-subnet-group"
  name       = "taskforge-dev-db"
  subnet_ids = [module.subnet_private_a.subnet_id, module.subnet_private_b.subnet_id]
}

# PostgreSQL 16, smallest size, single-AZ (lab: cut cost on availability).
module "rds" {
  source                 = "../../modules/rds"
  name                   = "taskforge-dev"
  db_name                = "taskforge"
  username               = "taskforge"
  db_subnet_group_name   = module.db_subnet_group.name
  vpc_security_group_ids = [module.sg_rds.sg_id]
}

# One ECR repo per image. CI pushes here later; ECS pulls from here.
module "ecr_backend" {
  source = "../../modules/ecr"
  name   = "taskforge-dev/backend"
}

module "ecr_frontend" {
  source = "../../modules/ecr"
  name   = "taskforge-dev/frontend"
}

# ---------- Logs: one log group per ECS service ----------
module "log_frontend" {
  source = "../../modules/log-group"
  name   = "/ecs/taskforge-dev/frontend"
}

module "log_api" {
  source = "../../modules/log-group"
  name   = "/ecs/taskforge-dev/api"
}

module "log_worker" {
  source = "../../modules/log-group"
  name   = "/ecs/taskforge-dev/worker"
}

# ---------- IAM: trust policy shared by all 3 ECS roles ----------
data "aws_caller_identity" "current" {}

# WHO can assume the roles: ECS tasks, only when acting for our account.
data "aws_iam_policy_document" "ecs_trust" {
  statement {
    actions = ["sts:AssumeRole"]

    principals {
      type        = "Service"
      identifiers = ["ecs-tasks.amazonaws.com"]
    }

    # Blocks "confused deputy": ECS can't use our roles for another account.
    condition {
      test     = "StringEquals"
      variable = "aws:SourceAccount"
      values   = [data.aws_caller_identity.current.account_id]
    }
  }
}

# ---------- IAM: execution role (used by ECS to start tasks, shared) ----------
data "aws_iam_policy_document" "ecs_execution" {
  # ECR login token: registry-wide, cannot be limited to one repo.
  statement {
    actions   = ["ecr:GetAuthorizationToken"]
    resources = ["*"]
  }

  statement {
    actions = [
      "ecr:BatchGetImage",
      "ecr:GetDownloadUrlForLayer",
      "ecr:BatchCheckLayerAvailability",
    ]
    resources = [module.ecr_backend.repository_arn, module.ecr_frontend.repository_arn]
  }

  # ":*" = any log stream inside the group (one stream per task).
  statement {
    actions = ["logs:CreateLogStream", "logs:PutLogEvents"]
    resources = [
      "${module.log_frontend.arn}:*",
      "${module.log_api.arn}:*",
      "${module.log_worker.arn}:*",
    ]
  }

  # ECS reads the DB password and injects it as DB_PASSWORD at task start.
  statement {
    actions   = ["secretsmanager:GetSecretValue"]
    resources = [module.rds.master_user_secret_arn]
  }
}

resource "aws_iam_role" "ecs_execution" {
  name               = "taskforge-dev-ecs-execution"
  assume_role_policy = data.aws_iam_policy_document.ecs_trust.json
}

resource "aws_iam_role_policy" "ecs_execution" {
  name   = "taskforge-dev-ecs-execution"
  role   = aws_iam_role.ecs_execution.id
  policy = data.aws_iam_policy_document.ecs_execution.json
}

# ---------- IAM: task roles (used by our app code) ----------
data "aws_iam_policy_document" "api" {
  statement {
    actions   = ["sqs:SendMessage"]
    resources = [module.sqs.queue_arn]
  }
}

resource "aws_iam_role" "api" {
  name               = "taskforge-dev-api"
  assume_role_policy = data.aws_iam_policy_document.ecs_trust.json
}

resource "aws_iam_role_policy" "api" {
  name   = "taskforge-dev-api"
  role   = aws_iam_role.api.id
  policy = data.aws_iam_policy_document.api.json
}

data "aws_iam_policy_document" "worker" {
  statement {
    actions   = ["sqs:ReceiveMessage", "sqs:DeleteMessage"]
    resources = [module.sqs.queue_arn]
  }
}

resource "aws_iam_role" "worker" {
  name               = "taskforge-dev-worker"
  assume_role_policy = data.aws_iam_policy_document.ecs_trust.json
}

resource "aws_iam_role_policy" "worker" {
  name   = "taskforge-dev-worker"
  role   = aws_iam_role.worker.id
  policy = data.aws_iam_policy_document.worker.json
}

# ---------- ECS cluster ----------
# Lab: Spot for all services (tasks are stateless; a stopped task is replaced). Prod: FARGATE.
module "ecs_cluster" {
  source             = "../../modules/ecs-cluster"
  name               = "taskforge-dev"
  container_insights = "disabled" # prod: "enabled"
  capacity_provider  = "FARGATE_SPOT"
}
