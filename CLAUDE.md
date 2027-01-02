# PetNotch

App nativa de macOS que convierte el notch en una isla dinámica, con una mascota pixel art a elegir: Milo, Coco, Nori, Pipo o Tango. En un Mac sin notch, dibuja uno (D-47). Swift 6, SwiftUI, AppKit y Core Animation.

Identificador: `com.yojoalabs.projectisland`. **PetNotch es el nombre público; en el código, el ejecutable y el identificador sigue siendo ProjectIsland.** No lo cambies: se perderían los ajustes guardados.

**Versión 1.2.0, publicada el 2027-01-01. La usa el usuario a diario, instalada en Aplicaciones, y prueba él mismo.** F0 a F5 implementadas, y de F6, Ajustes, arranque automático, icono e idiomas. Aparte del plan, el temporizador y los avisos de tareas. En la 1.1.0 se acercó a la versión de Windows: U1 a U4 (pomodoro, recordatorios, calendario, atajos y música), y aparte U5, grabar la pantalla. Hechas el 2026-12-24 y sin validar (`docs/INTEGRATION_PLAN.md`). **Lo último, en la 1.2.0, es que funcione en los Mac sin notch y se instale en macOS 27.** Casi toda la validación manual está pendiente (`docs/VALIDATION.md`). No sigas con F6 hasta que el usuario valide lo anterior o lo pida.

`windows/` es la versión de Windows, en C#. La mantiene Angelfmoncada y tiene su propio `CLAUDE.md`: no toques sus archivos sin que el usuario lo pida.

Es de código abierto (MIT). No escribas datos personales en ningún archivo del repositorio.

## Documentos

Lee solo el que necesites:

- `docs/IMPLEMENTATION_PLAN.md`: qué toca ahora y criterios de cada fase
- `docs/INTEGRATION_PLAN.md`: qué comparten Mac y Windows, y las fases U1 a U5
- `docs/LANDING_PLAN.md`: la web, [petnotch.site](https://petnotch.site). Va en otro repositorio, `../petnotch-web` ([en GitHub](https://github.com/Tinoco06/petnotch-web))
- `docs/VALIDATION.md`: pruebas manuales, instrucciones y resultados
- `docs/ARCHITECTURE.md`: targets, contratos y decisiones (D-xx)
- `docs/REQUIREMENTS.md`: requisitos y presupuestos (PERF-xx)
- `docs/TECHNICAL_RESEARCH.md`: qué permite macOS, con evidencia, y spikes (S1–S7)
- `docs/LIVING_PETS.md`: Milo
- `docs/UI_DESIGN_GUIDELINES.md`: medidas, color y movimiento
- `docs/PROJECT_VISION.md`: alcance y límites
- `docs/CHANGELOG.md`: qué cambió en cada fase, con sus pruebas y resultados

## Entorno

- MacBook Air 15" M5, macOS 26.6, Swift 6.3.3, SDK 26.5. **Sin Xcode**, solo Command Line Tools.
- No disponibles: `xcodebuild`, `#Preview`, XCTest, `.xcassets`, `.sks`, shaders Metal, Instruments.
- El código usa solo APIs del SDK 26. No des por hecho nada de macOS 27.

## Comandos

```bash
./scripts/build-app.sh [debug|release|measure]  # compila, monta y firma build/PetNotch.app
./scripts/install.sh [carpeta]                  # para quien la instala: release en Aplicaciones
./scripts/run.sh [configuración] [opciones]     # lo anterior, cierra la app abierta y abre la nueva
./scripts/test.sh [-c release]                  # Swift Testing con las rutas de CLT
./scripts/diagnose.swift                        # posición, clics y foco de la app abierta
./scripts/diagnose.swift --consumo 60 milo      # frente a su presupuesto: isla, milo o dormido
./scripts/make-sprites.swift Coco               # Art/Coco/*.txt → Resources/Pets/Coco/*.png
./scripts/make-previews.swift                   # animaciones del README, tras cambiar un sprite
README_IMAGES=1 ./scripts/test.sh --filter readmeImages   # imágenes del README, con las vistas de la app
./scripts/make-icon.swift                       # icono de la app, sale del sprite de Milo

# Ver o medir un estado sin provocarlo a mano (App/DebugOptions.swift)
./scripts/run.sh debug -NotchGuides YES         # guías de alineación con el notch
./scripts/run.sh debug -Demo recorrido          # también compacto, vistazo, abierta, ciclo, temporizador, tareas, cargador, musica, atajo y grabacion
./scripts/run.sh debug -PetState walk           # también idle, play, react y sleep
./scripts/run.sh debug -pet.enabled NO          # sin Milo, sin cambiar el ajuste guardado
./scripts/run.sh debug -pet.id pipo             # otra mascota; también -fullscreen.visible YES
./scripts/run.sh debug -AppleLanguages '(es)'   # en español, aunque el Mac esté en inglés

# Mandar un aviso de tarea a la app abierta: done, failed o waiting
build/PetNotch.app/Contents/MacOS/ProjectIsland notify done "Compilación"

# Registro de la app en directo
/usr/bin/log stream --predicate 'subsystem == "com.yojoalabs.projectisland"'
```

Sin argumento compilan en `debug`. El consumo se mide en `release`, o en `measure`: es release con las opciones de arriba.

Escribe `/usr/bin/log`, no `log`: en zsh es otro comando.

`swift test` a secas falla con `no such module 'Testing'`. Las opciones necesarias están en la sección 14 de la investigación.

## Reglas que no son evidentes

Cada una evita un fallo comprobado en este equipo:

1. **No asignes nunca `ignoresMouseEvents`**, ni siquiera a `false`. Hace que toda la ventana capture clics.
2. **No uses `Bundle.module`.** Funciona aquí y falla en otros Mac. Usa `Bundle.main`.
3. **No tomes el hueco que da macOS como el notch exacto, ni pidas posiciones con decimales.** El hueco es más ancho por un lado y AppKit recorta las ventanas a puntos enteros. Usa `NotchGeometry`, que mide desde el centro de la pantalla.
4. **No escribas medidas del notch como constantes.** Cambian con la resolución.
5. **No uses `TimelineView`.** Con `.animation` despierta la CPU 96 veces por segundo aunque limites los fps, y con instantes propios, 20. Para animar, Core Animation; para un texto que cambia, espera hasta el siguiente cambio, como `TimerText`.
6. **No pongas una `SKView` a tamaño de ventana.** Bloquea los clics de toda su superficie.
7. **Mide el consumo con `NSApplication.run()` activo.** Sin él, SwiftUI da cifras falsas de más del 100 %.
8. Los paneles usan nivel `.statusBar + 1` como máximo y no activan la app.
9. **No uses `.onHover`.** En una ventana en parte transparente no se entera de que el cursor ha salido. Usa `PointerTracker`.
10. **No leas la barra de menús a menudo.** `MenuBarGap.measure` cuesta unos 10 ms: era lo más caro de Milo.
11. **No animes a Milo tras el notch.** Nadie lo ve y macOS redibuja igual. Para cambiar de lado se esconde y sale por el otro.
12. **No te fíes de un solo aviso al cambiar de escritorio.** `occlusionState` cambia al empezar el gesto e `isOnActiveSpace` al terminar, unos 0,4 s después. Al volver, al revés.
13. **La isla no toma el teclado por su cuenta.** Solo tras un clic o un atajo del usuario, con `Keyboard`, y lo devuelve al terminar. En las pruebas usa uno falso: el de verdad se lo quitaría a quien esté escribiendo.
14. **Cuenta los cambios de dibujo por segundo.** Cada uno suma medio punto de CPU en WindowServer, aunque la app marque cero y aunque el valor se repita. Un bucle a 30 fps no sale gratis por ser de Core Animation.
15. **No llames a `swift` en un script sin cargar antes `scripts/sdk.sh`.** En macOS 27, sin Xcode, falta la pieza que entiende `@State`, y hay que compilar con el SDK de macOS 26.

## Arquitectura en breve

- `IslandCore` y `PetCore` son lógica pura: no importan AppKit ni SwiftUI.
- Solo `ScreenMonitor` lee `NSScreen`.
- Las decisiones y los plazos salen de `IslandState` y `PetStateMachine`. La parte de AppKit dibuja y pone un único aviso (`Alarm`): nada de bucles ni sondeo.
- Una función nueva es una carpeta en `Modules/` y una línea en `ModuleRegistry`. Si necesitas tocar el núcleo, detente y explícalo.
- Los módulos no se importan entre sí. Lo que comparten está en `Clock/`, `UI/` o `ModuleContext`.
- La isla y la mascota son ventanas independientes.

## Límites

- APIs privadas: solo en F9, aisladas, opcionales y desactivadas por defecto. Pregunta antes.
- Ningún permiso de privacidad, salvo dos que solo se piden al usarlos: el de los botones de la música y el del micrófono, para la voz de las grabaciones. Para cualquier otro, pregunta antes.
- **Para grabar la pantalla, solo el selector de macOS** (`SCContentSharingPicker`). `SCShareableContent.current` pide el permiso de verlo todo.
- Sin Electron, vistas web, red ni telemetría.
- Sin dependencias externas sin aprobación.
- **No copies código de `boring.notch`: es GPL-3.0.** DynamicNotchKit, NotchDrop y volumeHUD son MIT, con atribución.

## Forma de trabajar

- Una fase cada vez. No adelantes trabajo de otras.
- Si la fase tiene un spike, hazlo primero y anota el resultado en la investigación.
- La lógica de `*Core` lleva pruebas en el mismo cambio.
- No puedes ver la pantalla. Lo visual se anota en `docs/VALIDATION.md` como pendiente, con pasos concretos, y solo el usuario lo da por bueno.
- Sí puedes comprobar mucho antes de pedírselo: `Raster` y `Compositor` dibujan en memoria, y `press` entrega clics a una ventana de prueba (`Tests/ProjectIslandTests`).
- Un presupuesto PERF superado bloquea la fase.
- Si la realidad contradice un documento, corrige el documento en el mismo cambio.
- El arte de las mascotas es provisional en F4 y F5. No encargues ni generes el definitivo hasta que el usuario valide en su pantalla nitidez, escala, animaciones y comportamiento.

## Estilo

- Código y nombres en inglés; documentación en español. El README, en inglés.
- Los textos de interfaz se escriben en inglés en el código, con `String(localized:)` o `Text("…")`, y se traducen en `Resources/es.lproj/Localizable.strings`. Una prueba falla si falta alguno.
- Modo de lenguaje Swift 6. Justifica con un comentario cualquier `@unchecked Sendable` o `nonisolated(unsafe)`.
- Sin `try!` ni desempaquetado forzado fuera de pruebas.
- Registro con `os.Logger`, sin datos personales.
