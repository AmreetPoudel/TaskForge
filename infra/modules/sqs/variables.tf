variable "name" {
  type        = string
  description = "Name of the main queue, e.g. taskforge-dev-task-events. The DLQ gets \"-dlq\" appended."
}

variable "visibility_timeout_seconds" {
  type        = number
  default     = 60
  description = "How long a received message stays hidden. Must be longer than the slowest processing time, or messages get processed twice."
}

variable "max_receive_count" {
  type        = number
  default     = 3
  description = "Failed attempts before a message moves to the DLQ. The worker's MAX_RECEIVE_COUNT must match."
}
