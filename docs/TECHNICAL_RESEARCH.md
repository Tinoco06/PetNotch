# Investigación técnica

Última actualización: 2027-01-01. Equipo de referencia: MacBook Air 15" M5 (`Mac17,4`), macOS 26.6 (25G72), Swift 6.3.3, SDK 26.5, solo Command Line Tools (CLT).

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
| Saber qué suena en Music y Spotify | Notificaciones sin documentar | Ninguno | Hecho (U4) |
| Botones de Music y Spotify | Oficial | Automatización | Hecho (U4) |
| Escribir en el panel sin activar la app | Oficial | Ninguno | Hecho (U2) |
| Atajos con cualquier app delante | Oficial | Ninguno | Hecho (U3) |
| Grabar lo que el usuario elige en el selector de macOS | Oficial | Ninguno | Hecho (U5) |
| Drag & Drop | Oficial | Ninguno | Después |
| Brillo | Privada | Ninguno | Opcional |
| Now Playing de cualquier app | Privada, mediante proceso puente | Ninguno | Opcional |
| Sustituir el HUD nativo de volumen y brillo | Oficial, muy intrusiva | Accesibilidad | Opcional |
| MediaRemote directo desde la app | No viable en 26.6 | — | No |

**El MVP completo no necesita ningún permiso de privacidad.**

---

## 1. Detección del notch

**Oficial.** `NSScreen.safeAreaInsets`, `auxiliaryTopLeftArea` y `auxiliaryTopRightArea` (macOS 12+). Las áreas auxiliares son las zonas visibles a cada lado de la cámara. [D]

**macOS no da el tamaño del notch, sino el espacio libre a cada lado.** El hueco que queda entre ambos no es el notch exacto: aquí es más ancho por la derecha.

Medido en la resolución actual [V]:

| Dato | Ancho | Desde – hasta (x) | Centro |
|---|---|---|---|
| Pantalla | 1710 pt | 0 – 1710 | 855 |
| Hueco entre las áreas auxiliares (763 y 762 pt) | 185 pt | 763 – 948 | 855,5 |
| Notch físico, medido en una foto (±0,3 pt) | 183,9 pt | 762,4 – 946,3 | 854,4 |
| **Notch que usa la app** | **184 pt** | **763 – 947** | **855** |

El alto del notch es de 33 pt, y el de la barra de menús, de 34.

Cálculo obligatorio:

```
mitad        = screen.frame.width / 2 - max(auxiliaryTopLeftArea.width, auxiliaryTopRightArea.width)
notch.minX   = screen.frame.midX - mitad
notch.maxX   = screen.frame.midX + mitad
notch.height = screen.safeAreaInsets.top
```

- **Medir desde el centro de la pantalla**, con el lado que menos hueco deja. Las dos áreas pueden no ser iguales, así que el centro del hueco no es el del notch.
- Usar solo los *anchos* de las áreas auxiliares evita depender de su origen cuando la pantalla integrada no es la principal.
- Los puntos cambian con la resolución elegida. Nunca se guardan ni se escriben como constantes.
- **Sin notch** (monitor externo, o modos 16:10, que dejan fuera la franja de la cámara): las áreas son `nil` y la app dibuja uno (D-47). [D] Comportamiento real en modos 16:10: [H] spike S5. El alto de la barra de menús sale de `frame.maxY − visibleFrame.maxY`: en este Mac, 34 pt con un notch de 33 [V]. `NSStatusBar.thickness` da 22 y no sirve [V].

Modos HiDPI de esta pantalla, según su proporción [V]:

| Con la proporción del panel (deberían tener notch) | 16:10 (no deberían) |
|---|---|
| 1024×663, 1280×828, 1440×932, **1710×1107**, 1920×1243 | 960×600, 1024×640, 1280×800, 1440×900, 1710×1068, 1920×1200 |

- **Radio de las esquinas del notch:** ninguna API lo expone. Es un token visual que se calibra a ojo.

