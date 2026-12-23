# Informe de la misión nocturna

Del 22 al 23 de diciembre de 2026. Encargo: F1 estable, núcleo de la isla, volumen y batería, motor de Living Pets y Milo animado, sin commits.

**Resultado:** los cinco objetivos están programados, probados y en marcha. Nada está validado a la vista: eso te toca a ti, y F1 sigue sin aprobar.

**La noche rindió poco.** El Mac funcionaba con batería y entró en reposo a las 00:23. No despertó hasta las 08:12, así que casi todo se hizo por la mañana. Para la próxima, déjalo con el cargador puesto.

## 1. Estado inicial

- Un commit, `5f9f7a2`, con F0. F1 estaba terminada, sin commit y pendiente de que confirmes la corrección del borde derecho.
- 15 pruebas pasaban en debug y en release, y `diagnose.swift` no daba fallos.
- En reposo: 0,009 % de CPU, 0,2 despertares por segundo y 12,1 MB.
- La isla solo tenía un estado, oculta tras el notch. No había módulos ni mascota.

## 2. Trabajo realizado

1. Copia de seguridad del árbol de trabajo y repetición de las pruebas de F1.
2. Dos dudas técnicas resueltas antes de programar: qué ocurre a pantalla completa (S1) y cómo recibir el cursor y los clics en una ventana que nunca está activa (S4).
3. F2: estados, transiciones, cursor y accesibilidad.
4. F3: contrato de módulos, volumen y batería.
5. F4: arte provisional, carga y validación del arte, dibujo y zona de paseo.
6. F5: comportamiento, gestos, pausas y menú de Milo.
7. Medición del consumo de cada estado, y de lo que le cuesta a macOS dibujar a Milo.
8. Revisión final de código y documentos. Encontró diez puntos flojos, ya corregidos: los diez primeros de la sección 8.
9. Documentación al día.

## 3. Archivos creados

| Carpeta | Archivos |
|---|---|
| `Sources/IslandCore/` | `Activity`, `ActivityArbiter`, `IslandLayout`, `IslandState` |
| `Sources/PetCore/` | `PetManifest`, `PetPersonality`, `PetState`, `PetStateMachine`, `PetZone`, `SeededGenerator` |
| `Sources/ProjectIsland/App/` | `Demo`, `StatusMenu` |
| `Sources/ProjectIsland/Shell/` | `Alarm`, `ModuleAPI`, `ModuleRegistry`, `OverlayPanel`, `PointerTracker` |
| `Sources/ProjectIsland/UI/` | `IslandModel`, `IslandShape`, `MenuAction`, `Percent` |
| `Sources/ProjectIsland/Modules/` | `Volume/` (tres archivos) y `Battery/` (cuatro) |
| `Sources/ProjectIsland/Pets/` | `PetHost`, `PetEngine`, `PetStage`, `PetAnimator`, `PetRenderer`, `CALayerPetRenderer`, `PetInteractionManager`, `PetAssetManager`, `PetMenu`, `PetDemo` |
| `Sources/ProjectIsland/Settings/` | `SettingsStore` |
| `Art/Milo/` | Los dibujos, como texto editable, y la paleta |
| `Resources/Pets/Milo/` | Cinco tiras PNG y `manifest.json` |
| `Tests/` | `ProjectIslandTests/` entera, y siete archivos más en `IslandCoreTests/` y `PetCoreTests/` |
| `scripts/` | `make-sprites.swift` |
| `docs/` | `CHANGELOG.md` y este informe |

## 4. Archivos modificados

- **Código:** `Package.swift`, `NotchGeometry`, `AppDelegate`, `DebugOptions`, `IslandController`, `ScreenMonitor`, `DesignTokens`, `IslandView` y `NotchGeometryTests`.
- **Scripts:** `build-app.sh`, `run.sh`, `test.sh` y `diagnose.swift`.
- **Documentos:** `CLAUDE.md` y todos los de `docs/`.
- **Retirados por mí:** `IslandPanel.swift`, sustituido por `OverlayPanel.swift`, y `PetCore.swift`, que solo tenía un comentario.

No se ha tocado ningún archivo tuyo.

## 5. Funcionalidades implementadas

| Objetivo | Qué hace |
|---|---|
| Isla integrada en el notch | Oculta en reposo. Se aparta a pantalla completa, y vuelve sola |
| Interfaz expandible | Vistazo al dejar el cursor encima, panel con un clic, cierre al salir. Todo se puede interrumpir |
| Volumen y batería | Avisos cuando algo cambia y tarjetas en el panel. Sin sondeo y sin permisos |
| Living Pets Engine | Las siete piezas del encargo. El dibujo está tras un protocolo, así que SpriteKit cabría sin tocar el resto |
| Milo | Respira, parpadea, anda, juega, duerme, mira al cursor y responde a clics y caricias |

