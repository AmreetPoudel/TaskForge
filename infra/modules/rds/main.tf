resource "aws_db_instance" "this" {
  identifier     = var.name # name shown in the RDS console
  engine         = var.engine
  engine_version = var.engine_version
  instance_class = var.instance_class # size (CPU/RAM)

  allocated_storage = 20    # GB
  storage_type      = "gp3" # newer + cheaper than gp2
  storage_encrypted = true  # encrypted disk (off by default)

  db_name                     = var.db_name # database created inside
  username                    = var.username
  manage_master_user_password = true # RDS makes the password, keeps it in Secrets Manager

  db_subnet_group_name   = var.db_subnet_group_name   # which subnets it can live in
  vpc_security_group_ids = var.vpc_security_group_ids # who can connect
  publicly_accessible    = false                      # no public IP

  deletion_protection = false # lab only; prod: true
  skip_final_snapshot = true  # lab only; prod: false (keep a backup on delete)

  tags = {
    Name = var.name
  }
}
