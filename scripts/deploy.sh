#!/usr/bin/env bash
# Despliega langustino-antipinzas-dev. Secretos y PKI viven solo en $LANGUSTINO_HOME.
# Uso: deploy.sh [--stage staging|production] [--break-glass] [--bundle-only]
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."
# shellcheck source=aws_guard.sh
source scripts/aws_guard.sh

STAGE=staging
BREAK_GLASS=false
BUNDLE_ONLY=false
while [ $# -gt 0 ]; do
  case "$1" in
    --stage) shift; STAGE="${1:-}" ;;
    --break-glass) BREAK_GLASS=true ;;
    --bundle-only) BUNDLE_ONLY=true ;;
    *) die "argumento desconocido: $1" ;;
  esac
  shift
done
case "$STAGE" in staging|production) ;; *) die "--stage invalido" ;; esac

umask 077
winpath() { if command -v cygpath >/dev/null; then cygpath -m "$1"; else echo "$1"; fi; }
[ -f "$LANGUSTINO_HOME/duckdns.env" ] || die "faltan DUCKDNS_DOMAIN y DUCKDNS_TOKEN ($LANGUSTINO_HOME/duckdns.env)"
# shellcheck disable=SC1091
. "$LANGUSTINO_HOME/duckdns.env"
[ -n "${DUCKDNS_DOMAIN:-}" ] || die "falta DUCKDNS_DOMAIN"
[ -n "${DUCKDNS_TOKEN:-}" ] || die "falta DUCKDNS_TOKEN"
[ -f "$LANGUSTINO_HOME/labsuser.pem" ] || die "falta labsuser.pem en $LANGUSTINO_HOME"
aws_guard

# ------------------------------------------------------------------ secretos y PKI
pass() { printf 'Lg.%s.Q7' "$(openssl rand -hex 10)"; }
totp() { openssl rand 20 | python -c 'import base64,sys;print(base64.b32encode(sys.stdin.buffer.read()).decode())' | tr -d '\r\n'; }

make_secrets() {
  local f="$LANGUSTINO_HOME/secrets.env" v
  touch "$f"
  for v in ODOO_DB MOODLE_DB WIKI_DB ZAMMAD_DB MAIL_DB IVR_DB IVR_RO ODOO_ADMIN MOODLE_ADMIN WIKI_ADMIN ZAMMAD_ADMIN \
    GRAFANA_ADMIN MAIL_USER IVR_SIP VPN_ADMIN VPN_USER AD_ADMIN AD_DSRM AD_USER AD_SUPPORT AD_PFX; do
    grep -q "^${v}_PASSWORD=" "$f" || echo "${v}_PASSWORD=$(pass)" >> "$f"
  done
  for v in VPN_ADMIN_TOTP VPN_USER_TOTP; do grep -q "^$v=" "$f" || echo "$v=$(totp)" >> "$f"; done
  # shellcheck disable=SC1090
  . "$f"
}

