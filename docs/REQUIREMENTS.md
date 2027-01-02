# Requisitos

Prioridad: **M** = MVP, **D** = después del MVP, **O** = opcional y desactivado por defecto. Los requisitos de Milo se detallan en [LIVING_PETS.md](LIVING_PETS.md).

Los de prioridad M están programados. Ninguno se da por cumplido hasta superar su prueba en [VALIDATION.md](VALIDATION.md).

## Isla

| ID | Requisito | Prio. | Criterio de aceptación |
|---|---|---|---|
| ISL-01 | Alinearse con el notch real | M | Sin borde visible entre notch e isla en cualquier resolución con notch |
| ISL-02 | Reaccionar a cambios de pantalla, reposo y resolución | M | Se recoloca en menos de 1 s, sin reiniciar |
| ISL-03 | En reposo, quedar oculta tras el notch | M | Nada visible fuera del notch |
| ISL-04 | Estados compacto, vistazo y expandido | M | Cursor encima → vistazo; clic → expandido; salir → reposo |
| ISL-05 | Transiciones interrumpibles | M | Invertir a mitad no produce saltos |
| ISL-06 | No robar el foco | M | Escribir en otra app no se interrumpe al expandir |
| ISL-07 | No bloquear clics fuera de lo visible | M | Prueba de regresión de clics superada |
| ISL-08 | No tapar iconos de la barra de menús | M | El ala derecha nunca supera el hueco libre |
| ISL-09 | Presente en todos los Spaces | M | Sin parpadeo al cambiar |
| ISL-10 | Comportamiento definido en pantalla completa | M | Se oculta, y vuelve sola al salir. Se puede mostrar también ahí, en Ajustes |
| ISL-11 | Mac sin notch | M | Dibuja uno en la pantalla principal, sin salirse de la barra de menús. Si alguna pantalla tiene notch, usa ese |
| ISL-13 | Con las alas fuera, una sola línea con el notch físico | M | No se ve el escalón entre los dos |
| ISL-12 | ~~Cápsula simulada en pantallas sin notch~~ | — | Es el notch dibujado de ISL-11 |

## Módulos

| ID | Requisito | Prio. | Criterio de aceptación |
|---|---|---|---|
| BAT-01 | Avisar al conectar y desconectar el cargador | M | Una vez por evento |
| BAT-02 | Avisar con batería baja | M | Al cruzar el 20 % y el 10 %, sin repetir |
| BAT-03 | Decir cuánta batería queda al pasar el cursor | M | Porcentaje y tiempo. Si macOS aún no lo sabe, solo el porcentaje |
| TIM-01 | Temporizador: empezar, alargar, pausar y cancelar | M | Se ve en el notch mientras corre. Al acabar avisa, suena y la mascota lo celebra |
| TIM-02 | Que mirarlo no cueste | M | En el notch cambia una vez por minuto, y cada segundo solo en el último. Cumple PERF-01 |
| TSK-01 | Avisar cuando una tarea termina, falla o espera | M | Se ve en menos de 0,5 s, con el nombre de la tarea. Queda en el panel hasta quitarlo |
| TSK-02 | No frenar ni alterar a quien avisa | M | Menos de 50 ms, sin escribir nada y con salida 0 |
| MED-01 | Mostrar y controlar Music y Spotify | M | Título, artista, reproducir, anterior y siguiente. Carátula, de Music y con permiso |
| MED-02 | No lanzar apps cerradas | M | Con Music cerrado, nada lo abre |
| MED-03 | Permiso denegado | M | La tarjeta lo dice y lleva a Ajustes del Sistema; sin insistir |
| SHF-01 | Soltar archivos y recuperarlos después | D | Conserva referencias; marca los que ya no existen |
| BRI-01 | Mostrar cambios de brillo | O | API privada; si falla, el módulo se desactiva solo |
| NOW-01 | Now Playing de cualquier app | O | API privada; si falla, vuelve a MED-01 |

## Integración con Windows

Encargada el 2026-12-24. El plan, en [INTEGRATION_PLAN.md](INTEGRATION_PLAN.md).

