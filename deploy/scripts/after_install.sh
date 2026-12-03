#!/usr/bin/env bash
set -euo pipefail
cd /opt/clearstream
test -f image.env
test -f deploy/docker-compose.yml
source image.env
test -n "${IMAGE_URI:-}"
REGION="${AWS_REGION:-${AWS_DEFAULT_REGION:-ap-south-1}}"
PARAMETER_PREFIX="${SSM_PARAMETER_PREFIX:-/clearstream}"
# Load the region from the Standard Parameter Store config path as well.
CONFIGURED_REGION="$(aws ssm get-parameter --name "${PARAMETER_PREFIX}/config/aws-region" --query 'Parameter.Value' --output text --region "$REGION")"
test -n "$CONFIGURED_REGION"
REGION="$CONFIGURED_REGION"
REGISTRY="${IMAGE_URI%%/*}"
aws ecr get-login-password --region "$REGION" | docker login --username AWS --password-stdin "$REGISTRY"

if [[ -f .env ]]; then
  PREVIOUS_IMAGE="$(sed -n 's/^IMAGE_URI=//p' .env | head -n 1)"
  if [[ -n "$PREVIOUS_IMAGE" && "$PREVIOUS_IMAGE" != "$IMAGE_URI" ]]; then
    printf '%s\n' "$PREVIOUS_IMAGE" > previous-image-uri
  else
    rm -f previous-image-uri
  fi
else
  rm -f previous-image-uri
fi

DB_PASSWORD="$(aws ssm get-parameter --name "${PARAMETER_PREFIX}/db/password" --with-decryption --query 'Parameter.Value' --output text --region "$REGION")"
DB_USER="$(aws ssm get-parameter --name "${PARAMETER_PREFIX}/config/db-user" --query 'Parameter.Value' --output text --region "$REGION")"
SPRING_PROFILE="$(aws ssm get-parameter --name "${PARAMETER_PREFIX}/config/spring-profile" --query 'Parameter.Value' --output text --region "$REGION")"
CHECKPOINT_BUCKET="$(aws ssm get-parameter --name "${PARAMETER_PREFIX}/checkpoint/bucket" --query 'Parameter.Value' --output text --region "$REGION")"
test -n "$DB_PASSWORD"
test -n "$DB_USER"
test -n "$SPRING_PROFILE"
test -n "$CHECKPOINT_BUCKET"
umask 077
{
  printf 'IMAGE_URI=%s\n' "$IMAGE_URI"
  printf 'CLOUDWATCH_LOG_GROUP=%s\n' "${CLOUDWATCH_LOG_GROUP:-/clearstream/containers}"
  printf 'DB_USER=%s\nDB_PASSWORD=%s\n' "$DB_USER" "$DB_PASSWORD"
  printf 'SPRING_PROFILES_ACTIVE=%s\nAWS_REGION=%s\nCHECKPOINT_BUCKET=%s\n' "$SPRING_PROFILE" "$REGION" "$CHECKPOINT_BUCKET"
  printf 'CLEARSTREAM_ALLOW_PROCESS_EXIT=true\n'
} > .env
chmod 600 .env
docker pull "$IMAGE_URI"
docker compose --env-file .env -f deploy/docker-compose.yml -f deploy/docker-compose.aws.yml config >/dev/null
