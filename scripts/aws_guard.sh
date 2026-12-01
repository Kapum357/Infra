#!/usr/bin/env bash
# Guard comun: aisla credenciales y aborta si la identidad no es la del sandbox.
# Se usa con: source aws_guard.sh; aws_guard

LANGUSTINO_HOME="${LANGUSTINO_HOME:-$HOME/.langustino}"
REGION="us-east-1"
STACK_NAME="langustino-antipinzas-dev"
DENIED_ACCOUNTS="721046591579"
LAB_STACK_RE='^c[0-9]+a[0-9]+l[0-9]+t[0-9]+w[0-9]+'

# El perfil default del usuario nunca se consulta.
export AWS_CONFIG_FILE="$LANGUSTINO_HOME/config"
export AWS_SHARED_CREDENTIALS_FILE="$LANGUSTINO_HOME/credentials"
export AWS_PAGER=""
unset AWS_PROFILE AWS_DEFAULT_PROFILE
AWS_DEFAULT_REGION="${AWS_DEFAULT_REGION:-$REGION}"
export AWS_DEFAULT_REGION

die() { echo "ABORTADO: $*" >&2; exit 2; }

cred_value() {
  [ -f "$AWS_SHARED_CREDENTIALS_FILE" ] || return 0
  sed -n "s/^[[:space:]]*$1[[:space:]]*=[[:space:]]*//p" "$AWS_SHARED_CREDENTIALS_FILE" | head -n1 | tr -d '\r'
}

aws_guard() {
  local key token
  key="${AWS_ACCESS_KEY_ID-$(cred_value aws_access_key_id)}"
  token="${AWS_SESSION_TOKEN-$(cred_value aws_session_token)}"
  [ -n "$key" ] || die "falta AWS_ACCESS_KEY_ID"
  [ -n "$token" ] || die "falta AWS_SESSION_TOKEN"
  case "$key" in ASIA*) ;; *) die "AWS_ACCESS_KEY_ID no es temporal (ASIA*)" ;; esac
  [ "$AWS_DEFAULT_REGION" = "$REGION" ] || die "region $AWS_DEFAULT_REGION != $REGION"

  ACCOUNT_ID="$(aws sts get-caller-identity --query Account --output text | tr -d '\r')" || die "sesion AWS invalida"
  CALLER_ARN="$(aws sts get-caller-identity --query Arn --output text | tr -d '\r')" || die "sesion AWS invalida"
  [ -n "$CALLER_ARN" ] || die "sesion AWS invalida o expirada"
  case " $DENIED_ACCOUNTS " in *" $ACCOUNT_ID "*) die "cuenta $ACCOUNT_ID en lista denegada" ;; esac
  case "$CALLER_ARN" in
    arn:aws:sts::"$ACCOUNT_ID":assumed-role/voclabs*) ;;
    *) die "identidad no es voclabs: ${CALLER_ARN%%/*}" ;;
  esac
  local kp
  kp="$(aws ec2 describe-key-pairs --query "KeyPairs[?KeyName=='vockey'].KeyName" --output text | tr -d '\r')" ||
    die "no se pudo leer key pairs"
  [ "$kp" = "vockey" ] || die "no existe el key pair vockey"
  export ACCOUNT_ID CALLER_ARN
}

# is_lab_resource <stack-tag> <cloudlab-tag>
is_lab_resource() {
  [[ "${1:-}" =~ $LAB_STACK_RE ]] && return 0
  case "${2:-None}" in ''|None) return 1 ;; *) return 0 ;; esac
}
