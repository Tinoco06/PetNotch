# Arquitectura

## Vista general

```
                AppDelegate (crea las piezas y las conecta)
        ┌───────────────┬───────────┴───┬──────────────────┐
        ▼               ▼               ▼                  ▼
  ScreenMonitor   ModuleRegistry   SettingsStore      StatusMenu
  (notch, reposo) (batería, tiempo) (UserDefaults)   (encender y apagar)
        │               │ actividades
        ├───────────────┼──────────────┐
        ▼               ▼              ▼
     PetHost      IslandController ◄─ IslandState + ActivityArbiter
        │               │              (deciden qué se ve)
     PetEngine      IslandView
   su ventana       su ventana
```

La isla y la mascota usan **ventanas independientes** y no se conocen. Comparten la geometría y un aviso: si la isla está abierta. `AppDelegate` hace de intermediario.

Las dos siguen el mismo patrón. Una máquina de estados pura decide y dice cuándo quiere que la vuelvan a llamar (`deadline`); la parte de AppKit dibuja y pone un único aviso (`Alarm`). No hay bucles ni sondeo.

## Paquete SwiftPM

Tres targets. Separar más ahora sería sobreingeniería: se extrae un target cuando duela, no antes.

| Target | Contenido | Depende de |
|---|---|---|
| `IslandCore` | Geometría, estados y arbitraje. Lógica pura | CoreGraphics, solo por `CGRect` |
| `PetCore` | FSM, personalidad, zona y manifiesto. Lógica pura | Foundation |
| `ProjectIsland` | Ejecutable: ventanas, vistas, módulos, render y ajustes | Los dos anteriores |

Los targets `*Core` no importan AppKit ni SwiftUI. Así se prueban sin pantalla y en milisegundos.

```
PetNotch/
├── CLAUDE.md
├── Package.swift
├── docs/
├── scripts/            build-app.sh, run.sh, test.sh, diagnose.swift, make-sprites.swift, make-previews.swift, make-icon.swift
├── build/              PetNotch.app (generado, fuera de git)
├── Art/                una carpeta por mascota: dibujos editables, en texto
├── Resources/          Info.plist, iconos, es.lproj/ (textos en español), Pets/Milo/ (PNG y manifest.json)
├── Sources/
│   ├── IslandCore/     NotchGeometry, IslandState, IslandLayout, Activity, ActivityArbiter, FocusMode, EdgeRoute
│   ├── PetCore/        PetStateMachine, PetState, PetPersonality, PetZone, PetManifest
│   └── ProjectIsland/
│       ├── App/        AppDelegate, StatusMenu, DebugOptions, Demo
│       ├── Shell/      ScreenMonitor, OverlayPanel, IslandHost, IslandController, PointerTracker, Alarm,
│       │               MenuBarGap, ModuleAPI, ModuleRegistry, EdgeLight, Keyboard, Shortcut, Hotkeys
│       ├── Clock/      Countdown, Stopwatch, ClockText: los relojes que comparten los módulos
│       ├── UI/         IslandView, IslandShape, IslandModel, PanelHeader, DesignTokens
│       ├── Modules/    Tasks/, Music/, Battery/, Timer/, Pomodoro/, Reminders/, Calendar/,
│       │               Recording/ (después, Shelf/)
│       ├── Pets/       PetHost, PetEngine, PetStage, PetAnimator, PetRenderer,
│       │               CALayerPetRenderer, PetInteractionManager, PetAssetManager, PetMenu
│       └── Settings/   SettingsStore, SettingsView, SettingsWindow, ShortcutOptions, PetPicker, FullScreenOption, LoginItem
└── Tests/              IslandCoreTests, PetCoreTests, ProjectIslandTests
```

`ProjectIslandTests` prueba la app entera como si fuera una biblioteca: módulos, ventanas, vistas y mascota.

## Geometría

`ScreenMonitor` es el único que lee `NSScreen`. Convierte lo leído en `ScreenMetrics` (valores simples) y `IslandCore` calcula `NotchGeometry`. Nadie más hace cuentas con la pantalla.

