#!/bin/bash
# Utilidades comunes. Requiere credenciales del Learner Lab en ~/.aws/credentials
export MSYS_NO_PATHCONV=1 AWS_DEFAULT_REGION=us-east-1 AWS_PAGER=""
aws() { python -m awscli "$@"; }
DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
STATE="$DIR/state.env"        # ids de los recursos creados (no se sube al repositorio)
touch "$STATE"
save() { grep -v "^$1=" "$STATE" > "$STATE.tmp" || true; echo "$1=$2" >> "$STATE.tmp"; mv "$STATE.tmp" "$STATE"; . "$STATE"; }
. "$STATE"
P=miaushop
tag() { echo "ResourceType=$1,Tags=[{Key=Name,Value=$2},{Key=Proyecto,Value=miaushop-act3}]"; }
