# Dead-letter queue: where messages go after max_receive_count failed attempts.
# Kept 14 days (the maximum) so someone has time to investigate.
resource "aws_sqs_queue" "dlq" {
  name                      = "${var.name}-dlq"
  message_retention_seconds = 1209600 # 14 days
  sqs_managed_sse_enabled   = true    # encryption at rest with an AWS-managed key (free)

  tags = {
    Name = "${var.name}-dlq"
  }
}

# Main queue (Standard: at-least-once delivery, best-effort order).
# The worker is idempotent, so occasional duplicates are harmless.
resource "aws_sqs_queue" "main" {
  name                       = var.name
  visibility_timeout_seconds = var.visibility_timeout_seconds
  receive_wait_time_seconds  = 20 # long polling: wait up to 20s for messages = fewer, cheaper calls
  sqs_managed_sse_enabled    = true

  # Retry + DLQ: after max_receive_count receives without a delete, SQS moves
  # the message to the DLQ. jsonencode turns the HCL map into the JSON AWS expects.
  redrive_policy = jsonencode({
    deadLetterTargetArn = aws_sqs_queue.dlq.arn
    maxReceiveCount     = var.max_receive_count
  })

  tags = {
    Name = var.name
  }
}

# Only our main queue may use this DLQ as its dead-letter target.
resource "aws_sqs_queue_redrive_allow_policy" "dlq" {
  queue_url = aws_sqs_queue.dlq.id

  redrive_allow_policy = jsonencode({
    redrivePermission = "byQueue"
    sourceQueueArns   = [aws_sqs_queue.main.arn]
  })
}
