#!/bin/bash
# ALB publico (punto de entrada) hacia el frontend y ALB interno hacia el backend
. "$(dirname "$0")/common.sh"; set -e

mk_tg() { aws elbv2 create-target-group --name $1 --protocol HTTP --port $2 --vpc-id $VPC --target-type instance \
  --health-check-path $3 --health-check-interval-seconds 15 --healthy-threshold-count 2 --unhealthy-threshold-count 2 \
  --tags Key=Proyecto,Value=miaushop-act3 --query 'TargetGroups[0].TargetGroupArn' --output text; }
save TG_WEB $(mk_tg $P-tg-web 80 /instancia.json)
save TG_APP $(mk_tg $P-tg-app 8080 /api/ping)
# Menos espera al sacar una instancia del balanceador (por defecto 300 s)
aws elbv2 modify-target-group-attributes --target-group-arn $TG_WEB --attributes Key=deregistration_delay.timeout_seconds,Value=30 >/dev/null
aws elbv2 modify-target-group-attributes --target-group-arn $TG_APP --attributes Key=deregistration_delay.timeout_seconds,Value=30 >/dev/null

mk_alb() { aws elbv2 create-load-balancer --name $1 --scheme $2 --type application --subnets $3 $4 --security-groups $5 \
  --tags Key=Proyecto,Value=miaushop-act3 --query 'LoadBalancers[0].LoadBalancerArn' --output text; }
save ALB     $(mk_alb $P-alb     internet-facing $SN_PUB_A $SN_PUB_B $SG_ALB)
save ALB_INT $(mk_alb $P-alb-int internal        $SN_APP_A $SN_APP_B $SG_ALB_INT)
aws elbv2 wait load-balancer-available --load-balancer-arns $ALB $ALB_INT

aws elbv2 create-listener --load-balancer-arn $ALB     --protocol HTTP --port 80 --default-actions Type=forward,TargetGroupArn=$TG_WEB >/dev/null
aws elbv2 create-listener --load-balancer-arn $ALB_INT --protocol HTTP --port 80 --default-actions Type=forward,TargetGroupArn=$TG_APP >/dev/null
dns() { aws elbv2 describe-load-balancers --load-balancer-arns $1 --query 'LoadBalancers[0].DNSName' --output text; }
save ALB_DNS $(dns $ALB); save ALB_INT_DNS $(dns $ALB_INT)
echo "ALB publico:  http://$ALB_DNS"; echo "ALB interno:  http://$ALB_INT_DNS"
