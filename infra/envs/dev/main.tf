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

# ---------- IAM ----------
# Reads our account ID (same as `aws sts get-caller-identity`), used in trust policies.
data "aws_caller_identity" "current" {}

# ---------- Role 1: execution role (used by ECS itself, shared by all 3 services) ----------
resource "aws_iam_role" "ecs_execution" {
  name = "taskforge-dev-ecs-execution"

  # Trust policy: WHO may ask for this role's keys -> ECS, only for our account.
  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Action    = "sts:AssumeRole"
      Principal = { Service = "ecs-tasks.amazonaws.com" }
      Condition = {
        StringEquals = { "aws:SourceAccount" = data.aws_caller_identity.current.account_id }
      }
    }]
  })
}

# Permission policy: WHAT ECS can do while starting/running our tasks.
#i)   login           → GetAuthorizationToken on "*"
#ii)  pull image      → only backend + frontend repos
#iii) logs            → only our 3 log groups
#iv)  DB password     → only the RDS secret
resource "aws_iam_role_policy" "ecs_execution" {
  name = "taskforge-dev-ecs-execution"
  role = aws_iam_role.ecs_execution.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        # ECR login token: registry-wide, cannot be limited to one repo.
        Effect   = "Allow"
        Action   = "ecr:GetAuthorizationToken"
        Resource = "*"
      },
      {
        # Pull images from our 2 repos only.
        Effect = "Allow"
        Action = [
          "ecr:BatchGetImage",
          "ecr:GetDownloadUrlForLayer",
          "ecr:BatchCheckLayerAvailability",
        ]
        Resource = [module.ecr_backend.repository_arn, module.ecr_frontend.repository_arn]
      },
      {
        # Write container logs. ":*" = any log stream inside the group (one per task).
        Effect = "Allow"
        Action = ["logs:CreateLogStream", "logs:PutLogEvents"]
        Resource = [
          "${module.log_frontend.arn}:*",
          "${module.log_api.arn}:*",
          "${module.log_worker.arn}:*",
        ]
      },
      {
        # Read the DB password; ECS injects it as DB_PASSWORD at task start.
        Effect   = "Allow"
        Action   = "secretsmanager:GetSecretValue"
        Resource = module.rds.master_user_secret_arn
      },
    ]
  })
}

# ---------- Role 2: api task role (used by the api code) ----------
#Role 2  api        → code: send to queue

resource "aws_iam_role" "api" {
  name = "taskforge-dev-api"

  # Trust policy: same as above -> ECS asks for the keys on behalf of the api.
  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Action    = "sts:AssumeRole"
      Principal = { Service = "ecs-tasks.amazonaws.com" }
      Condition = {
        StringEquals = { "aws:SourceAccount" = data.aws_caller_identity.current.account_id }
      }
    }]
  })
}

# Permission policy: api only sends messages to the queue.
resource "aws_iam_role_policy" "api" {
  name = "taskforge-dev-api"
  role = aws_iam_role.api.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect   = "Allow"
      Action   = "sqs:SendMessage"
      Resource = module.sqs.queue_arn
    }]
  })
}

# ---------- Role 3: worker task role (used by the worker code) ----------
#Role 3  worker     → code: receive + delete from queue

resource "aws_iam_role" "worker" {
  name = "taskforge-dev-worker"

  # Trust policy: same as above -> ECS asks for the keys on behalf of the worker.
  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Action    = "sts:AssumeRole"
      Principal = { Service = "ecs-tasks.amazonaws.com" }
      Condition = {
        StringEquals = { "aws:SourceAccount" = data.aws_caller_identity.current.account_id }
      }
    }]
  })
}

# Permission policy: worker only receives and deletes messages.
resource "aws_iam_role_policy" "worker" {
  name = "taskforge-dev-worker"
  role = aws_iam_role.worker.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect   = "Allow"
      Action   = ["sqs:ReceiveMessage", "sqs:DeleteMessage"]
      Resource = module.sqs.queue_arn
    }]
  })
}

# ---------- ECS cluster ----------
# Lab: Spot for all services (tasks are stateless; a stopped task is replaced). Prod: FARGATE.
module "ecs_cluster" {
  source             = "../../modules/ecs-cluster"
  name               = "taskforge-dev"
  container_insights = "disabled" # prod: "enabled"
  capacity_provider  = "FARGATE_SPOT"
}

