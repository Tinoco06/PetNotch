# Plan de integración entre Mac y Windows

PetNotch existe en dos sistemas: esta app y [la de Windows](../windows/README.md), de Angelfmoncada. Este plan dice cómo acercarlas para que se sientan el mismo producto. Encargado el 2026-12-24.

**Criterio:** se comparten las funciones, los nombres, las mascotas y las reglas de cada función. No se comparten el código ni la forma: en Mac, el notch; en Windows, la píldora. Lo que el sistema ya hace bien no se repite.

## Qué tiene cada una

| Función | Mac | Windows | Decisión |
|---|---|---|---|
| Milo, Coco y Pipo | Sí | Sí | Mismos dibujos |
| Nori y Tango | Sí (U1) | Sí | Mismos dibujos |
| Batería | Sí | Sí | — |
| Luz del cargador hasta la isla | Sí (U1) | No | Propuesta para Windows |
| Cuenta atrás | Sí | Sí | — |
| Cronómetro | Sí (U1) | Sí | — |
| Pomodoro de 25/5/15 y 4 rondas | Sí (U1) | Sí | Mismas reglas |
| Modo concentración | Sí (U1) | Sí | Mismas reglas |
| Panel con páginas | Sí (U1) | Sí | Mismo orden: Ahora, Concentración, Calendario |
| Recordatorios | Sí (U2) | Sí | Mismas repeticiones. Aquí se escriben en el notch |
| Calendario del mes y otras ciudades | Sí (U2) | Sí | Sin leer las citas |
| Atajos de teclado | Sí (U3) | Sí | Sin ninguno al principio |
| Música | Sí (U4) | Sí | En Mac, solo Music y Spotify |
| Baile con la música | Sí (U4) | Solo Nori | Propuesta para Windows |
| Grabar la pantalla | Sí (U5) | No | Windows ya trae Recortes. Allí lo decide quien la mantiene |
| Avisos de tareas y Claude Code | Sí | En su lista | Propuesta para Windows: la misma orden `notify` |
| Volumen | No | Sí | Se queda así: macOS ya enseña el suyo (D-25) |
| Rendimiento, accesos rápidos, red, Bluetooth | No | Sí | Aplazado: macOS ya lo ofrece, o pide permisos |

## Fases

Se hicieron seguidas, por encargo. Cada una se cierra cuando la ves funcionando en tu pantalla.

### U1 · Concentración, mascotas y luz del cargador

