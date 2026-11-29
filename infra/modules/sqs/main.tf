# DLQ = a normal queue that holds messages that failed too many times.
resource "aws_sqs_queue" "dlq" {
  name                      = "${var.name}-dlq"
  message_retention_seconds = 1209600 # keep failed messages 14 days (max), time to look at them
  sqs_managed_sse_enabled   = true    # encrypted; AWS handles the key, free

  tags = {
    Name = "${var.name}-dlq"
  }
}

# Main queue: API puts messages here, worker takes them.
resource "aws_sqs_queue" "main" {
  name = var.name

  # When a worker takes a message, it is hidden this long.
  # Worker finishes in time -> deletes it. Worker fails -> it comes back for another try.
  # Must be longer than the slowest job, or two workers do the same job.
  visibility_timeout_seconds = var.visibility_timeout_seconds

  # Queue empty? Worker waits up to 20s for a message instead of asking again and again.
  # Fewer calls = cheaper. Has nothing to do with retries.
  receive_wait_time_seconds = 20

  sqs_managed_sse_enabled = true

  # Retry rule: a message gets max_receive_count tries.
  # After that it moves to the DLQ instead of coming back again.
  redrive_policy = jsonencode({
    deadLetterTargetArn = aws_sqs_queue.dlq.arn
    maxReceiveCount     = var.max_receive_count
  })

  tags = {
    Name = var.name
  }
}

# Lock on the DLQ: only our main queue may send failed messages into it.
resource "aws_sqs_queue_redrive_allow_policy" "dlq" {
  queue_url = aws_sqs_queue.dlq.id

  redrive_allow_policy = jsonencode({
    redrivePermission = "byQueue"
    sourceQueueArns   = [aws_sqs_queue.main.arn]
  })
}
