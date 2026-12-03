#!/usr/bin/env bash
set -euo pipefail
for attempt in $(seq 1 90); do
  if curl --fail --silent --max-time 4 http://127.0.0.1:8080/actuator/health >/dev/null; then
    cd /opt/clearstream
    docker image prune -f --filter 'until=168h' >/dev/null
    exit 0
  fi
  sleep 2
done
echo "ClearStream did not become healthy within 180 seconds" >&2
cd /opt/clearstream
docker compose --env-file .env -f deploy/docker-compose.yml ps >&2 || true
exit 1
