# Created by Terraform (not auto-created by ECS) so it gets a retention limit
# and is deleted on destroy.
resource "aws_cloudwatch_log_group" "this" {
  name              = var.name
  retention_in_days = var.retention_days # old logs deleted automatically (storage costs money)

  tags = {
    Name = var.name
  }
}
