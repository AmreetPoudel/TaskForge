variable "name" {
  type        = string
  description = "Name of the security group, e.g. taskforge-dev-rds."
}

variable "vpc_id" {
  type        = string
  description = "ID of the VPC the security group belongs to."
}

# List of inbound rules. Each rule opens ONE port from ONE source.
# Set exactly one source per rule: cidr (an IP range) OR source_sg_id (another SG).
# Example:
#   [
#     { port = 80,   cidr = "0.0.0.0/0" },                    # from the internet
#     { port = 5432, source_sg_id = module.sg_api.sg_id },    # from the api SG
#   ]
variable "ingress_rules" {
  type = list(object({
    port         = number
    cidr         = optional(string) # optional = may be left out (becomes null)
    source_sg_id = optional(string)
    description  = optional(string)
  }))
  default     = [] # no rules = nothing can connect in (e.g. the worker)
  description = "Inbound rules: one port from one source (cidr or source_sg_id) each."
}

# Same as the AWS console default. Terraform does NOT add this by default,
# so without it tasks can't reach ECR/SQS/etc. Set false to restrict outbound.
variable "allow_all_egress" {
  type        = bool
  default     = true
  description = "Allow all outbound traffic (AWS console default)."
}
