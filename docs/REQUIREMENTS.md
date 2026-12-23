# Requisitos

Prioridad: **M** = MVP, **D** = después del MVP, **O** = opcional y desactivado por defecto. Los requisitos de Milo se detallan en [LIVING_PETS.md](LIVING_PETS.md).

## Isla

| ID | Requisito | Prio. | Criterio de aceptación |
|---|---|---|---|
| ISL-01 | Alinearse con el notch real | M | Sin borde visible entre notch e isla en cualquier resolución con notch |
| ISL-02 | Reaccionar a cambios de pantalla, reposo y resolución | M | Se recoloca en menos de 1 s, sin reiniciar |
| ISL-03 | En reposo, medir lo mismo que el notch | M | Nada visible fuera del notch |
| ISL-04 | Estados compacto, vistazo y expandido | M | Hover → vistazo; clic → expandido; salir → reposo |
| ISL-05 | Transiciones interrumpibles | M | Invertir a mitad no produce saltos |
| ISL-06 | No robar el foco | M | Escribir en otra app no se interrumpe al expandir |
| ISL-07 | No bloquear clics fuera de lo visible | M | Prueba de regresión de clics superada |
| ISL-08 | No tapar iconos de la barra de menús | M | El ala derecha nunca supera el hueco libre |
| ISL-09 | Presente en todos los Spaces | M | Sin parpadeo al cambiar |
| ISL-10 | Comportamiento definido en pantalla completa | M | Según resultado de S1; por defecto, oculta |
| ISL-11 | Pantallas sin notch | M | La isla se oculta sin errores |
| ISL-12 | Cápsula simulada en pantallas sin notch | D | — |

## Módulos

| ID | Requisito | Prio. | Criterio de aceptación |
|---|---|---|---|
| VOL-01 | Mostrar cambios de volumen y silencio | M | Visible en menos de 100 ms; se retira a los 1,5 s |
| VOL-02 | Seguir el cambio de salida de audio | M | Funciona al conectar y desconectar auriculares |
| VOL-03 | Salidas sin control de volumen | M | No se muestra nada |
| BAT-01 | Avisar al conectar y desconectar el cargador | M | Una vez por evento |
| BAT-02 | Avisar con batería baja | M | Al cruzar el 20 % y el 10 %, sin repetir |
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
| SET-03 | Icono en la barra de menús con Ajustes, ocultar mascota y salir | M |
| SET-04 | Controles de mascota (ver LIVING_PETS) | M |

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
