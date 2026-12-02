#!/usr/bin/env bash
# Despliega (o vuelve a desplegar) una versión en el servidor de producción.
# Lo lanza el workflow .github/workflows/deploy.yml al subir un tag v*, pero
# también se puede lanzar a mano en el servidor (README §12):
#
#   bash deploy.sh <version> [<tarball-con-el-código>]
#
# Sin tarball reutiliza /opt/lascuarenta/releases/<version> si ya existe, lo que
# sirve para volver a una versión anterior (rollback).
#
# Pasos:
#   1. Actualiza los paquetes del sistema (dnf upgrade), salvo ACTUALIZAR_SO=0.
#   2. Descomprime el código en releases/<version>.
#   3. Construye las imágenes (backend, servidor de partida) bajando las bases
#      nuevas, y baja postgres/nginx actualizados.
#   4. Levanta la BD, aplica migraciones pendientes y relanza todos los servicios.
#   5. Espera a que el backend responda por nginx y apunta current -> la release.
#   6. Borra releases e imágenes viejas (se quedan las 3 últimas).
set -euo pipefail

VERSION="${1:?uso: deploy.sh <version> [<tarball>]}"
TARBALL="${2:-}"
DEPLOY_DIR="${DEPLOY_DIR:-/opt/lascuarenta}"
RELEASE="$DEPLOY_DIR/releases/$VERSION"
CONSERVAR="${CONSERVAR:-3}"
export VERSION DEPLOY_DIR

[ -f "$DEPLOY_DIR/.env" ] || { echo "Falta $DEPLOY_DIR/.env: lanza antes bootstrap.sh" >&2; exit 1; }

dc() { docker compose -p lascuarenta -f "$RELEASE/infra/docker-compose.prod.yml" --env-file "$DEPLOY_DIR/.env" "$@"; }

if [ "${ACTUALIZAR_SO:-1}" = "1" ]; then
  echo "==> Actualizando paquetes del sistema"
  sudo dnf -y upgrade --refresh
fi

echo "==> Código de $VERSION"
if [ -n "$TARBALL" ]; then
  rm -rf "$RELEASE"
  mkdir -p "$RELEASE"
  tar -xzf "$TARBALL" -C "$RELEASE"
  rm -f "$TARBALL"
fi
[ -f "$RELEASE/infra/docker-compose.prod.yml" ] || { echo "No existe la release $RELEASE" >&2; exit 1; }

echo "==> Imágenes"
dc pull db nginx
dc build --pull

echo "==> Base de datos y migraciones"
dc up -d --wait db
bash "$RELEASE/infra/deploy/migrar.sh" "$RELEASE"

echo "==> Servicios"
dc up -d --remove-orphans --wait
ln -sfn "$RELEASE" "$DEPLOY_DIR/current"

echo "==> Comprobación"
for intento in $(seq 1 20); do
  if curl -fsSk --resolve "$(grep '^DOMAIN=' "$DEPLOY_DIR/.env" | cut -d= -f2):443:127.0.0.1" \
       "https://$(grep '^DOMAIN=' "$DEPLOY_DIR/.env" | cut -d= -f2)/health" >/dev/null; then
    echo "   backend OK por nginx (HTTPS)"
    break
  fi
  [ "$intento" = 20 ] && { echo "El backend no responde por nginx" >&2; dc ps; dc logs --tail 50; exit 1; }
  sleep 3
done
dc ps

echo "==> Limpieza"
# shellcheck disable=SC2012
ls -1t "$DEPLOY_DIR/releases" | tail -n +"$((CONSERVAR + 1))" | while read -r vieja; do
  [ "$vieja" = "$VERSION" ] && continue
  echo "   borrando release $vieja"
  rm -rf "${DEPLOY_DIR:?}/releases/$vieja"
  docker image rm "lascuarenta-backend:$vieja" "lascuarenta-game-server:$vieja" 2>/dev/null || true
done
docker image prune -f >/dev/null

if command -v needs-restarting >/dev/null && ! needs-restarting -r >/dev/null 2>&1; then
  echo "AVISO: el sistema necesita reiniciarse (kernel o librerías actualizadas)."
  echo "       Los contenedores vuelven solos tras 'sudo reboot' (restart: always)."
fi

echo "Desplegada $VERSION."
