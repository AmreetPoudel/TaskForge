output "endpoint" {
  value       = aws_db_instance.this.address
  description = "DNS name of the database (DB_HOST for the app)."
}

output "port" {
  value       = aws_db_instance.this.port
  description = "Database port (5432 for Postgres)."
}

# Not the password itself: only WHERE it is stored in Secrets Manager.
# ECS reads the password from this secret at task start.
output "master_user_secret_arn" {
  value       = aws_db_instance.this.master_user_secret[0].secret_arn
  description = "ARN of the Secrets Manager secret holding the master password."
}
