#!/bin/bash
# Recompila, cierra la app si está abierta y abre la nueva sin quitar el foco.
# Uso: scripts/run.sh [debug|release]
set -euo pipefail
cd "$(dirname "$0")/.."

# Primero compila: si falla, la app que está abierta sigue funcionando.
scripts/build-app.sh "$@"

# Cierra cualquier copia, también las de otra carpeta: solo hay un notch.
pkill -x ProjectIsland || true
for _ in {1..50}; do pgrep -x ProjectIsland >/dev/null || break; sleep 0.1; done
if pgrep -x ProjectIsland >/dev/null; then echo "La app anterior no se cierra" >&2; exit 1; fi

open -g build/ProjectIsland.app
sleep 1
pgrep -x ProjectIsland >/dev/null || { echo "La app se ha cerrado al arrancar" >&2; exit 1; }
echo "En marcha"
