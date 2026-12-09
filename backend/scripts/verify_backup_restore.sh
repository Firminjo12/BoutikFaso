#!/usr/bin/env bash
set -euo pipefail

: "${BACKUP_FILE:?Définir BACKUP_FILE vers un dump à vérifier}"
: "${BACKUP_VERIFY_HOST:?Définir BACKUP_VERIFY_HOST}"
: "${BACKUP_VERIFY_DB:?Définir BACKUP_VERIFY_DB vers une base vide précréée et jetable}"
: "${BACKUP_VERIFY_USER:?Définir BACKUP_VERIFY_USER}"
: "${BACKUP_VERIFY_PASSWORD:?Définir BACKUP_VERIFY_PASSWORD}"
BACKEND_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
ENV_FILE="${ENV_FILE:-$BACKEND_DIR/.env}"
if [[ -f "$ENV_FILE" ]]; then
  set -a
  # shellcheck source=/dev/null
  source "$ENV_FILE"
  set +a
fi
[[ -s "$BACKUP_FILE" ]] || { echo "Dump absent ou vide." >&2; exit 1; }
[[ "${CONFIRM_EMPTY_DISPOSABLE_DB:-}" == "yes" ]] || {
  echo "Confirmer la base vide jetable avec CONFIRM_EMPTY_DISPOSABLE_DB=yes." >&2
  exit 1
}
SOURCE_DB_NAME="${DB_NAME:-}"
if [[ -z "$SOURCE_DB_NAME" && -n "${DATABASE_URL:-}" ]]; then
  SOURCE_DB_NAME="$(python3 - "$DATABASE_URL" <<'PY'
import sys
from urllib.parse import unquote, urlsplit
print(unquote(urlsplit(sys.argv[1]).path.lstrip("/")))
PY
)"
fi
if [[ -n "$SOURCE_DB_NAME" && "$BACKUP_VERIFY_DB" == "$SOURCE_DB_NAME" ]]; then
  echo "Refus : la base de validation correspond à la base source." >&2
  exit 1
fi
command -v pg_restore >/dev/null
command -v psql >/dev/null

# Aligner la version du client sur celle du serveur cible : un dump récent peut
# sinon contenir des paramètres inconnus du serveur et échouer à la restauration.
server_version_num="$(PGPASSWORD="$BACKUP_VERIFY_PASSWORD" PGCONNECT_TIMEOUT=10 psql -X -A -t \
  --host "$BACKUP_VERIFY_HOST" --port "${BACKUP_VERIFY_PORT:-5432}" \
  --username "$BACKUP_VERIFY_USER" --dbname "$BACKUP_VERIFY_DB" \
  -c "SHOW server_version_num")"
server_major=$((server_version_num / 10000))
client_major="$(pg_restore --version | sed -nE 's/^[^0-9]*([0-9]+).*/\1/p')"
if [[ "$client_major" -ne "$server_major" && "${ALLOW_PG_VERSION_MISMATCH:-}" != "yes" ]]; then
  echo "Version PostgreSQL incompatible : pg_restore $client_major, serveur $server_major." >&2
  echo "Installer un client de la même version majeure que le serveur cible," >&2
  echo "ou forcer avec ALLOW_PG_VERSION_MISMATCH=yes après analyse du dump." >&2
  exit 1
fi

export PGPASSWORD="$BACKUP_VERIFY_PASSWORD"
PGCONNECT_TIMEOUT=10 pg_restore --list "$BACKUP_FILE" >/dev/null
PGCONNECT_TIMEOUT=10 pg_restore \
  --host "$BACKUP_VERIFY_HOST" \
  --port "${BACKUP_VERIFY_PORT:-5432}" \
  --username "$BACKUP_VERIFY_USER" \
  --dbname "$BACKUP_VERIFY_DB" \
  --no-owner --no-privileges --single-transaction --exit-on-error \
  "$BACKUP_FILE"

tables="$(PGCONNECT_TIMEOUT=10 psql -X -A -t \
  --host "$BACKUP_VERIFY_HOST" \
  --port "${BACKUP_VERIFY_PORT:-5432}" \
  --username "$BACKUP_VERIFY_USER" \
  --dbname "$BACKUP_VERIFY_DB" \
  -c "SELECT count(*) FROM information_schema.tables WHERE table_schema = 'public' AND table_name IN ('users', 'merchants', 'products', 'sales');")"
[[ "$tables" == "4" ]] || { echo "Tables métier attendues manquantes ($tables/4)." >&2; exit 1; }
echo "Restauration vérifiée dans la base jetable $BACKUP_VERIFY_DB. Supprimez-la selon la procédure d'exploitation."
