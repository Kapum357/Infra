#!/usr/bin/env bash
# SRVDEVOPS001: correo + Roundcube, Zammad, Asterisk IVR, Prometheus/Grafana/Loki. Lo carga bootstrap_common.sh.

role_firewall() {
  ufw allow from 10.0.10.10 to any port 8081,8082,3001,3100 proto tcp >/dev/null
  # Prometheus corre en un bridge Docker y consulta el node_exporter del propio host.
  ufw allow from 172.16.0.0/12 to any port 9100 proto tcp >/dev/null
  ufw allow from 10.8.0.0/23 to any port 5060 proto udp >/dev/null
  ufw allow from 10.8.0.0/23 to any port 10000:10100 proto udp >/dev/null
  # Llamadas publicas: llegan traducidas desde el Edge.
  ufw allow from 10.0.10.10 to any port 5060 proto udp >/dev/null
  ufw allow from 10.0.10.10 to any port 10000:10100 proto udp >/dev/null
}

mail_prepare() {
  local m=/opt/langustino/mail
  mkdir -p $m/config $m/tls
  if [ ! -f $m/tls/mail.crt ]; then
    openssl req -x509 -newkey rsa:2048 -nodes -days 365 -subj "/CN=mail.$BASE_DOMAIN" \
      -addext "subjectAltName=DNS:mail.$BASE_DOMAIN" -keyout $m/tls/mail.key -out $m/tls/mail.crt 2>/dev/null
    chmod 644 $m/tls/mail.crt; chmod 600 $m/tls/mail.key
  fi
  # REQ-COM-03: sin autenticacion no se acepta ningun destinatario (recepcion externa denegada).
  cat > $m/config/postfix-main.cf <<'EOF'
mynetworks = 127.0.0.0/8
smtpd_recipient_restrictions = permit_mynetworks, permit_sasl_authenticated, reject
smtpd_relay_restrictions = permit_mynetworks, permit_sasl_authenticated, reject
EOF
  cat > $m/roundcube.inc.php <<EOF
<?php
\$config['imap_conn_options'] = ['ssl' => ['verify_peer' => true, 'cafile' => '/etc/ssl/langustino-mail.crt']];
\$config['smtp_conn_options'] = ['ssl' => ['verify_peer' => true, 'cafile' => '/etc/ssl/langustino-mail.crt']];
\$config['username_domain'] = '$BASE_DOMAIN';
\$config['language'] = 'es_419';
\$config['enable_installer'] = false;
EOF
  local user
  for user in operario soporte; do
    grep -qs "^$user@" $m/config/postfix-accounts.cf ||
      docker run --rm -v $m/config:/tmp/docker-mailserver ghcr.io/docker-mailserver/docker-mailserver:17.0.0 \
        setup email add "$user@$BASE_DOMAIN" "$MAIL_USER_PASSWORD" < /dev/null
  done
}

zammad_setup() {
  [ -f /etc/langustino/zammad.init ] && return 0
  cat > /opt/langustino/zammad-setup.rb <<'EOF'
UserInfo.current_user_id = 1
Setting.set('storage_provider', 'File')
Setting.set('user_create_account', false)
Setting.set('system_init_done', true)
Setting.set('organization', 'LANgustino')
%w[L1 L2].each { |n| Group.create_if_not_exists(name: "Soporte #{n}", active: true, updated_by_id: 1, created_by_id: 1) }
u = User.find_or_initialize_by(login: ENV['ZADMIN'])
u.assign_attributes(firstname: 'Admin', lastname: 'LANgustino', email: ENV['ZADMIN'], password: ENV['ZPASS'],
                    active: true, roles: Role.where(name: %w[Admin Agent]), updated_by_id: 1, created_by_id: 1)
u.save!
EOF
  ZADMIN="admin@$BASE_DOMAIN" ZPASS="$ZAMMAD_ADMIN_PASSWORD" $dc run --rm -T -e ZADMIN -e ZPASS \
    -v /opt/langustino/zammad-setup.rb:/tmp/setup.rb:ro zammad-railsserver rails r /tmp/setup.rb < /dev/null
  touch /etc/langustino/zammad.init
}

