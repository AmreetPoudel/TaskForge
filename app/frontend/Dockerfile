# syntax=docker/dockerfile:1.7
# Static files served by unprivileged nginx (listens on 8080, runs as non-root).
FROM nginxinc/nginx-unprivileged:1.27-alpine

# Config rarely changes -> earlier layer; static assets change more -> last layer.
# Files in /etc/nginx/templates are envsubst'ed at container start.
COPY nginx.conf.template /etc/nginx/templates/default.conf.template
COPY public/ /usr/share/nginx/html/

# Where nginx proxies /api/ to. Locally: the compose "api" service.
# On AWS the ALB routes /api/* straight to the API, so this proxy is never hit.
ENV API_UPSTREAM=api:8000
EXPOSE 8080
