# Arquitectura

## Vista general

```
                    ProjectIslandApp (arranque y composición)
                                   │
              ┌────────────────────┼────────────────────┐
              ▼                    ▼                    ▼
        ScreenMonitor         ModuleRegistry       SettingsStore
     (geometría del notch)     (ciclo de vida)     (UserDefaults)
              │                    │
      ┌───────┴───────┐            │ actividades
      ▼               ▼            ▼
  PetPanel        IslandPanel ◄─ ActivityArbiter
  PetEngine       IslandView     (decide qué se muestra)
```

La isla y la mascota usan **ventanas independientes** y no se conocen. Comparten solo la geometría y un flujo de eventos.

## Paquete SwiftPM

Tres targets. Separar más ahora sería sobreingeniería: se extrae un target cuando duela, no antes.

| Target | Contenido | Depende de |
|---|---|---|
| `IslandCore` | Geometría, estados y arbitraje. Lógica pura | Foundation |
| `PetCore` | FSM, personalidad, zona y manifiesto. Lógica pura | Foundation |
| `ProjectIsland` | Ejecutable: ventanas, vistas, módulos, render y ajustes | Los dos anteriores |

Los targets `*Core` no importan AppKit ni SwiftUI. Así se prueban sin pantalla y en milisegundos.

```
project_island/
├── CLAUDE.md
├── Package.swift
├── docs/
├── scripts/            build-app.sh, test.sh, run.sh
├── build/              ProjectIsland.app (generado, fuera de git)
├── Resources/          Info.plist, entitlements, icono, Pets/Milo/
├── Sources/
│   ├── IslandCore/     NotchGeometry, IslandState, Activity, ActivityArbiter
│   ├── PetCore/        PetStateMachine, PetPersonality, PetZone, PetManifest
│   └── ProjectIsland/
│       ├── App/        arranque, AppDelegate, icono de menú
│       ├── Shell/      IslandPanel, ScreenMonitor, MenuBarGap, ModuleAPI, ModuleRegistry
│       ├── UI/         IslandView, tokens de diseño
│       ├── Modules/    Volume/, Battery/, (Media/, Shelf/)
│       ├── Pets/       PetPanel, PetEngine, CALayerPetRenderer, PetInteractionManager, PetAssetManager
│       └── Settings/
└── Tests/              IslandCoreTests, PetCoreTests
```

## Geometría

`ScreenMonitor` es el único que lee `NSScreen`. Convierte lo leído en `ScreenMetrics` (valores simples) y `IslandCore` calcula `NotchGeometry`. Nadie más hace cuentas con la pantalla.

```swift
public struct ScreenMetrics: Sendable, Equatable {
    public var frame: CGRect
    public var backingScale: CGFloat
    public var topInset: CGFloat
    public var leftAuxWidth: CGFloat?
    public var rightAuxWidth: CGFloat?
    public var menuBarHeight: CGFloat
}

public struct NotchGeometry: Sendable, Equatable {
    public let notch: CGRect          // coordenadas globales
    public let backingScale: CGFloat
    public init?(_ metrics: ScreenMetrics)   // nil = sin notch
}
```

Caso de prueba obligatorio: el equipo real, 1710×1107 con áreas de 763 y 762 pt → notch de x=763, ancho=185 y alto=33.

## Estados de la isla

```
hidden ◄──► idle ──actividad──► compact
              │                    │
            hover                hover
              ▼                    ▼
             peek ──────clic──► expanded
```

| Estado | Tamaño | Entra | Sale |
|---|---|---|---|
| `hidden` | — | Sin notch, pantalla completa | Vuelve el notch |
| `idle` | Igual al notch | Sin actividad | Actividad o hover |
| `compact` | Notch + alas | Hay actividad | Caduca o termina |
| `peek` | Algo mayor | Hover ≥ 250 ms | Cursor fuera 300 ms |
| `expanded` | Panel completo | Clic o arrastre | Clic fuera, Escape o cursor fuera |

"Clic fuera" y Escape dependen de si el panel puede recibirlos (spike S4). Cursor fuera funciona siempre.

## Actividades y arbitraje

Los módulos no dibujan cuando quieren. Publican una `Activity` y el árbitro decide.

