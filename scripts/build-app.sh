#!/bin/bash
# Compila, monta y firma build/PetNotch.app.
# Uso: scripts/build-app.sh [debug|release|measure]   (por defecto, debug)
#
# `measure` es release con las opciones de DebugOptions.swift: sirve para medir el consumo
# de un estado concreto sin tener que provocarlo a mano.
set -euo pipefail
cd "$(dirname "$0")/.."

CONFIG="${1:-debug}"
APP="build/PetNotch.app"

case "$CONFIG" in
    debug | release) OPTIONS=(-c "$CONFIG") ;;
    # En su propia carpeta, para que release no herede la compilación.
    measure) OPTIONS=(-c release -Xswiftc -DMEASURE --scratch-path .build/measure) ;;
    *) echo "Configuración desconocida: $CONFIG" >&2; exit 1 ;;
esac

source scripts/sdk.sh
swift build "${OPTIONS[@]}" --product ProjectIsland
BIN="$(swift build "${OPTIONS[@]}" --show-bin-path)"

# Se rehace entero: macOS cierra al abrirlo un ejecutable firmado que se sobrescribe.
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN/ProjectIsland" "$APP/Contents/MacOS/"
cp Resources/Info.plist "$APP/Contents/"
rsync -a --exclude Info.plist --exclude .DS_Store Resources/ "$APP/Contents/Resources/"

# Firma local (ad hoc), declarando que la app puede pedir permiso para controlar la música y para usar el
# micrófono. En debug añade el de depuración, que pone SwiftPM y aquí se sustituye.
ENTITLEMENTS="$(mktemp -t petnotch-entitlements)"
trap 'rm -f "$ENTITLEMENTS"' EXIT
cp scripts/PetNotch.entitlements "$ENTITLEMENTS"
[ "$CONFIG" != debug ] || plutil -insert 'com\.apple\.security\.get-task-allow' -bool true "$ENTITLEMENTS"
codesign --force --sign - --options runtime --entitlements "$ENTITLEMENTS" "$APP"
codesign --verify --strict "$APP"
echo "Lista: $PWD/$APP ($CONFIG)"
