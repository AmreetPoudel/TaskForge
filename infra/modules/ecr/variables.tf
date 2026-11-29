variable "name" {
  type        = string
  description = "Repository name, e.g. myapp-dev/backend. The slash is only a name prefix."
}

variable "keep_last" {
  type        = number
  default     = 10
  description = "How many newest images to keep; older ones are deleted automatically."
}
