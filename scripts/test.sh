#!/bin/bash
# Ejecuta las pruebas. Con solo Command Line Tools, `swift test` no encuentra
# Swift Testing si no se le indican las rutas.
# Uso: scripts/test.sh [opciones de swift test]
set -euo pipefail
cd "$(dirname "$0")/.."

DEV="$(xcode-select -p)/Library/Developer"
exec swift test \
    -Xswiftc -F -Xswiftc "$DEV/Frameworks" \
    -Xlinker -F -Xlinker "$DEV/Frameworks" \
    -Xlinker -rpath -Xlinker "$DEV/Frameworks" \
    -Xlinker -rpath -Xlinker "$DEV/usr/lib" \
    "$@"
