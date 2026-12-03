#!/usr/bin/env bash
set -euo pipefail
dnf install -y nginx
install -d -m 0755 /var/www/clearstream
cat > /etc/nginx/conf.d/clearstream.conf <<'NGINX'
server {
    listen 80 default_server;
    server_name _;
    root /var/www/clearstream;
    index index.html;
    location / { try_files $uri $uri/ /index.html; }
    location /api/ { proxy_pass http://127.0.0.1:8080/api/; proxy_http_version 1.1; proxy_set_header Host $host; proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for; }
}
NGINX
