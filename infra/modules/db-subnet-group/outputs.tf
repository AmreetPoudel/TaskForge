output "name" {
  value       = aws_db_subnet_group.this.name
  description = "Name of the DB subnet group (pass to the rds module)."
}
