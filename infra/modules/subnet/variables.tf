variable "vpc_id" {
  type        = string
  description = "ID of the VPC the subnet belongs to."
}

variable "cidr_block" {
  type        = string
  description = "CIDR block for the subnet, e.g. 10.0.1.0/24."
}

variable "availability_zone" {
  type        = string
  description = "AZ to place the subnet in, e.g. ap-south-1a."
}

variable "name" {
  type        = string
  description = "Name tag for the subnet."
}
