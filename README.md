# TaskForge

A small task-processing app (frontend, API, worker, Postgres, SQS) deployed to AWS with Terraform: first on ECS Fargate, then on EKS.

## Architecture (ECS)

```mermaid
flowchart LR
    user([User]) --> alb[ALB]
    subgraph VPC["VPC · 2 AZs · private subnets"]
        alb -->|"/*"| fe[Frontend<br/>nginx]
        alb -->|"/api/*"| api[API<br/>FastAPI]
        api --> rds[(RDS Postgres)]
        wk[Worker] --> rds
    end
    api -->|send| sqs[[SQS]]
    sqs -->|pull| wk
    sqs -.->|3 failures| dlq[[DLQ]]
```

- **Compute:** ECS Fargate (Spot, ARM64), 3 services in private subnets
- **Data:** RDS Postgres (encrypted, SSL required, password managed by AWS in Secrets Manager)
- **Security:** least-privilege IAM: one execution role for ECS, separate task roles for API (send) and worker (receive/delete), no access keys
- **Infra:** Terraform with small reusable modules, S3 remote state

**Full architecture**

![TaskForge on AWS ECS Fargate](images/architecture-ecs.png)

**IAM roles: who assumes what, and what each role can do**

![ECS IAM roles](images/iam-roles.png)

## Branches

| Branch | Contents |
|---|---|
| `main` | app + shared infra (VPC, RDS, SQS, ECR) |
| `ecs` | full ECS deployment (cluster, IAM, services, ALB) |
| `eks` | coming next |

## Run locally

```sh
cd app
docker compose up --build    # http://localhost:8080
```
Put `fail` in a task title to see 3 retries then the DLQ; `slow` for a 15s job.

## Deploy to AWS (`ecs` branch)

```sh
# 1. state bucket
cd infra/bootstrap && terraform init && terraform apply

# 2. ECR repos first (images must exist before services start)
cd ../envs/dev && terraform init
terraform apply -target=module.ecr_backend -target=module.ecr_frontend \
  -var backend_image_tag=v1 -var frontend_image_tag=v1

# 3. build + push images (ARM64), from the repo root
cd ../../..
REGISTRY=<account-id>.dkr.ecr.ap-south-1.amazonaws.com
aws ecr get-login-password --region ap-south-1 | docker login --username AWS --password-stdin $REGISTRY
docker build --target runtime -t $REGISTRY/taskforge-dev/backend:v1 app/backend
docker build -t $REGISTRY/taskforge-dev/frontend:v1 app/frontend
docker push $REGISTRY/taskforge-dev/backend:v1
docker push $REGISTRY/taskforge-dev/frontend:v1

# 4. everything else -> prints alb_url
cd infra/envs/dev
terraform apply -var backend_image_tag=v1 -var frontend_image_tag=v1
```

**Destroy** (in this order; check step 1 says "Destroy complete" before step 2, because the bucket holds dev's state):
```sh
cd infra/envs/dev && terraform destroy -var backend_image_tag=v1 -var frontend_image_tag=v1
cd ../../bootstrap && terraform destroy
```
