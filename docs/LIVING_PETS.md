# Living Pets

Diseño técnico de las mascotas. Se explica con Milo, la primera; las demás se comportan igual y solo cambia el dibujo. **Implementado con arte provisional y sin validar en pantalla**: las pruebas pendientes son V4.x y V5.x de [VALIDATION.md](VALIDATION.md#f4--milo-visible). La evidencia está en [TECHNICAL_RESEARCH.md](TECHNICAL_RESEARCH.md), secciones 4, 11, 12 y 13.

## Milo

Gato pixel art. Curioso, juguetón, tranquilo y algo perezoso.

## Las que se pueden elegir

| Mascota | Qué es | Juega |
|---|---|---|
| Milo | Gato naranja con collar turquesa. La que sale si no se elige otra | Con una pelota, a zarpazos |
| Coco | Dálmata con collar rojo | Con el pecho en el suelo, tras una pelota que bota |
| Pipo | Pingüino azul con bufanda roja | A patadas con una pelota |
| Nori | Cría de foca. De la versión de Windows | Con lo que tenga delante |
| Tango | Cangrejo. De la versión de Windows | Con las pinzas en alto |

Solo una a la vez, y solo su arte está en memoria. Se eligen en Ajustes, en el menú o con clic derecho.

**Añadir otra** no exige tocar código: una carpeta en `Resources/Pets/` con su `manifest.json` y sus cinco PNG. La app la encuentra sola. Con dibujos en texto, van en `Art/<nombre>/` y se convierten con `scripts/make-sprites.swift <nombre>`. Añade su nombre a `PetArtTests` para que se compruebe, y ejecuta `scripts/make-previews.swift` para tener su animación del README.

**Bailan.** Milo, Coco y Pipo tienen un clip propio, `dance`, compuesto con sus otros gestos y una nota musical. Nori y Tango usan el de jugar, que ya es un baile.

**Son las mismas que en Windows,** con el mismo formato. `SharedPetTests` compara los dibujos de las dos carpetas: si cambias uno aquí, cópialo en `windows/assets/pets/`, y al revés. Nori trae además gestos que esta app todavía no usa: sentarse, saltar, despertarse, curiosear y dejarse acariciar.

El lienzo no tiene que medir lo mismo. Cada una se dibuja con los píxeles más grandes que caben en el notch, así que Nori y Tango los tienen algo mayores.

## Dónde vive

Milo vive **detrás del notch** y sale a la **franja de la barra de menús**, con las patas en su borde inferior. Sale, anda un poco, se sienta y casi siempre se duerme; al rato vuelve a casa. El hardware lo oculta sin máscaras.

**Detrás del notch no se dibuja nada.** Tampoco lo cruza andando: se esconde por un lado y la próxima vez puede salir por el otro. Antes lo cruzaba, y eran más de cinco segundos de animación que nadie veía.

```
 menús de la app │ zona izq. │█████ notch █████│ zona der. │ iconos
─────────────────┴───────────┴── su casa ──────┴───────────┴────────
```

| Límite | Regla |
|---|---|
| Derecha | El menor entre 140 pt y el hueco libre antes del primer icono, menos 8 pt |
| Izquierda | 50 pt, en `PetStage.Limits`. Con 0 no saldría por ese lado. No se puede saber dónde acaban los menús sin Accesibilidad |
| Un lado donde no cabe entera | No sale por ahí. **Se para siempre entera a la vista**, nunca a medias tras el notch |
| Isla en `peek` o `expanded` | Milo corre a esconderse tras el notch. Dormido no molesta: se queda y la isla lo tapa |
| Pantalla completa | Oculto y detenido, salvo con "Mostrar a pantalla completa" |
| Sesión bloqueada o pantalla apagada | Oculto y detenido |
| Mac sin notch | Vive junto al que dibuja la app, que lo tapa igual al esconderse |

Los valores son iniciales y se ajustan en el spike S2. La zona se expresa **relativa al notch** y en píxeles de arte, así que Milo siempre cae en la rejilla.

Los iconos de la barra de menús se comprueban antes de cada salida y, con Milo a la vista, cada 30 segundos. Si uno nuevo le quita el sitio, Milo se aparta en ese plazo.

**Los pies van 2 pt por encima del borde inferior del notch**, a la altura de la isla en reposo. Más abajo se le verían al pasar por detrás. A cambio, las dos primeras filas del lienzo quedan fuera de la pantalla y el arte debe dejarlas vacías.

**Contrapartida:** Milo captura clics en el rectángulo de su dibujo, 48×30 pt como mucho. Si está sobre un menú, ese trozo no se puede pulsar. Por eso la zona izquierda es corta.

## Ventana

Un `OverlayPanel` como el de la isla, con la [configuración común](TECHNICAL_RESEARCH.md#3-configuración-de-la-ventana), pero un nivel por debajo para que la isla lo tape. No se mueve: se mueve la capa de Milo dentro. Cubre la zona completa y 120 pt más alrededor, desde donde Milo ya ve venir el cursor.

Queda en nivel 25, el de los iconos de la barra de menús. No importa quién quede encima: la zona termina 8 pt antes del primer icono.

## Render

```swift
protocol PetRenderer: AnyObject {
    var x: Int { get }                        // dónde se ve ahora, también andando
    var spriteFrame: CGRect { get }
    func play(_ clip: PetSprites.Clip, rate: Double)
    func face(_ facing: PetFacing)
    func move(to x: Int, duration: TimeInterval)
    func stop()                               // se queda donde se ve
    func hide()
}
```

`CALayerPetRenderer`, el renderizador elegido (D-04):

- Una capa con `CAKeyframeAnimation` discreta sobre `contentsRect`: una sola imagen por clip, y se ve un trozo cada vez.
- Otra animación discreta sobre la posición: Milo avanza a la vez que cambia el fotograma, 2 px de arte por paso. Así el pie apoyado no se mueve del sitio, y macOS redibuja 8 veces por segundo y no 16.
- La app solo despierta en los cambios de estado, no en cada fotograma. Quien gasta es macOS, según [cuántas veces cambia el dibujo](TECHNICAL_RESEARCH.md#lo-que-cuesta-dibujar).
- `stop()` lee `presentation()` antes de cancelar, para que no haya saltos.
- Girar es un reflejo horizontal de la capa. No hace falta arte duplicado.
- `actions` implícitas desactivadas y filtro `.nearest`.

`PetAnimator` está entre la máquina de estados y el renderizador: elige el clip, ajusta su ritmo para que los pies no resbalen y, con Reducir movimiento, lo cambia todo por poses.

**Migración futura a SpriteKit.** Tendrá sentido si hacen falta física, partículas o varios personajes complejos. `SpriteKitPetRenderer` cumpliría el mismo protocolo con tres condiciones: `SKView` del tamaño del sprite, 10 fps y `isPaused` fuera de uso. `PetEngine`, `PetAnimator` y `PetCore` no cambian.

## Arte

| Aspecto | Especificación |
|---|---|
| Lienzo | 32 × 22 px, línea de suelo en la fila inferior y las dos superiores vacías |
| Escala | Mayor número entero de píxeles de render con el que 22 px caben en el alto del notch. Aquí 3, es decir 48 × 33 pt |
| Paleta | 16 colores como máximo, con contorno legible sobre fondos claros y oscuros |
| Formato | PNG con transparencia, una tira horizontal por estado |
| Transparencia | Solo opaco o transparente. Sin semitransparencias en los bordes |
| Orientación | Mirando a la derecha |

| Estado | Fotogramas | fps | Bucle |
|---|---|---|---|
| IDLE | 4, más 2 de parpadeo | 4 | Sí, con una secuencia de 10,5 s |
| WALK | 6 | 8 | Sí |
| PLAY | 8 | 8 | Sí |
| REACT | 5 | 10 | No |
| SLEEP | 4 | 2 | Sí |
| DANCE, opcional | 8 | 5 | Sí |

Al andar, el pie apoyado retrocede 2 px por fotograma. A 8 fps son 16 px/s: es la velocidad a la que no resbala, y por eso está en el manifiesto. El cuerpo avanza esos mismos 2 px en el mismo instante.

**Al dibujar el definitivo, cuenta los cambios por segundo**, no los fotogramas: son lo que gasta batería. Ahora IDLE cambia unas 2 veces por segundo y SLEEP, una. WALK y PLAY cambian 8, pero duran poco. SLEEP se queda quieto tras seis vueltas (`laps`), unos 24 segundos: desde ahí no cambia nada. Los repetidos de `sequence` no cuentan: el renderizador los junta.

`Resources/Pets/Milo/manifest.json` describe cada clip:

```json
{
  "id": "milo", "name": "Milo", "canvas": [32, 22],
  "clips": {
    "idle": { "file": "idle.png", "frames": 6, "fps": 4, "loop": true, "sequence": [0, 0, 1, 1, 2, 2, 3, 3, 0, 5] },
    "walk": { "file": "walk.png", "frames": 6, "fps": 8, "loop": true, "speed": 16 },
    "sleep": { "file": "sleep.png", "frames": 4, "fps": 2, "loop": true, "mirrors": false, "laps": 6 }
  }
}
```

| Opcional | Para qué |
|---|---|
| `sequence` | Orden de los fotogramas. Permite respirar varias veces y parpadear una |
| `speed` | Píxeles de arte por segundo, en los clips que se desplazan |
| `mirrors` | `false` si no se debe reflejar al mirar a la izquierda, porque lleva letras |
| `laps` | Vueltas de un clip en bucle antes de quedarse quieto en su primer fotograma |

`PetAssetManager` valida el manifiesto al cargar: archivos presentes, ancho = fotogramas × 32 y clips obligatorios. Si algo falla, la mascota no aparece y el menú de la app indica el motivo. Al cargar, recorta el margen transparente de cada clip para reducir la zona que captura clics.

**El arte actual es provisional.** Es original, hecho para este proyecto, sin partes de terceros. El definitivo se produce después de validar en la pantalla real la nitidez, la escala, las animaciones y el comportamiento.

Para cambiarlo hay dos caminos, y ninguno toca código:

- **Con PNG:** sustituye los archivos de `Resources/Pets/Milo/` y ajusta `manifest.json`.
- **Con texto:** edita `Art/Milo/*.txt`, una letra por píxel, y ejecuta `scripts/make-sprites.swift Milo`.

## Máquina de estados

Un solo estado a la vez y un solo punto de cambio: `PetStateMachine.handle(evento, at: ahora, x: posición) -> PetAction?`. Es pura: recibe el instante y una semilla para el azar, y devuelve lo que hay que dibujar, o nada si no cambia.

| Estado | Entra | Permanencia | Sale | Interacciones |
|---|---|---|---|---|
| **IDLE** | Inicio, fin de otro estado | 4–12 s | Sorteo de personalidad | Hover, clic, cursor |
| **WALK** | Sorteo | Hasta el destino | Llega, o interrupción | Hover, clic |
| **PLAY** | Sorteo, doble clic, cursor cercano y movido | 3–6 s | Tiempo | Clic |
| **REACT** | Clic, caricia | Un ciclo | Fin del clip, o doble clic → PLAY | Solo doble clic |
| **SLEEP** | 45 s sin interacción, o sorteo | 120–300 s | Tiempo, clic, caricia | Clic, caricia |
| **RUN** | Se abre la isla | Hasta el notch | Llega → HIDDEN | Ninguna |
| **HIDDEN** | Vuelve a casa, se esconde de la isla, no se ve, o no hay sitio | En casa, 20–60 s; el doble en Tranquilo. Si no, mientras dure | Le apetece salir, se cierra la isla, se vuelve a ver, o hay sitio | Ninguna |
| **DANCE** | Empieza una canción, o sorteo en vez de PLAY mientras suena | 6–10 s | Tiempo, para la música | Clic |
| DRAGGED *(F8)* | Arrastre | Mientras se sujete | Se suelta: vuelve a la zona | Ninguna |

DRAGGED está programado y probado, pero no se activa hasta que el manifiesto tenga un clip con su nombre. Sin clip `dance`, la mascota no baila. RUN usa el de andar, 2,5 veces más rápido, si no hay uno propio.

Mientras corre un temporizador se queda al otro lado de las alas de la isla, y en cuanto está quieta se duerme hasta que acabe. Un clic la despierta un momento. Al terminar se levanta y juega; si estaba tras el notch, sale primero. Con la isla abierta o sin que se la vea, no hace nada.

**Baila un rato y no toda la canción:** la música suena horas, y [dibujar gasta](TECHNICAL_RESEARCH.md#lo-que-cuesta-dibujar). Con cada canción se despierta o sale de casa para bailar. Con el pomodoro o un temporizador en marcha, no.

Cuando una tarea termina, también lo celebra. Si falla o espera, da un respingo, como con un clic.

Prioridad: `DRAGGED > HIDDEN > RUN > REACT > DANCE > PLAY > WALK > SLEEP > IDLE`. Un evento de menor prioridad se descarta, no se encola. Única excepción: el doble clic pasa de REACT a PLAY.

Ocultar temporalmente la mascota es otra cosa: detiene el motor y retira la ventana.

Garantías contra fallos visuales:

- **Los plazos los pone la máquina de estados**, que sabe cuánto dura cada cosa. No hay avisos de fin de animación, así que ninguno puede llegar tarde (D-15).
- Toda interrupción empieza por `stop()`, donde se la ve.
- REACT tiene 0,8 s de enfriamiento para que varios clics no lo reinicien.
- Al cambiar de escritorio sigue a la vista hasta que el gesto termina, y al volver está donde estaba, dormido si dormía. El descanso sigue contando mientras no se le ve: si su hora llegó entonces, sale o despierta a los 2 segundos de volver.
- PLAY y DANCE duran vueltas enteras de su animación, para no cortarla a mitad de un salto.

## Personalidad

Pesos configurables para el sorteo al salir de IDLE:

| Siguiente | Milo |
|---|---|
| Seguir en IDLE | 0,35 |
| WALK, la mitad de las veces a casa | 0,25 |
| PLAY | 0,10 |
| SLEEP | 0,30 |

- **Anti-repetición:** el peso de la última acción se divide entre 3, y no hay más de dos iguales seguidas.
- **Actividad** (en el menú): Tranquilo ×0,5, Normal ×1, Activo ×1,5. Multiplica WALK, PLAY y lo que aguanta despierto, y divide lo que duerme y lo que se queda en casa.
- Con semilla fija, la secuencia es reproducible en pruebas.

Así reparte el tiempo si nadie le hace caso, simulando 200 horas:

| Actividad | Dormido | En casa | Sentado | Andando | Jugando |
|---|---|---|---|---|---|
| Tranquilo | 93,1 % | 2,7 % | 3,7 % | 0,3 % | 0,1 % |
| Normal | 85,6 % | 4,5 % | 8,3 % | 1,1 % | 0,5 % |
| Activo | 76,6 % | 6,3 % | 13,8 % | 2,2 % | 1,0 % |

Es así a propósito, a petición del usuario: que descanse casi siempre para gastar lo menos posible. En la versión anterior, en Normal, se movía el 43 % del tiempo. Si en pantalla parece mucho o poco, están en `PetPersonality` y en `PetStateMachine.Timing`.

## Interacción

| Gesto | Respuesta |
|---|---|
| Cursor a menos de 120 pt | Mira hacia él |
| Cursor moviéndose cerca 1,5 s | PLAY, como mucho una vez por minuto |
| Mover el cursor encima 0,6 s | Caricia → REACT |
| Clic | REACT |
| Doble clic | PLAY |
| Clic derecho | Menú: apagar, actividad, ocultar 1 hora |

Solo se entera de lo que pasa en su ventana, y solo quieto y despierto: IDLE y PLAY. Dormido atiende a clics y caricias; andando, a los clics. No hay monitores globales: macOS avisa de que el cursor ha entrado en la zona y, mientras sigue dentro, se mira dónde está cinco veces por segundo, o una si está parado ([investigación, 13](TECHNICAL_RESEARCH.md#13-cursor-cerca-de-milo)).

Para distinguir clic y doble clic sin retraso, REACT empieza de inmediato y un segundo clic a tiempo lo convierte en PLAY.

## Accesibilidad y control

| Control | Comportamiento |
|---|---|
| Activar mascota | En el menú. Al apagarla se destruyen ventana, motor y texturas |
| Actividad | En el menú: Tranquilo, Normal, Activo |
| Ocultar temporalmente | En el menú: 1 hora o hasta reabrir |
| Reducir movimiento | Sin paseos ni bucles: poses fijas con fundido |
| Animaciones | En Ajustes. Apagadas, se queda en poses fijas |
| Sonidos | El MVP no tiene sonidos; el ajuste llega con ellos |
| Elegir mascota | El selector aparece cuando haya una segunda |

Milo se oculta a VoiceOver: es decorativo.

## Módulos del brief

| Propuesto | Dónde está |
|---|---|
| PetEngine | `Pets/PetEngine`: une todo y programa el siguiente cambio |
| PetStateMachine, PetPersonality | `PetCore`: lógica pura |
| PetRenderer | `Pets/PetRenderer`, el protocolo, y `Pets/CALayerPetRenderer` |
| PetAnimator | `Pets/PetAnimator` |
| PetInteractionManager | `Pets/PetInteractionManager` |
| PetAssetManager | `Pets/PetAssetManager` |

Además: `PetHost` la enciende y la apaga, `PetStage` convierte puntos en píxeles de arte y `PetZone` (en `PetCore`) dice por dónde puede andar.

## Aceptación del MVP

| Criterio | Cómo se comprueba |
|---|---|
| Aparece alrededor del notch | Visual, en dos resoluciones: V4.1 y V1.4 |
| Animaciones correctas | Revisión de los cinco clips: V4.2 |
| No sale de la zona | Prueba automática: 10 000 cambios simulados sin salir |
| Reacciona a cursor y clics | Guion manual: V5.1 y V5.2 |
| Sin fallos entre estados | Prueba automática de todas las transiciones, más clics repetidos a mano: V5.2 |
| No interfiere | `diagnose.swift`, y a mano V4.3 |
| Se oculta y se desactiva | Prueba automática de que se libera entera, y V5.3 |
| Consumo controlado | PERF-02 y PERF-03 |
