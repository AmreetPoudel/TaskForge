output "sg_id" {
  value       = aws_security_group.this.id
  description = "ID of the security group (use as source_sg_id in other SGs' rules)."
}
