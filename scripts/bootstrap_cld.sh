#!/usr/bin/env bash
# SRVDEVCLD001: Moodle (LMS) + Wiki.js (CMS) + estaticos en S3. Lo carga bootstrap_common.sh.

role_firewall() { ufw allow from 10.0.10.10 to any port 8080,3000,8090 proto tcp >/dev/null; }

moodle_code() {
  local d=/opt/langustino/moodle
  if [ ! -f $d/version.php ]; then
    mkdir -p $d
    curl -fsSL https://download.moodle.org/download.php/direct/stable405/moodle-latest-405.tgz |
      tar -xz -C $d --strip-components=1
  fi
  cat > $d/config.php <<'EOF'
<?php
unset($CFG);
global $CFG;
$CFG = new stdClass();
$CFG->dbtype = 'pgsql';
$CFG->dblibrary = 'native';
$CFG->dbhost = getenv('MOODLE_DB_HOST');
$CFG->dbname = 'moodle_db';
$CFG->dbuser = 'moodle';
$CFG->dbpass = getenv('MOODLE_DB_PASSWORD');
$CFG->prefix = 'mdl_';
$CFG->dboptions = ['dbport' => 5432];
$CFG->wwwroot = getenv('MOODLE_WWWROOT');
$CFG->sslproxy = true;
$CFG->dataroot = '/var/www/moodledata';
$CFG->admin = 'admin';
$CFG->directorypermissions = 02770;
require_once(__DIR__ . '/lib/setup.php');
EOF
}

wiki_setup() {
  local body
  if [ ! -f /etc/langustino/wiki.init ]; then
    wait_for "Wiki.js" 60 curl -fsS -m 10 -o /dev/null http://10.0.20.20:3000/
    body="$(jq -n --arg e "admin@$BASE_DOMAIN" --arg p "$WIKI_ADMIN_PASSWORD" --arg u "https://intranet.$BASE_DOMAIN" \
      '{adminEmail:$e,adminPassword:$p,adminPasswordConfirm:$p,siteUrl:$u,telemetry:false}')"
    printf '%s' "$body" | curl -fsS -m 120 -H 'Content-Type: application/json' -d @- http://10.0.20.20:3000/finalize | grep -q '"ok":true'
    touch /etc/langustino/wiki.init
  fi
  # Intranet cerrada: el grupo Guests pierde toda lectura anonima.
  PGPASSWORD="$WIKI_DB_PASSWORD" PGSSLMODE=require psql -q -h 10.0.30.20 -U wiki wiki_db \
    -c "UPDATE groups SET permissions='[]', \"pageRules\"='[]' WHERE id=2"
}

static_sync() {
  install -d -m 755 /opt/langustino/static
  printf '<!doctype html><meta charset="utf-8"><title>LANgustino</title><p>Activo servido desde Amazon S3</p>\n' \
    > /opt/langustino/static/estado.html
  cat > /usr/local/sbin/s3-sync <<'EOF'
#!/bin/bash
set -euo pipefail
. /etc/langustino/env
D=$(docker volume inspect cloud_moodledata -f '{{.Mountpoint}}')/filedir
S3="aws --no-sign-request --region us-east-1 s3 sync --only-show-errors"
$S3 /opt/langustino/static "s3://$S3_BUCKET/static"
[ -d "$D" ] && $S3 "$D" "s3://$S3_BUCKET/moodledata/filedir"
exit 0
EOF
  chmod 755 /usr/local/sbin/s3-sync
  echo '*/15 * * * * root /usr/local/sbin/s3-sync' > /etc/cron.d/s3-sync
  /usr/local/sbin/s3-sync
}

role_install() {
  setup_swap 2G
  pgdg_repo
  apt_install postgresql-client-16 awscli
  install_docker
  (umask 077; printf 'MOODLE_DB_PASSWORD=%s\nWIKI_DB_PASSWORD=%s\nBASE_DOMAIN=%s\nS3_HOST=%s\nDB_CA_ONELINE=%s\n' \
    "$MOODLE_DB_PASSWORD" "$WIKI_DB_PASSWORD" "$BASE_DOMAIN" "$S3_HOST" "$DB_CA_ONELINE" > /etc/langustino/compose.env)
  local dc="docker compose --env-file /etc/langustino/compose.env -f $REPO/docker/cloud/docker-compose.yml"
  moodle_code
  wait_for "PostgreSQL 10.0.30.20:5432" 180 timeout 5 bash -c '</dev/tcp/10.0.30.20/5432'
  wait_for "imagenes" 12 $dc pull -q
  $dc up -d
  $dc exec -T moodle chown -R www-data:www-data /var/www/moodledata
  if [ ! -f /etc/langustino/moodle.init ]; then
    $dc exec -T -u www-data moodle php admin/cli/install_database.php --agree-license --adminuser=admin \
      --adminpass="$MOODLE_ADMIN_PASSWORD" --adminemail="admin@$BASE_DOMAIN" \
      --fullname="LANgustino Capacitacion" --shortname=LANgustino
    touch /etc/langustino/moodle.init
  fi
  echo "* * * * * root docker exec -u www-data cloud-moodle-1 php /var/www/html/admin/cli/cron.php >/dev/null 2>&1" > /etc/cron.d/moodle
  wiki_setup
  $dc restart wiki
  static_sync
  wait_for "Moodle HTTP" 30 bash -c 'curl -sS -m 20 -o /dev/null -w "%{http_code}" http://10.0.20.20:8080/login/index.php | grep -Eq "^(200|30[0-9])$"'
  wait_for "Wiki HTTP" 30 bash -c 'curl -sS -m 20 -o /dev/null -w "%{http_code}" http://10.0.20.20:3000/ | grep -Eq "^(200|30[0-9])$"'
  backup_job moodle_db moodle "$MOODLE_DB_PASSWORD" "0 2 * * *"
  backup_job wiki_db wiki "$WIKI_DB_PASSWORD" "0 */4 * * *"
}
