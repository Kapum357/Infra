#!/usr/bin/env bash
# SRVDEVEDG001: NAT, DuckDNS, Caddy HTTPS, OpenVPN + TOTP, Squid. Lo carga bootstrap_common.sh.

CADDY_VERSION=2.11.9
IFACE="$(ip -o route get 1.1.1.1 | sed -n 's/.* dev \([^ ]*\).*/\1/p')"

role_firewall() {
  ufw allow 80/tcp >/dev/null
  ufw allow 443/tcp >/dev/null
  ufw allow 1194/udp >/dev/null
  ufw allow from 10.0.0.0/16 to any port 3128 proto tcp >/dev/null
  ufw allow from 10.8.0.0/23 to any port 3128 proto tcp >/dev/null
  # Solo alcanzable si el stack activa EnableBreakGlass: el Security Group cierra 22 por defecto.
  ufw allow from "$ADMIN_CIDR" to any port 22 proto tcp >/dev/null
  # NAT para subredes privadas. Los clientes VPN no salen a Internet: solo via Squid.
  ufw route allow in on "$IFACE" out on "$IFACE" from 10.0.20.0/24 >/dev/null
  ufw route allow in on "$IFACE" out on "$IFACE" from 10.0.30.0/24 >/dev/null
  ufw route allow in on tun0 out on "$IFACE" from 10.8.0.0/24 to 10.0.0.0/16 >/dev/null
  ufw route allow in on tun0 out on "$IFACE" from 10.8.1.0/24 to 10.0.20.30 port 5060 proto udp >/dev/null
  ufw route allow in on tun0 out on "$IFACE" from 10.8.1.0/24 to 10.0.20.30 port 10000:10100 proto udp >/dev/null
  # IVR publico (diseno 3.1): SIP/RTP entran por el Edge y se traducen hacia SRVDEVOPS001.
  ufw route allow in on "$IFACE" out on "$IFACE" to 10.0.20.30 port 5060 proto udp >/dev/null
  ufw route allow in on "$IFACE" out on "$IFACE" to 10.0.20.30 port 10000:10100 proto udp >/dev/null
  # Cada paquete SIP queda registrado antes del atajo ESTABLISHED, para Fail2ban.
  sed -i '/LGS-SIP/d' /etc/ufw/before.rules
  sed -i '/^# End required lines/a -A ufw-before-forward -d 10.0.20.30 -p udp --dport 5060 -j LOG --log-prefix "LGS-SIP " --log-level 6' /etc/ufw/before.rules
  sed -i '/^# LANGUSTINO-NAT$/,/^COMMIT$/d' /etc/ufw/before.rules
  cat >> /etc/ufw/before.rules <<EOF
# LANGUSTINO-NAT
*nat
:PREROUTING ACCEPT [0:0]
:POSTROUTING ACCEPT [0:0]
-F PREROUTING
-F POSTROUTING
-A PREROUTING -i $IFACE -d 10.0.10.10 -p udp --dport 5060 -j DNAT --to-destination 10.0.20.30
-A PREROUTING -i $IFACE -d 10.0.10.10 -p udp --dport 10000:10100 -j DNAT --to-destination 10.0.20.30
-A POSTROUTING -d 10.0.20.30 -p udp -m conntrack --ctstate DNAT -j SNAT --to-source 10.0.10.10
-A POSTROUTING -s 10.0.20.0/24 ! -d 10.0.0.0/8 -o $IFACE -j MASQUERADE
-A POSTROUTING -s 10.0.30.0/24 ! -d 10.0.0.0/8 -o $IFACE -j MASQUERADE
COMMIT
EOF
  echo 'net.ipv4.ip_forward=1' > /etc/sysctl.d/90-langustino.conf
  sysctl -q -p /etc/sysctl.d/90-langustino.conf
}

