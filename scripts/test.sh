#!/bin/bash
# Ejecuta las pruebas. Con solo Command Line Tools, `swift test` no encuentra
# Swift Testing si no se le indican las rutas. `-enable-testing` deja probar también
# el código optimizado.
# Uso: scripts/test.sh [opciones de swift test]
#      scripts/test.sh -c release
set -euo pipefail
cd "$(dirname "$0")/.."

source scripts/sdk.sh
DEV="$(xcode-select -p)/Library/Developer"
exec swift test \
    -Xswiftc -enable-testing \
    -Xswiftc -F -Xswiftc "$DEV/Frameworks" \
    -Xlinker -F -Xlinker "$DEV/Frameworks" \
    -Xlinker -rpath -Xlinker "$DEV/Frameworks" \
    -Xlinker -rpath -Xlinker "$DEV/usr/lib" \
    "$@"
