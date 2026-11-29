resource "aws_db_instance" "this" {
  identifier     = var.name
  engine         = var.engine
  engine_version = var.engine_version
  instance_class = var.instance_class

  allocated_storage = 20
  storage_type      = "gp3" # newer + cheaper than gp2
  storage_encrypted = true  # encryption at rest (off by default for RDS)

  db_name  = var.db_name
  username = var.username
  # RDS creates the password and stores it in Secrets Manager.
  # Never in code, never as plain text in state.
  manage_master_user_password = true

  # Where it lives and who can reach it
  db_subnet_group_name   = var.db_subnet_group_name
  vpc_security_group_ids = var.vpc_security_group_ids
  publicly_accessible    = false

  # LAB: destroyed every session, so no protection and no leftover snapshot.
  # PRODUCTION: deletion_protection = true, skip_final_snapshot = false, multi_az = true.
  deletion_protection = false
  skip_final_snapshot = true

  tags = {
    Name = var.name
  }
}