cert() { # cert <nombre> <extensiones>
  [ -f "$1.crt" ] && return 0
  openssl ecparam -name prime256v1 -genkey -noout | openssl pkcs8 -topk8 -nocrypt -out "$1.key"
  MSYS_NO_PATHCONV=1 openssl req -new -key "$1.key" -subj "/CN=$1" -out "$1.csr"
  printf '%b' "$2" > "$1.ext"
  openssl x509 -req -in "$1.csr" -CA ca.crt -CAkey ca.key -CAcreateserial -days 365 -extfile "$1.ext" -out "$1.crt" 2>/dev/null
}
make_pki() {
  mkdir -p "$LANGUSTINO_HOME/pki"
  (
    cd "$LANGUSTINO_HOME/pki"
    if [ ! -f ca.crt ]; then
      openssl ecparam -name prime256v1 -genkey -noout | openssl pkcs8 -topk8 -nocrypt -out ca.key
      MSYS_NO_PATHCONV=1 openssl req -x509 -new -key ca.key -days 730 -subj "/CN=LGS-CA" \
        -addext "keyUsage=critical,keyCertSign,cRLSign" -out ca.crt
    fi
    cert server "extendedKeyUsage=serverAuth\nkeyUsage=digitalSignature\n"
    cert vpnadmin "extendedKeyUsage=clientAuth\nkeyUsage=digitalSignature\n"
    cert vendedor "extendedKeyUsage=clientAuth\nkeyUsage=digitalSignature\n"
    cert srvdevdb001 "extendedKeyUsage=serverAuth\nsubjectAltName=DNS:srvdevdb001,DNS:localhost,IP:10.0.30.20\n"
    if [ ! -f srvdevad001.pfx ]; then # LDAPS: RSA, sin la CA dentro para caber en el parametro
      openssl genpkey -algorithm RSA -pkeyopt rsa_keygen_bits:2048 -out srvdevad001.key 2>/dev/null
      MSYS_NO_PATHCONV=1 openssl req -new -key srvdevad001.key -subj "/CN=srvdevad001.langustino.local" -out srvdevad001.csr
      printf '%b' "extendedKeyUsage=serverAuth\nkeyUsage=digitalSignature,keyEncipherment\nsubjectAltName=DNS:srvdevad001.langustino.local,DNS:SRVDEVAD001,IP:10.0.30.10\n" > srvdevad001.ext
      openssl x509 -req -in srvdevad001.csr -CA ca.crt -CAkey ca.key -CAcreateserial -days 365 -extfile srvdevad001.ext -out srvdevad001.crt 2>/dev/null
      export AD_PFX_PASSWORD
      openssl pkcs12 -export -inkey srvdevad001.key -in srvdevad001.crt -passout env:AD_PFX_PASSWORD -out srvdevad001.pfx
    fi
    [ -f tc.hex ] || openssl rand -hex 256 > tc.hex
  )
}
body() { grep -v -- '-----' "$LANGUSTINO_HOME/pki/$1" | tr -d '\r\n'; }
blob() { base64 -w0; }

edg_blob() {
  printf '%s\n' "OVPN_CA=$(body ca.crt)" "OVPN_CERT=$(body server.crt)" "OVPN_KEY=$(body server.key)" "OVPN_TC=$(tr -d '\r\n' < "$LANGUSTINO_HOME/pki/tc.hex")" \
    "VPN_ADMIN_PASSWORD=$VPN_ADMIN_PASSWORD" \
    "VPN_ADMIN_TOTP=$VPN_ADMIN_TOTP" "VPN_USER_TOTP=$VPN_USER_TOTP" | blob
}
vars_blob() { local v; for v in "$@"; do printf '%s=%s\n' "$v" "${!v}"; done | blob; }

make_ovpn() {
  local u out
  for u in vpnadmin vendedor; do
    out="$LANGUSTINO_HOME/$u.ovpn"
    {
      printf '%s\n' client "dev tun" "proto udp" "remote $DUCKDNS_DOMAIN.duckdns.org 1194" nobind persist-key persist-tun \
        "remote-cert-tls server" "data-ciphers AES-256-GCM:CHACHA20-POLY1305" "auth SHA256" "auth-user-pass" "auth-nocache" "reneg-sec 0" "verb 3"
      echo "<ca>"; cat "$LANGUSTINO_HOME/pki/ca.crt"; echo "</ca>"
      echo "<cert>"; cat "$LANGUSTINO_HOME/pki/$u.crt"; echo "</cert>"
      echo "<key>"; cat "$LANGUSTINO_HOME/pki/$u.key"; echo "</key>"
      echo "<tls-crypt>"; echo "-----BEGIN OpenVPN Static key V1-----"
      tr -d '\r\n' < "$LANGUSTINO_HOME/pki/tc.hex" | fold -w 32; echo
      echo "-----END OpenVPN Static key V1-----"; echo "</tls-crypt>"
    } | tr -d '\r' > "$out"
  done
}

