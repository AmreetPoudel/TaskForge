output "dns_name" {
  value       = aws_lb.this.dns_name
  description = "ALB address to open in the browser."
}

output "default_target_group_arn" {
  value       = aws_lb_target_group.default.arn
  description = "Target group for unmatched requests (e.g. frontend)."
}

output "path_target_group_arns" {
  value       = zipmap(var.path_rules[*].name, aws_lb_target_group.path[*].arn)
  description = "Map of path rule name -> target group ARN, e.g. { api = arn... }."
}
