#!/bin/bash
# Elimina los recursos de la Actividad 2 (usa los ids guardados en act2/scripts/state.env)
. "$(dirname "$0")/common.sh"
. "$DIR/../../../act2/scripts/state.env"
set -x
aws ec2 terminate-instances --instance-ids $BACK $FRONT >/dev/null
aws rds delete-db-instance --db-instance-identifier miaushop-db --skip-final-snapshot --delete-automated-backups >/dev/null
aws ec2 delete-nat-gateway --nat-gateway-id $NAT >/dev/null
aws ec2 wait instance-terminated --instance-ids $BACK $FRONT
aws ec2 wait nat-gateway-deleted --nat-gateway-ids $NAT
aws ec2 release-address --allocation-id $EIP
aws rds wait db-instance-deleted --db-instance-identifier miaushop-db
aws rds delete-db-subnet-group --db-subnet-group-name miaushop-db-subnets
for sg in $SG_DB $SG_APP $SG_WEB; do aws ec2 delete-security-group --group-id $sg; done
for sn in $SN_PUB $SN_APP $SN_DB_A $SN_DB_B; do aws ec2 delete-subnet --subnet-id $sn; done
for rt in $RT_PUB $RT_APP $RT_DB; do aws ec2 delete-route-table --route-table-id $rt; done
aws ec2 detach-internet-gateway --internet-gateway-id $IGW --vpc-id $VPC
aws ec2 delete-internet-gateway --internet-gateway-id $IGW
aws ec2 delete-vpc --vpc-id $VPC
echo "Recursos de la Actividad 2 eliminados"