# ------------------------------------------------------------------ bundle
upload_bundle() {
  local bucket="$1" tmp="$LANGUSTINO_HOME/bundle.tgz"
  tar -czf "$tmp" --mode='u=rwX,go=rX' --owner=0 --group=0 --exclude='*.pem' --exclude='__pycache__' config docker scripts
  aws s3 cp --only-show-errors "$(winpath "$tmp")" "s3://$bucket/bootstrap/bundle.tgz"
  aws s3 cp --only-show-errors security/gpo-hardening.ps1 "s3://$bucket/bootstrap/gpo-hardening.ps1"
  echo "bundle subido"
}
bucket_name() {
  aws cloudformation describe-stack-resources --stack-name "$STACK_NAME" --logical-resource-id Bucket \
    --query "StackResources[?ResourceStatus=='CREATE_COMPLETE'||ResourceStatus=='UPDATE_COMPLETE'].PhysicalResourceId" --output text 2>/dev/null | tr -d '\r' || true
}
stack_status() {
  aws cloudformation describe-stacks --stack-name "$STACK_NAME" --query 'Stacks[0].StackStatus' --output text 2>/dev/null | tr -d '\r' || echo NONE
}

make_secrets
make_pki
make_ovpn

if [ "$BUNDLE_ONLY" = true ]; then
  upload_bundle "$(bucket_name)"
  exit 0
fi

# ------------------------------------------------------------------ parametros
ami() { aws ec2 describe-images --owners "$1" --filters "Name=name,Values=$2" 'Name=state,Values=available' \
  --query 'sort_by(Images,&CreationDate)[-1].ImageId' --output text | tr -d '\r'; }
STATUS="$(stack_status)"
PARAMS="$LANGUSTINO_HOME/params.json"
trap 'rm -f "$PARAMS"' EXIT
if [ "$STATUS" = NONE ]; then
  UBUNTU_AMI="$(ami 099720109477 'ubuntu/images/hvm-ssd/ubuntu-jammy-22.04-amd64-server-*')"
  WINDOWS_AMI="$(ami amazon 'Windows_Server-2022-English-Full-Base-*')"
else # en updates se conserva la AMI para no reemplazar instancias
  get() { aws cloudformation describe-stacks --stack-name "$STACK_NAME" --query "Stacks[0].Parameters[?ParameterKey=='$1'].ParameterValue" --output text | tr -d '\r'; }
  UBUNTU_AMI="$(get UbuntuAmi)"; WINDOWS_AMI="$(get WindowsAmi)"
fi
ADMIN_CIDR="$(curl -fsS -m 10 https://checkip.amazonaws.com | tr -d '[:space:]')/32"
if [ "$STATUS" != NONE ]; then # van en UserData, que corre una sola vez: cambiarlos exige redesplegar
  ADMIN_CIDR="$(get AdminCidr)"; STAGE="$(get AcmeStage)"
  echo "update: se conservan AdminCidr=$ADMIN_CIDR y AcmeStage=$STAGE"
fi

