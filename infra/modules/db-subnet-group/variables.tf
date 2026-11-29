variable "name" {
  type        = string
  description = "Name of the DB subnet group."
}

# Any number of subnets, but AWS requires them to cover at least 2 AZs.
variable "subnet_ids" {
  type        = list(string)
  description = "Subnets RDS may use. Must span at least 2 AZs (AWS rule)."
}
