# PATCH Beyond Phase B: diagnóstico del movimiento

## Causa raíz

El mapa de entrada ya contenía WASD y las flechas, y `player_controller.gd`
estaba asociado al `CharacterBody2D`. El controlador leía `Input.get_vector()`,
actualizaba `velocity` y llamaba a `move_and_slide()`; las colisiones y la
posición inicial también permitían el movimiento.

El defecto observable estaba en `patchesse_placeholder.gd`: el controlador
llama a `set_motion()` en cada paso de física y esa función reiniciaba el
temporizador de animación en cada llamada. Por eso el temporizador nunca
alcanzaba el intervalo de cambio de cuadro y Patchesse parecía inmóvil aunque
su posición sí cambiaba. La corrección reinicia el temporizador y el cuadro
solo cuando cambia el estado entre quietud y movimiento o cambia la dirección.

La pausa del reloj científico es administrada por la API Python; no pausa el
`SceneTree`. Las interfaces desactivan el control del personaje al abrirse y lo
restauran al cerrarse.

## Cambios

- `client/godot/scripts/patchesse_placeholder.gd`: conserva el avance de los
  cuadros de caminata entre pasos de física.
- `client/godot/tests/movement_smoke_test.gd`: verifica la posición real del
  `CharacterBody2D`, los cuadros de caminata, WASD, flechas, diagonal
  normalizada, paredes, interacción con estación, recuperación al cerrar la
  interfaz y movimiento mientras la API Python pausa y reanuda el reloj.
- `client/godot/project.godot`: la ruta al recurso de traducción se corrigió en
  el commit anterior (`151461e`), porque apuntaba a un archivo generado que no
  existe (`en.translation`) en vez del recurso importado (`en.en.translation`).

No se cambió el motor científico ni se eliminaron colisiones.

## Verificación

- Godot 4.7.2, prueba de movimiento headless con la API Python en loopback:
  ```text
  PASS: input, movement, animation, walls, interaction, UI recovery, paused clock, Python API
  ```
- Regresiones Phase A/B: `python -m pytest -q` — 84 pruebas aprobadas.
- Escena principal Godot headless: salida 0. El proceso mostró un aviso al
  intentar escribir `user://logs/godot.log` en el directorio de usuario del
  entorno restringido; no reportó errores de GDScript durante el arranque.

La prueba de movimiento envía eventos de teclado sintéticos y comprueba el
cambio de posición, pero no valida el foco del teclado ni la entrada física en
una ventana gráfica. Esa comprobación manual sigue siendo útil en el equipo del
usuario.
