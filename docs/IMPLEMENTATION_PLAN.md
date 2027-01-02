# Plan de implementación

Las fases van en orden. Cada una termina con la app funcionando y sus criterios superados. No se empieza una con la anterior a medias.

| Fase | Código y pruebas automáticas | Validación en tu pantalla |
|---|---|---|
| F0 y F1 | Hechas | Pendiente |
| F2 a F5 | Hechas el 2026-12-23 | Pendiente |
| F6 | Ajustes, arranque automático, icono e idiomas, hechos el 2026-12-23 | Pendiente |
| U1 a U4, integración con Windows | Hechas el 2026-12-24. Plan en [INTEGRATION_PLAN.md](INTEGRATION_PLAN.md) | Pendiente |
| U5, grabar la pantalla | Hecha el 2026-12-24 | Pendiente |
| F7 | Es U4 | Pendiente |
| F8 y F9 | Sin empezar | — |

F2 a F5 se adelantaron por encargo, sin esperar a la validación de F1. Ninguna fase está cerrada hasta que confirmes lo tuyo en [VALIDATION.md](VALIDATION.md).

```
F0 Base ─► F1 Ventana ─┬─► F2 Estados ─► F3 Volumen y batería ─┐
                       └─► F4 Milo visible ─► F5 Milo vivo ────┴─► F6 Ajustes y cierre = MVP
MVP ─► F7 Multimedia ─► F8 Archivos ─► F9 Opcionales
```

F2–F3 y F4–F5 son independientes. Si quieres ver a Milo antes, pueden ir primero F4 y F5.

## Decisiones tomadas

| Decisión | Resultado (2026-12-22) |
|---|---|
| Motor gráfico de Milo (D-04) | Core Animation tras `PetRenderer` |
| Identificador (D-11) | `com.yojoalabs.projectisland` |
| Arte de Milo | Provisional en F4 y F5. El definitivo, tras validar en pantalla |

---

## F0 · Base del proyecto

