variable "name" {
  type        = string
  description = "Role name, e.g. myapp-dev-worker."
}

variable "service" {
  type        = string
  description = "AWS service allowed to assume the role, e.g. ecs-tasks.amazonaws.com."
}

variable "policy_json" {
  type        = string
  description = "Permissions policy JSON (what the role can do). Build it with aws_iam_policy_document."
}
