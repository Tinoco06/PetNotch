# Guía de diseño

Los valores numéricos son puntos de partida. Se calibran en pantalla y viven en un único archivo, `UI/DesignTokens.swift`.

## Idea central

El notch es negro porque es un agujero en la pantalla. La isla solo parece hardware si **la parte que toca el notch es negro puro y opaco**. El cristal empieza donde termina el hardware.

| Zona | Material |
|---|---|
| Franja del notch y alas | Negro `#000000` opaco, siempre |
| Cuerpo expandido | Negro continuo, el mismo de la franja |
| Controles dentro del cuerpo | Liquid Glass |
| Milo | Pixel art, sin contenedor |

No se usa cristal en el borde superior: revelaría la silueta del notch.

## Claro y oscuro

La isla es **negra en ambos modos**, igual que el hardware. Su contenido usa siempre la paleta para fondo oscuro. Cambian según el modo:

- La sombra del panel expandido: más marcada en claro.
- Un borde de 0,5 pt en blanco al 12 %, solo en oscuro, para separarla de fondos negros.
- La ventana de Ajustes, que sigue al sistema.

## Estados

| Estado | Ancho | Alto | Contenido |
|---|---|---|---|
| Reposo | Notch | Notch | Nada |
| Compacto | Notch + alas de hasta 60 pt | Notch | Un icono a la izquierda, un dato a la derecha |
| Vistazo | Notch + 60 pt | Notch + 28 pt | Una línea de contexto |
| Expandido | 380 pt | 160 pt, máximo 220 | El módulo activo |

El ala derecha nunca supera el hueco libre de la barra de menús. Si no cabe, el dato pasa a la izquierda o se omite.

### Forma

- Esquinas inferiores: 10 pt en compacto, 24 pt en expandido.
- Esquinas superiores: curva cóncava de 6 pt que se funde con el borde de la pantalla.
- Los radios interiores son concéntricos: radio exterior menos separación.

### Contenido por contexto

| Contexto | Compacto | Expandido |
|---|---|---|
| Volumen | Altavoz · barra | — |
| Silencio | Altavoz tachado · "Silencio" | — |
| Cargador | Rayo · porcentaje | Porcentaje y tiempo, si se conoce |
| Batería baja | Batería roja · porcentaje | Igual, con texto |
| Música | Carátula · ecualizador | Carátula, título, artista, controles |
| Archivos | Bandeja · cantidad | Miniaturas arrastrables |

## Movimiento

| Transición | Muelle (duración, rebote) |
|---|---|
| Aparecer compacto | 0,35 s · 0,15 |
| Vistazo | 0,30 s · 0,20 |
| Expandir | 0,45 s · 0,20 |
| Contraer | 0,35 s · 0 |

- **La forma va primero.** El contenido entra 80 ms después, con fundido y desenfoque leve. Al contraer, el contenido sale antes.
- Contraer nunca rebota: descubriría el notch.
- Todo es interrumpible y parte de la posición visible.
- Los bucles usan Core Animation, nunca `TimelineView`.

## Liquid Glass

- Solo en controles: botones (`.buttonStyle(.glass)`) y deslizadores.
- Agrupados en un `GlassEffectContainer`.
- Nunca cristal sobre cristal.
- Como el fondo es negro, el efecto será sutil. Si en S3 no aporta, se usan rellenos en blanco al 10 %.

## Tipografía e iconos

- Fuente del sistema. Compacto 12 pt semibold; expandido 13 pt para cuerpo y 15 pt semibold para títulos.
- Cifras con `.monospacedDigit()` para que no bailen.
- SF Symbols de peso medio.
- Icono de la barra de menús: `Resources/MenuBarIconTemplate.pdf`, vectorial, 18 × 18 pt y monocromo. El sufijo `Template` hace que macOS lo adapte a claro y oscuro.
- Truncar al final. Sin marquesinas en el MVP.

## Color

| Uso | Valor |
|---|---|
| Texto principal / secundario | Blanco / blanco al 60 % |
| Cargando | Verde del sistema |
| Batería baja | Rojo del sistema |
| Acento | El del usuario |

El color nunca es la única señal: siempre acompaña a un icono o texto.

## Accesibilidad

| Ajuste del sistema | Respuesta |
|---|---|
| Reducir movimiento | Fundidos de 0,2 s en lugar de muelles; Milo en poses fijas |
| Reducir transparencia | Rellenos sólidos en lugar de cristal |
| Aumentar contraste | Borde de 1 pt en blanco al 40 %; texto secundario al 80 % |
| VoiceOver | Cada control con etiqueta y valor |

Zona pulsable mínima de 28 × 28 pt en el panel expandido.

## Milo junto a la isla

- La escala y la paleta de Milo están en [LIVING_PETS.md](LIVING_PETS.md#arte).
- El pixel art no se usa en la isla, ni el cristal en Milo.
- Cuando la isla se abre, Milo se aparta. La información manda.

## Qué evitar

- Mostrar algo en reposo "para que se vea que funciona".
- Más de dos elementos en compacto.
- Avisos que se repiten.
- Sombras alrededor del notch en compacto.
