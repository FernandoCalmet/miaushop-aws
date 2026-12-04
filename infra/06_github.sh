#!/bin/bash
# Variables y secretos del repositorio para el pipeline. Hay que volver a ejecutarlo en cada sesion
# del Learner Lab, porque sus credenciales caducan al cabo de unas 4 horas.
. "$(dirname "$0")/common.sh"; set -e
REPO=${REPO:-FernandoCalmet/miaushop-aws}
printf %s "$BUCKET" | gh secret set S3_BUCKET -R $REPO   # secreto: se enmascara en los logs
gh variable set ALB_DNS   --body "$ALB_DNS" -R $REPO
gh variable set ASG_WEB   --body "$P-asg-web" -R $REPO
for k in aws_access_key_id aws_secret_access_key aws_session_token; do
  python -I -c "import configparser,os,sys;c=configparser.ConfigParser();c.read(os.path.expanduser('~/.aws/credentials'));sys.stdout.write(c['default'][sys.argv[1]])" $k \
    | gh secret set "${k^^}" -R $REPO
done
gh variable list -R $REPO; gh secret list -R $REPO
