# Elige con qué SDK se compila. Se carga con `source` desde build-app.sh y test.sh.
#
# En el SDK de macOS 27, `@State` es una macro, y la pieza que la entiende solo viene con Xcode: con las Command
# Line Tools solas no compila ninguna vista que la use. Traen también el SDK de macOS 26, donde no es una macro,
# así que se usa ese. Detalle: docs/TECHNICAL_RESEARCH.md, sección 15.
# Escribe en inglés: lo ve quien instala la app.
if [ -z "${SDKROOT:-}" ] && [ "$(xcrun --sdk macosx --show-sdk-version | cut -d. -f1)" -ge 27 ]; then
    TOOLS="$(xcode-select -p)"
    PLUGIN="usr/lib/swift/host/plugins/libSwiftUIMacros.dylib"
    if [ ! -e "$TOOLS/$PLUGIN" ] && [ ! -e "$TOOLS/Platforms/MacOSX.platform/Developer/$PLUGIN" ]; then
        for SDK in "$TOOLS"/SDKs/MacOSX26*.sdk; do
            # A veces queda la carpeta de un SDK borrado a medias: solo vale uno completo.
            if [ -e "$SDK/SDKSettings.json" ]; then export SDKROOT="$SDK"; fi
        done
        if [ -z "${SDKROOT:-}" ]; then
            echo "Apple's Command Line Tools can't build this app on their own. Install Xcode, then run this and try again:
    sudo xcode-select --switch /Applications/Xcode.app" >&2
            exit 1
        fi
        echo "Building with $SDKROOT"
    fi
fi
