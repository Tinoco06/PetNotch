# PetNotch

Convierte el notch del MacBook en una isla dinámica, con una mascota pixel art que vive a su lado. App nativa en Swift, sin dependencias, sin permisos y sin conexión a la red.

**En desarrollo.** Funciona, pero falta validarla en pantalla. Solo se ha probado en un MacBook Air de 15" con macOS 26.6.

## Qué hace

- **Isla:** oculta en reposo. Avisa de cambios de volumen, del cargador y de batería baja. Con el cursor encima enseña un resumen y con un clic abre el panel.
- **Mascota:** Milo (gato), Coco (dálmata) o Pipo (pingüino). Sale de detrás del notch, anda un poco, se sienta y se duerme. Responde a clics y caricias.
- **Ajustes:** enciende o apaga cada cosa por separado.

## Requisitos

- Mac con Apple Silicon y macOS 26 o posterior. Sin notch, la app funciona pero no enseña nada.
- Para compilar, las Command Line Tools de Xcode: `xcode-select --install`

## Instalar

```bash
./scripts/build-app.sh release
```

La app queda en `build/PetNotch.app`. Muévela a Aplicaciones y ábrela. Para ver los ajustes, usa el icono de la barra de menús o abre la app otra vez.

## Consumo

Medido en un MacBook Air M5, solo la app: menos de un 0,01 % de CPU y unos 15 MB, con Milo en marcha. Detrás del notch y dormido no se dibuja nada.

## Desarrollo

```bash
./scripts/run.sh     # compila y abre
./scripts/test.sh    # pruebas
```

- [Arquitectura](docs/ARCHITECTURE.md)
- [Plan](docs/IMPLEMENTATION_PLAN.md)
- [Investigación técnica](docs/TECHNICAL_RESEARCH.md)
- [Mascotas](docs/LIVING_PETS.md), y cómo cambiar su dibujo o añadir otra

Una mascota nueva es una carpeta en `Resources/Pets/`, sin tocar código. Una función nueva es una carpeta en `Sources/ProjectIsland/Modules/` y una línea en `ModuleRegistry`.

## Licencia

[MIT](LICENSE). Los dibujos de las mascotas son originales y van incluidos.
