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

## Addendum — 4 de diciembre de 2026: inicio explícito, guía y cuaderno

### Estado del repositorio

Se continuó en `codex/phase-b-movement-fix`, alineada con `origin`; el árbol
ya contenía trabajo Phase B local y sin commit. Se conservaron esos cambios.
La iteración actual añade cambios locales; no se hizo commit, merge ni push.
La ERS-001 v0.6 no está en el checkout y el adjunto de esta iteración contiene
texto, no las imágenes de referencia mencionadas.

### Causas raíz confirmadas

- Mission 00 no tenía un inicio de misión separado de la conexión a Python.
  El estado del controlador no distinguía de forma clara `available` y
  `active`, y el acceso a MCC no era el punto de inicio físico del jugador.
  Ahora la sesión deja la misión disponible y Start Mission en MCC inicia
  una sola instancia; Resume conserva la sesión y los IDs completados.
- El total de objetivos podía depender de evidencia por evento y repetición.
  El controlador ahora usa ocho IDs obligatorios únicos y un denominador fijo;
  la lección/tutorial y NAV permanecen fuera del contador requerido.
- La recomendación de comando podía autollenar la entrada, incluido desde la
  ayuda de misión. Eso no cumple el requisito de escritura manual. Se retiraron
  los botones de inserción y Tab/autocomplete; la referencia ahora se filtra
  desde los metadatos del catálogo Python y nunca ejecuta ni inserta texto.
- El cuaderno de operaciones no existía. Se añadió como componente Godot
  separado, con categorías y persistencia local ConfigFile.
- El indicador de destino MCC intersectaba el rótulo de estación. La captura
  reveló el solapamiento; se subió el marcador y la prueba visual ahora falla
  si vuelve a tocar la caja del rótulo.
- El inicio en Reception quedaba al otro lado del acceso COM restringido
  respecto del briefing de MCC. El jugador ahora aparece junto a MCC; la puerta
  y las colisiones se conservan y el recorrido de prueba cruza el umbral real.

### Matriz de aceptación

| Elementos | Estado actual | Evidencia |
|---|---|---|
| PB-UX-001 totales estables; PB-UX-002 duplicados | Automáticamente verificados | `mission_progress_test.gd`, recorrido 8/8 |
| PB-UX-003 final claro | Automática y gráficamente verificado | prueba guiada, captura `training-complete.png` |
| PB-UX-004 exceso de información | Gráficamente verificado en vistas cubiertas | capturas de estaciones y jerarquía de briefing MCC |
| PB-UX-005 visualización de nave | Gráficamente verificado | COM y `workstation-control.png` |
| PB-UX-006 bordes/solapamientos | Automática y gráficamente verificado | rectángulos de textos, prompt, rótulo MCC y capturas |
| PB-UX-007 color semántico | Aplicado; aceptación manual pendiente | tema/capturas; falta revisar contraste y significado con el desarrollador |
| PB-UX-008 jerarquía de Mission Guide | Gráficamente verificado | capturas en 5 tamaños; una acción inmediata en la guía |
| PB-UX-009 hint contextual | Automática y gráficamente verificado | `movement_smoke_test.gd`, `visual_capture_test.gd` |
| PB-UX-010 tutorial por acciones reales | Automáticamente verificado | `phase_b_functional_test.gd` con movimiento, sprint, crouch y jump |
| PB-UX-011 acceso por F1 | Automáticamente verificado | `phase_b_functional_test.gd` |
| PB-UX-012 tutorial separado de misión | Automáticamente verificado | `mission_progress_test.gd`, prueba funcional |
| PB-UX-013 replay conserva sesión activa | Automáticamente verificado con misión 1/8 | `phase_b_functional_test.gd`: token/ID, progreso y reloj preservados |
| Siete aceptaciones previas | Regresión automatizada/gráfica aplicable pasada; aceptación manual no reclamada | pruebas funcionales, guiada y capturas |

Fallidos: ninguno en la pasada final (el solapamiento MCC detectado durante la
primera captura gráfica quedó corregido y la matriz volvió a pasar). Pendientes
del desarrollador: colores/contraste, teclado y ratón físicos, lector de pantalla,
localización completa y aprobación artística. Bloqueado: comparación pixel a
pixel con las referencias, porque el adjunto traía texto y no imágenes; la ERS-001
v0.6 también sigue fuera del checkout. No se declara aceptación manual total.

### Cambios y verificaciones

Se modificaron scripts/controladores y escenas de Godot para lifecycle, MCC,
señalización, keycap cuadrada, guías, visualización COM y referencia manual;
se agregó `operations_notebook.gd`. También se actualizaron misión JSON, locale,
pruebas Godot, matrices/manuales y capturas. No se modificó código del motor
científico ni del API Python.

Verificación final ejecutada:

- Godot 4.7.2: importación headless y escena principal `--quit-after 120`, PASS.
- `movement_smoke_test.gd`, `mission_progress_test.gd`,
  `operations_notebook_test.gd`, `phase_b_functional_test.gd` y
  `guided_mission_test.gd`: PASS; la integración usó procesos Python nuevos
  en loopback. La prueba funcional confirma replay tutorial durante una misión
  activa en 1/8.
- `visual_capture_test.gd`: PASS; cinco tamaños para la pantalla y el cuaderno,
  fullscreen disponible, keycap/destino/estación y cajas de texto sin overlap.
  Capturas seleccionadas se revisaron visualmente.
- `python -m pytest -q`: 90 passed. `pip check`, Ruff format/lint, `mypy src`
  y `python -m patch_beyond`: PASS; demo termina en 2.25 s.
- El primer `pytest` sin acceso de red local falló en 13 pruebas de loopback;
  la repetición con permiso de sockets locales pasó las 90. La importación de
  Godot también se repitió con permiso de escritura y terminó sin error.

La lista de pasos físicos todavía pendientes está en
[`manual-gameplay-checklist.md`](../verification/manual-gameplay-checklist.md).
Para comenzar: inicia la API con `python -m patch_beyond.api --port 8765`,
abre Godot desde la raíz del repositorio con `--path client/godot`, acércate a
MCC-01 y elige **Start Mission**. Para ayuda usa F1 y para notas usa J.