| Prioridad | Ejemplo | Duración |
|---|---|---|
| `critical` | Batería al 10 % | 4 s |
| `transient` | Cambio de volumen | 1,5 s, se renueva con cada cambio |
| `ongoing` | Música sonando | Mientras dure |

1. Gana la mayor prioridad; a igualdad, la más reciente.
2. Al caducar una temporal, vuelve la persistente que hubiera debajo.
3. Con la isla expandida por el usuario, nada cambia el panel; las temporales aparecen dentro.
4. Una misma `Activity.id` se actualiza, no se apila.

`ActivityArbiter` es una función pura del estado, el evento y el reloj. Se prueba con reloj simulado.

## Contrato de módulo

```swift
@MainActor
protocol IslandModule: AnyObject {
    static var descriptor: ModuleDescriptor { get }   // id, nombre, icono, permisos, activo por defecto
    init(context: ModuleContext)                      // publicar actividad, leer ajustes, log
    func start() throws
    func stop()
    func compactView(for activity: Activity) -> AnyView
    func expandedView() -> AnyView?
    func settingsView() -> AnyView?
}
```

**Añadir una función = crear una carpeta en `Modules/` y una línea en la lista de `ModuleRegistry`.** Ni el núcleo ni la ventana cambian.

- Si `start()` lanza un error, el registro desactiva el módulo y lo muestra en Ajustes.
- `stop()` libera observadores, procesos y temporizadores. Un módulo desactivado no existe en memoria.
- Los módulos no se importan entre sí. Se comunican con `SystemEvent`, por ejemplo `playbackChanged(isPlaying:)`, que hará bailar a Milo.
- Todos se compilan con la app. No hay carga dinámica: añadiría riesgos de seguridad y firma sin beneficio.

## Mascota

`PetEngine` coordina las piezas de `PetCore` con el render y la interacción. Detalle en [LIVING_PETS.md](LIVING_PETS.md).

## Concurrencia

- Modo de lenguaje Swift 6. `ProjectIsland` usa `.defaultIsolation(MainActor.self)`; compila con las herramientas actuales.
- Los `*Core` son tipos de valor `Sendable`, sin aislamiento.
- Los callbacks de C (IOKit) se programan en el run loop principal y entran con `MainActor.assumeIsolated`. Los de CoreAudio reciben la cola principal.
- `@unchecked Sendable` y `nonisolated(unsafe)` exigen un comentario que lo justifique.

## Errores y registro

`os.Logger` con el identificador de la app como subsistema y una categoría por módulo. Nunca se registran títulos de canciones ni nombres de archivo. Sin `try!` ni desempaquetado forzado fuera de pruebas.

## Decisiones

| ID | Decisión | Motivo | Alternativa descartada |
|---|---|---|---|
| D-01 | macOS 26+, Apple Silicon, SwiftPM sin Xcode | Es tu entorno y está verificado | Xcode ahora: útil, no necesario |
| D-02 | Ventana de tamaño fijo, contenido animado | Evita sincronizar AppKit y SwiftUI | Animar el marco |
| D-03 | Nunca tocar `ignoresMouseEvents` | Anula el paso de clics | Alternarlo según el cursor |
| **D-04** | **Milo con Core Animation tras `PetRenderer`** | 0,02 % de CPU y 9 MB, frente a 1,5 % y 56 MB de SpriteKit | SpriteKit. Queda como vía futura si hacen falta física, partículas o varios personajes complejos |
| D-05 | Dos ventanas: isla y mascota | Independencia y fallos aislados | Una compartida |
| D-06 | Módulos compilados, no plugins | Sencillez | Carga dinámica |
| D-07 | Convivir con el HUD nativo | Sustituirlo exige Accesibilidad | Interceptar teclas |
| D-08 | Privadas aisladas, opcionales y con salida segura | Pueden romperse sin aviso | Usarlas en el núcleo |
| D-09 | Multimedia por Apple Events primero | Vía oficial | MediaRemote como base |
| D-10 | Fuera de la App Store, sin sandbox, con hardened runtime | Lo exigen las opcionales | Dos variantes de la app |
| D-11 | Identificador `com.yojoalabs.projectisland` | macOS asocia a él los ajustes y los permisos: no debe cambiar | — |