RUN y HIDDEN ya se usan, para esconderse al abrir la isla. DANCE y DRAGGED están programados y probados, pero esperan a tener dibujo.

Se controla todo desde el icono de la barra de menús. La ventana de Ajustes y el arranque automático son de F6 y no se han empezado.

## 6. Pruebas ejecutadas y resultados

| Comprobación | Resultado |
|---|---|
| Pruebas automáticas, en debug y en release | Pasan las 172, en 31 grupos. Al empezar había 15 |
| `diagnose.swift`, con la app abierta en tu escritorio | Sin fallos. La isla queda 2 pt o más por dentro del notch, responde en la primera fila y deja pasar los clics en los 1865 puntos de alrededor. Milo solo los recibe sobre su dibujo |
| Dibujo de Milo con el compositor de macOS, en memoria | Cada fotograma coincide con el original, y cada píxel de arte sale como un cuadrado limpio de 3 × 3 píxeles |
| Clics en los controles, entregados directamente a las ventanas | Abren la isla, silencian, arrastran la barra y sobresaltan a Milo |
| Pantalla completa | El registro muestra que se oculta y vuelve cada vez, durante tu uso normal |
| Reposo largo, con la versión de F1 | Tras 7 h 49 min dormido, la ventana estaba en su sitio 0,1 s después de despertar |
| Resistencia: 600 aperturas de la isla, 600 arranques de Milo y 3000 gestos seguidos | La memoria sube al principio y se queda ahí: menos de 1 MB más en los últimos 500 ciclos |

**Lo que estas pruebas no demuestran:** cómo se ve, si se mueve con fluidez, ni que las teclas de volumen, el cargador y tu cursor lleguen como se espera.

## 7. Rendimiento medido

En la configuración `measure`, que es release con las opciones de prueba. Tandas de 15 y 20 segundos. Se muestra la peor de cada situación.

| Situación | CPU | Despertares/s | Memoria | Límite |
|---|---|---|---|---|
| Isla en reposo, sin Milo | 0,01 % | 0,2 | 13,0 MB | 0,1 % · 3 · 30 MB |
| Isla abierta | 0,07 % | 0,2 | 15,6 MB | 0,1 % · 3 · 30 MB |
| Abrir y cerrar la isla sin parar | 3,5 % | 57 | 15,3 MB | Solo mientras dura |
| Milo quieto | 0,03 % | 0,4 | 14,0 MB | 0,5 % · 12 · 40 MB |
| Milo andando | 0,11 % | 4,7 | 14,0 MB | 0,5 % · 12 · 40 MB |
| Milo jugando | 0,05 % | 1,2 | 14,2 MB | 0,5 % · 12 · 40 MB |
| Milo dormido | 0,01 % | 0,3 | 14,1 MB | 0,1 % · 3 · 40 MB |
| Todo junto, vida normal | 0,03 % | 0,3 | 14,2 MB | 0,5 % · 12 · 40 MB |

En reposo gasta lo mismo que en F1, con 0,9 MB más.

Con la sesión bloqueada, dos tandas de 30 segundos: 0,009 % de CPU y 0,3 despertares/s como mucho. Cumple PERF-04 (0,05 % · 1).

Sin medir: el cursor moviéndose cerca de Milo, porque hace falta una persona (V5.1).

### Lo que le cuesta a macOS

**Las cifras de arriba son solo de la app.** A Milo lo dibuja WindowServer, un proceso de macOS, y ahí gasta más. Con la pantalla quieta, en % de un núcleo:

| Situación | Al medirlo | Después de mejorarlo |
|---|---|---|
| Sin la app | 0,7 % | |
| Solo la isla | 0,6 % | |
| Milo dormido | 1,7 % | 1,4 % |
| Milo sentado | 2,3 % | 1,9 % |
| Milo jugando | Sin medir | 3,6 % |
| Milo andando | 7,4 % | 3,9 % |
| Milo andando, si se deslizara (`-PetSmooth YES`) | 17,6 % | |

