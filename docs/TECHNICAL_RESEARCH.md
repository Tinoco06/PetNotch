# Investigación técnica

Fecha: 2026-12-22. Equipo de referencia: MacBook Air 15" M5 (`Mac17,4`), macOS 26.6 (25G72), Swift 6.3.3, SDK 26.5, solo Command Line Tools (CLT).

## Cómo leer este documento

Cada afirmación lleva su nivel de evidencia:

| Marca | Significado |
|---|---|
| **[V]** | Verificado en este Mac con una sonda desechable |
| **[D]** | Documentación de Apple o cabeceras del SDK 26.5 |
| **[T]** | Fuente de terceros, no contrastada con Apple |
| **[H]** | Hipótesis. Requiere el spike indicado antes de implementar |

Y cada API, su clase:

| Clase | Significado |
|---|---|
| **Oficial** | API pública documentada |
| **Experimental** | API pública usada fuera de su contrato, o dato sin documentar |
| **Privada** | Framework privado. Puede romperse en cualquier actualización |
| **No viable** | No existe o está bloqueada |

## Resumen de viabilidad

| Función | Clase | Permiso | ¿MVP? |
|---|---|---|---|
| Dimensiones del notch | Oficial | Ninguno | Sí |
| Ventana sobre la barra de menús | Oficial | Ninguno | Sí |
| Click-through fuera del contenido | Experimental (observado, no documentado) | Ninguno | Sí |
| Volumen: leer, observar, cambiar | Oficial | Ninguno | Sí |
| Batería y cargador | Oficial | Ninguno | Sí |
| Milo sobre Core Animation | Oficial | Ninguno | Sí |
| Posición de los iconos de la barra de menús | Experimental | Ninguno | Sí, con alternativa |
| Now Playing de Music y Spotify | Oficial + notificaciones sin documentar | Automatización | Después |
| Drag & Drop | Oficial | Ninguno | Después |
| Brillo | Privada | Ninguno | Opcional |
| Now Playing de cualquier app | Privada, mediante proceso puente | Ninguno | Opcional |
| Sustituir el HUD nativo de volumen y brillo | Oficial, muy intrusiva | Accesibilidad | Opcional |
| MediaRemote directo desde la app | No viable en 26.6 | — | No |

**El MVP completo no necesita ningún permiso de privacidad.**

---

## 1. Detección del notch

**Oficial.** `NSScreen.safeAreaInsets`, `auxiliaryTopLeftArea` y `auxiliaryTopRightArea` (macOS 12+). Las áreas auxiliares son las zonas visibles a cada lado de la cámara. [D]

Medido en la resolución actual [V]:

| Dato | Valor |
|---|---|
| Pantalla | 1710 × 1107 pt, 60 Hz |
| Área auxiliar izquierda / derecha | 763 pt / 762 pt de ancho |
| **Notch** | **185 × 33 pt**, de x=763 a x=948 |
| Centro del notch / de la pantalla | 855,5 / 855,0 |
| Alto de la barra de menús | 34 pt (1 más que el notch) |

Cálculo obligatorio:

```
notch.minX   = screen.frame.minX + auxiliaryTopLeftArea.width
notch.maxX   = screen.frame.maxX - auxiliaryTopRightArea.width
notch.height = screen.safeAreaInsets.top
```

- **No centrar con `frame.midX`.** El notch no está exactamente centrado y aparecería un desfase de medio punto.
- Usar solo los *anchos* de las áreas auxiliares evita depender de su origen cuando la pantalla integrada no es la principal.
- Los puntos cambian con la resolución elegida. Nunca se guardan ni se escriben como constantes.
- **Sin notch** (monitor externo, o modos 16:10 como 1920×1200, que dejan fuera la franja de la cámara): las áreas son `nil` y se usa una cápsula simulada o nada. [D] Comportamiento en modos 16:10: [H] spike S5.
- **Radio de las esquinas del notch:** ninguna API lo expone. Es un token visual que se calibra a ojo.

