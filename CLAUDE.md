# Project Island

App nativa de macOS que convierte el notch en una isla dinámica, con Milo, una mascota pixel art. Swift 6, SwiftUI, AppKit y Core Animation.

Identificador: `com.yojoalabs.projectisland`.

**Estado: F0 implementada, con validación manual pendiente (V0.1 a V0.3).** Siguiente paso: F1 de `docs/IMPLEMENTATION_PLAN.md`.

## Documentos

Lee solo el que necesites:

- `docs/IMPLEMENTATION_PLAN.md`: qué toca ahora y criterios de cada fase
- `docs/VALIDATION.md`: pruebas manuales, instrucciones y resultados
- `docs/ARCHITECTURE.md`: targets, contratos y decisiones (D-xx)
- `docs/REQUIREMENTS.md`: requisitos y presupuestos (PERF-xx)
- `docs/TECHNICAL_RESEARCH.md`: qué permite macOS, con evidencia, y spikes (S1–S7)
- `docs/LIVING_PETS.md`: Milo
- `docs/UI_DESIGN_GUIDELINES.md`: medidas, color y movimiento
- `docs/PROJECT_VISION.md`: alcance y límites

## Entorno

- MacBook Air 15" M5, macOS 26.6, Swift 6.3.3, SDK 26.5. **Sin Xcode**, solo Command Line Tools.
- No disponibles: `xcodebuild`, `#Preview`, XCTest, `.xcassets`, `.sks`, shaders Metal, Instruments.
- El código usa solo APIs del SDK 26. No des por hecho nada de macOS 27.

## Comandos

```bash
./scripts/build-app.sh [debug|release]   # compila, monta y firma build/ProjectIsland.app
./scripts/run.sh [debug|release]         # lo anterior, cierra la app abierta y abre la nueva
./scripts/test.sh                        # Swift Testing con las rutas de CLT

# Registro de la app en directo
/usr/bin/log stream --predicate 'subsystem == "com.yojoalabs.projectisland"'
```

Sin argumento compilan en `debug`. El consumo se mide en `release`.

Escribe `/usr/bin/log`, no `log`: en zsh es otro comando.

`swift test` a secas falla con `no such module 'Testing'`. Las opciones necesarias están en la sección 14 de la investigación.

## Reglas que no son evidentes

Cada una evita un fallo comprobado en este equipo:

1. **No asignes nunca `ignoresMouseEvents`**, ni siquiera a `false`. Hace que toda la ventana capture clics.
2. **No uses `Bundle.module`.** Funciona aquí y falla en otros Mac. Usa `Bundle.main`.
3. **No centres con `frame.midX`.** El notch está desplazado medio punto. Usa `NotchGeometry`.
4. **No escribas medidas del notch como constantes.** Cambian con la resolución.
5. **No uses `TimelineView(.animation)` en bucles.** Despierta la CPU 96 veces por segundo aunque limites los fps. Usa Core Animation.
6. **No pongas una `SKView` a tamaño de ventana.** Bloquea los clics de toda su superficie.
7. **Mide el consumo con `NSApplication.run()` activo.** Sin él, SwiftUI da cifras falsas de más del 100 %.
8. Los paneles usan nivel `.statusBar + 1` como máximo y no activan la app.

## Arquitectura en breve

- `IslandCore` y `PetCore` son lógica pura: no importan AppKit ni SwiftUI.
- Solo `ScreenMonitor` lee `NSScreen`.
- Una función nueva es una carpeta en `Modules/` y una línea en `ModuleRegistry`. Si necesitas tocar el núcleo, detente y explícalo.
- Los módulos no se importan entre sí.
- La isla y la mascota son ventanas independientes.

## Límites

- APIs privadas: solo en F9, aisladas, opcionales y desactivadas por defecto. Pregunta antes.
- El MVP no pide ningún permiso de privacidad. Si algo lo necesita, no es del MVP.
- Sin Electron, vistas web, red ni telemetría.
- Sin dependencias externas sin aprobación.
- **No copies código de `boring.notch`: es GPL-3.0.** DynamicNotchKit, NotchDrop y volumeHUD son MIT, con atribución.

## Forma de trabajar

- Una fase cada vez. No adelantes trabajo de otras.
- Si la fase tiene un spike, hazlo primero y anota el resultado en la investigación.
- La lógica de `*Core` lleva pruebas en el mismo cambio.
- No puedes ver la pantalla. Lo visual se anota en `docs/VALIDATION.md` como pendiente, con pasos concretos, y solo el usuario lo da por bueno.
- Un presupuesto PERF superado bloquea la fase.
- Si la realidad contradice un documento, corrige el documento en el mismo cambio.
- El arte de Milo es provisional en F4 y F5. No encargues ni generes el definitivo hasta que el usuario valide en su pantalla nitidez, escala, animaciones y comportamiento.

## Estilo

- Código y nombres en inglés; documentación y textos de interfaz en español.
- Modo de lenguaje Swift 6. Justifica con un comentario cualquier `@unchecked Sendable` o `nonisolated(unsafe)`.
- Sin `try!` ni desempaquetado forzado fuera de pruebas.
- Registro con `os.Logger`, sin datos personales.
