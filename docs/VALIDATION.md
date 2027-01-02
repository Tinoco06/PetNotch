# Validación manual

Lo que solo puede confirmar una persona delante de la pantalla. **Nada de esta lista se da por bueno hasta que el usuario anote el resultado.**

Estados: **Pendiente**, **Superada** o **Fallida**, con la fecha y lo observado.

Los comandos se ejecutan desde la carpeta del proyecto. `./scripts/run.sh`, sin nada más, vuelve a dejar la app normal.

**Si solo tienes diez minutos**, en este orden: V9.3, V9.1, V7.1, V8.1 y V8.4. Es lo último que se ha hecho y nadie lo ha visto todavía.

## F0 · Base

Preparación: `./scripts/run.sh`

| ID | Qué hacer | Qué debe pasar | Estado |
|---|---|---|---|
| V0.1 | Mira la barra de menús, a la derecha | Se ve el icono, una pantalla con notch, nítido y del mismo color que los demás | Pendiente |
| V0.2 | Pulsa el icono y elige "Salir de PetNotch" | El icono desaparece y `pgrep -x ProjectIsland` no devuelve nada | Pendiente |
| V0.3 | Ejecuta `sleep 5; ./scripts/run.sh`, cambia a otra app y escribe sin parar hasta que aparezca el icono | No se pierde ninguna letra y tu app sigue activa | Pendiente |

V0.3 vale también para las fases siguientes: ahora la app abre dos ventanas al arrancar.

## F1 · Ventana y geometría

Los nombres de los ajustes están en inglés, como en este Mac. Con Milo delante cuesta ver las guías: añade `-pet.enabled NO` a los comandos si te estorba.

### Cómo leer las guías

`./scripts/run.sh debug -NotchGuides YES` pinta la isla de rojo y contornea en verde el notch **calculado**. En reposo, la isla queda 2 pt por dentro de esa línea, así que el notch físico debe tapar todo el rojo.

| Ves | Significa |
|---|---|
| Línea verde en los tres lados, sin rojo | Correcto |
| Rojo, naranja o amarillo | La isla sobresale. Anota por qué lado |
| Un hilo de fondo entre la línea y el notch, de 1 pt (0,2 mm) como mucho | Normal: macOS trabaja en puntos enteros |
| Algo más de fondo en las esquinas inferiores | Normal: las esquinas del notch son curvas |
| Turquesa junto a la línea | Normal: es el verde mezclado con el fondo |
| Falta la línea en un lado | El notch físico es mayor que el calculado. Anota el lado |

Para enseñarlo, **haz una foto con el móvil**, de frente y centrada en el notch. Guárdala fuera de la carpeta del proyecto: las del iPhone llevan tu ubicación. En una captura de pantalla el notch no existe y todo saldrá rojo.

### V1.1 · Alineación · Pendiente

1. `./scripts/run.sh debug -NotchGuides YES`
2. Mira el notch de cerca y de frente, y compáralo con la tabla.
3. Mueve la cabeza a los lados, arriba y abajo, como cuando usas el Mac.

**Debe pasar:** línea verde en los tres lados y nada rojo ni naranja, tampoco al moverte.

