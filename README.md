# TaskForge

Small task app (frontend, API, Postgres, SQS, worker) used to practise running a workload on AWS ECS Fargate, then EKS.

## Run locally
```sh
cd app
docker compose up --build        # UI: http://localhost:8080, ElasticMQ UI: http://localhost:9325
docker build --target test backend   # run unit tests inside the build
```
Put `fail` in a task title to watch it retry 3x and land in the DLQ; `slow` for a 15s job.

See `docs/JOURNAL.md` for decisions and progress.
