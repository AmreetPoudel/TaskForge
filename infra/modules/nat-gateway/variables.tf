variable "name" {
  type        = string
  description = "Name tag for the NAT gateway and its Elastic IP."
}

variable "subnet_id" {
  type        = string
  description = "ID of the public subnet to place the NAT gateway in."
}
