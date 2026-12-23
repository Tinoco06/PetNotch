# Living Pets

Diseño técnico de Milo. La evidencia está en [TECHNICAL_RESEARCH.md](TECHNICAL_RESEARCH.md), secciones 4, 11, 12 y 13.

## Milo

Gato pixel art. Curioso, juguetón, tranquilo y algo perezoso.

## Dónde vive

Milo camina por la **franja de la barra de menús**, con las patas en su borde inferior, y pasa **por detrás del notch**: desaparece por un lado y aparece por el otro. El hardware lo oculta sin máscaras.

```
 menús de la app │ zona izq. │█████ notch █████│ zona der. │ iconos
─────────────────┴───────────┴── Milo pasa ────┴───────────┴────────
```

| Límite | Regla |
|---|---|
| Derecha | El menor entre 140 pt y el hueco libre antes del primer icono, menos 8 pt |
| Izquierda | 50 pt por defecto, configurable a 0. No se puede saber dónde acaban los menús sin Accesibilidad |
| Hueco derecho menor que Milo | Solo se asoma parcialmente tras el notch |
| Isla en `peek` o `expanded` | Milo se esconde tras el notch |
| Pantalla completa o sin notch | Oculto y detenido |

Los valores son iniciales y se ajustan en el spike S2. La zona se expresa **relativa al notch** y se recalcula con cada cambio de geometría.

**Contrapartida:** Milo captura clics en su rectángulo, unos 48×33 pt. Si está sobre un menú, ese trozo no se puede pulsar. Por eso la zona izquierda es corta.

## Ventana

