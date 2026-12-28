# Plan de la landing de PetNotch

Encargada y aprobada el 2026-12-24. **L1 a L4 están hechas.** Vive en su propio repositorio, [petnotch-web](https://github.com/Tinoco06/petnotch-web), público desde ese mismo día; en este Mac, en `../petnotch-web`. Está en [petnotch.site](https://petnotch.site) desde el 2026-12-25.

**Su trabajo:** que alguien entienda en cinco segundos qué es PetNotch, porque lo está usando, y lo instale.

**Son dos páginas, una por sistema,** cada una en inglés y, desde el 2026-12-25, en español. En la de Mac manda el notch; en la de Windows, su isla flotante, con lo que esa versión hace de verdad. Quien entra desde Windows va a la suya. Un botón lleva de una a otra y otro cambia de idioma, que nunca cambia solo. La guía para terminar la de Windows está en [docs/WINDOWS.md](https://github.com/Tinoco06/petnotch-web/blob/main/docs/WINDOWS.md) de ese repositorio.

## La idea

**La página tiene notch, y es PetNotch funcionando.** Arriba, en el centro, hay un notch negro fijo. Es a la vez el menú de la web y el producto: se abre al pasar el cursor, tiene sus tres páginas y sus botones hacen algo.

Al bajar, cada sección le hace hacer lo que cuenta. Llegas a la batería y la luz verde sube por el borde de la ventana hasta el notch. Llegas a la música y bailan. **El scroll no mueve decorado: enseña el producto.**

Ahí va toda la audacia. Lo demás, quieto y limpio.

## Dirección visual

**Sin degradados, sin sombras de adorno, sin tarjetas iguales en fila.** Colores planos, uno cada vez, y salen de los dibujos:

| Color | De dónde sale | Para qué |
|---|---|---|
| `#000000` | El notch | Solo el notch y la pantalla del portátil |
| `#FFFFFF` | — | Fondo de base |
| `#282E48` | El contorno de Pipo | Texto. Azul muy oscuro, no gris |
| `#4AC1C0` | La pelota y el icono de la app | Botón principal y pelota |
| `#EEA35C` `#A0BAD1` `#F3927B` | Milo, Nori y Tango | Fondo entero de la sección que presenta cada uno |

**El hero es la pantalla de cada computadora,** con los colores de quien vive en ella: así se sabe de un vistazo en cuál estás. El de Mac tiene barra de menús y Dock, sobre la barriga de Milo (`#F9E3C2`) y su pelo aclarado (`#F2B573`). El de Windows, barra de tareas, sobre el color de Nori. Propuesto y aprobado el 2026-12-25; antes las dos eran blancas y se confundían.

El texto oscuro se lee bien sobre todos ellos: 5,8 o más, y hace falta 4,5. **Una mascota no sale sobre su propio color,** porque no se la ve, ni dos veces en la misma pantalla.

**Letra:** la del sistema: San Francisco en un Mac y Segoe en Windows, las mismas de cada app. Sobrias, conocidas y sin nada que descargar.

**Composición:** texto alineado a la izquierda y línea corta. Solo el hero va centrado, porque el notch también lo está. En las demás, el texto cuelga del notch abierto, con su mismo ancho. **El borde de cada sección es el suelo** de las mascotas de la anterior.

```
┌ PetNotch ──────────────[ ▉▉▉▉▉▉▉ ] Milo ─── Install  (EN|ES) ┐
│                      ( Mac | Windows )                        │
│                   Your notch has a pet now                    │
│     Battery, timers, reminders and music beside your          │
│     MacBook’s camera. And someone who lives next door.        │
│                                                               │
│               [ Install PetNotch ]   Try it here              │
│      Nori         Coco    ● pelota      Pipo        Tango     │
│ ───────────────────────────────────────────────────────────── │
│                      ( ●  ▪  ▪  ▪  ▪ )  Dock                  │
└───────────────────────────────────────────────────────────────┘
```

## La página, de arriba abajo

| Sección | Qué cuenta | Qué se puede hacer | Qué pasa al bajar |
|---|---|---|---|
| **Hero** | Qué es, en una frase | Lanzar la pelota: la persiguen y juegan juntas. Un clic en una y salta. La tuya lo mira desde arriba. Al cargar, el notch se abre, suben las palabras del título, llegan corriendo y a la tuya se le cae la pelota | La pelota cae al portátil y van detrás |
| **Pruébalo** | Que es de verdad | Seis botones. En Mac: cargador, temporizador, escribir un recordatorio, canción, tarea y grabar. En Windows: volumen, auriculares, canción, cargador, cuenta atrás y recordatorio | La pantalla del portátil crece hasta ser la página, con el notch o la isla dentro. En el móvil, hasta ser la del móvil |
| **Lo que hace** | Tres, a lo grande. En Mac: cargador, concentración y avisos de tareas. En Windows: la línea de progreso, concentración y rendimiento. El resto, en una lista | Señalar una y verla arriba | En Mac, la luz del cargador sube por el borde. En Windows, la línea se llena y Tango anda por ella |
| **Las mascotas** | Quién es cada una | Elegir la tuya: sube de un salto, la que estaba baja, y te acompaña el resto de la visita. La pared toma su color | Quien vive arriba baja a saludar, y al volver deja su silueta con un cartel |
| **Ligero y privado** | Sin internet, sin cuenta, código abierto, y lo que gasta | — | Cada frase se enciende al leerla. Es el descanso |
| **Instalar** | Los pasos | Copiar la orden | — |
| **Preguntas** | Las diez de abajo | Abrirlas, también con el teclado | — |
| **Pie** | Quién lo hace y la licencia | — | Se van a dormir una a una |

**Preguntas frecuentes de Mac:** ¿funciona en mi Mac?, ¿es gratis?, ¿por qué se instala con la Terminal?, ¿gasta batería?, ¿qué puede ver y qué permisos pide?, ¿sirve a pantalla completa?, ¿puedo quitar la mascota y dejar el notch, o al revés?, ¿puedo dibujar la mía?, ¿hay versión para Windows?, ¿cómo lo quito?

## Reglas del movimiento

- Cuatro momentos ligados al scroll: la pelota, la pantalla que crece, la luz del cargador (en Windows, la línea) y las mascotas que se duermen.
- **Los textos también se mueven,** a petición del usuario. Las palabras de los títulos suben al llegar, un párrafo se enciende al ritmo de lo que cuenta, y alguna palabra hace lo que dice. Nada de bloques que aparecen flotando.
- **En el móvil pasa lo mismo que en el ordenador,** con el dedo en vez del cursor.
- **De Mac a Windows se pasa sin corte:** el notch se vuelve isla y el Dock, barra de tareas; rueda la palabra del título que cambia, y la mascota de arriba y la de abajo se cruzan.
- Lo que responde a un clic tarda menos de 0,3 s y se puede interrumpir.
- El notch usa los tiempos y las medidas de la app. Si algo no es igual, está mal.
- Con "Reducir movimiento", poses quietas y cambios inmediatos. Se entiende todo igual.

## Cómo se hace

- **Repositorio nuevo,** `petnotch-web`. Quien instala la app descarga todo este repositorio: con la web dentro, bajaría cosas que no usa.
- **Astro,** que entrega páginas ya hechas, y **GSAP** para el scroll y la pelota. GSAP es gratis entero, también para uso comercial.
- **Las mascotas son las de la app:** los mismos PNG y los mismos `manifest.json`, copiados con un script. Las cinco ocupan 136 KB.
- **Vercel** mientras se revisa, y **GitHub Pages** o el propio Vercel al lanzarla. La web vale para los dos sin tocar nada. El dominio, petnotch.site, es de Namecheap y apunta a Vercel.
- **Sin analítica ni cookies.** Un producto que presume de no espiar no puede hacerlo en su web.

### Skills

Son texto, sin programas, y con licencia MIT. Van solo en el repositorio de la web, y se leen antes de usarlas.

| De | Cuáles | Para qué |
|---|---|---|
| [Emil Kowalski](https://github.com/emilkowalski/skills) | `emil-design-eng`, `choreograph`, `animation-performance`, `fix-layout-shift`, `mobile-native`, `review-animations` | Acabado, ritmo entre varias cosas que se mueven y revisión final |
| [GSAP](https://github.com/greensock/gsap-skills), oficiales | `gsap-core`, `gsap-timeline`, `gsap-scrolltrigger`, `gsap-plugins`, `gsap-performance` | Usarlo bien |
| Anthropic | `frontend-design` | Dirección visual. Ya está instalada |

## Fases

| Fase | Qué queda hecho | Te lo enseño |
|---|---|---|
| L1 · Aspecto | El hero y una sección, quietos, con colores, letra y textos definitivos | **Hecha y aprobada** |
| L2 · Mascotas | Las cinco jugando juntas con la pelota | **Hecha** |
| L3 · Notch | El notch de la página, la isla de Windows y la demo del portátil | **Hecha** |
| L4 · Recorrido | Las demás secciones, los momentos de scroll, los textos que se mueven y las preguntas | **Hecha. Te toca verla entera** |
| L5 · Acabado | Lo que ven buscadores, IA y quien recibe el enlace, y verla en un iPhone, en Firefox y en Windows de verdad | **Lo primero, hecho el 2026-12-25.** Falta verla en los otros tres |
| L6 · Publicar | Anunciarla, probada en tu Mac y en un móvil | Solo cuando me lo digas |

**Comprobado en L4,** en Chrome y con el procesador frenado cuatro veces: 60 fotogramas por segundo en todo el recorrido, 139 KB la de Mac y 250 la de Windows, que lleva capturas, ninguna petición a otros sitios y sin saltos de diseño (CLS de 0,03 como mucho). En siete tamaños, con el teclado, con Reducir movimiento y sin JavaScript. **Con el motor de Safari,** a tamaño de ordenador y de móvil: sin errores y a 60. En Safari en un iPhone, en Firefox y en Windows, sin probar.

**Hecha cuando:** se entiende sin bajar, va fluida en tu MacBook, carga en menos de 2 s, nada salta al cargar, se usa entera con el teclado y todo lo que promete lo hace la app.

## Qué hace falta de ti

| Qué | Si no dices nada |
|---|---|
| **A quién quieres llegar.** Hoy PetNotch se instala pegando una orden en la Terminal: vale para quien programa, y pierde a casi todos los demás. Un botón de descarga normal exige la cuenta de desarrollador de Apple, 99 USD al año | Terminal, y el botón preparado para cambiarlo después |
| **Un vídeo tuyo** de 10 o 15 segundos con el notch de verdad, hecho con el botón de grabar y sin nada privado en pantalla | La web sale sin él |
| **Dominio** | La dirección de GitHub |
| **Dar permiso a Angelfmoncada** para escribir en `petnotch-web`, y avisarle: salen Nori y Tango, que son suyos, y su versión tiene una página entera, con capturas de su documentación. Le toca mejorarlas: su guía lo explica | Se le menciona en el pie. La página sirve como está |

## Cuidado con

- **"Dynamic Island" es una marca de Apple.** En la web se dice "notch" o "isla".
- Solo se ha probado en un MacBook Air de 15" con macOS 26.6. Se dice tal cual.
- La versión de Windows se descarga desde su página. El instalador no está firmado y Windows avisa: la página lo dice, y qué elegir.
- **Las cifras y lo que hace cada app están escritos en la web.** Si cambian aquí, hay que cambiarlos allí: `src/texts`.
