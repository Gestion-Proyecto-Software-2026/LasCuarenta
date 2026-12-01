#!/usr/bin/env bash
# Prepara el servidor de producción (Oracle Linux 9 / RHEL 9) una sola vez.
# Es idempotente: se puede volver a lanzar sin romper nada (no regenera los
# secretos ni el certificado si ya existen). README §12.
#
#   DOMAIN=129-151-235-232.sslip.io GAME_SERVER_ADDRESS=129.151.235.232:9000 \
#     bash infra/deploy/bootstrap.sh
#
# Qué hace:
#   1. Instala Docker Engine + plugin compose y lo deja arrancando con el sistema.
#   2. Crea /opt/lascuarenta (releases, certs, acme) y el .env con secretos
#      aleatorios (JWT_SECRET, INTERNAL_API_SECRET, contraseña de PostgreSQL).
#   3. Genera un certificado autofirmado para que nginx arranque antes de pedir
#      el de Let's Encrypt (infra/deploy/certificado.sh).
#   4. Temporizador systemd que renueva el certificado cada día.
set -euo pipefail

DEPLOY_DIR="${DEPLOY_DIR:-/opt/lascuarenta}"
DOMAIN="${DOMAIN:?indica DOMAIN, p. ej. 129-151-235-232.sslip.io}"
GAME_SERVER_ADDRESS="${GAME_SERVER_ADDRESS:?indica GAME_SERVER_ADDRESS, p. ej. 129.151.235.232:9000}"
USUARIO="${SUDO_USER:-$(id -un)}"

echo "==> Docker"
if ! command -v docker >/dev/null; then
  sudo dnf -y install dnf-plugins-core
  sudo dnf config-manager --add-repo https://download.docker.com/linux/rhel/docker-ce.repo
  sudo dnf -y install docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin
fi
sudo dnf -y install openssl tar dnf-utils >/dev/null
sudo systemctl enable --now docker
sudo usermod -aG docker "$USUARIO"

echo "==> $DEPLOY_DIR"
sudo mkdir -p "$DEPLOY_DIR"/{releases,certs,acme,letsencrypt}
sudo chown -R "$USUARIO:$USUARIO" "$DEPLOY_DIR"

ENV_FILE="$DEPLOY_DIR/.env"
if [ ! -f "$ENV_FILE" ]; then
  echo "==> Generando $ENV_FILE con secretos aleatorios"
  umask 077
  cat >"$ENV_FILE" <<ENV
# Generado por infra/deploy/bootstrap.sh el $(date -u +%F). NO subir al repo.
DOMAIN=$DOMAIN
GAME_SERVER_ADDRESS=$GAME_SERVER_ADDRESS
POSTGRES_USER=cartas
POSTGRES_DB=cartas_online
POSTGRES_PASSWORD=$(openssl rand -hex 24)
JWT_SECRET=$(openssl rand -hex 48)
INTERNAL_API_SECRET=$(openssl rand -hex 48)
BCRYPT_SALT_ROUNDS=10
JWT_EXPIRES_IN=24h
SMTP_HOST=localhost
SMTP_PORT=587
SMTP_SECURE=false
SMTP_USER=
SMTP_PASS=
SMTP_FROM=no-reply@cartas-online.local
RECOVERY_CODE_TTL_MIN=15
LETSENCRYPT_EMAIL=
ENV
fi
chmod 600 "$ENV_FILE"

if [ ! -f "$DEPLOY_DIR/certs/fullchain.pem" ]; then
  echo "==> Certificado autofirmado provisional para $DOMAIN"
  openssl req -x509 -nodes -newkey rsa:2048 -days 30 \
    -subj "/CN=$DOMAIN" \
    -keyout "$DEPLOY_DIR/certs/privkey.pem" \
    -out "$DEPLOY_DIR/certs/fullchain.pem"
fi

echo "==> Renovación diaria del certificado (systemd)"
sudo tee /etc/systemd/system/lascuarenta-cert.service >/dev/null <<UNIT
[Unit]
Description=Renueva el certificado de Let's Encrypt de Las Cuarenta
After=docker.service

[Service]
Type=oneshot
User=$USUARIO
ExecStart=/bin/bash $DEPLOY_DIR/current/infra/deploy/certificado.sh
UNIT
sudo tee /etc/systemd/system/lascuarenta-cert.timer >/dev/null <<UNIT
[Unit]
Description=Renovación diaria del certificado de Las Cuarenta

[Timer]
OnCalendar=daily
RandomizedDelaySec=1h
Persistent=true

[Install]
WantedBy=timers.target
UNIT
sudo systemctl daemon-reload
sudo systemctl enable --now lascuarenta-cert.timer

echo "Listo. Siguiente paso: infra/deploy/deploy.sh <version> <tarball>"