`PetPanel`, separada de la isla y con la [configuración común](TECHNICAL_RESEARCH.md#3-configuración-de-la-ventana). Su nivel es uno menos que el de la isla, para que la isla lo tape. Cubre la zona completa y no se mueve: se mueve la capa de Milo dentro.

Queda en nivel 25, el de los iconos de la barra de menús. El orden entre ambos se comprueba en S2.

## Render

```swift
@MainActor
protocol PetRenderer: AnyObject {
    func play(_ clip: PetClip, loops: Bool, onFinish: (@MainActor () -> Void)?)
    func move(toX x: CGFloat, duration: TimeInterval, onFinish: (@MainActor () -> Void)?)
    func freeze()                       // detiene donde se ve ahora
    func setFacing(_ facing: Facing)
    var visiblePosition: CGPoint { get }
}
```

`CALayerPetRenderer`, el renderizador elegido (D-04):

- Una `CALayer` con `CAKeyframeAnimation` discreta sobre `contents` para los fotogramas y `CABasicAnimation` sobre la posición para caminar.
- La app solo despierta en los cambios de estado, no en cada fotograma.
- `freeze()` lee `presentation()` antes de cancelar, para que no haya saltos.
- Girar es un reflejo horizontal de la capa. No hace falta arte duplicado.
- `actions` implícitas desactivadas y filtro `.nearest`.

**Migración futura a SpriteKit.** Tendrá sentido si hacen falta física, partículas o varios personajes complejos. `SpriteKitPetRenderer` cumpliría el mismo protocolo con tres condiciones: `SKView` del tamaño del sprite, 10 fps y `isPaused` fuera de uso. El resto del diseño no cambia.

## Arte

| Aspecto | Especificación |
|---|---|
| Lienzo | 32 × 22 px, línea de suelo en la fila inferior |
| Escala | Mayor número entero de píxeles de render con el que 22 px caben en el alto del notch. Aquí 3, es decir 48 × 33 pt |
| Paleta | 16 colores como máximo, con contorno legible sobre fondos claros y oscuros |
| Formato | PNG con transparencia, una tira horizontal por estado |
| Transparencia | Solo opaco o transparente. Sin semitransparencias en los bordes |
| Orientación | Mirando a la derecha |

| Estado | Fotogramas | fps | Bucle |
|---|---|---|---|
| IDLE | 4, más 2 de parpadeo | 4 | Sí |
| WALK | 6 | 8 | Sí |
| PLAY | 8 | 8 | Sí |
| REACT | 5 | 10 | No |
| SLEEP | 4 | 2 | Sí |

`Resources/Pets/Milo/manifest.json` describe cada clip:

```json
{
  "id": "milo", "name": "Milo", "canvas": [32, 22],
  "clips": {
    "idle": { "file": "idle.png", "frames": 6, "fps": 4, "loop": true },
    "walk": { "file": "walk.png", "frames": 6, "fps": 8, "loop": true }
  }
}
```

`PetAssetManager` valida el manifiesto al cargar: archivos presentes, ancho = fotogramas × 32 y clips obligatorios. Si algo falla, la mascota no aparece y Ajustes indica el motivo. Al cargar, recorta el margen transparente de cada fotograma para reducir la zona que captura clics.

**Primero, arte provisional.** F4 y F5 usan spritesheets provisionales con este mismo formato. El arte definitivo se produce después de validar en la pantalla real la nitidez, la escala, las animaciones y el comportamiento. Al compartir formato, se sustituye sin tocar código.

## Máquina de estados

Un solo estado a la vez y un solo punto de cambio: `PetStateMachine.handle(event, now) -> [PetCommand]`. Es pura: recibe reloj y generador aleatorio, y devuelve órdenes para el renderizador.

| Estado | Entra | Permanencia | Sale | Interacciones |
|---|---|---|---|---|
| **IDLE** | Inicio, fin de otro estado | 4–12 s | Sorteo de personalidad | Hover, clic, cursor |
| **WALK** | Sorteo | Hasta el destino | Llega, o interrupción | Hover, clic |
| **PLAY** | Sorteo, doble clic, cursor cercano y movido | 3–6 s | Tiempo | Clic |
| **REACT** | Clic, caricia | Un ciclo | Fin del clip, o doble clic → PLAY | Solo doble clic |
| **SLEEP** | 90 s sin interacción, o sorteo | 60–300 s | Tiempo, clic, caricia | Clic, hover |
| RUN *(después)* | Cursor brusco cerca | Hasta el destino | Llega | Clic |
| DANCE *(después)* | Empieza la música | Mientras suene | Para la música | Clic |
| DRAGGED *(después)* | Arrastre > 4 pt | Mientras se sujete | Se suelta: vuelve a la zona | Ninguna |
| HIDDEN *(después)* | Sorteo, petición del usuario | 20–120 s | Tiempo, petición | Ninguna |

Prioridad: `DRAGGED > HIDDEN por usuario > REACT > DANCE > PLAY, RUN > WALK > SLEEP > IDLE`. Un evento de menor prioridad se descarta, no se encola. Única excepción: el doble clic pasa de REACT a PLAY.

Ocultar temporalmente la mascota sí está en el MVP: detiene el motor y retira la ventana. Lo que se pospone es HIDDEN como comportamiento animado.

Garantías contra fallos visuales:

- Cada cambio de estado lleva un número de generación. Los avisos de fin de una animación anterior se ignoran.
- Toda interrupción pasa por `freeze()`.
- REACT tiene 0,8 s de enfriamiento para que varios clics no lo reinicien.

## Personalidad

Pesos configurables para el sorteo al salir de IDLE:

| Siguiente | Milo |
|---|---|
| Seguir en IDLE | 0,35 |
| WALK | 0,30 |
| PLAY | 0,15 |
| SLEEP | 0,20 |

- **Anti-repetición:** el peso de la última acción se divide entre 3, y no hay más de dos iguales seguidas.
- **Actividad** (Ajustes): Tranquilo ×0,5, Normal ×1, Activo ×1,5 sobre WALK y PLAY. Después se normaliza.
- Con semilla fija, la secuencia es reproducible en pruebas.

## Interacción

| Gesto | Respuesta |
|---|---|
| Cursor a menos de 120 pt | Mira hacia él |
| Hover ≥ 0,6 s moviendo el cursor encima | Caricia → REACT |
| Clic | REACT |
| Doble clic | PLAY |
| Clic derecho | Menú: ocultar 1 hora, Ajustes |

La distancia se consulta a 5 Hz solo en IDLE y PLAY. En SLEEP, oculto o con la pantalla dormida, no se consulta. Sin monitores globales de eventos.

Para distinguir clic y doble clic sin retraso, REACT empieza de inmediato y un segundo clic a tiempo lo convierte en PLAY.

## Accesibilidad y control

| Control | Comportamiento |
|---|---|
| Activar mascota | Al apagarla se destruyen ventana, motor y texturas |
| Animaciones | Apagadas: Milo quieto en una pose |
| Reducir movimiento | Sin paseos ni bucles: poses fijas con fundido |
| Actividad | Tranquilo, Normal, Activo |
| Ocultar temporalmente | 1 hora o hasta reabrir |
| Sonidos | El MVP no tiene sonidos; el ajuste llega con ellos |
| Elegir mascota | El selector aparece cuando haya una segunda |

Milo se oculta a VoiceOver: es decorativo.

## Módulos del brief

| Propuesto | Dónde queda |
|---|---|
| PetEngine | `Pets/PetEngine`: coordina y programa los cambios |
| PetStateMachine, PetPersonality | `PetCore`: lógica pura |
| PetRenderer, PetAnimator | Un protocolo: con Core Animation, animar y dibujar es lo mismo |
| PetInteractionManager | `Pets/PetInteractionManager` |
| PetAssetManager | `Pets/PetAssetManager` |

## Aceptación del MVP

| Criterio | Cómo se comprueba |
|---|---|
| Aparece alrededor del notch | Visual, en dos resoluciones |
| Animaciones correctas | Revisión de los cinco clips |
| No sale de la zona | Prueba automática: 10 000 pasos simulados sin salir |
| Reacciona a cursor y clics | Guion manual |
| Sin fallos entre estados | Prueba automática de todas las transiciones, más clics repetidos a mano |
| No interfiere | Prueba de clics fuera de su rectángulo |
| Se oculta y se desactiva | La memoria baja al desactivar |
| Consumo controlado | PERF-02 y PERF-03 |
