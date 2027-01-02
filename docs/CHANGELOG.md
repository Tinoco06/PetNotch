# Registro de cambios

Qué cambió en cada fase, con sus pruebas y resultados. Lo más reciente, arriba. El detalle de la última sesión está en [OVERNIGHT_REPORT.md](OVERNIGHT_REPORT.md).

## 1.2.0 · 2027-01-01

Tercera versión. Funciona en los Mac sin notch y se instala en macOS 27. Quien tenga la 1.1.0 la actualiza con `git pull && ./scripts/install.sh`, y conserva sus ajustes.

## Mac sin notch · 2027-01-01

En la versión 1.2.0.

### Cambia

- **Funciona en los Mac sin notch:** MacBook Neo, iMac, Mac mini, o un MacBook con la tapa cerrada y un monitor. La app dibuja uno en la pantalla principal, con las proporciones del de un MacBook Air y el alto de la barra de menús (D-47). Antes se instalaba y no se veía nada.
- Como ahí no hay cámara en medio, el temporizador, la batería y los demás datos van dentro del notch: no crece a los lados ni tapa menús.
- La mascota vive al lado, como siempre, y se esconde detrás aunque la isla esté apagada. Es algo más pequeña, porque esa barra es más baja.
- En un Mac sin batería, pasar el cursor ya no baja un recuadro vacío. El panel se abre con un clic, como siempre.
- Si alguna pantalla tiene notch, nada cambia.

### Pruebas y resultados

- 338 pruebas automáticas en 63 grupos. Pasan todas, en debug y en release. Las nuevas miran dónde cae el notch en siete tamaños de pantalla, que en reposo se vea, que se pueda pulsar y que la mascota no asome por detrás.
- En Macs de GitHub sin notch, con macOS 26.7.3 y 27.0.1, mirado en capturas de pantalla: el notch en reposo, la mascota a los dos lados y detrás, el panel con un clic, solo la mascota y solo la isla.
- Los datos dentro del notch, dibujados en memoria en pantallas de 1024, 1204 y 1408 pt de ancho.

### Sin comprobar

