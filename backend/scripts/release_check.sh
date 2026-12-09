#!/usr/bin/env bash
# Contrôles automatisables avant une mise en préproduction ou en production.
set -euo pipefail

BACKEND_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$BACKEND_DIR"
PYTHON="${PYTHON:-$BACKEND_DIR/.venv/bin/python}"
if [[ ! -x "$PYTHON" ]]; then
  PYTHON=python3
fi

echo "== Syntaxe des scripts =="
for script in scripts/*.sh; do
  bash -n "$script"
done
echo "OK"

echo "== Compilation Python =="
"$PYTHON" -m compileall -q app tests scripts/release_smoke.py
echo "OK"

echo "== Tests automatisés =="
"$PYTHON" -m pytest -q tests

echo "== Qualité statique =="
if "$PYTHON" -m ruff --version >/dev/null 2>&1; then
  "$PYTHON" -m ruff check app tests
else
  echo "Ruff absent : installer les dépendances de développement avec"
  echo "  $PYTHON -m pip install -e '.[dev]'"
fi

echo "== Configuration Docker Compose =="
if command -v docker >/dev/null 2>&1 && docker compose version >/dev/null 2>&1; then
  if [[ -f .env ]]; then
    docker compose config --quiet
    echo "OK"
  else
    echo "Ignoré : backend/.env absent (copier .env.example pour un contrôle local)."
  fi
else
  echo "Ignoré : Docker Compose non disponible."
fi

echo "== Fichiers d'exploitation =="
required=(
  ".env.preproduction.example"
  "ops/nginx/boutik-faso.conf.example"
  "ops/systemd/boutik-faso-alert.service.example"
  "ops/systemd/boutik-faso-backup.service.example"
  "ops/systemd/boutik-faso-backup.timer.example"
  "ops/systemd/boutik-faso-health.service.example"
  "ops/systemd/boutik-faso-health.timer.example"
  "scripts/backup_postgres.sh"
  "scripts/check_health.sh"
  "scripts/release_smoke.py"
  "scripts/verify_backup_restore.sh"
  "scripts/verify_migrations.sh"
)
for path in "${required[@]}"; do
  [[ -f "$path" ]] || { echo "Fichier manquant : $path" >&2; exit 1; }
done
echo "OK"

cat <<'EOF'

Contrôles automatiques terminés.
Restent, sur les environnements cibles, les vérifications manuelles décrites
dans ops/RELEASE.md : base de préproduction/production, TLS, pilote,
migration et restauration sur bases jetables, supervision et retour arrière.
EOF
