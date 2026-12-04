# Phase B — Intuitive UX and Progressive Mission Guidance

**Fecha de verificación:** 4 de diciembre de 2026. **Alcance:** cliente Godot,
interfaz, onboarding, progreso de Mission 00 y
regresiones. Los cambios permanecen locales; no se creó commit ni se subieron.

## Resultado

Se incorporó el tutorial interactivo de nueve lecciones, separado del progreso
de misión; una guía gradual para Mission 00 con ocho objetivos obligatorios
estables; un panel de comunicaciones más legible; y un panel TLM que mantiene
visible la unidad y la procedencia del último paquete. El progreso, la
telemetría, los eventos y el estado del enlace siguen viniendo de la API Python.

## Causa raíz y correcciones

| Hallazgo | Corrección |
|---|---|
| El avance de misión podía depender de eventos individuales, lo que permitía cambiar el denominador o contar varias veces un mismo objetivo. | Mission 00 usa ocho IDs obligatorios únicos y un total fijo de 8; NAV y el tutorial tienen contadores independientes. Rechazos y sesiones antiguas no avanzan la misión. |
| La lección de movimiento observaba solo el desplazamiento de un frame; a velocidad normal ningún frame alcanzaba su umbral. | La lección acumula la distancia real recorrida durante la acción. La prueba funcional verifica la posición y el avance del tutorial con eventos de teclado. |
| Las lecciones de pausa podían darse por completas sin que Python confirmara la operación solicitada. | Pause/Resume/Next Event requieren el resultado correspondiente de la API; una petición de telemetría no termina hasta recibir el paquete. |
| Monitores COM y estaciones especializadas mezclaban encabezados, gráficos e instrucciones con contenedores hermanos que no compartían un layout estable. | Se corrigió la jerarquía vertical de workstation y se separaron el gráfico de propagación, el estado compacto y la guía operacional. El estado COM cabe en una línea y conserva el control Next Event. |
| En TLM, el contenido de la tarjeta de medición podía quedar debajo del viewport de scroll. | Se compactó el gráfico reutilizable y el espaciado del panel. La integración comprueba que valor y procedencia estén dentro del viewport sin desplazarse. |
| Un comando enviado desde la terminal actualizaba su transcript, pero dejaba el conteo de eventos del HUD esperando el siguiente sondeo. | La aceptación de un comando normal solicita enseguida el estado de Python para actualizar Next Event y la guía visible. |
| La consola NAV quedaba demasiado cerca de una puerta y la interacción seleccionaba primero el obstáculo más cercano. | Se ajustó el punto de interacción de NAV y el recorrido de prueba; se conservaron las colisiones y las puertas físicas. |

## Archivos modificados

- **Godot:** `client/godot/scripts/` — `command_terminal.gd`, `game_menu.gd`,
  `guided_mission.gd`, `input_manager.gd`, `mission_control.gd`,
  `mission_hud.gd`, `mission_station.gd`, `player_controller.gd`,
  `spacecraft_visualization.gd`, `telemetry_dashboard.gd`,
  `tracking_schematic.gd`, `training_director.gd` y
  `training_workstation.gd`; `client/godot/missions/deep_space_001.json`,
  `client/godot/scenes/world/mission_control.tscn` y el tema visual.
- **Pruebas:** `movement_smoke_test.gd`, `phase_b_functional_test.gd`,
  `guided_mission_test.gd`, `visual_capture_test.gd` y la nueva
  `mission_progress_test.gd`.
- **Documentación y evidencia:** README, arquitectura, diseño UX, aceptación y
  matrices de verificación; capturas del tutorial, estaciones COM/NAV/TLM/ENG,
  y finalización de Mission 00 en `docs/verification/screenshots/`.

No se modificó el motor científico ni el servidor Python. La escena sigue
usando `CharacterBody2D`, la física y las colisiones existentes; no se eliminó
ningún obstáculo para facilitar el recorrido.

## Verificación ejecutada

| Comprobación | Resultado |
|---|---|
| `movement_smoke_test.gd` con API local fresca | PASS: WASD y flechas, cambio real de posición, diagonal normalizada, sprint/agacharse/salto, paredes, interacción, cierre de interfaz, movimiento con reloj científico pausado y API. |
| `mission_progress_test.gd` | PASS: 8/8 fijo, evidencia única y ordenada, rechazo, sesión antigua, tarea opcional, reset y separación del tutorial. |
| `phase_b_functional_test.gd` con API local fresca | PASS: tutorial con movimiento/sprint/crouch/jump observables; HUD, menús, controles, foco, escala, comando, telemetría y reinicio. |
| `guided_mission_test.gd` con API local fresca | PASS: Mission 00 completa, comando real Python, respuesta a 2.25 s, colisiones/puertas, NAV opcional, TLM, MCC, reinicio y capturas gráficas. |
| `visual_capture_test.gd` | PASS: bienvenida, HUD y estaciones a los cinco tamaños verificados; fullscreen disponible, menús y diálogos. Capturas inspeccionadas visualmente. |
| `python -m pytest -q` | PASS: 90 tests en 7.74 s. |
| Puertas Python (`pip check`, Ruff format/lint, `mypy src`, CLI) | PASS: dependencias sin problemas, 44 archivos formateados, lint limpio, 31 archivos tipados y CLI con respuesta simulada a 2.25 s. |
| Importación y arranque headless de Godot | Exit 0. La carga de clases y la escena principal terminan. |

Para las capturas de Mission 00 se ejecutó Godot con render gráfico. La opción
`--capture-training` espera `RenderingServer.frame_post_draw`, por lo que no se
debe combinar con `--headless`.

## Límites

- El archivo ERS-001 v0.6 no estaba disponible en el checkout ni entre los
  adjuntos inspeccionados. La verificación se limita a la descripción y los
  criterios entregados en el chat.
- El adjunto incluía texto, no imágenes de referencia; no fue posible comparar
  los píxeles con una guía artística original.
- Las capturas se hicieron en un monitor y GPU NVIDIA/OpenGL. No representan
  todas las escalas, lectores de pantalla, contraste, traducciones ni
  dispositivos. El uso de teclado/ratón físicos y la aprobación artística
  siguen pendientes en `docs/verification/manual-gameplay-checklist.md`.
- Godot no pudo crear su directorio de log y caché de shaders bajo `user://` en
  el perfil aislado. Importación, pruebas y capturas terminaron correctamente;
  el entorno sí mostró esas advertencias de escritura.
- El modelo Python sigue siendo una simulación genérica con una sesión
  volátil; las pantallas identifican expresamente la telemetría como simulada.

## Repetición local

Las instrucciones de ejecución están en el README. Cada prueba integrada debe
usar una API local recién iniciada y el mismo puerto configurado en Godot.
`mission_progress_test.gd` no requiere API. Ejecuta `visual_capture_test.gd` y
Mission 00 en modo gráfico si necesitas regenerar PNG.