**Programada el 2026-12-24. Validación manual pendiente:** de V7.1 a V7.6, en [VALIDATION.md](VALIDATION.md#u1--integración-con-windows).

- **Luz del cargador.** Al conectarlo, una barra verde sube por el borde izquierdo desde la esquina de abajo, dobla arriba y entra en el notch. Al llegar, se abre el aviso con el porcentaje.
- **Nori y Tango.**
- **Panel con páginas,** en el hueco que había a los lados del notch: no lo hace más alto. A la derecha, el modo concentración y Ajustes.
- **Cronómetro,** en la tarjeta del temporizador.
- **Pomodoro,** con sus rondas. Cada fase espera a que le des a empezar.
- **Modo concentración.** Solo aparece lo importante: batería baja, temporizadores que acaban y tareas que te esperan. Lo demás queda en el panel. El pomodoro lo activa mientras trabajas.

**Hecho cuando:** los criterios UNI-01 a UNI-06 de [REQUIREMENTS.md](REQUIREMENTS.md) están superados y se cumplen los presupuestos PERF.

### U2 · Recordatorios y calendario

**Programada el 2026-12-24. Validación manual pendiente:** V8.1 y V8.2.

- **Recordatorios que se escriben en el notch,** como se dicen: "llamar a Ana mañana a las 9" o "regar cada lunes a las 8 am". En español y en inglés, sin red. Debajo se lee lo que ha entendido antes de guardarlo.
- Una vez, a diario, entre semana o cada semana. Al sonar, se pueden posponer 10 minutos. Se guardan en el Mac y, si la app estaba cerrada, suenan al abrirla.
- **Página Calendario:** el mes y la hora en tres ciudades como mucho, que se eligen en Ajustes.

**El spike del teclado salió bien:** el panel lo recibe sin activar la app y lo devuelve sin parpadear ([sección 4.5](TECHNICAL_RESEARCH.md#45-escribir-en-el-panel)). En Windows se escriben en Ajustes, porque allí la isla no toma el teclado.

### U3 · Atajos de teclado

**Programada el 2026-12-24. Validación manual pendiente:** V8.3.

- Abrir el panel, escribir un recordatorio y activar el modo concentración. Funcionan también sobre una app a pantalla completa.
- Con el panel abierto así, las flechas cambian de página y Escape lo cierra.
- Ninguno al principio, como en Windows: cualquier combinación podría ser ya de otra app.
- **Sin el de ocultar la isla,** que en Windows sí está: aquí en reposo no se ve, y apagarla pararía los temporizadores.

### U4 · Música

**Programada el 2026-12-24. Validación manual pendiente:** V8.4. Es la F7 de [IMPLEMENTATION_PLAN.md](IMPLEMENTATION_PLAN.md#f7--multimedia).

- **Lo que suena en Music o Spotify,** sin ningún permiso: lo cuentan ellas mismas con cada cambio.
- Al empezar una canción baja el título un momento, y la tarjeta queda en la página Ahora. No ocupa las alas mientras suena: serían horas tapando menús y con la mascota apartada.
- **La mascota baila** al empezar cada canción.
- Los botones de anterior, pausa y siguiente son lo único de la app que pide permiso (Automatización), la primera vez que se pulsan.

**Límites:** nada de otras apps ni de páginas web. Si la música ya sonaba al abrir PetNotch, no se entera hasta el siguiente cambio. Carátula, solo de Music y con el permiso dado; la de Spotify habría que descargarla.

**La firma se queda como estaba,** así que macOS vuelve a preguntar tras cada actualización. Que lo recuerde exige una firma estable, como la de la cuenta de desarrollador.

### U5 · Grabar la pantalla

**Programada el 2026-12-24. Validación manual pendiente:** de V9.1 a V9.3. Encargada aparte; en Windows no está.

- **Un botón en la página de la casa.** Sale el selector de macOS, eliges la pantalla o una ventana y empieza a grabar. En el notch se ve el tiempo, y ahí mismo se para.
- **Sin permiso de grabación de pantalla.** Al elegirlo tú en ese selector, macOS deja grabar solo eso y solo hasta que se para ([sección 7 bis](TECHNICAL_RESEARCH.md#7-bis-grabar-la-pantalla)).
- Con el sonido del Mac, con tu voz, con los dos o sin nada. La voz es lo único que pide un permiso, el del micrófono, y solo al activarla. El vídeo, en Películas › PetNotch.
- También con un atajo, para poder parar sin que el panel salga en el vídeo.

**Límites:** no graba un trozo de la pantalla: el selector de macOS no lo ofrece. El notch sale en el vídeo, con el tiempo. Con el sonido y la voz a la vez y sin auriculares, el micrófono recoge también los altavoces, y puede oírse eco.

## Para proponer a Windows

Sin tocar su carpeta: lo decide quien la mantiene.

1. La orden `notify done|failed|waiting`, con los mismos colores y los mismos hooks de Claude Code.
2. La luz del cargador en portátiles.
3. El baile de Milo, Coco y Pipo: es un clip más, con el mismo formato (`dance`).
4. Entender "mañana a las 9" al escribir un recordatorio.
5. Los mismos nombres en los ajustes. Hoy coinciden Pomodoro, Focus mode, Reminders, Calendar y Productivity.

## Cómo se evita que se separen

- Dos pruebas de esta app miran la carpeta de Windows: una compara los dibujos de las cinco mascotas y otra, los tiempos del pomodoro.
- Una función nueva se apunta en la tabla de arriba antes de empezarla.
