#!/usr/bin/env bash
set -euo pipefail

BACKEND_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
connection_file=""
partial_file=""
cleanup() {
  [[ -z "$connection_file" ]] || rm -f -- "$connection_file"
  [[ -z "$partial_file" ]] || rm -f -- "$partial_file"
}
trap cleanup EXIT
ENV_FILE="${ENV_FILE:-$BACKEND_DIR/.env}"
if [[ -f "$ENV_FILE" ]]; then
  set -a
  # shellcheck source=/dev/null
  source "$ENV_FILE"
  set +a
fi

# Accepte aussi le DATABASE_URL utilisé par l'API et Docker Compose.
if [[ -z "${DB_NAME:-}" && -n "${DATABASE_URL:-}" ]]; then
  connection_file="$(mktemp)"
  python3 - "$DATABASE_URL" >"$connection_file" <<'PY'
import shlex
import sys
from urllib.parse import unquote, urlsplit

url = urlsplit(sys.argv[1])
if url.scheme not in {"postgres", "postgresql", "postgresql+psycopg"}:
    raise SystemExit("DATABASE_URL doit désigner PostgreSQL.")
values = {
    "DB_HOST": url.hostname or "localhost",
    "DB_PORT": url.port or 5432,
    "DB_NAME": url.path.lstrip("/"),
    "DB_USER": unquote(url.username or ""),
    "DB_PASSWORD": unquote(url.password or ""),
}
for key, value in values.items():
    print(f"{key}={shlex.quote(str(value))}")
PY
  set -a
  # shellcheck source=/dev/null
  source "$connection_file"
  set +a
fi

: "${DB_HOST:?DB_HOST doit être défini dans backend/.env}"
: "${DB_NAME:?DB_NAME doit être défini dans backend/.env}"
: "${DB_USER:?DB_USER doit être défini dans backend/.env}"
: "${DB_PASSWORD:?DB_PASSWORD doit être défini dans backend/.env}"
DB_PORT="${DB_PORT:-5432}"
BACKUP_DIR="${BACKUP_DIR:-$BACKEND_DIR/backups}"

if ! command -v pg_dump >/dev/null 2>&1; then
  echo "pg_dump est requis pour créer une sauvegarde PostgreSQL." >&2
  exit 1
fi

# Un dump produit par un client plus récent que le serveur peut contenir des
# paramètres que ce serveur ne sait pas restaurer : exiger la même version majeure.
if command -v psql >/dev/null 2>&1; then
  server_version_num="$(PGPASSWORD="$DB_PASSWORD" PGCONNECT_TIMEOUT=10 psql -X -A -t \
    --host "$DB_HOST" --port "$DB_PORT" --username "$DB_USER" --dbname "$DB_NAME" \
    -c "SHOW server_version_num")"
  server_major=$((server_version_num / 10000))
  client_major="$(pg_dump --version | sed -nE 's/^[^0-9]*([0-9]+).*/\1/p')"
  if [[ "$client_major" -ne "$server_major" && "${ALLOW_PG_VERSION_MISMATCH:-}" != "yes" ]]; then
    echo "Version PostgreSQL incompatible : pg_dump $client_major, serveur $server_major." >&2
    echo "Installer un client pg_dump de la même version majeure que le serveur," >&2
    echo "ou forcer avec ALLOW_PG_VERSION_MISMATCH=yes après avoir testé la restauration." >&2
    exit 1
  fi
fi

umask 077
mkdir -p "$BACKUP_DIR"
backup_file="$BACKUP_DIR/boutik-faso-$(date -u +%Y%m%dT%H%M%SZ).dump"
partial_file="$backup_file.partial"

PGPASSWORD="$DB_PASSWORD" PGCONNECT_TIMEOUT=10 pg_dump \
  --host "$DB_HOST" \
  --port "$DB_PORT" \
  --username "$DB_USER" \
  --dbname "$DB_NAME" \
  --format=custom \
  --no-owner \
  --no-privileges \
  --file "$partial_file"

test -s "$partial_file"
mv -- "$partial_file" "$backup_file"
chmod 600 "$backup_file"

echo "Sauvegarde créée : $backup_file"
