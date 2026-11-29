variable "name" {
  type        = string
  description = "Log group name, e.g. /ecs/myapp-dev/api."
}

variable "retention_days" {
  type        = number
  default     = 7
  description = "Days to keep logs. Lab: 7; prod: often 30-90."
}
