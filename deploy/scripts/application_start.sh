#!/usr/bin/env bash
set -euo pipefail
cd /opt/clearstream
docker compose --env-file .env -f deploy/docker-compose.yml -f deploy/docker-compose.aws.yml up -d --remove-orphans
