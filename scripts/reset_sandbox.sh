#!/usr/bin/env bash
# Fase 0: devuelve el sandbox a su estado por defecto.
# Uso: reset_sandbox.sh [--dry-run] | --execute --confirm-account <id>
# Nunca toca: VPC/subredes/SG/IGW default, key pair vockey, recursos del lab Vocareum.
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")"
# shellcheck source=aws_guard.sh
source ./aws_guard.sh

MODE="dry-run"
CONFIRM=""
while [ $# -gt 0 ]; do
  case "$1" in
    --dry-run) MODE="dry-run" ;;
    --execute) MODE="execute" ;;
    --confirm-account) shift; CONFIRM="${1:-}" ;;
    *) die "argumento desconocido: $1" ;;
  esac
  shift
done

aws_guard
if [ "$MODE" = "execute" ] && [ "$CONFIRM" != "$ACCOUNT_ID" ]; then
  die "--execute exige --confirm-account igual a la cuenta STS"
fi
echo "Modo=$MODE cuenta=$ACCOUNT_ID region=$REGION"

COUNT=0
# act <descripcion> <comando...>: imprime en dry-run, ejecuta en execute.
act() {
  local label="$1"; shift
  COUNT=$((COUNT + 1))
  echo "[$MODE] $label"
  [ "$MODE" = "execute" ] || return 0
  "$@" >/dev/null || echo "  AVISO: fallo '$label'" >&2
}

# tagged <aws args...>: filas "id stack-tag cloudlab-tag" -> ids que no son del lab.
tagged() {
  local id stack lab rows
  rows="$(aws "$@" --output text | tr -d '\r')" || die "no se pudo listar: $1 $2"
  while read -r id stack lab; do
    [ -n "$id" ] && [ "$id" != "None" ] || continue
    is_lab_resource "${stack:-None}" "${lab:-None}" && continue
    echo "$id"
  done <<< "$rows"
}
T='Tags[?Key==`aws:cloudformation:stack-name`]|[0].Value,Tags[?Key==`cloudlab`]|[0].Value'

ids() { aws "$@" --output text | tr -d '\r' | tr '\t' '\n' | grep -Ev '^(None)?$' || true; }

delete_bucket() {
  local b="$1" kind
  for kind in Versions DeleteMarkers; do
    aws s3api list-object-versions --bucket "$b" --query "$kind[].[Key,VersionId]" --output text 2>/dev/null |
      tr -d '\r' | while IFS=$'\t' read -r k v; do
        case "$k" in ''|None) continue ;; esac
        aws s3api delete-object --bucket "$b" --key "$k" --version-id "$v" >/dev/null
      done
  done
  aws s3 rb "s3://$b" --force
}

# 1. Stacks propios (el bucket del stack se vacia antes de borrar)
STACKS="$(ids cloudformation describe-stacks --query 'Stacks[?StackStatus!=`DELETE_COMPLETE`].StackName')"
for s in $STACKS; do
  [[ "$s" =~ $LAB_STACK_RE ]] && { echo "[omitido] stack del lab $s"; continue; }
  for b in $(ids cloudformation describe-stack-resources --stack-name "$s" \
      --query 'StackResources[?ResourceType==`AWS::S3::Bucket`].PhysicalResourceId'); do
    act "vaciar bucket $b" aws s3 rm "s3://$b" --recursive
  done
  act "eliminar stack $s" aws cloudformation delete-stack --stack-name "$s"
  [ "$MODE" = "execute" ] && { aws cloudformation wait stack-delete-complete --stack-name "$s" ||
    echo "  AVISO: stack $s sin borrado completo" >&2; }
done

# 2. Instancias EC2
INST="$(tagged ec2 describe-instances --filters Name=instance-state-name,Values=pending,running,stopping,stopped \
  --query "Reservations[].Instances[].[InstanceId,$T]")"
for i in $INST; do act "terminar instancia $i" aws ec2 terminate-instances --instance-ids "$i"; done
if [ "$MODE" = "execute" ] && [ -n "$INST" ]; then
  # shellcheck disable=SC2086
  aws ec2 wait instance-terminated --instance-ids $INST
fi

# 3. NAT Gateways, balanceadores y target groups
NATS="$(tagged ec2 describe-nat-gateways --filter Name=state,Values=available,pending \
  --query "NatGateways[].[NatGatewayId,$T]")"
for n in $NATS; do act "eliminar NAT $n" aws ec2 delete-nat-gateway --nat-gateway-id "$n"; done
if [ "$MODE" = "execute" ] && [ -n "$NATS" ]; then
  # shellcheck disable=SC2086
  aws ec2 wait nat-gateway-deleted --nat-gateway-ids $NATS || true