# ---------- ALB: public entry point ----------
# /api/* -> api target group; everything else -> frontend (default).
module "alb" {
  source              = "../../modules/alb"
  name                = "taskforge-dev"
  vpc_id              = module.vpc.vpc_id
  subnet_ids          = [module.subnet_public_a.subnet_id, module.subnet_public_b.subnet_id]
  security_group_ids  = [module.sg_alb.sg_id]
  default_port        = 8080
  default_health_path = "/healthz"
  path_rules = [
    { name = "api", path = "/api/*", port = 8000, health_path = "/api/healthz" },
  ]
}

# ---------- ECS services (task definition + service each) ----------
module "svc_frontend" {
  source             = "../../modules/ecs-service"
  name               = "taskforge-dev-frontend"
  cluster_arn        = module.ecs_cluster.cluster_arn
  image              = "${module.ecr_frontend.repository_url}:${var.frontend_image_tag}"
  container_port     = 8080
  execution_role_arn = aws_iam_role.ecs_execution.arn
  # no task_role_arn: nginx calls no AWS APIs
  log_group_name     = module.log_frontend.name
  subnet_ids         = [module.subnet_private_a.subnet_id, module.subnet_private_b.subnet_id]
  security_group_ids = [module.sg_frontend.sg_id]
  target_group_arn   = module.alb.default_target_group_arn
  # Wait for: ALB listener (target group must be attached first) and the role's
  # permission policy (a role referenced by ARN doesn't wait for its policy).
  depends_on = [
    module.alb,
    aws_iam_role_policy.ecs_execution,
  ]
}

module "svc_api" {
  source             = "../../modules/ecs-service"
  name               = "taskforge-dev-api"
  cluster_arn        = module.ecs_cluster.cluster_arn
  image              = "${module.ecr_backend.repository_url}:${var.backend_image_tag}"
  container_port     = 8000
  execution_role_arn = aws_iam_role.ecs_execution.arn
  task_role_arn      = aws_iam_role.api.arn
  log_group_name     = module.log_api.name
  subnet_ids         = [module.subnet_private_a.subnet_id, module.subnet_private_b.subnet_id]
  security_group_ids = [module.sg_api.sg_id]
  target_group_arn   = module.alb.path_target_group_arns["api"]
  depends_on = [
    module.alb,
    aws_iam_role_policy.ecs_execution,
    aws_iam_role_policy.api,
  ]

  environment = {
    DB_HOST           = module.rds.endpoint
    DB_USER           = "taskforge"
    DB_NAME           = "taskforge"
    DB_SSLMODE        = "require"
    QUEUE_URL         = module.sqs.queue_url
    AWS_REGION        = "ap-south-1"
    MAX_RECEIVE_COUNT = tostring(module.sqs.max_receive_count)
  }
  secrets = {
    DB_PASSWORD = "${module.rds.master_user_secret_arn}:password::" # only the "password" key of the secret JSON
  }
}

module "svc_worker" {
  source             = "../../modules/ecs-service"
  name               = "taskforge-dev-worker"
  cluster_arn        = module.ecs_cluster.cluster_arn
  image              = "${module.ecr_backend.repository_url}:${var.backend_image_tag}" # same image as api
  command            = ["python", "-m", "taskforge.worker"]                            # different command
  execution_role_arn = aws_iam_role.ecs_execution.arn
  task_role_arn      = aws_iam_role.worker.arn
  log_group_name     = module.log_worker.name
  subnet_ids         = [module.subnet_private_a.subnet_id, module.subnet_private_b.subnet_id]
  security_group_ids = [module.sg_worker.sg_id]
  depends_on = [
    aws_iam_role_policy.ecs_execution,
    aws_iam_role_policy.worker,
  ]

  environment = {
    DB_HOST           = module.rds.endpoint
    DB_USER           = "taskforge"
    DB_NAME           = "taskforge"
    DB_SSLMODE        = "require"
    QUEUE_URL         = module.sqs.queue_url
    AWS_REGION        = "ap-south-1"
    MAX_RECEIVE_COUNT = tostring(module.sqs.max_receive_count)
  }
  secrets = {
    DB_PASSWORD = "${module.rds.master_user_secret_arn}:password::"
  }
}
