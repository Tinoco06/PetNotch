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
| ISL-11 | Pantallas sin notch | M | La isla se oculta sin errores |
| ISL-13 | Con las alas fuera, una sola línea con el notch físico | M | No se ve el escalón entre los dos |
| ISL-12 | Cápsula simulada en pantallas sin notch | D | — |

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
| MED-01 | Mostrar y controlar Music y Spotify | D | Título, artista, carátula, reproducir, anterior, siguiente |
| MED-02 | No lanzar apps cerradas | D | Consultar con Music cerrado no lo abre |
| MED-03 | Permiso denegado | D | Estado claro con acceso a Ajustes; sin insistir |
| SHF-01 | Soltar archivos y recuperarlos después | D | Conserva referencias; marca los que ya no existen |
| BRI-01 | Mostrar cambios de brillo | O | API privada; si falla, el módulo se desactiva solo |
| NOW-01 | Now Playing de cualquier app | O | API privada; si falla, vuelve a MED-01 |

## Ajustes

| ID | Requisito | Prio. |
|---|---|---|
| SET-01 | Activar y desactivar cada módulo | M |
| SET-02 | Abrir al iniciar sesión, desactivado por defecto | M |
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

Estos límites cuentan solo la app. Milo también hace trabajar a macOS, que es quien lo dibuja, y ahí gasta más ([cuánto](TECHNICAL_RESEARCH.md#lo-que-cuesta-dibujar)). Eso no tiene límite todavía.

## Calidad

| ID | Requisito | Prio. |
|---|---|---|
| A11Y-01 | Respetar Reducir movimiento, Reducir transparencia y Aumentar contraste, también si cambian en marcha | M |
| A11Y-02 | Etiquetas de VoiceOver en todos los controles | M |
| PRIV-01 | Ninguna conexión de red ni telemetría | M |
| PRIV-02 | Ningún permiso de privacidad en el MVP | M |
| PRIV-03 | Pedir cada permiso al activar la función que lo usa, con explicación previa | D |
| REL-01 | Un módulo que falla se desactiva sin afectar al resto | M |
| REL-02 | 24 h de uso con reposos incluidos, sin cierres ni crecimiento sostenido de memoria | M |
| COMP-01 | macOS 26.0 o posterior, Apple Silicon | M |
