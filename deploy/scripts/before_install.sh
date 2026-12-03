#!/usr/bin/env bash
set -euo pipefail
command -v docker >/dev/null
docker compose version
install -d -m 0755 /opt/clearstream /opt/clearstream/deploy
