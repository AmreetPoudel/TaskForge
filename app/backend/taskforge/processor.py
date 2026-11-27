"""The 'business logic' the worker runs for each task. Deliberately trivial.

Magic words in the title let you exercise the platform:
  - "fail" -> always raises, so the message is retried and then lands in the DLQ
  - "slow" -> sleeps 15s, useful to watch visibility timeout and graceful shutdown
"""
import time


class ProcessingError(Exception):
    pass


def process(task: dict) -> dict:
    title = task["title"]
    if "fail" in title.lower():
        raise ProcessingError(f"simulated failure for task {task['id']}")
    if "slow" in title.lower():
        time.sleep(15)
    text = f"{title} {task.get('description') or ''}"
    return {
        "words": len(text.split()),
        "chars": len(text),
        "summary": title.strip().upper()[:60],
    }
