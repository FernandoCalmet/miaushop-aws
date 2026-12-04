#!/bin/bash
# VPC con 8 subredes en 2 zonas: publica, web, app y bd en cada zona. IGW, un NAT por zona, rutas y SGs.
. "$(dirname "$0")/common.sh"; set -e
AZ_A=us-east-1a; AZ_B=us-east-1b; save AZ_A $AZ_A; save AZ_B $AZ_B

VPC=$(aws ec2 create-vpc --cidr-block 10.30.0.0/16 --tag-specifications "$(tag vpc $P-vpc)" --query Vpc.VpcId --output text)
aws ec2 modify-vpc-attribute --vpc-id $VPC --enable-dns-hostnames; save VPC $VPC

mk_subnet() { aws ec2 create-subnet --vpc-id $VPC --cidr-block $1 --availability-zone $2 --tag-specifications "$(tag subnet $3)" --query Subnet.SubnetId --output text; }
save SN_PUB_A $(mk_subnet 10.30.1.0/24  $AZ_A $P-public-a)
save SN_PUB_B $(mk_subnet 10.30.2.0/24  $AZ_B $P-public-b)
save SN_WEB_A $(mk_subnet 10.30.11.0/24 $AZ_A $P-private-web-a)
save SN_WEB_B $(mk_subnet 10.30.12.0/24 $AZ_B $P-private-web-b)
save SN_APP_A $(mk_subnet 10.30.21.0/24 $AZ_A $P-private-app-a)
save SN_APP_B $(mk_subnet 10.30.22.0/24 $AZ_B $P-private-app-b)
save SN_DB_A  $(mk_subnet 10.30.31.0/24 $AZ_A $P-private-db-a)
save SN_DB_B  $(mk_subnet 10.30.32.0/24 $AZ_B $P-private-db-b)

IGW=$(aws ec2 create-internet-gateway --tag-specifications "$(tag internet-gateway $P-igw)" --query InternetGateway.InternetGatewayId --output text)
aws ec2 attach-internet-gateway --internet-gateway-id $IGW --vpc-id $VPC; save IGW $IGW

mk_rt() { aws ec2 create-route-table --vpc-id $VPC --tag-specifications "$(tag route-table $1)" --query RouteTable.RouteTableId --output text; }
assoc() { aws ec2 associate-route-table --route-table-id $1 --subnet-id $2 >/dev/null; }

# Tabla publica: salida por el Internet Gateway
RT_PUB=$(mk_rt $P-rt-public); save RT_PUB $RT_PUB
aws ec2 create-route --route-table-id $RT_PUB --destination-cidr-block 0.0.0.0/0 --gateway-id $IGW >/dev/null
assoc $RT_PUB $SN_PUB_A; assoc $RT_PUB $SN_PUB_B

# Un NAT Gateway por zona, cada uno en su subred publica
for Z in A B; do
  SN=SN_PUB_$Z
  EIP=$(aws ec2 allocate-address --domain vpc --tag-specifications "$(tag elastic-ip $P-nat-eip-${Z,,})" --query AllocationId --output text); save EIP_$Z $EIP
  NAT=$(aws ec2 create-nat-gateway --subnet-id ${!SN} --allocation-id $EIP --tag-specifications "$(tag natgateway $P-nat-${Z,,})" --query NatGateway.NatGatewayId --output text); save NAT_$Z $NAT
done
aws ec2 wait nat-gateway-available --nat-gateway-ids $NAT_A $NAT_B

# Tablas privadas: las subredes web y app de cada zona salen por el NAT de su misma zona
for Z in A B; do
  NAT=NAT_$Z; WEB=SN_WEB_$Z; APP=SN_APP_$Z
  RT=$(mk_rt $P-rt-private-${Z,,}); save RT_PRIV_$Z $RT
  aws ec2 create-route --route-table-id $RT --destination-cidr-block 0.0.0.0/0 --nat-gateway-id ${!NAT} >/dev/null
  assoc $RT ${!WEB}; assoc $RT ${!APP}
done

# Tabla de base de datos: solo trafico local
RT_DB=$(mk_rt $P-rt-private-db); save RT_DB $RT_DB
assoc $RT_DB $SN_DB_A; assoc $RT_DB $SN_DB_B

# Grupos de seguridad encadenados: Internet -> ALB publico -> web -> ALB interno -> app -> db
mk_sg() { aws ec2 create-security-group --group-name $1 --description "$2" --vpc-id $VPC --tag-specifications "$(tag security-group $1)" --query GroupId --output text; }
save SG_ALB     $(mk_sg $P-sg-alb     "ALB publico: HTTP desde Internet")
save SG_WEB     $(mk_sg $P-sg-web     "Frontend: HTTP solo desde el ALB publico")
save SG_ALB_INT $(mk_sg $P-sg-alb-int "ALB interno: HTTP solo desde el frontend")
save SG_APP     $(mk_sg $P-sg-app     "Backend: 8080 solo desde el ALB interno")
save SG_DB      $(mk_sg $P-sg-db      "RDS: 3306 solo desde el backend")
ing() { aws ec2 authorize-security-group-ingress --group-id $1 --protocol tcp --port $2 "${@:3}" >/dev/null; }
ing $SG_ALB     80   --cidr 0.0.0.0/0
ing $SG_WEB     80   --source-group $SG_ALB
ing $SG_ALB_INT 80   --source-group $SG_WEB
ing $SG_APP     8080 --source-group $SG_ALB_INT
ing $SG_DB      3306 --source-group $SG_APP
echo "RED CREADA:"; cat "$STATE"