Recalcular con `NSApplication.didChangeScreenParametersNotification` y `NSWorkspace.didWakeNotification`. Hay informes de apps de notch que desaparecen tras un reposo largo ([boring.notch #336](https://github.com/TheBoredTeam/boring.notch/issues/336)). [T]

## 2. Ventana integrada con el notch

**Oficial.** `NSPanel` sin bordes, por encima de la barra de menús. Una ventana de nivel `statusBar + 1` conservó el marco pedido en el borde superior, sin que macOS lo desplazara, y no cambió la app activa. [V]

Los píxeles bajo la cámara no existen físicamente: lo que se dibuja allí no se ve. Dos consecuencias:

- La isla parece "salir" del notch con solo dibujar negro alineado con él.
- **Milo puede esconderse detrás del notch sin máscaras.** El hardware lo tapa. En capturas de pantalla sí aparecerá.

## 3. Configuración de la ventana

| Propiedad | Valor | Motivo |
|---|---|---|
| Clase | `NSPanel` | Admite `.nonactivatingPanel` |
| `styleMask` | `[.borderless, .nonactivatingPanel]` | No roba el foco |
| `level` | `.statusBar + 1` (26) | Sobre la barra de menús (24) y sus iconos (25). Evitar `.screenSaver` (1000): taparía alertas |
| `isOpaque` / `backgroundColor` | `false` / `.clear` | Transparencia |
| `hasShadow` | `false` | La sombra delataría el rectángulo |
| `collectionBehavior` | `[.canJoinAllSpaces, .stationary, .ignoresCycle]`, más `.fullScreenAuxiliary` si S1 decide mostrarla en pantalla completa | Presente en todos los Spaces |
| `hidesOnDeactivate` | `false` | La app nunca está activa |
| `isReleasedWhenClosed` | `false` | Evita accesos a memoria liberada |
| `canBecomeKey` / `canBecomeMain` | `false` | Solo `true` temporalmente si un módulo necesita teclado |
| `NSHostingView.sizingOptions` | `[]` | El tamaño lo decide la geometría, no SwiftUI |
| Política de activación | `.accessory` (`LSUIElement`) | Sin icono en el Dock |

Visibilidad sobre apps en pantalla completa de terceros: práctica habitual, sin comprobar aquí. [H] spike S1.

La pantalla de bloqueo exige APIs privadas (SkyLight). **Descartada.**

## 4. No interferir con otras aplicaciones

### 4.1 Clics: el hallazgo más importante

Se preguntó al servidor de ventanas qué ventana recibiría un clic en cada punto (`NSWindow.windowNumber(at:belowWindowWithWindowNumber:)`), con el ciclo de vida real de la app. [V]

| Contenido de la ventana transparente | Zona con contenido | Zona vacía |
|---|---|---|
| Forma SwiftUI | Captura | **Deja pasar** |
| `glassEffect` de SwiftUI | Captura | **Deja pasar** |
| `CALayer` con sprite | Captura | **Deja pasar** |
| `SKView` a tamaño de ventana | Captura | **Captura (bloquea)** |
| `SKView` pequeña dentro de un panel mayor | Captura | **Deja pasar** |

Tres reglas:

1. **El click-through es por capa, no por píxel.** El margen transparente *dentro* de un sprite también captura clics. Los fotogramas deben ir recortados.
2. **Nunca asignar `ignoresMouseEvents`** en ventanas que dependan de esto. Asignarlo una sola vez, aunque sea a `false`, hace que toda la ventana capture clics.
3. Durante una animación de Core Animation, la zona sensible sigue a lo que se ve, no al valor del modelo.

Apple documenta `ignoresMouseEvents`, pero no este comportamiento. Es estable en 26.6 y podría cambiar: necesita una prueba de regresión en cada versión de macOS.

### 4.2 Solapamiento con la barra de menús

Es el principal riesgo de experiencia. En macOS 27 hay un botón nativo junto al notch que muestra los iconos ocultos, y `boring.notch` [lo tapaba al reproducir música](https://github.com/TheBoredTeam/boring.notch/issues/1796). [T]

- **Lado derecho:** `CGWindowListCopyWindowInfo` devolvió los marcos de los iconos sin permiso de grabación de pantalla. Había **301 pt libres** a la derecha del notch. [V] Clase experimental: Apple puede restringirlo, así que hace falta un valor conservador de reserva.
- **Lado izquierdo:** la extensión de los menús de la app activa solo se conoce con Accesibilidad. No se pedirá. El ala izquierda debe ser mínima.

### 4.3 Foco

`.nonactivatingPanel`, `orderFrontRegardless()` y nunca `NSApp.activate()`, salvo para abrir Ajustes.

## 5. Animaciones

Estrategia: **la ventana no cambia de tamaño.** Tiene el tamaño máximo y SwiftUI anima la forma dentro. La zona vacía deja pasar los clics (4.1). Animar el marco de la ventana obliga a sincronizar AppKit y SwiftUI en cada fotograma.

Coste medido en procesos aislados, muestras de 5 s [V]:

| Técnica | CPU | Despertares/s | Memoria |
|---|---|---|---|
| Panel SwiftUI en reposo | 0,01 % | 1 | 9,8 MB |
| Muelle SwiftUI, una transición por segundo | 1,2 % | 49 | 10,3 MB |
| Igual, con Liquid Glass | 3,9 % | 63 | 10,9 MB |
| `TimelineView(.animation)` continuo | 2,4 % | 96 | 9,9 MB |
| `TimelineView` limitado a 10 fps | 1,9 % | **96** | 10,0 MB |

- Muelles de SwiftUI para transiciones: correcto, solo cuestan mientras duran.
- **`TimelineView(.animation)` prohibido para animación continua.** Limitar los fps no reduce los despertares. Para bucles (ecualizador, carga) usar Core Animation.
- La pantalla es de 60 Hz. No hay ProMotion que aprovechar.

`glassEffect`, `GlassEffectContainer` y `glassEffectID` están en el SDK 26.5 y compilan sin Xcode. [V] Apple pide usar el material con moderación, no superponer capas y agruparlas en un contenedor por rendimiento ([Adopting Liquid Glass](https://developer.apple.com/documentation/technologyoverviews/adopting-liquid-glass)). [D] Su aspecto en un panel que nunca es ventana principal está sin evaluar: [H] spike S3.

## 6. Volumen, brillo y batería

### Volumen — Oficial

CoreAudio, `AudioObjectAddPropertyListenerBlock`. Sin sondeo ni permisos. Lectura, escritura y registro del observador funcionaron. [V] (El registro devolvió éxito; no se cambió el volumen para ver llegar el evento.)

- Propiedades: `kAudioHardwareServiceDeviceProperty_VirtualMainVolume` y `kAudioDevicePropertyMute`.
- Observar también `kAudioHardwarePropertyDefaultOutputDevice` y **volver a registrar** al cambiar de salida.
- Algunas salidas (HDMI, interfaces externas) no exponen volumen. Comprobar con `AudioObjectHasProperty` y no mostrar nada.

### Batería — Oficial

`IOPSNotificationCreateRunLoopSource` + `IOPSCopyPowerSourcesInfo`. Sin sondeo ni permisos. Lectura y creación del observador comprobadas; falta ver llegar un evento real. [V] El tiempo restante puede no estar disponible: mostrar solo el porcentaje.

### Brillo — solo Privada

No hay API pública para el brillo de la pantalla integrada en Apple Silicon.

| Vía | Resultado [V] |
|---|---|
| IOKit `IODisplayConnect` (clásica) | 0 servicios. **No viable** |
| Registro `AppleARMBacklight` | Valor fijo de 0,50 mientras el real era 0,49 y antes 0,478. **No fiable** |
| `DisplayServicesGetBrightness` (privada) | Funciona |

Riesgo: puede desaparecer sin aviso e impide publicar en la Mac App Store. Si se adopta: `dlopen`/`dlsym` con comprobación de nulos, desactivado por defecto y aislado en un archivo. Existe un símbolo de notificación de cambios que evitaría sondear; su firma no está documentada: [H] spike S7. Además, el brillo automático genera cambios que no son del usuario y habría que filtrarlos.

### Sustituir el HUD del sistema

macOS 26 ya muestra su propio indicador arriba a la derecha. No hay API para ocultarlo. La única vía es interceptar las teclas con un `CGEventTap` activo y aplicar el cambio uno mismo, como hace [volumeHUD](https://github.com/dannystewart/volumeHUD). Requiere Accesibilidad.

En macOS 27.3 ese permiso [pasó a llamarse "System & App Protection Override"](https://www.comoji.io/blog/macos-27-3-system-app-protection-override) y exige aceptar cinco advertencias. [T] **Decisión: no sustituirlo.** Nuestro indicador convive con el nativo y se puede desactivar.

## 7. Multimedia

`MPNowPlayingInfoCenter` y `MPRemoteCommandCenter` sirven para publicar lo que reproduce *tu* app, no para leer lo que suena en otras. No existe API pública para eso.

| Vía | Clase | Estado en 26.6 | Cobertura |
|---|---|---|---|
| MediaRemote directo | Privada | **Bloqueada** | — |
| Proceso puente firmado por Apple | Privada | Funciona | Cualquier app |
| Apple Events a Music y Spotify | Oficial | Disponible | Solo esas apps |
| Notificaciones distribuidas de Music y Spotify | Experimental | [H] spike S6 | Solo esas apps |
| MusicKit | Oficial | No evaluada | Solo Apple Music |

Prueba de control, con las mismas clases en el mismo minuto [V]:

- Binario de terceros: `nil`.
- `osascript`, firmado por Apple: 13 claves, con Chrome como reproductor.

**Fase 1, recomendada.** Notificaciones como señal de cambio y Apple Events para leer y controlar. Necesita `NSAppleEventsUsageDescription`, el entitlement `com.apple.security.automation.apple-events` y permiso del usuario por app. Consultar solo si la app ya está abierta: un Apple Event puede lanzarla.

**Fase 2, opcional.** [mediaremote-adapter](https://github.com/ungive/mediaremote-adapter) (BSD-3): `/usr/bin/perl` carga un framework auxiliar y emite JSON. Sus autores declaran haberlo probado en macOS 27.0. [T] Riesgos: depende de una excepción que Apple puede cerrar, impide la App Store y añade un proceso permanente. Debe degradarse a la fase 1 sin errores visibles.

## 8. Drag & Drop

**Oficial.** `registerForDraggedTypes([.fileURL])` y `NSDraggingDestination` para recibir; `NSFilePromiseReceiver` para fotos y adjuntos; `.draggable` o `NSDraggingSource` para sacar.

- El destino es la zona con contenido de la isla. Al entrar un arrastre, se expande.
- Expandir *en cuanto empieza* un arrastre en cualquier sitio exigiría un monitor global de ratón. Apple solo exige permiso para eventos de teclado ([documentación](https://developer.apple.com/documentation/appkit/nsevent/addglobalmonitorforevents(matching:handler:))), pero queda fuera: es más invasivo que útil.
- Guardar referencias (URL o bookmark), no copias. Gestionar archivos movidos o borrados.
- Recepción en un panel no activable: [H] spike S4.

## 9. Permisos y accesibilidad

| Permiso | Para qué | Cuándo |
|---|---|---|
| Ninguno | Todo el MVP | — |
| Automatización (por app) | Music y Spotify | Al activar el módulo |
| Accesibilidad | Sustituir el HUD | No previsto |
| Grabación de pantalla, monitorización de entrada | — | Nunca |

**Firma y permisos.** Con firma ad hoc, la identidad de la app es el hash del binario [V], así que cada compilación parece una app distinta y perdería los permisos concedidos. Antes de la fase multimedia hay que crear un certificado autofirmado de "Firma de código" en Acceso a Llaveros. El Mac no tiene ahora ninguna identidad de firma. [V]

**Accesibilidad de la propia app.** Observar `NSWorkspace.accessibilityDisplayOptionsDidChangeNotification` y respetar Reducir movimiento, Reducir transparencia y Aumentar contraste. Etiquetas de VoiceOver en cada control. Milo es decorativo y se oculta a VoiceOver.

**Arranque automático:** `SMAppService.mainApp`, siempre por decisión del usuario.

## 10. Consumo reducido

1. Eventos, no sondeo. Volumen, batería, pantallas y Spaces tienen notificaciones.
2. Delegar los bucles al servidor de render con Core Animation.
3. No dibujar lo que no se ve: con pantalla dormida o sesión bloqueada, todo se detiene.
4. Tolerancia en todos los temporizadores.
5. Módulos desactivados = no instanciados.
6. Ajustes se crea al abrirse y se libera al cerrarse.

Presupuestos en [REQUIREMENTS.md](REQUIREMENTS.md#rendimiento).

---

## 11. Living Pets: SpriteKit frente a Core Animation

El brief pide SpriteKit y evaluar su integración. Mismo sprite de 32×32, 8 fotogramas y panel transparente [V]:

| Renderizador | CPU | Despertares/s | Memoria |
|---|---|---|---|
| Core Animation, animación declarativa | **0,02 %** | **1** | **8,6 MB** |
| Core Animation, cambio manual a 8 fps | 0,14 % | 10 | 8,7 MB |
| SpriteKit a 10 fps, vista pequeña | 1,46 % | 94 | 56,0 MB |
| SpriteKit a 10 fps | 1,47 % | 102 | 59,4 MB |
| SpriteKit a 30 fps | 2,76 % | 104 | 59,5 MB |
| SpriteKit a 60 fps | 4,41 % | 92 | 60,8 MB |
| SpriteKit en pausa | 0,02 % | 2 | 17,1 MB |

El coste adicional en el servidor de ventanas quedó dentro del ruido en todos los casos.

- Ambos se ejecutaron de forma nativa en Apple Silicon, sin problemas de compatibilidad.
- Bajar los fps de SpriteKit reduce CPU, pero no despertares ni memoria.
- `SKView` obliga a una vista pequeña que siga al personaje para no bloquear clics.
- Milo no necesita física, partículas ni cámara.
- Sin Xcode no hay editor `.sks` ni `TextureAtlas`. [V]

**Recomendación: Core Animation para el MVP**, tras un protocolo `PetRenderer` que permita volver a SpriteKit si aparecen partículas, física o varias mascotas. Se aparta del brief; confirmado el 2026-12-22 (decisión D-04). SpriteKit es viable: la diferencia es de coste, no de posibilidad.

## 12. Nitidez del pixel art

El modo actual renderiza a 3420×2214 y el panel es de 2880×1864. [V] De ahí se deduce que macOS reduce la imagen un 16 %, así que **ninguna app puede mostrar pixel art perfectamente nítido en esta resolución**. Solo "1440 × 932" es 1:1.

| Tamaño de un píxel artístico | Píxeles de render | Píxeles físicos | Alto de un sprite de 22 px |
|---|---|---|---|
| 1 pt | 2 | 1,68 | 22 pt |
| **1,5 pt** | 3 | 2,53 | **33 pt = alto del notch** |
| 2 pt | 4 | 3,37 | 44 pt |

- Usar siempre un número **entero de píxeles de render** por píxel artístico y `magnificationFilter = .nearest`.
- Alinear el reposo a la rejilla de píxeles de render.
- El desenfoque residual afecta al borde, menos de un píxel físico. Cuanto mayor el píxel artístico, menos se nota. Valorar a ojo: [H] spike S2.

## 13. Cursor cerca de Milo

| Opción | Decisión |
|---|---|
| Leer `NSEvent.mouseLocation` a 5 Hz solo con Milo despierto y visible | **Elegida.** 0,4 µs por lectura, sin permisos [V] |
| `NSTrackingArea` sobre el sprite | Para hover y caricias directas |
| Monitor global de `mouseMoved` | Descartada: despierta la app con cada movimiento |

Durmiendo, oculto o en pausa, la lectura se detiene por completo.

---

## 14. Desarrollo sin Xcode

| Necesidad | Sin Xcode [V] |
|---|---|
| Compilar SwiftUI, AppKit, `@Observable`, Liquid Glass | Sí, con SwiftPM |
| Pruebas | Swift Testing sí, con rutas explícitas (abajo). No hay XCTest |
| Autocompletado en VS Code | `sourcekit-lsp` incluido, con la extensión `swiftlang.swift-vscode` |
| Depuración en VS Code | `lldb-dap` incluido, **sin probar**. El modo desarrollador está desactivado: macOS pedirá la contraseña, o se activa con `sudo DevToolsSecurity -enable`. El `.vscode/launch.json` que genera la extensión lanza el ejecutable suelto, sin `Info.plist` ni recursos: hay que apuntarlo a `build/ProjectIsland.app` antes de usarlo |
| Montar y firmar el `.app` | Sí, con script y `codesign` |
| Notarizar | `notarytool` y `stapler` incluidos. Requiere cuenta de pago |
| `#Preview`, Instruments, catálogos `.xcassets`, shaders Metal | **No** |

`swift test` a secas falla con `no such module 'Testing'`. Funciona así:

```bash
F=/Library/Developer/CommandLineTools/Library/Developer
swift test -Xswiftc -F -Xswiftc $F/Frameworks \
  -Xlinker -F -Xlinker $F/Frameworks \
  -Xlinker -rpath -Xlinker $F/Frameworks \
  -Xlinker -rpath -Xlinker $F/usr/lib
```

**No usar `Bundle.module`.** Dentro de un `.app` busca en una ruta incorrecta y recurre a la ruta absoluta de compilación. Funciona en tu Mac y se cierra con un error fatal en cualquier otro. [V] Copiar los recursos a `Contents/Resources` y usar `Bundle.main`.

**Firma según configuración.** SwiftPM añade a los binarios de debug el permiso `get-task-allow`, necesario para depurar. `build-app.sh` lo conserva al firmar. En release no existe, como exige la notarización. [V]

Xcode 27 exige macOS 26.6 o posterior [T], que ya tienes. No hace falta para el MVP; sí conviene para Instruments en la fase de rendimiento.

## 15. macOS 27

macOS 27 se publicó en septiembre de 2026 [T]; este Mac sigue en 26.6. Nada se ha probado en 27. Al actualizar, revisar:

- Botón nativo junto al notch: posible solapamiento.
- Accesibilidad renombrada y endurecida en 27.3.
- Con el SDK 27, los menús ocultan por defecto sus iconos ([notas de Apple](https://developer.apple.com/documentation/macos-release-notes/macos-27-release-notes)). [D]
- Repetir la prueba de clics (4.1).

## 16. Proyectos de referencia

| Proyecto | Licencia | Uso permitido |
|---|---|---|
| [DynamicNotchKit](https://github.com/MrKai77/DynamicNotchKit) | MIT | Consultar y reutilizar con atribución |
| [NotchDrop](https://github.com/Lakr233/NotchDrop) | MIT | Igual. Referencia para Drag & Drop |
| [volumeHUD](https://github.com/dannystewart/volumeHUD) | MIT | Igual |
| [mediaremote-adapter](https://github.com/ungive/mediaremote-adapter) | BSD-3 | Integrable con atribución |
| [boring.notch](https://github.com/TheBoredTeam/boring.notch) | **GPL-3.0** | **No copiar código**: obligaría a publicar el proyecto bajo GPL |

## 17. Spikes pendientes

Lo que no se pudo comprobar sin interacción humana o sin alterar tu sistema.

| ID | Pregunta | Si falla | Bloquea |
|---|---|---|---|
| S1 | ¿El panel se ve en todos los Spaces y sobre apps en pantalla completa? ¿Basta quitar `.fullScreenAuxiliary` para ocultarlo, y cómo se detecta para detener a Milo? | Mostrarlo también en pantalla completa | F1 |
| S2 | ¿Se ve bien Milo a 1,5 pt por píxel? | 2 pt, o arte más simple | F4 |
| S3 | ¿El cristal se ve correcto en un panel no principal? | Negro sólido | F2 |
| S4 | ¿El panel no activable recibe hover, clics y arrastres? | `NSTrackingArea` y vista AppKit propia | F2, F8 |
| S5 | ¿Qué ocurre en modos 16:10 y con monitor externo? | Desactivar sin notch | F1 |
| S6 | ¿Llegan las notificaciones de Music y Spotify? | Consulta puntual por Apple Events | F7 |
| S7 | ¿Funciona la notificación privada de brillo? | No ofrecer brillo | F9 |
