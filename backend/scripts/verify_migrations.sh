#!/usr/bin/env bash
set -euo pipefail

: "${MIGRATION_TEST_DATABASE_URL:?Définir l'URL d'une base de migration précréée et jetable}"
BACKEND_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
ENV_FILE="${ENV_FILE:-$BACKEND_DIR/.env}"
if [[ -f "$ENV_FILE" ]]; then
  set -a
  # shellcheck source=/dev/null
  source "$ENV_FILE"
  set +a
fi
[[ "${CONFIRM_DISPOSABLE_MIGRATION_DB:-}" == "yes" ]] || {
  echo "Confirmer la base jetable avec CONFIRM_DISPOSABLE_MIGRATION_DB=yes." >&2
  exit 1
}
PYTHON="${PYTHON:-$BACKEND_DIR/.venv/bin/python}"
if [[ ! -x "$PYTHON" ]]; then
  PYTHON=python3
fi
if [[ -n "${DATABASE_URL:-}" ]] && "$PYTHON" - "$MIGRATION_TEST_DATABASE_URL" "$DATABASE_URL" <<'PY'
import sys
from urllib.parse import unquote, urlsplit

def target(value):
    parsed = urlsplit(value)
    return (parsed.hostname, parsed.port or 5432, unquote(parsed.path.lstrip("/")))

raise SystemExit(0 if target(sys.argv[1]) == target(sys.argv[2]) else 1)
PY
then
  echo "Refus : l'URL de test est identique à DATABASE_URL." >&2
  exit 1
fi
cd "$BACKEND_DIR"

# Prépare la base jetable : charge le schéma initial si demandé, vérifie qu'il est
# présent, puis retire audit_logs pour rejouer le chemin d'upgrade de l'étape 1.
MIGRATION_TEST_LOAD_SCHEMA="${MIGRATION_TEST_LOAD_SCHEMA:-no}" \
  "$PYTHON" - "$MIGRATION_TEST_DATABASE_URL" "$BACKEND_DIR/sql/schema.sql" <<'PY'
import os
import sys
from pathlib import Path

from sqlalchemy import create_engine, text

database_url, schema_path = sys.argv[1], Path(sys.argv[2])
engine = create_engine(database_url)
with engine.begin() as connection:
    if os.environ.get("MIGRATION_TEST_LOAD_SCHEMA") == "yes":
        if connection.scalar(text("SELECT to_regclass('public.users')")) is not None:
            raise SystemExit(
                "MIGRATION_TEST_LOAD_SCHEMA=yes exige une base jetable vide ; "
                "des tables existent déjà."
            )
        connection.exec_driver_sql(schema_path.read_text(encoding="utf-8"))
    missing = [
        table
        for table in ("users", "merchants")
        if connection.scalar(
            text("SELECT to_regclass(:name)"), {"name": f"public.{table}"}
        )
        is None
    ]
    if missing:
        raise SystemExit(
            "Base de test non initialisée (tables absentes : "
            + ", ".join(missing)
            + "). Utiliser MIGRATION_TEST_LOAD_SCHEMA=yes sur une base vide "
            "ou charger sql/schema.sql manuellement."
        )
    connection.execute(text("DROP TABLE IF EXISTS audit_logs CASCADE"))
print("Base jetable prête : schéma initial chargé et audit_logs retiré.")
PY

export DATABASE_URL="$MIGRATION_TEST_DATABASE_URL"
"$PYTHON" -m alembic upgrade head
"$PYTHON" -m alembic check
echo "Migrations appliquées et modèles synchronisés sur la base jetable préexistante."
