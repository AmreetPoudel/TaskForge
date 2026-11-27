"""CRUD API. Every route lives under /api so an ALB / Ingress can path-route
/api/* to this service and everything else to the frontend."""
import logging
from contextlib import asynccontextmanager

from fastapi import FastAPI, HTTPException, Response
from pydantic import BaseModel, Field

from . import config, db, queue

logging.basicConfig(level=config.LOG_LEVEL, format="%(asctime)s %(levelname)s %(name)s %(message)s")
log = logging.getLogger("api")
store: db.Store | None = None


@asynccontextmanager
async def lifespan(_app: FastAPI):
    global store
    pool = db.make_pool()
    db.init_schema(pool)
    store = db.Store(pool)
    yield
    pool.close()


app = FastAPI(title="TaskForge", lifespan=lifespan)


class TaskIn(BaseModel):
    title: str = Field(min_length=1, max_length=200)
    description: str = Field(default="", max_length=2000)


@app.get("/api/healthz")
def healthz():
    """Liveness: process is up. Does NOT touch the DB, so a DB blip doesn't make
    the load balancer kill every task at once."""
    return {"status": "ok"}


@app.get("/api/readyz")
def readyz():
    """Readiness: can we reach our dependencies?"""
    try:
        store.ping()
    except Exception as exc:  # noqa: BLE001
        raise HTTPException(503, f"db unavailable: {exc}") from exc
    return {"status": "ready"}


@app.get("/api/tasks")
def list_tasks():
    return store.list()


@app.get("/api/tasks/{task_id}")
def get_task(task_id: int):
    task = store.get(task_id)
    if not task:
        raise HTTPException(404, "task not found")
    return task


def _enqueue_or_fail(task: dict, event: str, rollback) -> None:
    # Simplification: DB write + queue send are not atomic. Production answer is
    # the transactional outbox pattern; here we compensate and surface a 503.
    try:
        queue.send_task_event(task["id"], event)
    except Exception as exc:  # noqa: BLE001
        log.exception("enqueue failed for task %s", task["id"])
        rollback()
        raise HTTPException(503, "could not enqueue task event") from exc


@app.post("/api/tasks", status_code=201)
def create_task(body: TaskIn):
    task = store.create(body.title, body.description)
    _enqueue_or_fail(task, "created", lambda: store.delete(task["id"]))
    log.info("created task %s", task["id"])
    return task


@app.put("/api/tasks/{task_id}")
def update_task(task_id: int, body: TaskIn):
    task = store.update(task_id, body.title, body.description)
    if not task:
        raise HTTPException(404, "task not found")
    _enqueue_or_fail(task, "updated",
                     lambda: store.set_status(task_id, "failed", 0, error="enqueue failed"))
    return task


@app.delete("/api/tasks/{task_id}", status_code=204)
def delete_task(task_id: int):
    if not store.delete(task_id):
        raise HTTPException(404, "task not found")
    return Response(status_code=204)
