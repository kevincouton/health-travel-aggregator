#!/usr/bin/env bash
# health-travel local CI dependency: throwaway Postgres (podman), migrated
# with sqlx-cli (matches retired GHA: sqlx migrate run).
set -u
NAME="local-ci-pg-hta"
PORT="$(for p in $(seq 55432 55472); do ss -tln | grep -q ":$p " || { echo $p; break; }; done)"

podman rm -f "$NAME" >/dev/null 2>&1 || true
podman run -d --name "$NAME" -p 127.0.0.1:$PORT:5432 \
  -e POSTGRES_USER=health_travel -e POSTGRES_PASSWORD=health_travel \
  -e POSTGRES_DB=health_travel \
  docker.io/library/postgres:16-alpine >/dev/null

for i in $(seq 1 30); do
  pg_isready -h 127.0.0.1 -p "$PORT" -U health_travel >/dev/null 2>&1 && break
  sleep 1
done
pg_isready -h 127.0.0.1 -p "$PORT" -U health_travel >/dev/null 2>&1 || { echo "postgres did not start"; exit 1; }

export DATABASE_URL="postgres://health_travel:health_travel@127.0.0.1:$PORT/health_travel"
export SESSION_SIGNING_KEY="${SESSION_SIGNING_KEY:-ci-test-key-min-32-bytes-longer-key}"
( cd "$ROOT/service" && sqlx migrate run ) || { echo "sqlx migrate failed"; exit 1; }
echo "── services: postgres on 127.0.0.1:$PORT (migrated via sqlx)"