| ID | Requisito | Prio. | Criterio de aceptación |
|---|---|---|---|
| UNI-01 | Al conectar el cargador, una luz verde sube de la esquina al notch | M | Una vez por conexión. No roba clics fuera de la barra. Con Reducir movimiento no sale, y el aviso sí |
| UNI-02 | Las mismas cinco mascotas que en Windows | M | Los mismos dibujos, píxel a píxel |
| UNI-03 | Panel con páginas | M | Recuerda la última, y un clic en algo en marcha abre la suya |
| UNI-04 | Cronómetro | M | Se ve en el notch y cumple TIM-02 |
| UNI-05 | Pomodoro de 25, 5 y 15 minutos, en 4 rondas | M | Cada fase espera al usuario. Trabajando activa el modo concentración |
| UNI-06 | Modo concentración | M | Solo aparece lo importante. Lo que cambie el usuario manda |
| REM-01 | Escribir un recordatorio en el notch, con sus palabras | M | Entiende día, hora y repetición en español y en inglés, y lo enseña antes de guardar |
| REM-02 | Que suene a su hora | M | También si la app estaba cerrada, el Mac dormido o la isla oculta: entonces, al volver. Sin repetirse |
| REM-03 | Posponer, dar por hecho y borrar | M | 10 minutos más. El que se repite conserva su próxima vez |
| REM-04 | Escribir sin perder la app de delante | M | Sigue delante, y al terminar tiene el teclado |
| CAL-01 | El mes y la hora en otras ciudades | M | Empieza la semana como diga macOS. Hasta tres ciudades |
| KEY-01 | Atajos para abrir el panel, escribir un recordatorio y concentrarse | M | Desde cualquier app, también a pantalla completa, sin permisos. Ninguno al principio |
| KEY-02 | Que un atajo no estorbe | M | No deja elegir uno de macOS ni con un solo modificador |
| REC-01 | Grabar la pantalla, una ventana o una app desde el panel | M | Se elige en el selector de macOS, sin permiso de grabación de pantalla. El panel no sale en el vídeo |
| REC-02 | Saber que se está grabando, y pararlo | M | Punto rojo y tiempo en el notch. Se para en el panel, con un atajo o desde la barra de menús de macOS |
| REC-03 | No perder el vídeo | M | Se guarda aunque se cierre la app, y la pantalla no se apaga sola a mitad |
| REC-04 | Que se vea como en la pantalla | M | Mismo tamaño en píxeles y mismos colores. Una ventana llena el vídeo, sin marco |
| REC-05 | Añadir la voz | M | Apagada al principio. El permiso se pide al activarla. Sin él no se graba mudo: se avisa antes. Se oye también al compartir el vídeo, junto al sonido del Mac |

## Ajustes

| ID | Requisito | Prio. |
|---|---|---|
| SET-01 | Activar y desactivar cada módulo | M |
| SET-02 | Abrir al iniciar sesión, desactivado por defecto | M |
| SET-08 | Ajustes en pestañas: Isla, Mascota, Productividad, Atajos y General | M |
| SET-03 | Icono en la barra de menús con Ajustes, ocultar mascota y salir. Ajustes se abre también al abrir la app otra vez | M |
| SET-04 | Controles de mascota (ver LIVING_PETS) | M |
| SET-05 | Encender y apagar la isla entera | M |
| SET-06 | Mostrar a pantalla completa, desactivado por defecto | S |
| SET-07 | Elegir entre varias mascotas | S |

## Rendimiento

Presupuestos derivados de las [mediciones](TECHNICAL_RESEARCH.md#5-animaciones), con margen. Se miden en compilación *release*, con media de 60 s.

| ID | Situación | CPU | Despertares/s | Memoria |
|---|---|---|---|---|
| PERF-01 | Isla en reposo, sin mascota | ≤ 0,1 % | ≤ 3 | ≤ 30 MB |
| PERF-02 | Milo despierto | ≤ 0,5 % | ≤ 12 | ≤ 40 MB |
| PERF-03 | Milo dormido | ≤ 0,1 % | ≤ 3 | ≤ 40 MB |
| PERF-04 | Pantalla dormida o sesión bloqueada | ≤ 0,05 % | ≤ 1 | — |
| PERF-05 | Transición de la isla | 60 fps sin tirones perceptibles | — | — |

Superar un presupuesto bloquea la fase, no se anota como deuda.

Última medición, el 2026-12-23: PERF-01 a PERF-04 se cumplen ([tabla](OVERNIGHT_REPORT.md#7-rendimiento-medido), en tandas de 15 a 30 s, más cortas de lo que pide este documento). Con el nuevo comportamiento de Milo solo se han repetido PERF-02, en 55 s, y PERF-03, en 15 s ([resultado](CHANGELOG.md)). PERF-05 está sin comprobar: hace falta alguien que mire.

**Después de abrir Ajustes no se cumple la memoria.** Todas esas medidas son con la app recién abierta. El 2026-12-24, tras hora y media de uso normal, ocupaba 46 MB con la mascota. Repetido por partes en una prueba: abrir Ajustes sube de 12 a 39 MB y al cerrarla se queda en 35; abrirla otra vez no suma. Abrir las páginas del panel y escribir un recordatorio, unos 13 MB más, también solo la primera vez. No es una fuga: son cosas que macOS carga una vez y no devuelve. Falta decidir si se reduce o se cambia el límite.

Estos límites cuentan solo la app. Milo también hace trabajar a macOS, que es quien lo dibuja, y ahí gasta más ([cuánto](TECHNICAL_RESEARCH.md#lo-que-cuesta-dibujar)). Eso no tiene límite todavía.

## Calidad

| ID | Requisito | Prio. |
|---|---|---|
| A11Y-01 | Respetar Reducir movimiento, Reducir transparencia y Aumentar contraste, también si cambian en marcha | M |
| A11Y-02 | Etiquetas de VoiceOver en todos los controles | M |
| PRIV-01 | Ninguna conexión de red ni telemetría | M |
| PRIV-02 | Ningún permiso de privacidad, salvo el de los botones de la música y el del micrófono, para la voz de las grabaciones | M |
| PRIV-03 | Pedir cada permiso al usar la función que lo necesita, con explicación previa | M |
| REL-01 | Un módulo que falla se desactiva sin afectar al resto | M |
| REL-02 | 24 h de uso con reposos incluidos, sin cierres ni crecimiento sostenido de memoria | M |
| COMP-01 | macOS 26.0 o posterior, Apple Silicon | M |
