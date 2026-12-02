#!/usr/bin/env bash
# Aplica las migraciones de backend/migrations/ que falten, en orden, cada una
# en su transacción, y las apunta en la tabla schema_migrations. Lo llama
# deploy.sh con la base de datos ya levantada.
#
#   bash infra/deploy/migrar.sh <dir-de-la-release>
#
# En producción la base de datos NO usa docker-entrypoint-initdb.d (eso es solo
# para desarrollo): todas las migraciones pasan por aquí, así que una migración
# nueva se aplica sola al desplegar la siguiente versión.
set -euo pipefail

RELEASE="${1:?uso: migrar.sh <dir-de-la-release>}"
DEPLOY_DIR="${DEPLOY_DIR:-/opt/lascuarenta}"
# shellcheck disable=SC1091
set -a; . "$DEPLOY_DIR/.env"; set +a

dc() { docker compose -p lascuarenta -f "$RELEASE/infra/docker-compose.prod.yml" --env-file "$DEPLOY_DIR/.env" "$@"; }
psql_db() { dc exec -T db psql -v ON_ERROR_STOP=1 -q -U "$POSTGRES_USER" -d "$POSTGRES_DB" "$@"; }

psql_db -c "CREATE TABLE IF NOT EXISTS schema_migrations (
  nombre      text PRIMARY KEY,
  aplicada_en timestamptz NOT NULL DEFAULT now()
);"

aplicadas=0
for fichero in "$RELEASE"/backend/migrations/*.sql; do
  nombre="$(basename "$fichero")"
  ya="$(psql_db -tA -c "SELECT 1 FROM schema_migrations WHERE nombre = '$nombre'")"
  [ "$ya" = "1" ] && continue
  echo "   aplicando $nombre"
  { cat "$fichero"; printf "\nINSERT INTO schema_migrations (nombre) VALUES ('%s');\n" "$nombre"; } \
    | psql_db --single-transaction
  aplicadas=$((aplicadas + 1))
done
echo "   migraciones nuevas: $aplicadas"