| Fecha | Versión | Resultado |
|---|---|---|
| 2026-12-22 | Primera | El usuario ve una línea roja a la derecha. En su foto mide unos 1,7 pt. [Diagnóstico y correcciones](TECHNICAL_RESEARCH.md#por-qué-sobresalía-la-isla) |
| | Corregida: centrada en la pantalla y con margen de 2 pt | **Pendiente de validación visual** |

### V1.2 · Invisible en reposo · Pendiente

1. Pon un fondo de escritorio claro.
2. `./scripts/run.sh`
3. Cierra la app desde su icono mirando el notch. Ábrela otra vez.

**Debe pasar:** el notch se ve igual con la app abierta y cerrada, sin bordes ni esquinas negras de más.

### V1.3 · Clics alrededor · Pendiente

1. Con la app abierta, amplía una ventana con pestañas, por ejemplo Safari, hasta que quede bajo el notch.
2. Pulsa pestañas y botones situados justo debajo del notch. Arrastra la ventana desde esa zona.
3. Abre los menús más cercanos al notch, a ambos lados.

**Debe pasar:** todo responde como si la app no existiera.

### V1.4 · Otras resoluciones con notch · Pendiente

1. `./scripts/run.sh debug -NotchGuides YES`
2. System Settings → Displays → Advanced… → activa "Show resolutions as list".
3. Elige cada resolución, mira las guías y ejecuta `./scripts/diagnose.swift`.

| Resolución | Guías | `diagnose` | Estado |
|---|---|---|---|
| 1440 × 932 | | | Pendiente |
| 1920 × 1243 | | | Pendiente |
| 1710 × 1107, de vuelta | | | Pendiente |

**Debe pasar:** la línea se recoloca sola en menos de un segundo, no se ve rojo y `diagnose` termina en "Todo correcto". El margen de 2 pt solo se ha calculado para 1710 × 1107: aquí se comprueba si basta en las demás.

### V1.5 · Resolución sin notch · Pendiente

1. En la misma lista, activa "Show all resolutions" y elige 1440 × 900.
2. Ejecuta `./scripts/diagnose.swift`.
3. Vuelve a 1710 × 1107 y repítelo.

**Debe pasar:** a 1440 × 900 aparece un notch rojo con su línea verde en el centro de la barra de menús, y `diagnose` termina en "Todo correcto". Al volver, la línea rodea otra vez el de verdad.

### V1.6 · Pantalla completa · Pendiente

El spike S1 está resuelto: la isla y Milo se ocultan solos. El registro lo confirma con Chrome a pantalla completa. Falta que lo veas tú.

1. `./scripts/run.sh debug -NotchGuides YES`
2. Abre una app y pásala a pantalla completa con Control + Comando + F.
3. Sal de pantalla completa.

**Debe pasar:** a pantalla completa no queda rastro de la isla ni de Milo, y al salir vuelven solos.

**2026-12-23:** el usuario confirma que la isla no se ve a pantalla completa, tampoco al pasar de una app a otra, y pide poder mostrarla.

4. Con la app normal, activa en Ajustes "Mostrar a pantalla completa" y vuelve a la app a pantalla completa. Conecta el cargador y espera a que salga la mascota.

**Debe pasar:** el aviso del cargador sale con su porcentaje y la mascota pasea por los dos lados. Al desactivarlo, desaparecen de ahí.

### V1.7 · Spaces y Mission Control · Pendiente

El usuario ha visto un problema visual al cambiar de escritorio con tres dedos. En Milo, la causa está en el registro y corregida, sin ver todavía en pantalla.

1. `./scripts/run.sh debug -NotchGuides YES -pet.enabled NO`, y crea dos escritorios más en Mission Control.
2. Cambia entre ellos **con tres dedos**, despacio y deprisa. Empieza un gesto y cancélalo.
3. Desliza hacia una app a pantalla completa, y vuelve.
4. Abre y cierra Mission Control.
5. Repite todo con `./scripts/run.sh debug -PetState sleep`, mirando a Milo.

**Debe pasar:** la línea y el rojo se quedan quietos tras el notch, sin asomar ni parpadear. Milo no desaparece a mitad del gesto ni aparece de golpe al terminar.

**Isla, 2026-12-23:** el usuario no vio asomar nada rojo. El registro recoge dos idas y vueltas a pantalla completa en esa prueba.

Entre escritorios normales la isla se ve y responde, según el usuario.

**Falta:** Milo (paso 5), con la versión que espera a los iconos, y Mission Control (paso 4).

### V1.8 · Reposo · Pendiente

1. Con las guías activas, cierra la tapa un minuto. Ábrela, desbloquea y ejecuta `./scripts/diagnose.swift`.
2. Repítelo tras una noche entera.

**Debe pasar:** la línea sigue en su sitio y `diagnose` termina en "Todo correcto", las dos veces.

Dato a favor: la noche del 22 al 23 de diciembre el Mac estuvo en reposo 7 h 49 min con la app abierta. Según el registro, la ventana estaba en su sitio 0,1 s después de despertar.

### V1.9 · Monitor externo · Pendiente

Solo si tienes uno. Si no, se queda pendiente: no se da por bueno. Con las guías activas, ejecuta `./scripts/diagnose.swift` después de cada paso.

| Paso | Debe pasar | Estado |
|---|---|---|
| Conéctalo con la app abierta | Línea en el MacBook, nada en el monitor | Pendiente |
| Displays → el monitor → "Use as" → "Main display" | Igual | Pendiente |
| Displays → "Arrange…": colócalo encima y luego a la izquierda | Igual en ambos casos | Pendiente |
| "Use as" → "Mirror for…" (duplicar) | Línea bien colocada, alrededor del notch o de uno dibujado | Pendiente |
| Cierra la tapa con el cargador puesto | Aparece un notch dibujado en el monitor | Pendiente |
| Abre la tapa y desconéctalo | El del monitor desaparece y la línea vuelve | Pendiente |

### V1.10 · Barra de menús oculta · Pendiente

1. System Settings → Menu Bar → "Automatically hide and show the menu bar" → "Always".
2. Mira las guías con la barra oculta y visible. Después restaura tu ajuste.

**Debe pasar:** la línea no se mueve.

3. Con la barra oculta, pon un temporizador y aleja el cursor.

**Debe pasar:** se ve completo, con el reloj a la izquierda y los minutos a la derecha.

### V1.11 · Sesión bloqueada · Pendiente

1. Bloquea la pantalla con Control + Comando + Q, espera cinco segundos y desbloquéala.
2. Ejecuta `/usr/bin/log show --last 2m --predicate 'subsystem == "com.yojoalabs.projectisland" && category == "island"'`.

**Debe pasar:** el registro dice "idle → hidden" unos dos segundos después de bloquear y "hidden → idle" al desbloquear. La isla responde al cursor nada más volver.

## F2 · Estados y animación

### V2.1 · Recorrido por los estados · Pendiente

`./scripts/run.sh debug -Demo recorrido`

Pasa solo por todos los estados, sin tocar la batería real: temporizador, cargador, batería baja al 20 % y al 10 %, vistazo y panel abierto. Tarda unos 40 segundos y vuelve a empezar.

**Debe pasar:** la isla crece desde el notch sin tirones ni saltos, su negro se confunde con el del notch, el notch no tapa ningún texto y la parte derecha no cubre iconos de la barra de menús.

### V2.2 · Cursor · Pendiente

1. `./scripts/run.sh`
2. Pasa el cursor deprisa por el notch, sin parar.
3. Déjalo quieto encima. Prueba también pegado al borde superior de la pantalla.
4. Haz clic. Después aparta el cursor.

**Debe pasar:** de paso no se abre. Quieto un cuarto de segundo, asoma el vistazo. Con un clic se abre el panel. Al salir se cierra en un tercio de segundo.

### V2.3 · Abrir y cerrar deprisa · Pendiente

Entra, haz clic y sal del notch lo más rápido que puedas durante 15 segundos.

**Debe pasar:** cada cambio sale de donde estaba el anterior, sin saltos, y al parar no queda nada a la vista.

### V2.4 · No estorbar · Pendiente

1. Escribe en otra app mientras abres y cierras la isla con el cursor.
2. Con el panel abierto, pulsa algo de la ventana que hay justo a su lado y justo debajo.

**Debe pasar:** no se pierde ninguna letra, tu app sigue activa y todo lo de alrededor responde.

### V2.5 · Accesibilidad · Pendiente

1. System Settings → Accessibility → Motion → "Reduce motion". Repite V2.1.
2. Accessibility → Display → "Increase contrast". Repite V2.1.
3. Restaura tus ajustes.

**Debe pasar:** con el primero, los cambios son fundidos y Milo solo posa. Con el segundo, la isla abierta tiene un borde claro y los textos pequeños del panel se ven más claros.

### V2.6 · Cristal (spike S3) · Pendiente

| Parte | Comando |
|---|---|
| A | `./scripts/run.sh debug -Demo abierta` |
| B | `./scripts/run.sh debug -Demo abierta -GlassCards YES` |

**Anota** cuál se ve mejor. La actual es A: tarjetas grises sobre negro.

## F3 · Batería y temporizador

V3.1 a V3.3 eran del volumen, que se retiró el 2026-12-23.

### V3.4 · Cargador · Pendiente

Conecta el cargador, espera cinco segundos y quítalo.

**Debe pasar:** un aviso de tres segundos al conectar, tras la luz de V7.1, y otro al quitar. Ninguno más, aunque pase el rato.

### V3.5 · Batería baja · Pendiente

Cuando la batería baje del 20 % y del 10 % sin cargador.

**Debe pasar:** un aviso en rojo al cruzar cada límite, sin repetirse. Para ver solo su aspecto, usa V2.1.

### V3.6 · Apagar módulos · Pendiente

En el icono de la barra de menús, quita la marca de Timer (Temporizador) y abre el panel. Vuelve a ponerla. Haz lo mismo con Battery (Batería).

**Debe pasar:** el módulo apagado no aparece en ningún sitio, y sigue apagado al cerrar y abrir la app.

### V3.7 · Tiempo de batería · Pendiente

Deja el cursor quieto sobre el notch, sin cargador y con él.

**Debe pasar:** dice el porcentaje y cuánto queda, o cuánto falta para llenarse, y cabe entero. Tras conectar o quitar el cargador puede salir solo el porcentaje un rato: macOS lo está calculando.

### V3.8 · Temporizador · Pendiente

1. `./scripts/run.sh release`. Abre el panel y elige 5 min. Prueba +5 min, la pausa y la X.
2. Con uno en marcha, saca el cursor y mira el notch y a la mascota.
3. Para ver el final sin esperar: `./scripts/run.sh debug -Demo temporizador`. Dura 20 segundos y suena.

**Debe pasar:** la isla enseña un reloj naranja y los minutos, y en el último los segundos. La mascota se aparta, nunca queda a medias tras la isla, y se duerme. Al acabar suena, sale "Done" ("¡Listo!" en español) sin que la isla se cierre antes, y la mascota sale a jugar.

**2026-12-23:** al usuario le gusta cómo funciona. Vio un escalón de un píxel entre el notch y la isla, por abajo: ahora baja 1 pt más. Falta que mire si ya es una sola línea.

**Anota** si te molesta que tape los menús de la app a la izquierda del notch (36 pt) mientras corre.

### V3.9 · Avisos de tareas · Pendiente

1. `./scripts/run.sh debug -Demo tareas` enseña los tres, uno cada once segundos.
2. `./scripts/run.sh release`, y con los hooks del README puestos, usa Claude Code con normalidad.
3. Tras un aviso, abre el panel. Prueba "Go" ("Ir") y la X.

**Debe pasar:** al terminar Claude sale el nombre del proyecto y la mascota lo celebra. Si pide permiso, sale "needs you" ("te necesita") unos seis segundos después de la pregunta: es lo que espera Claude Code antes de avisar. "Go" lleva a su app.

**2026-12-23:** al usuario le salió el aviso de fin con Claude Code de verdad. También el de "needs you", con una pregunta de Claude Code. Faltan el de fallo, y los botones "Go" y la X.

**Anota** si salen demasiados avisos, sobre todo cuando ya estás mirando a Claude.

## F4 · Milo visible

El arte es provisional. Aquí se decide si el tamaño, la nitidez y las animaciones funcionan, para encargar el definitivo.

### V4.1 · Paseo · Pendiente

1. `./scripts/run.sh debug -PetState walk`
2. Míralo ir de un lado a otro un par de minutos, con un fondo claro y con uno oscuro.

**Debe pasar:** sale de detrás del notch, anda con los pies a la misma altura y vuelve a esconderse. A veces sale por un lado y a veces por el otro, sin cruzar por detrás. **Al entrar y salir no se le ven los pies ni las orejas por debajo**, y nunca pisa un icono de la barra de menús.

### V4.2 · Tamaño, nitidez y animaciones (spike S2) · Pendiente

| Qué | Comando |
|---|---|
| Respira y parpadea | `./scripts/run.sh debug -PetState idle` |
| Juega con la pelota | `./scripts/run.sh debug -PetState play` |
| Duerme. A los 24 segundos se queda quieto, para no gastar | `./scripts/run.sh debug -PetState sleep` |
| Más pequeño, y más grande | añade `-PetScale 2`, y `-PetScale 4` |
| Se desliza en vez de ir a pasitos. A macOS le cuesta más del cuádruple | `./scripts/run.sh debug -PetState walk -PetSmooth YES` |

**Anota:** qué tamaño prefieres, si los bordes se ven limpios, qué movimiento te gusta más y si alguna animación no se entiende. El tamaño 4 no cabe en el notch: se ve recortado por arriba.

### V4.3 · Clics alrededor de Milo · Pendiente

1. Con Milo a la vista, abre los menús de tu app más cercanos al notch y los primeros iconos de la derecha.
2. Pulsa pestañas y botones justo debajo de Milo.
3. Ejecuta `./scripts/diagnose.swift`.

**Debe pasar:** solo se pierde el clic que cae justo encima de Milo. `diagnose` termina en "Todo correcto".

**Anota** si en alguna app que uses mucho Milo tapa un menú por la izquierda. La zona se puede recortar o quitar.

## F5 · Milo vivo

### V5.1 · Cursor · Pendiente

1. `./scripts/run.sh`, y espera a que Milo se siente.
2. Acerca el cursor por un lado y por el otro, sin tocarlo.
3. Muévelo cerca unos dos segundos.
4. Pásalo por encima de Milo, de un lado a otro, como si lo acariciaras.

5. Mide lo que cuesta: `./scripts/run.sh release`, después `./scripts/diagnose.swift --consumo 20 milo`, y mueve el cursor cerca de él esos 20 segundos.

**Debe pasar:** gira la cabeza hacia el cursor, se pone a jugar (como mucho una vez por minuto) y con la caricia salta contento. **Anota las cifras** del paso 5: con un ratón de verdad no se ha podido medir.

### V5.2 · Clics · Pendiente

1. Haz clic en Milo sentado, andando y dormido.
2. Haz doble clic.
3. Haz muchos clics seguidos, muy rápido.
4. Haz clic derecho y prueba las opciones.

**Debe pasar:** un clic lo sobresalta y le saca un corazón, dos lo ponen a jugar y muchos no lo rompen: ni salta de sitio ni se queda colgado. El menú aparece y funciona.

### V5.3 · Encender, apagar y esconder · Pendiente

En el menú de la app: cambia la actividad, elige "Ocultar 1 hora", después "Mostrar a Milo", quita la marca de Milo y vuelve a ponerla. Cierra y abre la app.

**Debe pasar:** cada cosa hace lo que dice al momento, y la actividad y la marca se conservan al reabrir.

### V5.4 · Milo y la isla · Pendiente

Con Milo a la vista, abre la isla y ciérrala. Repítelo con Milo dormido.

**Debe pasar:** despierto, corre a esconderse tras el notch y vuelve a salir al cerrar. Dormido, ni se inmuta.

### V5.5 · Un día normal · Pendiente

Usa el Mac como siempre, con Milo puesto.

**Anota:** si distrae, si duerme demasiado o demasiado poco (ahora, un 85 % del tiempo), y si alguna vez aparece donde no debe o tarda en volver a salir más de un minuto, o dos en Tranquilo. En el registro, "descansa tras el notch" dice cuántos segundos. Con esto se ajustan los tiempos.

## F6 · Ajustes

### V6.1 · Ventana de Ajustes · Pendiente

1. `./scripts/run.sh release`. En el icono de la barra de menús, elige "Settings…" ("Ajustes…" en español). Ciérrala y ábrela otra vez haciendo doble clic en `build/PetNotch.app`.
2. Apaga y enciende la isla, cada módulo, a Milo y sus animaciones.
3. Cambia algo desde el menú con la ventana abierta.
4. Cierra la ventana con Comando + W. Cierra la app y ábrela.

**Debe pasar:** cada cambio se nota al momento y se recuerda. La ventana refleja lo que cambies en el menú. La app está en el Dock solo mientras la ventana está abierta.

### V6.2 · Abrir al iniciar sesión · Pendiente

Mueve la app a Aplicaciones, ábrela desde ahí y activa la opción. Cierra la sesión y entra. Después desactívala y repite.

**Debe pasar:** la app se abre sola la primera vez y no la segunda. Si macOS pide permitirlo, Ajustes lo dice.

### V6.3 · Elegir mascota · Pendiente

1. En Ajustes, elige a cada una de las cinco. Prueba también desde el menú.
2. Con cada uno, mira cómo anda, haz un clic, haz doble clic y espera a que se duerma. Para no esperar: `./scripts/run.sh debug -pet.id coco -PetState walk`, también con `pipo`, `nori` y `tango`, y con `play`, `react` y `sleep`.

**Debe pasar:** la nueva sale de detrás del notch al elegirla y se recuerda al abrir la app. Los pies no resbalan. Sentada, jugando o dormida, se la ve **siempre entera**, sin nada tras el notch.

**2026-12-23:** al usuario le gusta el dibujo de Coco como dálmata. Falta el resto de la prueba.

**Anota** qué cambiarías de cada dibujo: son provisionales, como el de Milo.

### V6.4 · Icono de la app · Pendiente

Mira `build/PetNotch.app` en el Finder, en vista de iconos y de lista. Abre Ajustes y mira el Dock.

**Debe pasar:** se ve a Milo bajo el notch, nítido. En la vista de lista, solo su cara. Si el Finder enseña el genérico, es que guarda el anterior: copia la app a otra carpeta y mírala ahí.

### V6.5 · Idiomas · Pendiente

1. `./scripts/run.sh release`. Este Mac está en inglés, así que la app sale en inglés.
2. `./scripts/run.sh release -AppleLanguages '(es)'` la abre en español.
3. En cada una, mira el menú, Ajustes, el panel abierto y el aviso de silencio.

**Debe pasar:** no queda nada en el otro idioma ni ningún texto cortado.

Para dejarla en español y el Mac en inglés: System Settings → General → Language & Region → Applications, y añade PetNotch.

### V6.6 · Instalador · Pendiente

1. `./scripts/install.sh`. Cierra la app y ábrela desde Aplicaciones o Spotlight.
2. Si tienes otro Mac con macOS 26 o posterior, sigue ahí la sección "Install" del README desde cero.

**Debe pasar:** se abre sin ningún aviso de macOS, con su icono y con los ajustes que tenías.

**2026-12-23:** instalada en este Mac. `diagnose` da todo correcto y los ajustes se conservan. Falta que el usuario la abra desde Spotlight, y otro Mac.

**2027-01-01:** en Macs de GitHub con macOS 26 y 27, sin notch, se instala y se queda abierta. En macOS 27 antes no se podía ([detalle](CHANGELOG.md#instalador-en-otros-mac--2027-01-01)). Falta verla en otro Mac con notch.

Con la app en Aplicaciones, los hooks de Claude Code tienen que apuntar a `/Applications/PetNotch.app`.

## U1 · Integración con Windows

La app instalada en Aplicaciones ya lleva todo esto: en Ajustes → General dice 1.1.0. Los comandos con `-Demo` abren otra copia; al terminar, `pkill -x ProjectIsland; open /Applications/PetNotch.app` vuelve a la instalada.

### V7.1 · Luz del cargador · Pendiente

1. Sin cargador, conéctalo. Sin tocar el cable: `./scripts/run.sh debug -Demo cargador`, que lo repite cada seis segundos.
2. Conéctalo y quítalo enseguida. Hazlo también con el panel abierto y con una app a pantalla completa.

**Debe pasar:** una barra verde sube por el borde izquierdo, dobla en la esquina y entra en el notch, sin tirones. Al llegar se abre el aviso con el porcentaje y contorno verde, y **el rayo se anima**: destella en blanco, suelta una onda y late dos veces. Si lo quitas antes de que llegue, no dice que está conectado. A pantalla completa no sale.

**2026-12-24:** el usuario la ha visto y la quiere así. Pidió que el rayo se animara al llegar: falta que lo vea.

**Anota** si la curva de la esquina sigue a la de tu pantalla (está a ojo: 12 pt), y si la quieres más rápida, más gruesa o más discreta.

### V7.2 · Páginas del panel · Pendiente

Abre el panel y cambia entre la casa y la diana. Ciérralo y ábrelo. Prueba el engranaje.

**Debe pasar:** se abre por la última que viste. Los botones no quedan tapados por el notch y responden pegados al borde de la pantalla. El panel no salta al cambiar.

### V7.3 · Cronómetro · Pendiente

En la diana, pulsa el reloj a la derecha de los tiempos. Páralo, sigue y quítalo.

**Debe pasar:** en el notch salen segundos el primer minuto y luego minutos. En el panel, siempre segundos.

### V7.4 · Pomodoro · Pendiente

Empieza uno y úsalo de verdad una ronda. Para ver las fases sin esperar, pulsa saltar.

**Debe pasar:** la mascota se aparta y duerme, y la luna se enciende sola. Al acabar suena, te manda a descansar y la luna se apaga. El descanso espera a que le des a empezar.

**Anota** si prefieres que el descanso empiece solo.

### V7.5 · Modo concentración · Pendiente

Con la luna encendida, conecta el cargador y manda `build/PetNotch.app/Contents/MacOS/ProjectIsland notify done "Prueba"`. Luego, lo mismo con `waiting`.

**Debe pasar:** los dos primeros no aparecen, y la tarea queda en el panel. El de `waiting` sí aparece.

### V7.6 · Nori y Tango · Pendiente

Elígelas en Ajustes. Mira cómo andan, haz un clic y un doble clic, y espera a que se duerman.

**Debe pasar:** lo mismo que en V6.3. Los pies no resbalan.

**Anota** si se ven demasiado grandes o pequeñas al lado de Milo.

## U2 a U4 · Recordatorios, calendario, atajos y música

También en la app instalada.

### V8.1 · Recordatorios · Pendiente

1. Abre el panel, ve a la diana y pulsa "Remind me to…" ("Recuérdame…"). Escribe "probar esto en 1 min" y pulsa Intro.
2. Antes de Intro, mira lo que dice en amarillo. Prueba "llamar a Ana mañana a las 9", "regar cada lunes a las 8 am" y algo sin hora.
3. Justo después de guardar, **sin hacer clic en ningún sitio, sigue escribiendo** en la app que tuvieras delante.
4. A mitad de escribir uno, haz clic en otra ventana. Vuelve a abrir el panel y pulsa +.
5. Deja que suene uno con el Mac bloqueado, y otro con PetNotch cerrada. Vuelve.
6. Al sonar, prueba "+10 min" y la marca de hecho.

**Debe pasar:** entiende las tres frases. Al guardar, el teclado vuelve solo a la otra app: es lo que no se puede comprobar sin una persona. Lo que dejaste a medias sigue ahí. Los que sonaron sin ti salen al volver.

**Anota** cualquier frase que entienda mal, tal como la escribiste.

### V8.2 · Calendario · Pendiente

1. Abre la tercera página. Pasa de mes y vuelve pulsando la fecha.
2. En Ajustes → Productividad, añade tres ciudades.

**Debe pasar:** hoy está en rojo, la semana empieza como en tu Mac y las horas son las de cada ciudad.

### V8.3 · Atajos · Pendiente

1. En Ajustes → Atajos, graba uno para cada acción. Prueba también con Comando + C y con uno de macOS.
2. Úsalos desde otra app, y con una a pantalla completa.
3. Con el panel abierto así, usa las flechas y Escape.

**Debe pasar:** no deja elegir los dos malos y dice por qué. Los demás funcionan, también a pantalla completa, y al cerrar el panel la isla se vuelve a esconder.

### V8.4 · Música · Pendiente

1. `./scripts/run.sh debug -Demo musica` enseña tres canciones sin que suene nada.
2. Pon una canción en Music, y en Spotify si lo tienes. Cambia de canción y ponla en pausa.
3. En la página de la casa, pulsa los botones. macOS preguntará la primera vez.
4. Di que no, y mira la tarjeta. Luego dale permiso en Ajustes del Sistema y vuelve a abrir el panel.

**Debe pasar:** baja el título al empezar cada canción y la mascota baila unos segundos. Con el pomodoro en marcha, no. Los botones hacen lo suyo y, con permiso, sale la carátula de Music. Nada abre Music si está cerrado.

**Anota** si te molesta que avise de cada canción.

### V8.5 · Ajustes en pestañas · Pendiente

Abre Ajustes y recorre las cinco.

**Debe pasar:** la ventana se ajusta a cada una sin saltos, y no falta nada de lo que había antes.

## U5 · Grabar la pantalla

También en la app instalada. `./scripts/run.sh debug -Demo grabacion` enseña el notch grabando sin grabar nada.

### V9.1 · Grabar y parar · Superada en parte (2026-12-24)

"Todo se ve bien en los vídeos." Dos grabaciones con la app instalada, a pantalla completa y con sonido, de 4 y de 14 s. Falta probar con una sola ventana.

1. Pon algo con sonido. Abre el panel, en la página de la casa, y pulsa "Record" ("Grabar").
2. macOS pregunta qué grabar. Elige la pantalla.
3. Espera unos segundos, abre el notch y pulsa "Stop" ("Parar"). Luego, el botón de la carpeta.
4. Reproduce el vídeo y compara los colores con los de la pantalla.
5. Repite con una ventana en vez de la pantalla, y con el altavoz tachado.

**Debe pasar:** macOS no pide ningún permiso. El panel se cierra antes de empezar. En el notch se ven un punto rojo y el tiempo, y al parar baja "Recording saved" ("Grabación guardada"). El vídeo está en Películas › PetNotch, con sonido la primera vez y sin él la segunda, y la ventana lo llena.

**Anota** si se entiende el selector de macOS, si deja pasar de la pantalla a una ventana, y si te estorba que el notch salga en el vídeo.

### V9.2 · Parar de otras formas · Pendiente

1. Graba, y para desde el icono que pone macOS en la barra de menús mientras se comparte la pantalla.
2. En Ajustes → Atajos, pon uno a "Start or stop recording" ("Empezar o parar de grabar") y úsalo para las dos cosas.
3. Graba y sal de PetNotch a mitad.
4. Graba, bloquea el Mac medio minuto y vuelve.
5. Pulsa "Record" y cierra el selector sin elegir nada.

**Debe pasar:** en las tres primeras el vídeo queda entero. En la última no pasa nada y se puede volver a grabar. **Anota** qué se ve en el vídeo de la cuarta: no se sabe.

### V9.3 · Tu voz · Pendiente

La grabación de 14 s se hizo con la voz activada y el vídeo quedó bien. Tardaba cinco segundos de más en guardarse: corregido el mismo día. Falta que digas si se te oye.

1. En la tarjeta, pulsa el micrófono. macOS pregunta: di que sí.
2. Pon una canción baja, graba la pantalla mientras hablas unos segundos y para.
3. Reproduce el vídeo en QuickTime. Luego ábrelo en el navegador, arrastrándolo a una pestaña.
4. Repite con el altavoz tachado: solo tu voz.
5. En Ajustes del Sistema → Privacidad y seguridad → Micrófono, quítaselo a PetNotch. Vuelve a pulsar el micrófono de la tarjeta.

**Debe pasar:** se oyen tu voz y la canción, también en el navegador, y a la vez que la imagen. En la carpeta queda un solo archivo, en MP4. Sin permiso, el micrófono no se enciende y se abren los Ajustes del Sistema.

**Anota** si hay eco sin auriculares, y si tu voz se oye baja al lado del sonido.

## Mac sin notch

### V10.1 · Notch dibujado · Pendiente

En un Mac que no lo tenga, como un MacBook Neo, o en un MacBook con un monitor y la tapa cerrada. Instala con el comando del README.

1. Mira el centro de la barra de menús: hay un notch negro y la mascota sale de detrás.
2. Deja el cursor encima y luego haz clic.
3. En Ajustes, apaga la isla y deja la mascota. Después, al revés.
4. Abre una app con muchos menús, como Safari, y mira si el notch tapa alguno.
5. Pon una app a pantalla completa y sal.

**Debe pasar:** el notch no baja de la barra de menús. La mascota pisa donde acaba y desaparece entera al esconderse, también con la isla apagada. Con las dos apagadas no queda nada. A pantalla completa se oculta, y vuelve solo.

**Anota** si el tamaño te parece bien, si la mascota se ve pequeña y si el notch tapa algún menú que uses.
