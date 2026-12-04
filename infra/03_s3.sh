#!/bin/bash
# Bucket privado con el codigo del frontend y del backend. Las instancias lo descargan al arrancar
# y el pipeline de GitHub Actions publica en el las nuevas versiones del frontend.
. "$(dirname "$0")/common.sh"; set -e
# Sufijo aleatorio en lugar del id de la cuenta, para no publicarlo en los logs del pipeline
BUCKET=${BUCKET:-$P-act3-artefactos-$(python -I -c "import secrets;print(secrets.token_hex(4))")}; save BUCKET $BUCKET
aws s3api create-bucket --bucket $BUCKET >/dev/null
aws s3api put-public-access-block --bucket $BUCKET \
  --public-access-block-configuration BlockPublicAcls=true,IgnorePublicAcls=true,BlockPublicPolicy=true,RestrictPublicBuckets=true
SRC=$(cygpath -m "$DIR/..")
echo "{\"commit\":\"inicial\",\"fecha\":\"$(date -u +%Y-%m-%dT%H:%MZ)\"}" > "$DIR/version.json"
aws s3 cp "$SRC/frontend/index.html" s3://$BUCKET/frontend/index.html
aws s3 cp "$(cygpath -m "$DIR/version.json")" s3://$BUCKET/frontend/version.json
aws s3 cp "$SRC/backend/" s3://$BUCKET/backend/ --recursive
aws s3 ls s3://$BUCKET --recursive
