variable "name" {
  type        = string
  description = "Identifier of the RDS instance, e.g. taskforge-dev."
}

variable "engine" {
  type        = string
  default     = "postgres"
  description = "Database engine: postgres, mysql, mariadb, ..."
}

variable "engine_version" {
  type        = string
  default     = "16"
  description = "Engine major version, e.g. 16 for PostgreSQL 16."
}

variable "instance_class" {
  type        = string
  default     = "db.t4g.micro"
  description = "Instance size. db.t4g.micro = smallest (Graviton, cheapest)."
}

variable "db_name" {
  type        = string
  description = "Name of the database created inside the instance."
}

variable "username" {
  type        = string
  description = "Master username. Not a secret; the password is managed by RDS."
}

variable "db_subnet_group_name" {
  type        = string
  description = "Name of the DB subnet group (from the db-subnet-group module)."
}

variable "vpc_security_group_ids" {
  type        = list(string)
  description = "Security groups for the instance (e.g. sg_rds)."
}
