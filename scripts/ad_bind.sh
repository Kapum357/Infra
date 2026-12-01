#!/usr/bin/env bash
# PAM (pam_exec expose_authtok): valida la clave contra AD por LDAPS y exige el grupo GG_VPN.
set -euo pipefail
LDAP_URI="ldaps://srvdevad001.langustino.local"
BASE="DC=langustino,DC=local"
user="${PAM_USER:-}"
password="$(tr -d '\0')" # pam_exec entrega la clave terminada en NUL
[[ "$user" =~ ^[a-z][a-z0-9._-]{0,19}$ ]] || exit 1
[ -n "$password" ] || exit 1 # un bind LDAP sin clave es anonimo y "exitoso"
tmp="$(mktemp "${AD_BIND_TMP:-/dev/shm}/adbind.XXXXXX")"
trap 'rm -f "$tmp"' EXIT
printf '%s' "$password" > "$tmp"
out="$(LDAPTLS_CACERT=/etc/openvpn/server/ca.crt LDAPTLS_REQCERT=demand timeout 10 ldapsearch -x -LLL \
  -o ldif-wrap=no -o nettimeout=5 -H "$LDAP_URI" -D "$user@langustino.local" -y "$tmp" -b "$BASE" \
  "(sAMAccountName=$user)" memberOf)" || exit 1
grep -q '^memberOf: CN=GG_VPN,' <<< "$out"
