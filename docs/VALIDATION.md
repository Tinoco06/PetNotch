# Validación manual

Lo que solo puede confirmar una persona delante de la pantalla. **Nada de esta lista se da por bueno hasta que el usuario anote el resultado.**

Estados: **Pendiente**, **Superada** o **Fallida**, con la fecha y lo observado.

## F0 · Base

Preparación: `./scripts/run.sh`

| ID | Qué hacer | Qué debe pasar | Estado |
|---|---|---|---|
| V0.1 | Mira la barra de menús, a la derecha | Se ve el icono, una pantalla con notch, nítido y del mismo color que los demás | Pendiente |
| V0.2 | Pulsa el icono y elige "Salir de Project Island" | El icono desaparece y `pgrep -x ProjectIsland` no devuelve nada | Pendiente |
| V0.3 | Ejecuta `sleep 5; ./scripts/run.sh`, cambia a otra app y escribe sin parar hasta que aparezca el icono | No se pierde ninguna letra y tu app sigue activa | Pendiente |
