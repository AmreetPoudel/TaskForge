variable "vpc_cidr" {
  type        = string
  description = "The subnet CIDR block for the VPC."
}

variable "name" {
  type        = string
  description = "Name prefix for resources, e.g. taskforge-dev"
}