**Implementada el 2026-12-22. Validación manual pendiente:** V0.1 (icono), V0.2 (Salir) y V0.3 (foco), en [VALIDATION.md](VALIDATION.md#f0--base).

Consumo base, en release y sin ventanas: 0,01 % de CPU, 0,3 despertares/s y 9,8 MB. Se midió con la sesión bloqueada.

- `git init` y `.gitignore`.
- `Package.swift` con los tres targets y los de pruebas.
- `scripts/build-app.sh`: compila, monta el `.app`, copia `Info.plist` y recursos, y firma.
- `scripts/test.sh`: con las rutas de Swift Testing para CLT.
- `scripts/run.sh`: cierra la instancia anterior de esta app, compila y abre.
- Arranque como `.accessory` con icono de menú y "Salir".
- Instalar la extensión de Swift en VS Code.

**Hecho cuando:** los tres scripts funcionan en limpio, la app abre sin icono en el Dock y los recursos se cargan con la carpeta `.build` renombrada.

## F1 · Ventana y geometría

**Implementada el 2026-12-22. Validación manual pendiente:** V1.1 a V1.10, en [VALIDATION.md](VALIDATION.md#f1--ventana-y-geometría). S1 está resuelto: a pantalla completa se oculta sola. S5, otras resoluciones y monitores, sigue abierto.

En la primera revisión visual la isla sobresalía por la derecha. Está corregido (D-12) y V1.1 se repite: el [diagnóstico](TECHNICAL_RESEARCH.md#por-qué-sobresalía-la-isla) explica la causa.

- `NotchGeometry` y sus pruebas: equipo real, sin notch, pantalla con origen distinto de cero.
- `ScreenMonitor`: cambios de pantalla, reposo y Spaces.
- `OverlayPanel` con un rectángulo negro oculto tras el notch.
- `MenuBarGap`: hueco libre a la derecha, con valor de reserva.
- `scripts/diagnose.swift`: posición, clics, foco y consumo, medidos desde fuera de la app.
- **Spikes S1 y S5.**

**Hecho cuando:** no se ve borde en dos resoluciones, los clics pasan alrededor, el foco no cambia y sobrevive a un ciclo de reposo.

## F2 · Estados y animación

**Implementada el 2026-12-23. Validación manual pendiente:** V2.1 a V2.6, en [VALIDATION.md](VALIDATION.md#f2--estados-y-animación).

- `ActivityArbiter`, `IslandState` e `IslandLayout`, con pruebas de prioridad, caducidad y medidas.
- Forma animable, tokens y transiciones interrumpibles.
- El hueco derecho se mide al mostrar el ala, no antes: cambia mientras los iconos se deslizan.
- Cursor y clic, también en la primera fila de la pantalla ([investigación, 4.1](TECHNICAL_RESEARCH.md#41-clics-el-hallazgo-más-importante)).
- Reducir movimiento y Aumentar contraste. Nada es transparente, así que Reducir transparencia no cambia nada.
- **S4**, resuelto para cursor y clics: hace falta un área de seguimiento propia. Arrastrar archivos queda para F8.
- **S3**, el cristal, sigue abierto: solo se juzga mirando. Mientras, tarjetas de color sólido.

**Hecho cuando:** 50 aperturas y cierres rápidos sin saltos, y PERF-01 y PERF-05 superados. *La prueba automática y PERF-01 pasan. Faltan los tirones a la vista: V2.1 y V2.3.*

## F3 · Volumen y batería

**Implementada el 2026-12-23. Validación manual pendiente:** V3.4 a V3.6, en [VALIDATION.md](VALIDATION.md#f3--batería-y-temporizador).

- `IslandModule`, `ModuleRegistry` y `ModuleContext`. Un módulo que falla se desactiva y el menú dice por qué.
- ~~Volumen.~~ Hecho y retirado después: duplicaba lo que ya hace macOS (D-25).
- Batería: avisos de IOKit, sin sondeo. Una vez al conectar, al quitar, y al cruzar el 20 % y el 10 %.
- El menú de la app enciende y apaga cada uno.

**Hecho cuando:** BAT-01 y BAT-02 superados. *La lógica tiene pruebas. Falta ver los avisos con el cargador de verdad.*

### Añadidos por encargo · 2026-12-23

- Tiempo de batería al pasar el cursor.
- Módulo de temporizador.
- Módulo de avisos de tareas, con Claude Code como primer uso.
- Se retira el volumen, que duplicaba lo que ya hace macOS.

Falta validarlos: de V3.7 a V3.9.

## F4 · Milo visible

**Implementada el 2026-12-23. Validación manual pendiente:** V4.1 a V4.3, en [VALIDATION.md](VALIDATION.md#f4--milo-visible).

- `PetManifest`, `PetAssetManager` y validación.
- Arte provisional y original en `Art/Milo/`, dibujado como texto. `scripts/make-sprites.swift` lo convierte en PNG con el formato definitivo.
- `CALayerPetRenderer`, en una segunda ventana.
- `PetZone` y `PetStage`, con pruebas.
- **S2**, abierto: a 1,5 pt por píxel sale nítido en el compositor de macOS, pero el tamaño y el movimiento los decides tú.

**Hecho cuando:** Milo camina de un lado a otro pasando tras el notch, sin bloquear clics fuera de su rectángulo, PERF-02 está superado y **validas en tu pantalla la nitidez, la escala y las animaciones**. *Falta solo lo último.*

## F5 · Milo vivo

**Implementada el 2026-12-23. Validación manual pendiente:** V5.1 a V5.5, en [VALIDATION.md](VALIDATION.md#f5--milo-vivo).

- `PetStateMachine` y `PetPersonality`, con pruebas de todas las transiciones y semilla fija.
- `PetEngine`: un único aviso pendiente, sin bucle por fotograma.
- `PetInteractionManager`: mirada, clic, doble clic, caricia y menú.
- Pausa en reposo, sesión bloqueada, pantalla completa e isla abierta.
- El menú de la app lo apaga, lo esconde una hora y regula su actividad.

**Hecho cuando:** se cumple la [aceptación de Milo](LIVING_PETS.md#aceptación-del-mvp), salvo el arte definitivo y los ajustes, y **validas el comportamiento en tu pantalla**. Con eso se cierra la especificación del arte definitivo.

## F6 · Ajustes y cierre del MVP

**Empezada por encargo el 2026-12-23. Validación manual pendiente:** de V6.1 a V6.5.

- ~~Ventana de Ajustes: Isla, Mascota y General.~~ Hecha.
- ~~Arranque automático.~~ Hecho, sin probar con un inicio de sesión real.
- Arte definitivo de Milo, según lo validado en F4 y F5.
- ~~Icono de la app.~~ Hecho con `scripts/make-icon.swift`, a partir del dibujo de Milo. Falta que lo valides (V6.4).
- ~~App en inglés y español.~~ Hecha. Falta V6.5.
- Prueba de 24 h y revisión de fugas con `leaks` y `footprint`.
- Recomendado: instalar Xcode para usar Instruments.

- ~~Instalador.~~ `scripts/install.sh`, que compila en cada Mac. Falta V6.6.
- ~~Código abierto.~~ Publicado el 2026-12-23 como PetNotch, con licencia MIT.

**Hecho cuando:** todos los requisitos **M** están superados.

---

## F7 · Multimedia

**Programada el 2026-12-24 como U4.** Falta oírla con una canción de verdad: V8.4.

- ~~Módulo de Music y Spotify, y estado DANCE.~~ Hecho.
- Sin ecualizador: la música no ocupa las alas (D-40).
- Sin certificado estable: el permiso no sobrevive a una actualización, y macOS vuelve a preguntar (D-41).

**Hecho cuando:** MED-01 a 03 superados.

## F8 · Archivos

- Estantería con entrada y salida por arrastre. Estado DRAGGED de Milo.

**Hecho cuando:** SHF-01 superado con Finder, Safari y Fotos.

## F9 · Opcionales

Cada una es independiente y se decide por separado: dibujo propio para RUN, brillo (**spike S7**) y Now Playing universal. ~~Cápsula en pantallas sin notch:~~ hecho el 2027-01-01, como un notch dibujado.

Las privadas exigen aviso en Ajustes, desactivadas por defecto y prueba de fallo simulado.

---

## Riesgos

| # | Riesgo | Prob. | Impacto | Mitigación |
|---|---|---|---|---|
| R1 | Tapar iconos o menús de la barra | Alta | Alto | Hueco medido, ala izquierda mínima, anchos configurables |
| R2 | Una actualización cambia el paso de clics, que no está documentado | Media | Alto | Prueba de regresión en cada versión de macOS |
| R3 | El pixel art no se ve nítido en resolución escalada | Alta | Medio | S2 antes de producir el arte definitivo |
| R4 | El arte de Milo no llega o es inconsistente | Media | Alto | Motor con arte provisional; especificación cerrada |
| R5 | Cambios al pasar a macOS 27 | Alta | Medio | Lista de revisión en la investigación, sección 15 |
| R6 | Apple cierra las vías privadas | Media | Bajo | Nada del MVP depende de ellas |
| R7 | Milo distrae o molesta | Media | Medio | Actividad regulable y ocultar a un clic |
| R8 | Liquid Glass no luce sobre negro | Media | Bajo | S3 y alternativa sólida |
| R9 | Permisos perdidos al recompilar | Segura | Bajo | Solo afecta a los botones de la música y al micrófono: macOS vuelve a preguntar |

## Estrategia de pruebas

| Nivel | Qué | Cómo |
|---|---|---|
| Automático | Lógica, módulos, ventanas, clics en los controles y dibujo en memoria, píxel a píxel | Swift Testing, en cada cambio, en debug y en release |
| Diagnóstico | Posición, clics que pasan, foco y consumo, con la app abierta | `scripts/diagnose.swift`, en cada fase |
| Manual | Aspecto, cursor, Spaces, resoluciones, monitores, teclas y cargador | Guion por fase. Lo haces tú: Claude Code no ve la pantalla |
