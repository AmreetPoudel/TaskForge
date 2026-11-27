"""SQS helpers.

No endpoint or credentials are configured here on purpose: boto3 reads
AWS_ENDPOINT_URL (local ElasticMQ) and gets credentials from the default
chain (ECS task role / EKS Pod Identity / IRSA in AWS).
"""
import json

import boto3

from . import config

_client = None


def client():
    global _client
    if _client is None:
        _client = boto3.client("sqs")
    return _client


def send_task_event(task_id: int, event: str) -> None:
    client().send_message(
        QueueUrl=config.QUEUE_URL,
        MessageBody=json.dumps({"task_id": task_id, "event": event}),
    )
