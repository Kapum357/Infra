#!/usr/bin/env bash
# SRVDEVERP001: Odoo Community en Docker. Lo carga bootstrap_common.sh.

role_firewall() { ufw allow from 10.0.10.10 to any port 8069,8072 proto tcp >/dev/null; }

role_install() {
  setup_swap 1G
  pgdg_repo
  apt_install postgresql-client-16 awscli
  install_docker
  (umask 077; printf 'ODOO_DB_PASSWORD=%s\n' "$ODOO_DB_PASSWORD" > /etc/langustino/compose.env)
  local dc="docker compose --env-file /etc/langustino/compose.env -f $REPO/docker/erp/docker-compose.yml"
  wait_for "PostgreSQL 10.0.30.20:5432" 180 timeout 5 bash -c '</dev/tcp/10.0.30.20/5432'
  wait_for "imagen Odoo" 12 $dc pull -q
  if [ ! -f /etc/langustino/odoo.init ]; then
    $dc run --rm -T odoo odoo -d odoo_db -i base,mrp,purchase,sale_management,account,hr \
      --without-demo=all --stop-after-init --no-http < /dev/null
    touch /etc/langustino/odoo.init
  fi
  printf "u = env['res.users'].browse(2)\nu.write({'login': 'admin', 'password': '%s'})\nenv.cr.commit()\n" "$ODOO_ADMIN_PASSWORD" |
    $dc run --rm -T odoo odoo shell -d odoo_db --no-http
  $dc up -d
  wait_for "Odoo HTTP" 60 curl -fsS -m 10 -o /dev/null http://10.0.20.10:8069/web/login
  backup_job odoo_db odoo "$ODOO_DB_PASSWORD" "*/15 * * * *"
  backup_files odoo-filestore "$(docker volume inspect erp_odoo-filestore -f '{{.Mountpoint}}')" "*/15 * * * *"
}
