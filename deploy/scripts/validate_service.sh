#!/usr/bin/env bash
set -euo pipefail
for attempt in $(seq 1 90); do
  if curl --fail --silent --max-time 4 http://127.0.0.1:8080/actuator/health >/dev/null; then
    cd /opt/clearstream
    CURRENT_IMAGE="$(sed -n 's/^IMAGE_URI=//p' .env | head -n 1)"
    PREVIOUS_IMAGE="$(cat previous-image-uri 2>/dev/null || true)"
    while IFS= read -r local_image; do
      if [[ -n "$local_image" && "$local_image" != "$CURRENT_IMAGE" && "$local_image" != "$PREVIOUS_IMAGE" ]]; then
        docker image rm "$local_image" >/dev/null 2>&1 || true
      fi
    done < <(docker image ls --format '{{.Repository}}:{{.Tag}}' "${CURRENT_IMAGE%:*}" 2>/dev/null || true)
    docker image prune -f --filter 'until=168h' >/dev/null
    exit 0
  fi
  sleep 2
done
echo "ClearStream did not become healthy within 180 seconds" >&2
cd /opt/clearstream
docker compose --env-file .env -f deploy/docker-compose.yml -f deploy/docker-compose.aws.yml ps >&2 || true
exit 1
