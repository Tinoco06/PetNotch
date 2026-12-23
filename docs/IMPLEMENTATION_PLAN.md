# Plan de implementación

Las fases van en orden. Cada una termina con la app funcionando y sus criterios superados. No se empieza una con la anterior a medias.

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

- `NotchGeometry` y sus pruebas: equipo real, sin notch, pantalla con origen distinto de cero.
- `ScreenMonitor`: cambios de pantalla, reposo y Spaces.
- `IslandPanel` con un rectángulo negro alineado al notch.
- `MenuBarGap`: hueco libre a la derecha, con valor de reserva.
- Herramienta de diagnóstico para la prueba de clics.
- **Spikes S1 y S5.**

**Hecho cuando:** no se ve borde en dos resoluciones, los clics pasan alrededor, el foco no cambia y sobrevive a un ciclo de reposo.

## F2 · Estados y animación

- `ActivityArbiter` e `IslandState` con pruebas de prioridad y caducidad.
- Forma animable, tokens y transiciones interrumpibles.
- Hover, clic y salida.
- Reducir movimiento, transparencia y contraste.
- **Spikes S3 y S4.**

**Hecho cuando:** 50 aperturas y cierres rápidos sin saltos, y PERF-01 y PERF-05 superados.

## F3 · Volumen y batería

- `IslandModule`, `ModuleRegistry` y `ModuleContext`.
- Módulos de volumen y batería.

**Hecho cuando:** VOL-01 a 03 y BAT-01 a 02 superados. Comprobar además que el segundo módulo se añadió sin tocar `Shell/` salvo la línea de registro.

## F4 · Milo visible

- `PetManifest`, `PetAssetManager` y validación.
- Spritesheets provisionales en PNG, con el formato definitivo.
- `PetPanel` y `CALayerPetRenderer`.
- `PetZone` con pruebas.
- **Spike S2.** Es el momento de decidir escala y zona.

**Hecho cuando:** Milo camina de un lado a otro pasando tras el notch, sin bloquear clics fuera de su rectángulo, PERF-02 está superado y **validas en tu pantalla la nitidez, la escala y las animaciones**.

## F5 · Milo vivo

- `PetStateMachine` y `PetPersonality` con pruebas de todas las transiciones y semilla fija.
- `PetEngine`: programa el siguiente cambio sin bucle por fotograma.
- `PetInteractionManager`: mirada, clic, doble clic, caricia y menú.
- Pausa en reposo, pantalla completa e isla abierta.

**Hecho cuando:** se cumple la [aceptación de Milo](LIVING_PETS.md#aceptación-del-mvp), salvo el arte definitivo y los ajustes, y **validas el comportamiento en tu pantalla**. Con eso se cierra la especificación del arte definitivo.

## F6 · Ajustes y cierre del MVP

- Ventana de Ajustes: General, Módulos y Mascota.
- Arranque automático.
- Arte definitivo de Milo, según lo validado en F4 y F5.
- Icono de la app (`iconutil`).
- Prueba de 24 h y revisión de fugas con `leaks` y `footprint`.
- Recomendado: instalar Xcode para usar Instruments.

**Hecho cuando:** todos los requisitos **M** están superados.

---

## F7 · Multimedia

- Certificado de firma local estable, antes de pedir permisos.
- **Spike S6.**
- Módulo de Music y Spotify. Evento `playbackChanged` y estado DANCE.

**Hecho cuando:** MED-01 a 03 superados y el permiso sobrevive a una recompilación.

## F8 · Archivos

- Estantería con entrada y salida por arrastre. Estado DRAGGED de Milo.

**Hecho cuando:** SHF-01 superado con Finder, Safari y Fotos.

## F9 · Opcionales

Cada una es independiente y se decide por separado: RUN y HIDDEN, brillo (**spike S7**), Now Playing universal, y cápsula en pantallas sin notch.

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
| R9 | Permisos perdidos al recompilar | Alta | Medio | Certificado estable antes de F7 |

## Estrategia de pruebas

| Nivel | Qué | Cómo |
|---|---|---|
| Automático | Geometría, arbitraje, FSM, zona, manifiesto | Swift Testing, en cada cambio |
| Diagnóstico | Clics y consumo | Herramienta de F1, en cada fase |
| Manual | Aspecto, hover, Spaces, pantalla completa, reposo | Guion por fase. Lo haces tú: Claude Code no ve la pantalla |
