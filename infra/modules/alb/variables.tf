variable "name" {
  type        = string
  description = "Name prefix for the ALB and its target groups, e.g. myapp-dev."
}

variable "vpc_id" {
  type        = string
  description = "VPC the target groups belong to."
}

variable "subnet_ids" {
  type        = list(string)
  description = "Public subnets for the ALB (at least 2 AZs)."
}

variable "security_group_ids" {
  type        = list(string)
  description = "Security groups attached to the ALB."
}

# Default target group: gets every request that matches no path rule (e.g. the frontend).
variable "default_port" {
  type        = number
  description = "Container port of the default target group."
}

variable "default_health_path" {
  type        = string
  default     = "/"
  description = "Health check path of the default target group."
}

# Extra routes. Each one creates a target group + a listener rule.
# Example: [{ name = "api", path = "/api/*", port = 8000, health_path = "/api/healthz" }]
variable "path_rules" {
  type = list(object({
    name        = string
    path        = string
    port        = number
    health_path = string
  }))
  default     = []
  description = "Path-based routes: requests matching path go to a target group on port."
}

variable "deletion_protection" {
  type        = bool
  default     = false
  description = "Block deleting the ALB. Lab: false; prod: true."
}
