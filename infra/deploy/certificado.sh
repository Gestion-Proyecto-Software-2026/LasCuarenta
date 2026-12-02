#!/usr/bin/env bash
# Pide (la primera vez) o renueva el certificado de Let's Encrypt de $DOMAIN
# por HTTP-01 y recarga nginx. Necesita el puerto 80/TCP abierto a internet
# (lista de seguridad de OCI + firewalld). Lo lanza a diario el temporizador
# lascuarenta-cert.timer (bootstrap.sh); también se puede lanzar a mano:
#
#   bash /opt/lascuarenta/current/infra/deploy/certificado.sh
set -euo pipefail

DEPLOY_DIR="${DEPLOY_DIR:-/opt/lascuarenta}"
# shellcheck disable=SC1091
set -a; . "$DEPLOY_DIR/.env"; set +a

if [ -n "${LETSENCRYPT_EMAIL:-}" ]; then
  correo=(--email "$LETSENCRYPT_EMAIL")
else
  correo=(--register-unsafely-without-email)
fi

docker run --rm \
  -v "$DEPLOY_DIR/letsencrypt:/etc/letsencrypt" \
  -v "$DEPLOY_DIR/acme:/var/www/acme" \
  certbot/certbot certonly --webroot -w /var/www/acme \
  -d "$DOMAIN" --agree-tos --non-interactive --keep-until-expiring "${correo[@]}"

# certbot guarda los ficheros como root dentro de letsencrypt/; nginx lee los
# de certs/ (los mismos nombres que el autofirmado provisional).
vivo="$DEPLOY_DIR/letsencrypt/live/$DOMAIN"
sudo cp -L "$vivo/fullchain.pem" "$DEPLOY_DIR/certs/fullchain.pem"
sudo cp -L "$vivo/privkey.pem" "$DEPLOY_DIR/certs/privkey.pem"
sudo chown "$(id -u):$(id -g)" "$DEPLOY_DIR"/certs/*.pem
chmod 600 "$DEPLOY_DIR/certs/privkey.pem"

docker exec lascuarenta-nginx-1 nginx -s reload
echo "Certificado de $DOMAIN instalado y nginx recargado."
