#!/usr/bin/env bash

set -Eeuo pipefail

ROOT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
FRONTEND_DIR="$ROOT_DIR"
echo "Démarrage de l’application Flutter (sans backend)..."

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
  flutter run --no-pub "${device_args[@]}" "$@"
)