install_duckdns() {
  cat > /usr/local/sbin/duckdns-update <<'EOF'
#!/bin/bash
. /etc/langustino/env
T=$(curl -fsS -m 5 -X PUT http://169.254.169.254/latest/api/token -H 'X-aws-ec2-metadata-token-ttl-seconds: 60')
IP=$(curl -fsS -m 5 -H "X-aws-ec2-metadata-token: $T" http://169.254.169.254/latest/meta-data/public-ipv4)
R=$(printf 'url = "https://www.duckdns.org/update?domains=%s&token=%s&ip=%s"\n' "$DUCKDNS_DOMAIN" "$DUCKDNS_TOKEN" "$IP" | curl -fsS -m 20 -K -)
[ "$R" = "OK" ]
EOF
  chmod 700 /usr/local/sbin/duckdns-update
  echo '*/5 * * * * root /usr/local/sbin/duckdns-update' > /etc/cron.d/duckdns
  wait_for "DuckDNS" 12 /usr/local/sbin/duckdns-update
}

install_caddy() {
  if ! command -v caddy >/dev/null; then
    curl -fsSL -o /tmp/caddy.deb "https://github.com/caddyserver/caddy/releases/download/v$CADDY_VERSION/caddy_${CADDY_VERSION}_linux_amd64.deb"
    apt-get -o DPkg::Lock::Timeout=300 -qq -y install /tmp/caddy.deb && rm -f /tmp/caddy.deb
  fi
  local ca=https://acme-staging-v02.api.letsencrypt.org/directory
  if [ "$ACME_STAGE" = "production" ]; then ca=https://acme-v02.api.letsencrypt.org/directory; fi
  printf 'BASE_DOMAIN=%s\nACME_CA=%s\nADMIN_CIDR=%s\n' "$BASE_DOMAIN" "$ca" "$ADMIN_CIDR" > /etc/caddy/langustino.env
  install -D -m 644 /dev/stdin /etc/systemd/system/caddy.service.d/env.conf <<'EOF'
[Service]
EnvironmentFile=/etc/caddy/langustino.env
EOF
  install -m 644 "$REPO/config/caddy/Caddyfile" /etc/caddy/Caddyfile
  systemctl daemon-reload
  systemctl enable -q caddy && systemctl restart caddy
}

vpn_user() {
  local user="$1" pass="$2" totp="$3"
  id "$user" >/dev/null 2>&1 || useradd -M -s /usr/sbin/nologin "$user"
  # Sin clave local: la contrasena del usuario vive solo en AD.
  if [ -n "$pass" ]; then echo "$user:$pass" | chpasswd; else usermod -p '!' "$user"; fi
  rm -f "/etc/openvpn/totp/$user"
  printf '%s\n" RATE_LIMIT 3 30\n" WINDOW_SIZE 3\n" DISALLOW_REUSE\n" TOTP_AUTH\n' "$totp" > "/etc/openvpn/totp/$user"
  chmod 400 "/etc/openvpn/totp/$user"
}

install_openvpn() {
  local d=/etc/openvpn/server
  install -d -m 700 /etc/openvpn/totp
  install -d -m 755 /etc/openvpn/ccd
  pem CERTIFICATE "$OVPN_CA" > $d/ca.crt
  pem CERTIFICATE "$OVPN_CERT" > $d/server.crt
  (umask 077; pem "PRIVATE KEY" "$OVPN_KEY" > $d/server.key; pem "OpenVPN Static key V1" "$OVPN_TC" > $d/tc.key)
  cat > $d/langustino.conf <<'EOF'
port 1194
proto udp
dev tun0
topology subnet
server 10.8.0.0 255.255.254.0 nopool
ifconfig-pool 10.8.1.10 10.8.1.250 255.255.254.0
client-config-dir /etc/openvpn/ccd
username-as-common-name
verify-client-cert require
plugin /usr/lib/x86_64-linux-gnu/openvpn/plugins/openvpn-plugin-auth-pam.so openvpn
ca ca.crt
cert server.crt
key server.key
dh none
ecdh-curve prime256v1
tls-crypt tc.key
tls-version-min 1.2
data-ciphers AES-256-GCM:CHACHA20-POLY1305
auth SHA256
remote-cert-tls client
reneg-sec 0
keepalive 10 60
persist-key
persist-tun
push "route 10.0.0.0 255.255.0.0"
verb 3
EOF
  echo 'ifconfig-push 10.8.0.10 255.255.254.0' > /etc/openvpn/ccd/vpnadmin
  cat > /etc/pam.d/openvpn <<'EOF'
# 1) TOTP: si falla no se consulta AD (nadie puede bloquear cuentas desde Internet).
auth requisite pam_google_authenticator.so secret=/etc/openvpn/totp/${USER} user=root forward_pass
# 2) vpnadmin es la cuenta local de emergencia; el resto se valida en AD por LDAPS.
auth [success=2 default=ignore] pam_succeed_if.so quiet user = vpnadmin
auth requisite pam_exec.so expose_authtok quiet /usr/local/sbin/ad-bind
auth [default=done] pam_permit.so
auth required pam_unix.so use_first_pass
account required pam_unix.so
EOF
  vpn_user vpnadmin "$VPN_ADMIN_PASSWORD" "$VPN_ADMIN_TOTP"
  vpn_user vendedor "" "$VPN_USER_TOTP"
  install -m 755 "$REPO/scripts/ad_bind.sh" /usr/local/sbin/ad-bind
  install -D -m 644 /dev/stdin /etc/systemd/system/openvpn-server@langustino.service.d/nproc.conf <<'EOF'
[Service]
LimitNPROC=infinity
EOF
  systemctl daemon-reload
  systemctl enable -q openvpn-server@langustino && systemctl restart openvpn-server@langustino
}

# Fuerza bruta SIP: se banea en el Edge, unico punto que ve la IP real del atacante.
install_sip_jail() {
  cat > /etc/fail2ban/filter.d/langustino-sip.conf <<'EOF'
[Definition]
failregex = LGS-SIP .*SRC=<HOST> DST=10\.0\.20\.30
journalmatch = _TRANSPORT=kernel
EOF
  cat > /etc/fail2ban/jail.d/langustino-sip.local <<'EOF'
[langustino-sip]
enabled = true
backend = systemd
filter = langustino-sip
banaction = iptables-allports
chain = FORWARD
ignoreip = 10.0.0.0/8
maxretry = 40
findtime = 60
bantime = 1h
EOF
  systemctl restart fail2ban
}

install_squid() {
  install -m 644 "$REPO"/config/squid/*.acl /etc/squid/
  install -m 644 "$REPO/config/squid/squid.conf" /etc/squid/squid.conf
  squid -k parse
  systemctl enable -q squid && systemctl restart squid
}

role_install() {
  setup_swap 1G
  apt_install openvpn libpam-google-authenticator squid ldap-utils
  install_duckdns
  install_openvpn
  install_squid
  install_caddy
  install_sip_jail
}
