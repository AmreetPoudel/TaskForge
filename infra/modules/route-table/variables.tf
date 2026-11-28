variable "vpc_id" {
  type        = string
  description = "ID of the VPC the route table belongs to."
}

variable "cidr_block" {
  type        = string
  description = "Destination CIDR of the route, e.g. 0.0.0.0/0 for all internet traffic."
}

variable "gateway_id" {
  type        = string
  default     = null
  description = "Internet gateway ID (public route table). Leave null for NAT routes."
}

variable "nat_gateway_id" {
  type        = string
  default     = null
  description = "NAT gateway ID (private route table). Leave null for IGW routes."
}

variable "name" {
  type        = string
  description = "Name tag for the route table."
}

variable "subnet_ids" {
  type        = list(string)
  description = "IDs of the subnets that use this route table."
}
