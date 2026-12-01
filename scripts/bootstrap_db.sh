#!/usr/bin/env bash
# SRVDEVDB001: PostgreSQL 16, rol unico, TLS obligatorio. Lo carga bootstrap_common.sh.

role_firewall() {
  local ip
  for ip in 10.0.20.10 10.0.20.20 10.0.20.30; do ufw allow from $ip to any port 5432 proto tcp >/dev/null; done
}

psql_q() { (cd / && sudo -u postgres psql -v ON_ERROR_STOP=1 -qAt "$@"); }

# make_db <base> <rol> <clave>: crea rol y base si faltan; siempre fija la clave.
make_db() {
  [ "$(psql_q -c "SELECT 1 FROM pg_roles WHERE rolname='$2'")" = 1 ] ||
    psql_q -c "CREATE ROLE $2 LOGIN NOSUPERUSER NOCREATEDB NOCREATEROLE"
  printf "ALTER ROLE %s PASSWORD '%s';\n" "$2" "$3" | psql_q
  [ "$(psql_q -c "SELECT 1 FROM pg_database WHERE datname='$1'")" = 1 ] ||
    psql_q -c "CREATE DATABASE $1 OWNER $2 TEMPLATE template0 ENCODING 'UTF8' LC_COLLATE 'C.UTF-8' LC_CTYPE 'C.UTF-8'"
  psql_q -c "REVOKE ALL ON DATABASE $1 FROM PUBLIC"
}

ivr_schema() {
  [ "$(psql_q -c "SELECT 1 FROM pg_roles WHERE rolname='ivr_ro'")" = 1 ] || psql_q -c "CREATE ROLE ivr_ro LOGIN"
  printf "ALTER ROLE ivr_ro PASSWORD '%s';\n" "$IVR_RO_PASSWORD" | psql_q
  psql_q -d ivr_db <<'EOF'
SET ROLE ivr;
CREATE TABLE IF NOT EXISTS pedidos (
  nit text NOT NULL CHECK (nit ~ '^[0-9]{9,10}$'),
  pedido_id bigint NOT NULL,
  estado text NOT NULL CHECK (estado IN ('RECIBIDO','EN_PREPARACION','EN_RUTA','ENTREGADO')),
  actualizado timestamptz NOT NULL DEFAULT now(),
  PRIMARY KEY (nit, pedido_id)
);
INSERT INTO pedidos (nit, pedido_id, estado) VALUES
  ('900123456', 1001, 'EN_RUTA'), ('900123456', 1002, 'RECIBIDO'),
  ('9001234561', 2001, 'EN_PREPARACION'), ('860007738', 3001, 'ENTREGADO')
ON CONFLICT DO NOTHING;
CREATE OR REPLACE VIEW v_estado_pedido AS SELECT nit, pedido_id, estado FROM pedidos;
RESET ROLE;
GRANT CONNECT ON DATABASE ivr_db TO ivr_ro;
GRANT USAGE ON SCHEMA public TO ivr_ro;
GRANT SELECT ON v_estado_pedido TO ivr_ro;
ALTER ROLE ivr_ro SET default_transaction_read_only = on;
ALTER ROLE ivr_ro SET statement_timeout = '400ms';
EOF
}

role_install() {
  pgdg_repo
  apt_install postgresql-16
  local c=/etc/postgresql/16/main
  pem CERTIFICATE "$DB_CERT" > $c/server.crt
  (umask 077; pem "PRIVATE KEY" "$DB_KEY" > $c/server.key)
  chown postgres:postgres $c/server.crt $c/server.key
  cat > $c/conf.d/langustino.conf <<EOF
listen_addresses = 'localhost,10.0.30.20'
ssl = on
ssl_cert_file = '$c/server.crt'
ssl_key_file = '$c/server.key'
ssl_min_protocol_version = 'TLSv1.2'
password_encryption = 'scram-sha-256'
max_connections = 150
shared_buffers = '384MB'
effective_cache_size = '1GB'
log_connections = on
log_min_duration_statement = 1000
EOF
  cat > $c/pg_hba.conf <<'EOF'
local   all        postgres                  peer
hostssl odoo_db    odoo       10.0.20.10/32  scram-sha-256
hostssl postgres   odoo       10.0.20.10/32  scram-sha-256
hostssl moodle_db  moodle     10.0.20.20/32  scram-sha-256
hostssl wiki_db    wiki       10.0.20.20/32  scram-sha-256
hostssl zammad_db  zammad     10.0.20.30/32  scram-sha-256
hostssl mail_db    mail       10.0.20.30/32  scram-sha-256
hostssl ivr_db     ivr_ro     10.0.20.30/32  scram-sha-256
hostssl ivr_db     ivr        10.0.20.30/32  scram-sha-256
EOF
  systemctl enable -q postgresql && systemctl restart postgresql
  wait_for "PostgreSQL" 12 sudo -u postgres pg_isready
  make_db odoo_db odoo "$ODOO_DB_PASSWORD"
  make_db moodle_db moodle "$MOODLE_DB_PASSWORD"
  make_db wiki_db wiki "$WIKI_DB_PASSWORD"
  make_db zammad_db zammad "$ZAMMAD_DB_PASSWORD"
  make_db mail_db mail "$MAIL_DB_PASSWORD"
  make_db ivr_db ivr "$IVR_DB_PASSWORD"
  local db
  for db in odoo_db wiki_db; do psql_q -d $db -c 'CREATE EXTENSION IF NOT EXISTS pg_trgm'; done
  ivr_schema
}