Recalcular con `NSApplication.didChangeScreenParametersNotification` y `NSWorkspace.didWakeNotification`. Hay informes de apps de notch que desaparecen tras un reposo largo ([boring.notch #336](https://github.com/TheBoredTeam/boring.notch/issues/336)). [T]

### Por qué sobresalía la isla

La primera versión tomaba el hueco de macOS como si fuera el notch. El 2026-12-22, con las guías activas, el usuario vio una línea roja a la derecha y envió una foto. Había tres causas a la vez:

| Causa | Qué se veía | Evidencia |
|---|---|---|
| **Geometría** (desfase real) | Rojo de unos 1,7 pt, 0,3 mm, en el lado derecho y su esquina. Nada a la izquierda ni abajo | [V] Foto comparada con lo que dibuja la app |
| **Escalado de macOS** | Naranja y amarillo entre el rojo y el verde; turquesa entre el verde y el fondo azul | [V] La app dibuja columnas de un solo color. macOS reduce después la imagen de 3420 a los 2880 píxeles del panel |
| **Cámara** | Halos, líneas más gruesas y un filo blanquecino | [H] El zoom digital del iPhone añade enfoque |

De esos 1,7 pt, en torno a 1 viene de tomar el hueco de macOS tal cual. El resto puede ser el ángulo de la foto o la tolerancia del panel: con una sola foto no se distinguen.

Por eso hay dos correcciones, y cada una cubre una parte:

1. **Centrar en la pantalla.** Quita el punto sobrante de la derecha. También corrige el centro: el hueco de macOS lo situaba medio punto a la derecha, y la foto lo muestra algo a la izquierda.
2. **Margen de 2 pt en reposo**, a los lados y por abajo (`DesignTokens.idleInset`). Absorbe lo que no se puede conocer: el redondeo en otras resoluciones, el ángulo de visión y el montaje. Según la foto, la isla queda oculta con 1,3 pt de sobra a la derecha y 2,6 a la izquierda. No se pierde nada, porque bajo la cámara no hay píxeles.

Descartado:

- **Solo el margen:** ocultaría la isla en reposo, pero al abrirse seguiría desviada medio punto.
- **Medidas fijas por modelo:** habría que mantenerlas para cada Mac y cada resolución.

El escalado no se puede evitar. Deja de importar porque el rojo y el verde ya no se tocan.

### Coordenadas fraccionarias

| Valor | ¿Decimales? | Qué se hace |
|---|---|---|
| Centro de la pantalla y notch | Posibles: si el ancho es impar, el centro cae en medio punto | Se conservan. Redondearlos movería la isla |
| Posición de la ventana | No admite: se pidió x = 613,5 y AppKit la dejó en 613 [V] | Se redondea al punto más cercano |
| Notch dentro de la ventana | Posibles: recoge los hasta 0,5 pt del redondeo anterior | La vista dibuja con ese desfase |
| Bordes de lo dibujado | Medio punto es un píxel exacto a escala 2. Otros decimales salen suavizados | En reposo quedan bajo el margen de 2 pt |

En la resolución actual no hace falta compensar nada: el centro cae en 855 y la ventana, en x = 615.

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
| `collectionBehavior` | `[.canJoinAllSpaces, .stationary, .ignoresCycle, .fullScreenNone]` | En todos los Spaces, salvo a pantalla completa |
| `constrainFrameRect` | Devuelve el marco sin cambios | AppKit la consulta en cada cambio de marco. [V] La posición la decide nuestra geometría |
| `NSHostingView.safeAreaRegions` | `[]` | Que SwiftUI no añada márgenes junto a la cámara |
| `NSHostingView.sizingOptions` | `[]` | El tamaño lo decide la geometría, no SwiftUI |
| Política de activación | `.accessory` (`LSUIElement`) | Sin icono en el Dock |

En un `NSPanel` sin bordes, `hidesOnDeactivate`, `isReleasedWhenClosed`, `canBecomeKey` y `canBecomeMain` ya valen `false`. [V] No hace falta asignarlos.

**Pantalla completa (spike S1, resuelto).** Probado con una ventana propia a pantalla completa y después con Chrome en uso real. [V]

| `collectionBehavior` | Sobre una app a pantalla completa |
|---|---|
| Sin indicar nada | **Se sigue viendo** |
| `.fullScreenAuxiliary` | Se ve |
| `.fullScreenNone` | Se oculta, y vuelve sola al salir |

La app se entera porque `isOnActiveSpace` pasa a `false` en `activeSpaceDidChangeNotification`. `currentSystemPresentationOptions` no sirve: a una app accesoria siempre le devuelve 0. En ese modo la franja del notch queda en negro, así que la isla no tapa ni descubre nada.

**Los dos avisos no llegan juntos.** Según el registro de la app en uso real [V]:

| Momento | `occlusionState` | `isOnActiveSpace` |
|---|---|---|
| Empieza el gesto hacia una app a pantalla completa | Deja de ser visible | Sigue en `true` |
| Termina, unos 0,4 s después (mediana de 22 casos) | — | Pasa a `false` |
| Empieza el gesto de vuelta | Vuelve a ser visible | Sigue en `false` |
| Termina, unos 0,45 s después | — | Pasa a `true` |

Milo se paraba con el primero al irse y esperaba al segundo al volver: desaparecía a mitad del gesto y reaparecía de golpe. Un gesto cancelado lo hacía parpadear. Corregido (D-19).

Entre el tercer y el cuarto momento la barra de menús puede no tener iconos, y el hueco medido sale 0. Que a pantalla completa no hay ninguno está comprobado con la lista de ventanas [V]; que siga así hasta el final del gesto, no [H]. Explica que Milo se escondiera al volver, a las 12:14:51 del 2026-12-23. Por eso `PetEngine` no la mide hasta un segundo después de terminar el gesto.

La forma de la isla en reposo no asoma al deslizar hacia pantalla completa y volver: lo comprobó el usuario con las guías en rojo (V1.7).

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

La zona sensible de una forma SwiftUI con esquinas curvas se desvía hasta 1 pt de lo dibujado; la de un rectángulo simple coincide. [V] De ahí la tolerancia de `diagnose.swift`.

**La primera fila de la pantalla.** Una forma con curvas no captura clics en su primera fila de píxeles, y ahí es donde suele acabar el cursor. Un rectángulo simple sí. [V] La isla lleva detrás una tira de 1 pt que lo resuelve, y `diagnose.swift` lo comprueba.

Apple documenta `ignoresMouseEvents`, pero no este comportamiento. Es estable en 26.6 y podría cambiar: necesita una prueba de regresión en cada versión de macOS.

### 4.2 Solapamiento con la barra de menús

Es el principal riesgo de experiencia. En macOS 27 hay un botón nativo junto al notch que muestra los iconos ocultos, y `boring.notch` [lo tapaba al reproducir música](https://github.com/TheBoredTeam/boring.notch/issues/1796). [T]

- **Lado derecho:** `CGWindowListCopyWindowInfo` devolvió los marcos de los iconos sin permiso de grabación de pantalla. Había **301 pt libres** a la derecha del notch, que bajaron a 263 al aparecer nuestro icono, en una animación de casi un segundo. [V] Clase experimental: Apple puede restringirlo, así que hace falta un valor conservador de reserva.
- **Lado izquierdo:** la extensión de los menús de la app activa solo se conoce con Accesibilidad. No se pedirá. El ala izquierda debe ser mínima.

### 4.3 Foco

`.nonactivatingPanel`, `orderFrontRegardless()` y nunca `NSApp.activate()`, salvo para abrir Ajustes.

### 4.4 Hover y clics en un panel que nunca está activo (spike S4)

| Vía | Resultado [V] |
|---|---|
| `.onHover` de SwiftUI | **No fiable.** En una ventana en parte transparente sigue activo cuando el cursor ya está fuera de lo dibujado |
| `NSTrackingArea` propia con `.activeAlways` | Exacta al punto, también en la primera fila. Funciona aunque no haya nada dibujado, y no captura clics |
| Toques y botones de SwiftUI | Funcionan si la vista responde `true` a `acceptsFirstMouse`. Probado con eventos sintéticos dentro del proceso; falta el clic físico |
| Escape | No llega: el panel no recibe el teclado, salvo mientras se escribe en él (4.5) |

AppKit avisa de la entrada si el área aparece con el cursor ya dentro, pero no de la salida si se encoge o se quita. Por eso, tras cada cambio de tamaño, `IslandController` vuelve a mirar dónde está el cursor.

Falta por comprobar el arrastre de archivos, que es de F8.

### 4.5 Escribir en el panel

Un panel `.nonactivatingPanel` puede tener el teclado sin que la app pase delante. Medido el 2026-12-24, con otra app delante [V]:

| Paso | Isla con teclado | App de delante |
|---|---|---|
| `canBecomeKey` devuelve `false` y se llama a `makeKey()` | No | La misma |
| `canBecomeKey` devuelve `true` y se llama a `makeKey()` | Sí, y un campo de texto recibe lo que se escribe | La misma |
| `canBecomeKey` vuelve a `false`, y otra ventana invisible toma el teclado y se retira | No, y ninguna de la app | La misma |

- macOS devuelve el teclado al retirar la ventana que lo tiene. Con la ventana señuelo, la isla no se retira y no parpadea.
- `NSApp.isActive` pasa a `true` mientras tanto, aunque la app no esté delante. No sirve para saberlo.
- Que la app de delante vuelva a recibir las teclas solo lo puede confirmar una persona: V8.1.

### 4.6 Atajos con cualquier app delante

`RegisterEventHotKey` [V], en macOS 26.6, sin ningún permiso:

- Acepta cualquier combinación, también una letra sola o Comando + C, que dejarían de funcionar en las demás apps. Quien debe poner el límite es la app.
- No avisa si es de macOS: con Comando + Espacio devuelve éxito. `CopySymbolicHotKeys` sí las enumera.
- La misma combinación dos veces en el mismo proceso da el error −9878.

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

La isla real confirma la tabla: abrirla y cerrarla sin parar, una vez por segundo, cuesta un 3,5 % de CPU y 57 despertares/s. Abierta y quieta, un 0,02 %. [V]

- Muelles de SwiftUI para transiciones: correcto, solo cuestan mientras duran.
- **`TimelineView(.animation)` prohibido para animación continua.** Limitar los fps no reduce los despertares. Para bucles (ecualizador, carga) usar Core Animation, con pocos cambios por segundo ([por qué](#lo-que-cuesta-dibujar)).
- La pantalla es de 60 Hz. No hay ProMotion que aprovechar.

`glassEffect`, `GlassEffectContainer` y `glassEffectID` están en el SDK 26.5 y compilan sin Xcode. [V] Apple pide usar el material con moderación, no superponer capas y agruparlas en un contenedor por rendimiento ([Adopting Liquid Glass](https://developer.apple.com/documentation/technologyoverviews/adopting-liquid-glass)). [D] Su aspecto en un panel que nunca es ventana principal está sin evaluar: [H] spike S3.

## 6. Volumen, brillo y batería

### Volumen — Oficial

CoreAudio, `AudioObjectAddPropertyListenerBlock`. Sin sondeo ni permisos. Lectura, escritura y registro del observador funcionaron. [V] El usuario lo vio llegar con las teclas el 2026-12-23. La app ya no lo usa (D-25).

- Propiedades: `kAudioHardwareServiceDeviceProperty_VirtualMainVolume` y `kAudioDevicePropertyMute`.
- Observar también `kAudioHardwarePropertyDefaultOutputDevice` y **volver a registrar** al cambiar de salida.
- Algunas salidas (HDMI, interfaces externas) no exponen volumen. Comprobar con `AudioObjectHasProperty` y no mostrar nada.

### Batería — Oficial

`IOPSNotificationCreateRunLoopSource` + `IOPSCopyPowerSourcesInfo`. Sin sondeo ni permisos. Los eventos llegan. [V]

- Con batería, macOS avisa **una vez por minuto aunque el porcentaje no cambie**, porque cambia el tiempo restante. Hay que comparar con lo anterior antes de dar un aviso.
- El tiempo restante vale -1 mientras macOS lo calcula, por ejemplo al despertar. En ese caso no se muestra.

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
| Notificaciones distribuidas de Music y Spotify | Experimental | El Music de 26.6 las lleva en su binario [V]. Que lleguen con una canción de verdad, V8.4 | Solo esas apps |
| MusicKit | Oficial | No evaluada | Solo Apple Music |

**Lo que se usa desde el 2026-12-24 (D-39).** Las notificaciones traen título, artista y si suena, y leerlas no pide permiso: `com.apple.Music.playerInfo` y `com.spotify.client.PlaybackStateChanged`, con `Player State`, `Name`, `Artist` y `Album`. Los nombres de las de Spotify son los que publican otros proyectos [T]: aquí no está instalado. En macOS 26 hay [informes](https://developer.apple.com/forums/thread/798267) de que preguntarle a Music por la canción falla a veces. Otra razón para no depender de eso: solo se usa para la carátula.

Prueba de control, con las mismas clases en el mismo minuto [V]:

- Binario de terceros: `nil`.
- `osascript`, firmado por Apple: 13 claves, con Chrome como reproductor.

**Fase 1, recomendada.** Notificaciones como señal de cambio y Apple Events para leer y controlar. Necesita `NSAppleEventsUsageDescription`, el entitlement `com.apple.security.automation.apple-events` y permiso del usuario por app. Consultar solo si la app ya está abierta: un Apple Event puede lanzarla.

**Fase 2, opcional.** [mediaremote-adapter](https://github.com/ungive/mediaremote-adapter) (BSD-3): `/usr/bin/perl` carga un framework auxiliar y emite JSON. Sus autores declaran haberlo probado en macOS 27.0. [T] Riesgos: depende de una excepción que Apple puede cerrar, impide la App Store y añade un proceso permanente. Debe degradarse a la fase 1 sin errores visibles.

## 7 bis. Grabar la pantalla

Dos caminos, y solo uno sin permiso:

| Camino | Permiso | Qué ve la app |
|---|---|---|
| `SCShareableContent.current` y un filtro propio | Grabación de pantalla | Todo, siempre. macOS vuelve a preguntar cada mes [T] |
| `SCContentSharingPicker`, el selector de macOS | Ninguno | Solo lo elegido, y hasta que se para |

"Your app is not required to obtain separate permission to capture the screen", dice Apple del segundo en [What's new in privacy (WWDC23)](https://developer.apple.com/videos/play/wwdc2023/10053/). [D] Según la [documentación](https://developer.apple.com/documentation/screencapturekit/sccontentsharingpicker), el selector vale para la imagen y para el sonido. [D] El micrófono, no: tiene su propio permiso.

**Spike S8, 2026-12-24.** Con apps mínimas, firmadas igual que esta y sin ningún permiso [V]:

- El selector sale en 0,3 s, también desde una app sin icono en el Dock. Lo dibuja el Centro de control en la capa 499, por encima de la isla. No se puede cerrar desde el código: se cierra al elegir, al cancelar o al salir de la app.
- Una app puede grabar **sus propias** ventanas sin preguntar (`SCShareableContent.currentProcess`). Con eso se ha probado todo lo de abajo, y lo usa una prueba automática.
- El vídeo lo escribe el sistema (`replayd`) y no la app. Al salir de ella sin parar, o al matarla, el archivo queda entero.
- Va al disco sobre la marcha: con 295 MB en 18 s, ni la app ni `replayd` pasan de 16 MB, y cerrar el archivo tarda 34 ms.
- Escribir en `~/Movies` no pide permiso. En el Escritorio, sí.
- **Los colores salen apagados** si no se dice nada: guarda los valores de la pantalla (P3) como si fueran Rec. 709. Un rojo puro queda en 235, 57, 39. Con `colorSpaceName = itur_709`, en 254, 1, 0.
- **Una ventana sale encogida en un marco negro,** el sitio de su sombra. Se quita con `ignoreShadowsSingleWindow`.
- Nadie impide que la pantalla se apague mientras se graba. Lo hace la app, con `beginActivity(.idleDisplaySleepDisabled)`.
- Si se cierra la ventana que se graba, no avisa nadie: sigue hasta que se para, y el vídeo queda bien.
- `NSScreenCaptureUsageDescription`, que Apple pide ahora en su documentación, no existe en macOS 26: `tccd` no la conoce.

Lo que cuesta, a 3420×2214 y 60 fps, con cuatro cuadros cruzando la pantalla sin parar, en tandas de 5 s [V]:

| Proceso | CPU |
|---|---|
| La app | 1,6 % |
| `replayd` | 6,2 % |
| Codificador | 2,8 % |

`WindowServer` marcaba un 36 %, contando la propia animación y lo que hubiera en marcha. A 5120×2880, el codificador gasta un 482 % en H.264, porque el chip no llega y lo hace el procesador, y un 3 % en HEVC. Hasta 4096×2304, H.264 se queda en el 3 %.

**Con la app de verdad [V].** El usuario eligió su pantalla en el selector: vídeo de 4,2 s a 3420×2214 y 57 fps, en H.264 y con sonido AAC, sin que la app tuviera ningún permiso. Solo se han mirado los datos técnicos del archivo.

**La voz.** `captureMicrophone` la añade, con el permiso del micrófono, `NSMicrophoneUsageDescription` y el entitlement `com.apple.security.device.audio-input`. Tres trampas:

- El sonido del Mac y la voz pueden ir en **pistas separadas** [T], y hay reproductores que solo ponen una. En la grabación del usuario, con los dos activados, macOS 26.6 dejó una sola [V]. `SoundMixer` las junta con `AVAssetReaderAudioMixOutput` y copia la imagen tal cual. Con un vídeo de 295 MB tarda 0,2 s [V].
- Hay [un aviso](https://developer.apple.com/forums/thread/805892) de que en MP4 el archivo queda dañado al grabar el micrófono [T]. El [ejemplo de Apple](https://developer.apple.com/videos/play/wwdc2024/10088/) usa MOV [D], y aquí también: el MP4 sale al juntar.

- Con el micrófono, `recordingOutputDidFinishRecording` **no llegó** [V]: la app esperó cinco segundos de más. Sin él llega en 5 ms, en MP4 y en MOV. Como el archivo no se puede abrir hasta que está cerrado, se mira eso.

Con sonido, si la pantalla se queda quieta, la pista de imagen acaba en el último cambio y la de sonido sigue: el vídeo dura lo que debe, y el último fotograma se queda puesto. [V]

**Sin comprobar [H]:** cómo se oye la voz (V9.3), y qué avisos da macOS si se para desde su menú (V9.2).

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
| Grabación de pantalla | — | Nunca: con el selector de macOS no hace falta ([sección 7 bis](#7-bis-grabar-la-pantalla)) |
| Micrófono | Tu voz en una grabación | Al activarla en la tarjeta |
| Monitorización de entrada | — | Nunca |

**Firma y permisos.** Con firma ad hoc, la identidad de la app es el hash del binario [V], así que cada compilación parece una app distinta y perdería los permisos concedidos. El Mac no tiene ninguna identidad de firma. [V] Los dos que usa la app, el de los botones de la música y el del micrófono, se vuelven a pedir tras cada actualización. Para que macOS lo recuerde hace falta firmar siempre con el mismo certificado (D-41).

**Accesibilidad de la propia app.** Observar `NSWorkspace.accessibilityDisplayOptionsDidChangeNotification` y respetar Reducir movimiento, Reducir transparencia y Aumentar contraste. Etiquetas de VoiceOver en cada control. Milo es decorativo y se oculta a VoiceOver.

**Arranque automático:** `SMAppService.mainApp`, siempre por decisión del usuario.

## 10. Consumo reducido

1. Eventos, no sondeo. Volumen, batería, pantallas y Spaces tienen notificaciones.
2. Delegar los bucles a Core Animation, y que cambien pocas veces por segundo: dibujar tampoco es gratis (más abajo).
3. No dibujar lo que no se ve: con pantalla dormida o sesión bloqueada, todo se detiene. Ninguna señal basta por sí sola (tabla de abajo).
4. Tolerancia en todos los temporizadores.
5. Módulos desactivados = no instanciados.
6. Ajustes se crea al abrirse y se libera al cerrarse.

Presupuestos en [REQUIREMENTS.md](REQUIREMENTS.md#rendimiento).

Qué señal llega en cada caso [V]:

| Situación | `occlusionState` de la ventana | Otra señal |
|---|---|---|
| Sesión bloqueada | Deja de ser visible a los 0,3 s | — |
| App a pantalla completa | Deja de ser visible | `isOnActiveSpace` pasa a `false` |
| Pantalla apagada sin bloqueo | **No cambia** | `NSWorkspace.screensDidSleepNotification` |

**`TimelineView` tampoco sirve para un texto que cambia una vez por minuto.** Con un calendario propio, con un instante por cambio, la isla gastaba un 1,127 % de CPU y despertaba 20,2 veces por segundo. Con una tarea que duerme hasta el siguiente cambio, 0,011 % y 0,2. Sin temporizador, 0,017 % y 0,2. Tandas de 20 y 25 s, en `measure` y sin mascota. [V]

Con la barra de menús a la vista, la lista de ventanas incluye la suya: capa 24, dueño "Window Server", a lo ancho de la pantalla y 34 pt de alto. [V] Cuando se oculta sola debería faltar o quedar fuera de la pantalla. [H] Se comprueba con V1.10.

Tras 7 h 49 min de reposo real, la ventana estaba en su sitio 0,1 s después de despertar. [V]

### Lo que cuesta dibujar

Las animaciones de Core Animation las ejecuta WindowServer, el proceso de macOS que compone la pantalla. **Su gasto no aparece en el de la app, y es mayor.** Se lee sin permisos con `ps -o time= -p $(pgrep -x WindowServer)`.

Panel de prueba con el dibujo de Milo, la pantalla quieta y tandas de 7 segundos. La última fila es la app real [V]:

| Cambios de dibujo por segundo | CPU de WindowServer, en % de un núcleo |
|---|---|
| Ninguno | 0,7 |
| 1 | 1,3 |
| 2 | 1,7 |
| 4 | 2,5 |
| 8 | 4,5 |
| 16 | 7,5 |
| 60, deslizándose sin saltos | 17,6 |

- **Cada cambio por segundo suma cerca de medio punto**, y algo menos a 60. Es lo único que se ha visto influir.
- Un paso repetido en una animación discreta también cuenta, aunque el dibujo sea el mismo. Al quitarlos, Milo sentado bajó del 2,3 al 1,9 %.
- No influyen el máximo de fps que se pide en `preferredFrameRateRange` ni el tamaño de la ventana.
- Si los cambios los hace la app, WindowServer gasta lo mismo y además la app despierta.
- La isla oculta no suma nada.
- Si ya hay otra cosa moviéndose en pantalla, Milo suma algo menos.

Apple lo avisa: cada vez que una app dibuja, la CPU, la GPU y la pantalla tienen que estar activas ([Energy Efficiency Guide](https://developer.apple.com/library/archive/documentation/Performance/Conceptual/power_efficiency_guidelines_osx/UsingEfficientGraphics.html)). [D]

Para repetir la medida, la pantalla tiene que estar quieta de verdad: un terminal escribiendo ya la falsea.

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

Es el coste de la app. El de WindowServer no se distinguió entonces del ruido; medido después con la pantalla quieta, sí cuenta, y depende de los cambios por segundo ([lo que cuesta dibujar](#lo-que-cuesta-dibujar)).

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

Lo que la app entrega a macOS sí es exacto: con el compositor real, dibujando en memoria, cada píxel de arte sale como un cuadrado de 3 × 3 píxeles de un solo color, también a mitad de un paseo y reflejado. [V] Milo avanza en píxeles enteros de arte para no salirse nunca de esa rejilla. `-PetSmooth YES` lo desliza, para comparar en S2.

## 13. Cursor cerca de Milo

| Opción | Decisión |
|---|---|
| `NSTrackingArea` alrededor de Milo y, con el cursor dentro, leer `NSEvent.mouseLocation` a 5 Hz | **Elegida.** macOS avisa al entrar y al salir, también sobre lo transparente [V]. Cada lectura cuesta 0,4 µs [V]. Con el cursor parado baja a 1 Hz, y fuera no hay ninguna |
| La misma área, con avisos de movimiento (`.mouseMoved`) | Descartada. [H] No se ha podido comprobar que lleguen sobre lo transparente, y despertarían la app con cada movimiento |
| Leer a 5 Hz siempre que Milo esté despierto | Descartada: despierta la app aunque el cursor esté lejos |
| Monitor global de `mouseMoved` | Descartada: despierta la app con cada movimiento en cualquier sitio |

El área existe solo con Milo quieto y despierto. Dormido, solo cubre su dibujo, para las caricias. Andando, oculto o en pausa no hay área ni lecturas.

---

## 13 bis. Entender fechas escritas

`NSDataDetector` [V], sin red y con el Mac en inglés:

| Frase | Resultado |
|---|---|
| "mañana a las 9", "lunes a las 5 de la tarde", "tomorrow at 9", "friday 5pm", "5 de enero" | Bien, en los dos idiomas |
| "a las 10:42", a las 11 de la mañana | Las 22:42 de hoy: toma la más cercana por delante |
| "mañana llamar a las 9" | Dos trozos sueltos. Juntos en una frase sí los entiende |
| "at 8", "noon", "mediodía" | Nada. Escritos como "at 8:00" y "12:00 pm", sí |
| "en 20 minutos", "cada lunes" | No las duraciones, y de la repetición solo el día |
| "9am", a las 11 de la mañana | Las 9 de hoy, que ya han pasado: hay que sumar un día |

`ReminderPhrase` añade lo que falta, con más de 50 frases de prueba.

## 14. Desarrollo sin Xcode

| Necesidad | Sin Xcode [V] |
|---|---|
| Compilar SwiftUI, AppKit, `@Observable`, Liquid Glass | Sí, con SwiftPM. En macOS 27, con el SDK de macOS 26 ([sección 15](#15-macos-27)) |
| Pruebas | Swift Testing sí, con rutas explícitas (abajo). No hay XCTest |
| Autocompletado en VS Code | `sourcekit-lsp` incluido, con la extensión `swiftlang.swift-vscode` |
| Depuración en VS Code | `lldb-dap` incluido, **sin probar**. El modo desarrollador está desactivado: macOS pedirá la contraseña, o se activa con `sudo DevToolsSecurity -enable`. El `.vscode/launch.json` que genera la extensión lanza el ejecutable suelto, sin `Info.plist` ni recursos: hay que apuntarlo a `build/PetNotch.app` antes de usarlo |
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

Para probar también la app, y no solo la lógica, basta con `@testable import ProjectIsland`: SwiftPM permite importar un ejecutable. En release hace falta además `-Xswiftc -enable-testing`. `scripts/test.sh` pone todas las opciones. [V]

**Ver sin pantalla.** Dos vías públicas permiten comprobar lo dibujado, sin permisos ni capturas [V]:

- `ImageRenderer` convierte una vista SwiftUI en imagen.
- `CARenderer` ejecuta el compositor real de Core Animation sobre una textura, en el instante que se le pida. `CALayer.render(in:)` no vale: ignora el filtro de ampliación y las animaciones.

No sustituyen a mirar: el notch, el escalado de la pantalla y la sensación del movimiento siguen siendo cosa de una persona.

**No usar `Bundle.module`.** Dentro de un `.app` busca en una ruta incorrecta y recurre a la ruta absoluta de compilación. Funciona en tu Mac y se cierra con un error fatal en cualquier otro. [V] Copiar los recursos a `Contents/Resources` y usar `Bundle.main`.

**Fallo del compilador con clases y funciones asíncronas.** Con `.defaultIsolation(MainActor.self)`, destruir un objeto fuera del hilo principal se pospone hasta volver a él. En release, Swift 6.3.3 puede guardar ese objeto en la pila de la tarea, y cuando por fin se destruye esa memoria ya no es suya: la app se cierra con `SIGBUS`. [V] Le pasó a una prueba, no a la app: su binario no tiene ningún objeto así. Para evitarlo:

- No crear y soltar un objeto propio dentro de una función `async`.
- Lo que no guarde nada propio, que sea `struct`, como `SettingsStore`.
- Ejecutar las pruebas también en release: en debug no se nota.

**Firma según configuración.** SwiftPM añade a los binarios de debug el permiso `get-task-allow`, necesario para depurar. `build-app.sh` lo conserva al firmar. En release no existe, como exige la notarización. [V]

Xcode 27 exige macOS 26.6 o posterior [T], que ya tienes. No hace falta para el MVP; sí conviene para Instruments en la fase de rendimiento.

## 15. macOS 27

macOS 27 se publicó en septiembre de 2026 [T]; este Mac sigue en 26.6. Nada se ha probado en 27. Al actualizar, revisar:

- Botón nativo junto al notch: posible solapamiento.
- Accesibilidad renombrada y endurecida en 27.3.
- Con el SDK 27, los menús ocultan por defecto sus iconos ([notas de Apple](https://developer.apple.com/documentation/macos-release-notes/macos-27-release-notes)). [D]
- Repetir la prueba de clics (4.1).

**Sin Xcode, el SDK de macOS 27 no compila SwiftUI.** Ahí `@State` es una macro ([notas de Apple](https://developer.apple.com/documentation/macos-release-notes/macos-27-release-notes)) [D], y la pieza que la entiende, `libSwiftUIMacros.dylib`, no viene en las Command Line Tools, solo en Xcode. Toda vista con `@State` falla así:

```
external macro implementation type 'SwiftUIMacros.StateMacro' could not be found for macro 'State()'; plugin for module 'SwiftUIMacros' not found
```

Esas mismas herramientas traen también el SDK de macOS 26, donde `@State` no es una macro. `scripts/sdk.sh` lo elige cuando falta la pieza, y lo cargan todos los scripts que compilan. Si se llama a `swift build` a mano en macOS 27, hay que cargarlo antes: `source scripts/sdk.sh`.

**El mismo SDK exige que un `Shape` no dependa del hilo principal.** Con `.defaultIsolation(MainActor.self)` hay que escribir `nonisolated struct`, o falla con `conformance of 'IslandShape' to protocol 'Shape' crosses into main actor-isolated code`.

**La barra de menús ya no dice dónde está cada icono.** Hasta macOS 26 cada uno es una ventana en el nivel 25, y con eso `MenuBarGap` sabe cuánto sitio hay a la derecha del notch. En macOS 27 la barra es una sola ventana ([Ice](https://github.com/jordanbaird/Ice/issues/954), [murmur](https://github.com/georgenijo/murmur-app/pull/800)) [T]; en un Mac de GitHub con la 27.0.1 el hueco sale 0, como si no hubiera sitio. Consecuencias con un notch de verdad: el ala derecha no sale, así que el temporizador enseña su icono y no los minutos, y la mascota solo usa el lado izquierdo. Con uno dibujado no pasa: los datos van dentro, y a cada lado se usan 50 pt sin mirar.

Por decidir, al pasar a macOS 27:

| Opción | A favor | En contra |
|---|---|---|
| Permiso de Accesibilidad, que sí da la posición de los iconos | Exacto | Es un permiso muy amplio, y hoy la app no pide ninguno para funcionar |
| Poner el dato a la izquierda, junto al icono | Sin permisos | Puede tapar menús largos mientras dure |
| Medir hasta el icono de la propia app | Sin permisos | Los de apps abiertas después pueden quedar más a la izquierda, y se taparían |

Lo de compilar lo comprueba en cada cambio `.github/workflows/mac-ci.yml`, que instala la app en Macs de GitHub con macOS 26 y 27, con y sin Xcode.

## 16. Proyectos de referencia

| Proyecto | Licencia | Uso permitido |
|---|---|---|
| [DynamicNotchKit](https://github.com/MrKai77/DynamicNotchKit) | MIT | Consultar y reutilizar con atribución |
| [NotchDrop](https://github.com/Lakr233/NotchDrop) | MIT | Igual. Referencia para Drag & Drop |
| [volumeHUD](https://github.com/dannystewart/volumeHUD) | MIT | Igual |
| [mediaremote-adapter](https://github.com/ungive/mediaremote-adapter) | BSD-3 | Integrable con atribución |
| [boring.notch](https://github.com/TheBoredTeam/boring.notch) | **GPL-3.0** | **No copiar código**: obligaría a publicar el proyecto bajo GPL |

## 17. Spikes

Lo que no se podía dar por hecho al escribir la investigación. Los pasos que necesitan a una persona están en [VALIDATION.md](VALIDATION.md).

| ID | Pregunta | Estado | Si falla |
|---|---|---|---|
| S1 | ¿Se ve sobre apps a pantalla completa, y cómo se detecta? | **Resuelto** (sección 3): se oculta con `.fullScreenNone` | — |
| S2 | ¿Se ve bien Milo a 1,5 pt por píxel? | Pendiente de una persona: V4.2 | 2 pt, o arte más simple |
| S3 | ¿El cristal se ve correcto en un panel no principal? | Pendiente de una persona: V2.6. Mientras, tarjetas de color sólido | Se quedan así |
| S4 | ¿El panel no activable recibe hover, clics, teclado y arrastres? | **Resuelto** para hover, clics (4.4) y teclado (4.5). El arrastre, en F8 | — |
| S5 | ¿Qué ocurre en modos 16:10 y con monitor externo? | Pendiente de una persona: V1.4, V1.5 y V1.9 | Desactivar sin notch. Desde el 2027-01-01, dibujar uno |
| S6 | ¿Llegan las notificaciones de Music y Spotify? | Casi: Music las manda y la app las entiende. Falta una canción de verdad: V8.4 | Consulta puntual por Apple Events |
| S7 | ¿Funciona la notificación privada de brillo? | Para F9 | No ofrecer brillo |
| S8 | ¿Se puede grabar sin el permiso de grabación de pantalla? | **Resuelto** (sección 7 bis): sí, con el selector de macOS | — |
