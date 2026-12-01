#!/usr/bin/env bash
# Bootstrap comun e idempotente de los 5 hosts Ubuntu. Luego delega en bootstrap_<rol>.sh.
# Si falla, NO senaliza: se corrige por VPN/SSH y se vuelve a ejecutar.
set -Eeuo pipefail
exec > >(tee -a /var/log/langustino-bootstrap.log | tee /dev/console) 2>&1
trap 'echo "BOOTSTRAP FALLO linea $LINENO: rol=${ROLE:-?}"' ERR

REPO=/opt/langustino
set -a
# shellcheck disable=SC1091
. /etc/langustino/env
# shellcheck disable=SC1091
. /etc/langustino/secrets.env
set +a
export REPO DEBIAN_FRONTEND=noninteractive NEEDRESTART_MODE=a
ALLOY_VERSION=1.22.0

# wait_for <descripcion> <intentos> <comando...> (10 s entre intentos)
wait_for() {
  local what="$1" tries="$2" i; shift 2
  for ((i = 1; i <= tries; i++)); do "$@" >/dev/null 2>&1 && return 0; sleep 10; done
  echo "TIEMPO AGOTADO esperando: $what"; return 1
}

signal_ready() {
  curl -fsS -m 30 -X PUT -H 'Content-Type:' --data-binary \
    "{\"Status\":\"SUCCESS\",\"Reason\":\"ok\",\"UniqueId\":\"$ROLE\",\"Data\":\"$HOST_NAME\"}" "$SIGNAL_URL" ||
    echo "AVISO: senal no enviada (handle vencido o ya usado)"
}

apt_install() {
  wait_for "apt update" 12 apt-get -o DPkg::Lock::Timeout=300 -qq update
  apt-get -o DPkg::Lock::Timeout=300 -qq -y install --no-install-recommends "$@"
}

# pem <tipo> <cuerpo en una linea>: reconstruye un PEM (los secretos viajan sin cabeceras).
pem() {
  echo "-----BEGIN $1-----"
  echo "$2" | fold -w 32
  echo "-----END $1-----"
}

# Repositorio oficial de PostgreSQL (servidor y clientes version 16).
pgdg_repo() {
  install -d -m 755 /etc/apt/keyrings
  curl -fsSL https://www.postgresql.org/media/keys/ACCC4CF8.asc -o /etc/apt/keyrings/pgdg.asc
  echo "deb [arch=amd64 signed-by=/etc/apt/keyrings/pgdg.asc] https://apt.postgresql.org/pub/repos/apt jammy-pgdg main" \
    > /etc/apt/sources.list.d/pgdg.list
}

# _backup_schedule <nombre> <cron>: instala la herramienta, programa y ejecuta el primer respaldo.
_backup_schedule() {
  install -m 755 "$REPO/scripts/backup.sh" /usr/local/sbin/lgs-backup
  echo "$2 root /usr/bin/systemd-cat -t lgs-backup /usr/local/sbin/lgs-backup $1" > "/etc/cron.d/lgs-backup-$1"
  /usr/local/sbin/lgs-backup "$1"
}
# backup_job <base> <rol> <clave> <cron>
backup_job() {
  install -d -m 700 /etc/langustino/backup
  (umask 077; printf 'KIND=db\nDB=%s\nDBUSER=%s\nDBPASS=%q\n' "$1" "$2" "$3" > "/etc/langustino/backup/$1.env")
  _backup_schedule "$1" "$4"
}
# backup_files <nombre> <directorio> <cron>
backup_files() {
  install -d -m 700 /etc/langustino/backup
  printf 'KIND=files\nSRC=%q\n' "$2" > "/etc/langustino/backup/$1.env"
  _backup_schedule "$1" "$3"
}

setup_swap() {
  [ -f /swapfile ] && return 0
  fallocate -l "$1" /swapfile && chmod 600 /swapfile && mkswap /swapfile && swapon /swapfile
  echo '/swapfile none swap sw 0 0' >> /etc/fstab
}

install_docker() {
  install -d -m 755 /etc/docker
  echo '{"log-driver":"journald","live-restore":true}' > /etc/docker/daemon.json
  command -v docker >/dev/null && return 0
  install -d -m 755 /etc/apt/keyrings
  curl -fsSL https://download.docker.com/linux/ubuntu/gpg -o /etc/apt/keyrings/docker.asc
  echo "deb [arch=amd64 signed-by=/etc/apt/keyrings/docker.asc] https://download.docker.com/linux/ubuntu jammy stable" \
    > /etc/apt/sources.list.d/docker.list
  apt_install docker-ce docker-ce-cli containerd.io docker-compose-plugin docker-buildx-plugin
}

harden_host() {
  hostnamectl set-hostname "$HOST_NAME"
  cat > /etc/hosts <<'EOF'
127.0.0.1 localhost
10.0.10.10 SRVDEVEDG001 srvdevedg001
10.0.30.10 SRVDEVAD001 srvdevad001 srvdevad001.langustino.local
10.0.30.20 SRVDEVDB001 srvdevdb001
10.0.20.10 SRVDEVERP001 srvdeverp001
10.0.20.20 SRVDEVCLD001 srvdevcld001
10.0.20.30 SRVDEVOPS001 srvdevops001
EOF
  cat > /etc/ssh/sshd_config.d/10-langustino.conf <<'EOF'
PasswordAuthentication no
PermitRootLogin no
KbdInteractiveAuthentication no
MaxAuthTries 3
X11Forwarding no
EOF
  systemctl reload ssh
  cat > /etc/fail2ban/jail.local <<'EOF'
[sshd]
enabled = true
backend = systemd
maxretry = 3
bantime = 1h
EOF
  systemctl enable -q --now fail2ban chrony prometheus-node-exporter
  systemctl restart fail2ban
  timedatectl set-timezone America/Bogota
}

setup_ufw() {
  ufw --force reset >/dev/null
  ufw default deny incoming >/dev/null
  ufw default allow outgoing >/dev/null
  ufw allow from 10.8.0.0/24 to any port 22 proto tcp >/dev/null
  ufw allow from 10.0.20.30 to any port 9100 proto tcp >/dev/null
  # shellcheck source=/dev/null
  . "$REPO/scripts/bootstrap_$ROLE.sh"
  role_firewall
  ufw --force enable >/dev/null
}

install_alloy() {
  if ! dpkg -s alloy 2>/dev/null | grep -q "Version: $ALLOY_VERSION"; then
    curl -fsSL -o /tmp/alloy.deb "https://github.com/grafana/alloy/releases/download/v$ALLOY_VERSION/alloy-$ALLOY_VERSION-1.amd64.deb"
    apt-get -o DPkg::Lock::Timeout=300 -qq -y install /tmp/alloy.deb && rm -f /tmp/alloy.deb
  fi
  sed "s/@HOST@/$HOST_NAME/" "$REPO/config/observability/alloy.config" > /etc/alloy/config.alloy
  usermod -aG adm,systemd-journal alloy
  if getent group proxy >/dev/null; then usermod -aG proxy alloy; fi
  systemctl enable -q alloy && systemctl restart alloy
}

wait_for "salida a Internet por NAT" 90 curl -fsS -m 8 -o /dev/null http://archive.ubuntu.com/ubuntu/
apt_install ufw fail2ban chrony prometheus-node-exporter curl ca-certificates jq python3 unattended-upgrades
harden_host
setup_ufw
role_install
install_alloy
touch /etc/langustino/ready
signal_ready
echo "BOOTSTRAP OK rol=$ROLE"
