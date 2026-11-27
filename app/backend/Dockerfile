# syntax=docker/dockerfile:1.7
# One image, two processes: the API (default CMD) and the worker
# (override command: ["python", "-m", "taskforge.worker"]).
#
# Layer-cache strategy: dependency manifests are copied and installed BEFORE
# source code, so editing .py files only rebuilds the last, tiny layer.
# The pip cache mount speeds up rebuilds on the same builder; in CI (fresh
# runners) use a remote cache, e.g. --cache-from/--cache-to type=registry or type=gha.

ARG PYTHON_VERSION=3.12

FROM python:${PYTHON_VERSION}-slim AS base
ENV PYTHONDONTWRITEBYTECODE=1 \
    PYTHONUNBUFFERED=1 \
    PIP_DISABLE_PIP_VERSION_CHECK=1 \
    PATH=/opt/venv/bin:$PATH
WORKDIR /app

# ---- deps: runtime dependencies in a venv (cached until requirements.txt changes)
FROM base AS deps
RUN python -m venv /opt/venv
COPY requirements.txt .
RUN --mount=type=cache,target=/root/.cache/pip \
    pip install -r requirements.txt

# ---- test: `docker build --target test .` fails the build if tests fail
FROM deps AS test
COPY requirements-dev.txt .
RUN --mount=type=cache,target=/root/.cache/pip \
    pip install -r requirements-dev.txt
COPY taskforge ./taskforge
COPY tests ./tests
RUN python -m pytest -q

# ---- runtime: venv + source only, no build tools, non-root
FROM base AS runtime
RUN useradd --system --uid 10001 --no-create-home app
COPY --from=deps /opt/venv /opt/venv
COPY taskforge ./taskforge
USER 10001
EXPOSE 8000
CMD ["uvicorn", "taskforge.api:app", "--host", "0.0.0.0", "--port", "8000", "--proxy-headers", "--forwarded-allow-ips", "*"]