fi
for l in $(ids elbv2 describe-load-balancers --query 'LoadBalancers[].LoadBalancerArn'); do
  act "eliminar balanceador $l" aws elbv2 delete-load-balancer --load-balancer-arn "$l"
done
for l in $(ids elb describe-load-balancers --query 'LoadBalancerDescriptions[].LoadBalancerName'); do
  act "eliminar ELB clasico $l" aws elb delete-load-balancer --load-balancer-name "$l"
done
for t in $(ids elbv2 describe-target-groups --query 'TargetGroups[].TargetGroupArn'); do
  act "eliminar target group $t" aws elbv2 delete-target-group --target-group-arn "$t"
done

# 4. EBS disponibles y Elastic IP libres
for v in $(tagged ec2 describe-volumes --filters Name=status,Values=available --query "Volumes[].[VolumeId,$T]"); do
  act "eliminar volumen $v" aws ec2 delete-volume --volume-id "$v"
done
for e in $(ids ec2 describe-addresses --query 'Addresses[?AssociationId==null].AllocationId'); do
  act "liberar EIP $e" aws ec2 release-address --allocation-id "$e"
done

# 5. Buckets S3 del usuario
for b in $(ids s3api list-buckets --query 'Buckets[].Name'); do
  tag="$(aws s3api get-bucket-tagging --bucket "$b" \
    --query 'TagSet[?Key==`aws:cloudformation:stack-name`]|[0].Value' --output text 2>/dev/null | tr -d '\r' || true)"
  if is_lab_resource "$tag" None || [[ "$b" =~ ^(cf-templates-|c[0-9]+a[0-9]+l[0-9]+) ]]; then
    echo "[omitido] bucket $b"; continue
  fi
  act "vaciar y eliminar bucket $b" delete_bucket "$b"
done

# 6. Redes no-default
clean_vpc() {
  local vpc="$1" x rows assoc
  for x in $(ids ec2 describe-vpc-endpoints --filters "Name=vpc-id,Values=$vpc" --query 'VpcEndpoints[].VpcEndpointId'); do
    act "eliminar endpoint $x" aws ec2 delete-vpc-endpoints --vpc-endpoint-ids "$x"
  done
  for x in $(ids ec2 describe-network-interfaces --filters "Name=vpc-id,Values=$vpc" Name=status,Values=available \
      --query 'NetworkInterfaces[].NetworkInterfaceId'); do
    act "eliminar ENI $x" aws ec2 delete-network-interface --network-interface-id "$x"
  done
  for x in $(ids ec2 describe-route-tables --filters "Name=vpc-id,Values=$vpc" \
      --query 'RouteTables[?!not_null(Associations[?Main==`true`]|[0])].RouteTableId'); do
    for assoc in $(ids ec2 describe-route-tables --route-table-ids "$x" \
        --query 'RouteTables[].Associations[].RouteTableAssociationId'); do
      act "desasociar $assoc" aws ec2 disassociate-route-table --association-id "$assoc"
    done
    act "eliminar tabla de rutas $x" aws ec2 delete-route-table --route-table-id "$x"
  done
  for x in $(ids ec2 describe-subnets --filters "Name=vpc-id,Values=$vpc" --query 'Subnets[].SubnetId'); do
    act "eliminar subred $x" aws ec2 delete-subnet --subnet-id "$x"
  done
  for x in $(ids ec2 describe-internet-gateways --filters "Name=attachment.vpc-id,Values=$vpc" \
      --query 'InternetGateways[].InternetGatewayId'); do
    act "desconectar IGW $x" aws ec2 detach-internet-gateway --internet-gateway-id "$x" --vpc-id "$vpc"
    act "eliminar IGW $x" aws ec2 delete-internet-gateway --internet-gateway-id "$x"
  done
}

clean_sgs() {
  local list x r
  list="$(tagged ec2 describe-security-groups --query "SecurityGroups[?GroupName!='default'].[GroupId,$T]")"
  for x in $list; do
    for r in $(ids ec2 describe-security-group-rules --filters "Name=group-id,Values=$x" \
        --query 'SecurityGroupRules[?IsEgress==`false`].SecurityGroupRuleId'); do
      act "revocar regla $r de $x" aws ec2 revoke-security-group-ingress --group-id "$x" --security-group-rule-ids "$r"
    done
  done
  for x in $list; do act "eliminar SG $x" aws ec2 delete-security-group --group-id "$x"; done
}

VPCS="$(tagged ec2 describe-vpcs --filters Name=is-default,Values=false --query "Vpcs[?IsDefault==\`false\`].[VpcId,$T]")"
for v in $VPCS; do clean_vpc "$v"; done
clean_sgs
for v in $VPCS; do act "eliminar VPC $v" aws ec2 delete-vpc --vpc-id "$v"; done

echo "Acciones=$COUNT modo=$MODE"
