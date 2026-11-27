"""Postgres access: schema bootstrap and a tiny repository (Store)."""
from psycopg.rows import dict_row
from psycopg.types.json import Jsonb
from psycopg_pool import ConnectionPool

from . import config

SCHEMA = """
CREATE TABLE IF NOT EXISTS tasks (
    id          BIGSERIAL PRIMARY KEY,
    title       TEXT NOT NULL,
    description TEXT NOT NULL DEFAULT '',
    status      TEXT NOT NULL DEFAULT 'pending',  -- pending|processing|retrying|done|failed
    attempts    INT  NOT NULL DEFAULT 0,
    result      JSONB,
    last_error  TEXT,
    created_at  TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at  TIMESTAMPTZ NOT NULL DEFAULT now()
);
"""

COLUMNS = "id, title, description, status, attempts, result, last_error, created_at, updated_at"


def make_pool(min_size: int = 1, max_size: int = 5) -> ConnectionPool:
    return ConnectionPool(
        config.db_conninfo(),
        min_size=min_size,
        max_size=max_size,
        kwargs={"row_factory": dict_row, "autocommit": True},
        open=True,
    )


def init_schema(pool: ConnectionPool) -> None:
    # Several API tasks may start at once. The advisory lock stops concurrent
    # CREATE TABLE IF NOT EXISTS from racing; it's released at commit.
    with pool.connection() as conn, conn.transaction():
        conn.execute("SELECT pg_advisory_xact_lock(424242)")
        conn.execute(SCHEMA)


class Store:
    def __init__(self, pool: ConnectionPool):
        self.pool = pool

    def ping(self) -> None:
        with self.pool.connection() as conn:
            conn.execute("SELECT 1")

    def list(self) -> list[dict]:
        with self.pool.connection() as conn:
            return conn.execute(f"SELECT {COLUMNS} FROM tasks ORDER BY id DESC LIMIT 100").fetchall()

    def get(self, task_id: int) -> dict | None:
        with self.pool.connection() as conn:
            return conn.execute(f"SELECT {COLUMNS} FROM tasks WHERE id = %s", (task_id,)).fetchone()

    def create(self, title: str, description: str) -> dict:
        with self.pool.connection() as conn:
            return conn.execute(
                f"INSERT INTO tasks (title, description) VALUES (%s, %s) RETURNING {COLUMNS}",
                (title, description),
            ).fetchone()

    def update(self, task_id: int, title: str, description: str) -> dict | None:
        with self.pool.connection() as conn:
            return conn.execute(
                f"""UPDATE tasks SET title = %s, description = %s, status = 'pending',
                        attempts = 0, result = NULL, last_error = NULL, updated_at = now()
                    WHERE id = %s RETURNING {COLUMNS}""",
                (title, description, task_id),
            ).fetchone()

    def delete(self, task_id: int) -> bool:
        with self.pool.connection() as conn:
            return conn.execute("DELETE FROM tasks WHERE id = %s", (task_id,)).rowcount > 0

    def set_status(self, task_id: int, status: str, attempts: int,
                   result: dict | None = None, error: str | None = None) -> None:
        with self.pool.connection() as conn:
            conn.execute(
                """UPDATE tasks SET status = %s, attempts = %s, result = %s,
                       last_error = %s, updated_at = now() WHERE id = %s""",
                (status, attempts, Jsonb(result) if result is not None else None, error, task_id),
            )
