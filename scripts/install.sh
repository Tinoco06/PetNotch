#!/bin/bash
# Compila la app en este Mac y la deja en Aplicaciones.
#
# Compilada aquí no lleva la marca de "descargada de internet", así que macOS la abre sin avisos y no
# hace falta una cuenta de desarrollador de Apple. Escribe en inglés: es lo que ve quien la instala.
#
# Uso: scripts/install.sh [carpeta]   (por defecto, /Applications)
set -euo pipefail
cd "$(dirname "$0")/.."

ID="com.yojoalabs.projectisland"
FOLDER="${1:-/Applications}"
APP="$FOLDER/PetNotch.app"

fail() { echo "PetNotch was not installed: $1" >&2; exit 1; }

# Antes de compilar: que nadie espere para nada.
[ "$(uname -m)" = arm64 ] || fail "it needs a Mac with Apple silicon."
[ "$(sw_vers -productVersion | cut -d. -f1)" -ge 26 ] || fail "it needs macOS 26 or later."
xcode-select -p >/dev/null 2>&1 || fail "it needs Apple's Command Line Tools. Run this, then try again:
    xcode-select --install"
VERSION="$(swift --version 2>&1)" || fail "Apple's developer tools don't work on this Mac:
$VERSION"
# Las de un macOS anterior pueden seguir ahí después de actualizarlo, y no sirven. La versión más vieja con la que
# se ha comprobado que compila es la de Xcode 26.2, que vale para cualquier macOS 26.
SWIFT="$(sed -n 's/.*Swift version \([0-9.]*\).*/\1/p' <<<"$VERSION")"
[ "$(printf '%s\n' 6.2.3 "$SWIFT" | sort -V | head -1)" = 6.2.3 ] || fail "Apple's developer tools on this Mac are too old. Update Xcode or
the Command Line Tools in System Settings > General > Software Update, then try again. If nothing shows up there:
    sudo rm -rf /Library/Developer/CommandLineTools && xcode-select --install"
[ -d "$FOLDER" ] && [ -w "$FOLDER" ] || fail "this user can't write to $FOLDER. To install it just for you:
    mkdir -p ~/Applications && ./scripts/install.sh ~/Applications"
if [ -e "$APP" ] && [ "$(defaults read "$APP/Contents/Info" CFBundleIdentifier 2>/dev/null)" != "$ID" ]; then
    fail "there is something else at $APP. Move it and try again."
fi

echo "Building PetNotch. The first time takes from one to three minutes, and nothing shows up until it's done."
LOG="$(mktemp -t petnotch-install)"
if ! ./scripts/build-app.sh release >"$LOG" 2>&1; then
    tail -20 "$LOG" >&2
    fail "it could not be built. The full log is at $LOG
If you can't tell why, send us the lines above: https://github.com/Tinoco06/PetNotch/issues"
fi
rm -f "$LOG"

# Se copia al lado y se cambia al final: si algo falla, la que hubiera sigue ahí.
NEW="$FOLDER/.PetNotch-new-$$.app"
trap 'rm -rf "$NEW"' EXIT
ditto build/PetNotch.app "$NEW"
codesign --verify --strict "$NEW" || fail "the copy is damaged."

pkill -x ProjectIsland || true
for _ in {1..50}; do pgrep -x ProjectIsland >/dev/null || break; sleep 0.1; done
rm -rf "$APP"
mv "$NEW" "$APP"
# Una sola copia: con dos, Spotlight enseñaría las dos.
rm -rf build/PetNotch.app
open "$APP"

echo "Installed in $APP and running. Look for its icon in the menu bar."
# Sin notch no se dibuja nada, y parecería que no funciona.
if [ "$(osascript -l JavaScript -e 'ObjC.import("AppKit"); let found = false
    for (let i = 0; i < $.NSScreen.screens.count; i++) found = found || $.NSScreen.screens.objectAtIndex(i).safeAreaInsets.top > 0
    found')" = false ]; then
    echo "This Mac has no notch, or its lid is closed. PetNotch only shows up beside a notch."
fi
echo "To update it later: git pull && ./scripts/install.sh"
