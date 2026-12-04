#!/bin/bash
# Elimina todos los recursos de la Actividad 3 (en orden inverso a su creacion)
. "$(dirname "$0")/common.sh"
set -x
for c in web app; do aws autoscaling delete-auto-scaling-group --auto-scaling-group-name $P-asg-$c --force-delete; done
aws rds delete-db-instance --db-instance-identifier $P-db --skip-final-snapshot --delete-automated-backups >/dev/null
aws elbv2 delete-load-balancer --load-balancer-arn $ALB
aws elbv2 delete-load-balancer --load-balancer-arn $ALB_INT
aws ec2 delete-nat-gateway --nat-gateway-id $NAT_A >/dev/null
aws ec2 delete-nat-gateway --nat-gateway-id $NAT_B >/dev/null
until [ -z "$(aws autoscaling describe-auto-scaling-groups --auto-scaling-group-names $P-asg-web $P-asg-app --query 'AutoScalingGroups[].AutoScalingGroupName' --output text)" ]; do sleep 15; done
for c in web app; do aws ec2 delete-launch-template --launch-template-name $P-lt-$c >/dev/null; done
aws elbv2 wait load-balancers-deleted --load-balancer-arns $ALB $ALB_INT
aws elbv2 delete-target-group --target-group-arn $TG_WEB
aws elbv2 delete-target-group --target-group-arn $TG_APP
aws ec2 wait nat-gateway-deleted --nat-gateway-ids $NAT_A $NAT_B
aws ec2 release-address --allocation-id $EIP_A
aws ec2 release-address --allocation-id $EIP_B
aws s3 rb s3://$BUCKET --force
aws ssm delete-parameters --names /$P/db/host /$P/db/user /$P/db/password >/dev/null
aws rds wait db-instance-deleted --db-instance-identifier $P-db
aws rds delete-db-subnet-group --db-subnet-group-name $P-db-subnets
sleep 60   # las interfaces de red de los ALB tardan en liberarse
for sg in $SG_DB $SG_APP $SG_ALB_INT $SG_WEB $SG_ALB; do aws ec2 delete-security-group --group-id $sg; done
for sn in $SN_PUB_A $SN_PUB_B $SN_WEB_A $SN_WEB_B $SN_APP_A $SN_APP_B $SN_DB_A $SN_DB_B; do aws ec2 delete-subnet --subnet-id $sn; done
for rt in $RT_PUB $RT_PRIV_A $RT_PRIV_B $RT_DB; do aws ec2 delete-route-table --route-table-id $rt; done
aws ec2 detach-internet-gateway --internet-gateway-id $IGW --vpc-id $VPC
aws ec2 delete-internet-gateway --internet-gateway-id $IGW
aws ec2 delete-vpc --vpc-id $VPC
