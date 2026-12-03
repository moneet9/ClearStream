#!/usr/bin/env bash
set -euo pipefail
cd /opt/clearstream
test -f image.env
test -f deploy/docker-compose.yml
source image.env
test -n "${IMAGE_URI:-}"
REGION="${AWS_REGION:-${AWS_DEFAULT_REGION:-ap-south-1}}"
REGISTRY="${IMAGE_URI%%/*}"
aws ecr get-login-password --region "$REGION" | docker login --username AWS --password-stdin "$REGISTRY"

if [[ -f .env ]]; then
  PREVIOUS_IMAGE="$(sed -n 's/^IMAGE_URI=//p' .env | head -n 1)"
  if [[ -n "$PREVIOUS_IMAGE" && "$PREVIOUS_IMAGE" != "$IMAGE_URI" ]]; then
    printf '%s\n' "$PREVIOUS_IMAGE" > previous-image-uri
  fi
fi

DB_PASSWORD="$(aws ssm get-parameter --name /clearstream/db/password --with-decryption --query 'Parameter.Value' --output text --region "$REGION")"
CHECKPOINT_BUCKET="$(aws ssm get-parameter --name /clearstream/checkpoint/bucket --query 'Parameter.Value' --output text --region "$REGION")"
test -n "$DB_PASSWORD"
test -n "$CHECKPOINT_BUCKET"
umask 077
{
  printf 'IMAGE_URI=%s\n' "$IMAGE_URI"
  printf 'DB_USER=clearstream\nDB_PASSWORD=%s\n' "$DB_PASSWORD"
  printf 'SPRING_PROFILES_ACTIVE=aws\nAWS_REGION=%s\nCHECKPOINT_BUCKET=%s\n' "$REGION" "$CHECKPOINT_BUCKET"
  printf 'CLEARSTREAM_ALLOW_PROCESS_EXIT=true\n'
} > .env
chmod 600 .env
docker pull "$IMAGE_URI"
docker compose --env-file .env -f deploy/docker-compose.yml config >/dev/null
