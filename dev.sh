#!/usr/bin/env bash

set -Eeuo pipefail

ROOT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
FRONTEND_DIR="$ROOT_DIR"

# Par défaut, l’application parle au serveur local. « --local » garde le mode
# démonstration ; « --api=http://192.168.1.10:8000 » vise une autre adresse,
# par exemple depuis un vrai téléphone.
local_only=false
api=""
arguments=()
for argument in "$@"; do
  case "$argument" in
    --local) local_only=true ;;
    --api=*) api="${argument#*=}" ;;
    *) arguments+=("$argument") ;;
  esac
done
set -- "${arguments[@]}"
defines=(--dart-define=LOCAL_ONLY_MODE="$local_only")
if [[ -f "$ROOT_DIR/.env" ]]; then
  defines+=(--dart-define-from-file="$ROOT_DIR/.env") # Google et Facebook
fi
if [[ -n "$api" ]]; then
  defines+=(--dart-define=API_BASE_URL="$api")
fi

if [[ "$local_only" == true ]]; then
  echo "Démarrage de l’application Flutter (démonstration, sans serveur)..."
else
  echo "Démarrage de l’application Flutter (serveur ${api:-local, port 8000})..."
  if ! curl -fs --max-time 3 "${api:-http://127.0.0.1:8000}/api/health/" >/dev/null; then
    echo "Attention : le serveur ne répond pas. Dans le projet boutikfaso_serv :"
    echo "  docker compose up -d db && source .venv/bin/activate && python manage.py runserver"
  fi
fi

echo "Vérification des dépendances Flutter..."
(
  cd "$FRONTEND_DIR"
  PACKAGE_CONFIG="$FRONTEND_DIR/.dart_tool/package_config.json"
  if [[ ! -f "$PACKAGE_CONFIG" ]] ||
    [[ "$FRONTEND_DIR/pubspec.yaml" -nt "$PACKAGE_CONFIG" ]] ||
    [[ "$FRONTEND_DIR/pubspec.lock" -nt "$PACKAGE_CONFIG" ]]; then
    echo "Mise à jour des dépendances (mode hors connexion en priorité)..."
    flutter pub get --offline || flutter pub get
  else
    echo "Dépendances déjà à jour, aucune installation nécessaire."
  fi
  # pub ne réécrit pas package_config.json quand la résolution est identique ;
  # sans ce touch, Flutter le croit périmé et relance pub get à chaque lancement.
  touch "$PACKAGE_CONFIG"

  # Flutter refuse de démarrer quand plusieurs périphériques sont connectés et
  # qu'aucun n'est précisé. On retient le bureau de l'hôte par défaut (ou Chrome
  # en dernier recours) ; un « -d <id> » explicite reste prioritaire.
  device=""
  explicit_device=false
  for ((index = 1; index <= $#; index++)); do
    argument="${!index}"
    case "$argument" in
      -d | --device-id)
        explicit_device=true
        next_index=$((index + 1))
        device="${!next_index:-}"
        ;;
      -d=* | --device-id=*)
        explicit_device=true
        device="${argument#*=}"
        ;;
    esac
  done

  device_args=()
  if [[ "$explicit_device" == false ]]; then
    available_devices="$(
      flutter devices --machine 2>/dev/null |
        grep -o '"id" *: *"[^"]*"' |
        sed -E 's/.*"([^"]*)"$/\1/' || true
    )"
    if [[ "$(printf '%s\n' "$available_devices" | grep -c .)" -gt 1 ]]; then
      for candidate in linux macos windows chrome; do
        if printf '%s\n' "$available_devices" | grep -qx "$candidate"; then
          device="$candidate"
          device_args=(-d "$device")
          echo "Plusieurs périphériques détectés : lancement sur « $device » (forcez avec -d <id>)."
          break
        fi
      done
    fi
  fi

  if [[ "$device" == "linux" ]]; then
    export GDK_BACKEND=x11
  fi
  flutter run --no-pub "${defines[@]}" "${device_args[@]}" "$@"
)
