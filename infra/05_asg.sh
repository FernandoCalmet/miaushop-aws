#!/bin/bash
# Plantillas de lanzamiento y grupos de autoescalado del backend y del frontend (2 zonas, min 2 / max 4)
. "$(dirname "$0")/common.sh"; set -e
AMI=$(aws ssm get-parameter --name /aws/service/ami-amazon-linux-latest/al2023-ami-kernel-default-x86_64 --query Parameter.Value --output text)
save AMI $AMI
mkdir -p "$DIR/build"

# $1 capa (web|app), $2 grupo de seguridad
mk_lt() {
  sed -e "s|__BUCKET__|$BUCKET|g" -e "s|__ALB_INT_DNS__|$ALB_INT_DNS|g" "$DIR/userdata_$1.sh" > "$DIR/build/userdata_$1.sh"
  UD=$(base64 -w0 "$DIR/build/userdata_$1.sh")
  cat > "$DIR/build/lt_$1.json" <<JSON
{
  "ImageId": "$AMI",
  "InstanceType": "t3.micro",
  "IamInstanceProfile": {"Name": "LabInstanceProfile"},
  "SecurityGroupIds": ["$2"],
  "Monitoring": {"Enabled": true},
  "MetadataOptions": {"HttpTokens": "required", "HttpEndpoint": "enabled"},
  "UserData": "$UD"
}
JSON
  aws ec2 create-launch-template --launch-template-name $P-lt-$1 --launch-template-data file://"$(cygpath -m "$DIR/build/lt_$1.json")" \
    --tag-specifications "$(tag launch-template $P-lt-$1)" --query LaunchTemplate.LaunchTemplateId --output text
}
save LT_APP $(mk_lt app $SG_APP)
save LT_WEB $(mk_lt web $SG_WEB)

# $1 capa, $2 subred zona a, $3 subred zona b, $4 target group
mk_asg() {
  aws autoscaling create-auto-scaling-group --auto-scaling-group-name $P-asg-$1 \
    --launch-template "LaunchTemplateName=$P-lt-$1,Version=\$Latest" \
    --min-size 2 --max-size 4 --desired-capacity 2 --vpc-zone-identifier "$2,$3" \
    --target-group-arns $4 --health-check-type ELB --health-check-grace-period 300 \
    --tags "Key=Name,Value=$P-$1,PropagateAtLaunch=true" "Key=Proyecto,Value=miaushop-act3,PropagateAtLaunch=true"
  aws autoscaling enable-metrics-collection --auto-scaling-group-name $P-asg-$1 --granularity 1Minute
  # Escalado por seguimiento de destino: mantener la CPU media alrededor del 50 %
  aws autoscaling put-scaling-policy --auto-scaling-group-name $P-asg-$1 --policy-name $P-cpu50-$1 \
    --policy-type TargetTrackingScaling --estimated-instance-warmup 120 \
    --target-tracking-configuration '{"PredefinedMetricSpecification":{"PredefinedMetricType":"ASGAverageCPUUtilization"},"TargetValue":50.0}' >/dev/null
}
mk_asg app $SN_APP_A $SN_APP_B $TG_APP
mk_asg web $SN_WEB_A $SN_WEB_B $TG_WEB

echo "Esperando a que los destinos de los dos balanceadores esten sanos..."
for TG in $TG_APP $TG_WEB; do
  until [ "$(aws elbv2 describe-target-health --target-group-arn $TG --query "length(TargetHealthDescriptions[?TargetHealth.State=='healthy'])" --output text)" -ge 2 ]; do sleep 20; done
done
echo "Listo: http://$ALB_DNS"
