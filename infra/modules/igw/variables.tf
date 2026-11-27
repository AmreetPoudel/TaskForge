variable "name" {
  type        = string
  description = "The name of the Internet Gateway"
}
variable "vpc_id" {
  type        = string
  description = "The ID of the VPC to attach the Internet Gateway to"
}