- Que lo mire una persona en su Mac: V10.1 en [VALIDATION.md](VALIDATION.md#mac-sin-notch).

### Límites

- En una pantalla pequeña puede tapar los últimos menús de una app que tenga muchos. macOS no dice dónde acaban sin el permiso de Accesibilidad.
- Si la barra de menús se esconde sola, el notch se queda sobre las ventanas.
- **En macOS 27 con un notch de verdad,** el dato de la derecha no se ve y la mascota solo sale por la izquierda. Apple ya no dice dónde está cada icono, y la app no se arriesga a taparlos ([detalle](TECHNICAL_RESEARCH.md#15-macos-27)). Con uno dibujado no pasa.

## Instalador en otros Mac · 2027-01-01

Alguien no pudo instalarla. Solo se había probado en un Mac, y en macOS 27 no podía funcionar. La app no cambia, así que sigue siendo la 1.1.0.

### Cambia

- **Se instala en macOS 27 sin Xcode.** Con las herramientas de Apple de esa versión no compilaba nunca: les falta la pieza que entiende `@State` (D-46, [detalle](TECHNICAL_RESEARCH.md#15-macos-27)).
- También con Xcode 27, que tampoco podía.
- El comando se puede pegar otra vez. Antes, tras un primer intento fallido, se paraba porque la carpeta ya existía.
- El instalador avisa si las herramientas son anteriores a las de Xcode 26.2 o no funcionan, y si el Mac no tiene notch, que antes parecía un fallo.

### Pruebas y resultados

- En un Mac de GitHub con macOS 27.0.1 y las Command Line Tools 27.3, el instalador anterior falla y el nuevo la instala. También pasa allí con Xcode 27.1, y en macOS 26.7.3 sin Xcode y con Xcode 26.2, 26.3 y 26.4.1. En todos la app sigue abierta a los cinco segundos.
- `mac-ci.yml` lo repite en cada cambio, con cuatro combinaciones de sistema y herramientas.
- En este Mac, imitándolo: herramientas viejas, Xcode sin la licencia aceptada, macOS 27 sin el SDK de macOS 26, un Mac sin notch y el comando pegado dos veces.
- 325 pruebas automáticas en 62 grupos. Pasan todas, en debug y en release.

### Sin comprobar

- Cómo se ve en un Mac con notch y macOS 27. Los de GitHub no tienen notch: solo prueban que se instala y que se queda abierta.

## 1.1.0 · 2026-12-24

Segunda versión. Reúne U1 a U5: luz del cargador, Nori y Tango, panel con páginas, cronómetro, pomodoro, modo concentración, recordatorios, calendario, atajos, música y grabar la pantalla. Quien tenga la 1.0.0 la actualiza con `git pull && ./scripts/install.sh`, y conserva sus ajustes.

325 pruebas automáticas, en debug y en release. **La mayor parte está sin validar a mano:** lo pendiente, en [VALIDATION.md](VALIDATION.md).

## U5 · Grabar la pantalla · 2026-12-24

En la versión 1.1.0.

### Cambia

- **Botón de grabar,** en la página de la casa. macOS pregunta qué: la pantalla, una ventana o una app. En el notch se ven un punto rojo y el tiempo, y se para en el mismo sitio.
- Con el sonido del Mac, con tu voz, con los dos o sin nada. Los vídeos se quedan en Películas › PetNotch.
- Un atajo más, para empezar y parar sin abrir el panel.
- La ventana de la isla es 60 pt más alta, para que quepa la cuarta tarjeta.

### Permisos

Para la pantalla, ninguno: lo que se graba se elige cada vez en el selector de macOS (D-42). Para la voz, el del micrófono, solo al activarla. Como el de la música, macOS lo vuelve a pedir tras cada actualización.

### Pruebas y resultados

- El usuario grabó dos veces su pantalla con la app instalada, la segunda con la voz, y los vídeos se ven bien. La primera, a 3420×2214 y 57 fps, sin que PetNotch tuviera ningún permiso.
- Con la voz, el vídeo tardaba cinco segundos de más en guardarse, porque macOS no avisa de que lo ha cerrado. Corregido.
- 325 pruebas automáticas en 62 grupos. Pasan todas, en debug y en release. Una graba de verdad una ventana de la propia prueba y comprueba el tamaño y los colores del vídeo.
- Consumo en reposo con los ocho módulos y sin mascota, en `measure`, 20 s: 0,003 % de CPU, 0,1 despertares/s y 13,2 MB. Como antes.
- **Encontrado de paso, y no es de esta fase:** tras abrir Ajustes la app se queda en unos 45 MB, por encima de su límite ([detalle](REQUIREMENTS.md#rendimiento)).
- El vídeo queda entero aunque la app se cierre o la maten a mitad, y no llena la memoria. Medidas y ajustes, en la [investigación](TECHNICAL_RESEARCH.md#7-bis-grabar-la-pantalla).

### Sin comprobar

- Cómo se oye la voz, grabar una sola ventana y parar de otras formas: V9.1 a V9.3 en [VALIDATION.md](VALIDATION.md#u5--grabar-la-pantalla).

### Límites

- Con el sonido y la voz a la vez, sin auriculares puede oírse eco.
- No se puede grabar solo un trozo de la pantalla.
- El notch sale en el vídeo, y si se para desde el panel, también el panel.

## U2 a U4 · Recordatorios, calendario, atajos y música · 2026-12-24

En la versión 1.1.0. El resto del [plan para acercar las dos versiones](INTEGRATION_PLAN.md).

### Cambia

- **El rayo se anima** cuando le llega la luz del cargador.
- **Recordatorios que se escriben en el notch,** con tus palabras: "llamar a Ana mañana a las 9". Se pueden repetir y posponer, y no se pierden al cerrar la app.
- **Página de calendario,** con la hora en hasta tres ciudades.
- **Atajos de teclado,** también sobre apps a pantalla completa. No hay ninguno puesto.
- **Música de Music y Spotify:** aviso al cambiar de canción, tarjeta y botones.
- **Las mascotas bailan** al empezar una canción.
- **Lo importante espera a que lo veas.** Si un recordatorio o un temporizador acaba con el Mac bloqueado, sale al volver.
- **Ajustes en pestañas.**

### Permisos

Los botones de la música son lo primero de PetNotch que pide uno, y solo al pulsarlos. Tras cada actualización macOS vuelve a preguntar (D-41). Todo lo demás sigue sin pedir ninguno.

### Pruebas y resultados

- 312 pruebas automáticas en 58 grupos. Pasan todas, en debug y en release.
- El panel toma el teclado y lo devuelve con otra app delante, que no deja de estarlo.
- Consumo en reposo con los siete módulos y sin mascota, en `measure`, 30 s: 0,009 % de CPU, 0,1 despertares/s y 13,1 MB.

### Sin comprobar

- Nada se ha visto en pantalla: de V8.1 a V8.5 en [VALIDATION.md](VALIDATION.md#u2-a-u4--recordatorios-calendario-atajos-y-música).
- La música, con una canción de verdad. Spotify no está instalado en este Mac.
- El consumo con la mascota bailando a la vista: la sesión estaba bloqueada.

### Límites

- El temporizador y el pomodoro siguen viviendo en memoria: al cerrar la app se pierden. Los de Windows, no.
- Un recordatorio con una app a pantalla completa suena a su hora, pero no se ve hasta salir de ella, salvo con "Mostrar a pantalla completa".

## U1 · Integración con Windows · 2026-12-24

En la versión 1.1.0. Primera fase del [plan para acercar las dos versiones](INTEGRATION_PLAN.md). La de Windows, de Angelfmoncada, está en `windows/`.

### Cambia

- **Luz del cargador.** Al conectarlo, una barra verde sube desde la esquina inferior izquierda de la pantalla y entra en el notch. Luego sale el porcentaje, ahora con contorno verde.
- **Dos mascotas más:** Nori, una foca, y Tango, un cangrejo.
- **Panel con páginas,** en el hueco a los lados del notch. A la derecha, el modo concentración y Ajustes.
- **Cronómetro y pomodoro.**
- **Modo concentración:** solo aparece lo importante. El pomodoro lo activa mientras trabajas.
- El README enlaza la versión de Windows.

### Pruebas y resultados

- 253 pruebas automáticas en 48 grupos. Pasan todas, en debug y en release.
- La luz, vista desde fuera de la app: su ventana dura 1,5 s y luego no existe. En dos pasadas, ningún clic perdido fuera de la barra. Dibujarla cuesta 0,2 ms de CPU por fotograma.
- macOS encogía las ventanas un 2 % al aparecer, y deformaba la barra. Corregido en todas.
- Consumo con un temporizador en marcha y sin mascota, en `measure`, 25 s: 0,005 % de CPU, 0,2 despertares/s y 14,4 MB.

### Sin comprobar

- Nada se ha visto todavía en pantalla: de V7.1 a V7.6 en [VALIDATION.md](VALIDATION.md#u1--integración-con-windows). La curva de la esquina está puesta a ojo.
- Mientras pasa la luz, un clic justo en la barra, a 2 pt del borde, se pierde.

## 1.0.0 · 2026-12-23

Primera versión. Reúne todo lo de abajo: isla, tres mascotas, tiempo de batería, temporizador, avisos de tareas, Ajustes, icono, dos idiomas e instalador.

- README nuevo, con imágenes hechas con las vistas de la app.
- El instalador deja una sola copia, la de Aplicaciones.

**Lo que no se ha comprobado:** 24 horas seguidas de uso, otro Mac, y lo que sigue pendiente en [VALIDATION.md](VALIDATION.md). El usuario la da por terminada para usarla y probarla él mismo.

## Instalador · 2026-12-23

- `scripts/install.sh` compila la app, la deja en Aplicaciones y la abre. macOS no la bloquea, porque no viene descargada.
- Probado en una copia limpia del proyecto: 31 s la primera vez. También al actualizar encima, sin herramientas, con macOS 15, en Intel, sin permiso de escritura, con otra cosa en su sitio y si no compila. En los fallos, la app anterior sigue intacta.
- Instalada en `/Applications` en este Mac: se abre, conserva los ajustes y recibe los avisos.
- **Sin comprobar:** en otro Mac.

## Avisos de tareas · 2026-12-23

### Cambia

- **El notch avisa cuando Claude Code termina, falla o te necesita,** con el nombre del proyecto. Vale para cualquier otra tarea: `ProjectIsland notify done "Compilación"`.
- Cada aviso lleva su color, también en el contorno. No suenan.
- El último aviso se queda en el panel, con un botón para ir a su app.
- La mascota lo celebra, o da un respingo.

### Pruebas y resultados

- 223 pruebas automáticas en 39 grupos. Pasan todas, en debug y en release.
- Con la app abierta y los datos que documenta Claude Code, el aviso llega en el momento. La orden tarda entre 11 y 17 ms.
- Consumo en `release`, 20 s con la mascota: 0,050 % de CPU, 0,6 despertares/s y 15,5 MB.

### Sin comprobar

- Con Claude Code de verdad, el usuario ha visto el aviso de fin. Faltan los otros dos: V3.9.

## Temporizador y tiempo de batería · 2026-12-23

### Cambia

- **Tiempo de batería al pasar el cursor:** "78 % · quedan 6 h 20 min", o lo que falta para llenarse.
- **Temporizador.** Se empieza en el panel, con 5, 10, 25 o 45 minutos. Se puede alargar, pausar y cancelar. Mientras corre se ve en el notch, y al acabar avisa y suena.
- **La mascota participa:** se aparta de la isla, duerme mientras corre y lo celebra al terminar.
- **Sin volumen.** macOS ya enseña el suyo y salían dos avisos. Se retira también del panel y de Ajustes.
- **Una sola línea con el notch.** Con las alas fuera se veía un escalón de un píxel por abajo. Ahora la isla baja 1 pt más.
- El panel crece con cada tarjeta.

### Pruebas y resultados

- 213 pruebas automáticas en 37 grupos. Pasan todas, en debug y en release.
- Consumo con un temporizador en marcha y sin mascota, 25 s: 0,011 % de CPU y 0,2 despertares/s. La primera versión gastaba un 1,127 % y no se publicó: [por qué](TECHNICAL_RESEARCH.md#10-consumo-reducido).

### Límites

- El temporizador vive en memoria: si se cierra la app, se pierde.
- Mientras corre, la isla tapa 36 pt a la izquierda del notch, donde algunas apps con muchos menús llegan.

## Icono, dos idiomas y dos arreglos · 2026-12-23

### Cambia

- **Icono propio:** Milo sentado bajo el notch. Sale de su sprite con `scripts/make-icon.swift`.
- **La app habla inglés y español,** según el idioma del Mac. Con cualquier otro, inglés. Antes solo español.
- **La isla se oculta con la sesión bloqueada,** a los dos segundos, como la mascota.
- **El aviso de volumen sale con su barra** aunque la barra de menús esté siempre oculta.

### Pruebas y resultados

- 200 pruebas automáticas en 33 grupos. Pasan todas, en debug y en release. Una falla si queda algún texto sin traducir.
- El compilador encuentra 61 textos en el código, y las traducciones son las mismas 61.
- Consumo en `release`, 45 s con la mascota: 0,041 % de CPU, 0,3 despertares/s y 14,4 MB.

### Sin comprobar

- Los dos arreglos, en la pantalla real: V1.10 y V1.11. El del volumen supone que macOS retira la ventana de la barra de menús al ocultarla.

## Milo ligero, tres mascotas y Ajustes · 2026-12-23

### Cambia

- **Milo no trabaja donde no se le ve.** Tras el notch no se dibuja nada, y ya no lo cruza andando.
- **Sale, anda un poco y se duerme.** Dormido respira unos 24 segundos y se queda quieto. En Normal se mueve o está sentado un 10 % del tiempo; antes, un 43 %.
- **Cambio de escritorio con tres dedos.** Milo ya no desaparece al empezar el gesto, no parpadea si se cancela, y al volver sigue como estaba. Tras el gesto espera un segundo antes de mirar los iconos: a mitad del gesto aún no están, creía que no había sitio y se escondía.
- **Ventana de Ajustes:** isla, módulos, Milo, su actividad, sus animaciones y abrir al iniciar sesión.
- **Milo ya no se pierde.** Cada vuelta al escritorio reiniciaba su descanso tras el notch, y quien cambia mucho de escritorio no lo veía salir. Ahora sigue contando, y dura de 20 a 60 segundos en vez de hasta 120.
- **Dos mascotas más:** Coco, un dálmata, y Pipo, un pingüino. Se eligen en Ajustes o en el menú. Arte propio y provisional.
- **Siempre enteras.** Antes les bastaba con asomar la mitad para pararse, y Milo se dormía con la cabeza tras el notch.
- **Mostrar a pantalla completa**, para la isla y la mascota. Viene apagado. Sustituye a la opción de prueba `-ShowInFullScreen`.
- **Interruptor de la isla entera.** Apagada no tiene ventana ni módulos.
- README y licencia MIT, para publicarlo como código abierto.
- README en inglés, con las tres mascotas animadas.
- La app pasa a llamarse **PetNotch**; antes, Project Island. Por dentro conserva el nombre anterior.

### Pruebas y resultados

- 193 pruebas automáticas en 32 grupos. Pasan todas, en debug y en release.
- Consumo de la app, en `measure` y con Milo a la vista:

| Situación | CPU | Despertares/s | Memoria |
|---|---|---|---|
| Vida normal, 55 s: sale, anda, se sienta y se duerme | 0,009 % | 0,1 | 14,6 MB |
| Dormido y ya quieto, 15 s | 0,000 % | 0,0 | 14,6 MB |

- **WindowServer, sin resultado válido.** La pantalla estaba en uso: 6,4 % sin la app y 6,9 % con Milo dormido, una diferencia que cabe en el ruido. Por cálculo, con los costes medidos antes, Milo pasaría de sumar 1,1 puntos de media a unos 0,2.

- Con el interruptor activado, la isla aparece a pantalla completa. A la mascota no se la ha visto ahí: la sesión estaba bloqueada, y entonces se para.

### Sin resolver

Lo que quedaba aquí se resolvió en la entrada siguiente, arriba.

## F2 a F5 · 2026-12-23

### Funciona

- **Isla con estados.** Compacta, vistazo y panel abierto, con transiciones que se pueden interrumpir. Responde al cursor y al clic, también en la primera fila de la pantalla.
- **Volumen.** Avisa de cada cambio y del silencio. En el panel, botón de silencio y barra que se arrastra. Sigue a la salida de audio en uso.
- **Batería.** Avisa al conectar y quitar el cargador, y al cruzar el 20 % y el 10 %. En el panel, porcentaje y tiempo.
- **Milo.** Se sienta, respira, parpadea, anda por la barra de menús pasando por detrás del notch, juega con una pelota y duerme. Mira al cursor, y responde a clics, dobles clics y caricias. Corre a esconderse al abrir la isla.
- **Menú de la app.** Enciende y apaga cada módulo y a Milo, regula su actividad y lo esconde una hora.
- **Pausa.** A pantalla completa o con la pantalla apagada, todo se oculta y se detiene. Con la sesión bloqueada, solo Milo.
- **Accesibilidad.** Reducir movimiento, Aumentar contraste y etiquetas de VoiceOver.

### Decisiones técnicas

De D-13 a D-17, en [ARCHITECTURE.md](ARCHITECTURE.md#decisiones): ocultarse a pantalla completa, área de seguimiento propia en vez de `.onHover`, plazos que salen de las máquinas de estados, `PetAnimator` separado del render, y mirar dónde está el cursor solo cuando anda cerca.

### Corregido

Fallos propios que encontraron las pruebas o la revisión final:

- Un aviso que caducaba justo mientras se dibujaba se quedaba en pantalla para siempre.
- Un módulo no podía enseñar nada durante su arranque, y si fallaba no retiraba lo publicado.
- El primer aviso del cargador se perdía si la primera lectura coincidía con el valor inicial.
- La isla no respondía en la primera fila de la pantalla.
- Milo saltaba a su destino si se le interrumpía antes del primer fotograma de un paseo.
- Milo desaparecía de golpe si despertaba con la isla abierta. Ahora corre a esconderse.
- El texto secundario no se aclaraba con Aumentar contraste.
- La barra de volumen solo se podía pulsar en 16 pt de alto. Ahora, en 28.
- Leer la barra de menús cada 5 s era lo más caro de Milo. Ahora se lee cada 30 s.
- Al andar, el cuerpo avanzaba a mitad de cada fotograma: los pies resbalaban un píxel y macOS redibujaba el doble. Ahora avanza con el fotograma.
- Los fotogramas repetidos también hacían redibujar a macOS. Ahora se juntan.
- Las pruebas dejaban archivos vacíos en la carpeta de preferencias. Ahora usan ajustes en memoria.

### Limitaciones

- **Milo captura los clics que caen sobre él.** Si está encima de un menú, ese trozo no se puede pulsar.
- No se puede saber dónde acaban los menús de la app activa sin permiso de Accesibilidad. Por la izquierda, la isla y Milo van cortos.
- Un icono nuevo en la barra de menús tarda hasta 30 s en apartar a Milo.
- El indicador de volumen de macOS también aparece: no hay forma oficial de quitarlo.
- En la resolución actual macOS reduce la imagen un 16 %, así que ningún pixel art se ve perfectamente nítido.
- Escape no cierra la isla: el panel nunca recibe el teclado.
- El arte de Milo es provisional.
- Los presupuestos solo cuentan la app. Milo hace trabajar además a macOS: algo más de un punto de un núcleo de media ([cuánto](OVERNIGHT_REPORT.md#lo-que-le-cuesta-a-macos)).

### Pruebas y resultados

- 172 pruebas automáticas en 31 grupos. Pasan todas, en debug y en release.
- `diagnose.swift` sin fallos: isla oculta, clics que pasan en los 1865 puntos de alrededor y foco intacto.
- Todos los presupuestos de consumo se cumplen. En vida normal, 0,03 % de CPU, 0,3 despertares/s y 14,2 MB.
- Tabla completa, con lo que no se ha podido medir, en el [informe](OVERNIGHT_REPORT.md#7-rendimiento-medido).

### Pendiente de una persona

Todo V2, V3, V4 y V5 en [VALIDATION.md](VALIDATION.md), además de lo que quedaba de F0 y F1: aspecto, fluidez, cursor y clics físicos, teclas de volumen, cargador, otras resoluciones, monitor externo, nitidez y comportamiento de Milo.

## F1 · 2026-12-22

- Isla negra oculta tras el notch, colocada desde el centro de la pantalla y con 2 pt de margen.
- Se recoloca al cambiar la pantalla y al despertar el Mac.
- `scripts/diagnose.swift` comprueba posición, clics y foco desde fuera de la app.
- Corregido: la isla sobresalía 1,7 pt por la derecha ([diagnóstico](TECHNICAL_RESEARCH.md#por-qué-sobresalía-la-isla)). **Falta que el usuario confirme la corrección** (V1.1).
- Consumo en reposo: 0,009 % de CPU, 0,2 despertares/s y 12,1 MB.

## F0 · 2026-12-22 · `5f9f7a2`

- Paquete SwiftPM de tres targets, scripts de compilación, firma y pruebas, e icono en la barra de menús.
- Consumo base: 0,01 % de CPU, 0,3 despertares/s y 9,8 MB.
