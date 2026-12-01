#!/usr/bin/env bash
# lgs-backup <trabajo>: genera un unico archivo temporal, lo valida y lo sube a S3. Falla ruidosamente.
set -euo pipefail
job="${1:?trabajo}"
# shellcheck disable=SC1091
. /etc/langustino/env
# shellcheck source=/dev/null
. "/etc/langustino/backup/$job.env"
tmp="$(mktemp /var/tmp/lgs-backup.XXXXXX)"
trap 'rm -f "$tmp"' EXIT
case "$KIND" in
  db)
    PGPASSWORD="$DBPASS" PGSSLMODE=require timeout 900 pg_dump -Fc -h 10.0.30.20 -U "$DBUSER" -f "$tmp" "$DB"
    pg_restore -l "$tmp" > /dev/null
    ext=dump ;;
  files)
    tar -czf "$tmp" -C "$SRC" .
    ext=tgz ;;
  *) echo "tipo desconocido: $KIND" >&2; exit 1 ;;
esac
[ -s "$tmp" ] || { echo "respaldo vacio: $job" >&2; exit 1; }
key="backups/$ROLE/$job/$(date -u +%Y%m%dT%H%M%SZ).$ext"
aws --no-sign-request --region us-east-1 s3api put-object --bucket "$S3_BUCKET" --key "$key" --body "$tmp" > /dev/null
echo "respaldo OK $key $(stat -c %s "$tmp") bytes"
