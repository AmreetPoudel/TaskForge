"""All configuration comes from environment variables (12-factor).

DB settings are split into separate vars because that maps cleanly to
ECS `secrets` / Kubernetes secretKeyRef: inject DB_PASSWORD from Secrets
Manager, everything else as plain env.
"""
import os


def db_conninfo() -> str:
    if url := os.getenv("DATABASE_URL"):
        return url
    return (
        f"host={os.environ['DB_HOST']} "
        f"port={os.getenv('DB_PORT', '5432')} "
        f"dbname={os.getenv('DB_NAME', 'taskforge')} "
        f"user={os.environ['DB_USER']} "
        f"password={os.environ['DB_PASSWORD']} "
        f"sslmode={os.getenv('DB_SSLMODE', 'prefer')}"
    )


QUEUE_URL = os.getenv("QUEUE_URL", "")
# Must match maxReceiveCount in the queue's redrive policy. The worker uses it
# to mark a task "failed" on its final attempt, before SQS moves it to the DLQ.
MAX_RECEIVE_COUNT = int(os.getenv("MAX_RECEIVE_COUNT", "3"))
LOG_LEVEL = os.getenv("LOG_LEVEL", "INFO")
