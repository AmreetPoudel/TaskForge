# URL: used by the app (QUEUE_URL env var). The SQS API addresses queues by URL.
output "queue_url" {
  value       = aws_sqs_queue.main.id
  description = "URL of the main queue."
}

# ARN: used in IAM policies ("the worker may receive from THIS queue").
output "queue_arn" {
  value       = aws_sqs_queue.main.arn
  description = "ARN of the main queue."
}

output "dlq_url" {
  value       = aws_sqs_queue.dlq.id
  description = "URL of the dead-letter queue."
}

output "dlq_arn" {
  value       = aws_sqs_queue.dlq.arn
  description = "ARN of the dead-letter queue."
}

output "max_receive_count" {
  value       = var.max_receive_count
  description = "Tries before DLQ. Pass to the worker as MAX_RECEIVE_COUNT so they always match."
}
