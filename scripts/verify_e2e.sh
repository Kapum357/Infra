#!/usr/bin/env bash
# Fase 3: corre las pruebas Live dentro de un contenedor verificador (cliente VPN 2FA real).
# Uso: verify_e2e.sh [--runs N] [-k expresion] [--allow-staging]
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."
# shellcheck source=aws_guard.sh
source scripts/aws_guard.sh

RUNS=3
FILTER=""
STAGING=0
while [ $# -gt 0 ]; do
  case "$1" in
    --runs) shift; RUNS="$1" ;;
    -k) shift; FILTER="$1" ;;
    --allow-staging) STAGING=1 ;;
    *) die "argumento desconocido: $1" ;;
  esac
  shift
done
aws_guard
docker info >/dev/null 2>&1 || die "Docker Desktop no esta corriendo"
[ -f "$LANGUSTINO_HOME/secrets.env" ] || die "falta $LANGUSTINO_HOME/secrets.env (ejecute deploy.sh)"

winpath() { if command -v cygpath >/dev/null; then cygpath -w "$1"; else echo "$1"; fi; }

docker build -q -t langustino-verifier - >/dev/null <<'EOF'
FROM ubuntu:24.04
RUN apt-get -qq update && DEBIAN_FRONTEND=noninteractive apt-get -qq -y install --no-install-recommends \
    openvpn openssh-client ldap-utils smbclient asterisk curl ca-certificates iproute2 iputils-ping python3-pytest python3-yaml \
 && rm -rf /var/lib/apt/lists/*
EOF

snapshot() {
  local d="$LANGUSTINO_HOME/state"
  mkdir -p "$d"
  aws ec2 describe-instances --filters Name=instance-state-name,Values=pending,running,stopping,stopped \
    --query 'Reservations[].Instances[]' --output json > "$d/instances.json"
  aws ec2 describe-instance-status --output json --query 'InstanceStatuses' > "$d/status.json"
  aws ec2 describe-security-groups --output json --query 'SecurityGroups' > "$d/sgs.json"
  aws ec2 describe-volumes --output json --query 'Volumes' > "$d/volumes.json"
  aws cloudformation describe-stacks --stack-name "$STACK_NAME" --query 'Stacks[0].[StackStatus,Outputs]' --output json > "$d/stack.json"
  local bucket
  bucket="$(aws cloudformation describe-stacks --stack-name "$STACK_NAME" --query "Stacks[0].Outputs[?OutputKey=='BucketName'].OutputValue" --output text | tr -d '\r')"
  aws s3api list-objects-v2 --bucket "$bucket" --prefix backups/ --query 'Contents[].{Key:Key,Size:Size}' --output json > "$d/backups.json"
}

run_once() {
  snapshot
  MSYS_NO_PATHCONV=1 docker run --rm --cap-add NET_ADMIN --device /dev/net/tun \
    --add-host srvdevad001.langustino.local:10.0.30.10 -e LANGUSTINO_LIVE=1 -e LANGUSTINO_STAGING="$STAGING" -e PYTHONDONTWRITEBYTECODE=1 \
    -v "$(winpath "$PWD"):/repo:ro" -v "$(winpath "$LANGUSTINO_HOME"):/state:ro" -w /repo \
    langustino-verifier python3 -m pytest tests/live_test.py -v -p no:cacheprovider --tb=short ${FILTER:+-k "$FILTER"}
}

for ((i = 1; i <= RUNS; i++)); do
  echo "===== corrida $i/$RUNS $(date -Is) ====="
  run_once || { echo "FALLO en corrida $i: el contador pass^$RUNS se reinicia"; exit 1; }
done
echo "pass^$RUNS OK"
