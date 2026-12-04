#!/bin/bash
# Arranque de una instancia del frontend (plantilla: __BUCKET__ y __ALB_INT_DNS__ se sustituyen en 05_asg.sh)
exec > /var/log/miaushop-init.log 2>&1
export AWS_DEFAULT_REGION=us-east-1
dnf install -y nginx
TOKEN=$(curl -s -X PUT http://169.254.169.254/latest/api/token -H "X-aws-ec2-metadata-token-ttl-seconds: 300")
md() { curl -s -H "X-aws-ec2-metadata-token: $TOKEN" http://169.254.169.254/latest/meta-data/$1; }
IID=$(md instance-id); AZ=$(md placement/availability-zone)
# Ultima version publicada del frontend
until aws s3 sync s3://__BUCKET__/frontend/ /usr/share/nginx/html/ --exclude instancia.json; do sleep 5; done
echo "{\"instancia\":\"$IID\",\"host\":\"$(hostname)\",\"az\":\"$AZ\"}" > /usr/share/nginx/html/instancia.json
cat > /etc/nginx/nginx.conf <<'CONF'
events {}
http {
  include /etc/nginx/mime.types;
  server {
    listen 80 default_server;
    root /usr/share/nginx/html;
    add_header Cache-Control no-cache;
    location /api/ {
      # Se resuelve el DNS del ALB interno cada 30 s porque sus IP pueden cambiar
      resolver 169.254.169.253 valid=30s;
      set $api http://__ALB_INT_DNS__;
      proxy_pass $api;
      proxy_set_header Host $host;
    }
  }
}
CONF
systemctl enable --now nginx
