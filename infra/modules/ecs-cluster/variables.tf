variable "name" {
  type        = string
  description = "Cluster name, e.g. myapp-dev."
}

variable "container_insights" {
  type        = string
  default     = "disabled"
  description = "Detailed per-task metrics (extra CloudWatch cost). Lab: disabled; prod: enabled."
}

variable "capacity_provider" {
  type        = string
  default     = "FARGATE"
  description = "Default place tasks run. FARGATE_SPOT is ~70% cheaper but AWS can stop tasks; prod: FARGATE."

  validation {
    condition     = contains(["FARGATE", "FARGATE_SPOT"], var.capacity_provider)
    error_message = "capacity_provider must be FARGATE or FARGATE_SPOT."
  }
}
