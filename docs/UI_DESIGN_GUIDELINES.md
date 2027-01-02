# Guía de diseño

Los valores numéricos son los que usa la app y viven en un único archivo, `UI/DesignTokens.swift`. Siguen siendo puntos de partida hasta que se validen en pantalla.

## Idea central

El notch es negro porque es un agujero en la pantalla. La isla solo parece hardware si **la parte que toca el notch es negro puro y opaco**. El cristal empieza donde termina el hardware.

| Zona | Material |
|---|---|
| Franja del notch y alas | Negro `#000000` opaco, siempre |
| Cuerpo expandido | Negro continuo, el mismo de la franja |
| Tarjetas dentro del cuerpo | Blanco al 10 % sobre el negro. Liquid Glass, por evaluar ([V2.6](VALIDATION.md#f2--estados-y-animación)) |
| Milo | Pixel art, sin contenedor |

No se usa cristal en el borde superior: revelaría la silueta del notch.

## Claro y oscuro

La isla es **negra en ambos modos**, igual que el hardware. Su contenido usa siempre la paleta para fondo oscuro. Cambian según el modo:

- La sombra del panel expandido: más marcada en claro.
- Un borde de 0,5 pt en blanco al 12 %, solo en oscuro, para separarla de fondos negros.
- La ventana de Ajustes, que sigue al sistema.

## Estados

| Estado | Ancho | Alto | Esquinas inferiores | Contenido |
|---|---|---|---|---|
| Reposo | Notch − 4 pt | Notch − 2 pt | 10 pt | Nada |
| Reposo, con un notch dibujado | El 10,8 % de la pantalla, 184 pt como mucho | La barra de menús − 1 pt | 10 pt, y 6 pt arriba | Nada |
| Compacto | Notch + 36 pt a la izquierda y 60 a la derecha | Notch + 1 pt | 10 pt | Un icono a la izquierda, un dato a la derecha |
| Compacto, con un notch dibujado | El mismo | El mismo | 10 pt | Dentro: el icono a la izquierda y el dato a la derecha |
| Vistazo | Notch + 30 pt por lado, o lo que midan las alas | Notch + 28 pt | 16 pt | La batería y el tiempo que queda, en una línea |
| Expandido | 380 pt | 40 pt + 60 por tarjeta | 24 pt | Una tarjeta por módulo de la página elegida. A la izquierda del notch, las páginas; a la derecha, el modo concentración y Ajustes |

- En reposo queda 2 pt por dentro del notch a los lados y por abajo (`idleInset`), para no asomar nunca. Los demás estados parten del notch completo.
- El ala izquierda va corta porque puede tapar menús de la app activa, y no hay forma de saber dónde acaban.
- El ala derecha se omite si no cabe entera antes del primer icono, con 4 pt de aire. Un dato cortado no informa.
- Las esquinas superiores son una curva cóncava de 6 pt que se funde con el borde de la pantalla. En reposo no existe.
- Los radios interiores son concéntricos: el del panel menos la separación. Las tarjetas usan 12 pt.

### Cursor

| Gesto | Respuesta |
|---|---|
| Pasar por el notch | Nada |
| Quedarse 0,25 s | Vistazo. Sin batería no hay nada que enseñar y no se abre |
| Clic | Panel abierto |
| Salir | Se cierra a los 0,30 s. Con el panel abierto hay 8 pt de margen. Mientras se escribe, no |

La isla responde también en la primera fila de la pantalla, que es donde el cursor suele acabar.

### Contenido por contexto

| Contexto | Compacto | Expandido |
|---|---|---|
| Tarea | Una línea bajo el notch, con la forma del vistazo: icono, nombre y qué ha pasado. Contorno de 1,5 pt y resplandor suave en verde, rojo o naranja, que se desvanecen hacia arriba. Sin sonido. 6 s, o 10 si espera | El último aviso, cuántos más hay, ir a su app y borrar |
| Temporizador | Reloj naranja · minutos, y segundos en el último | Parado, cuatro tiempos y el cronómetro. En marcha, lo que falta, a qué hora acaba, +5 min, pausa y cancelar |
| Fin del temporizador | Campana amarilla · "¡Listo!", 15 s | Igual que parado |
| Cronómetro | Reloj naranja · segundos en el primer minuto, y luego minutos | Lo que lleva, pausa y cancelar |
| Grabación | Punto rojo · segundos en el primer minuto, y luego minutos. Al acabar, una línea con contorno verde, o rojo si ha fallado, 6 s | Interruptores del sonido y de la voz, enseñar el último vídeo y grabar. En marcha, el tiempo y parar |
| Pomodoro | Diana naranja al trabajar, taza menta al descansar · minutos | Lo que falta, la ronda, pausa, saltar y parar |
| Fin de una fase | Una línea bajo el notch, con contorno del color de lo que toca ahora. 15 s | La siguiente, a la espera |
| Cargador | Antes, una barra verde de 4 pt sube por el borde izquierdo desde la esquina de abajo y entra en el notch: 0,9 s en llegar y 0,55 en vaciarse. Luego, rayo verde · porcentaje, con contorno verde, 3 s. El rayo recibe la luz: destello blanco, una onda y dos latidos | Porcentaje y tiempo, si se conoce |
| Batería baja | Batería roja · porcentaje, 4 s | Igual |
| Recordatorio | Una línea bajo el notch: campana y texto, con contorno amarillo. 20 s | El que ha sonado, para posponer o dar por hecho; si no, el siguiente. Al escribir, lo que se ha entendido en amarillo o, sin hora, tres para elegir |
| Calendario | — | El mes a la izquierda, con hoy en rojo. A la derecha, la fecha y hasta tres ciudades. Ocupa tres filas |
| Canción nueva | Una línea bajo el notch: carátula, título y artista si cabe, con contorno rosa. 5 s | Carátula, título, artista y tres botones. Sin permiso, "Permitir…" |
| Modo concentración, con el atajo | Luna · "Activado" o "Desactivado", 2 s | La luna de la cabecera |
| Archivos (F8) | Bandeja · cantidad | Miniaturas arrastrables |

## Movimiento

| Transición | Muelle (duración, rebote) |
|---|---|
| Aparecer compacto | 0,35 s · 0,15 |
| Vistazo | 0,30 s · 0,20 |
| Expandir | 0,45 s · 0,20 |
| Contraer | 0,35 s · 0 |

- **La forma va primero.** El contenido entra 80 ms después, con fundido y un desenfoque de 6 pt. Al contraer, sale en 0,1 s, antes que la forma.
- Contraer nunca rebota: descubriría el notch.
- Todo es interrumpible y parte de la posición visible.
- Los bucles usan Core Animation, nunca `TimelineView`.

## Liquid Glass

Por ahora no se usa. Sobre negro el efecto es muy sutil, y solo se puede juzgar mirando la pantalla (spike S3). Si gusta, se aplica así:

- Solo en las tarjetas del panel y sus controles, agrupados en un `GlassEffectContainer`.
- Nunca cristal sobre cristal, ni en la franja del notch.

Los botones son propios porque los controles del sistema se ven apagados en una ventana que nunca es la principal.

## Tipografía e iconos

- Fuente del sistema. Compacto, 12 pt semibold. Expandido: 15 pt semibold para títulos, 13 pt para cuerpo y 11 pt para detalles.
- Cifras con `.monospacedDigit()` para que no bailen.
- SF Symbols de peso medio.
- Icono de la app: `Resources/AppIcon.icns`, con Milo bajo el notch. Lo dibuja `scripts/make-icon.swift` desde su sprite. A 16 y 32 píxeles, solo la cara.
- Icono de la barra de menús: `Resources/MenuBarIconTemplate.pdf`, vectorial, 18 × 18 pt y monocromo. El sufijo `Template` hace que macOS lo adapte a claro y oscuro.
- Truncar al final. Sin marquesinas en el MVP.

## Color

| Uso | Valor |
|---|---|
| Texto principal / secundario | Blanco / blanco al 60 % (`islandSecondary`: el del sistema no se aclara con Aumentar contraste) |
| Cargador conectado | Verde del sistema |
| Batería baja | Rojo del sistema |
| Temporizador y trabajo | Naranja |
| Descanso | Menta |
| Recordatorios | Amarillo |
| Música | Rosa |
| Modo concentración | Índigo |
| Hoy, en el calendario | Rojo |
| Grabando | Rojo |

El color nunca es la única señal: siempre acompaña a un icono o texto.

## Accesibilidad

| Ajuste del sistema | Respuesta |
|---|---|
| Reducir movimiento | Fundidos de 0,2 s en lugar de muelles; Milo en poses fijas |
| Reducir transparencia | Nada que cambiar mientras no haya cristal: la isla es opaca |
| Aumentar contraste | Borde de 1 pt en blanco al 40 %; texto secundario al 80 % |
| VoiceOver | Cada control con etiqueta y valor, y una acción para abrir y cerrar sin cursor. A Milo no lo anuncia: es un adorno |

Zona pulsable mínima de 28 pt de alto en el panel expandido.

## Milo junto a la isla

- La escala y la paleta de Milo están en [LIVING_PETS.md](LIVING_PETS.md#arte).
- El pixel art no se usa en la isla, ni el cristal en Milo.
- Cuando la isla se abre, Milo se aparta. En compacto, un ala puede taparlo durante el aviso: su ventana va por debajo. La información manda.

## Qué evitar

- Mostrar algo en reposo "para que se vea que funciona".
- Más de dos elementos en compacto.
- Un dato cortado a una letra. O cabe, o no sale.
- Avisos que se repiten.
- Sombras alrededor del notch en compacto.