```swift
public struct ScreenMetrics: Sendable, Equatable {
    public var frame: CGRect          // coordenadas globales
    public var topInset: CGFloat
    public var leftAuxWidth: CGFloat?
    public var rightAuxWidth: CGFloat?
    public var scale: CGFloat         // píxeles de render por punto
}

public struct NotchGeometry: Sendable, Equatable {
    public let screen: CGRect
    public let notch: CGRect
    public let scale: CGFloat
    public let isDrawn: Bool                               // no hay notch: lo dibuja la app
    public init?(_ metrics: ScreenMetrics)                 // nil = sin notch
    public static func choose(from: [ScreenMetrics], menuBarHeight: CGFloat) -> NotchGeometry?  // el que haya, o uno dibujado
    public func panelFrame(size: CGSize) -> CGRect         // siempre en puntos enteros
    public func notchFrame(in panel: CGRect) -> CGRect     // el desfase exacto, para dibujar
    public func trailingGap(before: [CGRect]) -> CGFloat   // hueco hasta el primer icono
}
```

Caso de prueba obligatorio: el equipo real, 1710×1107 con áreas de 763 y 762 pt → notch de x=763, ancho=184 y alto=33, centrado en 855.

**El notch se mide desde el centro de la pantalla.** macOS solo da el espacio libre a cada lado, y no siempre es igual. Se toma el lado que menos hueco deja y se repite en el otro. Tomar el hueco tal cual hacía que la isla sobresaliera por la derecha: está en el [diagnóstico](TECHNICAL_RESEARCH.md#por-qué-sobresalía-la-isla).

**La ventana va en puntos enteros y el contenido corrige el resto.** AppKit recorta los decimales de la posición. Si el centro de la pantalla cae en medio punto, la ventana se redondea y `notchFrame(in:)` devuelve la diferencia para dibujar en el sitio exacto. El tratamiento completo está en [coordenadas fraccionarias](TECHNICAL_RESEARCH.md#coordenadas-fraccionarias).

**Si no hay notch, se inventa uno.** `choose` lo pone en la pantalla principal, con las proporciones del de un MacBook Air y el alto de la barra de menús. La isla y la mascota no notan la diferencia, salvo en dos cosas. En reposo la isla lo dibuja entero, y la ventana de la mascota también, para taparla aunque la isla esté apagada. Y las alas van dentro, porque no hay cámara en medio.

`PetStage` parte de esta geometría para saber dónde pisa la mascota y cuánto mide un píxel de su arte.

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
| `hidden` | — | Apagada, a pantalla completa, con la pantalla apagada o la sesión bloqueada | Se vuelve a ver |
| `idle` | 2 pt por dentro del notch, oculta. Con uno dibujado, el notch entero | Sin actividad | Actividad o hover |
| `compact` | Notch + alas. Con uno dibujado van dentro, y no crece | Hay actividad | Caduca o termina |
| `peek` | Algo mayor | Hover ≥ 250 ms | Cursor fuera 300 ms |
| `expanded` | Panel completo | Clic, o VoiceOver. En F8, arrastre | Cursor fuera 300 ms, o VoiceOver |

Escape no cierra la isla: el panel nunca recibe el teclado (spike S4). "Clic fuera" no hace falta: para hacerlo hay que sacar el cursor, y eso ya la cierra.

`IslandState` decide la fase y `IslandLayout` calcula su forma, la zona sensible al cursor y si cabe el ala derecha. El controlador solo traduce eventos y dibuja.

## Actividades y arbitraje

Los módulos no dibujan cuando quieren. Publican una `Activity` y el árbitro decide.

| Prioridad | Ejemplo | Duración |
|---|---|---|
| `critical` | Batería al 10 % | 4 s |
| `critical` | Fin del temporizador o de una fase del pomodoro | 15 s |
| `critical` | Recordatorio | 20 s |
| `transient` | Cargador conectado | 3 s |
| `critical` | Una grabación que ha fallado | 6 s |
| `transient` | Canción nueva | 5 s |
| `transient` | Grabación guardada | 6 s |
| `ongoing` | Temporizador, cronómetro, pomodoro o grabación en marcha | Mientras dure |

1. Gana la mayor prioridad; a igualdad, la más reciente.
2. Al caducar una temporal, vuelve la persistente que hubiera debajo.
3. Con la isla expandida por el usuario, nada cambia el panel; las temporales aparecen dentro.
4. Una misma `Activity.id` se actualiza, no se apila.
5. Con `waitsToBeSeen`, no caduca mientras la isla no se ve: sale entera al volver. La llevan los recordatorios y el fin de los temporizadores. Los avisos de tareas no, porque al volver ya serían viejos.
6. En modo concentración, lo `transient` no se ve. Sigue caducando, así que al salir no aparece de golpe.

`ActivityArbiter` es una función pura del estado, el evento y el reloj. Se prueba con reloj simulado.

## Contrato de módulo

```swift
protocol IslandModule: AnyObject {
    static var descriptor: ModuleDescriptor { get }        // id, nombre, página del panel y filas que ocupa
    init(context: ModuleContext)                           // actividades, y avisar a la mascota
    func start() throws
    func stop()
    func compactView(for activity: Activity) -> CompactView  // solo si publica actividades: alas o una línea
    var glance: AnyView? { get }                           // dato breve para el vistazo, si lo tiene
    var panel: AnyView? { get }                            // su tarjeta en el panel abierto
    var options: AnyView? { get }                          // lo suyo en Ajustes
}
```

**Añadir una función = crear una carpeta en `Modules/` y una línea en la lista de `ModuleRegistry`.** Ni el núcleo ni la ventana cambian.

Los ocho módulos lo cumplen: en `Shell/`, `UI/` e `IslandCore` solo los nombra esa lista.

- Un módulo puede publicar desde el primer momento, dentro de `start()`.
- Si `start()` lanza un error, el registro desactiva el módulo, retira lo que hubiera publicado y el menú de la app explica por qué.
- `stop()` libera observadores, procesos y temporizadores. Un módulo desactivado no existe en memoria.
- Los módulos no se importan entre sí. A la mascota le hablan con `ModuleContext.tellPet`, que solo admite lo que hay en `PetCue`. Qué hace con ello lo decide `PetStateMachine`.
- `ModuleContext` tiene otras salidas: `shine`, la luz por el borde de la pantalla, y `holdFocusMode`, que pide el modo concentración mientras haga falta. Si el usuario lo cambia, manda él: lo decide `FocusMode`. Y `closePanel`, para lo que no debe tener el panel delante.
- Para escribir en su tarjeta, `ModuleContext.keyboard`. Para recordar algo al cerrar la app, `ModuleContext.storage`, que va a `UserDefaults`.
- Todos se compilan con la app. No hay carga dinámica: añadiría riesgos de seguridad y firma sin beneficio.

## Ajustes

`IslandHost`, `ModuleRegistry` y `PetHost` son observables: el menú y la ventana leen de ellos y nunca se contradicen. Apagar la isla retira su ventana y para los módulos. Las pestañas son de AppKit (`NSTabViewController`), como en el resto de macOS, y la ventana se ajusta a cada una. La ventana se crea al abrirla y se suelta al cerrarla; mientras tanto la app sale en el Dock. Es el único momento en que la app toma el foco.

## Mascota

`PetHost` la enciende, la apaga y la esconde. `PetEngine` existe solo mientras está encendida: une las piezas de `PetCore` con el render, el ratón y el sistema. Detalle en [LIVING_PETS.md](LIVING_PETS.md).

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
| D-12 | Notch centrado en la pantalla y margen oculto de 2 pt en reposo | El hueco que da macOS no es el notch exacto: la isla sobresalía 1,7 pt | Usar el hueco tal cual, solo el margen, o medidas fijas por modelo |
| D-13 | Oculta a pantalla completa, con `.fullScreenNone` | Allí la franja del notch es negra y la app manda. S1 lo confirmó | Mostrarla siempre. Es una opción de Ajustes, para la isla y la mascota a la vez |
| D-14 | Hover con `NSTrackingArea` propia | El de SwiftUI no detecta bien la salida en ventanas transparentes | `.onHover` |
| D-15 | Los plazos salen de la máquina de estados, no de avisos de fin de animación | Una animación anterior no puede avisar tarde y cambiar el estado equivocado | Números de generación, que era lo previsto |
| D-16 | `PetAnimator` separado de `PetRenderer` | Decidir qué dibujo toca, a qué ritmo, o si solo hay poses, no depende de Core Animation: serviría igual con SpriteKit | Un solo protocolo |
| D-17 | Mirar dónde está el cursor solo cuando anda cerca: un área de seguimiento avisa, y dentro se lee a 5 Hz | Lejos no cuesta nada, y solo se apoya en avisos comprobados sobre ventanas transparentes | Avisos de movimiento, o lecturas permanentes |
| D-18 | Milo descansa tras el notch sin dibujarse, y dormido se queda quieto | Es lo que menos gasta: sin cambios de dibujo no trabaja nadie | Cruzar el notch andando, o respirar siempre |
| D-19 | Al empezar un cambio de escritorio, Milo espera hasta 2 s antes de pararse | Los avisos de macOS llegan separados: pararse con el primero lo hacía parpadear | Exigir los dos avisos |
| D-20 | Las mascotas se descubren leyendo `Resources/Pets/` | Añadir una es añadir una carpeta, sin código | Una lista en el código |
| D-21 | Con "Mostrar a pantalla completa", que no haya iconos significa que la barra está libre | macOS los retira todos ahí: con la regla normal no habría sitio | Hueco 0 siempre, y los avisos sin su dato |
| D-22 | La isla y la mascota deciden si se ven con la misma pieza, `WindowSight` | La isla solo miraba el escritorio activo y no se enteraba del bloqueo de sesión | Avisos de bloqueo sin documentar |
| D-23 | Si la ventana de la barra de menús no está en pantalla, la isla usa su sitio. La mascota, no | La isla lo ocupa un momento. La mascota se quedaría encima de los iconos cuando la barra volviera | Leer el ajuste de macOS, que no está documentado |
| D-24 | El inglés va en el código y el español en `Resources/es.lproj` | Quien no tenga ninguno de los dos idiomas la ve en inglés. No hace falta Xcode | `.xcstrings`, que sin Xcode no se compila |
| D-25 | Sin módulo de volumen | macOS ya lo enseña y salían los dos. Ocultar el suyo exige Accesibilidad, y solo con la barra del panel aportaba poco | Interceptar las teclas |
| D-26 | Con las alas fuera un buen rato, para la mascota es como si el notch fuera más ancho | Se aparta sin saber nada de la isla, y se esconde detrás sin que se note | Moverla por encima de las alas |
| D-27 | Las alas bajan 1 pt más que el notch que da macOS | El de verdad es algo más alto que esos 33 pt, y se veía un escalón de un píxel. Lo que sobra pasa por debajo del notch y no se nota | Buscar la altura exacta: ninguna API la da |
| D-28 | Los avisos de tareas llegan con `DistributedNotificationCenter`, y los manda la propia app en modo `notify` | Sin red, sin permisos y sin nada que vigilar. Si la app está cerrada, no la abre | Un esquema de URL, que la abriría; un puerto local, que es red; un archivo vigilado, que deja rastro |
| D-29 | De Claude Code solo se usan el tipo de aviso y el nombre de la carpeta | macOS reparte el mensaje a cualquier app del usuario, y el resto trae texto de la conversación | Enseñar el último mensaje |
| D-30 | Se instala compilándola en cada Mac, con `scripts/install.sh` | Así no lleva la marca de descargada y macOS la abre sin avisos ni cuenta de desarrollador | Un archivo ya hecho, que macOS bloquea la primera vez; notarizarla, que exige la cuenta de pago |
| D-31 | La luz del cargador va en una ventana aparte, que solo existe mientras dura (1,5 s) | La de la isla no llega al borde de la pantalla, y agrandarla para siempre costaría memoria. Medido: 0,2 ms de CPU por fotograma, y ningún clic perdido fuera de la barra | Agrandar la ventana de la isla; una sombra, que desenfoca media pantalla |
| D-32 | El panel tiene páginas, con sus botones a los lados del notch | Con más de tres tarjetas se hacía largo. Ese hueco estaba vacío, así que no crece | Una sola lista; un panel más ancho |
| D-33 | El modo concentración es de la isla y no de un módulo | Afecta a los avisos de todos, y el pomodoro solo lo pide prestado | Que cada módulo mire si está puesto |
| D-34 | Mac y Windows comparten funciones, reglas y mascotas, pero no código | Swift y C# no se entienden sin una capa mayor que lo que ahorra. Dos pruebas avisan si se separan los dibujos o los tiempos del pomodoro | Un núcleo común |
| D-35 | El panel toma el teclado solo tras un clic o un atajo del usuario, y lo devuelve con una ventana señuelo | La otra app sigue delante. Retirar la propia isla para devolverlo la haría parpadear | Escribir en Ajustes; activar la app |
| D-36 | Recordatorios propios, con la hora de la pared | La app Recordatorios exige permiso. Si cambias de país, el de las 9 sigue siendo a las 9 | EventKit; guardar instantes |
| D-37 | Las fechas las entiende `NSDataDetector`, y lo que le falta lo añade `ReminderPhrase` | Es de macOS, sin red, y vale en español aunque el Mac esté en inglés | Un selector de fecha, que no cabe; un analizador propio entero |
| D-38 | Los atajos llevan dos modificadores como mínimo | Con uno solo, Comando + C dejaría de copiar en todas las apps | Avisar y dejarlo |
| D-39 | La música se sabe por los avisos que mandan Music y Spotify. Los botones, por Apple Events | Escuchar no pide permiso, y así solo lo pide quien quiera los botones | Preguntar cada poco; MediaRemote, que es privada y está bloqueada |
| D-40 | La música no ocupa las alas | Serían horas tapando menús, con la mascota apartada y dibujando sin parar | Carátula y ecualizador, como en el iPhone |
| D-41 | La firma ad hoc se queda como está, aunque macOS olvide el permiso de la música en cada actualización | Hacer que lo recuerde sin una firma de verdad dejaría que otra app con el mismo identificador lo heredara | Un requisito de firma que solo mire el identificador |
| D-42 | Lo que se graba se elige cada vez en el selector de macOS | No pide el permiso de grabación de pantalla, que dejaría ver todo y para siempre, que macOS recuerda cada mes y que con esta firma se perdería en cada actualización | Pedir el permiso y grabar con un solo clic |
| D-43 | El vídeo lo escribe macOS (`SCRecordingOutput`), en H.264, o en HEVC si la pantalla pasa de 4096×2304 | Se guarda aunque la app se cierre, no ocupa memoria y cuesta poco. El chip no hace H.264 más grande: lo haría el procesador, con un 480 % de CPU | Recibir los fotogramas y escribirlos con AVFoundation; abrir la herramienta de Comando + Mayúsculas + 5, y entonces el notch no sabría que se graba |
| D-44 | La ventana de la isla mide 320 pt de alto, y no 260 | La página de la casa puede llegar a cuatro tarjetas: tarea, música, batería y grabación | Otra página, o esconder el botón en la cabecera |
| D-45 | Con la voz se graba un MOV, y al parar la app lo pasa a MP4 con una sola pista de sonido | macOS puede guardarlas por separado, y YouTube, Slack o VLC solo ponen una: la voz se perdería al compartirlo. La imagen se copia sin volver a comprimirla (0,2 s para 295 MB). Si algo falla, queda el original | Dejar las dos pistas; mezclar en directo, y entonces el vídeo se perdería si la app se cierra |
| D-46 | En macOS 27 sin Xcode se compila con el SDK de macOS 26 (`scripts/sdk.sh`) | El de macOS 27 no compila `@State` sin una pieza que solo trae Xcode. Con el de macOS 26, además, la app se comporta como la que se ha probado | Pedir Xcode, que ocupa muchos GB; quitar `@State` del código, y la app tomaría el aspecto del SDK 27, que nadie ha visto |
| D-47 | En un Mac sin notch, la app dibuja uno en la barra de menús | Casi todo parte de `NotchGeometry`, así que funciona sin tocarlo, y la mascota tiene dónde esconderse. No hacer nada parecía un fallo. Sin cámara en medio, los datos caben dentro | Una cápsula flotante, como en Windows: taparía las ventanas, y habría que rehacer la mascota |
