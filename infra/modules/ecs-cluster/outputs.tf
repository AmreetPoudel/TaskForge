output "cluster_name" {
  value       = aws_ecs_cluster.this.name
  description = "Cluster name."
}

output "cluster_arn" {
  value       = aws_ecs_cluster.this.arn
  description = "Cluster ARN, used by ECS services."
}
