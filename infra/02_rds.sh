#!/bin/bash
# RDS MySQL Multi-AZ (principal + standby en otra zona) y datos de conexion en el Parameter Store de SSM
. "$(dirname "$0")/common.sh"; set -e
PASS=$(python -I -c "import secrets,string;print(''.join(secrets.choice(string.ascii_letters+string.digits) for _ in range(20)))")
aws ssm put-parameter --name /$P/db/password --type SecureString --value "$PASS" --overwrite >/dev/null
aws ssm put-parameter --name /$P/db/user --type String --value admin --overwrite >/dev/null

aws rds create-db-subnet-group --db-subnet-group-name $P-db-subnets --db-subnet-group-description "Subredes privadas de BD (2 zonas)" \
  --subnet-ids $SN_DB_A $SN_DB_B >/dev/null
aws rds create-db-instance --db-instance-identifier $P-db --engine mysql --engine-version 8.0 \
  --db-instance-class db.t3.micro --allocated-storage 20 --storage-type gp2 \
  --master-username admin --master-user-password "$PASS" --db-name miaushop \
  --db-subnet-group-name $P-db-subnets --vpc-security-group-ids $SG_DB \
  --multi-az --no-publicly-accessible --backup-retention-period 1 --no-deletion-protection \
  --tags Key=Proyecto,Value=miaushop-act3 >/dev/null
echo "Esperando a que RDS Multi-AZ este disponible (15-20 min)..."
aws rds wait db-instance-available --db-instance-identifier $P-db
EP=$(aws rds describe-db-instances --db-instance-identifier $P-db --query 'DBInstances[0].Endpoint.Address' --output text)
aws ssm put-parameter --name /$P/db/host --type String --value "$EP" --overwrite >/dev/null
save DB_HOST $EP
aws rds describe-db-instances --db-instance-identifier $P-db \
  --query 'DBInstances[0].{Estado:DBInstanceStatus,MultiAZ:MultiAZ,Principal:AvailabilityZone,Standby:SecondaryAvailabilityZone}'
