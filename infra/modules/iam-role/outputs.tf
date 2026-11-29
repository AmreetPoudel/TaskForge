output "role_arn" {
  value       = aws_iam_role.this.arn
  description = "Put this in the task definition (execution_role_arn / task_role_arn)."
}

output "role_name" {
  value       = aws_iam_role.this.name
  description = "Role name, for attaching more policies later."
}
