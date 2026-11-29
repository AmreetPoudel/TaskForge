output "repository_url" {
  value       = aws_ecr_repository.this.repository_url
  description = "Push/pull address, e.g. <account>.dkr.ecr.<region>.amazonaws.com/<name>."
}

output "repository_arn" {
  value       = aws_ecr_repository.this.arn
  description = "Used later in the CI role's IAM policy."
}