p() { printf '{"ParameterKey":"%s","ParameterValue":"%s"}' "$1" "$2"; }
{
  echo "["
  p KeyName vockey; echo ","
  p DuckDnsDomain "$DUCKDNS_DOMAIN"; echo ","
  p DuckDnsToken "$DUCKDNS_TOKEN"; echo ","
  p AdminCidr "$ADMIN_CIDR"; echo ","
  p AcmeStage "$STAGE"; echo ","
  p EnableBreakGlass "$BREAK_GLASS"; echo ","
  p UbuntuAmi "$UBUNTU_AMI"; echo ","
  p WindowsAmi "$WINDOWS_AMI"; echo ","
  p EdgSecrets "$(edg_blob)"; echo ","
  p AdPfx "$(base64 -w0 "$LANGUSTINO_HOME/pki/srvdevad001.pfx")"; echo ","
  AD_CA="$(body ca.crt)"
  p AdSecrets "$(vars_blob AD_ADMIN_PASSWORD AD_DSRM_PASSWORD AD_USER_PASSWORD AD_SUPPORT_PASSWORD VPN_USER_PASSWORD AD_PFX_PASSWORD AD_CA)"; echo ","
  DB_CERT="$(body srvdevdb001.crt)" DB_KEY="$(body srvdevdb001.key)"
  p DbSecrets "$(vars_blob ODOO_DB_PASSWORD MOODLE_DB_PASSWORD WIKI_DB_PASSWORD ZAMMAD_DB_PASSWORD MAIL_DB_PASSWORD IVR_DB_PASSWORD IVR_RO_PASSWORD DB_CERT DB_KEY)"; echo ","
  p ErpSecrets "$(vars_blob ODOO_DB_PASSWORD ODOO_ADMIN_PASSWORD)"; echo ","
  DB_CA_ONELINE="$(body ca.crt)"
  p CldSecrets "$(vars_blob MOODLE_DB_PASSWORD MOODLE_ADMIN_PASSWORD WIKI_DB_PASSWORD WIKI_ADMIN_PASSWORD DB_CA_ONELINE)"; echo ","
  p OpsSecrets "$(vars_blob ZAMMAD_DB_PASSWORD ZAMMAD_ADMIN_PASSWORD MAIL_DB_PASSWORD MAIL_USER_PASSWORD IVR_DB_PASSWORD IVR_RO_PASSWORD IVR_SIP_PASSWORD GRAFANA_ADMIN_PASSWORD)"
  echo "]"
} > "$PARAMS"

# ------------------------------------------------------------------ despliegue
aws cloudformation validate-template --template-body file://aws/template.yaml >/dev/null
DECLARED="$(grep -c 'Type: AWS::EC2::Instance$' aws/template.yaml)"
[ "$DECLARED" = 6 ] || die "la plantilla declara $DECLARED instancias"
if [ "$STATUS" = NONE ]; then
  ACTIVE="$(aws ec2 describe-instances --filters Name=instance-state-name,Values=pending,running,stopping,stopped \
    --query 'length(Reservations[].Instances[])' --output text | tr -d '\r')"
  [ $((ACTIVE + DECLARED)) -le 9 ] || die "$ACTIVE activas + $DECLARED > 9"
  aws cloudformation create-stack --stack-name "$STACK_NAME" --template-body file://aws/template.yaml \
    --parameters "file://$(winpath "$PARAMS")" --disable-rollback >/dev/null
  echo "stack creado; AdminCidr=$ADMIN_CIDR etapa=$STAGE"
  for _ in $(seq 1 60); do BUCKET="$(bucket_name)"; [ -n "$BUCKET" ] && break; sleep 5; done
  [ -n "$BUCKET" ] || die "el bucket no llego a CREATE_COMPLETE"
  upload_bundle "$BUCKET"
else
  upload_bundle "$(bucket_name)"
  aws cloudformation update-stack --stack-name "$STACK_NAME" --template-body file://aws/template.yaml \
    --parameters "file://$(winpath "$PARAMS")" --disable-rollback >/dev/null || echo "sin cambios en el stack"
fi

LAST=""
while :; do
  STATUS="$(stack_status)"
  NOW="$(aws cloudformation describe-stack-resources --stack-name "$STACK_NAME" \
    --query 'StackResources[?ResourceType==`AWS::CloudFormation::WaitCondition`].[LogicalResourceId,ResourceStatus]' --output text | tr -d '\r' | tr '\t\n' '= ')"
  [ "$NOW" = "$LAST" ] || { echo "$(date +%T) $STATUS $NOW"; LAST="$NOW"; }
  case "$STATUS" in
    CREATE_COMPLETE|UPDATE_COMPLETE) break ;;
    *FAILED|*ROLLBACK*|NONE) die "stack en $STATUS" ;;
  esac
  sleep 20
done
aws cloudformation describe-stacks --stack-name "$STACK_NAME" --query 'Stacks[0].Outputs' --output json > "$LANGUSTINO_HOME/outputs.json"
echo "stack $STATUS"