# REQ-COM-04: Zammad notifica los tickets por el correo corporativo (solo saliente).
zammad_mail() {
  cat > /opt/langustino/zammad-mail.rb <<'EOF'
UserInfo.current_user_id = 1
channels = Channel.where(area: 'Email::Notification').to_a
smtp = channels.find { |c| c.options.dig('outbound', 'adapter') == 'smtp' || c.options.dig(:outbound, :adapter) == 'smtp' }
raise 'no existe canal SMTP de notificaciones' unless smtp
channels.each { |c| c.update!(active: false) unless c.id == smtp.id }
smtp.options = { outbound: { adapter: 'smtp', options: { host: ENV['MHOST'], port: 587, user: ENV['MUSER'],
                                                          password: ENV['MPASS'], ssl: false, ssl_verify: false } } }
smtp.active = true
smtp.save!
Setting.set('notification_sender', "LANgustino Soporte <#{ENV['MUSER']}>")
EOF
  MHOST="mail.$BASE_DOMAIN" MUSER="soporte@$BASE_DOMAIN" MPASS="$MAIL_USER_PASSWORD" $dc run --rm -T -e MHOST -e MUSER -e MPASS \
    -v /opt/langustino/zammad-mail.rb:/tmp/mail.rb:ro zammad-railsserver rails r /tmp/mail.rb < /dev/null
}

role_install() {
  setup_swap 4G
  pgdg_repo
  apt_install postgresql-client-16 awscli
  install_docker
  (umask 077; for v in BASE_DOMAIN MAIL_DB_PASSWORD ZAMMAD_DB_PASSWORD IVR_RO_PASSWORD GRAFANA_ADMIN_PASSWORD RELAY_HOST RELAY_USER RELAY_PASSWORD; do
    printf '%s=%s\n' "$v" "${!v:-}"; done > /etc/langustino/compose.env)
  mkdir -p /opt/langustino/ivr
  # La IP publica es la del NAT (Edge): se anuncia en SDP/Contact a los clientes externos.
  local public_ip
  public_ip="$(curl -fsS -m 15 https://checkip.amazonaws.com | tr -d '[:space:]')"
  sed -e "s/@IVR_SIP_PASSWORD@/$IVR_SIP_PASSWORD/" -e "s/@PUBLIC_IP@/$public_ip/g" \
    "$REPO/config/asterisk/pjsip.conf" > /opt/langustino/ivr/pjsip.conf
  chmod 755 "$REPO/config/asterisk/consulta_pedido.py"
  dc="docker compose --env-file /etc/langustino/compose.env -f $REPO/docker/ops/docker-compose.yml"
  # Observabilidad primero: el resto de hosts ya esta enviando logs.
  wait_for "imagenes obs" 12 $dc pull -q prometheus loki grafana
  $dc up -d prometheus loki grafana
  mail_prepare
  wait_for "PostgreSQL 10.0.30.20:5432" 180 timeout 5 bash -c '</dev/tcp/10.0.30.20/5432'
  wait_for "imagenes" 12 $dc pull -q --ignore-buildable
  $dc build -q asterisk
  $dc up -d
  # tar reemplaza inodos: los bind mounts de archivo exigen recrear el contenedor.
  $dc up -d --force-recreate --no-deps asterisk prometheus loki grafana
  wait_for "Zammad HTTP" 120 curl -fsS -m 10 -o /dev/null http://10.0.20.30:8082/
  zammad_setup
  zammad_mail
  wait_for "Roundcube HTTP" 60 curl -fsS -m 10 -o /dev/null http://10.0.20.30:8081/
  wait_for "Grafana HTTP" 30 curl -fsS -m 10 -o /dev/null http://10.0.20.30:3001/api/health
  wait_for "Asterisk" 30 $dc exec -T asterisk asterisk -rx 'core show uptime'
  backup_job zammad_db zammad "$ZAMMAD_DB_PASSWORD" "30 */4 * * *"
  backup_job mail_db mail "$MAIL_DB_PASSWORD" "5 * * * *"
  backup_job ivr_db ivr "$IVR_DB_PASSWORD" "10 * * * *"
}