La isla no cuesta nada. Milo sí, porque cada cambio de su dibujo obliga a recomponer la pantalla ([detalle](TECHNICAL_RESEARCH.md#lo-que-cuesta-dibujar)). Las mejoras son dos: da 8 pasos por segundo y no 16, y no repite fotogramas iguales.

Con el reparto de tiempo de la actividad Normal sale una media del 1,8 %: algo más de un punto por encima de no tener la app. Es un cálculo, no una medida.

## 8. Problemas encontrados

| Problema | Qué se hizo |
|---|---|
| Un aviso que caducaba justo mientras se dibujaba no se iba nunca | Corregido, con prueba |
| Un módulo no podía enseñar nada durante su arranque | Corregido, con prueba |
| El primer aviso del cargador se perdía si la primera lectura coincidía con el valor inicial | Corregido, con prueba |
| macOS podría no responder al leer la batería, y la app se cerraría | Corregido |
| "Aumentar contraste" no aclaraba el texto secundario | Corregido, con prueba |
| La barra de volumen solo se podía pulsar en 16 pt de alto | Corregido: 28 pt, con prueba |
| Milo dependía, para ver el cursor, de un aviso de macOS que no se ha podido comprobar en ventanas transparentes | Ahora se apoya solo en avisos comprobados, con prueba |
| Cada ejecución de las pruebas dejaba archivos vacíos en tu carpeta de preferencias | Corregido. Usan ajustes en memoria |
| Una prueba se cerraba en release por un fallo del compilador de Swift | Localizado y evitado. Está explicado en la [investigación](TECHNICAL_RESEARCH.md#14-desarrollo-sin-xcode). La app no estaba afectada |
| Un trozo de tabla antigua en la investigación contradecía la decisión actual | Borrado |
| Al andar, Milo hacía redibujar la pantalla el doble de lo necesario, y los pies resbalaban un píxel | Corregido: avanza con cada fotograma, con prueba |
| Los fotogramas repetidos de Milo también hacían redibujar la pantalla | Corregido: se juntan, con prueba |
| La investigación decía que dibujar no costaba nada apreciable | Era falso. Medido y corregido: está en la sección 7 |
| `diagnose.swift --consumo` se cerraba de golpe si la app se cerraba a la mitad | Corregido: lo explica |
| Milo saltaba a su destino si se le interrumpía nada más echar a andar | Corregido, con prueba |
| Milo dormía el 80 % del tiempo y el ajuste de actividad apenas se notaba | Reajustado: 57 % en Normal, 82 % en Tranquilo y 38 % en Activo |
| Leer la barra de menús cada 5 s era lo más caro de Milo | Ahora, cada 30 s como mucho |

Limitaciones que siguen ahí, en [CHANGELOG.md](CHANGELOG.md#limitaciones). La que más puedes notar: **Milo captura los clics que caen justo encima de él**.

## 9. Decisiones pendientes

1. **¿Apruebas F1?** Falta tu respuesta a V1.1: si ya no se ve nada rojo a la derecha del notch.
2. **Cristal o color sólido** en las tarjetas del panel (V2.6).
3. **Tamaño y movimiento de Milo:** a pasitos o deslizándose, que a macOS le cuesta más del cuádruple, y si 1,5 pt por píxel te convence (V4.2). De esto depende encargar el arte definitivo.
4. **Zona izquierda de Milo:** 50 pt pueden pisar algún menú. Se puede recortar o quitar (V4.3).
5. **Pantalla completa:** ahora se ocultan. También podrían verse (V1.6).
6. **Commit:** no se ha hecho ninguno. Lo razonable es hacerlo tras tu revisión visual. Si quieres uno para F1 y otro para el resto, F1 tal como estaba está en `build/antes-de-la-mision.zip`.
7. **Un límite para lo que Milo le cuesta a macOS.** Los presupuestos solo cuentan la app. Propongo 2 puntos de un núcleo como máximo, sentado o dormido: hoy son 1,2 y 0,7.

## 10. Pruebas que necesitas hacer

Están todas en [VALIDATION.md](VALIDATION.md), con sus comandos. Si solo tienes diez minutos:

| Prueba | Qué miras |
|---|---|
| V1.1 | Si el notch tapa todo el rojo |
| V2.1 y V2.2 | Si la isla crece desde el notch sin saltos, y si responde al cursor |
| V3.1 | Si aparece al usar las teclas de volumen |
| V4.1 y V4.2 | Si Milo pasa por detrás del notch sin que se le vean los pies, y si se ve nítido |
| V5.2 | Si responde a los clics |

## 11. Próximos pasos recomendados

1. Haz esas pruebas y dime qué ves. Una foto de Milo junto al notch ayuda mucho.
2. Corrijo lo que salga y, si te convence, hacemos el commit.
3. Usa la app un día normal (V5.5). Con eso ajusto los tiempos de Milo.
4. F6: ventana de Ajustes, arranque automático, icono, prueba de 24 horas y arte definitivo.

## Qué se hizo en tu Mac

- Hacia medianoche moví el cursor unos segundos, lo devolví a su sitio y abrí tres veces una ventana propia a pantalla completa, para las dudas S1 y S4.
- La app se ha cerrado y abierto muchas veces para medirla, a veces junto a una ventana de prueba con el dibujo de Milo. Durante las mediciones evité que se apagara la pantalla, unos minutos cada vez.
- Guardé una copia del proyecto antes de empezar, en `build/antes-de-la-mision.zip`. Git la ignora. Bórrala cuando no la necesites.
- Mis pruebas habían dejado 68 archivos de ajustes vacíos en `~/Library/Preferences` y 26 informes de fallo en `~/Library/Logs/DiagnosticReports`. Los he borrado.
- No se ha cambiado ningún ajuste de macOS ni se ha pedido ningún permiso.
