#!/usr/bin/env bash
set -euo pipefail
for attempt in $(seq 1 30); do
  if curl --fail --silent http://127.0.0.1/ >/dev/null; then exit 0; fi
  sleep 2
done
echo "ClearStream dashboard did not become available" >&2
exit 1
