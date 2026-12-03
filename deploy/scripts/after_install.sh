#!/usr/bin/env bash
set -euo pipefail
chown -R nginx:nginx /var/www/clearstream
nginx -t
