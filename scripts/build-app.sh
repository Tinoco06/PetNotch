#!/bin/bash
# Compila, monta y firma build/ProjectIsland.app.
# Uso: scripts/build-app.sh [debug|release]   (por defecto, debug)
set -euo pipefail
cd "$(dirname "$0")/.."

CONFIG="${1:-debug}"
APP="build/ProjectIsland.app"

swift build -c "$CONFIG" --product ProjectIsland
BIN="$(swift build -c "$CONFIG" --show-bin-path)"

# Se rehace entero: macOS cierra al abrirlo un ejecutable firmado que se sobrescribe.
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN/ProjectIsland" "$APP/Contents/MacOS/"
cp Resources/Info.plist "$APP/Contents/"
rsync -a --exclude Info.plist --exclude .DS_Store Resources/ "$APP/Contents/Resources/"

# Firma local (ad hoc). En debug conserva el permiso de depuración que añade SwiftPM.
codesign --force --sign - --options runtime --preserve-metadata=entitlements "$APP"
codesign --verify --strict "$APP"
echo "Lista: $PWD/$APP ($CONFIG)"
