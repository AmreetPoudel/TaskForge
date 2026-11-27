"""Background worker: long-polls SQS and processes task events.

Retry model (no custom retry code needed):
  - On failure we do NOT delete the message. After the visibility timeout it
    becomes visible again and is redelivered (a retry).
  - After maxReceiveCount receives, SQS moves it to the dead-letter queue.
  - We read ApproximateReceiveCount to record attempts and to mark the task
    "failed" on the final attempt, so the UI shows the outcome.

Delivery is at-least-once, so handling is idempotent: a task already "done"
is skipped.
"""
import json
import logging
import signal

from . import config, db, processor, queue

logging.basicConfig(level=config.LOG_LEVEL, format="%(asctime)s %(levelname)s %(name)s %(message)s")
log = logging.getLogger("worker")

_running = True


def _stop(signum, _frame):
    # ECS / Kubernetes send SIGTERM, then SIGKILL after the stop timeout
    # (ECS stopTimeout default 30s; k8s terminationGracePeriodSeconds).
    global _running
    log.info("signal %s received, finishing current batch", signum)
    _running = False


def handle(msg: dict, store) -> bool:
    """Process one message. Returns True if the message should be deleted."""
    receive_count = int(msg.get("Attributes", {}).get("ApproximateReceiveCount", "1"))
    try:
        task_id = int(json.loads(msg["Body"])["task_id"])
    except (ValueError, KeyError, TypeError):
        log.error("malformed message, dropping: %s", msg.get("Body"))
        return True

    task = store.get(task_id)
    if task is None:
        log.info("task %s no longer exists, dropping", task_id)
        return True
    if task["status"] == "done":
        log.info("task %s already done (duplicate delivery), dropping", task_id)
        return True

    store.set_status(task_id, "processing", receive_count)
    try:
        result = processor.process(task)
    except Exception as exc:  # noqa: BLE001
        final = receive_count >= config.MAX_RECEIVE_COUNT
        status = "failed" if final else "retrying"
        log.warning("task %s attempt %s/%s failed: %s -> %s",
                    task_id, receive_count, config.MAX_RECEIVE_COUNT, exc, status)
        store.set_status(task_id, status, receive_count, error=str(exc))
        return False  # leave it on the queue: SQS retries, then DLQs

    store.set_status(task_id, "done", receive_count, result=result)
    log.info("task %s done on attempt %s", task_id, receive_count)
    return True


def main() -> None:
    signal.signal(signal.SIGTERM, _stop)
    signal.signal(signal.SIGINT, _stop)
    store = db.Store(db.make_pool(max_size=2))
    sqs = queue.client()
    log.info("worker started, polling %s", config.QUEUE_URL)

    while _running:
        resp = sqs.receive_message(
            QueueUrl=config.QUEUE_URL,
            MaxNumberOfMessages=10,
            WaitTimeSeconds=20,  # long polling: fewer empty receives = cheaper
            AttributeNames=["ApproximateReceiveCount"],
        )
        for msg in resp.get("Messages", []):
            try:
                if handle(msg, store):
                    sqs.delete_message(QueueUrl=config.QUEUE_URL, ReceiptHandle=msg["ReceiptHandle"])
            except Exception:  # noqa: BLE001  (e.g. DB down) -> message will be retried
                log.exception("unexpected error handling message")
    log.info("worker stopped")


if __name__ == "__main__":
    main()
