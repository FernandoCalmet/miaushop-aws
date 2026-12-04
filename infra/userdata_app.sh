#!/bin/bash
# Arranque de una instancia del backend (plantilla: __BUCKET__ se sustituye en 05_asg.sh)
exec > /var/log/miaushop-init.log 2>&1
export AWS_DEFAULT_REGION=us-east-1
dnf install -y python3-pip mariadb105
pip3 install flask pymysql gunicorn
mkdir -p /opt/miaushop && cd /opt/miaushop
until aws s3 cp s3://__BUCKET__/backend/ . --recursive; do sleep 5; done
# Datos de conexion desde el Parameter Store (la contrasena es SecureString)
p() { aws ssm get-parameter --name /miaushop/db/$1 --with-decryption --query Parameter.Value --output text; }
DB_HOST=$(p host); DB_USER=$(p user); DB_PASS=$(p password)
TOKEN=$(curl -s -X PUT http://169.254.169.254/latest/api/token -H "X-aws-ec2-metadata-token-ttl-seconds: 300")
AZ=$(curl -s -H "X-aws-ec2-metadata-token: $TOKEN" http://169.254.169.254/latest/meta-data/placement/availability-zone)
umask 077
cat > /etc/miaushop.env <<ENV
DB_HOST=$DB_HOST
DB_USER=$DB_USER
DB_PASS=$DB_PASS
DB_NAME=miaushop
AZ=$AZ
ENV
until MYSQL_PWD="$DB_PASS" mysql --default-character-set=utf8mb4 -h "$DB_HOST" -u "$DB_USER" miaushop < schema.sql; do echo "esperando BD"; sleep 10; done
cat > /etc/systemd/system/miaushop.service <<'UNIT'
[Unit]
Description=MiauShop API
After=network-online.target
[Service]
EnvironmentFile=/etc/miaushop.env
WorkingDirectory=/opt/miaushop
ExecStart=/usr/bin/python3 -m gunicorn -w 2 -b 0.0.0.0:8080 app:app
Restart=always
[Install]
WantedBy=multi-user.target
UNIT
systemctl daemon-reload && systemctl enable --now miaushop
