import json

from taskforge import config, processor, worker


class FakeStore:
    def __init__(self, task=None):
        self.task = task
        self.updates = []

    def get(self, task_id):
        return self.task

    def set_status(self, task_id, status, attempts, result=None, error=None):
        self.updates.append((status, attempts, result, error))
        if self.task:
            self.task["status"] = status


def msg(task_id=1, receive_count=1):
    return {"Body": json.dumps({"task_id": task_id}),
            "Attributes": {"ApproximateReceiveCount": str(receive_count)}}


def test_process_success():
    r = processor.process({"id": 1, "title": "hello world", "description": "x"})
    assert r["words"] == 3


def test_success_deletes_message_and_marks_done():
    store = FakeStore({"id": 1, "title": "ok", "description": "", "status": "pending"})
    assert worker.handle(msg(), store) is True
    assert store.updates[-1][0] == "done"


def test_failure_keeps_message_and_marks_retrying():
    store = FakeStore({"id": 1, "title": "please fail", "description": "", "status": "pending"})
    assert worker.handle(msg(receive_count=1), store) is False
    assert store.updates[-1][0] == "retrying"


def test_final_failure_marks_failed():
    store = FakeStore({"id": 1, "title": "fail", "description": "", "status": "pending"})
    assert worker.handle(msg(receive_count=config.MAX_RECEIVE_COUNT), store) is False
    assert store.updates[-1][0] == "failed"


def test_duplicate_delivery_is_idempotent():
    store = FakeStore({"id": 1, "title": "ok", "description": "", "status": "done"})
    assert worker.handle(msg(), store) is True
    assert store.updates == []


def test_deleted_task_and_malformed_message_are_dropped():
    assert worker.handle(msg(), FakeStore(None)) is True
    assert worker.handle({"Body": "not json"}, FakeStore(None)) is True
