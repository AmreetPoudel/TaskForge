variable "name" {
  type        = string
  description = "Service name, e.g. myapp-dev-api. Also the task definition family and container name."
}

variable "cluster_arn" {
  type        = string
  description = "ECS cluster the service runs in."
}

# ---------- Task definition (the recipe) ----------
variable "image" {
  type        = string
  description = "Full image address: <ecr repo url>:<tag>. Never use :latest."
}

variable "command" {
  type        = list(string)
  default     = null
  description = "Overrides the image's CMD. null = use the image default."
}

variable "cpu" {
  type        = number
  default     = 256
  description = "CPU units (1024 = 1 vCPU). 256 = smallest Fargate size."
}

variable "memory" {
  type        = number
  default     = 512
  description = "Memory in MB. 512 = smallest for 256 CPU."
}

variable "container_port" {
  type        = number
  default     = null
  description = "Port the app listens on. null = no port (e.g. a queue worker)."
}

variable "environment" {
  type        = map(string)
  default     = {}
  description = "Plain env vars: { NAME = value }. Never put secrets here."
}

variable "secrets" {
  type        = map(string)
  default     = {}
  description = "Secret env vars: { NAME = secret ARN (optionally :jsonkey::) }. ECS reads them at start."
}

variable "execution_role_arn" {
  type        = string
  description = "Role ECS uses to start the task: pull image, read secrets, write logs."
}

variable "task_role_arn" {
  type        = string
  default     = null
  description = "Role the app code uses to call AWS APIs. null = app calls no AWS APIs."
}

variable "log_group_name" {
  type        = string
  description = "CloudWatch log group the container output goes to."
}

# ---------- Service (keeps N tasks running) ----------
variable "subnet_ids" {
  type        = list(string)
  description = "Subnets the tasks run in (private)."
}

variable "security_group_ids" {
  type        = list(string)
  description = "Security groups attached to each task."
}

variable "desired_count" {
  type        = number
  default     = 1
  description = "How many tasks to keep running. Lab: 1; prod: 2+ (one per AZ)."
}

variable "target_group_arn" {
  type        = string
  default     = null
  description = "ALB target group to register tasks in. null = not behind a load balancer."
}
