# Visión del proyecto

## Qué es

PetNotch convierte el notch del MacBook en un lugar útil y vivo. En reposo no se nota. Cuando ocurre algo relevante, el notch crece, informa y vuelve a su sitio. Alrededor vive Milo, un gato pixel art con comportamiento propio.

## Para quién

Uso personal en un MacBook Air 15" M5 como primer objetivo. Será de código abierto, con licencia MIT: quien quiera puede compilarlo. Distribuirlo ya compilado exigiría certificado y notarización, y no está previsto.

## Principios

1. **Invisible hasta que aporta.** En reposo, la isla queda oculta tras el notch. En un Mac que no lo tiene se ve solo uno dibujado.
2. **Nunca estorba.** No roba el foco, no bloquea clics ajenos y no tapa iconos de la barra de menús.
3. **Nativo de verdad.** Swift, SwiftUI y AppKit. Sin Electron ni tecnologías web.
4. **Ligero.** Si una función no cabe en el presupuesto de consumo, no entra.
5. **Honesto con el sistema.** APIs oficiales por defecto. Las privadas son opcionales, aisladas y desactivadas de fábrica.
6. **El usuario manda.** Todo módulo se puede desactivar, incluido Milo.

## Las dos experiencias

| | Isla | Living Pets |
|---|---|---|
| Propósito | Informar y dar acceso rápido | Acompañar |
| Lenguaje visual | Negro continuo, como el notch. Cristal dentro, si luce sobre negro | Pixel art de 16 bits |
| Relación | Independientes. Cada una funciona con la otra apagada | |

## Alcance del MVP

- Isla integrada en el notch con estados compacto, vistazo y expandido.
- Módulos de batería y temporizador.
- Milo con cinco estados: IDLE, WALK, PLAY, REACT y SLEEP. Al abrir la isla, corre a esconderse.
- Ajustes: módulos, mascota, actividad y arranque automático.
- **Cero permisos de privacidad.**

## Después del MVP

- **Hecho el 2026-12-24,** para acercarla a la versión de Windows: pomodoro, modo concentración, recordatorios, calendario, atajos, música y dos mascotas más. El plan, en [INTEGRATION_PLAN.md](INTEGRATION_PLAN.md). Los botones de la música piden un permiso, y solo a quien los use.
- **También el 2026-12-24:** grabar la pantalla o una ventana, sin permisos. Con la voz, el del micrófono.
- **Por hacer:** estantería de archivos con DRAGGED, y funciones avanzadas opcionales.

## Fuera de alcance

- Pantalla de bloqueo.
- Sustituir el indicador nativo de volumen y brillo.
- Leer notificaciones de otras apps.
- Plugins de terceros cargados en tiempo de ejecución.
- Mac con Intel y versiones anteriores a macOS 26.
- Mac App Store. Las funciones privadas opcionales no pasarían la revisión.

## Señales de éxito

- Tras una semana de uso, sigue activada.
- Ningún clic perdido en la barra de menús.
- No destaca en el apartado de energía del Monitor de Actividad.
